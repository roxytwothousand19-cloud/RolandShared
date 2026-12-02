unit RtMidiShim;

{$MODE Delphi}

{ Alleen voor statisch koppelen van de mingw-gebouwde librtmidi.a in FPC op Windows
  (-dRTMIDI_STATIC_WIN). De C++-bibliotheken verwijzen naar twee C-functies die normaal uit de
  C-startupcode van mingw komen en in een FPC-programma ontbreken. Het zijn bewust eenvoudige
  vervangers. Let op: de C++-startupcode (globale constructors) draait NIET mee in een
  FPC-programma, zie README-RtMidi.md. }

interface

implementation

{ C++ registreert hiermee destructors voor het afsluiten. Bij het afsluiten van het proces
  ruimt Windows alles op, dus we hoeven ze niet uit te voeren. }
function atexit(AProc: Pointer): LongInt; cdecl; public name 'atexit';
begin
  Result := 0;
end;

procedure _assert(AMsg, AFile: PAnsiChar; ALine: Cardinal); cdecl; public name '_assert';
begin
  Halt(3);
end;

end.
