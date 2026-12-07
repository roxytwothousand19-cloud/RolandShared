unit uDraw;

{$IFDEF FPC}
  {$MODE Delphi}
{$ENDIF}

{ Kleine tekenhulpjes, gedeeld door alle views. Kleuren en lettertype: zie uTheme.
  Lazarus-versie: tekent op een BGRABitmap (anti-aliasing, alpha). }

interface

uses
{$IFDEF FPC}
  Classes, Types, Graphics, Math, SysUtils, Generics.Collections, BGRABitmap, BGRABitmapTypes, uGfxLcl;
{$ELSE}
  FMX.Types, FMX.Graphics, System.Types, System.UITypes, System.Math.Vectors, uGfxFmx;
{$ENDIF}

function Pick(ACondition: Boolean; AIfTrue, AIfFalse: TAlphaColor): TAlphaColor; inline;
procedure FillBox(ACanvas: TGfxCanvas; const ARect: TRectF; AColor: TAlphaColor; ARadius: Single = 0);
procedure StrokeBox(ACanvas: TGfxCanvas; const ARect: TRectF; AColor: TAlphaColor;
  AThickness: Single = 1; ARadius: Single = 0; ADash: TStrokeDash = TStrokeDash.Solid);
procedure DrawLine(ACanvas: TGfxCanvas; AFromX, AFromY, AToX, AToY: Single; AColor: TAlphaColor;
  AThickness: Single = 1; ADash: TStrokeDash = TStrokeDash.Solid);
procedure DrawLabel(ACanvas: TGfxCanvas; const ARect: TRectF; const AText: string; AColor: TAlphaColor;
  ASize: Single; AAlign: TTextAlign = TTextAlign.Center; ABold: Boolean = False);
procedure FillEllipseBox(ACanvas: TGfxCanvas; const ARect: TRectF; AColor: TAlphaColor);
procedure StrokeEllipseBox(ACanvas: TGfxCanvas; const ARect: TRectF; AColor: TAlphaColor;
  AThickness: Single = 1);
procedure FillPoly(ACanvas: TGfxCanvas; const APoints: array of TPointF; AColor: TAlphaColor);

const
  cIndicatorWidth = 3;     // dikte van de indicator in een waardebalk

{ Een waardebalk zoals de EQ-curve: een donker vak met een indicator op de plaats van de waarde
  (ANorm, 0..1) en een doorzichtige oranje vulling van het nulpunt tot de indicator. AZero = plaats van
  het nulpunt (0..1) met een dun streepje, of een negatieve waarde: dan begint de vulling links en is
  er geen streepje. AInset houdt de indicator die afstand van de rand. }
procedure DrawValueBar(ACanvas: TGfxCanvas; const ARect: TRectF; ANorm, AZero, AInset, ARadius: Single);

implementation

uses
  uTheme;

function Pick(ACondition: Boolean; AIfTrue, AIfFalse: TAlphaColor): TAlphaColor;
begin
  if ACondition then
    Result := AIfTrue
  else
    Result := AIfFalse;
end;

{$IFDEF FPC}
{ Lazarus: tekenen op een BGRABitmap, met anti-aliasing en alpha. Coördinaten zijn
  zwevend (zoals FMX); een rechthoek van 0..10 vult dus precies pixel 0 t/m 9.
  De views geven logische coördinaten; de bitmap heeft echte pixels (HiDPI). Daarom gaat
  alles hieronder door S (= GfxScale): posities, diktes, radii en lettergrootte. }

function S(AValue: Single): Single; inline;
begin
  Result := AValue * GfxScale;
end;

{ Gestreepte lijn: BGRABitmap heeft geen dash voor losse lijnen, dus in stukjes tekenen. }
procedure DashedLine(ACanvas: TGfxCanvas; X1, Y1, X2, Y2: Single; AColor: TAlphaColor;
  AThickness: Single; ADash: TStrokeDash);
var
  lLen, lPos, lOn, lOff, lEnd: Single;
  lDx, lDy: Single;
begin
  lLen := Sqrt(Sqr(X2 - X1) + Sqr(Y2 - Y1));
  if lLen < 0.01 then
    Exit;
  if ADash = TStrokeDash.Dot then
  begin
    lOn := S(1.5);
    lOff := S(2.5);
  end
  else
  begin
    lOn := S(5);
    lOff := S(3);
  end;
  lDx := (X2 - X1) / lLen;
  lDy := (Y2 - Y1) / lLen;
  lPos := 0;
  while lPos < lLen do
  begin
    lEnd := lPos + lOn;
    if lEnd > lLen then
      lEnd := lLen;
    ACanvas.DrawLineAntialias(X1 + lDx * lPos, Y1 + lDy * lPos, X1 + lDx * lEnd,
      Y1 + lDy * lEnd, ToBGRA(AColor), AThickness);
    lPos := lPos + lOn + lOff;
  end;
end;

procedure FillBox(ACanvas: TGfxCanvas; const ARect: TRectF; AColor: TAlphaColor; ARadius: Single);
begin
  if ARadius > 0 then
    ACanvas.FillRoundRectAntialias(S(ARect.Left), S(ARect.Top), S(ARect.Right), S(ARect.Bottom),
      S(ARadius), S(ARadius), ToBGRA(AColor))
  else
    ACanvas.FillRectAntialias(S(ARect.Left), S(ARect.Top), S(ARect.Right), S(ARect.Bottom),
      ToBGRA(AColor));
end;

procedure StrokeBox(ACanvas: TGfxCanvas; const ARect: TRectF; AColor: TAlphaColor;
  AThickness, ARadius: Single; ADash: TStrokeDash);
var
  lL, lT, lR, lB, lW: Single;
begin
  lL := S(ARect.Left);
  lT := S(ARect.Top);
  lR := S(ARect.Right);
  lB := S(ARect.Bottom);
  lW := S(AThickness);
  if ADash <> TStrokeDash.Solid then
  begin
    DashedLine(ACanvas, lL, lT, lR, lT, AColor, lW, ADash);
    DashedLine(ACanvas, lR, lT, lR, lB, AColor, lW, ADash);
    DashedLine(ACanvas, lR, lB, lL, lB, AColor, lW, ADash);
    DashedLine(ACanvas, lL, lB, lL, lT, AColor, lW, ADash);
  end
  else if ARadius > 0 then
    ACanvas.RoundRectAntialias(lL, lT, lR, lB, S(ARadius), S(ARadius), ToBGRA(AColor), lW)
  else
    ACanvas.RectangleAntialias(lL, lT, lR, lB, ToBGRA(AColor), lW);
end;

procedure DrawLine(ACanvas: TGfxCanvas; AFromX, AFromY, AToX, AToY: Single; AColor: TAlphaColor;
  AThickness: Single; ADash: TStrokeDash);
begin
  if ADash <> TStrokeDash.Solid then
    DashedLine(ACanvas, S(AFromX), S(AFromY), S(AToX), S(AToY), AColor, S(AThickness), ADash)
  else
    ACanvas.DrawLineAntialias(S(AFromX), S(AFromY), S(AToX), S(AToY), ToBGRA(AColor),
      S(AThickness));
end;

{ Tekst renderen kost ~2 ms per label (de LCL-fontrenderer maakt per aanroep een tijdelijke
  bitmap). Daarom onthouden we elk gerenderd label (tekst + grootte + vet + kleur) als bitmap
  met alpha en tekenen we dat daarna alleen nog. }
var
  GLabelCache: TObjectDictionary<string, TBGRABitmap>;

function LabelBitmap(const AText: string; ASize: Single; ABold: Boolean;
  AColor: TAlphaColor): TBGRABitmap;
var
  lKey: string;
  lSize: TSize;
begin
  lKey := Format('%s|%.1f|%d|%x', [AText, ASize, Ord(ABold), AColor]);
  if GLabelCache.TryGetValue(lKey, Result) then
    Exit;
  if GLabelCache.Count > 1500 then
    GLabelCache.Clear;                       // veilig: veel verschillende teksten
  Result := TBGRABitmap.Create(1, 1);
  Result.FontName := MonoFont;
  Result.FontHeight := -Round(S(ASize * 96 / 72) + 0.5);   // punten -> echte pixels
  Result.FontQuality := fqFineAntialiasing;
  if ABold then
    Result.FontStyle := [fsBold]
  else
    Result.FontStyle := [];
  lSize := Result.TextSize(AText);
  Result.SetSize(Max(1, lSize.cx), Max(1, lSize.cy));
  Result.FillTransparent;
  Result.TextOut(0, 0, AText, ToBGRA(AColor));
  GLabelCache.Add(lKey, Result);
end;

procedure DrawLabel(ACanvas: TGfxCanvas; const ARect: TRectF; const AText: string; AColor: TAlphaColor;
  ASize: Single; AAlign: TTextAlign; ABold: Boolean);
var
  lBmp: TBGRABitmap;
  lRect, lSrc: TRect;
  lX, lY: Integer;
begin
  if AText = '' then
    Exit;
  lBmp := LabelBitmap(AText, ASize, ABold, AColor);
  lRect := RectF(S(ARect.Left), S(ARect.Top), S(ARect.Right), S(ARect.Bottom)).ToRect;
  case AAlign of
    TTextAlign.Leading:  lX := lRect.Left;
    TTextAlign.Trailing: lX := lRect.Right - lBmp.Width;
  else
    lX := lRect.Left + (lRect.Right - lRect.Left - lBmp.Width) div 2;
  end;
  lY := lRect.Top + (lRect.Bottom - lRect.Top - lBmp.Height) div 2;
  // alleen het deel binnen lRect tekenen (zoals de clipping van TextRect)
  lSrc := Rect(0, 0, lBmp.Width, lBmp.Height);
  if lX < lRect.Left then
  begin
    Inc(lSrc.Left, lRect.Left - lX);
    lX := lRect.Left;
  end;
  if lY < lRect.Top then
  begin
    Inc(lSrc.Top, lRect.Top - lY);
    lY := lRect.Top;
  end;
  if lX + (lSrc.Right - lSrc.Left) > lRect.Right then
    lSrc.Right := lSrc.Left + (lRect.Right - lX);
  if lY + (lSrc.Bottom - lSrc.Top) > lRect.Bottom then
    lSrc.Bottom := lSrc.Top + (lRect.Bottom - lY);
  if (lSrc.Right > lSrc.Left) and (lSrc.Bottom > lSrc.Top) then
    ACanvas.PutImagePart(lX, lY, lBmp, lSrc, dmDrawWithTransparency);
end;

procedure FillEllipseBox(ACanvas: TGfxCanvas; const ARect: TRectF; AColor: TAlphaColor);
begin
  ACanvas.FillEllipseAntialias(S((ARect.Left + ARect.Right) / 2), S((ARect.Top + ARect.Bottom) / 2),
    S(ARect.Width / 2), S(ARect.Height / 2), ToBGRA(AColor));
end;

procedure StrokeEllipseBox(ACanvas: TGfxCanvas; const ARect: TRectF; AColor: TAlphaColor;
  AThickness: Single);
begin
  ACanvas.EllipseAntialias(S((ARect.Left + ARect.Right) / 2), S((ARect.Top + ARect.Bottom) / 2),
    S(ARect.Width / 2), S(ARect.Height / 2), ToBGRA(AColor), S(AThickness));
end;

procedure FillPoly(ACanvas: TGfxCanvas; const APoints: array of TPointF; AColor: TAlphaColor);
var
  lPoints: array of BGRABitmapTypes.TPointF;
  lIndex: Integer;
begin
  SetLength(lPoints, Length(APoints));
  for lIndex := 0 to High(APoints) do
  begin
    lPoints[lIndex].x := S(APoints[lIndex].X);
    lPoints[lIndex].y := S(APoints[lIndex].Y);
  end;
  ACanvas.FillPolyAntialias(lPoints, ToBGRA(AColor));
end;

{$ELSE}

procedure FillBox(ACanvas: TGfxCanvas; const ARect: TRectF; AColor: TAlphaColor; ARadius: Single);
begin
  ACanvas.Fill.Kind := TBrushKind.Solid;
  ACanvas.Fill.Color := AColor;
  ACanvas.FillRect(ARect, ARadius, ARadius, AllCorners, 1);
end;

procedure StrokeBox(ACanvas: TGfxCanvas; const ARect: TRectF; AColor: TAlphaColor;
  AThickness, ARadius: Single; ADash: TStrokeDash);
begin
  ACanvas.Stroke.Kind := TBrushKind.Solid;
  ACanvas.Stroke.Color := AColor;
  ACanvas.Stroke.Thickness := AThickness;
  ACanvas.Stroke.Dash := ADash;
  ACanvas.DrawRect(ARect, ARadius, ARadius, AllCorners, 1);
  ACanvas.Stroke.Dash := TStrokeDash.Solid;
end;

procedure DrawLine(ACanvas: TGfxCanvas; AFromX, AFromY, AToX, AToY: Single; AColor: TAlphaColor;
  AThickness: Single; ADash: TStrokeDash);
begin
  ACanvas.Stroke.Kind := TBrushKind.Solid;
  ACanvas.Stroke.Color := AColor;
  ACanvas.Stroke.Thickness := AThickness;
  ACanvas.Stroke.Dash := ADash;
  ACanvas.DrawLine(PointF(AFromX, AFromY), PointF(AToX, AToY), 1);
  ACanvas.Stroke.Dash := TStrokeDash.Solid;
end;

procedure DrawLabel(ACanvas: TGfxCanvas; const ARect: TRectF; const AText: string; AColor: TAlphaColor;
  ASize: Single; AAlign: TTextAlign; ABold: Boolean);
begin
  ACanvas.Font.Family := MonoFont;
  ACanvas.Font.Size := ASize;
  if ABold then
    ACanvas.Font.Style := [TFontStyle.fsBold]
  else
    ACanvas.Font.Style := [];
  ACanvas.Fill.Kind := TBrushKind.Solid;
  ACanvas.Fill.Color := AColor;
  ACanvas.FillText(ARect, AText, False, 1, [], AAlign, TTextAlign.Center);
end;

procedure FillEllipseBox(ACanvas: TGfxCanvas; const ARect: TRectF; AColor: TAlphaColor);
begin
  ACanvas.Fill.Kind := TBrushKind.Solid;
  ACanvas.Fill.Color := AColor;
  ACanvas.FillEllipse(ARect, 1);
end;

procedure StrokeEllipseBox(ACanvas: TGfxCanvas; const ARect: TRectF; AColor: TAlphaColor;
  AThickness: Single);
begin
  ACanvas.Stroke.Kind := TBrushKind.Solid;
  ACanvas.Stroke.Color := AColor;
  ACanvas.Stroke.Thickness := AThickness;
  ACanvas.DrawEllipse(ARect, 1);
end;

procedure FillPoly(ACanvas: TGfxCanvas; const APoints: array of TPointF; AColor: TAlphaColor);
var
  lPolygon: TPolygon;
  lIndex: Integer;
begin
  SetLength(lPolygon, Length(APoints));
  for lIndex := 0 to High(APoints) do
    lPolygon[lIndex] := APoints[lIndex];
  ACanvas.Fill.Kind := TBrushKind.Solid;
  ACanvas.Fill.Color := AColor;
  ACanvas.FillPolygon(lPolygon, 1);
end;

{$ENDIF}

procedure DrawValueBar(ACanvas: TGfxCanvas; const ARect: TRectF; ANorm, AZero, AInset, ARadius: Single);
var
  lSpan, lX, lStart, lA, lB: Single;
begin
  if ANorm < 0 then
    ANorm := 0
  else if ANorm > 1 then
    ANorm := 1;
  FillBox(ACanvas, ARect, clInk, ARadius);
  lSpan := ARect.Right - ARect.Left - 2 * AInset;
  lX := ARect.Left + AInset + ANorm * lSpan;
  if AZero >= 0 then
    lStart := ARect.Left + AInset + AZero * lSpan
  else
    lStart := ARect.Left + AInset;
  // doorzichtige oranje vulling van het nulpunt (of de linkerkant) tot de indicator, zoals de EQ-curve
  if lX < lStart then
  begin
    lA := lX;
    lB := lStart;
  end
  else
  begin
    lA := lStart;
    lB := lX;
  end;
  if lB - lA >= 0.5 then
    FillBox(ACanvas, RectF(lA, ARect.Top + 2, lB, ARect.Bottom - 2),
      (TAlphaColor($38) shl 24) or (clIndicator and $00FFFFFF));
  if AZero >= 0 then
    DrawLine(ACanvas, lStart, ARect.Top + 3, lStart, ARect.Bottom - 3, clKnobEdge, 1);   // het nulpunt
  StrokeBox(ACanvas, ARect, clKnobEdge, 1.5, ARadius);
  DrawLine(ACanvas, lX, ARect.Top + 2, lX, ARect.Bottom - 2, clIndicator, cIndicatorWidth);
end;

{$IFDEF FPC}
initialization
  GLabelCache := TObjectDictionary<string, TBGRABitmap>.Create([doOwnsValues]);

finalization
  GLabelCache.Free;
{$ENDIF}

end.
