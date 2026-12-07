unit uRolandBulk;

{$IFDEF FPC}
  {$MODE Delphi}
{$ENDIF}

{ Een Roland bulk dump: een reeks DT1-berichten van een apparaat. Bewaart elk bericht zoals het
  binnenkwam (voor opslaan en terugsturen), geeft de databytes een doorlopende index, kan een byte
  wijzigen (met nieuwe checksum) en twee dumps op adres vergelijken. Geen MIDI-toegang en geen UI. }

interface

uses
{$IFDEF FPC}
  SysUtils, uRolandSysEx, uMidiMessages, uSysExFile;
{$ELSE}
  System.SysUtils, uRolandSysEx, uMidiMessages, uSysExFile;
{$ENDIF}

type
  { Een verschil tussen twee dumps. -1 betekent: dit adres komt in die dump niet voor. }
  TRolandBulkDiff = record
    Address: Integer;
    OldValue: Integer;
    NewValue: Integer;
  end;
  TRolandBulkDiffs = array of TRolandBulkDiff;

  TRolandBulkDump = class
  private
    FProfile: TRolandProfile;
    FMessages: TMidiMessages;
    FAddresses: array of Integer;     // beginadres per bericht
    FFirst: array of Integer;         // index van de eerste databyte per bericht
    FCount: Integer;
    FByteCount: Integer;
    FModified: Boolean;
    function DataOffset: Integer;
    function DataLength(APacket: Integer): Integer;
    function PacketOfIndex(AIndex: Integer): Integer;
  public
    constructor Create(const AProfile: TRolandProfile);
    procedure Clear;
    { Voegt een bericht toe als het een geldig DT1 voor dit profiel is; anders False. }
    function AddMessage(const AMsg: TBytes): Boolean;
    { Het bericht zoals het verstuurd moet worden, met ADeviceId als device-ID. }
    function MessageFor(APacket: Integer; ADeviceId: Byte): TBytes;
    { Adres en waarde van databyte AIndex (0..ByteCount-1, in volgorde van ontvangst). }
    function ByteAddress(AIndex: Integer): Integer;
    function ByteValue(AIndex: Integer): Byte;
    { Wijzigt een databyte (0..7F) en rekent de checksum van dat bericht opnieuw uit. }
    procedure SetByteValue(AIndex: Integer; AValue: Byte);
    { De index van een adres, of -1. Komt een adres vaker voor, dan telt het laatste. }
    function IndexOfAddress(AAddress: Integer): Integer;
    { Aantal databytes met AFrom <= adres < AFrom + ASize. }
    function BytesInRange(AFrom, ASize: Integer): Integer;
    { Verschillen op adres, oplopend: OldValue uit AOld, NewValue uit deze dump. }
    function Diff(AOld: TRolandBulkDump): TRolandBulkDiffs;
    { Vervangt de inhoud door een .syx-bestand. AIgnored telt berichten die niet voor dit
      apparaat zijn of een foute checksum hebben. }
    procedure LoadFromFile(const AFileName: string; out AIgnored: Integer);
    procedure SaveToFile(const AFileName: string);
    property PacketCount: Integer read FCount;
    property ByteCount: Integer read FByteCount;
    { True als er sinds laden, ontvangen of opslaan een byte is gewijzigd. }
    property Modified: Boolean read FModified;
  end;

implementation

type
  TAddrValue = record
    Address: Integer;
    Order: Integer;
    Value: Byte;
  end;
  TAddrValues = array of TAddrValue;

constructor TRolandBulkDump.Create(const AProfile: TRolandProfile);
begin
  inherited Create;
  FProfile := AProfile;
end;

procedure TRolandBulkDump.Clear;
begin
  FMessages := nil;
  FAddresses := nil;
  FFirst := nil;
  FCount := 0;
  FByteCount := 0;
  FModified := False;
end;

function TRolandBulkDump.DataOffset: Integer;
begin
  // F0 41 dev <model> cmd <adres>
  Result := 4 + Length(FProfile.ModelId) + FProfile.AddrLen;
end;

function TRolandBulkDump.DataLength(APacket: Integer): Integer;
begin
  Result := Length(FMessages[APacket]) - DataOffset - 2;
end;

function TRolandBulkDump.AddMessage(const AMsg: TBytes): Boolean;
var
  lDevice: Byte;
  lAddress: Integer;
  lData: TBytes;
begin
  Result := ParseDT1(FProfile, AMsg, lDevice, lAddress, lData);
  if not Result then
    Exit;
  if FCount = Length(FMessages) then
  begin
    SetLength(FMessages, FCount * 2 + 64);
    SetLength(FAddresses, Length(FMessages));
    SetLength(FFirst, Length(FMessages));
  end;
  FMessages[FCount] := Copy(AMsg);
  FAddresses[FCount] := lAddress;
  FFirst[FCount] := FByteCount;
  Inc(FByteCount, Length(lData));
  Inc(FCount);
end;

function TRolandBulkDump.MessageFor(APacket: Integer; ADeviceId: Byte): TBytes;
begin
  Result := Copy(FMessages[APacket]);
  Result[2] := ADeviceId;             // het device-ID telt niet mee in de checksum
end;

function TRolandBulkDump.PacketOfIndex(AIndex: Integer): Integer;
var
  lLow, lHigh, lMid: Integer;
begin
  if (AIndex < 0) or (AIndex >= FByteCount) then
    raise ERolandSysEx.CreateFmt('Byte %d does not exist in the dump', [AIndex]);
  lLow := 0;
  lHigh := FCount - 1;
  while lLow < lHigh do
  begin
    lMid := (lLow + lHigh + 1) div 2;
    if FFirst[lMid] <= AIndex then
      lLow := lMid
    else
      lHigh := lMid - 1;
  end;
  Result := lLow;
end;

function TRolandBulkDump.ByteAddress(AIndex: Integer): Integer;
var
  lPacket: Integer;
begin
  lPacket := PacketOfIndex(AIndex);
  Result := FAddresses[lPacket] + (AIndex - FFirst[lPacket]);
end;

function TRolandBulkDump.ByteValue(AIndex: Integer): Byte;
var
  lPacket: Integer;
begin
  lPacket := PacketOfIndex(AIndex);
  Result := FMessages[lPacket][DataOffset + AIndex - FFirst[lPacket]];
end;

procedure TRolandBulkDump.SetByteValue(AIndex: Integer; AValue: Byte);
var
  lPacket, lPos, lHead, lLen: Integer;
begin
  if AValue > $7F then
    raise ERolandSysEx.Create('A data byte is at most $7F');
  lPacket := PacketOfIndex(AIndex);
  lPos := DataOffset + AIndex - FFirst[lPacket];
  if FMessages[lPacket][lPos] = AValue then
    Exit;
  FMessages[lPacket][lPos] := AValue;
  lHead := 4 + Length(FProfile.ModelId);
  lLen := Length(FMessages[lPacket]);
  FMessages[lPacket][lLen - 2] := RolandChecksum(Copy(FMessages[lPacket], lHead, lLen - lHead - 2));
  FModified := True;
end;

function TRolandBulkDump.IndexOfAddress(AAddress: Integer): Integer;
var
  lI: Integer;
begin
  for lI := FCount - 1 downto 0 do
    if (AAddress >= FAddresses[lI]) and (AAddress < FAddresses[lI] + DataLength(lI)) then
      Exit(FFirst[lI] + AAddress - FAddresses[lI]);
  Result := -1;
end;

function TRolandBulkDump.BytesInRange(AFrom, ASize: Integer): Integer;
var
  lI, lLow, lHigh: Integer;
begin
  Result := 0;
  for lI := 0 to FCount - 1 do
  begin
    lLow := FAddresses[lI];
    lHigh := lLow + DataLength(lI);
    if lLow < AFrom then
      lLow := AFrom;
    if lHigh > AFrom + ASize then
      lHigh := AFrom + ASize;
    if lHigh > lLow then
      Inc(Result, lHigh - lLow);
  end;
end;

function Before(const A, B: TAddrValue): Boolean;
begin
  Result := (A.Address < B.Address) or ((A.Address = B.Address) and (A.Order < B.Order));
end;

procedure Sort(var AItems: TAddrValues; ALow, AHigh: Integer);
var
  lI, lJ: Integer;
  lPivot, lTemp: TAddrValue;
begin
  while ALow < AHigh do
  begin
    lI := ALow;
    lJ := AHigh;
    lPivot := AItems[(ALow + AHigh) div 2];
    repeat
      while Before(AItems[lI], lPivot) do
        Inc(lI);
      while Before(lPivot, AItems[lJ]) do
        Dec(lJ);
      if lI <= lJ then
      begin
        lTemp := AItems[lI];
        AItems[lI] := AItems[lJ];
        AItems[lJ] := lTemp;
        Inc(lI);
        Dec(lJ);
      end;
    until lI > lJ;
    if ALow < lJ then
      Sort(AItems, ALow, lJ);
    ALow := lI;
  end;
end;

{ Adres en waarde, oplopend en zonder dubbele adressen (de laatste wint). }
function Flatten(ADump: TRolandBulkDump): TAddrValues;
var
  lI, lCount: Integer;
begin
  Result := nil;
  SetLength(Result, ADump.ByteCount);
  for lI := 0 to ADump.ByteCount - 1 do
  begin
    Result[lI].Address := ADump.ByteAddress(lI);
    Result[lI].Value := ADump.ByteValue(lI);
    Result[lI].Order := lI;
  end;
  Sort(Result, 0, High(Result));
  lCount := 0;
  for lI := 0 to High(Result) do
  begin
    if (lCount > 0) and (Result[lCount - 1].Address = Result[lI].Address) then
      Dec(lCount);
    Result[lCount] := Result[lI];
    Inc(lCount);
  end;
  SetLength(Result, lCount);
end;

function TRolandBulkDump.Diff(AOld: TRolandBulkDump): TRolandBulkDiffs;
var
  lNew, lOld: TAddrValues;
  lI, lJ, lCount: Integer;

  procedure Add(AAddress, AOldValue, ANewValue: Integer);
  begin
    if lCount = Length(Result) then
      SetLength(Result, lCount * 2 + 64);
    Result[lCount].Address := AAddress;
    Result[lCount].OldValue := AOldValue;
    Result[lCount].NewValue := ANewValue;
    Inc(lCount);
  end;

begin
  Result := nil;
  lCount := 0;
  lNew := Flatten(Self);
  lOld := Flatten(AOld);
  lI := 0;
  lJ := 0;
  while (lI < Length(lNew)) or (lJ < Length(lOld)) do
    if (lJ >= Length(lOld)) or ((lI < Length(lNew)) and (lNew[lI].Address < lOld[lJ].Address)) then
    begin
      Add(lNew[lI].Address, -1, lNew[lI].Value);
      Inc(lI);
    end
    else if (lI >= Length(lNew)) or (lOld[lJ].Address < lNew[lI].Address) then
    begin
      Add(lOld[lJ].Address, lOld[lJ].Value, -1);
      Inc(lJ);
    end
    else
    begin
      if lNew[lI].Value <> lOld[lJ].Value then
        Add(lNew[lI].Address, lOld[lJ].Value, lNew[lI].Value);
      Inc(lI);
      Inc(lJ);
    end;
  SetLength(Result, lCount);
end;

procedure TRolandBulkDump.LoadFromFile(const AFileName: string; out AIgnored: Integer);
var
  lMessages: TMidiMessages;
  lI: Integer;
begin
  lMessages := LoadSysExFile(AFileName);
  Clear;
  AIgnored := 0;
  for lI := 0 to Length(lMessages) - 1 do
    if not AddMessage(lMessages[lI]) then
      Inc(AIgnored);
end;

procedure TRolandBulkDump.SaveToFile(const AFileName: string);
var
  lMessages: TMidiMessages;
  lI: Integer;
begin
  lMessages := nil;
  SetLength(lMessages, FCount);
  for lI := 0 to FCount - 1 do
    lMessages[lI] := FMessages[lI];
  SaveSysExFile(AFileName, lMessages);
  FModified := False;
end;

end.
