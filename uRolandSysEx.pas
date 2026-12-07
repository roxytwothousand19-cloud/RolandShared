unit uRolandSysEx;

{$IFDEF FPC}
  {$MODE Delphi}
{$ENDIF}

{ Roland-SysEx (RQ1/DT1) voor apparaten met een model-ID van meerdere bytes en een adres van
  vaste lengte. Geen MIDI-toegang en geen UI: de functies bouwen en lezen alleen byte-arrays.

  Wat per apparaat verschilt zit in een TRolandProfile:
    VSR-880 / VS-880EX   model-ID 00 29 (of 00 14),  adres en grootte van 3 bytes
    MC-303               model-ID 00 03,             adres en grootte van 4 bytes

  Berichtopbouw:
    RQ1  F0 41 dev <model> 11 <adres> <grootte> sum F7
    DT1  F0 41 dev <model> 12 <adres> <data..>  sum F7

  Een adres (of grootte) is hier één Integer met 7 bits per byte, zodat je ermee kunt rekenen:
  RolandAddr([$01, $00, $18]) + 20 is het adres 20 bytes verderop. Met 4 bytes zijn dat 28 bits,
  dat past in een Integer.

  Een DT1 mag niet meer dan 128 databytes bevatten (VSR en MC-303); langere data moet in
  pakketten met minstens 40 ms ertussen (MC-303) worden verstuurd. Dat splitsen en wachten is
  niet hier, maar in de wachtrij die de berichten verstuurt. }

interface

uses
{$IFnDEF FPC}
  System.SysUtils;
{$ELSE}
  SysUtils;
{$ENDIF}

const
  ROLAND_MANUFACTURER_ID = $41;
  ROLAND_CMD_RQ1         = $11;   // data opvragen
  ROLAND_CMD_DT1         = $12;   // data zetten, of het antwoord op een RQ1
  ROLAND_DEVICE_ALL      = $7F;   // alle apparaten
  ROLAND_MAX_DT1_DATA    = 128;   // maximaal aantal databytes in één DT1

type
  ERolandSysEx = class(Exception);

  { Wat een apparaat nodig heeft om zijn SysEx te maken en te lezen. }
  TRolandProfile = record
    ModelId: TBytes;               // bijv. 00 29
    AddrLen: Integer;              // aantal bytes van een adres en van een grootte
  end;

{ Maakt een profiel. AModelId is de model-ID zoals die in het bericht staat, AAddrLen 1..4. }
function RolandProfile(const AModelId: array of Byte; AAddrLen: Integer): TRolandProfile;

{ Roland-checksum: (128 - som mod 128) mod 128. }
function RolandChecksum(const ABytes: array of Byte): Byte;

{ Adresbytes (elk 0..7F) samenvoegen tot één Integer, en andersom. }
function RolandAddr(const ABytes: array of Byte): Integer;
function RolandAddrBytes(AAddress, ALen: Integer): TBytes;

{ RQ1: vraagt ASize bytes vanaf AAddress. }
function BuildRQ1(const AProfile: TRolandProfile; ADeviceId: Byte;
  AAddress, ASize: Integer): TBytes;

{ DT1: zet AData vanaf AAddress. Een databyte boven 7F geeft een ERolandSysEx. }
function BuildDT1(const AProfile: TRolandProfile; ADeviceId: Byte;
  AAddress: Integer; const AData: array of Byte): TBytes;

{ Leest een ontvangen DT1. False = geen geldig DT1 voor dit profiel (verkeerde header of
  model-ID, te kort of foute checksum). ADeviceId is het device-ID uit het bericht. }
function ParseDT1(const AProfile: TRolandProfile; const AMsg: TBytes;
  out ADeviceId: Byte; out AAddress: Integer; out AData: TBytes): Boolean;

implementation

function RolandProfile(const AModelId: array of Byte; AAddrLen: Integer): TRolandProfile;
var
  i: Integer;
begin
  if (AAddrLen < 1) or (AAddrLen > 4) then
    raise ERolandSysEx.CreateFmt('Address length %d is not 1..4', [AAddrLen]);
  if Length(AModelId) = 0 then
    raise ERolandSysEx.Create('Model ID is empty');
  Result.ModelId := nil;
  SetLength(Result.ModelId, Length(AModelId));
  for i := 0 to High(AModelId) do
  begin
    if AModelId[i] > $7F then
      raise ERolandSysEx.CreateFmt('Model ID: byte %d is greater than $7F', [i]);
    Result.ModelId[i] := AModelId[i];
  end;
  Result.AddrLen := AAddrLen;
end;

function RolandChecksum(const ABytes: array of Byte): Byte;
var
  lSum, i: Integer;
begin
  lSum := 0;
  for i := 0 to High(ABytes) do
    Inc(lSum, ABytes[i]);
  Result := (128 - (lSum mod 128)) mod 128;
end;

function RolandAddr(const ABytes: array of Byte): Integer;
var
  i: Integer;
begin
  if Length(ABytes) > 4 then
    raise ERolandSysEx.Create('An address is at most 4 bytes');
  Result := 0;
  for i := 0 to High(ABytes) do
  begin
    if ABytes[i] > $7F then
      raise ERolandSysEx.CreateFmt('Address: byte %d is greater than $7F', [i]);
    Result := (Result shl 7) or ABytes[i];
  end;
end;

function RolandAddrBytes(AAddress, ALen: Integer): TBytes;
var
  i: Integer;
begin
  if (AAddress < 0) or (AAddress >= (1 shl (7 * ALen))) then
    raise ERolandSysEx.CreateFmt('Address %d does not fit in %d bytes', [AAddress, ALen]);
  Result := nil;
  SetLength(Result, ALen);
  for i := ALen - 1 downto 0 do
  begin
    Result[i] := AAddress and $7F;
    AAddress := AAddress shr 7;
  end;
end;

{ Zet F0 41 dev <model> cmd aan het begin van AMsg; geeft het aantal geschreven bytes. }
function PutHeader(const AProfile: TRolandProfile; ADeviceId, ACommand: Byte;
  var AMsg: TBytes): Integer;
var
  i: Integer;
begin
  AMsg[0] := $F0;
  AMsg[1] := ROLAND_MANUFACTURER_ID;
  AMsg[2] := ADeviceId;
  Result := 3;
  for i := 0 to High(AProfile.ModelId) do
  begin
    AMsg[Result] := AProfile.ModelId[i];
    Inc(Result);
  end;
  AMsg[Result] := ACommand;
  Inc(Result);
end;

function BuildRQ1(const AProfile: TRolandProfile; ADeviceId: Byte;
  AAddress, ASize: Integer): TBytes;
var
  lHead, i, lBody: Integer;
  lAddr, lSize: TBytes;
begin
  lAddr := RolandAddrBytes(AAddress, AProfile.AddrLen);
  lSize := RolandAddrBytes(ASize, AProfile.AddrLen);
  lBody := 2 * AProfile.AddrLen;
  Result := nil;
  SetLength(Result, 3 + Length(AProfile.ModelId) + 1 + lBody + 2);
  lHead := PutHeader(AProfile, ADeviceId, ROLAND_CMD_RQ1, Result);
  for i := 0 to AProfile.AddrLen - 1 do
  begin
    Result[lHead + i] := lAddr[i];
    Result[lHead + AProfile.AddrLen + i] := lSize[i];
  end;
  Result[lHead + lBody] := RolandChecksum(Copy(Result, lHead, lBody));
  Result[lHead + lBody + 1] := $F7;
end;

function BuildDT1(const AProfile: TRolandProfile; ADeviceId: Byte;
  AAddress: Integer; const AData: array of Byte): TBytes;
var
  lHead, i, lBody: Integer;
  lAddr: TBytes;
begin
  if Length(AData) > ROLAND_MAX_DT1_DATA then
    raise ERolandSysEx.CreateFmt('A DT1 may hold at most %d data bytes (now %d)',
      [ROLAND_MAX_DT1_DATA, Length(AData)]);
  for i := 0 to High(AData) do
    if AData[i] > $7F then
      raise ERolandSysEx.CreateFmt('Data: byte %d is greater than $7F', [i]);
  lAddr := RolandAddrBytes(AAddress, AProfile.AddrLen);
  lBody := AProfile.AddrLen + Length(AData);
  Result := nil;
  SetLength(Result, 3 + Length(AProfile.ModelId) + 1 + lBody + 2);
  lHead := PutHeader(AProfile, ADeviceId, ROLAND_CMD_DT1, Result);
  for i := 0 to AProfile.AddrLen - 1 do
    Result[lHead + i] := lAddr[i];
  for i := 0 to High(AData) do
    Result[lHead + AProfile.AddrLen + i] := AData[i];
  Result[lHead + lBody] := RolandChecksum(Copy(Result, lHead, lBody));
  Result[lHead + lBody + 1] := $F7;
end;

function ParseDT1(const AProfile: TRolandProfile; const AMsg: TBytes;
  out ADeviceId: Byte; out AAddress: Integer; out AData: TBytes): Boolean;
var
  lHead, i, lLen, lBody: Integer;
begin
  Result := False;
  ADeviceId := 0;
  AAddress := 0;
  AData := nil;

  lHead := 3 + Length(AProfile.ModelId) + 1;       // F0 41 dev <model> cmd
  lLen := Length(AMsg);
  if lLen < lHead + AProfile.AddrLen + 2 then Exit; // + adres + sum + F7
  if (AMsg[0] <> $F0) or (AMsg[lLen - 1] <> $F7) then Exit;
  if AMsg[1] <> ROLAND_MANUFACTURER_ID then Exit;
  for i := 0 to High(AProfile.ModelId) do
    if AMsg[3 + i] <> AProfile.ModelId[i] then Exit;
  if AMsg[lHead - 1] <> ROLAND_CMD_DT1 then Exit;

  lBody := lLen - lHead - 2;                        // adres + data
  if AMsg[lLen - 2] <> RolandChecksum(Copy(AMsg, lHead, lBody)) then Exit;
  for i := lHead to lLen - 2 do
    if AMsg[i] > $7F then Exit;

  ADeviceId := AMsg[2];
  AAddress := RolandAddr(Copy(AMsg, lHead, AProfile.AddrLen));
  AData := Copy(AMsg, lHead + AProfile.AddrLen, lBody - AProfile.AddrLen);
  Result := True;
end;

end.
