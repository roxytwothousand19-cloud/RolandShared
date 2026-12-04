unit uRolandMidiSetup;

{$mode objfpc}{$H+}

{ Het MIDI SETUP-venster voor elk Roland-apparaat: een rij per controle, met een vinkje of een kruis en
  een uitleg wat je moet instellen als het niet lukt. Welke controles er komen kies je per apparaat; de
  rest (poorten openen, testen, wat er binnenkomt bijhouden) doet dit venster.

    Spec := RolandSetupSpec('VM-3100Pro', [rcPortIn, rcPortOut, rcOutOpen, rcInOpen, rcAnswer]);
    RolandSetupHint(Spec, rcAnswer, 'Check SYSTEM > MIDI: Device ID and Model ID.');   // eigen uitleg
    Spec.Probe := @RequestSomething;                // optioneel: wat de test naar het apparaat stuurt
    if RunRolandMidiSetup(Channel, Spec, lIn, lOut) then ...   // lIn/lOut: de gekozen poortnamen

  De controles
    rcPortIn, rcPortOut   de MIDI-poort; klik op de regel voor de volgende poort
    rcOutOpen             de uitgang is open en het apparaat heeft geantwoord
    rcInOpen              er is iets van het apparaat ontvangen
    rcAnswer              het apparaat antwoordt op SysEx (Device ID / Model ID kloppen)
    rcRxCc, rcRxMtc, rcRxSysEx, rcRxNote, rcRxProgram
                          er is zo'n bericht ontvangen (om te zien of het apparaat het stuurt)

  De host moet Channel.Poll blijven aanroepen (een timer) zolang het venster open is, zoals altijd. Het
  venster zet zichzelf in Channel.OnMidi en zet de vorige afhandeling terug bij het sluiten. }

interface

uses
  Classes, SysUtils, Controls, Graphics, Forms, ExtCtrls, LCLType, uRolandChannel;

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
  Math, uVsrTheme;

const
  clSetupBack = TColor($1E96F5);     // het oranje van het venster in de recorder
  clSetupEdge = TColor($0A2A5A);
  clSetupInk = TColor($101010);
  clSetupBad = TColor($1818D8);
  cRowH = 78;
  cRowGap = 6;
  cMargin = 8;
  cHead = 34;
  cFoot = 34;
  cWidth = 380;

type
  TCheckState = (csUnknown, csOk, csFail);

  TSetupRow = class(TCustomControl)
  private
    FTitle, FStatus, FHint: string;
    FState: TCheckState;
    FHover: Boolean;
    FOnRowClick: TNotifyEvent;
  protected
    procedure Paint; override;
    procedure Click; override;
    procedure MouseEnter; override;
    procedure MouseLeave; override;
  public
    constructor Create(AOwner: TComponent); override;
    procedure SetInfo(const ATitle, AStatus, AHint: string; AState: TCheckState);
    property OnRowClick: TNotifyEvent read FOnRowClick write FOnRowClick;
  end;

  TSetupForm = class(TForm)
  private
    FChannel: TRolandChannel;
    FSpec: TRolandSetupSpec;
    FRows: array of TSetupRow;
    FTimer: TTimer;
    FPrev: TRolandMidiEvent;
    FIns, FOuts: TStringList;
    FInIdx, FOutIdx: Integer;
    FAllOk: Boolean;
    FSeenCc, FSeenMtc, FSeenSysEx, FSeenNote, FSeenProgram: Boolean;
    FFootText: string;
    FFootOk: Boolean;
    procedure Midi(Sender: TObject; AOutgoing: Boolean; const ABytes: TBytes);
    procedure Tick(Sender: TObject);
    procedure RowClick(Sender: TObject);
    procedure OpenPorts;
    procedure RunTest;
    procedure Evaluate(AIndex: Integer);
    procedure Refresh;
    function DefaultTitle(const AC: TRolandCheck): string;
    function DefaultHint(const AC: TRolandCheck): string;
    function PortName(AIns: Boolean): string;
  protected
    procedure Paint; override;
    procedure MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
    procedure KeyDown(var Key: Word; Shift: TShiftState); override;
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
  while (lPos > 0) and (Result[lPos] in ['0'..'9']) do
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
  Result.ReadyText := 'THE ' + UpperCase(ADeviceName) + ' CAN BE CONTROLLED';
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

{ TSetupRow }

constructor TSetupRow.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  ControlStyle := ControlStyle + [csOpaque];
  DoubleBuffered := True;
  Cursor := crHandPoint;
end;

procedure TSetupRow.SetInfo(const ATitle, AStatus, AHint: string; AState: TCheckState);
begin
  if (ATitle = FTitle) and (AStatus = FStatus) and (AHint = FHint) and (AState = FState) then Exit;
  FTitle := ATitle; FStatus := AStatus; FHint := AHint; FState := AState;
  Invalidate;
end;

procedure TSetupRow.MouseEnter;
begin
  inherited MouseEnter;
  FHover := True;
  Invalidate;
end;

procedure TSetupRow.MouseLeave;
begin
  inherited MouseLeave;
  FHover := False;
  Invalidate;
end;

procedure TSetupRow.Click;
begin
  inherited Click;
  if Assigned(FOnRowClick) then FOnRowClick(Self);
end;

procedure TSetupRow.Paint;
var
  lR, lBox, lText: TRect;
  lSt: TTextStyle;
  lCx, lCy: Integer;
begin
  lR := ClientRect;
  Canvas.Brush.Color := clSetupBack;
  if FHover then Canvas.Brush.Color := TColor($40AAF8);
  Canvas.Pen.Color := clSetupInk;
  Canvas.Pen.Width := 2;
  Canvas.Rectangle(lR.Left + 1, lR.Top + 1, lR.Right - 1, lR.Bottom - 1);
  // het vakje met het vinkje of kruis
  lBox := Rect(lR.Right - 42, lR.Top + 6, lR.Right - 8, lR.Top + 38);
  Canvas.Brush.Color := clSetupBack;
  Canvas.Pen.Width := 2;
  Canvas.Rectangle(lBox);
  lCx := (lBox.Left + lBox.Right) div 2;
  lCy := (lBox.Top + lBox.Bottom) div 2;
  Canvas.Pen.Width := 4;
  case FState of
    csOk:
      begin
        Canvas.Pen.Color := clSetupInk;
        Canvas.MoveTo(lCx - 12, lCy);
        Canvas.LineTo(lCx - 4, lCy + 9);
        Canvas.LineTo(lCx + 13, lCy - 11);
      end;
    csFail:
      begin
        Canvas.Pen.Color := clSetupBad;
        Canvas.MoveTo(lCx - 11, lCy - 11);
        Canvas.LineTo(lCx + 12, lCy + 12);
        Canvas.MoveTo(lCx + 12, lCy - 11);
        Canvas.LineTo(lCx - 11, lCy + 12);
      end;
  end;
  // de tekst
  Canvas.Brush.Style := bsClear;
  Canvas.Font.Name := VSR_FONT;
  Canvas.Font.Color := clSetupInk;
  Canvas.Font.Quality := fqAntialiased;
  Canvas.Font.Height := -15;
  Canvas.Font.Style := [fsBold];
  lSt := Canvas.TextStyle;
  lSt.Wordbreak := False;
  lSt.SingleLine := True;
  lSt.Clipping := True;
  lSt.EndEllipsis := True;
  lText := Rect(lR.Left + 8, lR.Top + 4, lBox.Left - 6, lR.Top + 22);
  Canvas.TextRect(lText, lText.Left, lText.Top, FTitle, lSt);
  Canvas.Font.Height := -12;
  Canvas.Font.Style := [];
  lText := Rect(lR.Left + 8, lR.Top + 23, lBox.Left - 6, lR.Top + 38);
  Canvas.TextRect(lText, lText.Left, lText.Top, FStatus, lSt);
  Canvas.Font.Height := -11;
  lSt.SingleLine := False;
  lSt.Wordbreak := True;
  lSt.EndEllipsis := False;
  lText := Rect(lR.Left + 8, lR.Top + 40, lR.Right - 8, lR.Bottom - 3);
  Canvas.TextRect(lText, lText.Left, lText.Top, FHint, lSt);
end;

{ TSetupForm }

constructor TSetupForm.CreateSetup(AOwner: TComponent; AChannel: TRolandChannel; const ASpec: TRolandSetupSpec;
  const AInName, AOutName: string);
var
  i: Integer;
begin
  inherited CreateNew(AOwner);
  FChannel := AChannel;
  FSpec := ASpec;
  BorderStyle := bsNone;
  Position := poScreenCenter;
  KeyPreview := True;
  DoubleBuffered := True;
  Color := clSetupBack;
  ClientWidth := cWidth;
  ClientHeight := cHead + Length(FSpec.Checks) * (cRowH + cRowGap) + cFoot + cMargin;
  FIns := TStringList.Create;
  FOuts := TStringList.Create;
  FChannel.ListPorts(FIns, FOuts);
  FInIdx := FIns.IndexOf(AInName);
  FOutIdx := FOuts.IndexOf(AOutName);
  if FInIdx < 0 then FInIdx := 0;
  if FOutIdx < 0 then FOutIdx := 0;
  SetLength(FRows, Length(FSpec.Checks));
  for i := 0 to High(FRows) do
  begin
    FRows[i] := TSetupRow.Create(Self);
    FRows[i].Parent := Self;
    FRows[i].SetBounds(cMargin, cHead + i * (cRowH + cRowGap), cWidth - 2 * cMargin, cRowH);
    FRows[i].Tag := i;
    FRows[i].OnRowClick := @RowClick;
  end;
  FPrev := FChannel.OnMidi;
  FChannel.OnMidi := @Midi;
  FTimer := TTimer.Create(Self);
  FTimer.Interval := 200;
  FTimer.OnTimer := @Tick;
  if not FChannel.Connected then
    OpenPorts
  else
    RunTest;
  Refresh;
end;

destructor TSetupForm.Destroy;
begin
  if Assigned(FChannel) then FChannel.OnMidi := FPrev;
  FIns.Free;
  FOuts.Free;
  inherited Destroy;
end;

procedure TSetupForm.Midi(Sender: TObject; AOutgoing: Boolean; const ABytes: TBytes);
var
  lSt: Byte;
begin
  if Assigned(FPrev) then FPrev(Sender, AOutgoing, ABytes);
  if AOutgoing or (Length(ABytes) = 0) then Exit;
  lSt := ABytes[0];
  case lSt of
    $B0..$BF: FSeenCc := True;
    $90..$9F, $80..$8F: FSeenNote := True;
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
  if Assigned(FSpec.Probe) then FSpec.Probe();
end;

procedure TSetupForm.RowClick(Sender: TObject);
var
  lKind: TRolandCheckKind;
begin
  lKind := FSpec.Checks[TSetupRow(Sender).Tag].Kind;
  case lKind of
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
  Refresh;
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
    rcPortIn, rcPortOut: Result := 'Click here to try another port.';
    rcOutOpen: Result := 'Not confirmed yet: the ' + FSpec.DeviceName + ' has not answered. Click here to test.';
    rcInOpen: Result := 'Nothing was received. Is the ' + FSpec.DeviceName + ' on and the cable connected? Try another port.';
    rcAnswer: Result := 'No answer from the ' + FSpec.DeviceName + '. Check the cable and the Device ID and Model ID.';
  else
    Result := 'Not received yet. Make a change on the ' + FSpec.DeviceName + ', then click here to read it.';
  end;
end;

procedure TSetupForm.Evaluate(AIndex: Integer);
var
  lC: TRolandCheck;
  lState: TCheckState;
  lStatus, lHint: string;

  procedure Seen(AFlag: Boolean);
  begin
    if AFlag then
    begin
      lState := csOk; lStatus := 'received'; lHint := '';
    end
    else
    begin
      lState := csFail; lStatus := 'not read yet - click here to read it'; lHint := DefaultHint(lC);
    end;
  end;

begin
  lC := FSpec.Checks[AIndex];
  lState := csFail;
  lStatus := '';
  lHint := DefaultHint(lC);
  case lC.Kind of
    rcPortIn, rcPortOut:
      begin
        lStatus := PortName(lC.Kind = rcPortIn);
        if lStatus = '' then lStatus := '(no MIDI port found)';
        if FChannel.Connected then
        begin
          lState := csOk;
          lHint := '';
        end
        else if FChannel.LastError <> '' then
          lHint := FChannel.LastError;
      end;
    rcOutOpen:
      begin
        lStatus := 'Click here to test';
        if FChannel.Connected and FChannel.Answered then
        begin
          lState := csOk; lStatus := 'open, the ' + FSpec.DeviceName + ' answered'; lHint := '';
        end;
      end;
    rcInOpen:
      begin
        lStatus := 'Click here to test';
        if FChannel.Connected and (FChannel.RxCount > 0) then
        begin
          lState := csOk; lStatus := 'open, ' + IntToStr(FChannel.RxCount) + ' messages received'; lHint := '';
        end;
      end;
    rcAnswer:
      begin
        lStatus := 'Click here to test';
        if FChannel.Connected and FChannel.Answered then
        begin
          lState := csOk; lHint := '';
          if Length(FChannel.IdentityReply) > 0 then lStatus := 'identity reply received'
          else lStatus := 'data received';
        end;
      end;
    rcRxCc: Seen(FSeenCc);
    rcRxMtc: Seen(FSeenMtc);
    rcRxSysEx: Seen(FSeenSysEx);
    rcRxNote: Seen(FSeenNote);
    rcRxProgram: Seen(FSeenProgram);
  end;
  FRows[AIndex].SetInfo(DefaultTitle(lC), lStatus, lHint, lState);
  if lState <> csOk then FAllOk := False;
end;

procedure TSetupForm.Refresh;
var
  i: Integer;
  lText: string;
begin
  FAllOk := True;
  for i := 0 to High(FRows) do
    Evaluate(i);
  if FAllOk then lText := FSpec.ReadyText else lText := FSpec.NotReadyText;
  if (lText <> FFootText) or (FAllOk <> FFootOk) then
  begin
    FFootText := lText;
    FFootOk := FAllOk;
    Invalidate;
  end;
end;

procedure TSetupForm.Tick(Sender: TObject);
begin
  Refresh;
end;

procedure TSetupForm.Paint;
var
  lSt: TTextStyle;
  lR: TRect;
begin
  Canvas.Brush.Color := clSetupBack;
  Canvas.Pen.Color := clSetupInk;
  Canvas.Pen.Width := 3;
  Canvas.Rectangle(0, 0, Width, Height);
  Canvas.Brush.Style := bsClear;
  Canvas.Font.Name := VSR_FONT;
  Canvas.Font.Quality := fqAntialiased;
  Canvas.Font.Color := clSetupInk;
  Canvas.Font.Height := -17;
  Canvas.Font.Style := [fsBold];
  lSt := Canvas.TextStyle;
  lSt.Layout := tlCenter;
  lSt.SingleLine := True;
  lR := Rect(12, 4, Width - 50, cHead - 2);
  Canvas.TextRect(lR, lR.Left, lR.Top, 'MIDI SETUP', lSt);
  // het sluitvakje
  Canvas.Brush.Color := clSetupBack;
  Canvas.Pen.Width := 2;
  Canvas.Rectangle(Width - 38, 6, Width - 10, cHead - 6);
  Canvas.Brush.Style := bsClear;
  lSt.Alignment := taCenter;
  lR := Rect(Width - 38, 6, Width - 10, cHead - 6);
  Canvas.TextRect(lR, lR.Left, lR.Top, 'X', lSt);
  // onderaan
  Canvas.Font.Height := -14;
  lR := Rect(8, Height - cFoot - 2, Width - 8, Height - 6);
  Canvas.TextRect(lR, lR.Left, lR.Top, FFootText, lSt);
end;

procedure TSetupForm.MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  inherited MouseDown(Button, Shift, X, Y);
  if (X >= Width - 38) and (X <= Width - 10) and (Y >= 6) and (Y <= cHead - 6) then
    ModalResult := mrClose;
end;

procedure TSetupForm.KeyDown(var Key: Word; Shift: TShiftState);
begin
  inherited KeyDown(Key, Shift);
  if Key = VK_ESCAPE then ModalResult := mrClose;
end;

function RunRolandMidiSetup(AChannel: TRolandChannel; const ASpec: TRolandSetupSpec;
  var AInName, AOutName: string): Boolean;
var
  lForm: TSetupForm;
begin
  lForm := TSetupForm.CreateSetup(Application, AChannel, ASpec, AInName, AOutName);
  try
    lForm.ShowModal;
    Result := lForm.FAllOk;
    AInName := lForm.PortName(True);
    AOutName := lForm.PortName(False);
  finally
    lForm.Free;
  end;
end;

end.
