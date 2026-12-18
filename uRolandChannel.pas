unit uRolandChannel;

{$IFDEF FPC}
  {$MODE Delphi}
{$ENDIF}

{ Een SysEx-kanaal naar een Roland-apparaat: MIDI-poorten openen, berichten (RQ1/DT1) in een
  wachtrij zetten en versturen met een minimale tijd ertussen, en ontvangen DT1-berichten aan wie
  ernaar luistert doorgeven. Geen UI en geen eigen klok: Poll krijgt de tijd (ms) van de aanroeper.
  Wat het apparaat zelf is zit in het TRolandProfile (zie uRolandSysEx).

  Roland-apparaten verwerken geen berichten die te dicht op elkaar komen (MC-303: minstens 40 ms,
  VSR-880: 25 ms). Daarom gaat alles via een wachtrij; Poll stuurt er hooguit een per keer, als de
  tijd verstreken is. Een DT1 voor een adres dat al in de wachtrij staat vervangt die oude: als je
  aan een knop draait gaat alleen de laatste waarde mee en loopt de wachtrij niet achter.

  Gebruik
    Channel := TRolandChannel.Create(Mc303Profile, $10, 40, 'MC303');
    Channel.OnDt1 := ...;
    Channel.Open('naam van de ingang', 'naam van de uitgang');
    // elke 10-20 ms, bijvoorbeeld vanuit een timer:
    Channel.Poll(GetTickCount64);
    Channel.SendData(adres, [waarde]);          // of RequestData(adres, grootte) }

interface

uses
{$IFnDEF FPC}
  System.SysUtils, System.Classes,
{$ELSE}
  SysUtils, Classes,
{$ENDIF}
  RtMidi, uRolandSysEx;

type
  { De wachtrij met minimale afstand tussen berichten. Los van MIDI, dus testbaar. }
  TRolandSendQueue = class
  private
    FItems: array of TBytes;
    FKeys: array of Integer;
    FCount: Integer;
    FMinIntervalMs: Integer;
    FLastMs: Int64;
    FHasSent: Boolean;
  public
    constructor Create(AMinIntervalMs: Integer);
    { AKey < 0: altijd achteraan. Anders vervangt dit bericht een wachtend bericht met dezelfde
      sleutel (op dezelfde plek in de rij). }
    procedure Enqueue(const ABytes: TBytes; AKey: Integer = -1);
    { Geeft het volgende bericht als het de eerste keer is of er AMinIntervalMs verstreken is
      sinds het vorige. }
    function TryDequeue(ANowMs: Int64; out ABytes: TBytes): Boolean;
    procedure Clear;
    property Count: Integer read FCount;
    property MinIntervalMs: Integer read FMinIntervalMs write FMinIntervalMs;
  end;

  TRolandDt1Event = procedure(Sender: TObject; AAddress: Integer; const AData: TBytes) of object;
  { Elk verstuurd of ontvangen bericht, voor een monitor of logboek. }
  TRolandMidiEvent = procedure(Sender: TObject; AOutgoing: Boolean; const ABytes: TBytes) of object;

  TRolandChannel = class
  private
    FProfile: TRolandProfile;
    FDeviceId: Byte;
    FClientName: string;
    FIn: TRtMidiInput;
    FOut: TRtMidiOutput;
    FQueue: TRolandSendQueue;
    FOnDt1: TRolandDt1Event;
    FOnMidi: TRolandMidiEvent;
    FAnswered: Boolean;
    FIdentityReply: TBytes;
    FLastError: string;
    FTxCount: Integer;
    FRxCount: Integer;
    FAnswerCount: Integer;
    FTimeCode: Boolean;
    procedure HandleIncoming(const AMsg: TBytes);
    function GetPending: Integer;
  public
    constructor Create(const AProfile: TRolandProfile; ADeviceId: Byte;
      AMinIntervalMs: Integer = 40; const AClientName: string = 'Roland');
    destructor Destroy; override;
    { Vult de lijsten met de namen van de MIDI-ingangen en -uitgangen. }
    procedure ListPorts(AIns, AOuts: TStrings);
    { Opent de eerste ingang en uitgang waarvan de naam het opgegeven deel bevat. False als een
      van beide niet te vinden of te openen is; LastError zegt waarom. }
    function Open(const AInNamePart, AOutNamePart: string): Boolean;
    procedure Close;
    function Connected: Boolean;
    { Verwerkt wat er binnenkomt en stuurt hooguit een wachtend bericht. ANowMs: een stijgende
      klok in milliseconden. }
    procedure Poll(ANowMs: Int64);
    procedure RequestData(AAddress, ASize: Integer);
    procedure SendData(AAddress: Integer; const AData: array of Byte);
    { De universele "Identity Request" (F0 7E 7F 06 01 F7): een Roland-apparaat antwoordt met zijn
      identiteit, ook als er nog geen SysEx gevraagd is. }
    procedure RequestIdentity;
    procedure ResetAnswer;
    { Stuurt een compleet bericht meteen, buiten de wachtrij om: voor noten en controllers, en
      voor wie zelf de tijd tussen berichten bewaakt (bulk dump). Zonder verbinding gebeurt er
      niets. }
    procedure SendNow(const AMsg: TBytes);
    property Profile: TRolandProfile read FProfile write FProfile;
    property DeviceId: Byte read FDeviceId write FDeviceId;
    property OnDt1: TRolandDt1Event read FOnDt1 write FOnDt1;
    property OnMidi: TRolandMidiEvent read FOnMidi write FOnMidi;
    { Het apparaat heeft iets teruggestuurd (een DT1 of een Identity Reply) sinds de laatste
      ResetAnswer. }
    property Answered: Boolean read FAnswered;
    property IdentityReply: TBytes read FIdentityReply;
    property Pending: Integer read GetPending;
    property TxCount: Integer read FTxCount;
    property RxCount: Integer read FRxCount;
    { Telt elk antwoord van het apparaat (Identity Reply of DT1), ook na ResetAnswer: wie bijhoudt
      wanneer het apparaat voor het laatst antwoordde vergelijkt deze teller. }
    property AnswerCount: Integer read FAnswerCount;
    property LastError: string read FLastError;
    { Ook MIDI Time Code (quarter frames) doorlaten; vooraf aan Open instellen. Standaard uit. }
    property ReceiveTimeCode: Boolean read FTimeCode write FTimeCode;
  end;

{ "Steinberg UR22-1 0" -> "Steinberg UR22-1": Windows zet een volgnummer achter de poortnaam, dat bij
  een andere aansluiting kan veranderen. }
function RolandStripPortIndex(const AName: string): string;
{ De bytes als hex met spaties ('F0 41 10'), voor een logboek. }
function RolandHexString(const ABytes: TBytes): string;

implementation

function RolandStripPortIndex(const AName: string): string;
var
  lPos: Integer;
begin
  Result := Trim(AName);
  lPos := Length(Result);
  while (lPos > 0) and CharInSet(Result[lPos], ['0'..'9']) do
    Dec(lPos);
  if (lPos > 0) and (lPos < Length(Result)) and (Result[lPos] = ' ') then
    Result := Trim(Copy(Result, 1, lPos));
end;

function RolandHexString(const ABytes: TBytes): string;
var
  i: Integer;
begin
  Result := '';
  for i := 0 to High(ABytes) do
  begin
    if i > 0 then Result := Result + ' ';
    Result := Result + IntToHex(ABytes[i], 2);
  end;
end;

{ TRolandSendQueue }

constructor TRolandSendQueue.Create(AMinIntervalMs: Integer);
begin
  inherited Create;
  FMinIntervalMs := AMinIntervalMs;
end;

procedure TRolandSendQueue.Enqueue(const ABytes: TBytes; AKey: Integer);
var
  i: Integer;
begin
  if AKey >= 0 then
    for i := 0 to FCount - 1 do
      if FKeys[i] = AKey then
      begin
        FItems[i] := Copy(ABytes);
        Exit;
      end;
  if FCount = Length(FItems) then
  begin
    SetLength(FItems, FCount + 16);
    SetLength(FKeys, FCount + 16);
  end;
  FItems[FCount] := Copy(ABytes);
  FKeys[FCount] := AKey;
  Inc(FCount);
end;

function TRolandSendQueue.TryDequeue(ANowMs: Int64; out ABytes: TBytes): Boolean;
var
  i: Integer;
begin
  Result := False;
  ABytes := nil;
  if FCount = 0 then Exit;
  if FHasSent and (ANowMs - FLastMs < FMinIntervalMs) then Exit;
  ABytes := FItems[0];
  for i := 1 to FCount - 1 do
  begin
    FItems[i - 1] := FItems[i];
    FKeys[i - 1] := FKeys[i];
  end;
  Dec(FCount);
  FItems[FCount] := nil;
  FLastMs := ANowMs;
  FHasSent := True;
  Result := True;
end;

procedure TRolandSendQueue.Clear;
var
  i: Integer;
begin
  for i := 0 to FCount - 1 do
    FItems[i] := nil;
  FCount := 0;
end;

{ TRolandChannel }

constructor TRolandChannel.Create(const AProfile: TRolandProfile; ADeviceId: Byte;
  AMinIntervalMs: Integer; const AClientName: string);
begin
  inherited Create;
  FProfile := AProfile;
  FDeviceId := ADeviceId;
  FClientName := AClientName;
  FQueue := TRolandSendQueue.Create(AMinIntervalMs);
end;

destructor TRolandChannel.Destroy;
begin
  Close;
  FQueue.Free;
  inherited Destroy;
end;

procedure TRolandChannel.ListPorts(AIns, AOuts: TStrings);
var
  lIn: TRtMidiInput;
  lOut: TRtMidiOutput;
  i: Integer;
begin
  AIns.Clear;
  AOuts.Clear;
  try
    lIn := TRtMidiInput.Create(FClientName + ' list');
    try
      for i := 0 to lIn.PortCount - 1 do
        AIns.Add(lIn.PortName(i));
    finally
      lIn.Free;
    end;
    lOut := TRtMidiOutput.Create(FClientName + ' list');
    try
      for i := 0 to lOut.PortCount - 1 do
        AOuts.Add(lOut.PortName(i));
    finally
      lOut.Free;
    end;
  except
    on E: Exception do
      FLastError := E.Message;
  end;
end;

function TRolandChannel.Open(const AInNamePart, AOutNamePart: string): Boolean;
var
  lIndex: Integer;
begin
  Result := False;
  Close;
  FLastError := '';
  try
    FIn := TRtMidiInput.Create(FClientName, True, FTimeCode);
    FOut := TRtMidiOutput.Create(FClientName);
    lIndex := FIn.FindPort(AInNamePart);
    if lIndex < 0 then
      raise ERtMidiError.CreateFmt('MIDI input "%s" not found', [AInNamePart]);
    FIn.Open(lIndex, FClientName + ' in');
    lIndex := FOut.FindPort(AOutNamePart);
    if lIndex < 0 then
      raise ERtMidiError.CreateFmt('MIDI output "%s" not found', [AOutNamePart]);
    FOut.Open(lIndex, FClientName + ' out');
    Result := True;
  except
    on E: Exception do
    begin
      FLastError := E.Message;
      Close;
    end;
  end;
end;

procedure TRolandChannel.Close;
begin
  FreeAndNil(FIn);
  FreeAndNil(FOut);
  FQueue.Clear;
end;

function TRolandChannel.Connected: Boolean;
begin
  Result := (FIn <> nil) and (FOut <> nil);
end;

function TRolandChannel.GetPending: Integer;
begin
  Result := FQueue.Count;
end;

procedure TRolandChannel.RequestData(AAddress, ASize: Integer);
begin
  FQueue.Enqueue(BuildRQ1(FProfile, FDeviceId, AAddress, ASize));
end;

procedure TRolandChannel.SendData(AAddress: Integer; const AData: array of Byte);
begin
  // de adres als sleutel: een nieuwere waarde voor hetzelfde adres vervangt de wachtende
  FQueue.Enqueue(BuildDT1(FProfile, FDeviceId, AAddress, AData), AAddress);
end;

procedure TRolandChannel.RequestIdentity;
var
  lMsg: TBytes;
begin
  SetLength(lMsg, 6);
  lMsg[0] := $F0;
  lMsg[1] := $7E;
  lMsg[2] := $7F;
  lMsg[3] := $06;
  lMsg[4] := $01;
  lMsg[5] := $F7;
  FQueue.Enqueue(lMsg);
end;

procedure TRolandChannel.ResetAnswer;
begin
  FAnswered := False;
  FIdentityReply := nil;
end;

procedure TRolandChannel.HandleIncoming(const AMsg: TBytes);
var
  lDevice: Byte;
  lAddress: Integer;
  lData: TBytes;
begin
  Inc(FRxCount);
  if Assigned(FOnMidi) then
    FOnMidi(Self, False, AMsg);
  // antwoord op een Identity Request: F0 7E dev 06 02 41 (Roland) family ...
  if (Length(AMsg) >= 7) and (AMsg[0] = $F0) and (AMsg[1] = $7E) and (AMsg[3] = $06) and
     (AMsg[4] = $02) and (AMsg[5] = ROLAND_MANUFACTURER_ID) then
  begin
    FAnswered := True;
    Inc(FAnswerCount);
    FIdentityReply := Copy(AMsg);
    Exit;
  end;
  if not ParseDT1(FProfile, AMsg, lDevice, lAddress, lData) then Exit;
  FAnswered := True;
  Inc(FAnswerCount);
  if Assigned(FOnDt1) then
    FOnDt1(Self, lAddress, lData);
end;

procedure TRolandChannel.Poll(ANowMs: Int64);
var
  lMsg: TBytes;
  lStamp: Double;
  lGuard: Integer;
begin
  if FIn <> nil then
  begin
    lGuard := 0;
    while (lGuard < 200) and FIn.GetMessage(lMsg, lStamp) do
    begin
      HandleIncoming(lMsg);
      Inc(lGuard);
      if FIn = nil then Exit;                   // een handler sloot het kanaal
    end;
  end;
  if (FOut <> nil) and FQueue.TryDequeue(ANowMs, lMsg) then
    SendNow(lMsg);
end;

procedure TRolandChannel.SendNow(const AMsg: TBytes);
begin
  if FOut = nil then Exit;
  try
    FOut.Send(AMsg);
    Inc(FTxCount);
    if Assigned(FOnMidi) then
      FOnMidi(Self, True, AMsg);
  except
    on E: Exception do
      FLastError := E.Message;
  end;
end;

end.
