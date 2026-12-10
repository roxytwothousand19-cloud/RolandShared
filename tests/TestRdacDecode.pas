program TestRdacDecode;

{$MODE Delphi}
{$APPTYPE CONSOLE}

{ Vergelijkt de gegevensgestuurde RDAC-decoders (uRdacCompressed) met een letterlijke vertaling van
  de C-code (uRdacReference, gegenereerd door rdac2wav\tools\genreference.pl). Elke patroonindex
  komt aan bod, met willekeurige bytes en willekeurige d0 en beginwaarden van de uitvoer.
  Bouwen met FPC (vanuit tests):
    fpc -Fu..\audio -FE..\.build -FU..\.build TestRdacDecode.pas }

uses
  SysUtils, uRdacTypes, uRdacPatternTypes, uRdacPatternData, uRdacCompressed, uRdacBits,
  uRdacReference;

var
  gFails: Integer = 0;
  gChecks: Integer = 0;

procedure Check(const AName: string; ACondition: Boolean);
begin
  Inc(gChecks);
  if not ACondition then
  begin
    Inc(gFails);
    Writeln('FAIL: ', AName);
  end;
end;

type
  TRefProc = procedure(AD0: Integer; const AIn: TBytes; var AOut: TRefSamples);

{ Vergelijkt een modus over alle 256 patroonindexen. }
procedure CompareMode(const AName: string; AMode: TRdacMode; ARef: TRefProc; ABlockBytes: Integer);
var
  lIdx, lRound, lI: Integer;
  lBlock: TBytes;
  lD0: Integer;
  lExpected: TRefSamples;
  lActual: TRdacSamples;
  lSame: Boolean;
  lMismatches, lPatternsSeen: Integer;
  lSeen: array[0..RDAC_PATTERN_COUNT - 1] of Boolean;
  lTable: PRdacPatternTable;
begin
  lTable := RdacPatternTableFor(AMode);
  SetLength(lBlock, ABlockBytes);
  lMismatches := 0;
  FillChar(lSeen, SizeOf(lSeen), 0);
  for lIdx := 0 to 255 do
    for lRound := 1 to 300 do
    begin
      for lI := 0 to ABlockBytes - 1 do
        lBlock[lI] := Random(256);
      { Zet de patroonbits: hoge nibble van byte 0 en van byte 2. }
      lBlock[0] := (lBlock[0] and $0F) or (lIdx and $F0);
      lBlock[2] := (lBlock[2] and $0F) or ((lIdx and $0F) shl 4);
      lD0 := Random(1 shl 24) - (1 shl 23);
      for lI := 0 to 15 do
      begin
        lExpected[lI] := Random(1 shl 20) - (1 shl 19);
        lActual[lI] := lExpected[lI];
      end;
      ARef(lD0, lBlock, lExpected);
      RdacDecodeCompressed(lTable^, lD0, lBlock, 0, lActual);
      lSame := True;
      for lI := 0 to 15 do
        if lExpected[lI] <> lActual[lI] then
          lSame := False;
      if not lSame then
      begin
        Inc(lMismatches);
        if lMismatches <= 3 then
          Writeln('  ', AName, ' verschil bij index ', lIdx, ' (patroon ', cRdacPatternOf[lIdx], ')');
      end;
      lSeen[cRdacPatternOf[lIdx]] := True;
    end;
  lPatternsSeen := 0;
  for lI := 0 to High(lSeen) do
    if lSeen[lI] then
      Inc(lPatternsSeen);
  Check(AName + ': decoder gelijk aan C-vertaling (' + IntToStr(lMismatches) + ' verschillen)',
    lMismatches = 0);
  Check(AName + ': alle 37 patronen gebruikt (' + IntToStr(lPatternsSeen) + ')', lPatternsSeen = 37);
end;

procedure TestBits;
begin
  Check('SignExtend 6 bits 0x20', RdacSignExtend($20, 6) = -32);
  Check('SignExtend 6 bits 0x1F', RdacSignExtend($1F, 6) = 31);
  Check('SignExtend 16 bits 0xFFFF', RdacSignExtend($FFFF, 16) = -1);
  Check('SignExtend 24 bits 0x800000', RdacSignExtend($800000, 24) = -8388608);
  Check('ShiftRound 3 bij 1', RdacShiftRound(1, 3) = 12);
  Check('ShiftRound 6 bij -1', RdacShiftRound(-1, 6) = -64 + 32);
  Check('Interpolate 5+4', RdacInterpolate(5, 4) = 4);
  Check('Interpolate -5-4', RdacInterpolate(-5, -4) = -5);
  Check('Interpolate -1+0', RdacInterpolate(-1, 0) = -1);
  Check('Limit 16 boven', RdacLimit(40000, 16) = 32767);
  Check('Limit 16 onder', RdacLimit(-40000, 16) = -32768);
  Check('Limit 24', RdacLimit(9000000, 24) = 8388607);
  Check('Limit binnen bereik', RdacLimit(123, 16) = 123);
end;

procedure TestTables;
var
  lI, lPatterns: Integer;
begin
  { Elke patroonindex wijst naar een patroon dat in alle drie de tabellen is gedefinieerd of
    bewust ontbreekt; de gebruikte nummers zijn 0..36. }
  lPatterns := 0;
  for lI := 0 to 255 do
    if cRdacPatternOf[lI] > lPatterns then
      lPatterns := cRdacPatternOf[lI];
  Check('hoogste patroonnummer is 36', lPatterns = 36);
  for lI := 0 to 36 do
  begin
    Check(Format('MTP patroon %d bestaat', [lI]), cMtpPatterns[lI].Kind <> pkNone);
    Check(Format('MT1 patroon %d bestaat', [lI]), cMt1Patterns[lI].Kind <> pkNone);
    Check(Format('MT2 patroon %d bestaat', [lI]), cMt2Patterns[lI].Kind <> pkNone);
  end;
  Check('RdacPatternTableFor PCM is nil', RdacPatternTableFor(rmM16) = nil);
  Check('VSR gebruikt de MTP-tabel', RdacPatternTableFor(rmVSR) = RdacPatternTableFor(rmMTP));
end;

begin
  RandSeed := 20061210;
  TestBits;
  TestTables;
  CompareMode('MTP', rmMTP, RefDecodeMTP, 16);
  CompareMode('MT1', rmMT1, RefDecodeMT1, 16);
  CompareMode('MT2', rmMT2, RefDecodeMT2, 12);
  Writeln(gChecks, ' controles, ', gFails, ' mislukt');
  if gFails > 0 then
    Halt(1);
end.
