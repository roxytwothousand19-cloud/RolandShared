unit uRolandWatch;

{$IFDEF FPC}
  {$MODE Delphi}
{$ENDIF}

{ Bewaakt de MIDI-verbinding met een Roland-apparaat, zoals het MIDI-tabblad van de VSR-recorder:
  - onthoudt de gekozen poort en opent of wisselt hem (een klik op de poortregel probeert de volgende
    poort die zowel een ingang als een uitgang heeft);
  - vraagt regelmatig "wie luistert?" (Identity Request) zolang de verbinding bekeken wordt;
  - houdt bij of er iets binnenkwam (RX), of versturen lukt (TX) en of het apparaat antwoordt;
  - kan een verse test doen (RunTest).
  RolandWatchChecks maakt er de regels van voor TRolandMidiView; een editor kan er eigen regels
  achter zetten. Tijden zijn milliseconden van een klok van de aanroeper (ANow). Geen UI.

    Watch := TRolandWatch.Create(Channel);
    Watch.OnOpen := OpenPorts;                 // optioneel: anders RolandConnect
    Watch.SetPorts(BewaardeIn, BewaardeUit);
    Watch.Connect(NowMs);
    // elke tick, na Channel.Poll:
    Watch.Tick(NowMs, MidiPaneelZichtbaar);
    View.SetChecks(RolandWatchChecks(Watch, NowMs, 'JD-Xi', ''));

  De poort- en antwoordfuncties zijn virtueel, zodat een test zonder MIDI-poort kan en een programma
  met eigen MIDI-objecten (de VSR-recorder: TVsrConnection) de bewaking kan overnemen. }

interface

uses
{$IFDEF FPC}
  SysUtils, Classes, StrUtils,
{$ELSE}
  System.SysUtils, System.Classes, System.StrUtils,
{$ENDIF}
  uRolandChannel, uRolandConnection, uRolandMidiCheck;

const
  ROLAND_ALIVE_MS = 8000;         // zo lang telt een antwoord of bericht als "het apparaat leeft"
  ROLAND_TEST_MS = 1500;          // zo lang duurt een verse test
  ROLAND_ASK_FAST_MS = 1500;      // "wie luistert?" zolang er geen antwoord is
  ROLAND_ASK_SLOW_MS = 3000;      // en daarna, om te blijven zien dat het apparaat antwoordt

type
  { Opent de poorten AInName en AOutName; True als dat lukte. }
  TRolandOpenEvent = function(Sender: TObject; const AInName, AOutName: string): Boolean of object;

  TRolandWatch = class
  private
    FChannel: TRolandChannel;
    FInName: string;
    FOutName: string;
    FLastAsk: Int64;               // tijdstip van de laatste Identity Request
    FTxFailed: Boolean;            // versturen mislukte bij de laatste test
    FRxLastCount: Integer;
    FAnswerLastCount: Integer;
    FRxSeenAt: Int64;              // laatste keer dat er iets binnenkwam; -1 = niets
    FAnswerAt: Int64;              // laatste antwoord van het apparaat; -1 = geen
    FTestUntil: Int64;             // einde van de test; 0 = geen test
    FNoted: Integer;               // antwoorden gemeld met NoteAnswer
    FOnOpen: TRolandOpenEvent;
    FOnAsk: TNotifyEvent;
    procedure Baseline;
  protected
    { De poorten zijn open. }
    function IsOpen: Boolean; virtual;
    { Telt elk binnengekomen bericht. }
    function RxCount: Integer; virtual;
    { Telt elk antwoord van het apparaat (Identity Reply of DT1 van het kanaal, en NoteAnswer). }
    function AnswerCount: Integer; virtual;
    { Stuurt meteen een Identity Request; False als dat niet lukte. }
    function SendIdentity: Boolean; virtual;
    { De namen van de MIDI-ingangen en -uitgangen van het systeem. }
    procedure ListPorts(AIns, AOuts: TStrings); virtual;
    { Opent de poorten: OnOpen, of anders RolandConnect. }
    function OpenPorts(const AInName, AOutName: string): Boolean; virtual;
    { De regelmatige vraag "wie luistert?" uit Tick: standaard SendIdentity en OnAsk. Een editor kan
      er meer bij vragen (de VSR ook de mixerinstellingen). }
    procedure Ask; virtual;
  public
    constructor Create(AChannel: TRolandChannel);
    { Zet de poorten (bijvoorbeeld de bewaarde) zonder ze te openen. }
    procedure SetPorts(const AInName, AOutName: string);
    { Zonder gekozen poort: neemt de eerste poort met AHint in de naam (bijvoorbeeld 'JD-Xi').
      True als er een poort gekozen is (ook als die er al was). }
    function PreferPort(const AHint: string): Boolean;
    { Opent de gekozen poorten en vergeet wat we eerder over het apparaat wisten. True als het
      openen lukte. }
    function Connect(ANow: Int64): Boolean; virtual;
    { De volgende poort proberen die zowel een ingang als een uitgang heeft. False als het systeem
      geen enkele zo'n poort heeft. }
    function CyclePort(ANow: Int64): Boolean; virtual;
    { Verse test: alles wat we wisten vergeten en meteen een Identity Request sturen. Binnen
      ROLAND_TEST_MS moet blijken of versturen lukt, of er iets binnenkomt en of het apparaat
      antwoordt. }
    procedure RunTest(ANow: Int64); virtual;
    { Laat de volgende Tick meteen "wie luistert?" vragen. }
    procedure AskSoon(ANow: Int64);
    { Elke tick, na Channel.Poll. AWatch = de verbinding wordt nu bekeken (MIDI-paneel open of net
      opgestart): alleen dan vragen we elke paar seconden of het apparaat er nog is. }
    procedure Tick(ANow: Int64; AWatch: Boolean);
    { Meldt een antwoord dat het kanaal zelf niet herkent (bijvoorbeeld van een apparaat dat geen
      Roland is). Telt als antwoord bij de volgende Tick. }
    procedure NoteAnswer;

    { Er loopt een test (de regels tonen dan "Testing..."). }
    function Testing: Boolean;
    function PortOk: Boolean;
    { Uitgang: open, de test mislukte niet en het apparaat antwoordde recent (alleen een antwoord
      bewijst dat er iets van ons aankwam). }
    function TxOk(ANow: Int64): Boolean;
    { Ingang: alleen zolang er recent echt iets binnenkwam. }
    function RxOk(ANow: Int64): Boolean;
    { Het apparaat antwoordde recent. }
    function IdOk(ANow: Int64): Boolean;
    property TxFailed: Boolean read FTxFailed;
    property InName: string read FInName;
    property OutName: string read FOutName;
    property Channel: TRolandChannel read FChannel;
    property OnOpen: TRolandOpenEvent read FOnOpen write FOnOpen;
    { Bij elke vraag en elke test, na de Identity Request: vraag er iets bij dat het apparaat zeker
      beantwoordt (bijvoorbeeld een RQ1), voor apparaten die geen Identity Request kennen. }
    property OnAsk: TNotifyEvent read FOnAsk write FOnAsk;
  end;

{ Vult AResult met de poorten (zonder volgnummer) die zowel als ingang als als uitgang bestaan, in
  de volgorde van AOuts. Zonder ingang kan RX nooit werken (bijv. de Windows-synthesizer). }
procedure RolandPortPairs(AIns, AOuts, AResult: TStrings);
{ De poort na ACurrent in APairs (rondom); de eerste als ACurrent er niet in staat. '' als APairs
  leeg is. }
function RolandNextPort(APairs: TStrings; const ACurrent: string): string;
{ De vier regels van het VSR-MIDI-tabblad: poort, MIDI OUT (TX), MIDI IN (RX) en "<ADevice>
  answers". AIdFix: wat je doet als het apparaat niet antwoordt ('|' = regeleinde); leeg = een
  algemene tekst. Alle regels zijn klikbaar: de poortregel kiest de volgende poort, de andere starten
  een test (dat doet de host in OnCheckClick). }
function RolandWatchChecks(AWatch: TRolandWatch; ANow: Int64; const ADevice, AIdFix: string): TMidiChecks;

implementation

procedure RolandPortPairs(AIns, AOuts, AResult: TStrings);
var
  lI, lJ: Integer;
  lName: string;
  lHasIn: Boolean;
begin
  AResult.Clear;
  for lI := 0 to AOuts.Count - 1 do
  begin
    lName := RolandStripPortIndex(AOuts[lI]);
    if (lName = '') or (AResult.IndexOf(lName) >= 0) then
      Continue;
    lHasIn := False;
    for lJ := 0 to AIns.Count - 1 do
      if SameText(RolandStripPortIndex(AIns[lJ]), lName) then
        lHasIn := True;
    if lHasIn then
      AResult.Add(lName);
  end;
end;

function RolandNextPort(APairs: TStrings; const ACurrent: string): string;
var
  lI, lCurrent: Integer;
  lName: string;
begin
  Result := '';
  if APairs.Count = 0 then Exit;
  lName := RolandStripPortIndex(ACurrent);
  lCurrent := -1;
  if lName <> '' then
  begin
    for lI := 0 to APairs.Count - 1 do
      if SameText(APairs[lI], lName) then
      begin
        lCurrent := lI;
        Break;
      end;
    if lCurrent < 0 then
      for lI := 0 to APairs.Count - 1 do
        if ContainsText(APairs[lI], lName) then
        begin
          lCurrent := lI;
          Break;
        end;
  end;
  Result := APairs[(lCurrent + 1) mod APairs.Count];
end;

{ TRolandWatch }

constructor TRolandWatch.Create(AChannel: TRolandChannel);
begin
  inherited Create;
  FChannel := AChannel;
  FLastAsk := -100000;                 // meteen de eerste keer vragen
  FRxSeenAt := -1;
  FAnswerAt := -1;
end;

function TRolandWatch.IsOpen: Boolean;
begin
  Result := (FChannel <> nil) and FChannel.Connected;
end;

function TRolandWatch.RxCount: Integer;
begin
  if FChannel <> nil then
    Result := FChannel.RxCount
  else
    Result := 0;
end;

function TRolandWatch.AnswerCount: Integer;
begin
  Result := FNoted;
  if FChannel <> nil then
    Inc(Result, FChannel.AnswerCount);
end;

procedure TRolandWatch.NoteAnswer;
begin
  Inc(FNoted);
end;

function TRolandWatch.SendIdentity: Boolean;
var
  lMsg: TBytes;
  lBefore: Integer;
begin
  Result := False;
  if not IsOpen then Exit;
  lMsg := nil;
  SetLength(lMsg, 6);
  lMsg[0] := $F0;
  lMsg[1] := $7E;
  lMsg[2] := $7F;
  lMsg[3] := $06;
  lMsg[4] := $01;
  lMsg[5] := $F7;
  lBefore := FChannel.TxCount;
  FChannel.SendNow(lMsg);
  Result := FChannel.TxCount > lBefore;
end;

procedure TRolandWatch.ListPorts(AIns, AOuts: TStrings);
begin
  if FChannel <> nil then
    FChannel.ListPorts(AIns, AOuts);
end;

function TRolandWatch.OpenPorts(const AInName, AOutName: string): Boolean;
begin
  if Assigned(FOnOpen) then
    Result := FOnOpen(Self, AInName, AOutName)
  else
    Result := (FChannel <> nil) and RolandConnect(FChannel, AInName, AOutName);
end;

procedure TRolandWatch.Ask;
begin
  SendIdentity;
  if Assigned(FOnAsk) then
    FOnAsk(Self);
end;

procedure TRolandWatch.Baseline;
begin
  FRxLastCount := RxCount;
  FAnswerLastCount := AnswerCount;
end;

procedure TRolandWatch.SetPorts(const AInName, AOutName: string);
begin
  FInName := AInName;
  FOutName := AOutName;
end;

function TRolandWatch.PreferPort(const AHint: string): Boolean;
var
  lIns, lOuts, lPairs: TStringList;
  lI: Integer;
begin
  Result := (FInName <> '') and (FOutName <> '');
  if Result or (AHint = '') then Exit;
  lIns := TStringList.Create;
  lOuts := TStringList.Create;
  lPairs := TStringList.Create;
  try
    ListPorts(lIns, lOuts);
    RolandPortPairs(lIns, lOuts, lPairs);
    for lI := 0 to lPairs.Count - 1 do
      if ContainsText(lPairs[lI], AHint) then
      begin
        SetPorts(lPairs[lI], lPairs[lI]);
        Exit(True);
      end;
  finally
    lPairs.Free;
    lOuts.Free;
    lIns.Free;
  end;
end;

function TRolandWatch.Connect(ANow: Int64): Boolean;
begin
  FTxFailed := False;
  FTestUntil := 0;
  FRxSeenAt := -1;
  FAnswerAt := -1;
  Baseline;                            // wat hierna binnenkomt telt
  Result := (FInName <> '') and (FOutName <> '') and OpenPorts(FInName, FOutName);
  AskSoon(ANow);
end;

function TRolandWatch.CyclePort(ANow: Int64): Boolean;
var
  lIns, lOuts, lPairs: TStringList;
  lNext: string;
begin
  lIns := TStringList.Create;
  lOuts := TStringList.Create;
  lPairs := TStringList.Create;
  try
    ListPorts(lIns, lOuts);
    RolandPortPairs(lIns, lOuts, lPairs);
    lNext := RolandNextPort(lPairs, FOutName);
  finally
    lPairs.Free;
    lOuts.Free;
    lIns.Free;
  end;
  Result := lNext <> '';
  if not Result then Exit;
  SetPorts(lNext, lNext);
  Connect(ANow);
end;

procedure TRolandWatch.RunTest(ANow: Int64);
begin
  FRxSeenAt := -1;
  FAnswerAt := -1;
  Baseline;
  FTestUntil := ANow + ROLAND_TEST_MS;
  FTxFailed := not SendIdentity;
  if Assigned(FOnAsk) then
    FOnAsk(Self);
  FLastAsk := ANow;
end;

procedure TRolandWatch.AskSoon(ANow: Int64);
begin
  FLastAsk := ANow - 100000;
end;

procedure TRolandWatch.Tick(ANow: Int64; AWatch: Boolean);
var
  lInterval: Int64;
begin
  // de test is afgelopen: de uitslag staat dan al in de regels
  if (FTestUntil > 0) and (ANow >= FTestUntil) then
    FTestUntil := 0;
  if RxCount <> FRxLastCount then
  begin
    FRxLastCount := RxCount;
    FRxSeenAt := ANow;
  end;
  if AnswerCount <> FAnswerLastCount then
  begin
    FAnswerLastCount := AnswerCount;
    FAnswerAt := ANow;
  end;
  // zo blijft zichtbaar of het apparaat nog antwoordt (bijv. niet meer na uitzetten)
  if (FAnswerAt >= 0) and (ANow - FAnswerAt <= ROLAND_ALIVE_MS) then
    lInterval := ROLAND_ASK_SLOW_MS
  else
    lInterval := ROLAND_ASK_FAST_MS;
  if AWatch and IsOpen and (ANow - FLastAsk >= lInterval) then
  begin
    FLastAsk := ANow;
    Ask;
  end;
end;

function TRolandWatch.Testing: Boolean;
begin
  Result := FTestUntil > 0;
end;

function TRolandWatch.PortOk: Boolean;
begin
  Result := IsOpen;
end;

function TRolandWatch.IdOk(ANow: Int64): Boolean;
begin
  Result := IsOpen and (FAnswerAt >= 0) and (ANow - FAnswerAt <= ROLAND_ALIVE_MS);
end;

function TRolandWatch.TxOk(ANow: Int64): Boolean;
begin
  Result := not FTxFailed and IdOk(ANow);
end;

function TRolandWatch.RxOk(ANow: Int64): Boolean;
begin
  Result := IsOpen and (FRxSeenAt >= 0) and (ANow - FRxSeenAt <= ROLAND_ALIVE_MS);
end;

function RolandWatchChecks(AWatch: TRolandWatch; ANow: Int64; const ADevice, AIdFix: string): TMidiChecks;
const
  cClickToTest = 'Click here to test';
  cTesting = 'Testing...';
var
  lTesting: Boolean;
  lReply: TBytes;
  lI: Integer;
begin
  Result := nil;
  SetLength(Result, 4);
  lTesting := AWatch.Testing;
  for lI := 0 to High(Result) do
  begin
    Result[lI].Clickable := True;
    if lTesting then
      Result[lI].Detail := cTesting
    else
      Result[lI].Detail := cClickToTest;
  end;

  Result[0].Caption := 'MIDI port';
  if AWatch.OutName = '' then
    Result[0].Detail := 'no port selected'
  else if SameText(RolandStripPortIndex(AWatch.InName), RolandStripPortIndex(AWatch.OutName)) then
    Result[0].Detail := RolandStripPortIndex(AWatch.OutName)
  else
    Result[0].Detail := RolandStripPortIndex(AWatch.InName) + ' / ' + RolandStripPortIndex(AWatch.OutName);
  Result[0].Fix := Format('Click here to choose another port.|The %s shows up as its own port or as your MIDI interface.',
    [ADevice]);
  Result[0].Ok := AWatch.PortOk;

  Result[1].Caption := 'MIDI OUT (TX) open';
  Result[1].Ok := AWatch.TxOk(ANow);
  if not AWatch.PortOk then
    Result[1].Fix := Format('This port is not open. Click the port line|to try another one, or connect the %s.', [ADevice])
  else if AWatch.TxFailed then
    Result[1].Fix := 'Sending on this port failed.|Click the port line to try another one.'
  else
    Result[1].Fix := Format('Not confirmed yet: the %s has not answered.|Click here to test.', [ADevice]);

  Result[2].Caption := 'MIDI IN (RX) open';
  Result[2].Ok := AWatch.RxOk(ANow);
  if AWatch.PortOk then
    Result[2].Fix := Format('Nothing was received on this port. Is the %s on|and the cable connected? Click the port line to try another.',
      [ADevice])
  else
    Result[2].Fix := Format('This port is not open. Click the port line|to try another one, or connect the %s.', [ADevice]);

  Result[3].Caption := Format('%s answers', [ADevice]);
  Result[3].Ok := AWatch.IdOk(ANow);
  if AIdFix <> '' then
    Result[3].Fix := AIdFix
  else
    Result[3].Fix := Format('No answer from the %s. Check the cable|and that the %s is switched on.', [ADevice, ADevice]);
  if Result[3].Ok and (AWatch.Channel <> nil) then
  begin
    lReply := AWatch.Channel.IdentityReply;
    if Length(lReply) > 2 then
      Result[3].Detail := Format('Device ID %.2XH', [lReply[2]])
    else
      Result[3].Detail := 'answered';
  end;
end;

end.
