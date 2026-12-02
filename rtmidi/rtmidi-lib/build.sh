#!/usr/bin/env bash
# Bouwt RtMidi (RtMidi.cpp + de C-interface rtmidi_c.cpp) als statische bibliotheek voor een
# Free Pascal-doel. Uitvoer: rtmidi-lib/<fpc-cpu>-<fpc-os>/librtmidi.a
#
#   ./build.sh aarch64-linux     Raspberry Pi OS 64-bit (native, of cross met CXX/AR)
#   ./build.sh x86_64-linux      Linux x86-64 (native)
#   ./build.sh aarch64-darwin    macOS Apple Silicon        (op een Mac)
#   ./build.sh x86_64-darwin     macOS Intel                (op een Mac)
#   ./build.sh aarch64-ios       iOS-apparaat               (op een Mac met Xcode)
#   ./build.sh x86_64-win64      Windows 64-bit             (MSYS2 MINGW64 of mingw-w64 cross)
#
# De mapnamen volgen $(TargetCPU)-$(TargetOS) van Lazarus/FPC, zodat het zoekpad in de
# projectopties (rtmidi-lib\$(TargetCPU)-$(TargetOS)) vanzelf de juiste kiest.
#
# Omgevingsvariabelen (allemaal optioneel):
#   RTMIDI_VERSION  git-tag van RtMidi          (standaard 6.1.0; past bij rtmidi_c.h in dit project)
#   RTMIDI_SRC      reeds uitgecheckte bron     (standaard: wordt gekloond naar rtmidi-lib/.build)
#   CXX, AR         eigen compiler/archiver     (voor cross-compilen)
#   DLL=1           bouw voor x86_64-win64 ook rtmidi.dll (naast de statische bibliotheek)
set -euo pipefail

TARGET="${1:-}"
if [ -z "$TARGET" ]; then
  sed -n '2,14p' "$0" | sed 's/^# \{0,1\}//'
  exit 1
fi

VERSION="${RTMIDI_VERSION:-6.1.0}"
HERE="$(cd "$(dirname "$0")" && pwd)"
WORK="$HERE/.build"
SRC="${RTMIDI_SRC:-$WORK/rtmidi-$VERSION}"
OUT="$HERE/$TARGET"
OBJ="$WORK/obj-$TARGET"

AR="${AR:-ar}"
case "$TARGET" in
  aarch64-linux|x86_64-linux)
    CXX="${CXX:-c++}"
    DEFS="-DRTMIDI_API_ALSA"
    FLAGS="-pthread -fPIC"           # libasound2-dev moet geinstalleerd zijn
    ;;
  aarch64-darwin)
    CXX="${CXX:-clang++}"
    DEFS="-DRTMIDI_API_CORE"
    FLAGS="-arch arm64 -mmacosx-version-min=11.0"
    ;;
  x86_64-darwin)
    CXX="${CXX:-clang++}"
    DEFS="-DRTMIDI_API_CORE"
    FLAGS="-arch x86_64 -mmacosx-version-min=11.0"
    ;;
  aarch64-ios)
    CXX="${CXX:-xcrun --sdk iphoneos clang++}"
    DEFS="-DRTMIDI_API_CORE"
    FLAGS="-arch arm64 -miphoneos-version-min=13.0"
    ;;
  x86_64-win64)
    CXX="${CXX:-x86_64-w64-mingw32-g++}"
    AR="${AR:-x86_64-w64-mingw32-ar}"
    DEFS="-DRTMIDI_API_WINMM"
    FLAGS=""
    ;;
  *)
    echo "Onbekend doel: $TARGET" >&2
    exit 1
    ;;
esac

if [ ! -d "$SRC" ]; then
  mkdir -p "$WORK"
  git clone --depth 1 --branch "$VERSION" https://github.com/thestk/rtmidi.git "$SRC"
fi

mkdir -p "$OUT" "$OBJ"
echo "== RtMidi $VERSION voor $TARGET (CXX=$CXX)"

# Gedeelde compileerstappen. $CXX bewust zonder quotes: kan "xcrun --sdk iphoneos clang++" zijn.
compile() {
  # $1 = bronbestand, $2 = objectbestand, rest = extra opties
  local src="$1" obj="$2"; shift 2
  $CXX -std=c++11 -O2 -c $FLAGS $DEFS -I"$SRC" "$@" "$src" -o "$obj"
}

compile "$SRC/RtMidi.cpp"    "$OBJ/RtMidi.o"
compile "$SRC/rtmidi_c.cpp"  "$OBJ/rtmidi_c.o"

# Voor FPC (interne en externe linker op Windows): strip debugsecties en het symbool @feat.00
# (een absoluut symbool dat recente mingw-assemblers toevoegen en dat FPC's COFF-lezer niet kent).
if [ "$TARGET" = "x86_64-win64" ]; then
  ${STRIP:-strip} --strip-debug "$OBJ/RtMidi.o" "$OBJ/rtmidi_c.o"
  ${OBJCOPY:-objcopy} -N '@feat.00' "$OBJ/RtMidi.o"
  ${OBJCOPY:-objcopy} -N '@feat.00' "$OBJ/rtmidi_c.o"
fi

rm -f "$OUT/librtmidi.a"
$AR rcs "$OUT/librtmidi.a" "$OBJ/RtMidi.o" "$OBJ/rtmidi_c.o"
mkdir -p "$OUT/obj"
cp "$OBJ/RtMidi.o" "$OBJ/rtmidi_c.o" "$OUT/obj/"      # losse objectbestanden, voor {$L ...} of handmatig linken
echo "   -> $OUT/librtmidi.a"

# Windows x64: verzamel de runtime-bibliotheken die FPC nodig heeft om librtmidi.a statisch te
# koppelen (C++-runtime van mingw). Zo hoeft niemand de mingw-toolchain zelf te hebben.
# Let op: ±19 MB; niet in git zetten (zie .gitignore), maar per ontwikkelaar of CI aanmaken.
if [ "$TARGET" = "x86_64-win64" ]; then
  mkdir -p "$OUT/runtime"
  for lib in libstdc++.a libgcc.a libgcc_eh.a libmingwex.a libmingw32.a libwinpthread.a libucrt.a libkernel32.a libwinmm.a; do
    src="$($CXX -print-file-name=$lib)"
    if [ -f "$src" ]; then cp "$src" "$OUT/runtime/"; else echo "waarschuwing: $lib niet gevonden" >&2; fi
  done
  echo "   -> $OUT/runtime/ (runtime-bibliotheken voor statisch koppelen)"
fi

# Optioneel: ook een DLL voor Windows (de dynamische koppeling die RtMidi.pas standaard gebruikt)
if [ "$TARGET" = "x86_64-win64" ] && [ "${DLL:-0}" = "1" ]; then
  compile "$SRC/RtMidi.cpp"   "$OBJ/RtMidi.dll.o"   -DRTMIDI_EXPORT
  compile "$SRC/rtmidi_c.cpp" "$OBJ/rtmidi_c.dll.o" -DRTMIDI_EXPORT
  $CXX -shared -static \
    -o "$OUT/rtmidi.dll" "$OBJ/RtMidi.dll.o" "$OBJ/rtmidi_c.dll.o" -lwinmm
  echo "   -> $OUT/rtmidi.dll"
fi
