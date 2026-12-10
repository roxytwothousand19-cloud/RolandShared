unit uStyleProgress;

{$IFDEF FPC}
  {$MODE Delphi}
{$ENDIF}

{ Een voortgangsbalk in de default style: een donker vak met een vulling in de accentkleur.
  Value loopt van 0 tot 1. Geen bediening. }

interface

uses
{$IFDEF FPC}
  Classes, SysUtils, Types, Controls, Graphics, uGfxLcl,
{$ELSE}
  System.Classes, System.SysUtils, System.Types, System.UITypes, FMX.Types, FMX.Controls,
  FMX.Graphics, uGfxFmx,
{$ENDIF}
  uDraw, uTheme, uStyleControl;

type
  TStyleProgress = class(TStyleControl)
  private
    FValue: Single;
    procedure SetValue(AValue: Single);
  protected
    procedure PaintF; override;
  public
    { De vulling, 0 (leeg) tot 1 (vol). Buiten dat bereik wordt begrensd. }
    property Value: Single read FValue write SetValue;
  end;

implementation

procedure TStyleProgress.SetValue(AValue: Single);
begin
  if AValue < 0 then
    AValue := 0;
  if AValue > 1 then
    AValue := 1;
  { Alleen opnieuw tekenen bij een verschil van minstens 0,1%. }
  if Round(AValue * 1000) <> Round(FValue * 1000) then
  begin
    FValue := AValue;
    Repaint;
  end
  else
    FValue := AValue;
end;

procedure TStyleProgress.PaintF;
begin
  PaintBack;
  FillBox(Canvas, RectF(0, 0, Width, Height), clInk, 3);
  StrokeBox(Canvas, RectF(0.5, 0.5, Width - 0.5, Height - 0.5), clKnobEdge, 1, 3);
  if FValue > 0 then
    FillBox(Canvas, RectF(2, 2, 2 + (Width - 4) * FValue, Height - 2), clAccent, 2);
end;

end.
