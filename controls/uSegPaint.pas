unit uSegPaint;

{$mode objfpc}{$H+}

{ Tekent een LED-display met zeven segmenten op een BGRABitmap (gladde randen): een zwarte
  achtergrond, de brandende segmenten fel en de uitgedoofde als donkere schaduw, zoals een echt
  LED-display. Welke segmenten bij een teken horen staat in uSegModel. }

interface

uses
  Classes, Math, BGRABitmap, BGRABitmapTypes, uSegModel;

type
  TSegColors = record
    Lit: TBGRAPixel;                 // een brandend segment
    Unlit: TBGRAPixel;               // een uitgedoofd segment
    Back: TBGRAPixel;                // de achtergrond van het display
    Border: TBGRAPixel;              // de rand
  end;

{ De kleuren voor een display waarvan de brandende segmenten ALit zijn; de uitgedoofde krijgen
  dezelfde tint, veel donkerder. }
function SegColorsFor(ALit: TBGRAPixel): TSegColors;

{ Tekent AText in AArea, een teken per cijfer. Het aantal cijfers is de lengte van AText. }
procedure DrawSegDisplay(ABmp: TBGRABitmap; const AArea: TRect; const AText: string;
  const AColors: TSegColors);

implementation

const
  cSlant = 0.10;                     // de schuine stand van de cijfers (0 = recht)

function SegColorsFor(ALit: TBGRAPixel): TSegColors;
begin
  Result.Lit := ALit;
  Result.Unlit := BGRA(ALit.red div 6 + 6, ALit.green div 6 + 6, ALit.blue div 6 + 6);
  Result.Back := BGRA(10, 8, 8);
  Result.Border := BGRA(95, 95, 95);
end;

{ Een digit met zijn linkerbovenhoek (AX, AY) en afmetingen AW x AH. }
procedure DrawDigit(ABmp: TBGRABitmap; AX, AY, AW, AH: Single; AMask: Byte;
  const AColors: TSegColors);
var
  lT, lHalf, lGap, lMid, lLeft, lRight, lTop, lBottom: Single;

  function P(AXp, AYp: Single): TPointF;
  begin
    // schuin zetten: boven schuift naar rechts, onder naar links
    Result := PointF(AXp + cSlant * (lMid - AYp), AYp);
  end;

  procedure Horizontal(AYc: Single; ALit: Boolean);
  var
    lXa, lXb: Single;
    lColor: TBGRAPixel;
  begin
    lXa := lLeft + lHalf + lGap;
    lXb := lRight - lHalf - lGap;
    if ALit then lColor := AColors.Lit else lColor := AColors.Unlit;
    ABmp.FillPolyAntialias([P(lXa, AYc), P(lXa + lHalf, AYc - lHalf), P(lXb - lHalf, AYc - lHalf),
      P(lXb, AYc), P(lXb - lHalf, AYc + lHalf), P(lXa + lHalf, AYc + lHalf)], lColor);
  end;

  procedure Vertical(AXc, AYa, AYb: Single; ALit: Boolean);
  var
    lColor: TBGRAPixel;
  begin
    if ALit then lColor := AColors.Lit else lColor := AColors.Unlit;
    ABmp.FillPolyAntialias([P(AXc, AYa), P(AXc + lHalf, AYa + lHalf), P(AXc + lHalf, AYb - lHalf),
      P(AXc, AYb), P(AXc - lHalf, AYb - lHalf), P(AXc - lHalf, AYa + lHalf)], lColor);
  end;

begin
  lT := Max(1.6, AH * 0.15);
  lHalf := lT / 2;
  lGap := Max(0.4, lT * 0.18);
  lLeft := AX;
  lRight := AX + AW;
  lTop := AY;
  lBottom := AY + AH;
  lMid := AY + AH / 2;

  Horizontal(lTop + lHalf, (AMask and SEG_A) <> 0);
  Horizontal(lMid, (AMask and SEG_G) <> 0);
  Horizontal(lBottom - lHalf, (AMask and SEG_D) <> 0);
  Vertical(lLeft + lHalf, lTop + lHalf + lGap, lMid - lGap, (AMask and SEG_F) <> 0);
  Vertical(lRight - lHalf, lTop + lHalf + lGap, lMid - lGap, (AMask and SEG_B) <> 0);
  Vertical(lLeft + lHalf, lMid + lGap, lBottom - lHalf - lGap, (AMask and SEG_E) <> 0);
  Vertical(lRight - lHalf, lMid + lGap, lBottom - lHalf - lGap, (AMask and SEG_C) <> 0);

  // de punt, rechtsonder
  if (AMask and SEG_DP) <> 0 then
    ABmp.FillEllipseAntialias(lRight + lT * 0.9, lBottom - lHalf, lHalf, lHalf, AColors.Lit);
end;

procedure DrawSegDisplay(ABmp: TBGRABitmap; const AArea: TRect; const AText: string;
  const AColors: TSegColors);
var
  lCount, i: Integer;
  lPadX, lPadY, lCell, lDigitW, lDigitH, lX0, lY0: Single;
  lRadius: Single;
begin
  lCount := Length(AText);
  if lCount < 1 then Exit;
  lRadius := Min(3, (AArea.Bottom - AArea.Top) / 5);
  ABmp.FillRoundRectAntialias(AArea.Left, AArea.Top, AArea.Right - 1, AArea.Bottom - 1,
    lRadius, lRadius, AColors.Back);
  ABmp.RoundRectAntialias(AArea.Left + 0.5, AArea.Top + 0.5, AArea.Right - 1.5, AArea.Bottom - 1.5,
    lRadius, lRadius, AColors.Border, 1);

  lPadY := Max(2, (AArea.Bottom - AArea.Top) * 0.16);
  lPadX := Max(3, (AArea.Right - AArea.Left) * 0.06);
  lCell := ((AArea.Right - AArea.Left) - 2 * lPadX) / lCount;
  lDigitH := (AArea.Bottom - AArea.Top) - 2 * lPadY;
  lDigitW := Min(lCell * 0.74, lDigitH * 0.62);
  lY0 := AArea.Top + lPadY;
  for i := 0 to lCount - 1 do
  begin
    lX0 := AArea.Left + lPadX + i * lCell + (lCell - lDigitW) / 2 - lDigitH * cSlant * 0.25;
    DrawDigit(ABmp, lX0, lY0, lDigitW, lDigitH, SegMask(AText[i + 1]), AColors);
  end;
end;

end.
