program TestVsEventList;

{$MODE Delphi}
{$APPTYPE CONSOLE}

{ Controleert de V-track units: EVENTLST lezen (uVsEventList), een opname vanaf een gekozen blok
  lezen (uRdacBlockReader, vergeleken met een omzetting van het hele bestand door uRdacConvert)
  en een V-track als WAV schrijven (uVsVTrackExport).
  Bouwen met FPC (vanuit tests):
    fpc -Fu..\audio -FE..\.build -FU..\.build TestVsEventList.pas }

uses
  SysUtils, Classes, uRdacTypes, uRdacPatternTypes, uRdacCompressed, uRdacConvert, uRdacBlockReader, uByteSwap,
  uWavWriter, uVsEventList, uVsVTrackExport;

var
  gFails: Integer = 0;
  gChecks: Integer = 0;
  gDir: string;

procedure Check(const AName: string; ACondition: Boolean);
begin
  Inc(gChecks);
  if not ACondition then
  begin
    Inc(gFails);
    Writeln('FAIL: ', AName);
  end;
end;

procedure WriteBytes(const AFile: string; const ABytes: TBytes);
var
  lS: TFileStream;
begin
  lS := TFileStream.Create(AFile, fmCreate);
  try
    if Length(ABytes) > 0 then
      lS.WriteBuffer(ABytes[0], Length(ABytes));
  finally
    lS.Free;
  end;
end;

function ReadBytes(const AFile: string): TBytes;
var
  lS: TFileStream;
begin
  lS := TFileStream.Create(AFile, fmOpenRead);
  try
    SetLength(Result, lS.Size);
    if lS.Size > 0 then
      lS.ReadBuffer(Result[0], lS.Size);
  finally
    lS.Free;
  end;
end;

{ ---- EVENTLST opbouwen ---- }

type
  TTestEvent = record
    Track, VTrack: Integer;
    StartBlock, EndBlock, OffsetBlock: Int64;
    TakeId: Integer;
  end;

procedure PutBE16(var AB: TBytes; APos, AValue: Integer);
begin
  AB[APos] := (AValue shr 8) and $FF;
  AB[APos + 1] := AValue and $FF;
end;

procedure PutBE32(var AB: TBytes; APos: Integer; AValue: Int64);
begin
  AB[APos] := (AValue shr 24) and $FF;
  AB[APos + 1] := (AValue shr 16) and $FF;
  AB[APos + 2] := (AValue shr 8) and $FF;
  AB[APos + 3] := AValue and $FF;
end;

{ Bouwt een EVENTLST met APhrases phrases voor ATracks tracks; de events moeten op track en
  V-track gesorteerd zijn. Kop- en phrasebytes krijgen ruis, zodat het overslaan getest wordt. }
function BuildEventList(ATracks, APhrases: Integer; const AEvents: array of TTestEvent): TBytes;
var
  lPos, lTrack, lVTrack, lI, lCount, lJ: Integer;
begin
  SetLength(Result, 18 + APhrases * 64);
  for lI := 0 to High(Result) do
    Result[lI] := (lI * 37 + 11) and $FF;
  PutBE16(Result, 16, APhrases);
  lPos := Length(Result);
  for lTrack := 1 to ATracks do
    for lVTrack := 1 to 16 do
    begin
      lCount := 0;
      for lI := 0 to High(AEvents) do
        if (AEvents[lI].Track = lTrack) and (AEvents[lI].VTrack = lVTrack) then
          Inc(lCount);
      SetLength(Result, lPos + 18 + lCount * 64);
      for lI := lPos to lPos + 15 do
        Result[lI] := (lI * 13 + 5) and $FF;
      PutBE16(Result, lPos + 16, lCount);
      lPos := lPos + 18;
      for lI := 0 to High(AEvents) do
        if (AEvents[lI].Track = lTrack) and (AEvents[lI].VTrack = lVTrack) then
        begin
          for lJ := lPos to lPos + 63 do
            Result[lJ] := (lJ * 7 + 3) and $FF;
          PutBE32(Result, lPos, AEvents[lI].StartBlock);
          PutBE32(Result, lPos + 4, AEvents[lI].EndBlock);
          PutBE32(Result, lPos + 8, AEvents[lI].OffsetBlock);
          PutBE16(Result, lPos + 20, AEvents[lI].TakeId);
          lPos := lPos + 64;
        end;
    end;
end;

function Ev(ATrack, AVTrack: Integer; AStart, AEnd, AOffset: Int64; ATake: Integer): TTestEvent;
begin
  Result.Track := ATrack;
  Result.VTrack := AVTrack;
  Result.StartBlock := AStart;
  Result.EndBlock := AEnd;
  Result.OffsetBlock := AOffset;
  Result.TakeId := ATake;
end;

procedure TestParse;
var
  lBuf, lSwapped: TBytes;
  lList: TVsEventList;
begin
  Check('VS-1680 heeft 16 tracks', VsEventTrackCount(vmVS1680) = 16);
  Check('VS-1880 heeft 18 tracks', VsEventTrackCount(vmVS1880) = 18);
  Check('VS-880 niet ondersteund', not VsEventListSupported(vmVS880));
  Check('VS-2480 niet ondersteund', not VsEventListSupported(vmVS2480));
  Check('takenaam', VsTakeBaseName($1DF) = 'TAKE01DF');

  lBuf := BuildEventList(18, 3, [Ev(1, 1, 0, 100, 0, 1), Ev(1, 1, 200, 300, 50, 2),
    Ev(3, 7, 10, 20, 5, $1DF), Ev(18, 16, 1000, 1010, 0, $FFFF)]);
  lList := ParseVsEventList(lBuf, vmVS1880);
  Check('VS-1880 lijst geldig', lList.Valid);
  Check('niet omgewisseld', not lList.Swapped);
  Check('3 phrases', lList.Phrases = 3);
  Check('3 V-tracks met events', Length(lList.VTracks) = 3);
  if Length(lList.VTracks) = 3 then
  begin
    Check('eerste is 1-1', (lList.VTracks[0].Track = 1) and (lList.VTracks[0].VTrack = 1));
    Check('1-1 heeft 2 events', Length(lList.VTracks[0].Events) = 2);
    Check('tweede event 1-1', (lList.VTracks[0].Events[1].StartBlock = 200) and
      (lList.VTracks[0].Events[1].EndBlock = 300) and (lList.VTracks[0].Events[1].OffsetBlock = 50) and
      (lList.VTracks[0].Events[1].TakeId = 2));
    Check('tweede is 3-7', (lList.VTracks[1].Track = 3) and (lList.VTracks[1].VTrack = 7));
    Check('take 01DF', lList.VTracks[1].Events[0].TakeId = $1DF);
    Check('laatste is 18-16', (lList.VTracks[2].Track = 18) and (lList.VTracks[2].VTrack = 16));
    Check('take FFFF', lList.VTracks[2].Events[0].TakeId = $FFFF);
    Check('einde 1-1', VsVTrackEndBlock(lList.VTracks[0]) = 300);
  end;

  lSwapped := Copy(lBuf, 0, Length(lBuf));
  SwapBytePairs(lSwapped, Length(lSwapped));
  lList := ParseVsEventList(lSwapped, vmVS1880);
  Check('omgewisselde lijst geldig', lList.Valid and lList.Swapped and (Length(lList.VTracks) = 3));

  { Een VS-1880-lijst als VS-1680 lezen: er blijven 2 tracks over, maar dat is niet te zien;
    wel moet een VS-1680-lijst als VS-1880 mislukken (te kort). }
  lBuf := BuildEventList(16, 0, [Ev(16, 16, 5, 6, 0, 1)]);
  lList := ParseVsEventList(lBuf, vmVS1680);
  Check('VS-1680 lijst geldig', lList.Valid and (Length(lList.VTracks) = 1) and
    (lList.VTracks[0].Track = 16));
  lList := ParseVsEventList(lBuf, vmVS1880);
  Check('VS-1680 lijst als VS-1880 ongeldig', not lList.Valid);
  lList := ParseVsEventList(lBuf, vmVS880);
  Check('VS-880 altijd ongeldig', not lList.Valid);

  lBuf := BuildEventList(16, 0, [Ev(2, 2, 50, 40, 0, 1)]);
  Check('einde voor begin ongeldig', not ParseVsEventList(lBuf, vmVS1680).Valid);
  lBuf := BuildEventList(16, 0, [Ev(2, 2, 10, 40, 0, 1)]);
  SetLength(lBuf, Length(lBuf) - 1);
  Check('afgekapt ongeldig', not ParseVsEventList(lBuf, vmVS1680).Valid);
  SetLength(lBuf, 10);
  Check('te kort ongeldig', not ParseVsEventList(lBuf, vmVS1680).Valid);
  Check('leeg ongeldig', not ParseVsEventList(nil, vmVS1680).Valid);
end;

procedure TestFind;
var
  lSub: string;
begin
  lSub := gDir + 'find' + PathDelim;
  ForceDirectories(lSub);
  WriteBytes(lSub + 'SONG.VR6', nil);
  WriteBytes(lSub + 'EVENTLST.VR6', nil);
  WriteBytes(lSub + 'take01df.vr6', nil);
  WriteBytes(lSub + 'TAKE0002.VR6', nil);
  WriteBytes(lSub + 'TAKE0003.WAV', nil);
  Check('EVENTLST gevonden', SameText(ExtractFileName(FindVsEventListFile(lSub + 'SONG.VR6')), 'EVENTLST.VR6'));
  Check('take met kleine letters gevonden', SameText(ExtractFileName(FindVsTakeFile(lSub, $1DF)), 'take01df.vr6'));
  Check('take 2 gevonden', SameText(ExtractFileName(FindVsTakeFile(lSub, 2)), 'TAKE0002.VR6'));
  Check('WAV is geen take', FindVsTakeFile(lSub, 3) = '');
  Check('ontbrekende take', FindVsTakeFile(lSub, 4) = '');
  Check('eerste take', SameText(ExtractFileName(FindFirstVsTakeFile(lSub + 'SONG.VR6')), 'TAKE0002.VR6'));
  Check('geen EVENTLST in lege map', FindVsEventListFile(gDir + 'nergens' + PathDelim + 'x.vr6') = '');
end;

{ ---- Opname lezen vanaf een blok ---- }

{ Ruis als RDAC-bytes: elke modus decodeert dat tot iets vast, en dat is genoeg om te vergelijken. }
function NoiseBytes(ACount: Integer; ASeed: Cardinal): TBytes;
var
  lI: Integer;
  lX: Cardinal;
begin
  SetLength(Result, ACount);
  lX := ASeed;
  for lI := 0 to ACount - 1 do
  begin
    lX := lX * 1103515245 + 12345;
    Result[lI] := (lX shr 16) and $FF;
  end;
end;

{ Zet AFile in zijn geheel om met uRdacConvert en geeft de samples als 24 bit (tekenuitgebreid). }
function FullDecode(const AFile: string; const AOpt: TRdacConvertOptions): TBytes;
var
  lOpt: TRdacConvertOptions;
  lWav: TBytes;
begin
  lOpt := AOpt;
  lOpt.BitDepth := 24;
  ConvertRdacFile(AFile, gDir + 'full.wav', lOpt);
  lWav := ReadBytes(gDir + 'full.wav');
  Result := Copy(lWav, WAV_HEADER_BYTES, Length(lWav) - WAV_HEADER_BYTES);
end;

{ Het blok ABlock van het hele bestand vergelijken met wat de reader na Seek geeft. }
function SameBlock(const AFull: TBytes; ABlock: Int64; AMode: TRdacMode;
  const ASamples: TRdacSamples; ACount: Integer): Boolean;
var
  lBuf: TBytes;
  lPos, lI: Integer;
  lBase: Int64;
begin
  SetLength(lBuf, ACount * 3);
  lPos := 0;
  WavPackSamples(ASamples, ACount, cRdacModeInfo[AMode].NativeBits, 24, lBuf, lPos);
  lBase := ABlock * RDAC_BLOCK_SAMPLES * cRdacModeInfo[AMode].Channels * 3;
  Result := lBase + lPos <= Length(AFull);
  if Result then
    for lI := 0 to lPos - 1 do
      if lBuf[lI] <> AFull[lBase + lI] then
      begin
        Result := False;
        Exit;
      end;
end;

procedure TestReaderMode(AMode: TRdacMode; ACluster: TRdacClusterSize; ASwapped: Boolean);
var
  lOpt: TRdacConvertOptions;
  lFile, lName: string;
  lFull: TBytes;
  lReader: TRdacBlockReader;
  lSamples: TRdacSamples;
  lCount, lI, lK: Integer;
  lOk: Boolean;
  lBlocks: array[0..6] of Int64;
begin
  lOpt := RdacDefaultOptions(AMode);
  lOpt.Cluster := ACluster;
  lOpt.Swapped := ASwapped;
  lName := Format('%s %d%s', [RdacModeName(AMode), Ord(ACluster), BoolToStr(ASwapped, ' swapped', '')]);
  lFile := gDir + 'reader.bin';
  { Meer dan twee clusters van 64K, zodat de opvulling meedoet. }
  WriteBytes(lFile, NoiseBytes(150000, Ord(AMode) * 7 + Ord(ACluster) + 1));
  lFull := FullDecode(lFile, lOpt);
  lReader := TRdacBlockReader.Create(lFile, lOpt);
  try
    Check(lName + ': aantal blokken', lReader.TotalBlocks * RDAC_BLOCK_SAMPLES *
      cRdacModeInfo[AMode].Channels * 3 = Length(lFull));
    { Achter elkaar lezen. }
    lOk := True;
    for lI := 0 to lReader.TotalBlocks - 1 do
      if not lReader.ReadBlock(lSamples, lCount) or
        not SameBlock(lFull, lI, AMode, lSamples, lCount) then
      begin
        lOk := False;
        Break;
      end;
    Check(lName + ': achter elkaar gelijk aan het hele bestand', lOk);
    Check(lName + ': na het eind False', not lReader.ReadBlock(lSamples, lCount) and (lCount = 0));
    { Springen, ook terug en over clustergrenzen. }
    lBlocks[0] := 1000; lBlocks[1] := 5; lBlocks[2] := lReader.TotalBlocks - 1;
    lBlocks[3] := 2729; lBlocks[4] := 2730; lBlocks[5] := 0; lBlocks[6] := 5461;
    lOk := True;
    for lK := 0 to High(lBlocks) do
    begin
      if lBlocks[lK] >= lReader.TotalBlocks then
        Continue;
      lReader.Seek(lBlocks[lK]);
      for lI := 0 to 2 do
      begin
        if lBlocks[lK] + lI >= lReader.TotalBlocks then
          Break;
        if not lReader.ReadBlock(lSamples, lCount) or
          not SameBlock(lFull, lBlocks[lK] + lI, AMode, lSamples, lCount) then
          lOk := False;
      end;
    end;
    Check(lName + ': Seek gelijk aan het hele bestand', lOk);
    lReader.Seek(lReader.TotalBlocks + 10);
    Check(lName + ': Seek voorbij het eind', not lReader.ReadBlock(lSamples, lCount));
  finally
    lReader.Free;
  end;
end;

procedure TestReader;
var
  lMode: TRdacMode;
begin
  for lMode := Low(TRdacMode) to High(TRdacMode) do
    TestReaderMode(lMode, csK32, False);
  TestReaderMode(rmMT2, csK64, False);
  TestReaderMode(rmM24, csK64, False);
  TestReaderMode(rmMTP, csK32, True);
  TestReaderMode(rmMT2, csK32, True);
end;

{ ---- V-track export ---- }

{ Een M16-opname waarin sample n de waarde ABase + n heeft (big-endian), zodat elke positie te
  herkennen is. }
procedure WriteM16Take(const AFile: string; ABlocks, ABase: Integer);
var
  lBuf: TBytes;
  lI, lV: Integer;
begin
  SetLength(lBuf, ABlocks * 32);
  for lI := 0 to ABlocks * 16 - 1 do
  begin
    lV := ABase + lI;
    lBuf[lI * 2] := (lV shr 8) and $FF;
    lBuf[lI * 2 + 1] := lV and $FF;
  end;
  WriteBytes(AFile, lBuf);
end;

{ Sample AFrame uit de data van een 16-bit mono WAV. }
function WavSample16(const AWav: TBytes; AFrame: Int64): Integer;
var
  lP: Int64;
begin
  lP := WAV_HEADER_BYTES + AFrame * 2;
  Result := SmallInt(AWav[lP] or (AWav[lP + 1] shl 8));
end;

function VTrack(ATrack, AVTrack: Integer; const AEvents: array of TTestEvent): TVsVTrack;
var
  lI: Integer;
begin
  Result.Track := ATrack;
  Result.VTrack := AVTrack;
  SetLength(Result.Events, Length(AEvents));
  for lI := 0 to High(AEvents) do
  begin
    Result.Events[lI].StartBlock := AEvents[lI].StartBlock;
    Result.Events[lI].EndBlock := AEvents[lI].EndBlock;
    Result.Events[lI].OffsetBlock := AEvents[lI].OffsetBlock;
    Result.Events[lI].TakeId := AEvents[lI].TakeId;
  end;
end;

type
  TCanceller = class
    Calls: Integer;
    procedure Progress(AFraction: Double; var ACancel: Boolean);
  end;

procedure TCanceller.Progress(AFraction: Double; var ACancel: Boolean);
begin
  Inc(Calls);
  ACancel := True;
end;

procedure TestExport;
var
  lSub, lOut: string;
  lOpt: TRdacConvertOptions;
  lTrack: TVsVTrack;
  lRes: TVsVTrackResult;
  lWav: TBytes;
  lOk: Boolean;
  lI: Integer;
  lCanceller: TCanceller;
begin
  lSub := gDir + 'song' + PathDelim;
  ForceDirectories(lSub);
  WriteM16Take(lSub + 'TAKE0001.VR6', 100, 1000);
  WriteM16Take(lSub + 'TAKE00A2.VR6', 50, 20000);
  lOpt := RdacDefaultOptions(rmM16);
  lOut := gDir + 'vtrack.wav';

  Check('label', VsVTrackLabel(VTrack(3, 7, [])) = 'TR03-V07');

  { Bewust niet op volgorde: take 2 op blok 30..40 vanaf blok 5, take 1 op blok 10..20 vanaf 2. }
  lTrack := VTrack(3, 7, [Ev(3, 7, 30, 40, 5, $A2), Ev(3, 7, 10, 20, 2, 1)]);
  lRes := ExportVsVTrack(lTrack, lSub, lOpt, lOut);
  lWav := ReadBytes(lOut);
  Check('export: geen waarschuwingen', lRes.Warnings = '');
  Check('export: lengte tot het laatste einde', lRes.Frames = 40 * 16);
  Check('export: bestandsgrootte', Length(lWav) = WAV_HEADER_BYTES + 40 * 16 * 2);
  Check('export: samplefrequentie', (lWav[24] or (lWav[25] shl 8)) = 44100);
  lOk := True;
  for lI := 0 to 10 * 16 - 1 do
    if WavSample16(lWav, lI) <> 0 then lOk := False;
  Check('export: stilte voor het eerste event', lOk);
  Check('export: event 1 begint op offset 2', WavSample16(lWav, 10 * 16) = 1000 + 2 * 16);
  Check('export: event 1 laatste sample', WavSample16(lWav, 20 * 16 - 1) = 1000 + 12 * 16 - 1);
  Check('export: stilte tussen events', (WavSample16(lWav, 20 * 16) = 0) and (WavSample16(lWav, 30 * 16 - 1) = 0));
  Check('export: event 2 begint op offset 5', WavSample16(lWav, 30 * 16) = 20000 + 5 * 16);
  Check('export: event 2 laatste sample', WavSample16(lWav, 40 * 16 - 1) = 20000 + 15 * 16 - 1);

  { 24 bit en een andere samplefrequentie. }
  lOpt.BitDepth := 24;
  lOpt.SampleRate := 48000;
  lRes := ExportVsVTrack(lTrack, lSub, lOpt, lOut);
  lWav := ReadBytes(lOut);
  Check('export 24 bit: grootte', Length(lWav) = WAV_HEADER_BYTES + 40 * 16 * 3);
  Check('export 24 bit: sample', (lWav[WAV_HEADER_BYTES + 10 * 16 * 3 + 1] or
    (lWav[WAV_HEADER_BYTES + 10 * 16 * 3 + 2] shl 8)) = 1000 + 2 * 16);
  Check('export 24 bit: samplefrequentie', (lWav[24] or (lWav[25] shl 8)) = 48000);
  lOpt := RdacDefaultOptions(rmM16);

  { Overlap: het tweede event begint in het eerste en verliest zijn begin. }
  lTrack := VTrack(1, 1, [Ev(1, 1, 0, 10, 0, 1), Ev(1, 1, 5, 15, 0, $A2)]);
  lRes := ExportVsVTrack(lTrack, lSub, lOpt, lOut);
  lWav := ReadBytes(lOut);
  Check('overlap: eerste event loopt door', WavSample16(lWav, 10 * 16 - 1) = 1000 + 10 * 16 - 1);
  Check('overlap: tweede event gaat verder op zijn eigen tijd', WavSample16(lWav, 10 * 16) = 20000 + 5 * 16);
  Check('overlap: lengte', lRes.Frames = 15 * 16);

  { Ontbrekende opname en een opname die te kort is. }
  lTrack := VTrack(2, 4, [Ev(2, 4, 0, 5, 0, $77), Ev(2, 4, 5, 15, 45, $A2)]);
  lRes := ExportVsVTrack(lTrack, lSub, lOpt, lOut);
  lWav := ReadBytes(lOut);
  Check('ontbrekend: waarschuwing', Pos('TAKE0077 is missing', lRes.Warnings) > 0);
  Check('te kort: waarschuwing', Pos('TAKE00A2 is shorter', lRes.Warnings) > 0);
  Check('ontbrekend: stilte', WavSample16(lWav, 2 * 16) = 0);
  Check('te kort: eerst geluid', WavSample16(lWav, 5 * 16) = 20000 + 45 * 16);
  Check('te kort: daarna stilte', WavSample16(lWav, 10 * 16) = 0);
  Check('te kort: volle lengte', Length(lWav) = WAV_HEADER_BYTES + 15 * 16 * 2);

  { Annuleren verwijdert het bestand. }
  WriteM16Take(lSub + 'TAKE0003.VR6', 20000, 0);
  lTrack := VTrack(1, 2, [Ev(1, 2, 0, 20000, 0, 3)]);
  lCanceller := TCanceller.Create;
  try
    lRes := ExportVsVTrack(lTrack, lSub, lOpt, lOut, lCanceller.Progress);
    Check('annuleren gemeld', lRes.Cancelled and (lCanceller.Calls >= 1));
    Check('annuleren verwijdert het bestand', not FileExists(lOut));
  finally
    lCanceller.Free;
  end;
end;

{ Een gecomprimeerde opname: wat de export uit het midden haalt, moet gelijk zijn aan dezelfde
  plek in de omzetting van het hele bestand. }
procedure TestExportCompressed;
var
  lSub, lOut: string;
  lOpt: TRdacConvertOptions;
  lFull, lWav: TBytes;
  lRes: TVsVTrackResult;
  lOk: Boolean;
  lI: Integer;
begin
  lSub := gDir + 'mtp' + PathDelim;
  ForceDirectories(lSub);
  WriteBytes(lSub + 'TAKE0010.VR5', NoiseBytes(16 * 3000, 99));
  lOpt := RdacDefaultOptions(rmMTP);
  lFull := FullDecode(lSub + 'TAKE0010.VR5', lOpt);
  lOut := gDir + 'mtp.wav';
  lRes := ExportVsVTrack(VTrack(1, 1, [Ev(1, 1, 100, 600, 1234, $10)]), lSub, lOpt, lOut);
  lWav := ReadBytes(lOut);
  Check('MTP: geen waarschuwingen', lRes.Warnings = '');
  Check('MTP: grootte', Length(lWav) = WAV_HEADER_BYTES + 600 * 16 * 3);
  lOk := True;
  for lI := 0 to 500 * 16 * 3 - 1 do
    if lWav[WAV_HEADER_BYTES + 100 * 16 * 3 + lI] <> lFull[1234 * 16 * 3 + lI] then
    begin
      lOk := False;
      Break;
    end;
  Check('MTP: stuk uit het midden gelijk aan het hele bestand', lOk);
end;

begin
  gDir := IncludeTrailingPathDelimiter(GetTempDir) + 'vseventlist' + PathDelim;
  ForceDirectories(gDir);
  TestParse;
  TestFind;
  TestReader;
  TestExport;
  TestExportCompressed;
  Writeln(Format('%d checks, %d failed', [gChecks, gFails]));
  if gFails > 0 then
    Halt(1);
end.
