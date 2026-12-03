unit uKnob;

{$mode objfpc}{$H+}

{ Een draaiknop als LCL-besturing. De rekenkant staat in uKnobModel, het tekenen in uKnobPaint; hier
  zit alleen wat bij het venster hoort: muis, wiel, toetsen, focus en de teksten rond een keuzeknop.

  Bediening
    muis      doorlopende knop (ksDial): omhoog of omlaag slepen, Shift = nauwkeurig;
              keuzeknop (ksSelector): klikken of slepen, de wijzer volgt de muis rond de knop;
    wiel      een stap per klik, met Shift een tiende van het bereik;
    toetsen   pijlen = een stap, PgUp/PgDn = groot, Home/End = minimum/maximum;
    dubbelklik zet de knop terug op de standaardwaarde.

  Geen geregistreerde component: maak hem in code, bijvoorbeeld
    lKnob := TKnob.Create(Self); lKnob.Parent := Self; lKnob.SetRange(0, 127, 64);

  OnChange komt bij elke verandering door de gebruiker of via Value. SetValueSilent past de knop
  aan zonder OnChange, voor als de waarde van de MC-303 zelf komt (anders stuurt de knop hem weer
  terug). }

interface

uses
  Classes, SysUtils, Math, Controls, Graphics, LCLType, BGRABitmap, BGRABitmapTypes,
  uKnobModel, uKnobPaint;

type
  TKnob = class(TCustomControl)
  private
    FModel: TKnobModel;
    FValue: Integer;
    FStyle: TKnobStyle;
    FLabels: TStringList;
    FLabelColor: TColor;
    FTickCount: Integer;
    FBmp: TBGRABitmap;
    FOnChange: TNotifyEvent;
    FDragging: Boolean;
    FDragY: Integer;
    FDragStart: Integer;
    procedure SetValue(AValue: Integer);
    procedure SetStyle(AValue: TKnobStyle);
    procedure SetLabels(AValue: TStrings);
    function GetLabels: TStrings;
    procedure SetLabelColor(AValue: TColor);
    procedure SetTickCount(AValue: Integer);
    function GetMin: Integer;
    function GetMax: Integer;
    function GetDefaultValue: Integer;
    function LabelMargin: Integer;
    function LabelHalfHeight(ASide: Integer): Integer;
    function KnobArea: TRect;
    procedure ChangeTo(AValue: Integer);
    procedure SetFromPoint(X, Y: Integer);
    procedure DrawLabels(const AArea: TRect);
  protected
    procedure Paint; override;
    procedure MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
    procedure MouseMove(Shift: TShiftState; X, Y: Integer); override;
    procedure MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
    procedure DblClick; override;
    function DoMouseWheel(Shift: TShiftState; WheelDelta: Integer; MousePos: TPoint): Boolean;
      override;
    procedure KeyDown(var Key: Word; Shift: TShiftState); override;
    procedure DoEnter; override;
    procedure DoExit; override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    procedure SetRange(AMin, AMax, ADefault: Integer);
    procedure SetValueSilent(AValue: Integer);
    property Min: Integer read GetMin;
    property Max: Integer read GetMax;
    property DefaultValue: Integer read GetDefaultValue;
    { De waarde, binnen Min..Max. }
    property Value: Integer read FValue write SetValue;
    property Style: TKnobStyle read FStyle write SetStyle;
    { De namen rond een keuzeknop, bij Min, Min+1, ... Meestal evenveel als er standen zijn. }
    property Labels: TStrings read GetLabels write SetLabels;
    property LabelColor: TColor read FLabelColor write SetLabelColor;
    { Het aantal streepjes rond een ronde knop; 0 = vanzelf. Voor een knop met een paar vaste
      standen: zet het op het aantal standen (bijvoorbeeld 3). }
    property TickCount: Integer read FTickCount write SetTickCount;
    property OnChange: TNotifyEvent read FOnChange write FOnChange;
    property Color;
    property Font;
    property ParentColor;
    property TabStop;
    property TabOrder;
    property Enabled;
    property Visible;
  end;

implementation

const
  cLabelGap = 4;                    // pixels tussen de knop en de tekst

constructor TKnob.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FModel := KnobModel(0, 127, 64);
  FValue := FModel.Default;
  FStyle := ksDial;
  FLabels := TStringList.Create;
  FLabelColor := clWhite;
  ParentColor := True;
  TabStop := True;
  ControlStyle := ControlStyle + [csOpaque];
  Font.Size := 8;
  Width := 44;
  Height := 44;
end;

destructor TKnob.Destroy;
begin
  FBmp.Free;
  FLabels.Free;
  inherited Destroy;
end;

procedure TKnob.SetRange(AMin, AMax, ADefault: Integer);
begin
  FModel := KnobModel(AMin, AMax, ADefault);
  FValue := KnobClamp(FModel, FValue);
  Invalidate;
end;

function TKnob.GetMin: Integer;
begin
  Result := FModel.Min;
end;

function TKnob.GetMax: Integer;
begin
  Result := FModel.Max;
end;

function TKnob.GetDefaultValue: Integer;
begin
  Result := FModel.Default;
end;

procedure TKnob.SetValue(AValue: Integer);
begin
  ChangeTo(AValue);
end;

procedure TKnob.SetValueSilent(AValue: Integer);
begin
  AValue := KnobClamp(FModel, AValue);
  if AValue = FValue then Exit;
  FValue := AValue;
  Invalidate;
end;

procedure TKnob.ChangeTo(AValue: Integer);
begin
  AValue := KnobClamp(FModel, AValue);
  if AValue = FValue then Exit;
  FValue := AValue;
  Invalidate;
  if Assigned(FOnChange) then
    FOnChange(Self);
end;

procedure TKnob.SetStyle(AValue: TKnobStyle);
begin
  if FStyle = AValue then Exit;
  FStyle := AValue;
  Invalidate;
end;

procedure TKnob.SetLabels(AValue: TStrings);
begin
  FLabels.Assign(AValue);
  Invalidate;
end;

function TKnob.GetLabels: TStrings;
begin
  Result := FLabels;
end;

procedure TKnob.SetTickCount(AValue: Integer);
begin
  if FTickCount = AValue then Exit;
  FTickCount := AValue;
  Invalidate;
end;

procedure TKnob.SetLabelColor(AValue: TColor);
begin
  if FLabelColor = AValue then Exit;
  FLabelColor := AValue;
  Invalidate;
end;

{ De breedte die links en rechts van de knop voor de teksten nodig is. }
function TKnob.LabelMargin: Integer;
var
  i, lW: Integer;
begin
  Result := 0;
  if (FStyle <> ksSelector) or (FLabels.Count = 0) then Exit;
  Canvas.Font.Assign(Font);
  for i := 0 to FLabels.Count - 1 do
  begin
    lW := Canvas.TextWidth(FLabels[i]);
    if lW > Result then Result := lW;
  end;
  Inc(Result, cLabelGap);
end;

{ De halve hoogte die een knop met zijde ASide en zijn teksten samen nodig hebben, gemeten vanaf
  het middelpunt. Teksten recht boven of onder staan boven of onder het punt, de rest er
  verticaal omheen gecentreerd (zie DrawLabels). }
function TKnob.LabelHalfHeight(ASide: Integer): Integer;
var
  i: Integer;
  lA, lR: Double;
  lTh, lExtent: Integer;
begin
  Result := ASide div 2;
  if (FStyle <> ksSelector) or (FLabels.Count = 0) then Exit;
  Canvas.Font.Assign(Font);
  lTh := Canvas.TextHeight('Ag');
  lR := ASide / 2 + cLabelGap;
  for i := 0 to FLabels.Count - 1 do
  begin
    lA := DegToRad(KnobAngle(FModel, FModel.Min + i));
    if Abs(Sin(lA)) <= 0.3 then
      lExtent := Ceil(Abs(lR * Cos(lA))) + lTh
    else
      lExtent := Ceil(Abs(lR * Cos(lA))) + lTh div 2 + 1;
    if lExtent > Result then Result := lExtent;
  end;
end;

function TKnob.KnobArea: TRect;
var
  lSide, lMargin: Integer;
begin
  lMargin := LabelMargin;
  lSide := Math.Min(Height, Width - 2 * lMargin);
  // de knop kleiner maken als de teksten boven en onder anders niet in de besturing passen
  while (lSide > 8) and (LabelHalfHeight(lSide) > Height div 2) do
    Dec(lSide, 2);
  if lSide < 4 then lSide := 4;
  Result.Left := (Width - lSide) div 2;
  Result.Top := (Height - lSide) div 2;
  Result.Right := Result.Left + lSide;
  Result.Bottom := Result.Top + lSide;
end;

procedure TKnob.DrawLabels(const AArea: TRect);
var
  i: Integer;
  lA, lSin, lCos, lR, lCx, lCy: Double;
  lX, lY, lW, lH: Integer;
begin
  if (FStyle <> ksSelector) or (FLabels.Count = 0) then Exit;
  Canvas.Font.Assign(Font);
  Canvas.Font.Color := FLabelColor;
  Canvas.Brush.Style := bsClear;
  lCx := (AArea.Left + AArea.Right) / 2;
  lCy := (AArea.Top + AArea.Bottom) / 2;
  lR := (AArea.Right - AArea.Left) / 2 + cLabelGap;
  for i := 0 to FLabels.Count - 1 do
  begin
    lA := DegToRad(KnobAngle(FModel, FModel.Min + i));
    lSin := Sin(lA);
    lCos := Cos(lA);
    lW := Canvas.TextWidth(FLabels[i]);
    lH := Canvas.TextHeight(FLabels[i]);
    lX := Round(lCx + lR * lSin);
    lY := Round(lCy - lR * lCos);
    if lSin > 0.3 then
      // rechts van de knop: de tekst begint bij het punt
    else if lSin < -0.3 then
      lX := lX - lW                                  // links: de tekst eindigt bij het punt
    else
      lX := lX - lW div 2;                           // boven of onder: gecentreerd
    if Abs(lSin) > 0.3 then
      lY := lY - lH div 2                            // naast de knop: verticaal om het punt
    else if lCos > 0 then
      lY := lY - lH                                  // recht boven: de tekst staat boven het punt
    else
      ;                                              // recht onder: de tekst begint bij het punt
    Canvas.TextOut(lX, lY, FLabels[i]);
  end;
end;

procedure TKnob.Paint;
var
  lArea: TRect;
begin
  if (FBmp = nil) or (FBmp.Width <> Width) or (FBmp.Height <> Height) then
  begin
    FBmp.Free;
    FBmp := TBGRABitmap.Create(Width, Height);
  end;
  FBmp.Fill(ColorToBGRA(ColorToRGB(Color)));
  lArea := KnobArea;
  DrawKnob(FBmp, lArea, KnobAngle(FModel, FValue), FStyle, Focused, Enabled, FTickCount);
  FBmp.Draw(Canvas, 0, 0, True);
  DrawLabels(lArea);
end;

procedure TKnob.SetFromPoint(X, Y: Integer);
var
  lArea: TRect;
  lDx, lDy: Double;
begin
  lArea := KnobArea;
  lDx := X - (lArea.Left + lArea.Right) / 2;
  lDy := Y - (lArea.Top + lArea.Bottom) / 2;
  if Sqrt(lDx * lDx + lDy * lDy) < (lArea.Right - lArea.Left) * 0.12 then Exit;  // te dicht bij het midden
  ChangeTo(KnobValueFromAngle(FModel, KnobAngleOfPoint(lDx, lDy)));
end;

procedure TKnob.MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  inherited MouseDown(Button, Shift, X, Y);
  if Button <> mbLeft then Exit;
  if CanFocus then SetFocus;
  FDragging := True;
  FDragY := Y;
  FDragStart := FValue;
  MouseCapture := True;
  if FStyle = ksSelector then
    SetFromPoint(X, Y);
end;

procedure TKnob.MouseMove(Shift: TShiftState; X, Y: Integer);
begin
  inherited MouseMove(Shift, X, Y);
  if not FDragging then Exit;
  if FStyle = ksSelector then
    SetFromPoint(X, Y)
  else
    ChangeTo(KnobDragValue(FModel, FDragStart, FDragY - Y, ssShift in Shift));
end;

procedure TKnob.MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  inherited MouseUp(Button, Shift, X, Y);
  if Button <> mbLeft then Exit;
  FDragging := False;
  MouseCapture := False;
end;

procedure TKnob.DblClick;
begin
  inherited DblClick;
  ChangeTo(FModel.Default);
end;

function TKnob.DoMouseWheel(Shift: TShiftState; WheelDelta: Integer; MousePos: TPoint): Boolean;
begin
  ChangeTo(KnobStepValue(FModel, FValue, WheelDelta div 120, ssShift in Shift));
  Result := True;
end;

procedure TKnob.KeyDown(var Key: Word; Shift: TShiftState);
begin
  inherited KeyDown(Key, Shift);
  case Key of
    VK_UP, VK_RIGHT: ChangeTo(KnobStepValue(FModel, FValue, 1));
    VK_DOWN, VK_LEFT: ChangeTo(KnobStepValue(FModel, FValue, -1));
    VK_PRIOR: ChangeTo(KnobStepValue(FModel, FValue, 1, True));
    VK_NEXT: ChangeTo(KnobStepValue(FModel, FValue, -1, True));
    VK_HOME: ChangeTo(FModel.Min);
    VK_END: ChangeTo(FModel.Max);
  else
    Exit;
  end;
  Key := 0;
end;

procedure TKnob.DoEnter;
begin
  inherited DoEnter;
  Invalidate;
end;

procedure TKnob.DoExit;
begin
  inherited DoExit;
  Invalidate;
end;

end.
