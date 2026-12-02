program resshim;

{$MODE Delphi}
{$APPTYPE CONSOLE}

{ Vervanger voor fpcres, aan te roepen via de FPC-optie -FR<pad>\resshim.exe.

  Probleem: FPC 3.2.2 schrijft voor win64 een resource-object (.obj) met een defect sectiesymbool:
  '.rsrc' (storage class 3) zonder het verplichte aux-record. FPC's interne linker verdraagt dat,
  maar de externe linker (-Xe, nodig om de mingw-gebouwde librtmidi.a statisch te koppelen) niet:
  ld meldt "could not read symbols" of een assertion in cofflink.c, en objdump/objcopy
  "class 3 symbol '.rsrc' has missing aux entries".

  Dit programma roept het echte fpcres aan met exact dezelfde argumenten en voegt daarna het
  ontbrekende aux-record (18 bytes) toe aan het resultaat. Is het object niet defect op deze
  manier, dan blijft het ongewijzigd.

  fpcres.exe wordt gezocht via de omgevingsvariabele RESSHIM_BIN (de map), anders op het PATH,
  anders in de standaardmap van een 64-bit Lazarus (C:\lazarus64\fpc\3.2.2\bin\x86_64-win64). }

uses
  SysUtils, Classes, Process;

function FindFpcres: string;
var
  lDir: string;
begin
  lDir := GetEnvironmentVariable('RESSHIM_BIN');
  if lDir <> '' then
    Result := IncludeTrailingPathDelimiter(lDir) + 'fpcres.exe'
  else
  begin
    Result := FileSearch('fpcres.exe', GetEnvironmentVariable('PATH'));
    if Result = '' then
      Result := 'C:\lazarus64\fpc\3.2.2\bin\x86_64-win64\fpcres.exe';
  end;
  if not FileExists(Result) then
  begin
    WriteLn(ErrOutput, 'resshim: fpcres.exe niet gevonden (', Result, ')');
    Halt(2);
  end;
end;

{ Voegt het ontbrekende aux-record voor het sectiesymbool .rsrc toe. Geeft True als het object
  is aangepast. Indeling: COFF-kop (20 bytes), sectiekoppen (40 bytes per sectie), data,
  relocaties, symbooltabel (18 bytes per symbool), stringtabel. }
function FixRsrcSymbol(const AFile: string): Boolean;
var
  lData: TMemoryStream;
  lBuf: PByte;
  lSymPtr, lNumSym, lSize, lRawSize: Cardinal;
  lNumReloc: Word;
  lSymOfs: Cardinal;
  lAux: array[0..17] of Byte;
  lOut: TMemoryStream;
begin
  Result := False;
  lData := TMemoryStream.Create;
  try
    lData.LoadFromFile(AFile);
    lSize := lData.Size;
    if lSize < 20 + 40 + 18 then
      Exit;
    lBuf := lData.Memory;
    // eis: 1 sectie, 1 symbool
    if (PWord(lBuf)^ <> $8664) or (PWord(lBuf + 2)^ <> 1) then
      Exit;
    lSymPtr := PCardinal(lBuf + 8)^;
    lNumSym := PCardinal(lBuf + 12)^;
    if (lNumSym <> 1) or (lSymPtr + 18 > lSize) then
      Exit;
    lSymOfs := lSymPtr;
    // het symbool: class 3 (statisch), naam '.rsrc'. fpcres zet NumberOfAuxSymbols op een
    // willekeurige waarde (bijv. 149) terwijl er geen enkel aux-record in het bestand staat.
    if (lBuf[lSymOfs + 16] <> 3) or
       (StrLComp(PAnsiChar(lBuf + lSymOfs), '.rsrc', 6) <> 0) then
      Exit;
    // Al in orde (precies 1 aux-record aanwezig)? Dan niets doen.
    if (lBuf[lSymOfs + 17] = 1) and (lSymOfs + 18 + 18 + 4 <= lSize) then
      Exit;

    lRawSize := PCardinal(lBuf + 20 + 16)^;       // SizeOfRawData van sectie 1
    lNumReloc := PWord(lBuf + 20 + 32)^;          // NumberOfRelocations

    FillChar(lAux, SizeOf(lAux), 0);
    PCardinal(@lAux[0])^ := lRawSize;             // Length
    PWord(@lAux[4])^ := lNumReloc;                // NumberOfRelocations
    PWord(@lAux[12])^ := 1;                       // Number = sectienummer

    lOut := TMemoryStream.Create;
    try
      lOut.Write(lBuf^, lSymOfs + 18);
      lOut.Write(lAux, 18);
      lOut.Write((lBuf + lSymOfs + 18)^, lSize - (lSymOfs + 18));   // stringtabel
      lBuf := lOut.Memory;
      PCardinal(lBuf + 12)^ := 2;                 // NumberOfSymbols
      lBuf[lSymOfs + 17] := 1;                    // NumberOfAuxSymbols van het symbool
      lOut.SaveToFile(AFile);
    finally
      lOut.Free;
    end;
    Result := True;
  finally
    lData.Free;
  end;
end;

var
  lProc: TProcess;
  i: Integer;
  lOut, lFormat: string;
begin
  lOut := '';
  lFormat := '';
  for i := 1 to ParamCount do
  begin
    if (ParamStr(i) = '-o') and (i < ParamCount) then lOut := ParamStr(i + 1);
    if (ParamStr(i) = '-of') and (i < ParamCount) then lFormat := ParamStr(i + 1);
  end;

  lProc := TProcess.Create(nil);
  try
    lProc.Executable := FindFpcres;
    for i := 1 to ParamCount do
      lProc.Parameters.Add(ParamStr(i));
    lProc.Options := [poWaitOnExit];
    lProc.Execute;
    if (lProc.ExitStatus = 0) and (lFormat = 'coff') and (lOut <> '') and FileExists(lOut) then
      FixRsrcSymbol(lOut);
    Halt(lProc.ExitStatus);
  finally
    lProc.Free;
  end;
end.
