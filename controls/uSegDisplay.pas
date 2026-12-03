unit uSegDisplay;

{$mode objfpc}{$H+}

{ Een LED-display met zeven segmenten als LCL-besturing. De rekenkant staat in uSegModel, het
  tekenen in uSegPaint; hier zit alleen wat bij het venster hoort.

  Geen geregistreerde component: maak hem in code, bijvoorbeeld
    lDisplay := TSegDisplay.Create(Self); lDisplay.Parent := Self; lDisplay.Digits := 3;
    lDisplay.Value := 70;                  // toont 070
  Met Text toon je een tekst in plaats van een getal (alleen tekens die op zeven segmenten kunnen). }

interface

uses
  Classes, SysUtils, Controls, Graphics, BGRABitmap, BGRABitmapTypes, uSegModel, uSegPaint;

type
  TSegDisplay = class(TGraphicControl)
  private
    FDigits: Integer;
    FValue: Integer;
    FText: string;
    FZeroPad: Boolean;
    FLitColor: TColor;
    FBackColor: TColor;
    FBmp: TBGRABitmap;
    procedure SetDigits(AValue: Integer);
    procedure SetValue(AValue: Integer);
    procedure SetText(const AValue: string);
    procedure SetZeroPad(AValue: Boolean);
    procedure SetLitColor(AValue: TColor);
    procedure SetBackColor(AValue: TColor);
    procedure Refresh;
  protected
    procedure Paint; override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    { De breedte en hoogte die bij het aantal cijfers passen (een cijfer is 13 pixels breed). }
    procedure FitToDigits;
    property Digits: Integer read FDigits write SetDigits;
    { Een getal, in Digits cijfers (met voorloopnullen als ZeroPad). Past het niet: streepjes. }
    property Value: Integer read FValue write SetValue;
    { Een tekst in plaats van een getal. Leeg = laat het getal zien. }
    property Text: string read FText write SetText;
    property ZeroPad: Boolean read FZeroPad write SetZeroPad;
    { De kleur van een brandend segment (standaard rood). }
    property LitColor: TColor read FLitColor write SetLitColor;
    { De kleur buiten de afgeronde hoeken; clNone (standaard) = die van de ouder. Voor een rij die oplicht. }
    property BackColor: TColor read FBackColor write SetBackColor;
    property Visible;
    property Enabled;
  end;

implementation

const
  cDigitWidth = 13;
  cDefaultHeight = 20;

constructor TSegDisplay.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FDigits := 3;
  FZeroPad := True;
  FLitColor := TColor($1414E4);                   // rood (BGR)
  FBackColor := clNone;
  FitToDigits;
  Height := cDefaultHeight;
end;

destructor TSegDisplay.Destroy;
begin
  FBmp.Free;
  inherited Destroy;
end;

procedure TSegDisplay.FitToDigits;
begin
  Width := FDigits * cDigitWidth + 8;
end;

procedure TSegDisplay.Refresh;
begin
  Invalidate;
end;

procedure TSegDisplay.SetDigits(AValue: Integer);
begin
  if AValue < 1 then AValue := 1;
  if AValue > 12 then AValue := 12;
  if FDigits = AValue then Exit;
  FDigits := AValue;
  FitToDigits;
  Refresh;
end;

procedure TSegDisplay.SetValue(AValue: Integer);
begin
  if FValue = AValue then Exit;
  FValue := AValue;
  Refresh;
end;

procedure TSegDisplay.SetText(const AValue: string);
begin
  if FText = AValue then Exit;
  FText := AValue;
  Refresh;
end;

procedure TSegDisplay.SetZeroPad(AValue: Boolean);
begin
  if FZeroPad = AValue then Exit;
  FZeroPad := AValue;
  Refresh;
end;

procedure TSegDisplay.SetLitColor(AValue: TColor);
begin
  if FLitColor = AValue then Exit;
  FLitColor := AValue;
  Refresh;
end;

procedure TSegDisplay.SetBackColor(AValue: TColor);
begin
  if FBackColor = AValue then Exit;
  FBackColor := AValue;
  Refresh;
end;

procedure TSegDisplay.Paint;
var
  lText: string;
  lLit: TBGRAPixel;
begin
  if (FBmp = nil) or (FBmp.Width <> Width) or (FBmp.Height <> Height) then
  begin
    FBmp.Free;
    FBmp := TBGRABitmap.Create(Width, Height);
  end;
  if FText <> '' then
    lText := SegFitText(FText, FDigits)
  else
    lText := SegFormatNumber(FValue, FDigits, FZeroPad);
  lLit := ColorToBGRA(ColorToRGB(FLitColor));
  if not Enabled then
    lLit := BGRA(lLit.red div 3 + 40, lLit.green div 3 + 40, lLit.blue div 3 + 40);
  // buiten de afgeronde hoeken: de kleur van de omgeving
  if FBackColor <> clNone then
    FBmp.Fill(ColorToBGRA(ColorToRGB(FBackColor)))
  else
    FBmp.Fill(ColorToBGRA(ColorToRGB(Parent.Color)));
  DrawSegDisplay(FBmp, Rect(0, 0, Width, Height), lText, SegColorsFor(lLit));
  FBmp.Draw(Canvas, 0, 0, True);
end;

end.
