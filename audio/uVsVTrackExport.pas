unit uVsVTrackExport;

{$IFDEF FPC}
  {$MODE Delphi}
{$ENDIF}

{ Zet een V-track uit de event-lijst (uVsEventList) om naar een WAV-bestand zoals hij in de song
  klinkt: vanaf het begin van de song, stilte waar geen event is, en per event het juiste stuk
  uit de opname (TAKExxxx). Zo liggen alle V-tracks van een song gelijk als je ze in een DAW zet.

  Events worden op begintijd gesorteerd. Overlappen twee events, dan wint de eerdere en begint de
  latere waar de eerdere ophoudt. Ontbreekt een opname of is ze korter dan het event, dan komt er
  stilte en een waarschuwing. Leest en schrijft bestanden maar heeft geen UI; de teksten in
  Warnings zijn voor op het scherm (Engels). }

interface

uses
{$IFDEF FPC}
  SysUtils, Classes,
{$ELSE}
  System.SysUtils, System.Classes,
{$ENDIF}
  uRdacTypes, uRdacConvert, uVsEventList;

type
  TVsVTrackResult = record
    { Lengte van de WAV in samples per kanaal. }
    Frames: Int64;
    Cancelled: Boolean;
    { Een regel per probleem (ontbrekende of te korte opname); leeg als alles klopte. }
    Warnings: string;
  end;

{ Een korte naam voor een V-track, bijvoorbeeld 'TR03-V07'. }
function VsVTrackLabel(const AVTrack: TVsVTrack): string;

{ Schrijft AVTrack als WAV naar AOutFile (een bestaand bestand wordt vervangen). De opnames worden
  in ATakeDir gezocht (FindVsTakeFile) en ontcijferd met AOptions (modus, clustergrootte,
  bytevolgorde, samplefrequentie en bitdiepte van de WAV). Bij annuleren wordt het halve bestand
  verwijderd. Geeft een exception als het uitvoerbestand niet te maken is. }
function ExportVsVTrack(const AVTrack: TVsVTrack; const ATakeDir: string;
  const AOptions: TRdacConvertOptions; const AOutFile: string;
  AProgress: TRdacProgressEvent = nil): TVsVTrackResult;

implementation

uses
  uRdacPatternTypes, uRdacCompressed, uRdacBlockReader, uWavWriter;

const
  { Blokken per schrijfronde. }
  cChunkBlocks = 4096;

function VsVTrackLabel(const AVTrack: TVsVTrack): string;
begin
  Result := Format('TR%.2d-V%.2d', [AVTrack.Track, AVTrack.VTrack]);
end;

{ De events gesorteerd op begintijd (bij gelijke begintijd in de volgorde van het bestand). }
function SortedEvents(const AEvents: TVsEvents): TVsEvents;
var
  lI, lJ: Integer;
  lTmp: TVsEvent;
begin
  Result := Copy(AEvents, 0, Length(AEvents));
  for lI := 1 to High(Result) do
  begin
    lTmp := Result[lI];
    lJ := lI - 1;
    while (lJ >= 0) and (Result[lJ].StartBlock > lTmp.StartBlock) do
    begin
      Result[lJ + 1] := Result[lJ];
      Dec(lJ);
    end;
    Result[lJ + 1] := lTmp;
  end;
end;

type
  { Schrijft blokken naar de WAV en houdt de voortgang bij. }
  TVTrackWriter = class
  private
    FOut: TFileStream;
    FBuf: TBytes;
    FPos: Integer;
    FSrcBits, FDstBits, FChannels: Integer;
    FWritten, FTotal: Int64;
    FProgress: TRdacProgressEvent;
    FCancelled: Boolean;
    procedure Flush;
  public
    constructor Create(AOut: TFileStream; ASrcBits, ADstBits, AChannels: Integer; ATotal: Int64;
      AProgress: TRdacProgressEvent);
    procedure AddBlock(const ASamples: TRdacSamples; ACount: Integer);
    procedure AddSilence(ABlocks: Int64);
    procedure Finish;
    property Cancelled: Boolean read FCancelled;
  end;

constructor TVTrackWriter.Create(AOut: TFileStream; ASrcBits, ADstBits, AChannels: Integer;
  ATotal: Int64; AProgress: TRdacProgressEvent);
begin
  inherited Create;
  FOut := AOut;
  FSrcBits := ASrcBits;
  FDstBits := ADstBits;
  FChannels := AChannels;
  FTotal := ATotal;
  FProgress := AProgress;
  SetLength(FBuf, cChunkBlocks * RDAC_BLOCK_SAMPLES * AChannels * 3);
end;

procedure TVTrackWriter.Flush;
begin
  if FPos > 0 then
    FOut.WriteBuffer(FBuf[0], FPos);
  FPos := 0;
  if Assigned(FProgress) and (FTotal > 0) then
    FProgress(FWritten / FTotal, FCancelled);
end;

procedure TVTrackWriter.AddBlock(const ASamples: TRdacSamples; ACount: Integer);
begin
  WavPackSamples(ASamples, ACount, FSrcBits, FDstBits, FBuf, FPos);
  Inc(FWritten);
  if FPos + RDAC_BLOCK_SAMPLES * FChannels * 3 > Length(FBuf) then
    Flush;
end;

procedure TVTrackWriter.AddSilence(ABlocks: Int64);
var
  lBlockBytes: Integer;
begin
  lBlockBytes := RDAC_BLOCK_SAMPLES * FChannels * (FDstBits div 8);
  while (ABlocks > 0) and not FCancelled do
  begin
    FillChar(FBuf[FPos], lBlockBytes, 0);
    Inc(FPos, lBlockBytes);
    Inc(FWritten);
    Dec(ABlocks);
    if FPos + RDAC_BLOCK_SAMPLES * FChannels * 3 > Length(FBuf) then
      Flush;
  end;
end;

procedure TVTrackWriter.Finish;
begin
  Flush;
end;

function ExportVsVTrack(const AVTrack: TVsVTrack; const ATakeDir: string;
  const AOptions: TRdacConvertOptions; const AOutFile: string;
  AProgress: TRdacProgressEvent): TVsVTrackResult;
var
  lInfo: TRdacModeInfo;
  lEvents: TVsEvents;
  lTotal, lCur, lSkip, lLen, lN: Int64;
  lHeader: TBytes;
  lOut: TFileStream;
  lWriter: TVTrackWriter;
  lReader: TRdacBlockReader;
  lReaderTake, lI, lCount: Integer;
  lTakeFile: string;
  lSamples: TRdacSamples;
  lShort: Boolean;

  procedure Warn(const AText: string);
  begin
    if Result.Warnings <> '' then
      Result.Warnings := Result.Warnings + sLineBreak;
    Result.Warnings := Result.Warnings + AText;
  end;

begin
  if (AOptions.BitDepth <> 16) and (AOptions.BitDepth <> 24) then
    raise Exception.CreateFmt('Unsupported bit depth: %d', [AOptions.BitDepth]);
  lInfo := cRdacModeInfo[AOptions.Mode];
  Result.Frames := 0;
  Result.Cancelled := False;
  Result.Warnings := '';
  lEvents := SortedEvents(AVTrack.Events);
  lTotal := VsVTrackEndBlock(AVTrack);
  lHeader := WavHeader(lTotal * RDAC_BLOCK_SAMPLES, AOptions.SampleRate, AOptions.BitDepth,
    lInfo.Channels);
  FillChar(lSamples, SizeOf(lSamples), 0);
  lReader := nil;
  lReaderTake := -1;
  lOut := TFileStream.Create(AOutFile, fmCreate);
  try
    lOut.WriteBuffer(lHeader[0], Length(lHeader));
    lWriter := TVTrackWriter.Create(lOut, lInfo.NativeBits, AOptions.BitDepth, lInfo.Channels,
      lTotal, AProgress);
    try
      lCur := 0;
      for lI := 0 to High(lEvents) do
      begin
        if lWriter.Cancelled then
          Break;
        if lEvents[lI].StartBlock > lCur then
        begin
          lWriter.AddSilence(lEvents[lI].StartBlock - lCur);
          lCur := lEvents[lI].StartBlock;
        end;
        { Overlap met een eerder event: het begin van dit event valt weg. }
        lSkip := lCur - lEvents[lI].StartBlock;
        lLen := lEvents[lI].EndBlock - lCur;
        if lLen <= 0 then
          Continue;

        if lEvents[lI].TakeId <> lReaderTake then
        begin
          FreeAndNil(lReader);
          lReaderTake := lEvents[lI].TakeId;
          lTakeFile := FindVsTakeFile(ATakeDir, lReaderTake);
          if lTakeFile <> '' then
            lReader := TRdacBlockReader.Create(lTakeFile, AOptions)
          else
            Warn(Format('%s: %s is missing, silence written.',
              [VsVTrackLabel(AVTrack), VsTakeBaseName(lReaderTake)]));
        end;

        if lReader = nil then
          lWriter.AddSilence(lLen)
        else
        begin
          lReader.Seek(lEvents[lI].OffsetBlock + lSkip);
          lShort := False;
          lN := 0;
          while (lN < lLen) and not lWriter.Cancelled do
          begin
            if lReader.ReadBlock(lSamples, lCount) then
              lWriter.AddBlock(lSamples, lCount)
            else
            begin
              lShort := True;
              lWriter.AddSilence(lLen - lN);
              Break;
            end;
            Inc(lN);
          end;
          if lShort then
            Warn(Format('%s: %s is shorter than the event, silence written.',
              [VsVTrackLabel(AVTrack), VsTakeBaseName(lReaderTake)]));
        end;
        lCur := lEvents[lI].EndBlock;
      end;
      lWriter.Finish;
      Result.Cancelled := lWriter.Cancelled;
      Result.Frames := lTotal * RDAC_BLOCK_SAMPLES;
    finally
      lWriter.Free;
      lReader.Free;
    end;
  finally
    lOut.Free;
  end;
  if Result.Cancelled then
    DeleteFile(AOutFile);
end;

end.
