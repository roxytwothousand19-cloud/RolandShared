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

  Met AddMark komt er een schaal met opschriften links van de baan, met ShowMeter/Level een meterbalk rechts
  ervan, en tijdens het slepen een waardevakje (ValueText) naast het hendel.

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
    FMarkValue: array of Integer;
    FMarkText: array of string;
    FLevel: Double;
    FShowMeter: Boolean;
    procedure SetLevel(AValue: Double);
    function TrackX: Single;
    function HandleW: Integer;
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
    { Een schaal langs de baan (bijvoorbeeld dB): per streepje de waarde en het opschrift. }
    procedure AddMark(AValue: Integer; const ACaption: string);
    procedure ClearMarks;
    { De meter naast de baan (0..1); ShowMeter zet de balk aan. }
    property ShowMeter: Boolean read FShowMeter write FShowMeter;
    property Level: Double read FLevel write SetLevel;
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

procedure TVsrFader.AddMark(AValue: Integer; const ACaption: string);
begin
  SetLength(FMarkValue, Length(FMarkValue) + 1);
  SetLength(FMarkText, Length(FMarkText) + 1);
  FMarkValue[High(FMarkValue)] := AValue;
  FMarkText[High(FMarkText)] := ACaption;
  Invalidate;
end;

procedure TVsrFader.ClearMarks;
begin
  SetLength(FMarkValue, 0);
  SetLength(FMarkText, 0);
  Invalidate;
end;

procedure TVsrFader.SetLevel(AValue: Double);
begin
  AValue := EnsureRange(AValue, 0, 1);
  if AValue = FLevel then Exit;
  FLevel := AValue;
  if FShowMeter then Invalidate;
end;

{ Met een schaal schuift de baan naar rechts om ruimte te laten voor de opschriften. }
function TVsrFader.TrackX: Single;
begin
  if Length(FMarkValue) > 0 then Result := Width * 0.6 else Result := Width / 2;
end;

function TVsrFader.HandleW: Integer;
begin
  if Length(FMarkValue) > 0 then Result := 16 else Result := cHandleW;
end;

procedure TVsrFader.Paint;
var
  lBmp: TBGRABitmap;
  lCx, lY, lT, lB, lMy: Single;
  lHw: Single;
  i: Integer;
  lR: TRect;
begin
  lBmp := BeginDraw;
  lCx := TrackX;
  lHw := HandleW / 2;
  lT := TrackTop;
  lB := TrackBottom;
  lY := PosOfValue(FValue);
  // streepjes langs de baan
  if Length(FMarkValue) > 0 then
    for i := 0 to High(FMarkValue) do
      lBmp.DrawLineAntialias(lCx - lHw - 3, PosOfValue(FMarkValue[i]), lCx - lHw + 1, PosOfValue(FMarkValue[i]),
        VsrBGRA(clVsrLaneBorder), 1)
  else
    for i := 0 to 10 do
      lBmp.DrawLineAntialias(lCx - 9, lT + (lB - lT) * i / 10, lCx - 6, lT + (lB - lT) * i / 10,
        VsrBGRA(clVsrLaneBorder), 1);
  if FHasZero then
    lBmp.DrawLineAntialias(lCx - lHw - 3, PosOfValue(FZero), lCx + lHw + 1, PosOfValue(FZero), VsrBGRA(clVsrTextDim), 1);
  // de meter
  if FShowMeter then
  begin
    lBmp.FillRect(Round(lCx + lHw + 3), Round(lT), Width - 1, Round(lB) + 1, VsrBGRA(clVsrInk), dmSet);
    lMy := lB - FLevel * (lB - lT);
    lBmp.FillRect(Round(lCx + lHw + 3), Round(lMy), Width - 1, Round(lB) + 1, VsrBGRA(clVsrGreenOn), dmSet);
  end;
  // de baan en het gevulde deel
  lBmp.DrawLineAntialias(lCx, lT, lCx, lB, VsrBGRA(clVsrInk), 4, False);
  lBmp.DrawLineAntialias(lCx, lY, lCx, lB, VsrBGRA(clVsrAccent), 4, False);
  // het hendel
  lBmp.FillRoundRectAntialias(lCx - lHw, lY - cHandleH / 2, lCx + lHw, lY + cHandleH / 2,
    2, 2, VsrBGRA(clVsrHandle));
  lBmp.DrawLineAntialias(lCx - lHw + 3, lY, lCx + lHw - 3, lY, VsrBGRA(clVsrInk), 1);
  if Focused or Hover then
    lBmp.RoundRectAntialias(lCx - lHw, lY - cHandleH / 2, lCx + lHw, lY + cHandleH / 2,
      2, 2, VsrBGRA(clVsrAccent), 1);
  EndDraw;
  // opschriften van de schaal
  for i := 0 to High(FMarkValue) do
  begin
    lMy := PosOfValue(FMarkValue[i]);
    PaintText(Rect(0, Round(lMy) - 6, Round(lCx - lHw - 3), Round(lMy) + 6), FMarkText[i], clVsrTextDim, 9, taRightJustify);
  end;
  // het waardevakje tijdens het slepen
  if FDragging then
  begin
    lR := Rect(0, Round(lY) - 8, Round(lCx - lHw + 2), Round(lY) + 8);
    Canvas.Brush.Color := clVsrHandle;
    Canvas.Pen.Color := clVsrInk;
    Canvas.Rectangle(lR);
    PaintText(lR, ValueText, clVsrInk, 10, taCenter, True);
  end;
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
  Invalidate;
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
  Invalidate;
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
