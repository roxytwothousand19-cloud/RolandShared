unit uVsrKnob;

{$mode objfpc}{$H+}

{ Een draaiknop in de stijl van de recorder (de send- en pan-knoppen van de mixerstrips): een donker rond
  vlak met een lichtblauwe wijzer, en een boog die laat zien hoe ver hij open staat (bij Bipolar vanaf het
  midden, voor pan en EQ-versterking).

  Bediening
    slepen          omhoog = hoger, 150 pixels is het hele bereik; met Shift tien keer nauwkeuriger;
    muiswiel        een stap per klik, met Shift een tiende van het bereik;
    dubbelklik of rechtsklik   terug naar de standaardwaarde;
    pijltoetsen, PgUp/PgDn, Home/End   als je hem met Tab of een klik gekozen hebt.

  OnChange komt bij elke verandering door de gebruiker of via Value; SetValueSilent past hem aan zonder
  OnChange, voor een waarde die van het apparaat zelf komt. }

interface

uses
  Classes, SysUtils, Math, Controls, Graphics, LCLType, BGRABitmap, BGRABitmapTypes, uVsrTheme, uVsrControl;

type
  TVsrKnob = class(TVsrControl)
  private
    FMin, FMax, FDefault, FValue: Integer;
    FBipolar: Boolean;
    FDragging: Boolean;
    FDragY: Integer;
    FDragStart: Double;
    FOnChange: TNotifyEvent;
    FOnFormat: TVsrFormatEvent;
    procedure SetValue(AValue: Integer);
    procedure SetBipolar(AValue: Boolean);
    function Norm: Double;
    procedure ChangeTo(AValue: Integer);
  protected
    procedure Paint; override;
    procedure MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
    procedure MouseMove(Shift: TShiftState; X, Y: Integer); override;
    procedure MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
    procedure DblClick; override;
    function DoMouseWheel(Shift: TShiftState; WheelDelta: Integer; MousePos: TPoint): Boolean; override;
    procedure KeyDown(var Key: Word; Shift: TShiftState); override;
  public
    constructor Create(AOwner: TComponent); override;
    procedure SetRange(AMin, AMax, ADefault: Integer);
    procedure SetValueSilent(AValue: Integer);
    function ValueText: string; override;
    property Min: Integer read FMin;
    property Max: Integer read FMax;
    property DefaultValue: Integer read FDefault;
    property Value: Integer read FValue write SetValue;
    property Bipolar: Boolean read FBipolar write SetBipolar;
    property OnChange: TNotifyEvent read FOnChange write FOnChange;
    property OnFormat: TVsrFormatEvent read FOnFormat write FOnFormat;
    property TabStop default True;
  end;

implementation

const
  cArcFrom = -135;                  // graden vanaf boven, zoals in de recorder
  cArcTo = 135;
  cDragRange = 150;

constructor TVsrKnob.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FMin := 0; FMax := 127; FDefault := 0;
  TabStop := True;
  Width := 32;
  Height := 32;
  Cursor := crSizeNS;
end;

procedure TVsrKnob.SetRange(AMin, AMax, ADefault: Integer);
begin
  FMin := AMin; FMax := AMax; FDefault := ADefault;
  FValue := EnsureRange(FValue, FMin, FMax);
  Invalidate;
end;

procedure TVsrKnob.SetBipolar(AValue: Boolean);
begin
  if FBipolar = AValue then Exit;
  FBipolar := AValue;
  Invalidate;
end;

function TVsrKnob.Norm: Double;
begin
  if FMax = FMin then Result := 0 else Result := (FValue - FMin) / (FMax - FMin);
end;

procedure TVsrKnob.SetValueSilent(AValue: Integer);
begin
  AValue := EnsureRange(AValue, FMin, FMax);
  if AValue = FValue then Exit;
  FValue := AValue;
  Invalidate;
end;

procedure TVsrKnob.ChangeTo(AValue: Integer);
begin
  AValue := EnsureRange(AValue, FMin, FMax);
  if AValue = FValue then Exit;
  FValue := AValue;
  Invalidate;
  if Assigned(FOnChange) then FOnChange(Self);
end;

procedure TVsrKnob.SetValue(AValue: Integer);
begin
  ChangeTo(AValue);
end;

function TVsrKnob.ValueText: string;
begin
  if Assigned(FOnFormat) then Result := FOnFormat(Self, FValue) else Result := IntToStr(FValue);
end;

procedure TVsrKnob.Paint;
var
  lBmp: TBGRABitmap;
  lCx, lCy, lR, lAng, lFrom, lTo, lA: Double;
  lPts: array of TPointF;
  i, lN: Integer;
begin
  lBmp := BeginDraw;
  lCx := Width / 2;
  lCy := Height / 2;
  lR := Math.Min(Width, Height) / 2 - 1;
  // het vlak, met een lichte rand als hij de aandacht heeft
  lBmp.FillEllipseAntialias(lCx, lCy, lR, lR, VsrBGRA(clVsrKnobEdge));
  lBmp.FillEllipseAntialias(lCx, lCy, lR - 1.5, lR - 1.5, VsrBGRA(clVsrInk));
  if Focused or Hover then
    lBmp.EllipseAntialias(lCx, lCy, lR - 0.5, lR - 0.5, VsrBGRA(clVsrAccent), 1);
  // de boog van het begin (of het midden) tot de waarde
  lAng := cArcFrom + (cArcTo - cArcFrom) * Norm;
  if FBipolar then lFrom := (cArcFrom + cArcTo) / 2 else lFrom := cArcFrom;
  lTo := lAng;
  if lTo < lFrom then begin lA := lFrom; lFrom := lTo; lTo := lA; end;
  lN := Math.Max(2, Round((lTo - lFrom) / 6));
  if lTo - lFrom > 0.5 then
  begin
    SetLength(lPts, lN + 1);
    for i := 0 to lN do
    begin
      lA := DegToRad(lFrom + (lTo - lFrom) * i / lN);
      lPts[i] := PointF(lCx + Sin(lA) * (lR - 3.5), lCy - Cos(lA) * (lR - 3.5));
    end;
    lBmp.DrawPolyLineAntialias(lPts, VsrBGRA(clVsrAccent), 1.8);
  end;
  // de wijzer
  lA := DegToRad(lAng);
  lBmp.DrawLineAntialias(lCx + Sin(lA) * lR * 0.25, lCy - Cos(lA) * lR * 0.25,
    lCx + Sin(lA) * lR * 0.72, lCy - Cos(lA) * lR * 0.72, VsrBGRA(clVsrAccent), 2);
  EndDraw;
end;

procedure TVsrKnob.MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  inherited MouseDown(Button, Shift, X, Y);
  if CanFocus then SetFocus;
  if Button = mbRight then
  begin
    ChangeTo(FDefault);
    Exit;
  end;
  if Button <> mbLeft then Exit;
  FDragging := True;
  FDragY := Y;
  FDragStart := Norm;
  MouseCapture := True;
end;

procedure TVsrKnob.MouseMove(Shift: TShiftState; X, Y: Integer);
var
  lDelta: Double;
begin
  inherited MouseMove(Shift, X, Y);
  if not FDragging then Exit;
  lDelta := (FDragY - Y) / cDragRange;
  if ssShift in Shift then lDelta := lDelta / 10;
  ChangeTo(FMin + Round((FMax - FMin) * EnsureRange(FDragStart + lDelta, 0, 1)));
end;

procedure TVsrKnob.MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  inherited MouseUp(Button, Shift, X, Y);
  FDragging := False;
  MouseCapture := False;
end;

procedure TVsrKnob.DblClick;
begin
  inherited DblClick;
  ChangeTo(FDefault);
end;

function TVsrKnob.DoMouseWheel(Shift: TShiftState; WheelDelta: Integer; MousePos: TPoint): Boolean;
var
  lStep: Integer;
begin
  lStep := 1;
  if ssShift in Shift then lStep := Math.Max(1, (FMax - FMin) div 10);
  if WheelDelta > 0 then ChangeTo(FValue + lStep) else ChangeTo(FValue - lStep);
  Result := True;
end;

procedure TVsrKnob.KeyDown(var Key: Word; Shift: TShiftState);
var
  lBig: Integer;
begin
  inherited KeyDown(Key, Shift);
  lBig := Math.Max(1, (FMax - FMin) div 10);
  case Key of
    VK_UP, VK_RIGHT: ChangeTo(FValue + 1);
    VK_DOWN, VK_LEFT: ChangeTo(FValue - 1);
    VK_PRIOR: ChangeTo(FValue + lBig);
    VK_NEXT: ChangeTo(FValue - lBig);
    VK_HOME: ChangeTo(FMin);
    VK_END: ChangeTo(FMax);
  else
    Exit;
  end;
  Key := 0;
end;

end.
