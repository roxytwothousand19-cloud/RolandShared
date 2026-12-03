unit uFaderPaint;

{$mode objfpc}{$H+}

{ Tekent een fader (schuifregelaar) op een BGRABitmap (gladde randen): een donkere baan met een groene
  vulling tot het hendel, en een lichtgrijs hendel met een streepje in het midden. Liggend of staand.
  De baan en de plek van het hendel komen uit uFaderModel. }

interface

uses
  Classes, Math, Types, BGRABitmap, BGRABitmapTypes, uFaderModel;

{ AFraction (0..1) is hoe ver het hendel van het minimum naar het maximum staat. }
procedure DrawFader(ABmp: TBGRABitmap; const AArea: TRect; AFraction: Double;
  AVertical: Boolean; AFocused: Boolean = False; AEnabled: Boolean = True);

implementation

procedure DrawFader(ABmp: TBGRABitmap; const AArea: TRect; AFraction: Double;
  AVertical: Boolean; AFocused: Boolean; AEnabled: Boolean);
var
  lStart, lLength, lCenter, lHandle, lCross, lGroove: Double;
  lFill, lGrooveColor, lGrooveEdge, lHandleColor, lHandleEdge, lMark, lFocus: TBGRAPixel;
  lAlong0, lAlong1: Double;

  { een afgeronde rechthoek uit twee hoeken in (langs de baan, dwars erop) }
  procedure Box(A1, C1, A2, C2: Double; AFillColor: TBGRAPixel; ARadius: Double);
  var
    lX1, lY1, lX2, lY2: Double;
  begin
    if AVertical then
    begin
      lX1 := C1; lX2 := C2; lY1 := A1; lY2 := A2;
    end
    else
    begin
      lX1 := A1; lX2 := A2; lY1 := C1; lY2 := C2;
    end;
    ABmp.FillRoundRectAntialias(Min(lX1, lX2), Min(lY1, lY2), Max(lX1, lX2), Max(lY1, lY2),
      ARadius, ARadius, AFillColor);
  end;

  procedure Edge(A1, C1, A2, C2: Double; AColor: TBGRAPixel; ARadius: Double);
  var
    lX1, lY1, lX2, lY2: Double;
  begin
    if AVertical then
    begin
      lX1 := C1; lX2 := C2; lY1 := A1; lY2 := A2;
    end
    else
    begin
      lX1 := A1; lX2 := A2; lY1 := C1; lY2 := C2;
    end;
    ABmp.RoundRectAntialias(Min(lX1, lX2), Min(lY1, lY2), Max(lX1, lX2), Max(lY1, lY2),
      ARadius, ARadius, AColor, 1);
  end;

  procedure Line(A1, C1, A2, C2: Double; AColor: TBGRAPixel; AWidth: Single);
  begin
    if AVertical then
      ABmp.DrawLineAntialias(C1, A1, C2, A2, AColor, AWidth)
    else
      ABmp.DrawLineAntialias(A1, C1, A2, C2, AColor, AWidth);
  end;

var
  lMarkPos: Double;
  i: Integer;
begin
  if AFraction < 0 then AFraction := 0;
  if AFraction > 1 then AFraction := 1;
  FaderTrack(AArea, AVertical, lStart, lLength);
  if AVertical then
    lCross := AArea.Right - AArea.Left
  else
    lCross := AArea.Bottom - AArea.Top;
  lHandle := FaderHandleSize(Round(lCross));
  lCenter := lStart + AFraction * lLength;
  lGroove := Max(4, lCross * 0.34);

  if AEnabled then
  begin
    lFill := BGRA(60, 200, 80);
    lGrooveColor := BGRA(22, 22, 24);
    lGrooveEdge := BGRA(110, 110, 115);
    lHandleColor := BGRA(222, 222, 222);
    lHandleEdge := BGRA(55, 55, 58);
    lMark := BGRA(150, 150, 155);
  end
  else
  begin
    lFill := BGRA(110, 140, 115);
    lGrooveColor := BGRA(70, 70, 72);
    lGrooveEdge := BGRA(120, 120, 120);
    lHandleColor := BGRA(160, 160, 160);
    lHandleEdge := BGRA(100, 100, 100);
    lMark := BGRA(130, 130, 130);
  end;
  lFocus := BGRA(90, 150, 255);

  // de dwarse middellijn van het gebied
  // (voor een liggende fader is dat de y, voor een staande de x)
  if AVertical then
    lCross := (AArea.Left + AArea.Right) / 2
  else
    lCross := (AArea.Top + AArea.Bottom) / 2;

  // de baan met zijn rand; de vulling loopt van het minimum tot het hendel
  if AVertical then
  begin
    lAlong0 := AArea.Bottom - FADER_PAD;
    lAlong1 := AArea.Top + FADER_PAD;
  end
  else
  begin
    lAlong0 := AArea.Left + FADER_PAD;
    lAlong1 := AArea.Right - FADER_PAD;
  end;
  Box(lAlong0, lCross - lGroove / 2, lAlong1, lCross + lGroove / 2, lGrooveColor, 2);
  if Abs(lCenter - lStart) > 0.5 then
    Box(lStart, lCross - lGroove / 2 + 1, lCenter, lCross + lGroove / 2 - 1, lFill, 1.5);
  Edge(lAlong0, lCross - lGroove / 2, lAlong1, lCross + lGroove / 2, lGrooveEdge, 2);

  // streepjes langs de baan (negen, elke achtste), aan beide kanten van de groef
  for i := 0 to 8 do
  begin
    lMarkPos := lStart + lLength * i / 8;
    Line(lMarkPos, lCross - lGroove / 2 - 2.5, lMarkPos, lCross - lGroove / 2 - 0.5, lMark, 1);
    Line(lMarkPos, lCross + lGroove / 2 + 0.5, lMarkPos, lCross + lGroove / 2 + 2.5, lMark, 1);
  end;

  // het hendel met een streepje in het midden
  Box(lCenter - lHandle / 2, lCross - lGroove / 2 - 4, lCenter + lHandle / 2,
    lCross + lGroove / 2 + 4, lHandleColor, 2.5);
  Edge(lCenter - lHandle / 2, lCross - lGroove / 2 - 4, lCenter + lHandle / 2,
    lCross + lGroove / 2 + 4, lHandleEdge, 2.5);
  Line(lCenter, lCross - lGroove / 2 - 3, lCenter, lCross + lGroove / 2 + 3, lHandleEdge, 1.4);

  if AFocused then
    ABmp.RoundRectAntialias(0.5, 0.5, AArea.Right - AArea.Left - 1.5, AArea.Bottom - AArea.Top - 1.5,
      3, 3, lFocus, 1);
end;

end.
