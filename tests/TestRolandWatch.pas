program TestRolandWatch;

{$MODE Delphi}
{$APPTYPE CONSOLE}

{ Controleert uRolandWatch met een nagebootst apparaat: poorten kiezen, de timers van TX/RX/antwoord,
  de test en de regels. Opent geen MIDI-poort.
    fpc -Fu.. -Fu..\rtmidi\rtmidi-dll -FE..\.build -FU..\.build TestRolandWatch.pas
  (Linux: ook -Fl../rtmidi/rtmidi-lib/x86_64-linux) }

uses
  SysUtils, Classes, uRolandChannel, uRolandMidiCheck, uRolandWatch;

type
  TFakeWatch = class(TRolandWatch)
  public
    Ins, Outs: TStringList;
    Open: Boolean;
    OpenOk: Boolean;
    Rx, Answers, Sent: Integer;
    SendFails: Boolean;
    LastIn, LastOut: string;
    constructor Create;
    destructor Destroy; override;
  protected
    function IsOpen: Boolean; override;
    function RxCount: Integer; override;
    function AnswerCount: Integer; override;
    function SendIdentity: Boolean; override;
    procedure ListPorts(AIns, AOuts: TStrings); override;
    function OpenPorts(const AInName, AOutName: string): Boolean; override;
  end;

var
  gChecks, gFails: Integer;

procedure Check(ACondition: Boolean; const AName: string);
begin
  Inc(gChecks);
  if not ACondition then
  begin
    Inc(gFails);
    WriteLn('FOUT  ', AName);
  end;
end;

procedure CheckStr(const AName, AExpected, AActual: string);
begin
  Check(AExpected = AActual, AName + ' (verwacht "' + AExpected + '", gekregen "' + AActual + '")');
end;

constructor TFakeWatch.Create;
begin
  inherited Create(nil);
  Ins := TStringList.Create;
  Outs := TStringList.Create;
  OpenOk := True;
end;

destructor TFakeWatch.Destroy;
begin
  Outs.Free;
  Ins.Free;
  inherited Destroy;
end;

function TFakeWatch.IsOpen: Boolean;
begin
  Result := Open;
end;

function TFakeWatch.RxCount: Integer;
begin
  Result := Rx;
end;

function TFakeWatch.AnswerCount: Integer;
begin
  Result := Answers + inherited AnswerCount;
end;

function TFakeWatch.SendIdentity: Boolean;
begin
  Result := Open and not SendFails;
  if Result then
    Inc(Sent);
end;

procedure TFakeWatch.ListPorts(AIns, AOuts: TStrings);
begin
  AIns.Assign(Ins);
  AOuts.Assign(Outs);
end;

function TFakeWatch.OpenPorts(const AInName, AOutName: string): Boolean;
begin
  LastIn := AInName;
  LastOut := AOutName;
  Open := OpenOk;
  Result := Open;
end;

procedure TestPairs;
var
  lIns, lOuts, lPairs: TStringList;
begin
  lIns := TStringList.Create;
  lOuts := TStringList.Create;
  lPairs := TStringList.Create;
  try
    lIns.Add('JD-Xi 0');
    lIns.Add('UR22 1');
    lOuts.Add('Microsoft GS Wavetable Synth 0');
    lOuts.Add('JD-Xi 1');
    lOuts.Add('UR22 2');
    RolandPortPairs(lIns, lOuts, lPairs);
    CheckStr('paren zonder volgnummer, zonder poort zonder ingang', 'JD-Xi,UR22', lPairs.CommaText);
    CheckStr('volgende poort', 'UR22', RolandNextPort(lPairs, 'JD-Xi 3'));
    CheckStr('rondom', 'JD-Xi', RolandNextPort(lPairs, 'UR22'));
    CheckStr('onbekende poort: de eerste', 'JD-Xi', RolandNextPort(lPairs, 'USB MIDI'));
    CheckStr('niets gekozen: de eerste', 'JD-Xi', RolandNextPort(lPairs, ''));
    CheckStr('deel van de naam', 'UR22', RolandNextPort(lPairs, 'JD'));
    lPairs.Clear;
    CheckStr('geen poorten', '', RolandNextPort(lPairs, 'JD-Xi'));
  finally
    lPairs.Free;
    lOuts.Free;
    lIns.Free;
  end;
end;

procedure TestConnect;
var
  lW: TFakeWatch;
  lChecks: TMidiChecks;
begin
  lW := TFakeWatch.Create;
  try
    lW.Ins.CommaText := '"UR22 0","JD-Xi 1"';
    lW.Outs.CommaText := '"UR22 0","JD-Xi 1"';
    Check(not lW.Connect(0), 'zonder poort geen verbinding');
    lChecks := RolandWatchChecks(lW, 0, 'JD-Xi', '');
    CheckStr('poortregel zonder poort', 'no port selected', lChecks[0].Detail);
    Check(not MidiChecksAllOk(lChecks), 'nog niet alles goed');

    Check(lW.PreferPort('jd-xi'), 'voorkeurspoort gevonden');
    CheckStr('voorkeurspoort', 'JD-Xi', lW.OutName);
    Check(lW.Connect(1000), 'verbonden');
    CheckStr('geopende ingang', 'JD-Xi', lW.LastIn);
    Check(lW.PortOk and not lW.RxOk(1000) and not lW.IdOk(1000), 'open, maar nog niets gehoord');

    lW.Tick(1010, True);
    CheckStr('meteen een Identity Request', '1', IntToStr(lW.Sent));
    lW.Tick(1500, True);
    CheckStr('niet te snel opnieuw', '1', IntToStr(lW.Sent));
    lW.Tick(2600, True);
    CheckStr('na 1,5 s zonder antwoord opnieuw', '2', IntToStr(lW.Sent));

    Inc(lW.Rx);
    Inc(lW.Answers);
    lW.Tick(2700, True);
    Check(lW.RxOk(2700) and lW.IdOk(2700) and lW.TxOk(2700), 'antwoord: RX, TX en ID goed');
    lChecks := RolandWatchChecks(lW, 2700, 'JD-Xi', '');
    Check(MidiChecksAllOk(lChecks), 'alle vier regels goed');
    CheckStr('poortregel', 'JD-Xi', lChecks[0].Detail);
    CheckStr('antwoordregel', 'JD-Xi answers', lChecks[3].Caption);

    lW.Tick(4000, True);
    CheckStr('met antwoord trager vragen', '2', IntToStr(lW.Sent));
    lW.Tick(5600, True);
    CheckStr('na 3 s opnieuw', '3', IntToStr(lW.Sent));
    lW.Tick(9000, False);
    CheckStr('niet bekeken: niet vragen', '3', IntToStr(lW.Sent));
    Check(not lW.RxOk(10701) and not lW.IdOk(10701), 'na 8 s zonder antwoord niet meer goed');

    // test: versturen mislukt
    lW.SendFails := True;
    lW.RunTest(20000);
    Check(lW.Testing and lW.TxFailed, 'test bezig, versturen mislukt');
    lChecks := RolandWatchChecks(lW, 20000, 'JD-Xi', 'Eigen uitleg');
    CheckStr('bezig', 'Testing...', lChecks[1].Detail);
    CheckStr('eigen uitleg', 'Eigen uitleg', lChecks[3].Fix);
    Check(Pos('failed', lChecks[1].Fix) > 0, 'uitleg bij mislukt versturen');
    lW.Tick(21500, False);
    Check(not lW.Testing, 'test afgelopen');

    // volgende poort
    Check(lW.CyclePort(30000), 'volgende poort');
    CheckStr('na JD-Xi komt UR22 (rondom)', 'UR22', lW.OutName);
    Check(not lW.TxFailed, 'nieuwe poort: vergeten wat mislukte');
    Check(not lW.IdOk(30000), 'nieuwe poort: nog geen antwoord');

    // een antwoord dat het kanaal niet herkent (geen Roland)
    lW.NoteAnswer;
    lW.Tick(30100, False);
    Check(lW.IdOk(30100), 'NoteAnswer telt als antwoord');

    lW.Outs.Clear;
    Check(not lW.CyclePort(31000), 'geen poorten: niets gekozen');
    CheckStr('poort blijft', 'UR22', lW.OutName);
  finally
    lW.Free;
  end;
end;

begin
  TestPairs;
  TestConnect;
  WriteLn(gChecks, ' controles, ', gFails, ' fout');
  if gFails > 0 then
    Halt(1);
end.
