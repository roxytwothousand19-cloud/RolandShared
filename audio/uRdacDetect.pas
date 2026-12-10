unit uRdacDetect;

{$IFDEF FPC}
  {$MODE Delphi}
{$ENDIF}

{ Bepaalt automatisch hoe een RDAC-bestand moet worden omgezet: model, opslagmodus,
  samplefrequentie en of de bytepaartjes zijn omgewisseld. Volgorde van betrouwbaarheid:
    1. het SONG-bestand in dezelfde map (geeft model, modus en samplefrequentie),
    2. de extensie van het bestand (alleen het model),
    3. analyse van de bytes (alleen de modus, zie uRdacAnalyze),
    4. standaardwaarden (MTP, 44100 Hz).
  Leest bestanden maar heeft geen UI. De teksten in Note zijn voor op het scherm (Engels). }

interface

uses
{$IFDEF FPC}
  SysUtils, Classes,
{$ELSE}
  System.SysUtils, System.Classes,
{$ENDIF}
  uRdacTypes;

type
  { Waar een gegeven vandaan komt. }
  TDetectSource = (dsDefault, dsExtension, dsSongFile, dsAnalysis);

  TRdacDetection = record
    Model: TVsModel;
    ModelSource: TDetectSource;
    Mode: TRdacMode;
    ModeSource: TDetectSource;
    { Alleen bij dsAnalysis: False als de analyse niet duidelijk was. }
    ModeReliable: Boolean;
    SampleRate: Integer;
    RateSource: TDetectSource;
    { De bytepaartjes zijn omgewisseld: het bestand komt rechtstreeks van een schijfkopie. }
    Swapped: Boolean;
    SongName: string;
    SongFile: string;
    { Uitleg voor de gebruiker, een regel per punt. }
    Note: string;
  end;

const
  DEFAULT_SAMPLE_RATE = 44100;

{ Het model bij een bestandsextensie (met of zonder punt), bijvoorbeeld 'VR6' = VS-1680.
  vmUnknown als de extensie niet bekend is. }
function VsModelFromExtension(const AExt: string): TVsModel;

{ Bepaalt alles wat te bepalen is voor het audiobestand AFileName. Geeft een exception als het
  bestand niet te lezen is. }
function DetectRdacFormat(const AFileName: string): TRdacDetection;

implementation

uses
  uRdacAnalyze, uVsSongInfo;

function VsModelFromExtension(const AExt: string): TVsModel;
var
  lExt: string;
begin
  lExt := UpperCase(AExt);
  if (lExt <> '') and (lExt[1] = '.') then
    Delete(lExt, 1, 1);
  Result := vmUnknown;
  if lExt = 'VR6' then Result := vmVS1680
  else if lExt = 'VR5' then Result := vmVS1880
  else if lExt = 'VR1' then Result := vmVS2480
  else if lExt = 'VR9' then Result := vmVS880EX
  else if lExt = 'VR7' then Result := vmVS890
  else if lExt = 'VR4' then Result := vmVS840GX
  else if lExt = 'VR8' then Result := vmVS840;
end;

{ Leest tot zes stukjes van 64 KB, gelijkmatig over het bestand, elk op een veelvoud van 64 KB. }
function ReadWindows(const AFileName: string): TRdacWindows;
var
  lStream: TFileStream;
  lSize, lSlots: Int64;
  lCount, lI, lRead: Integer;
  lPos: Int64;
begin
  Result := nil;
  lStream := TFileStream.Create(AFileName, fmOpenRead or fmShareDenyNone);
  try
    lSize := lStream.Size;
    lSlots := lSize div RDAC_ANALYZE_WINDOW;
    if lSlots = 0 then
    begin
      SetLength(Result, 1);
      SetLength(Result[0], lSize);
      if lSize > 0 then
        lStream.ReadBuffer(Result[0][0], lSize);
      Exit;
    end;
    lCount := 6;
    if lSlots < lCount then
      lCount := lSlots;
    SetLength(Result, lCount);
    for lI := 0 to lCount - 1 do
    begin
      lPos := ((lSlots * lI) div lCount) * RDAC_ANALYZE_WINDOW;
      lStream.Position := lPos;
      SetLength(Result[lI], RDAC_ANALYZE_WINDOW);
      lRead := lStream.Read(Result[lI][0], RDAC_ANALYZE_WINDOW);
      SetLength(Result[lI], lRead);
    end;
  finally
    lStream.Free;
  end;
end;

procedure AddNote(var ATarget: string; const ALine: string);
begin
  if ATarget <> '' then
    ATarget := ATarget + sLineBreak;
  ATarget := ATarget + ALine;
end;

function DetectRdacFormat(const AFileName: string): TRdacDetection;
var
  lSong: TVsSongInfo;
  lStream: TFileStream;
  lBuf: TBytes;
  lWindows: TRdacWindows;
  lAnalysis: TRdacAnalysis;
  lModel: TVsModel;
  lGotMode: Boolean;
begin
  Result.Model := vmUnknown;
  Result.ModelSource := dsDefault;
  Result.Mode := rmMTP;
  Result.ModeSource := dsDefault;
  Result.ModeReliable := False;
  Result.SampleRate := DEFAULT_SAMPLE_RATE;
  Result.RateSource := dsDefault;
  Result.Swapped := False;
  Result.SongName := '';
  Result.Note := '';
  lGotMode := False;

  Result.SongFile := FindVsSongFile(AFileName);
  if Result.SongFile <> '' then
  begin
    lStream := TFileStream.Create(Result.SongFile, fmOpenRead or fmShareDenyNone);
    try
      SetLength(lBuf, lStream.Size);
      if Length(lBuf) > 0 then
        lStream.ReadBuffer(lBuf[0], Length(lBuf));
    finally
      lStream.Free;
    end;
    lSong := ParseVsSong(lBuf);
    if lSong.Valid then
    begin
      Result.Model := lSong.Model;
      Result.ModelSource := dsSongFile;
      Result.SampleRate := lSong.SampleRate;
      Result.RateSource := dsSongFile;
      Result.SongName := lSong.SongName;
      Result.Swapped := lSong.Swapped;
      if lSong.ModeSupported then
      begin
        Result.Mode := lSong.Mode;
        Result.ModeSource := dsSongFile;
        lGotMode := True;
      end
      else
        AddNote(Result.Note, Format('The song uses recording mode code %d, which cannot be converted.',
          [lSong.ModeCode]));
      AddNote(Result.Note, Format('Read model, sample rate and mode from %s.',
        [ExtractFileName(Result.SongFile)]));
    end
    else
      AddNote(Result.Note, Format('%s was found but does not look like a song file.',
        [ExtractFileName(Result.SongFile)]));
  end
  else
    AddNote(Result.Note, 'No SONG file found next to the audio file.');

  if Result.ModelSource = dsDefault then
  begin
    lModel := VsModelFromExtension(ExtractFileExt(AFileName));
    if lModel <> vmUnknown then
    begin
      Result.Model := lModel;
      Result.ModelSource := dsExtension;
      AddNote(Result.Note, Format('Model %s taken from the file extension.', [VsModelName(lModel)]));
    end;
  end;

  if not lGotMode then
  begin
    lWindows := ReadWindows(AFileName);
    lAnalysis := RdacAnalyze(lWindows);
    Result.Mode := lAnalysis.Best.Mode;
    Result.ModeSource := dsAnalysis;
    Result.ModeReliable := lAnalysis.Reliable;
    if not Result.Swapped then
      Result.Swapped := lAnalysis.Best.Swapped;
    if lAnalysis.Reliable then
      AddNote(Result.Note, Format('Mode %s guessed by analysing the audio data.',
        [RdacModeName(Result.Mode)]))
    else
      AddNote(Result.Note, Format('Mode guess %s is uncertain: please check the mode.',
        [RdacModeName(Result.Mode)]));
  end;

  if Result.RateSource = dsDefault then
    AddNote(Result.Note, Format('Sample rate not found, using %d Hz.', [Result.SampleRate]));
end;

end.
