unit uRolandMidiSetup;

{$IFDEF FPC}
  {$MODE Delphi}
{$ENDIF}

{ Het MIDI SETUP-venster voor elk Roland-apparaat, voor Lazarus en Delphi FireMonkey. Het toont de
  gedeelde TRolandMidiView; welke controles er komen kies je per apparaat, de rest (poorten openen,
  testen, wat er binnenkomt bijhouden) doet dit venster.

    Spec := RolandSetupSpec('VM-3100Pro', [rcPortIn, rcPortOut, rcOutOpen, rcInOpen, rcAnswer]);
    RolandSetupHint(Spec, rcAnswer, 'Check SYSTEM > MIDI: Device ID and Model ID.');   // eigen uitleg
    Spec.Probe := RequestSomething;                 // optioneel: wat de test naar het apparaat stuurt
    if RunRolandMidiSetup(Channel, Spec, lIn, lOut) then ...   // lIn/lOut: de gekozen poortnamen

  De controles
    rcPortIn, rcPortOut   de MIDI-poort; klik op de regel voor de volgende poort
    rcOutOpen             de uitgang is open en het apparaat heeft geantwoord
    rcInOpen              er is iets van het apparaat ontvangen
    rcAnswer              het apparaat antwoordt op SysEx (Device ID / Model ID kloppen)
    rcRxCc, rcRxMtc, rcRxSysEx, rcRxNote, rcRxProgram
                          er is zo'n bericht ontvangen (om te zien of het apparaat het stuurt)

  Een uitleg heeft ruimte voor twee regels; '|' is een regeleinde.

  De host moet Channel.Poll blijven aanroepen (een timer) zolang het venster open is, zoals altijd. Het
  venster zet zichzelf in Channel.OnMidi en zet de vorige afhandeling terug bij het sluiten. }

interface

uses
{$IFDEF FPC}
  Classes, SysUtils,
{$ELSE}
  System.Classes, System.SysUtils,
{$ENDIF}
  uRolandChannel;

type
  TRolandCheckKind = (rcPortIn, rcPortOut, rcOutOpen, rcInOpen, rcAnswer,
    rcRxCc, rcRxMtc, rcRxSysEx, rcRxNote, rcRxProgram);

  TRolandCheck = record
    Kind: TRolandCheckKind;
    Title: string;       // leeg: de standaardtitel
    Hint: string;        // wat te doen als het niet lukt; leeg: de standaarduitleg
  end;

  TRolandSetupSpec = record
    DeviceName: string;
    Checks: array of TRolandCheck;
    Probe: TThreadMethod;        // wordt bij elke test aangeroepen om het apparaat iets te laten antwoorden
    ReadyText: string;           // onderaan als alles goed is
    NotReadyText: string;        // onderaan als iets nog niet goed is
  end;

{ Een spec met deze controles en de standaardteksten voor een apparaat met deze naam. }
function RolandSetupSpec(const ADeviceName: string; const AKinds: array of TRolandCheckKind): TRolandSetupSpec;
{ Zet een eigen uitleg (en eventueel titel) bij een controle van de spec. }
procedure RolandSetupHint(var ASpec: TRolandSetupSpec; AKind: TRolandCheckKind; const AHint: string;
  const ATitle: string = '');
{ "Steinberg UR22-1 0" -> "Steinberg UR22-1": Windows zet een volgnummer achter de poortnaam. }
function RolandStripPortIndex(const AName: string): string;

{ Toont het venster. True als alle controles goed zijn bij het sluiten. AInName en AOutName: de poortnamen
  waarmee het kanaal nu open is (of leeg); bij het sluiten de gekozen poorten. }
function RunRolandMidiSetup(AChannel: TRolandChannel; const ASpec: TRolandSetupSpec;
  var AInName, AOutName: string): Boolean;

implementation

uses
{$IFDEF FPC}
  Controls, Forms, ExtCtrls, LCLType,
{$ELSE}
  System.UITypes, FMX.Types, FMX.Controls, FMX.Forms,
{$ENDIF}
  uRolandMidiView;

type
  TSetupForm = class(TForm)
  private
    FChannel: TRolandChannel;
    FSpec: TRolandSetupSpec;
    FView: TRolandMidiView;
    FTimer: TTimer;
    FPrev: TRolandMidiEvent;
    FIns, FOuts: TStringList;
    FInIdx, FOutIdx: Integer;
    FSeenCc, FSeenMtc, FSeenSysEx, FSeenNote, FSeenProgram: Boolean;
    procedure Midi(Sender: TObject; AOutgoing: Boolean; const ABytes: TBytes);
    procedure Tick(Sender: TObject);
    procedure CheckClick(Sender: TObject; AIndex: Integer);
    procedure CloseClick(Sender: TObject);
    procedure OpenPorts;
    procedure RunTest;
    function Evaluate(const AC: TRolandCheck): TMidiCheck;
    procedure Update_;
    function DefaultTitle(const AC: TRolandCheck): string;
    function DefaultHint(const AC: TRolandCheck): string;
    function PortName(AIns: Boolean): string;
  protected
{$IFDEF FPC}
    procedure KeyDown(var Key: Word; Shift: TShiftState); override;
{$ELSE}
    procedure KeyDown(var Key: Word; var KeyChar: WideChar; Shift: TShiftState); override;
{$ENDIF}
  public
    constructor CreateSetup(AOwner: TComponent; AChannel: TRolandChannel; const ASpec: TRolandSetupSpec;
      const AInName, AOutName: string);
    destructor Destroy; override;
  end;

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

function RolandSetupSpec(const ADeviceName: string; const AKinds: array of TRolandCheckKind): TRolandSetupSpec;
var
  i: Integer;
begin
  Result.DeviceName := ADeviceName;
  SetLength(Result.Checks, Length(AKinds));
  for i := 0 to High(AKinds) do
  begin
    Result.Checks[i].Kind := AKinds[i];
    Result.Checks[i].Title := '';
    Result.Checks[i].Hint := '';
  end;
  Result.Probe := nil;
  Result.ReadyText := 'ALL SETTINGS OK - YOU CAN CLOSE THIS SCREEN';
  Result.NotReadyText := 'THE ' + UpperCase(ADeviceName) + ' CANNOT BE CONTROLLED YET';
end;

procedure RolandSetupHint(var ASpec: TRolandSetupSpec; AKind: TRolandCheckKind; const AHint: string;
  const ATitle: string);
var
  i: Integer;
begin
  for i := 0 to High(ASpec.Checks) do
    if ASpec.Checks[i].Kind = AKind then
    begin
      ASpec.Checks[i].Hint := AHint;
      if ATitle <> '' then ASpec.Checks[i].Title := ATitle;
    end;
end;

{ TSetupForm }

constructor TSetupForm.CreateSetup(AOwner: TComponent; AChannel: TRolandChannel; const ASpec: TRolandSetupSpec;
  const AInName, AOutName: string);
begin
  inherited CreateNew(AOwner);
  FChannel := AChannel;
  FSpec := ASpec;
  FView := TRolandMidiView.Create(Self);
  FView.Parent := Self;
  FView.NotOkText := FSpec.NotReadyText;
  FView.OkText := FSpec.ReadyText;
  FView.OnCheckClick := CheckClick;
  FView.OnClose := CloseClick;
{$IFDEF FPC}
  BorderStyle := bsNone;
  Position := poScreenCenter;
  KeyPreview := True;
  ClientWidth := FView.PreferredWidth;
  ClientHeight := FView.PreferredHeight(Length(FSpec.Checks));
  FView.SetBounds(0, 0, ClientWidth, ClientHeight);
{$ELSE}
  BorderStyle := TFmxFormBorderStyle.None;
  Position := TFormPosition.ScreenCenter;
  ClientWidth := FView.PreferredWidth;
  ClientHeight := FView.PreferredHeight(Length(FSpec.Checks));
  FView.SetBounds(0, 0, FView.PreferredWidth, FView.PreferredHeight(Length(FSpec.Checks)));
{$ENDIF}
  FIns := TStringList.Create;
  FOuts := TStringList.Create;
  FChannel.ListPorts(FIns, FOuts);
  FInIdx := FIns.IndexOf(AInName);
  FOutIdx := FOuts.IndexOf(AOutName);
  if FInIdx < 0 then FInIdx := 0;
  if FOutIdx < 0 then FOutIdx := 0;
  FPrev := FChannel.OnMidi;
  FChannel.OnMidi := Midi;
  FTimer := TTimer.Create(Self);
  FTimer.Interval := 200;
  FTimer.OnTimer := Tick;
  if not FChannel.Connected then
    OpenPorts
  else
    RunTest;
  Update_;
end;

destructor TSetupForm.Destroy;
begin
  if Assigned(FChannel) then FChannel.OnMidi := FPrev;
  FIns.Free;
  FOuts.Free;
  inherited Destroy;
end;

procedure TSetupForm.Midi(Sender: TObject; AOutgoing: Boolean; const ABytes: TBytes);
begin
  if Assigned(FPrev) then FPrev(Sender, AOutgoing, ABytes);
  if AOutgoing or (Length(ABytes) = 0) then Exit;
  case ABytes[0] of
    $B0..$BF: FSeenCc := True;
    $80..$9F: FSeenNote := True;
    $C0..$CF: FSeenProgram := True;
    $F1: FSeenMtc := True;
    $F0:
      begin
        FSeenSysEx := True;
        if (Length(ABytes) > 5) and (ABytes[1] = $7F) and (ABytes[3] = $01) and (ABytes[4] = $01) then
          FSeenMtc := True;                       // MTC full frame
      end;
  end;
end;

function TSetupForm.PortName(AIns: Boolean): string;
begin
  Result := '';
  if AIns then
  begin
    if (FInIdx >= 0) and (FInIdx < FIns.Count) then Result := FIns[FInIdx];
  end
  else if (FOutIdx >= 0) and (FOutIdx < FOuts.Count) then
    Result := FOuts[FOutIdx];
end;

procedure TSetupForm.OpenPorts;
begin
  FSeenCc := False; FSeenMtc := False; FSeenSysEx := False; FSeenNote := False; FSeenProgram := False;
  if (PortName(True) <> '') and (PortName(False) <> '') then
    if FChannel.Open(RolandStripPortIndex(PortName(True)), RolandStripPortIndex(PortName(False))) then
      RunTest;
end;

{ Laat het apparaat antwoorden: de Identity Request en wat het apparaat zelf nog vraagt. }
procedure TSetupForm.RunTest;
begin
  if not FChannel.Connected then Exit;
  FChannel.ResetAnswer;
  FChannel.RequestIdentity;
  if Assigned(FSpec.Probe) then FSpec.Probe;
end;

procedure TSetupForm.CheckClick(Sender: TObject; AIndex: Integer);
begin
  case FSpec.Checks[AIndex].Kind of
    rcPortIn:
      begin
        if FIns.Count > 0 then FInIdx := (FInIdx + 1) mod FIns.Count;
        OpenPorts;
      end;
    rcPortOut:
      begin
        if FOuts.Count > 0 then FOutIdx := (FOutIdx + 1) mod FOuts.Count;
        OpenPorts;
      end;
    rcOutOpen, rcInOpen, rcAnswer:
      if FChannel.Connected then RunTest else OpenPorts;
    rcRxCc: FSeenCc := False;
    rcRxMtc: FSeenMtc := False;
    rcRxSysEx: FSeenSysEx := False;
    rcRxNote: FSeenNote := False;
    rcRxProgram: FSeenProgram := False;
  end;
  Update_;
end;

procedure TSetupForm.CloseClick(Sender: TObject);
begin
  ModalResult := mrClose;
end;

function TSetupForm.DefaultTitle(const AC: TRolandCheck): string;
begin
  if AC.Title <> '' then Exit(AC.Title);
  case AC.Kind of
    rcPortIn: Result := 'MIDI IN port';
    rcPortOut: Result := 'MIDI OUT port';
    rcOutOpen: Result := 'MIDI OUT (TX) open';
    rcInOpen: Result := 'MIDI IN (RX) open';
    rcAnswer: Result := FSpec.DeviceName + ' answers (Device ID / Model)';
    rcRxCc: Result := FSpec.DeviceName + ' reports changes (C.C.)';
    rcRxMtc: Result := FSpec.DeviceName + ' sends time (MTC)';
    rcRxSysEx: Result := FSpec.DeviceName + ' sends SysEx';
    rcRxNote: Result := FSpec.DeviceName + ' sends notes';
    rcRxProgram: Result := FSpec.DeviceName + ' sends program changes';
  end;
end;

function TSetupForm.DefaultHint(const AC: TRolandCheck): string;
begin
  if AC.Hint <> '' then Exit(AC.Hint);
  case AC.Kind of
    rcPortIn, rcPortOut: Result := 'Click here to choose another port.';
    rcOutOpen: Result := 'Not confirmed yet: the ' + FSpec.DeviceName + ' has not answered.|Click here to test.';
    rcInOpen: Result := 'Nothing was received. Is the ' + FSpec.DeviceName + ' on and|the cable connected?';
    rcAnswer: Result := 'No answer from the ' + FSpec.DeviceName + '.|Check the cable, Device ID and Model ID.';
  else
    Result := 'Make a change on the ' + FSpec.DeviceName + ',|then click here to read it.';
  end;
end;

function TSetupForm.Evaluate(const AC: TRolandCheck): TMidiCheck;

  procedure Seen(AFlag: Boolean; var ACheck: TMidiCheck);
  begin
    ACheck.Ok := AFlag;
    if AFlag then ACheck.Detail := 'received' else ACheck.Detail := 'not read yet - click here to read it';
  end;

begin
  Result.Caption := DefaultTitle(AC);
  Result.Detail := 'Click here to test';
  Result.Fix := DefaultHint(AC);
  Result.Ok := False;
  Result.Clickable := True;
  case AC.Kind of
    rcPortIn, rcPortOut:
      begin
        Result.Detail := PortName(AC.Kind = rcPortIn);
        if Result.Detail = '' then Result.Detail := '(no MIDI port found)';
        Result.Ok := FChannel.Connected;
        if (not Result.Ok) and (FChannel.LastError <> '') then Result.Fix := FChannel.LastError;
      end;
    rcOutOpen:
      begin
        Result.Ok := FChannel.Connected and FChannel.Answered;
        if Result.Ok then Result.Detail := 'open, the ' + FSpec.DeviceName + ' answered';
      end;
    rcInOpen:
      begin
        Result.Ok := FChannel.Connected and (FChannel.RxCount > 0);
        if Result.Ok then Result.Detail := 'open, ' + IntToStr(FChannel.RxCount) + ' messages received';
      end;
    rcAnswer:
      begin
        Result.Ok := FChannel.Connected and FChannel.Answered;
        if Result.Ok then
          if Length(FChannel.IdentityReply) > 0 then Result.Detail := 'identity reply received'
          else Result.Detail := 'data received';
      end;
    rcRxCc: Seen(FSeenCc, Result);
    rcRxMtc: Seen(FSeenMtc, Result);
    rcRxSysEx: Seen(FSeenSysEx, Result);
    rcRxNote: Seen(FSeenNote, Result);
    rcRxProgram: Seen(FSeenProgram, Result);
  end;
end;

procedure TSetupForm.Update_;
var
  i: Integer;
  lChecks: TMidiChecks;
begin
  SetLength(lChecks, Length(FSpec.Checks));
  for i := 0 to High(lChecks) do
    lChecks[i] := Evaluate(FSpec.Checks[i]);
  FView.SetChecks(lChecks);
end;

procedure TSetupForm.Tick(Sender: TObject);
begin
  Update_;
end;

{$IFDEF FPC}
procedure TSetupForm.KeyDown(var Key: Word; Shift: TShiftState);
begin
  inherited KeyDown(Key, Shift);
  if Key = VK_ESCAPE then ModalResult := mrClose;
end;
{$ELSE}
procedure TSetupForm.KeyDown(var Key: Word; var KeyChar: WideChar; Shift: TShiftState);
begin
  inherited KeyDown(Key, KeyChar, Shift);
  if Key = vkEscape then ModalResult := mrClose;
end;
{$ENDIF}

function RunRolandMidiSetup(AChannel: TRolandChannel; const ASpec: TRolandSetupSpec;
  var AInName, AOutName: string): Boolean;
var
  lForm: TSetupForm;
begin
  lForm := TSetupForm.CreateSetup(Application, AChannel, ASpec, AInName, AOutName);
  try
    lForm.ShowModal;
    Result := lForm.FView.AllOk;
    AInName := lForm.PortName(True);
    AOutName := lForm.PortName(False);
  finally
    lForm.Free;
  end;
end;

end.
