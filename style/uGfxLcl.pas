unit uGfxLcl;

{$MODE Delphi}
{$SCOPEDENUMS ON}
{$modeswitch advancedrecords}

{ Kleine vervanging voor de FMX-grafische types die Free Pascal niet heeft:
  TRectF met Contains/Inflate, TPolygon, TStrokeDash, TTextAlign en conversie van
  TAlphaColor ($AARRGGBB) naar LCL's TColor ($00BBGGRR). Alleen voor Lazarus.

  HiDPI: net als in FMX werken de views en de layout in logische eenheden (1 eenheid =
  1 pixel bij 96 DPI). TViewControl en TContainer tonen Left/Top/Width/Height/SetBounds in
  die eenheden en rekenen ze om naar echte pixels (x GfxScale); uDraw tekent op de echte
  resolutie. GfxScale = Screen.PixelsPerInch / 96, of de omgevingsvariabele ROLAND_SCALE. }

interface

uses
  Classes, Types, SysUtils, Graphics, Controls, ExtCtrls, Forms, LCLType, BGRABitmap,
  BGRABitmapTypes;

type
  TAlphaColor = Cardinal;

  { Houder voor de layout (in FMX een TLayout), met maten in logische eenheden }
  TContainer = class(TPanel)
  private
    function GetLeftF: Single;
    function GetTopF: Single;
    function GetWidthF: Single;
    function GetHeightF: Single;
    procedure SetLeftF(AValue: Single);
    procedure SetTopF(AValue: Single);
    procedure SetWidthF(AValue: Single);
    procedure SetHeightF(AValue: Single);
  public
    procedure SetBounds(ALeft, ATop, AWidth, AHeight: Single); reintroduce;
    property Left: Single read GetLeftF write SetLeftF;
    property Top: Single read GetTopF write SetTopF;
    property Width: Single read GetWidthF write SetWidthF;
    property Height: Single read GetHeightF write SetHeightF;
  end;

  /// De views tekenen op een BGRABitmap (anti-aliasing en alpha), die per Paint op het scherm komt.
  TGfxCanvas = TBGRABitmap;

  TPointF = Types.TPointF;

  TRectF = record
    Left, Top, Right, Bottom: Single;
    function Width: Single;
    function Height: Single;
    function Contains(const APoint: TPointF): Boolean;
    function CenterPoint: TPointF;
    function ToRect: TRect;
    procedure Inflate(ADx, ADy: Single);
  end;

  TPolygon = array of TPointF;

  TStrokeDash = (Solid, Dash, Dot);
  TTextAlign = (Center, Leading, Trailing);

  { Basisklasse voor de zelfgetekende views: LCL-besturingselement met FMX-achtige
    muis-events (Single-coördinaten), Capture en LocalRect. }
  TViewControl = class(TCustomControl)
  private
    FBmp: TBGRABitmap;
    FGfx: TGfxCanvas;
    function GetLeftF: Single;
    function GetTopF: Single;
    function GetWidthF: Single;
    function GetHeightF: Single;
    procedure SetLeftF(AValue: Single);
    procedure SetTopF(AValue: Single);
    procedure SetWidthF(AValue: Single);
    procedure SetHeightF(AValue: Single);
  protected
    procedure PaintF; virtual;
    procedure Paint; override;
    procedure MouseDownF(Button: TMouseButton; Shift: TShiftState; AX, AY: Single); virtual;
    procedure MouseMoveF(Shift: TShiftState; AX, AY: Single); virtual;
    procedure MouseUpF(Button: TMouseButton; Shift: TShiftState; AX, AY: Single); virtual;
    procedure MouseWheelF(Shift: TShiftState; WheelDelta: Integer; var Handled: Boolean); virtual;
    procedure MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
    procedure MouseMove(Shift: TShiftState; X, Y: Integer); override;
    procedure MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
    function DoMouseWheel(Shift: TShiftState; WheelDelta: Integer; MousePos: TPoint): Boolean; override;
    procedure EraseBackground(DC: HDC); override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    /// Verbergt de LCL-canvas: de views tekenen op de BGRABitmap
    property Canvas: TGfxCanvas read FGfx;
    function LocalRect: TRectF;
    /// Maten in logische eenheden (zie GfxScale); de LCL zelf ziet echte pixels
    procedure SetBounds(ALeft, ATop, AWidth, AHeight: Single); reintroduce;
    property Left: Single read GetLeftF write SetLeftF;
    property Top: Single read GetTopF write SetTopF;
    property Width: Single read GetWidthF write SetWidthF;
    property Height: Single read GetHeightF write SetHeightF;
    procedure Capture;
    procedure ReleaseCapture;
    procedure Repaint; override;
  end;

/// Echte pixels per logische eenheid (1 bij 96 DPI, 2 op een Retina-scherm)
function GfxScale: Single;
/// Logische eenheden -> echte pixels (afgerond)
function Px(AValue: Single): Integer;
/// SetBounds in logische eenheden, voor gewone LCL-besturingselementen (bijv. TEdit)
procedure SetBoundsF(AControl: TControl; ALeft, ATop, AWidth, AHeight: Single);

function RectF(ALeft, ATop, ARight, ABottom: Single): TRectF; inline;
function PointF(AX, AY: Single): TPointF; inline;
function ToColor(AColor: TAlphaColor): TColor; inline;
function ToBGRA(AColor: TAlphaColor): TBGRAPixel; inline;

implementation

var
  GScale: Single = 0;

function GfxScale: Single;
var
  lEnv: string;
  lValue: Double;
  lFormat: TFormatSettings;
begin
  if GScale <= 0 then
  begin
    GScale := 1;
    lFormat := DefaultFormatSettings;
    lFormat.DecimalSeparator := '.';
    lEnv := GetEnvironmentVariable('ROLAND_SCALE');
    if (lEnv <> '') and TryStrToFloat(StringReplace(lEnv, ',', '.', []), lValue, lFormat) and (lValue >= 0.5) and (lValue <= 8) then
      GScale := lValue
    else if Screen.PixelsPerInch > 96 then
      GScale := Screen.PixelsPerInch / 96;
  end;
  Result := GScale;
end;

function Px(AValue: Single): Integer;
begin
  Result := Round(AValue * GfxScale);
end;

procedure SetBoundsF(AControl: TControl; ALeft, ATop, AWidth, AHeight: Single);
begin
  // rechter- en onderrand afronden i.p.v. de breedte: aangrenzende controls sluiten dan aan
  AControl.SetBounds(Px(ALeft), Px(ATop), Px(ALeft + AWidth) - Px(ALeft),
    Px(ATop + AHeight) - Px(ATop));
end;

{ TContainer }

function TContainer.GetLeftF: Single;
begin
  Result := inherited Left / GfxScale;
end;

function TContainer.GetTopF: Single;
begin
  Result := inherited Top / GfxScale;
end;

function TContainer.GetWidthF: Single;
begin
  Result := inherited Width / GfxScale;
end;

function TContainer.GetHeightF: Single;
begin
  Result := inherited Height / GfxScale;
end;

procedure TContainer.SetLeftF(AValue: Single);
begin
  inherited Left := Px(AValue);
end;

procedure TContainer.SetTopF(AValue: Single);
begin
  inherited Top := Px(AValue);
end;

procedure TContainer.SetWidthF(AValue: Single);
begin
  inherited Width := Px(AValue);
end;

procedure TContainer.SetHeightF(AValue: Single);
begin
  inherited Height := Px(AValue);
end;

procedure TContainer.SetBounds(ALeft, ATop, AWidth, AHeight: Single);
begin
  SetBoundsF(Self, ALeft, ATop, AWidth, AHeight);
end;

function TRectF.Width: Single;
begin
  Result := Right - Left;
end;

function TRectF.Height: Single;
begin
  Result := Bottom - Top;
end;

function TRectF.Contains(const APoint: TPointF): Boolean;
begin
  Result := (APoint.X >= Left) and (APoint.X < Right) and
            (APoint.Y >= Top) and (APoint.Y < Bottom);
end;

function TRectF.CenterPoint: TPointF;
begin
  Result.X := (Left + Right) / 2;
  Result.Y := (Top + Bottom) / 2;
end;

function TRectF.ToRect: TRect;
begin
  Result := Rect(Round(Left), Round(Top), Round(Right), Round(Bottom));
end;

procedure TRectF.Inflate(ADx, ADy: Single);
begin
  Left := Left - ADx;
  Top := Top - ADy;
  Right := Right + ADx;
  Bottom := Bottom + ADy;
end;

function PointF(AX, AY: Single): TPointF;
begin
  Result.X := AX;
  Result.Y := AY;
end;

function RectF(ALeft, ATop, ARight, ABottom: Single): TRectF;
begin
  Result.Left := ALeft;
  Result.Top := ATop;
  Result.Right := ARight;
  Result.Bottom := ABottom;
end;

function ToColor(AColor: TAlphaColor): TColor;
begin
  Result := TColor(((AColor and $FF) shl 16) or (AColor and $FF00) or ((AColor shr 16) and $FF));
end;

function ToBGRA(AColor: TAlphaColor): TBGRAPixel;
begin
  Result := BGRA((AColor shr 16) and $FF, (AColor shr 8) and $FF, AColor and $FF, (AColor shr 24) and $FF);
end;

{ TViewControl }

constructor TViewControl.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  DoubleBuffered := True;
end;

destructor TViewControl.Destroy;
begin
  FBmp.Free;
  inherited Destroy;
end;

procedure TViewControl.PaintF;
begin
end;

procedure TViewControl.Paint;
var
  lBack: TColor;
begin
  // de bitmap heeft de echte pixelmaat; uDraw rekent de logische coördinaten om
  if (inherited Width <= 0) or (inherited Height <= 0) then
    Exit;
  if FBmp = nil then
    FBmp := TBGRABitmap.Create;
  if (FBmp.Width <> inherited Width) or (FBmp.Height <> inherited Height) then
    FBmp.SetSize(inherited Width, inherited Height);
  if Parent <> nil then
    lBack := ColorToRGB(Parent.Color)
  else
    lBack := ColorToRGB(Color);
  FBmp.Fill(ColorToBGRA(lBack));
  FGfx := FBmp;
  PaintF;
  FBmp.Draw(TCustomControl(Self).Canvas, 0, 0, True);
end;

procedure TViewControl.EraseBackground(DC: HDC);
begin
  // niets: Paint vult de hele view zelf (voorkomt flikkeren)
end;

function TViewControl.LocalRect: TRectF;
begin
  Result := RectF(0, 0, Width, Height);
end;

function TViewControl.GetLeftF: Single;
begin
  Result := inherited Left / GfxScale;
end;

function TViewControl.GetTopF: Single;
begin
  Result := inherited Top / GfxScale;
end;

function TViewControl.GetWidthF: Single;
begin
  Result := inherited Width / GfxScale;
end;

function TViewControl.GetHeightF: Single;
begin
  Result := inherited Height / GfxScale;
end;

procedure TViewControl.SetLeftF(AValue: Single);
begin
  inherited Left := Px(AValue);
end;

procedure TViewControl.SetTopF(AValue: Single);
begin
  inherited Top := Px(AValue);
end;

procedure TViewControl.SetWidthF(AValue: Single);
begin
  inherited Width := Px(AValue);
end;

procedure TViewControl.SetHeightF(AValue: Single);
begin
  inherited Height := Px(AValue);
end;

procedure TViewControl.SetBounds(ALeft, ATop, AWidth, AHeight: Single);
begin
  SetBoundsF(Self, ALeft, ATop, AWidth, AHeight);
end;

procedure TViewControl.Capture;
begin
  MouseCapture := True;
end;

procedure TViewControl.ReleaseCapture;
begin
  MouseCapture := False;
end;

procedure TViewControl.Repaint;
begin
  Invalidate;
end;

procedure TViewControl.MouseDownF(Button: TMouseButton; Shift: TShiftState; AX, AY: Single);
begin
end;

procedure TViewControl.MouseMoveF(Shift: TShiftState; AX, AY: Single);
begin
end;

procedure TViewControl.MouseUpF(Button: TMouseButton; Shift: TShiftState; AX, AY: Single);
begin
end;

procedure TViewControl.MouseWheelF(Shift: TShiftState; WheelDelta: Integer; var Handled: Boolean);
begin
end;

procedure TViewControl.MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  inherited MouseDown(Button, Shift, X, Y);
  MouseDownF(Button, Shift, X / GfxScale, Y / GfxScale);
end;

procedure TViewControl.MouseMove(Shift: TShiftState; X, Y: Integer);
begin
  inherited MouseMove(Shift, X, Y);
  MouseMoveF(Shift, X / GfxScale, Y / GfxScale);
end;

procedure TViewControl.MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  inherited MouseUp(Button, Shift, X, Y);
  MouseUpF(Button, Shift, X / GfxScale, Y / GfxScale);
end;

function TViewControl.DoMouseWheel(Shift: TShiftState; WheelDelta: Integer; MousePos: TPoint): Boolean;
begin
  Result := inherited DoMouseWheel(Shift, WheelDelta, MousePos);
  if not Result then
    MouseWheelF(Shift, WheelDelta, Result);
end;

end.
