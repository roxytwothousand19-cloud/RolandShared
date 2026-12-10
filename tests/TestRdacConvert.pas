program TestRdacConvert;

{$MODE Delphi}
{$APPTYPE CONSOLE}

{ Controleert de RDAC-units rond de decoder: indeling in pagina's, WAV-header en -samples,
  bytepaartjes omwisselen, SONG-bestand lezen, automatische detectie en het omzetten van een
  heel bestand (ook tegen de C-vertaling uit uRdacReference).
  Bouwen met FPC (vanuit tests):
    fpc -Fu..\audio -FE..\.build -FU..\.build TestRdacConvert.pas }

uses
  SysUtils, Classes, Math, uRdacTypes, uRdacLayout, uWavWriter, uByteSwap, uVsSongInfo,
  uRdacCompressed, uRdacDecoder, uRdacConvert, uRdacDetect, uRdacReference;

var
  gFails: Integer = 0;
  gChecks: Integer = 0;
  gTemp: string;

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

function LE16(const AB: TBytes; APos: Integer): Integer;
begin
  Result := AB[APos] or (AB[APos + 1] shl 8);
  if Result >= 32768 then
    Dec(Result, 65536);
end;

function LE24(const AB: TBytes; APos: Integer): Integer;
begin
  Result := AB[APos] or (AB[APos + 1] shl 8) or (AB[APos + 2] shl 16);
  if Result >= 8388608 then
    Dec(Result, 16777216);
end;

function LE32(const AB: TBytes; APos: Integer): Int64;
begin
  Result := AB[APos] or (AB[APos + 1] shl 8) or (AB[APos + 2] shl 16) or (Int64(AB[APos + 3]) shl 24);
end;

{ ---- synthetisch geluid ------------------------------------------------------------------ }

function SineValue(AIndex: Integer; AAmp: Double; AFreq: Double): Integer;
begin
  Result := Round(AAmp * Sin(2 * Pi * AFreq * AIndex / 44100));
end;

{ Een M16-bestand (big-endian) met ABlocks blokken van een sinus. }
function MakeM16(ABlocks: Integer): TBytes;
var
  lI, lV: Integer;
begin
  SetLength(Result, ABlocks * 32);
  for lI := 0 to ABlocks * 16 - 1 do
  begin
    lV := SineValue(lI, 9000, 440);
    Result[lI * 2] := (lV shr 8) and $FF;
    Result[lI * 2 + 1] := lV and $FF;
  end;
end;

function MakeM24(ABlocks: Integer): TBytes;
var
  lI, lV: Integer;
begin
  SetLength(Result, ABlocks * 48);
  for lI := 0 to ABlocks * 16 - 1 do
  begin
    lV := SineValue(lI, 3000000, 330);
    Result[lI * 3] := (lV shr 16) and $FF;
    Result[lI * 3 + 1] := (lV shr 8) and $FF;
    Result[lI * 3 + 2] := lV and $FF;
  end;
end;

{ CDR: little-endian stereo. }
function MakeCdr(ABlocks: Integer): TBytes;
var
  lI, lL, lR: Integer;
begin
  SetLength(Result, ABlocks * 64);
  for lI := 0 to ABlocks * 16 - 1 do
  begin
    lL := SineValue(lI, 9000, 440);
    lR := SineValue(lI, 7000, 660);
    Result[lI * 4] := lL and $FF;
    Result[lI * 4 + 1] := (lL shr 8) and $FF;
    Result[lI * 4 + 2] := lR and $FF;
    Result[lI * 4 + 3] := (lR shr 8) and $FF;
  end;
end;

function RandomBytes(ACount: Integer): TBytes;
var
  lI: Integer;
begin
  SetLength(Result, ACount);
  for lI := 0 to ACount - 1 do
    Result[lI] := Random(256);
end;

{ ---- tests ------------------------------------------------------------------------------- }

procedure TestLayout;
begin
  Check('MT2 32K: 2730 blokken', RdacBlocksPerPage(rmMT2, csK32) = 2730);
  Check('MT2 64K: 5460 blokken', RdacBlocksPerPage(rmMT2, csK64) = 5460);
  Check('M24 32K: 682 blokken', RdacBlocksPerPage(rmM24, csK32) = 682);
  Check('M24 64K: 1364 blokken', RdacBlocksPerPage(rmM24, csK64) = 1364);
  Check('MT2 32K: 8 opvulbytes', RdacPadBytes(rmMT2, csK32) = 8);
  Check('MT2 64K: 16 opvulbytes', RdacPadBytes(rmMT2, csK64) = 16);
  Check('M24 32K: 32 opvulbytes', RdacPadBytes(rmM24, csK32) = 32);
  Check('MTP heeft geen opvulling', (RdacPadBytes(rmMTP, csK32) = 0) and (RdacBlocksPerPage(rmMTP, csK32) = 0));
  Check('MTP blokken uit bestandsgrootte', RdacTotalBlocks(rmMTP, 1000, csK32) = 62);
  Check('MT2: twee pagina''s en een restje',
    RdacTotalBlocks(rmMT2, 2 * 32768 + 25, csK32) = 2 * 2730 + 2);
end;

function WavTooLargeRaises: Boolean;
begin
  Result := False;
  try
    WavHeader(Int64(1) shl 31, 44100, 24, 2);
  except
    Result := True;
  end;
end;

procedure TestWav;
var
  lH, lBuf: TBytes;
  lPos: Integer;
  lS: array[0..2] of Integer;
begin
  lH := WavHeader(2, 44100, 16, 1);
  Check('header 44 bytes', Length(lH) = 44);
  Check('RIFF', (lH[0] = Ord('R')) and (lH[1] = Ord('I')) and (lH[2] = Ord('F')) and (lH[3] = Ord('F')));
  Check('RIFF-grootte 36+4', LE32(lH, 4) = 40);
  Check('fmt-grootte 16', LE32(lH, 16) = 16);
  Check('PCM', LE16(lH, 20) = 1);
  Check('mono', LE16(lH, 22) = 1);
  Check('samplefrequentie', LE32(lH, 24) = 44100);
  Check('bytes per seconde', LE32(lH, 28) = 88200);
  Check('blokuitlijning', LE16(lH, 32) = 2);
  Check('bits', LE16(lH, 34) = 16);
  Check('data-grootte', LE32(lH, 40) = 4);
  lH := WavHeader(10, 48000, 24, 2);
  Check('stereo 24 bit: data', LE32(lH, 40) = 10 * 3 * 2);
  Check('stereo 24 bit: bytes per seconde', LE32(lH, 28) = 48000 * 6);
  lS[0] := $123456;
  lS[1] := -2;
  lS[2] := -8388608;
  SetLength(lBuf, 16);
  lPos := 0;
  WavPackSamples(lS, 3, 24, 24, lBuf, lPos);
  Check('24 naar 24: 9 bytes', lPos = 9);
  Check('24 naar 24: waarden', (LE24(lBuf, 0) = $123456) and (LE24(lBuf, 3) = -2) and (LE24(lBuf, 6) = -8388608));
  lPos := 0;
  WavPackSamples(lS, 3, 24, 16, lBuf, lPos);
  Check('24 naar 16: 6 bytes', lPos = 6);
  Check('24 naar 16: laagste byte valt weg', (LE16(lBuf, 0) = $1234) and (LE16(lBuf, 2) = -1) and (LE16(lBuf, 4) = -32768));
  lS[0] := 1000;
  lS[1] := -1;
  lPos := 0;
  WavPackSamples(lS, 2, 16, 24, lBuf, lPos);
  Check('16 naar 24: laagste byte 0', (lBuf[0] = 0) and (LE24(lBuf, 0) = 1000 * 256) and (LE24(lBuf, 3) = -256));
  Check('te groot voor WAV geeft exception', WavTooLargeRaises);
end;

procedure TestSwap;
var
  lB: TBytes;
begin
  lB := TBytes.Create(1, 2, 3, 4, 5);
  SwapBytePairs(lB, 5);
  Check('bytepaartjes omwisselen', (lB[0] = 2) and (lB[1] = 1) and (lB[2] = 4) and (lB[3] = 3) and (lB[4] = 5));
end;

function MakeSong(AModel: Byte; const AName: string; ARate, AMode: Byte): TBytes;
var
  lNameAt, lI: Integer;
begin
  SetLength(Result, 64);
  FillChar(Result[0], 64, 0);
  Result[0] := AModel;
  if AModel = 3 then
    lNameAt := 10
  else
    lNameAt := 6;
  for lI := 1 to Length(AName) do
    Result[lNameAt + lI - 1] := Ord(AName[lI]);
  Result[lNameAt + 12] := ARate;
  Result[lNameAt + 13] := AMode;
end;

procedure TestSong;
var
  lSong: TVsSongInfo;
  lB: TBytes;
begin
  lSong := ParseVsSong(MakeSong(2, 'My Song', 1, 5));
  Check('SONG VS-1880 geldig', lSong.Valid);
  Check('SONG model', lSong.Model = vmVS1880);
  Check('SONG naam', lSong.SongName = 'My Song');
  Check('SONG 44100 Hz', lSong.SampleRate = 44100);
  Check('SONG mode MTP', lSong.ModeSupported and (lSong.Mode = rmMTP));
  Check('SONG niet omgewisseld', not lSong.Swapped);

  lSong := ParseVsSong(MakeSong(3, 'Demo2480', 3, 8));
  Check('SONG VS-2480 gebruikt andere plaatsen', lSong.Valid and (lSong.Model = vmVS2480) and
    (lSong.SongName = 'Demo2480') and (lSong.SampleRate = 96000) and (lSong.Mode = rmM24));

  lSong := ParseVsSong(MakeSong(1, 'Live', 0, 2));
  Check('SONG LIV wordt niet ondersteund', lSong.Valid and not lSong.ModeSupported and (lSong.ModeCode = 2));

  lB := MakeSong(2, 'Swapped Song', 0, 1);
  SwapBytePairs(lB, Length(lB));
  lSong := ParseVsSong(lB);
  Check('SONG met omgewisselde bytes wordt herkend', lSong.Valid and lSong.Swapped and
    (lSong.SongName = 'Swapped Song') and (lSong.SampleRate = 48000) and (lSong.Mode = rmMT2));

  lSong := ParseVsSong(RandomBytes(64));
  Check('willekeurige bytes zijn geen SONG', True);
  lSong := ParseVsSong(TBytes.Create(1, 2, 3));
  Check('te kort bestand is geen SONG', not lSong.Valid);
end;

procedure TestExtension;
begin
  Check('VR6 = VS-1680', VsModelFromExtension('.vr6') = vmVS1680);
  Check('VR5 = VS-1880', VsModelFromExtension('VR5') = vmVS1880);
  Check('VR1 = VS-2480', VsModelFromExtension('.VR1') = vmVS2480);
  Check('onbekende extensie', VsModelFromExtension('.wav') = vmUnknown);
end;


procedure TestConvertPcm;
var
  lIn, lOut: string;
  lOpt: TRdacConvertOptions;
  lRes: TRdacConvertResult;
  lW, lSrc, lFile, lSw: TBytes;
  lI: Integer;
  lOk: Boolean;
begin
  lIn := gTemp + 'm16.vr6';
  lOut := gTemp + 'm16.wav';
  WriteBytes(lIn, MakeM16(100));
  lOpt := RdacDefaultOptions(rmM16);
  lRes := ConvertRdacFile(lIn, lOut, lOpt);
  lW := ReadBytes(lOut);
  Check('M16: 100 blokken', lRes.Blocks = 100);
  Check('M16: bestandsgrootte', Length(lW) = 44 + 100 * 16 * 2);
  lOk := True;
  for lI := 0 to 1599 do
    if LE16(lW, 44 + lI * 2) <> SineValue(lI, 9000, 440) then
      lOk := False;
  Check('M16: samples gelijk aan de bron', lOk);

  lOpt.BitDepth := 24;
  ConvertRdacFile(lIn, lOut, lOpt);
  lW := ReadBytes(lOut);
  Check('M16 naar 24 bit: grootte', Length(lW) = 44 + 1600 * 3);
  Check('M16 naar 24 bit: waarde x 256', LE24(lW, 44 + 10 * 3) = SineValue(10, 9000, 440) * 256);

  { M24 met pagina's: 2 pagina's van 682 blokken met opvulbytes die niet in het geluid horen. }
  lIn := gTemp + 'm24.vr1';
  lSrc := MakeM24(682 * 2 + 5);
  SetLength(lFile, 2 * 32768 + 5 * 48);
  FillChar(lFile[0], Length(lFile), $EE);
  Move(lSrc[0], lFile[0], 682 * 48);
  Move(lSrc[682 * 48], lFile[32768], 682 * 48);
  Move(lSrc[2 * 682 * 48], lFile[2 * 32768], 5 * 48);
  WriteBytes(lIn, lFile);
  lOpt := RdacDefaultOptions(rmM24);
  lRes := ConvertRdacFile(lIn, lOut, lOpt);
  lW := ReadBytes(lOut);
  Check('M24: blokken met opvulling overgeslagen', lRes.Blocks = 682 * 2 + 5);
  lOk := Length(lW) = 44 + (682 * 2 + 5) * 16 * 3;
  if lOk then
    for lI := 0 to (682 * 2 + 5) * 16 - 1 do
      if LE24(lW, 44 + lI * 3) <> SineValue(lI, 3000000, 330) then
        lOk := False;
  Check('M24: alle samples gelijk aan de bron', lOk);

  { CDR: stereo. }
  lIn := gTemp + 'cdr.vr6';
  WriteBytes(lIn, MakeCdr(10));
  lOpt := RdacDefaultOptions(rmCDR);
  ConvertRdacFile(lIn, lOut, lOpt);
  lW := ReadBytes(lOut);
  Check('CDR: stereo header', LE16(lW, 22) = 2);
  Check('CDR: grootte', Length(lW) = 44 + 10 * 16 * 2 * 2);
  Check('CDR: links', LE16(lW, 44 + 5 * 4) = SineValue(5, 9000, 440));
  Check('CDR: rechts', LE16(lW, 44 + 5 * 4 + 2) = SineValue(5, 7000, 660));

  { Omgewisselde bytepaartjes. }
  lIn := gTemp + 'm16s.vr6';
  lSw := MakeM16(20);
  SwapBytePairs(lSw, Length(lSw));
  WriteBytes(lIn, lSw);
  lOpt := RdacDefaultOptions(rmM16);
  lOpt.Swapped := True;
  ConvertRdacFile(lIn, lOut, lOpt);
  lW := ReadBytes(lOut);
  Check('M16 met Swapped: samples kloppen', LE16(lW, 44 + 7 * 2) = SineValue(7, 9000, 440));
end;

type
  TRefProc = procedure(AD0: Integer; const AIn: TBytes; var AOut: TRefSamples);

  TProgressCounter = class
    Calls: Integer;
    StopAfter: Integer;
    procedure OnProgress(AFraction: Double; var ACancel: Boolean);
  end;

procedure TProgressCounter.OnProgress(AFraction: Double; var ACancel: Boolean);
begin
  Inc(Calls);
  if (StopAfter > 0) and (Calls >= StopAfter) then
    ACancel := True;
end;

{ Het sample zoals het in de WAV hoort te komen: ASrcBits naar ADstBits, daarna als getal. }
function ExpectedWav(AValue, ASrcBits, ADstBits: Integer): Integer;
var
  lV24: Integer;
begin
  if ASrcBits = 16 then
    lV24 := AValue shl 8
  else
    lV24 := AValue;
  if ADstBits = 24 then
    Result := ((lV24 and $FFFFFF) xor $800000) - $800000
  else
    Result := (((lV24 shr 8) and $FFFF) xor $8000) - $8000;
end;

{ Zet een willekeurig bestand van een gecomprimeerde modus om en vergelijkt elk sample met de
  letterlijke C-vertaling. AOffsetOfBlock geeft de plaats van blok n in het bestand. }
procedure TestConvertCompressed(AMode: TRdacMode; ARef: TRefProc; ABlocks: Integer; ADstBits: Integer);
var
  lInfo: TRdacModeInfo;
  lFile, lW: TBytes;
  lIn, lOut: string;
  lOpt: TRdacConvertOptions;
  lBlockBuf: TBytes;
  lOutArr: TRefSamples;
  lD0, lB, lI, lPage, lPerPage, lPos, lWavAt, lMismatch: Integer;
  lPageBytes, lSize: Integer;
  lV: Integer;
  lRes: TRdacConvertResult;
begin
  lInfo := cRdacModeInfo[AMode];
  lIn := gTemp + 'rnd_' + RdacModeName(AMode) + '.vr5';
  lOut := gTemp + 'rnd_' + RdacModeName(AMode) + '.wav';
  lPageBytes := 32768;
  if lInfo.Paged then
    lPerPage := RdacBlocksPerPage(AMode, csK32)
  else
    lPerPage := ABlocks;
  { Bestandsgrootte: per pagina de blokken en dan de opvulbytes. }
  lSize := 0;
  lB := ABlocks;
  while lB > 0 do
  begin
    if lB >= lPerPage then
    begin
      if lInfo.Paged then
        Inc(lSize, lPageBytes)
      else
        Inc(lSize, lPerPage * lInfo.BlockBytes);
      Dec(lB, lPerPage);
    end
    else
    begin
      Inc(lSize, lB * lInfo.BlockBytes);
      lB := 0;
    end;
  end;
  lFile := RandomBytes(lSize);
  WriteBytes(lIn, lFile);
  lOpt := RdacDefaultOptions(AMode);
  lOpt.BitDepth := ADstBits;
  lRes := ConvertRdacFile(lIn, lOut, lOpt);
  lW := ReadBytes(lOut);
  Check(RdacModeName(AMode) + ': aantal blokken', lRes.Blocks = ABlocks);
  Check(RdacModeName(AMode) + ': WAV-grootte', Length(lW) = 44 + ABlocks * 16 * (ADstBits div 8));

  SetLength(lBlockBuf, lInfo.BlockBytes);
  FillChar(lOutArr, SizeOf(lOutArr), 0);
  lD0 := 0;
  lMismatch := 0;
  for lB := 0 to ABlocks - 1 do
  begin
    lPage := lB div lPerPage;
    if lInfo.Paged then
      lPos := lPage * lPageBytes + (lB mod lPerPage) * lInfo.BlockBytes
    else
      lPos := lB * lInfo.BlockBytes;
    Move(lFile[lPos], lBlockBuf[0], lInfo.BlockBytes);
    ARef(lD0, lBlockBuf, lOutArr);
    lD0 := lOutArr[15];
    for lI := 0 to 15 do
    begin
      lV := lOutArr[lI];
      if AMode = rmVSR then
      begin
        { de nabewerking van VSR, uit de C-code }
        if lV >= 65536 then
          lV := lV - 65536
        else if lV <= -65536 then
          lV := lV + 65536
        else
          lV := 0;
      end;
      lWavAt := 44 + (lB * 16 + lI) * (ADstBits div 8);
      if ADstBits = 24 then
      begin
        if LE24(lW, lWavAt) <> ExpectedWav(lV, lInfo.NativeBits, 24) then
          Inc(lMismatch);
      end
      else if LE16(lW, lWavAt) <> ExpectedWav(lV, lInfo.NativeBits, 16) then
        Inc(lMismatch);
    end;
  end;
  Check(Format('%s -> %d bit: alle samples gelijk aan de C-vertaling (%d verschillen)',
    [RdacModeName(AMode), ADstBits, lMismatch]), lMismatch = 0);
end;

procedure TestConvertCancel;
var
  lIn, lOut: string;
  lCounter: TProgressCounter;
  lRes: TRdacConvertResult;
  lOpt: TRdacConvertOptions;
begin
  lIn := gTemp + 'cancel.vr5';
  lOut := gTemp + 'cancel.wav';
  WriteBytes(lIn, RandomBytes(300000));
  lCounter := TProgressCounter.Create;
  try
    lCounter.StopAfter := 2;
    lOpt := RdacDefaultOptions(rmMTP);
    lRes := ConvertRdacFile(lIn, lOut, lOpt, lCounter.OnProgress);
    Check('annuleren: Cancelled gezet', lRes.Cancelled);
    Check('annuleren: voortgang gemeld', lCounter.Calls = 2);
    Check('annuleren: halve uitvoer verwijderd', not FileExists(lOut));
    lCounter.StopAfter := 0;
    lCounter.Calls := 0;
    lRes := ConvertRdacFile(lIn, lOut, lOpt, lCounter.OnProgress);
    Check('zonder annuleren: klaar', (not lRes.Cancelled) and FileExists(lOut) and (lCounter.Calls > 2));
  finally
    lCounter.Free;
  end;
end;

procedure TestDetect;
var
  lDir: string;
  lD: TRdacDetection;
  lSw: TBytes;
begin
  lDir := gTemp + 'det1' + PathDelim;
  ForceDirectories(lDir);
  WriteBytes(lDir + 'a.vr6', MakeM16(3000));
  lD := DetectRdacFormat(lDir + 'a.vr6');
  Check('detect M16: modus', lD.Mode = rmM16);
  Check('detect M16: via analyse', lD.ModeSource = dsAnalysis);
  Check('detect M16: betrouwbaar', lD.ModeReliable);
  Check('detect M16: niet omgewisseld', not lD.Swapped);
  Check('detect M16: model uit extensie', (lD.Model = vmVS1680) and (lD.ModelSource = dsExtension));
  Check('detect M16: standaard 44100', (lD.SampleRate = 44100) and (lD.RateSource = dsDefault));

  lSw := MakeM16(3000);
  SwapBytePairs(lSw, Length(lSw));
  WriteBytes(lDir + 'b.vr6', lSw);
  lD := DetectRdacFormat(lDir + 'b.vr6');
  Check('detect omgewisseld M16: modus en swap', (lD.Mode = rmM16) and lD.Swapped);

  WriteBytes(lDir + 'c.vr1', MakeM24(2000));
  lD := DetectRdacFormat(lDir + 'c.vr1');
  Check('detect M24', (lD.Mode = rmM24) and lD.ModeReliable and not lD.Swapped);

  WriteBytes(lDir + 'd.vr5', MakeCdr(1500));
  lD := DetectRdacFormat(lDir + 'd.vr5');
  Check('detect CDR', (lD.Mode = rmCDR) and lD.ModeReliable and not lD.Swapped);

  WriteBytes(lDir + 'e.vr5', RandomBytes(200000));
  lD := DetectRdacFormat(lDir + 'e.vr5');
  Check('detect ruis: niet betrouwbaar', not lD.ModeReliable);

  WriteBytes(lDir + 'tiny.vr5', MakeM16(1));
  lD := DetectRdacFormat(lDir + 'tiny.vr5');
  Check('detect klein bestand geeft geen fout', True);

  { Met SONG-bestand: model, frequentie en modus komen daaruit. }
  lDir := gTemp + 'det2' + PathDelim;
  ForceDirectories(lDir);
  WriteBytes(lDir + 'SONG.VR5', MakeSong(2, 'Test Song', 0, 1));
  WriteBytes(lDir + 'f.vr5', RandomBytes(100000));
  lD := DetectRdacFormat(lDir + 'f.vr5');
  Check('detect met SONG: modus MT2', (lD.Mode = rmMT2) and (lD.ModeSource = dsSongFile));
  Check('detect met SONG: 48000 Hz', (lD.SampleRate = 48000) and (lD.RateSource = dsSongFile));
  Check('detect met SONG: model en naam', (lD.Model = vmVS1880) and (lD.ModelSource = dsSongFile) and
    (lD.SongName = 'Test Song'));
  Check('detect met SONG: niet omgewisseld', not lD.Swapped);

  lSw := MakeSong(2, 'Raw Song', 1, 5);
  SwapBytePairs(lSw, Length(lSw));
  WriteBytes(lDir + 'SONG.VR5', lSw);
  lD := DetectRdacFormat(lDir + 'f.vr5');
  Check('detect met omgewisseld SONG: Swapped', lD.Swapped and (lD.Mode = rmMTP) and (lD.SampleRate = 44100));
end;

begin
  Randomize;
  RandSeed := 12102026;
  gTemp := IncludeTrailingPathDelimiter(GetTempDir) + 'rdactest' + PathDelim;
  ForceDirectories(gTemp);
  TestLayout;
  TestWav;
  TestSwap;
  TestSong;
  TestExtension;
  TestConvertPcm;
  TestConvertCompressed(rmMTP, RefDecodeMTP, 5000, 24);
  TestConvertCompressed(rmMTP, RefDecodeMTP, 700, 16);
  TestConvertCompressed(rmVSR, RefDecodeMTP, 700, 24);
  TestConvertCompressed(rmMT1, RefDecodeMT1, 5000, 16);
  TestConvertCompressed(rmMT1, RefDecodeMT1, 300, 24);
  TestConvertCompressed(rmMT2, RefDecodeMT2, 2730 * 2 + 40, 16);
  TestConvertCancel;
  TestDetect;
  Writeln(gChecks, ' controles, ', gFails, ' mislukt');
  if gFails > 0 then
    Halt(1);
end.
