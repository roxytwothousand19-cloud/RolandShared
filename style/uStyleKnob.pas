unit uStyleKnob;

{$IFDEF FPC}
  {$MODE Delphi}
{$ENDIF}

{ Draaiknop in de default style: titel boven, waarde onder. Slepen (omhoog is meer, met Shift
  fijn), muiswiel (met Shift grote stappen) en dubbelklik (standaardwaarde). Het rekenwerk komt
  uit uKnobModel (controls). OnChange komt alleen bij bediening door de gebruiker. }

interface

uses
{$IFDEF FPC}
  Classes, SysUtils, Types, Math, Controls, Graphics, uGfxLcl,
{$ELSE}
  System.Classes, System.SysUtils, System.Types, System.UITypes, System.Math, FMX.Types,
  FMX.Controls, FMX.Graphics, uGfxFmx,
{$ENDIF}
  uDraw, uTheme, uStyleControl, uKnobModel;

type
  TStyleKnob = class(TStyleControl)
  private
    FModel: TKnobModel;
    FValue: Integer;
    FTitle: string;
    FShowPlus: Boolean;
    FDragging: Boolean;
    FDragY: Single;
    FDragValue: Integer;
    FOnChange: TNotifyEvent;
    procedure SetTitle(const AValue: string);
    procedure UserValue(AValue: Integer);
  protected
    procedure PaintF; override;
    procedure MouseDownF(Button: TMouseButton; Shift: TShiftState; AX, AY: Single); override;
    procedure MouseMoveF(Shift: TShiftState; AX, AY: Single); override;
    procedure MouseUpF(Button: TMouseButton; Shift: TShiftState; AX, AY: Single); override;
    procedure MouseWheelF(Shift: TShiftState; WheelDelta: Integer; var Handled: Boolean); override;
    procedure DblClick; override;
  public
    constructor Create(AOwner: TComponent); override;
    procedure SetRange(AMin, AMax, ADefault: Integer);
    { Zet de waarde zonder OnChange, voor een waarde die van het apparaat komt. }
    procedure SetValueSilent(AValue: Integer);
    property Value: Integer read FValue;
    property Title: string read FTitle write SetTitle;
    { Positieve waarden met een plusteken tonen (voor bereiken als -50..+50). }
    property ShowPlus: Boolean read FShowPlus write FShowPlus;
    property OnChange: TNotifyEvent read FOnChange write FOnChange;
  end;

implementation

constructor TStyleKnob.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FModel := KnobModel(0, 127, 0);
end;

procedure TStyleKnob.SetRange(AMin, AMax, ADefault: Integer);
begin
  FModel := KnobModel(AMin, AMax, ADefault);
  FValue := FModel.Default;
  Repaint;
end;

procedure TStyleKnob.SetTitle(const AValue: string);
begin
  FTitle := AValue;
  Repaint;
end;

procedure TStyleKnob.SetValueSilent(AValue: Integer);
begin
  FValue := KnobClamp(FModel, AValue);
  Repaint;
end;

procedure TStyleKnob.UserValue(AValue: Integer);
begin
  AValue := KnobClamp(FModel, AValue);
  if AValue = FValue then
    Exit;
  FValue := AValue;
  Repaint;
  if Assigned(FOnChange) then
    FOnChange(Self);
end;

procedure TStyleKnob.PaintF;
var
  lCx, lCy, lR, lAngle: Single;
  lText: string;
begin
  PaintBack;
  lCx := Width / 2;
  lR := Min(Width - 8, Height - 38) / 2;
  lCy := 18 + lR;
  DrawLabel(Canvas, RectF(0, 0, Width, 14), FTitle, clAccent, 8, TTextAlign.Center, True);
  FillEllipseBox(Canvas, RectF(lCx - lR, lCy - lR, lCx + lR, lCy + lR), clInk);
  StrokeEllipseBox(Canvas, RectF(lCx - lR, lCy - lR, lCx + lR, lCy + lR), clAccent, 1.5);
  lAngle := DegToRad(KnobAngle(FModel, FValue));
  DrawLine(Canvas, lCx + Sin(lAngle) * lR * 0.35, lCy - Cos(lAngle) * lR * 0.35,
    lCx + Sin(lAngle) * (lR - 2), lCy - Cos(lAngle) * (lR - 2), clText, 3);
  lText := IntToStr(FValue);
  if FShowPlus and (FValue > 0) then
    lText := '+' + lText;
  DrawLabel(Canvas, RectF(0, Height - 16, Width, Height), lText, clText, 10, TTextAlign.Center, True);
end;

procedure TStyleKnob.MouseDownF(Button: TMouseButton; Shift: TShiftState; AX, AY: Single);
begin
  if Button <> TMouseButton.mbLeft then
    Exit;
  if ssDouble in Shift then
    Exit;
  FDragging := True;
  FDragY := AY;
  FDragValue := FValue;
  Capture;
end;

procedure TStyleKnob.MouseMoveF(Shift: TShiftState; AX, AY: Single);
begin
  if FDragging then
    UserValue(KnobDragValue(FModel, FDragValue, Round(FDragY - AY), ssShift in Shift));
end;

procedure TStyleKnob.MouseUpF(Button: TMouseButton; Shift: TShiftState; AX, AY: Single);
begin
  if FDragging then
  begin
    FDragging := False;
    ReleaseCapture;
  end;
end;

procedure TStyleKnob.MouseWheelF(Shift: TShiftState; WheelDelta: Integer; var Handled: Boolean);
begin
  UserValue(KnobStepValue(FModel, FValue, Sign(WheelDelta), ssShift in Shift));
  Handled := True;
end;

procedure TStyleKnob.DblClick;
begin
  inherited;
  FDragging := False;
  UserValue(FModel.Default);
end;

end.
