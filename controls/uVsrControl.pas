unit uVsrControl;

{$mode objfpc}{$H+}

{ De basis van de besturingen in de stijl van de VSR-recorder (uVsrKnob, uVsrFader, uVsrButton,
  uVsrChoice, uVsrMatrix): tekenen in een TBGRABitmap (gladde randen) met de tekst erbovenop, de muis
  die erboven staat melden (voor de regel onderin die zegt wat je aanwijst) en niet flikkeren.

  Een besturing heeft een Title (de naam van wat hij regelt) en een ValueText (de waarde als tekst); wie
  OnHover afhandelt kan die tonen zonder iets te veranderen. Geen geregistreerde component: maak hem
  in code. }

interface

uses
  Classes, SysUtils, Controls, Graphics, LCLType, LCLIntf, BGRABitmap, BGRABitmapTypes, uVsrTheme;

type
  TVsrHoverEvent = procedure(Sender: TObject; AInside: Boolean) of object;
  { De tekst van een waarde, als de besturing hem niet zelf kan opmaken (dB, Hz, namen). }
  TVsrFormatEvent = function(Sender: TObject; AValue: Integer): string of object;

  TVsrControl = class(TCustomControl)
  private
    FBmp: TBGRABitmap;
    FHover: Boolean;
    FTitle: string;
    FOnHover: TVsrHoverEvent;
  protected
    procedure EraseBackground(DC: HDC); override;
    procedure MouseEnter; override;
    procedure MouseLeave; override;
    { Een leeg bitmapje van de maat van de besturing, gevuld met ABack (clNone: de kleur van de ouder). }
    function BeginDraw(ABack: TColor = clNone): TBGRABitmap;
    { Zet het bitmapje op het scherm. Tekst die je daarna tekent komt erbovenop. }
    procedure EndDraw;
    procedure PaintText(const ARect: TRect; const AText: string; AColor: TColor; ASize: Integer;
      AAlign: TAlignment = taCenter; ABold: Boolean = False);
    property Bitmap: TBGRABitmap read FBmp;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    function ValueText: string; virtual;
    property Hover: Boolean read FHover;
    property Title: string read FTitle write FTitle;
    property OnHover: TVsrHoverEvent read FOnHover write FOnHover;
  end;

function VsrBGRA(AColor: TColor): TBGRAPixel;
{ De kleur een stap donkerder (AFactor 0..100 procent van het origineel) of lichter (boven 100). }
function VsrShade(AColor: TColor; APercent: Integer): TColor;

implementation

function VsrBGRA(AColor: TColor): TBGRAPixel;
begin
  Result := ColorToBGRA(ColorToRGB(AColor));
end;

function VsrShade(AColor: TColor; APercent: Integer): TColor;
var
  lC: Integer;
  lR, lG, lB: Integer;
begin
  lC := ColorToRGB(AColor);
  lR := (lC and $FF) * APercent div 100;
  lG := ((lC shr 8) and $FF) * APercent div 100;
  lB := ((lC shr 16) and $FF) * APercent div 100;
  if lR > 255 then lR := 255;
  if lG > 255 then lG := 255;
  if lB > 255 then lB := 255;
  Result := TColor(lR or (lG shl 8) or (lB shl 16));
end;

constructor TVsrControl.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  ControlStyle := ControlStyle + [csOpaque];
  DoubleBuffered := True;
end;

destructor TVsrControl.Destroy;
begin
  FBmp.Free;
  inherited Destroy;
end;

procedure TVsrControl.EraseBackground(DC: HDC);
begin
  // niets: Paint tekent alles, dat voorkomt flikkeren
end;

procedure TVsrControl.MouseEnter;
begin
  inherited MouseEnter;
  FHover := True;
  Invalidate;
  if Assigned(FOnHover) then
    FOnHover(Self, True);
end;

procedure TVsrControl.MouseLeave;
begin
  inherited MouseLeave;
  FHover := False;
  Invalidate;
  if Assigned(FOnHover) then
    FOnHover(Self, False);
end;

function TVsrControl.ValueText: string;
begin
  Result := '';
end;

function TVsrControl.BeginDraw(ABack: TColor): TBGRABitmap;
begin
  if (FBmp = nil) or (FBmp.Width <> Width) or (FBmp.Height <> Height) then
  begin
    FBmp.Free;
    FBmp := TBGRABitmap.Create(Width, Height);
  end;
  if ABack = clNone then
  begin
    if Parent <> nil then ABack := Parent.Color else ABack := clVsrBackground;
  end;
  FBmp.Fill(VsrBGRA(ABack));
  Result := FBmp;
end;

procedure TVsrControl.EndDraw;
begin
  FBmp.Draw(Canvas, 0, 0, True);
end;

procedure TVsrControl.PaintText(const ARect: TRect; const AText: string; AColor: TColor; ASize: Integer;
  AAlign: TAlignment; ABold: Boolean);
var
  lStyle: TTextStyle;
begin
  if AText = '' then Exit;
  Canvas.Font.Name := VSR_FONT;
  Canvas.Font.Height := -ASize;
  Canvas.Font.Quality := fqAntialiased;
  if ABold then Canvas.Font.Style := [fsBold] else Canvas.Font.Style := [];
  Canvas.Font.Color := AColor;
  Canvas.Brush.Style := bsClear;
  lStyle := Canvas.TextStyle;
  lStyle.Alignment := AAlign;
  lStyle.Layout := tlCenter;
  lStyle.Opaque := False;
  lStyle.Clipping := True;
  lStyle.SingleLine := True;
  lStyle.EndEllipsis := True;
  Canvas.TextRect(ARect, ARect.Left, ARect.Top, AText, lStyle);
end;

end.
