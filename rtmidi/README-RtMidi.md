# RtMidi per platform koppelen (64-bit)

Doelplatformen: **Windows x86_64, Linux x86_64, macOS (arm64 + x86_64), Raspberry Pi OS (aarch64), iOS (arm64)**.

> **Status (12 nov 2026):** **Windows x64 is af**: de app koppelt `librtmidi.a` statisch (buildmodus `Win64Static`,
> één exe zonder DLL; getest, MIDI IN/OUT verbonden), zie [Windows 64-bit statisch gekoppeld](#windows-64-bit-statisch-gekoppeld-werkt-12-nov-2026).
> **Linux x86_64 bouwt (17 nov 2026)**: statisch gekoppeld, de app start (gtk2); MIDI zelf is nog niet getest,
> zie [Linux x86_64](#linux-x86_64-bouwt-17-nov-2026).
> **Raspberry Pi (aarch64), macOS en iOS** zijn nog niet gebouwd of uitgeprobeerd: de koppellogica in `RtMidi.pas`
> is daar alleen op syntax gecontroleerd. Zie [Wat nog getest moet worden](#wat-nog-getest-moet-worden).

## Waar dit staat

Deze map (`rtmidi\`) hoort bij de gedeelde repo RolandShared en wordt door de VSR-880 en de
MC-303-editor gebruikt. De paden in dit document (`rtmidi-dll\...`, `rtmidi-lib\...`) zijn relatief
aan deze map, dus bijvoorbeeld `shared\rtmidi\rtmidi-dll\RtMidi.pas`. Een project zet
`..\RolandShared\rtmidi\rtmidi-dll` (of `..\..\RolandShared\...`) in zijn unit-zoekpad en
`..\RolandShared\rtmidi\rtmidi-lib\$(TargetCPU)-$(TargetOS)` in zijn bibliotheekpad. De GitHub-workflow
staat in de root van de repo (`.github\workflows\rtmidi-libs.yml`).

Niet in git, wel nodig voor de statische Win64-build: `rtmidi-lib\x86_64-win64\runtime\`
(MSYS2-runtimebibliotheken) en `rtmidi-lib\tools\resshim.exe` (bouwen met `build-resshim.cmd`).

## Opzet

`rtmidi-dll/RtMidi.pas` is de enige plek waar de koppeling wordt bepaald, op basis van de
doelplatform-defines van de compiler:

| Doel (FPC) | Koppeling | Bibliotheken die erbij gekoppeld worden |
|---|---|---|
| `x86_64-win64` | **dynamisch** `rtmidi.dll` (standaard), zelf geladen met `LoadLibrary` (app start ook zonder DLL) | – (de DLL bevat alles) |
| `x86_64-linux`, `aarch64-linux` (Raspberry Pi) | **statisch** `librtmidi.a` | `stdc++`, `gcc_s`, `asound` (ALSA), `pthread` |
| `aarch64-darwin`, `x86_64-darwin` (macOS) | **statisch** `librtmidi.a` | `c++`, frameworks CoreMIDI, CoreAudio, CoreFoundation, CoreServices |
| `aarch64-ios` | **statisch** `librtmidi.a` | `c++`, frameworks CoreMIDI, CoreAudio, CoreFoundation |

Zodra het doel niet Windows is, definieert `RtMidi.pas` zelf `RTMIDI_STATIC`. De 23 imports staan
dan als `external name 'rtmidi_…'` (zonder bibliotheeknaam): de symbolen worden bij het linken
opgelost uit `librtmidi.a`. De `{$LINKLIB}` / `{$LINKFRAMEWORK}`-regels bovenaan het bestand
voegen de benodigde systeembibliotheken toe.

De bibliotheken staan in `rtmidi-lib\<cpu>-<os>\librtmidi.a`. Het project geeft dat pad aan de
linker via **Project → Opties → Paden → Bibliotheken** (`-Fl`):

```
rtmidi-lib\$(TargetCPU)-$(TargetOS)
```

Lazarus vult de macro's per doel in, dus `x86_64-win64`, `x86_64-linux`, `aarch64-darwin`, `aarch64-linux`, enz.
kiezen vanzelf de juiste map.

## De bibliotheken bouwen

`rtmidi-lib/build.sh <doel>` compileert `RtMidi.cpp` en `rtmidi_c.cpp` (RtMidi **6.1.0**, de versie
waarvan `rtmidi_c.h` in dit project afkomstig is) en maakt er `librtmidi.a` van.

| Doel | Waar bouwen | Opmerking |
|---|---|---|
| `x86_64-linux` | op een x86_64-Linux (native) | `sudo apt install libasound2-dev g++` |
| `aarch64-linux` | op de Pi zelf, of een arm64-Linux | `sudo apt install libasound2-dev g++` |
| `aarch64-darwin`, `x86_64-darwin` | op een Mac | Xcode command line tools |
| `aarch64-ios` | op een Mac | Xcode (`xcrun --sdk iphoneos`) |
| `x86_64-win64` | MSYS2 MINGW64 | `DLL=1` bouwt ook `rtmidi.dll` |

Je hoeft dat niet allemaal lokaal te doen: de GitHub Action
[`.github/workflows/rtmidi-libs.yml`](../.github/workflows/rtmidi-libs.yml) bouwt alle doelen
(ubuntu x86_64 en arm, macOS en Windows runners). Start hem via *Actions → RtMidi libs → Run workflow*,
download de artifacts en zet ze in `rtmidi-lib/`:

```
rtmidi-lib/
  x86_64-linux/librtmidi.a
  aarch64-linux/librtmidi.a
  aarch64-darwin/librtmidi.a
  x86_64-darwin/librtmidi.a
  aarch64-ios/librtmidi.a
  x86_64-win64/rtmidi.dll          (en librtmidi.a, zie hieronder)
```

Bewaar de `.a`-bestanden in git: dan heeft niemand anders een C++-toolchain nodig.

## Compileren voor een ander doel (Lazarus)

Het project bouwt nu voor de lokale compiler (`i386-win32`). Voor 64-bit heb je per doel een
FPC-compiler/cross-compiler en de bijbehorende LCL-units nodig; dat is een eenmalige installatie
(bijv. met *fpcupdeluxe*, of Lazarus/FPC rechtstreeks op de Pi of de Mac).

- **Windows 64-bit:** installeer Lazarus/FPC voor `x86_64-win64` (of de cross-compiler), kies als
  doel `Win64`. Zet `rtmidi-dll\Win64\rtmidi.dll` naast de exe.
- **Linux x86_64:** `sudo apt install lazarus libasound2-dev g++`, daarna
  `rtmidi-lib/build.sh x86_64-linux` en `lazbuild vsr880.lpi`. Zie [Linux x86_64](#linux-x86_64-bouwt-17-nov-2026).
- **Raspberry Pi:** op de Pi: `sudo apt install lazarus` (of FPC + Lazarus 64-bit), `libasound2-dev`,
  daarna `rtmidi-lib/build.sh aarch64-linux` en het project bouwen.
- **macOS:** Lazarus voor macOS (Cocoa). Bouw de `.a` met `build.sh`, kies als widgetset Cocoa.
- **iOS:** de LCL ondersteunt iOS **niet**. De iOS-koppeling in `RtMidi.pas` is er voor FPC-programma's
  zonder LCL, of voor Delphi/FMX (zie hieronder).

## Windows: dynamisch of statisch

- **Dynamisch** (de modi Default en Release): `rtmidi.dll` naast de exe, door `RtMidi.pas` zelf geladen met
  `LoadLibrary` (de app start ook zonder DLL; MIDI geeft dan een nette foutmelding).
- **Statisch** (modus Win64Static): RtMidi zit in de exe. Zie het hoofdstuk onderaan voor bouwen en achtergrond.

**Gebouwd (12 nov 2026):** `rtmidi-lib/x86_64-win64/` bevat `librtmidi.a`, de losse objectbestanden in `obj/`
(`RtMidi.o`, `rtmidi_c.o`, PE x86-64) en een `rtmidi.dll` (1,1 MB, gestript; hangt alleen af van kernel32, winmm
en de UCRT, dus Windows 10 of nieuwer). Gebouwd met mingw-w64 GCC 16.2 (UCRT, posix, SEH), RtMidi 6.1.0, API
WinMM; alle `rtmidi_*`-functies die `RtMidi.pas` gebruikt zitten erin (gecontroleerd met `nm`).

## Delphi / FMX

- **Windows:** `rtmidi.dll` (Win32/Win64) naast de exe, `delayed`-import.
- **macOS / Linux:** de namen `librtmidi.dylib` / `librtmidi.so` zijn ingesteld; je moet die dynamische
  bibliotheken zelf bouwen en meeleveren. (Niet getest.)
- **iOS:** Delphi-iOS moet statisch koppelen: `RtMidiLib = 'librtmidi.a'`. Voeg de `.a` toe aan het
  project en zet in de SDK-instellingen de linkeropties voor de CoreMIDI-frameworks en `libc++`.
  (Niet getest; de exacte instellingen hangen af van de Delphi-versie.)
- `delayed` bestaat alleen voor Windows; `RtMidi.pas` zet de define `RTMIDI_DELAYED` dus alleen
  voor Delphi op Windows.

## Wat nog getest moet worden

1. `rtmidi-lib/build.sh` op elk doel (het script is alleen syntactisch gecontroleerd, met `bash -n`).
2. De GitHub Action (nog nooit gedraaid).
3. Daadwerkelijk koppelen en draaien van de FPC-app op Linux (Pi), macOS en iOS. (Windows x64: gedaan; Linux x86_64: gekoppeld en gestart.) Verwachte aandachtspunten:
   - **Linux (Pi):** `-lstdc++`, `-lgcc_s`, `-lasound` en `-lpthread` moeten door de linker gevonden worden
     (op x86_64 werkt dat, zie onderaan).
   - **Linux x86_64:** MIDI IN/OUT met een echt apparaat (ALSA).
   - **macOS/iOS:** of `{$LINKLIB c++}` en de `{$LINKFRAMEWORK …}`-regels volstaan.
   - **MIDI-apparaatnaam:** de code zoekt naar poorten met de naam `UR22` (zie `ufmain.pas`); die
     verschilt per platform/driver.
4. Windows x64 statisch: gekoppeld, gestart en MIDI IN/OUT verbonden (zie hoofdstuk onderaan). Linux x86_64:
   gekoppeld en gestart. De overige takken in `RtMidi.pas` (macOS, iOS) zijn alleen syntactisch gecontroleerd.

## Wat er is gewijzigd

- `rtmidi-dll/RtMidi.pas`: koppelblok per platform (`{$LINKLIB}`, `{$LINKFRAMEWORK}`), de constante
  `RtMidiLib` per platform, en de 23 `external`-regels zijn omgezet naar
  `external {$IFNDEF RTMIDI_STATIC}RtMidiLib{$ENDIF} name '…'`.
- `vsr880.lpi`: bibliotheekpad `rtmidi-lib\$(TargetCPU)-$(TargetOS)`.
- `rtmidi-lib/build.sh` (nieuw): bouwscript per doel (later aangevuld met `x86_64-linux`).
- `.github/workflows/rtmidi-libs.yml` (nieuw): bouwt alle doelen in de cloud.
- `.gitignore`: `rtmidi-lib/.build/` (bronkloon en tussenbestanden).

## Windows 64-bit statisch gekoppeld: werkt (12 nov 2026)

Er is een 64-bit Lazarus/FPC geïnstalleerd in `C:\lazarus64` (officiële Lazarus 4.8-installer, FPC 3.2.2,
aparte config-map `%LOCALAPPDATA%\lazarus64cfg`; de 32-bit installatie in `C:\lazarus` is onaangeroerd).

**Resultaat:** buildmodus **Win64Static** maakt `bin\static\x86_64-win64\vsr880.exe` (±9 MB, release):
één bestand met RtMidi ingebouwd. Er is geen `rtmidi.dll` en geen mingw-DLL nodig. Getest: de app
start en toont `MIDI IN: connected / MIDI OUT: connected`.

### Bouwen

1. Eenmalig de bibliotheek en de runtime-bibliotheken maken (MSYS2 of mingw-w64, zie hierboven):
   ```
   DLL=1 CXX=g++ AR=ar rtmidi-lib/build.sh x86_64-win64
   ```
   Dat levert `rtmidi-lib\x86_64-win64\librtmidi.a`, de losse `.o`-bestanden, `rtmidi.dll` en een map
   `runtime\` (libstdc++, libgcc, libmingwex, libwinpthread, libucrt, libkernel32, libwinmm; ±19 MB, niet in git).
2. Eenmalig het tussenprogramma voor resources bouwen (zie "Waarom een tussenprogramma"):
   ```
   rtmidi-lib\tools\build-resshim.cmd
   ```
3. Het project bouwen, in de 64-bit Lazarus:
   ```
   C:\lazarus64\lazbuild.exe --pcp="%LOCALAPPDATA%\lazarus64cfg" --cpu=x86_64 --os=win64 --build-mode=Win64Static vsr880.lpi
   ```
   Of in de IDE: Project → Project Options → Compiler Options → buildmodus **Win64Static** → Run → Build.

De modus bevat alle nodige opties (zonder absolute paden naar een mingw-installatie):
`-dRTMIDI_STATIC_WIN -Xe -FR$(ProjPath)rtmidi-lib\tools\resshim.exe`, bibliotheekpad
`rtmidi-lib\x86_64-win64;rtmidi-lib\x86_64-win64\runtime`, release-instellingen (geen debuginfo,
smart linking). De gewone Default- en Release-modi zijn ongewijzigd (dynamisch, `rtmidi.dll`).

### Waarom het zo in elkaar zit (wat er misging)

| Probleem | Oorzaak | Oplossing |
|---|---|---|
| Interne FPC-linker: `invalid section index` | Modern mingw-C++ (GCC 16) gebruikt zwakke symbolen en `@feat.00`; ook `libstdc++.a` zelf heeft zwakke symbolen. De interne linker kent ze niet. | **Externe linker** (`-Xe`) met FPC's eigen `ld` 2.28. `build.sh` haalt daarnaast debugsecties en `@feat.00` uit de objecten. |
| Externe linker met mingw-`ld`: `illegal relocation type 0` | De moderne `ld` accepteert de objecten van FPC 3.2.2 zelf niet. | FPC's eigen `ld` gebruiken (niet `-FD` naar mingw). |
| `ld`: `undefined reference to atexit / _assert` | Staan normaal in de mingw-startupcode. | `rtmidi-dll\RtMidiShim.pas` (eenvoudige stubs). |
| `ld`: `vsr880.obj: could not read symbols` of `assertion fail cofflink.c:2341` | **fpcres-bug:** FPC 3.2.2 schrijft voor win64 een resource-object met het sectiesymbool `.rsrc` met `NumberOfAuxSymbols = 149` terwijl er geen aux-record in het bestand staat. | Het tussenprogramma `resshim` (zie hieronder). |
| `ld` stort in (exit 139) bij een debug-build | Waarschijnlijk de DWARF-debuginfo in combinatie met de oude `ld`. Niet verder onderzocht. | Win64Static gebruikt geen debuginfo. |

### Waarom een tussenprogramma (`rtmidi-lib\tools\resshim.pas`)

FPC roept de resource-compiler aan als `-o uit.obj -a x86_64 -of coff @lijst.reslst` en laat dat via `-FR`
overschrijven. `resshim.exe` draait het echte `fpcres` met exact dezelfde argumenten en voegt daarna het
ontbrekende 18-byte aux-record voor `.rsrc` toe (en zet `NumberOfSymbols` op 2 en `NumberOfAuxSymbols` op 1).
Is het object niet op die manier defect, dan blijft het ongewijzigd. Het programma zoekt `fpcres.exe` via de
omgevingsvariabele `RESSHIM_BIN`, anders op het `PATH`, anders in `C:\lazarus64\fpc\3.2.2\bin\x86_64-win64`.
`rtmidi-lib\tools\build-resshim.cmd` bouwt het (de `.exe` staat in `.gitignore`).

### Beperkingen en let op

- De **globale C++-constructors** van `RtMidi.o` en `libstdc++` draaien niet mee in een FPC-programma. Poorten
  opvragen en openen werkt (getest, MIDI IN/OUT verbonden), maar het sluit niet uit dat een zeldzaam pad
  (bijv. `std::cerr` bij een foutmelding) daardoor misgaat. Gebruik bij twijfel de dynamische DLL.
- Alleen **Windows x64** is uitgeprobeerd. De buildmodus vereist de 64-bit FPC (`C:\lazarus64`).
- De **runtime-bibliotheken** komen uit mingw-w64 (GCC met runtime-uitzondering; mingw-w64-runtime en winpthreads
  hebben permissieve licenties). Controleer de licentievoorwaarden voor je het resultaat verspreidt.
- **macOS/iOS en de Pi** zijn nog niet gebouwd of uitgeprobeerd (zie bovenaan dit document); Linux x86_64 wel,
  zie hieronder.

## Linux x86_64: bouwt (17 nov 2026)

Gebouwd op Linux Mint 22.3 met Lazarus 4.8 (gtk2), FPC 3.2.2 en g++ uit de distributie, gewoon met de
standaard-buildmodus:

```bash
sudo apt install libasound2-dev g++
rtmidi-lib/build.sh x86_64-linux      # -> rtmidi-lib/x86_64-linux/librtmidi.a (RtMidi 6.1.0, ALSA)
lazbuild vsr880.lpi                   # -> lib/x86_64-linux/vsr880
```

De app koppelt `librtmidi.a` statisch; dynamisch hangt hij af van `libstdc++.so.6`, `libgcc_s.so.1` en
`libasound.so.2` (op elk desktop-Linux aanwezig). De app start; MIDI IN/OUT is nog niet met een apparaat getest.

### Wat er nodig was

| Probleem | Oorzaak | Oplossing |
|---|---|---|
| `Can't find unit BGRABitmap` | BGRABitmap stond niet op de machine. | Gekloond naar `~/Documents/lazarus-packages/bgrabitmap` (v11.6.9), het pad uit `OtherUnitFiles`. |
| `ld: cannot find -lrtmidi` | Er was geen `librtmidi.a` voor `x86_64-linux`, en `build.sh` kende dat doel niet. | Doel `x86_64-linux` toegevoegd aan `build.sh` (zelfde instellingen als `aarch64-linux`). |
| `ld: cannot find -lasound` | Alleen `libasound.so.2` was aanwezig, niet de ontwikkelbestanden. | `sudo apt install libasound2-dev`. |
| `undefined reference to symbol '_Unwind_Resume@@GCC_3.0'` | De C++-code heeft de unwinder uit `libgcc_s` nodig; FPC koppelt die niet vanzelf. | `{$LINKLIB gcc_s}` in het Linux-blok van `RtMidi.pas` (geldt ook voor de Pi). |

Het pad naar BGRABitmap in `vsr880.lpi` staat met backslashes (`..\..\..\lazarus-packages\bgrabitmap\bgrabitmap`);
Lazarus zet die onder Linux zelf om, dat hoeft niet aangepast te worden.
