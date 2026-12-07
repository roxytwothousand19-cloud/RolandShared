unit uStylePad;

{$IFDEF FPC}
  {$MODE Delphi}
{$ENDIF}

{ Een speelpad in de default style: OnPress bij indrukken, OnRelease bij loslaten (voor Note On
  en Note Off). Number zegt de eigenaar welk pad het is. }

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
  TStylePad = class(TStyleControl)
  private
    FCaption: string;
    FSubCaption: string;
    FDown: Boolean;
    FNumber: Integer;
    FOnPress: TNotifyEvent;
    FOnRelease: TNotifyEvent;
  protected
    procedure PaintF; override;
    procedure MouseDownF(Button: TMouseButton; Shift: TShiftState; AX, AY: Single); override;
    procedure MouseUpF(Button: TMouseButton; Shift: TShiftState; AX, AY: Single); override;
  public
    procedure SetCaptions(const ACaption, ASubCaption: string);
    property Number: Integer read FNumber write FNumber;
    property Down: Boolean read FDown;
    property OnPress: TNotifyEvent read FOnPress write FOnPress;
    property OnRelease: TNotifyEvent read FOnRelease write FOnRelease;
  end;

implementation

procedure TStylePad.SetCaptions(const ACaption, ASubCaption: string);
begin
  FCaption := ACaption;
  FSubCaption := ASubCaption;
  Repaint;
end;

procedure TStylePad.PaintF;
var
  lText: TAlphaColor;
begin
  PaintBack;
  FillBox(Canvas, LocalRect, Pick(FDown, clAccent, clInk), 5);
  StrokeBox(Canvas, RectF(0.5, 0.5, Width - 0.5, Height - 0.5), clKnobEdge, 1, 5);
  lText := Pick(FDown, clInk, clAccent);
  DrawLabel(Canvas, RectF(0, Height * 0.2, Width, Height * 0.55), FCaption, lText, 8,
    TTextAlign.Center, True);
  DrawLabel(Canvas, RectF(0, Height * 0.55, Width, Height * 0.9), FSubCaption,
    Pick(FDown, clInk, clTextDim), 8);
end;

procedure TStylePad.MouseDownF(Button: TMouseButton; Shift: TShiftState; AX, AY: Single);
begin
  if (Button <> TMouseButton.mbLeft) or FDown then
    Exit;
  FDown := True;
  Capture;
  Repaint;
  if Assigned(FOnPress) then
    FOnPress(Self);
end;

procedure TStylePad.MouseUpF(Button: TMouseButton; Shift: TShiftState; AX, AY: Single);
begin
  if not FDown then
    Exit;
  FDown := False;
  ReleaseCapture;
  Repaint;
  if Assigned(FOnRelease) then
    FOnRelease(Self);
end;

end.
