unit uStyleLcd;

{$IFDEF FPC}
  {$MODE Delphi}
{$ENDIF}

{ Een tekstdisplay van twee regels, zoals het schermpje van een apparaat. }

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
  TStyleLcd = class(TStyleControl)
  private
    FLine1, FLine2: string;
  protected
    procedure PaintF; override;
  public
    procedure SetLines(const ALine1, ALine2: string);
  end;

implementation

procedure TStyleLcd.SetLines(const ALine1, ALine2: string);
begin
  if (ALine1 <> FLine1) or (ALine2 <> FLine2) then
  begin
    FLine1 := ALine1;
    FLine2 := ALine2;
    Repaint;
  end;
end;

procedure TStyleLcd.PaintF;
begin
  PaintBack;
  FillBox(Canvas, LocalRect, clLcd, 4);
  StrokeBox(Canvas, RectF(1, 1, Width - 1, Height - 1), clInk, 2, 4);
  DrawLabel(Canvas, RectF(10, 3, Width - 10, Height / 2 + 1), FLine1, clLcdText, 10,
    TTextAlign.Leading, True);
  DrawLabel(Canvas, RectF(10, Height / 2 - 1, Width - 10, Height - 3), FLine2, clLcdText, 9,
    TTextAlign.Leading);
end;

end.
