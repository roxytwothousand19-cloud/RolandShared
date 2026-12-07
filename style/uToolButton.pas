unit uToolButton;

{$IFDEF FPC}
  {$MODE Delphi}
{$ENDIF}

{ Kleine vierkante knop met een pictogram, in dezelfde stijl als de rest van het programma.
  Het pictogram wordt getekend (geen plaatjes nodig). Met Selected = True blijft de knop
  ingedrukt, voor gereedschappen waarvan er één tegelijk actief is. }

interface

uses
{$IFDEF FPC}
  SysUtils, Classes, Types, Graphics, Controls, StdCtrls, LCLType,
{$ELSE}
  FMX.Graphics, FMX.Controls, FMX.Types, System.SysUtils, System.Classes, System.Types, System.UITypes,
{$ENDIF}
{$IFDEF FPC}
  uGfxLcl,
{$ELSE}
  uGfxFmx,
{$ENDIF}
  uDraw, uTheme;

type
  TToolIcon = (tiSongs, tiSelect, tiCut, tiCopy, tiErase, tiInsert, tiGlue, tiUndo, tiRedo, tiZoomIn, tiZoomOut, tiSnap, tiLoop, tiMetronome, tiPlay, tiRecord, tiMeter, tiHeart, tiFlag, tiNone);

  TToolButton = class(TViewControl)
  private
    FIcon: TToolIcon;
    FSelected: Boolean;
    FHover: Boolean;
    FBigLetter: string;
    FBigLetterColor: TAlphaColor;
    FLabelText: string;
    FSelectedColor: TAlphaColor;
    FIconColor: TAlphaColor;
    procedure SetIcon(const Value: TToolIcon);
    procedure SetIconColor(const Value: TAlphaColor);
    procedure SetSelected(const Value: Boolean);
    procedure SetBigLetter(const Value: string);
    procedure SetBigLetterColor(const Value: TAlphaColor);
    procedure SetLabelText(const Value: string);
    procedure SetSelectedColor(const Value: TAlphaColor);
  protected
    procedure PaintF; override;
    procedure MouseEnter; override;
    procedure MouseLeave; override;
  public
    constructor Create(AOwner: TComponent); override;
    property Icon: TToolIcon read FIcon write SetIcon;
    property Selected: Boolean read FSelected write SetSelected;
    { Een grote gekleurde letter in plaats van het pictogram, bijv. de stand van de snap-knop.
      Leeg = het pictogram tonen. }
    property BigLetter: string read FBigLetter write SetBigLetter;
    property BigLetterColor: TAlphaColor read FBigLetterColor write SetBigLetterColor;
    { Tekst rechts van het pictogram (maakt de knop een brede knop); leeg = alleen pictogram. }
    property LabelText: string read FLabelText write SetLabelText;
    { Kleur van de knop als hij aan staat (Selected); standaard het blauwe accent. }
    property SelectedColor: TAlphaColor read FSelectedColor write SetSelectedColor;
    { Kleur van het pictogram, bijvoorbeeld oranje bij een knop met meer dan één functie (klik nog
      eens om te wisselen). 0 = de gewone kleur. Als de knop aan staat wordt het een donkerder
      oranje, anders is het niet te zien op de lichte vulling. }
    property IconColor: TAlphaColor read FIconColor write SetIconColor;
    { OnClick, Hint en ShowHint komen van TControl. }
  end;

implementation

const
  cIconOrangeOnSelected = $FFB45A00;   // donkerder oranje voor een eigen pictogramkleur op een knop die aan staat

constructor TToolButton.Create(AOwner: TComponent);
begin
  inherited;
  Cursor := crHandPoint;
  FSelectedColor := clAccent;
end;

procedure TToolButton.SetIcon(const Value: TToolIcon);
begin
  FIcon := Value;
  Repaint;
end;

procedure TToolButton.SetIconColor(const Value: TAlphaColor);
begin
  if FIconColor <> Value then
  begin
    FIconColor := Value;
    Repaint;
  end;
end;

procedure TToolButton.SetSelected(const Value: Boolean);
begin
  if FSelected <> Value then
  begin
    FSelected := Value;
    Repaint;
  end;
end;

procedure TToolButton.SetBigLetter(const Value: string);
begin
  if FBigLetter <> Value then
  begin
    FBigLetter := Value;
    Repaint;
  end;
end;

procedure TToolButton.SetBigLetterColor(const Value: TAlphaColor);
begin
  if FBigLetterColor <> Value then
  begin
    FBigLetterColor := Value;
    Repaint;
  end;
end;

procedure TToolButton.SetLabelText(const Value: string);
begin
  if FLabelText <> Value then
  begin
    FLabelText := Value;
    Repaint;
  end;
end;

procedure TToolButton.SetSelectedColor(const Value: TAlphaColor);
begin
  if FSelectedColor <> Value then
  begin
    FSelectedColor := Value;
    Repaint;
  end;
end;

procedure TToolButton.MouseEnter;
begin
  inherited;
  FHover := True;
  Repaint;
end;

procedure TToolButton.MouseLeave;
begin
  inherited;
  FHover := False;
  Repaint;
end;

{ Tekent het pictogram binnen een vierkant van 28 x 28 punten, linksboven op (AX, AY). }
procedure DrawToolIcon(ACanvas: TGfxCanvas; AIcon: TToolIcon; AX, AY: Single; AColor: TAlphaColor);
var
  lArrow: array[0..6] of TPointF;

  procedure Line(X1, Y1, X2, Y2: Single; AThick: Single = 2);
  begin
    DrawLine(ACanvas, AX + X1, AY + Y1, AX + X2, AY + Y2, AColor, AThick);
  end;

  procedure Ring(X, Y, R: Single);
  begin
    StrokeEllipseBox(ACanvas, RectF(AX + X - R, AY + Y - R, AX + X + R, AY + Y + R), AColor, 2);
  end;

begin
  case AIcon of
    tiSongs:                                   // lijst met drie regels
      begin
        Line(7, 8, 21, 8);
        Line(7, 14, 21, 14);
        Line(7, 20, 21, 20);
      end;
    tiSelect:                                  // pijltje (muisaanwijzer)
      begin
        lArrow[0] := PointF(AX + 9, AY + 5);
        lArrow[1] := PointF(AX + 9, AY + 22);
        lArrow[2] := PointF(AX + 13.5, AY + 17.5);
        lArrow[3] := PointF(AX + 17, AY + 24);
        lArrow[4] := PointF(AX + 19.5, AY + 22.8);
        lArrow[5] := PointF(AX + 16, AY + 16.5);
        lArrow[6] := PointF(AX + 22, AY + 16.5);
        FillPoly(ACanvas, lArrow, AColor);
      end;
    tiCut:                                     // schaar: twee kruisende messen, twee ogen
      begin
        Line(9, 5, 19, 17);
        Line(19, 5, 9, 17);
        Ring(8, 21, 3);
        Ring(20, 21, 3);
      end;
    tiCopy:                                    // twee overlappende vellen
      begin
        Line(7, 5, 16, 5);
        Line(7, 5, 7, 16);
        Line(7, 16, 11, 16);
        Line(11, 10, 21, 10);
        Line(11, 10, 11, 22);
        Line(21, 10, 21, 22);
        Line(11, 22, 21, 22);
      end;
    tiErase:                                   // prullenbak
      begin
        Line(7, 8, 21, 8);
        Line(12, 5, 16, 5);
        Line(9, 8, 10, 22);
        Line(19, 8, 18, 22);
        Line(10, 22, 18, 22);
        Line(12, 12, 12, 19, 1.5);
        Line(16, 12, 16, 19, 1.5);
      end;
    tiInsert:                                  // een plus tussen twee staanders: ruimte maken
      begin
        Line(5, 7, 5, 21);
        Line(23, 7, 23, 21);
        Line(14, 9, 14, 19);
        Line(9, 14, 19, 14);
      end;
    tiGlue:                                    // twee pijlen naar elkaar toe, met een streep op het voegpunt
      begin
        Line(4, 14, 11, 14);
        Line(8, 11, 11, 14);
        Line(8, 17, 11, 14);
        Line(24, 14, 17, 14);
        Line(20, 11, 17, 14);
        Line(20, 17, 17, 14);
        Line(14, 8, 14, 20);
      end;
    tiUndo:                                    // gebogen pijl naar links
      begin
        Line(9, 12, 14, 7);
        Line(9, 12, 14, 17);
        Line(9, 12, 18, 12);
        Line(18, 12, 22, 14);
        Line(22, 14, 22, 18);
        Line(22, 18, 18, 21);
        Line(18, 21, 12, 21);
      end;
    tiRedo:                                    // gebogen pijl naar rechts
      begin
        Line(19, 12, 14, 7);
        Line(19, 12, 14, 17);
        Line(19, 12, 10, 12);
        Line(10, 12, 6, 14);
        Line(6, 14, 6, 18);
        Line(6, 18, 10, 21);
        Line(10, 21, 16, 21);
      end;
    tiZoomIn, tiZoomOut:                       // vergrootglas met + of -
      begin
        Ring(12, 12, 7);
        Line(17.5, 17.5, 23, 23, 3);
        Line(8.5, 12, 15.5, 12);
        if AIcon = tiZoomIn then
          Line(12, 8.5, 12, 15.5);
      end;
    tiLoop:                                    // herhaalpijl: een lus met pijlpunt
      begin
        Line(9, 10, 19, 10);
        Line(19, 10, 22, 13);
        Line(22, 13, 22, 15);
        Line(22, 15, 19, 18);
        Line(19, 18, 9, 18);
        Line(9, 18, 6, 15);
        Line(6, 15, 6, 13);
        Line(6, 13, 9, 10);
        Line(15, 6, 19, 10, 2);
        Line(15, 14, 19, 10, 2);
      end;
    tiMetronome:                               // metronoom: trapezium met pendel
      begin
        Line(8, 23, 12, 5);
        Line(20, 23, 16, 5);
        Line(12, 5, 16, 5);
        Line(8, 23, 20, 23);
        Line(14, 20, 18, 9, 2);
        Ring(18, 9, 1.5);
      end;
    tiPlay:                                    // driehoek naar rechts
      begin
        FillPoly(ACanvas, [PointF(AX + 9, AY + 6), PointF(AX + 9, AY + 22),
          PointF(AX + 22, AY + 14)], AColor);
      end;
    tiRecord:                                  // gevulde cirkel
      FillEllipseBox(ACanvas, RectF(AX + 7, AY + 7, AX + 21, AY + 21), AColor);
    tiHeart:                                   // hartje: twee rondjes boven een punt naar beneden
      begin
        FillEllipseBox(ACanvas, RectF(AX + 6, AY + 7, AX + 15, AY + 16), AColor);
        FillEllipseBox(ACanvas, RectF(AX + 13, AY + 7, AX + 22, AY + 16), AColor);
        FillPoly(ACanvas, [PointF(AX + 6.3, AY + 13), PointF(AX + 21.7, AY + 13),
          PointF(AX + 14, AY + 22)], AColor);
      end;
    tiFlag:                                    // vlaggetje (locator): stok met een driehoek
      begin
        Line(9, 5, 9, 23, 2);
        FillPoly(ACanvas, [PointF(AX + 10, AY + 5), PointF(AX + 22, AY + 9.5),
          PointF(AX + 10, AY + 14)], AColor);
      end;
    tiMeter:                                   // drie staafjes van verschillende hoogte
      begin
        Line(8, 22, 8, 14, 4);
        Line(14, 22, 14, 6, 4);
        Line(20, 22, 20, 11, 4);
      end;
    tiSnap:                                    // magneet (hoefijzer met twee uiteinden)
      begin
        Line(9, 7, 9, 16, 4);
        Line(19, 7, 19, 16, 4);
        Line(9, 16, 11, 21, 4);
        Line(11, 21, 14, 23, 4);
        Line(14, 23, 17, 21, 4);
        Line(17, 21, 19, 16, 4);
        Line(6, 5, 12, 5, 3);
        Line(16, 5, 22, 5, 3);
      end;
  end;
end;

procedure TToolButton.PaintF;
var
  lFill, lIcon: TAlphaColor;
begin
  if FSelected then
  begin
    lFill := FSelectedColor;
    lIcon := $FF000000;
  end
  else if FHover then
  begin
    lFill := clHeaderFill;
    lIcon := clAccent;
  end
  else
  begin
    lFill := clBtnFill;
    lIcon := clAccent;
  end;
  if FIconColor <> 0 then
    lIcon := Pick(FSelected, cIconOrangeOnSelected, FIconColor);   // eigen kleur voor het pictogram
  FillBox(Canvas, LocalRect, lFill, 3);
  StrokeBox(Canvas, RectF(0.5, 0.5, Width - 0.5, Height - 0.5), Pick(FSelected, lFill, clAccent), 1, 3);
  if (FLabelText <> '') and (FIcon = tiNone) then
    // alleen tekst, over de hele knop
    DrawLabel(Canvas, LocalRect, FLabelText, lIcon, 11, TTextAlign.Center, True)
  else if FLabelText <> '' then
  begin
    // brede knop: pictogram links, tekst ernaast
    DrawToolIcon(Canvas, FIcon, 0, (Height - 28) / 2, lIcon);
    DrawLabel(Canvas, RectF(26, 0, Width - 4, Height), FLabelText, lIcon, 11, TTextAlign.Center, True);
  end
  else if FBigLetter <> '' then
    // grote letter in plaats van het pictogram
    DrawLabel(Canvas, LocalRect, FBigLetter, FBigLetterColor, 20, TTextAlign.Center, True)
  else
    DrawToolIcon(Canvas, FIcon, (Width - 28) / 2, (Height - 28) / 2, lIcon);
end;

end.
