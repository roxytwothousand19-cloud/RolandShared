unit uVsrFader;

{$mode objfpc}{$H+}

{ Een staande fader in de stijl van de mixer van de recorder: een donkere baan met het deel onder het
  hendel in het accentblauw, en een lichtgrijs hendel. Optioneel een rij streepjes (Ticks) langs de baan
  en een Zero-streep (de 0 dB-stand).

  Bediening
    klikken zet het hendel daar, daarna slepen; met Shift beweegt het hendel tien keer langzamer mee;
    muiswiel een stap, met Shift een tiende van het bereik;
    dubbelklik of rechtsklik terug naar de standaardwaarde;
    pijltoetsen, PgUp/PgDn, Home/End na een klik of Tab.

  OnChange komt bij een verandering door de gebruiker of via Value; SetValueSilent zonder OnChange. }

interface

uses
  Classes, SysUtils, Math, Controls, Graphics, LCLType, BGRABitmap, BGRABitmapTypes, uVsrTheme, uVsrControl;

type
  TVsrFader = class(TVsrControl)
  private
    FMin, FMax, FDefault, FValue: Integer;
    FZero: Integer;
    FHasZero: Boolean;
    FDragging: Boolean;
    FDragStartPos: Double;
    FDragStartValue: Integer;
    FFine: Boolean;
    FOnChange: TNotifyEvent;
    FOnFormat: TVsrFormatEvent;
    procedure SetValue(AValue: Integer);
    function TrackTop: Integer;
    function TrackBottom: Integer;
    function PosOfValue(AValue: Integer): Double;
    function ValueOfPos(APos: Double): Integer;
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
    { De waarde die een streepje langs de baan krijgt (bijvoorbeeld 0 dB). }
    procedure SetZeroMark(AValue: Integer);
    function ValueText: string; override;
    property Min: Integer read FMin;
    property Max: Integer read FMax;
    property DefaultValue: Integer read FDefault;
    property Value: Integer read FValue write SetValue;
    property OnChange: TNotifyEvent read FOnChange write FOnChange;
    property OnFormat: TVsrFormatEvent read FOnFormat write FOnFormat;
    property TabStop default True;
  end;

implementation

const
  cHandleW = 20;
  cHandleH = 10;
  cPad = 6;

constructor TVsrFader.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FMin := 0; FMax := 127; FDefault := 100;
  TabStop := True;
  Width := 28;
  Height := 140;
  Cursor := crHandPoint;
end;

procedure TVsrFader.SetRange(AMin, AMax, ADefault: Integer);
begin
  FMin := AMin; FMax := AMax; FDefault := ADefault;
  FValue := EnsureRange(FValue, FMin, FMax);
  Invalidate;
end;

procedure TVsrFader.SetZeroMark(AValue: Integer);
begin
  FZero := AValue;
  FHasZero := True;
  Invalidate;
end;

function TVsrFader.TrackTop: Integer;
begin
  Result := cPad + cHandleH div 2;
end;

function TVsrFader.TrackBottom: Integer;
begin
  Result := Height - cPad - cHandleH div 2;
end;

function TVsrFader.PosOfValue(AValue: Integer): Double;
begin
  if FMax = FMin then Exit(TrackBottom);
  Result := TrackBottom - (AValue - FMin) / (FMax - FMin) * (TrackBottom - TrackTop);
end;

function TVsrFader.ValueOfPos(APos: Double): Integer;
begin
  Result := FMin + Round((TrackBottom - APos) / Math.Max(1, TrackBottom - TrackTop) * (FMax - FMin));
  Result := EnsureRange(Result, FMin, FMax);
end;

procedure TVsrFader.SetValueSilent(AValue: Integer);
begin
  AValue := EnsureRange(AValue, FMin, FMax);
  if AValue = FValue then Exit;
  FValue := AValue;
  Invalidate;
end;

procedure TVsrFader.ChangeTo(AValue: Integer);
begin
  AValue := EnsureRange(AValue, FMin, FMax);
  if AValue = FValue then Exit;
  FValue := AValue;
  Invalidate;
  if Assigned(FOnChange) then FOnChange(Self);
end;

procedure TVsrFader.SetValue(AValue: Integer);
begin
  ChangeTo(AValue);
end;

function TVsrFader.ValueText: string;
begin
  if Assigned(FOnFormat) then Result := FOnFormat(Self, FValue) else Result := IntToStr(FValue);
end;

procedure TVsrFader.Paint;
var
  lBmp: TBGRABitmap;
  lCx, lY, lT, lB: Single;
  i: Integer;
begin
  lBmp := BeginDraw;
  lCx := Width / 2;
  lT := TrackTop;
  lB := TrackBottom;
  lY := PosOfValue(FValue);
  // streepjes langs de baan
  for i := 0 to 10 do
    lBmp.DrawLineAntialias(lCx - 9, lT + (lB - lT) * i / 10, lCx - 6, lT + (lB - lT) * i / 10,
      VsrBGRA(clVsrLaneBorder), 1);
  if FHasZero then
    lBmp.DrawLineAntialias(lCx - 11, PosOfValue(FZero), lCx + 11, PosOfValue(FZero), VsrBGRA(clVsrTextDim), 1);
  // de baan en het gevulde deel
  lBmp.DrawLineAntialias(lCx, lT, lCx, lB, VsrBGRA(clVsrInk), 4, False);
  lBmp.DrawLineAntialias(lCx, lY, lCx, lB, VsrBGRA(clVsrAccent), 4, False);
  // het hendel
  lBmp.FillRoundRectAntialias(lCx - cHandleW / 2, lY - cHandleH / 2, lCx + cHandleW / 2, lY + cHandleH / 2,
    2, 2, VsrBGRA(clVsrHandle));
  lBmp.DrawLineAntialias(lCx - cHandleW / 2 + 3, lY, lCx + cHandleW / 2 - 3, lY, VsrBGRA(clVsrInk), 1);
  if Focused or Hover then
    lBmp.RoundRectAntialias(lCx - cHandleW / 2, lY - cHandleH / 2, lCx + cHandleW / 2, lY + cHandleH / 2,
      2, 2, VsrBGRA(clVsrAccent), 1);
  EndDraw;
end;

procedure TVsrFader.MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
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
  FFine := ssShift in Shift;
  if FFine then
  begin
    FDragStartPos := Y;
    FDragStartValue := FValue;
  end
  else
    ChangeTo(ValueOfPos(Y));
  FDragStartPos := Y;
  FDragStartValue := FValue;
  MouseCapture := True;
end;

procedure TVsrFader.MouseMove(Shift: TShiftState; X, Y: Integer);
var
  lShift: Boolean;
begin
  inherited MouseMove(Shift, X, Y);
  if not FDragging then Exit;
  lShift := ssShift in Shift;
  if lShift <> FFine then
  begin
    FFine := lShift;                       // Shift tijdens het slepen: vanaf hier verder
    FDragStartPos := Y;
    FDragStartValue := FValue;
  end;
  if FFine then
    ChangeTo(ValueOfPos(PosOfValue(FDragStartValue) + (Y - FDragStartPos) / 10))
  else
    ChangeTo(ValueOfPos(Y));
end;

procedure TVsrFader.MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  inherited MouseUp(Button, Shift, X, Y);
  FDragging := False;
  MouseCapture := False;
end;

procedure TVsrFader.DblClick;
begin
  inherited DblClick;
  ChangeTo(FDefault);
end;

function TVsrFader.DoMouseWheel(Shift: TShiftState; WheelDelta: Integer; MousePos: TPoint): Boolean;
var
  lStep: Integer;
begin
  lStep := 1;
  if ssShift in Shift then lStep := Math.Max(1, (FMax - FMin) div 10);
  if WheelDelta > 0 then ChangeTo(FValue + lStep) else ChangeTo(FValue - lStep);
  Result := True;
end;

procedure TVsrFader.KeyDown(var Key: Word; Shift: TShiftState);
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
    VK_HOME: ChangeTo(FMax);
    VK_END: ChangeTo(FMin);
  else
    Exit;
  end;
  Key := 0;
end;

end.
