unit uVsSongInfo;

{$IFDEF FPC}
  {$MODE Delphi}
{$ENDIF}

{ Leest de SONG-gegevens van een Roland VS-recorder: model, songnaam, samplefrequentie en
  opslagmodus. Dat staat in het bestand SONG.Vxx in dezelfde map als de audiobestanden.
  Werkt op bytes; alleen FindVsSongFile kijkt in een map. Geen UI. }

interface

uses
{$IFDEF FPC}
  SysUtils, Classes,
{$ELSE}
  System.SysUtils, System.Classes,
{$ENDIF}
  uRdacTypes;

type
  { ModeSupported is False bij een modus die we niet kunnen omzetten (LIV, LV2) of onbekend. }
  TVsSongInfo = record
    Valid: Boolean;
    Swapped: Boolean;
    Model: TVsModel;
    SongName: string;
    SampleRate: Integer;
    ModeCode: Integer;
    Mode: TRdacMode;
    ModeSupported: Boolean;
  end;

{ Samplefrequentie bij de code uit het SONG-bestand (0..5). }
function VsSampleRateFromCode(ACode: Integer): Integer;
{ Zet de modus-code uit het SONG-bestand om. Geeft False voor LIV (2), LV2 (6) en onbekende codes. }
function RdacModeFromSongCode(ACode: Integer; out AMode: TRdacMode): Boolean;
{ Leest een SONG-bestand uit bytes. Klopt het niet zoals het er staat, dan wordt het met
  omgewisselde bytepaartjes nog eens geprobeerd (Swapped = True). Valid = False als het geen
  SONG-bestand lijkt. }
function ParseVsSong(const ABuf: TBytes): TVsSongInfo;
{ Zoekt in de map van een audiobestand een bestand SONG.V?? en geeft de volledige naam,
  of een lege string. }
function FindVsSongFile(const AAudioFile: string): string;

implementation

uses
  uByteSwap;

function VsSampleRateFromCode(ACode: Integer): Integer;
begin
  case ACode of
    0: Result := 48000;
    1: Result := 44100;
    2: Result := 32000;
    3: Result := 96000;
    4: Result := 88200;
  else
    Result := 64000;
  end;
end;

function RdacModeFromSongCode(ACode: Integer; out AMode: TRdacMode): Boolean;
begin
  Result := True;
  case ACode of
    0: AMode := rmMT1;
    1: AMode := rmMT2;
    3: AMode := rmM16;
    4: AMode := rmCDR;
    5: AMode := rmMTP;
    7: AMode := rmVSR;
    8: AMode := rmM24;
  else
    AMode := rmMTP;
    Result := False;
  end;
end;

{ Probeert de bytes zoals ze zijn. }
function TryParse(const ABuf: TBytes; out AInfo: TVsSongInfo): Boolean;
var
  lNameAt, lRateAt, lI: Integer;
  lName: string;
begin
  Result := False;
  FillChar(AInfo, SizeOf(AInfo), 0);
  AInfo.Model := vmUnknown;
  if Length(ABuf) < 24 then
    Exit;
  if (ABuf[0] < 1) or (ABuf[0] > Ord(High(TVsModel))) then
    Exit;
  AInfo.Model := TVsModel(ABuf[0]);
  if AInfo.Model = vmVS2480 then
  begin
    lNameAt := 10;
    lRateAt := 22;
  end
  else
  begin
    lNameAt := 6;
    lRateAt := 18;
  end;
  if (ABuf[lRateAt] > 5) or (ABuf[lRateAt + 1] > 8) then
    Exit;
  lName := '';
  for lI := 0 to 11 do
    if (ABuf[lNameAt + lI] >= 32) and (ABuf[lNameAt + lI] < 127) then
      lName := lName + Chr(ABuf[lNameAt + lI])
    else if ABuf[lNameAt + lI] <> 0 then
      Exit;
  AInfo.SongName := Trim(lName);
  AInfo.SampleRate := VsSampleRateFromCode(ABuf[lRateAt]);
  AInfo.ModeCode := ABuf[lRateAt + 1];
  AInfo.ModeSupported := RdacModeFromSongCode(AInfo.ModeCode, AInfo.Mode);
  AInfo.Valid := True;
  Result := True;
end;

function ParseVsSong(const ABuf: TBytes): TVsSongInfo;
var
  lCopy: TBytes;
begin
  if TryParse(ABuf, Result) then
    Exit;
  lCopy := Copy(ABuf, 0, Length(ABuf));
  SwapBytePairs(lCopy, Length(lCopy));
  if TryParse(lCopy, Result) then
    Result.Swapped := True;
end;

function FindVsSongFile(const AAudioFile: string): string;
var
  lDir: string;
  lRec: TSearchRec;
  lExt: string;
begin
  Result := '';
  lDir := ExtractFilePath(ExpandFileName(AAudioFile));
  if FindFirst(lDir + '*', faAnyFile and not faDirectory, lRec) = 0 then
  try
    repeat
      lExt := UpperCase(ExtractFileExt(lRec.Name));
      if (UpperCase(ChangeFileExt(lRec.Name, '')) = 'SONG') and (Copy(lExt, 1, 2) = '.V') then
      begin
        Result := lDir + lRec.Name;
        Exit;
      end;
    until FindNext(lRec) <> 0;
  finally
    FindClose(lRec);
  end;
end;

end.
