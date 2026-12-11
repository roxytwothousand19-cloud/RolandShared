unit uVsEventList;

{$IFDEF FPC}
  {$MODE Delphi}
{$ENDIF}

{ Leest de lijst met events van een song van een Roland VS-recorder: het bestand EVENTLST.Vxx in
  dezelfde map als de audiobestanden. Daarin staat per track en per V-track welke stukken van
  welke opname (TAKExxxx.Vxx) op welke tijd in de song klinken.

  De indeling komt uit de Go-code van Randy Gordon (vs2reaper, https://github.com/randygordon/rdac,
  LGPL) en is daar alleen gebruikt voor de VS-1680 en de VS-1880. Getallen zijn big-endian (nadat
  de bytepaartjes zijn rechtgezet):
    16          uint16  aantal phrases
    18          phrases van 64 bytes (inhoud onbekend, wordt overgeslagen)
    daarna per track (VS-1680: 16, VS-1880: 18) en per V-track (16):
                16 bytes kop (inhoud onbekend), uint16 aantal events, dan per event 64 bytes:
      +0  uint32  begin in de song
      +4  uint32  einde in de song
      +8  uint32  waar in de opname het stuk begint
      +20 uint16  nummer van de opname: bestand TAKE%04X
  Tijden tellen in blokken van 16 samples. De overige bytes van een event zijn onbekend.
  Werkt op bytes; alleen de Find-functies kijken in een map. Geen UI. }

interface

uses
{$IFDEF FPC}
  SysUtils, Classes,
{$ELSE}
  System.SysUtils, System.Classes,
{$ENDIF}
  uRdacTypes;

const
  { Aantal V-tracks per track bij de VS-1680 en de VS-1880. }
  VS_VTRACKS_PER_TRACK = 16;
  VS_PHRASE_BYTES = 64;
  VS_VTRACK_HEADER_BYTES = 16;
  VS_EVENT_BYTES = 64;

type
  { Een stuk van een opname op een V-track. Alle tijden in blokken van 16 samples. }
  TVsEvent = record
    StartBlock: Int64;
    EndBlock: Int64;
    { Waar in de opname het stuk begint. }
    OffsetBlock: Int64;
    TakeId: Integer;
  end;

  TVsEvents = array of TVsEvent;

  { Een V-track met minstens een event. Track en VTrack tellen vanaf 1. }
  TVsVTrack = record
    Track: Integer;
    VTrack: Integer;
    Events: TVsEvents;
  end;

  TVsVTracks = array of TVsVTrack;

  { De gelezen lijst. Valid = False als de bytes niet bij de indeling passen. Swapped = True als
    de bytepaartjes eerst moesten worden omgewisseld. VTracks bevat alleen V-tracks met events,
    in de volgorde van het bestand (track 1 V-track 1, track 1 V-track 2, ...). }
  TVsEventList = record
    Valid: Boolean;
    Swapped: Boolean;
    Model: TVsModel;
    Phrases: Integer;
    VTracks: TVsVTracks;
  end;

{ Aantal tracks in de lijst voor een model: 16 (VS-1680), 18 (VS-1880), anders 0 (indeling
  onbekend). }
function VsEventTrackCount(AModel: TVsModel): Integer;
{ True als de indeling van EVENTLST voor dit model bekend is. }
function VsEventListSupported(AModel: TVsModel): Boolean;
{ Leest een EVENTLST uit bytes voor AModel. Past het niet zoals het er staat, dan wordt het met
  omgewisselde bytepaartjes nog eens geprobeerd (Swapped = True). Valid = False bij een model
  zonder bekende indeling of als de bytes niet passen. }
function ParseVsEventList(const ABuf: TBytes; AModel: TVsModel): TVsEventList;
{ Leest het bestand AFileName en geeft ParseVsEventList. Geeft een exception als het bestand
  niet te lezen is. }
function LoadVsEventList(const AFileName: string; AModel: TVsModel): TVsEventList;
{ Het einde van de laatste event op de V-track, in blokken (0 zonder events). }
function VsVTrackEndBlock(const AVTrack: TVsVTrack): Int64;
{ De naam van een opname zonder extensie, bijvoorbeeld TAKE01DF. }
function VsTakeBaseName(ATakeId: Integer): string;
{ Zoekt in de map van AAnyFile een bestand EVENTLST.V?? en geeft de volledige naam, of een lege
  string. }
function FindVsEventListFile(const AAnyFile: string): string;
{ Zoekt in ADir het audiobestand van opname ATakeId (TAKExxxx met een extensie die met V begint,
  hoofdletters maken niet uit) en geeft de volledige naam, of een lege string. }
function FindVsTakeFile(const ADir: string; ATakeId: Integer): string;
{ Zoekt in de map van AAnyFile het eerste audiobestand TAKExxxx.V?? (op naam gesorteerd) en geeft
  de volledige naam, of een lege string. }
function FindFirstVsTakeFile(const AAnyFile: string): string;

implementation

uses
  uByteSwap;

function VsEventTrackCount(AModel: TVsModel): Integer;
begin
  case AModel of
    vmVS1680: Result := 16;
    vmVS1880: Result := 18;
  else
    Result := 0;
  end;
end;

function VsEventListSupported(AModel: TVsModel): Boolean;
begin
  Result := VsEventTrackCount(AModel) > 0;
end;

function BE16(const ABuf: TBytes; APos: Integer): Integer;
begin
  Result := (ABuf[APos] shl 8) or ABuf[APos + 1];
end;

function BE32(const ABuf: TBytes; APos: Integer): Int64;
begin
  Result := (Int64(ABuf[APos]) shl 24) or (ABuf[APos + 1] shl 16) or (ABuf[APos + 2] shl 8) or
    ABuf[APos + 3];
end;

{ Probeert de bytes zoals ze zijn. }
function TryParse(const ABuf: TBytes; AModel: TVsModel; out AList: TVsEventList): Boolean;
var
  lTracks, lTrack, lVTrack, lCount, lI, lLen: Integer;
  lPos: Int64;
  lEvents: TVsEvents;
  lEvent: TVsEvent;
begin
  Result := False;
  AList.Valid := False;
  AList.Swapped := False;
  AList.Model := AModel;
  AList.Phrases := 0;
  SetLength(AList.VTracks, 0);
  lTracks := VsEventTrackCount(AModel);
  lLen := Length(ABuf);
  if (lTracks = 0) or (lLen < 18) then
    Exit;
  AList.Phrases := BE16(ABuf, 16);
  lPos := 18 + Int64(AList.Phrases) * VS_PHRASE_BYTES;
  for lTrack := 1 to lTracks do
    for lVTrack := 1 to VS_VTRACKS_PER_TRACK do
    begin
      Inc(lPos, VS_VTRACK_HEADER_BYTES);
      if lPos + 2 > lLen then
        Exit;
      lCount := BE16(ABuf, lPos);
      Inc(lPos, 2);
      if lPos + Int64(lCount) * VS_EVENT_BYTES > lLen then
        Exit;
      if lCount = 0 then
        Continue;
      SetLength(lEvents, lCount);
      for lI := 0 to lCount - 1 do
      begin
        lEvent.StartBlock := BE32(ABuf, lPos);
        lEvent.EndBlock := BE32(ABuf, lPos + 4);
        lEvent.OffsetBlock := BE32(ABuf, lPos + 8);
        lEvent.TakeId := BE16(ABuf, lPos + 20);
        { Een event dat eindigt voor het begint, past niet: dan klopt de indeling niet. }
        if lEvent.EndBlock < lEvent.StartBlock then
          Exit;
        lEvents[lI] := lEvent;
        Inc(lPos, VS_EVENT_BYTES);
      end;
      SetLength(AList.VTracks, Length(AList.VTracks) + 1);
      AList.VTracks[High(AList.VTracks)].Track := lTrack;
      AList.VTracks[High(AList.VTracks)].VTrack := lVTrack;
      AList.VTracks[High(AList.VTracks)].Events := Copy(lEvents, 0, lCount);
    end;
  AList.Valid := True;
  Result := True;
end;

function ParseVsEventList(const ABuf: TBytes; AModel: TVsModel): TVsEventList;
var
  lCopy: TBytes;
begin
  if TryParse(ABuf, AModel, Result) then
    Exit;
  lCopy := Copy(ABuf, 0, Length(ABuf));
  SwapBytePairs(lCopy, Length(lCopy));
  if TryParse(lCopy, AModel, Result) then
    Result.Swapped := True;
end;

function LoadVsEventList(const AFileName: string; AModel: TVsModel): TVsEventList;
var
  lStream: TFileStream;
  lBuf: TBytes;
begin
  lStream := TFileStream.Create(AFileName, fmOpenRead or fmShareDenyNone);
  try
    SetLength(lBuf, lStream.Size);
    if Length(lBuf) > 0 then
      lStream.ReadBuffer(lBuf[0], Length(lBuf));
  finally
    lStream.Free;
  end;
  Result := ParseVsEventList(lBuf, AModel);
end;

function VsVTrackEndBlock(const AVTrack: TVsVTrack): Int64;
var
  lI: Integer;
begin
  Result := 0;
  for lI := 0 to High(AVTrack.Events) do
    if AVTrack.Events[lI].EndBlock > Result then
      Result := AVTrack.Events[lI].EndBlock;
end;

function VsTakeBaseName(ATakeId: Integer): string;
begin
  Result := 'TAKE' + IntToHex(ATakeId, 4);
end;

{ Zoekt in ADir een bestand met naam ABase (zonder extensie) en een extensie die met V begint.
  Bij een lege ABase het eerste bestand (op naam gesorteerd) waarvan de naam met TAKE begint. }
function FindInDir(const ADir, ABase: string): string;
var
  lRec: TSearchRec;
  lName, lExt: string;
begin
  Result := '';
  if FindFirst(IncludeTrailingPathDelimiter(ADir) + '*', faAnyFile and not faDirectory, lRec) = 0 then
  try
    repeat
      lExt := UpperCase(ExtractFileExt(lRec.Name));
      lName := UpperCase(ChangeFileExt(lRec.Name, ''));
      if Copy(lExt, 1, 2) <> '.V' then
        Continue;
      if ABase <> '' then
      begin
        if lName = UpperCase(ABase) then
        begin
          Result := IncludeTrailingPathDelimiter(ADir) + lRec.Name;
          Exit;
        end;
      end
      else if (Length(lName) = 8) and (Copy(lName, 1, 4) = 'TAKE') then
      begin
        if (Result = '') or (CompareText(lRec.Name, ExtractFileName(Result)) < 0) then
          Result := IncludeTrailingPathDelimiter(ADir) + lRec.Name;
      end;
    until FindNext(lRec) <> 0;
  finally
    FindClose(lRec);
  end;
end;

function FindVsEventListFile(const AAnyFile: string): string;
begin
  Result := FindInDir(ExtractFilePath(ExpandFileName(AAnyFile)), 'EVENTLST');
end;

function FindVsTakeFile(const ADir: string; ATakeId: Integer): string;
begin
  Result := FindInDir(ADir, VsTakeBaseName(ATakeId));
end;

function FindFirstVsTakeFile(const AAnyFile: string): string;
begin
  Result := FindInDir(ExtractFilePath(ExpandFileName(AAnyFile)), '');
end;

end.
