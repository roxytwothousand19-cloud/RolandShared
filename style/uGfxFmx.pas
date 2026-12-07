unit uGfxFmx;

{ FireMonkey-kant van uGfx: de grafische types bestaan al in FMX, dus hier staat alleen
  de basisklasse TViewControl (zelfde interface als in de Lazarus-versie), TContainer
  en de alignconstanten. }

interface

uses
  System.Classes, System.Types, System.UITypes, FMX.Types, FMX.Controls, FMX.Layouts, FMX.Graphics;

type
  TContainer = TLayout;
  TGfxCanvas = FMX.Graphics.TCanvas;   // de views tekenen op "Canvas" van dit type

  { Basisklasse voor de zelfgetekende views, met dezelfde muis-events als in Lazarus }
  TViewControl = class(TControl)
  protected
    procedure PaintF; virtual;
    procedure Paint; override;
    procedure MouseDownF(Button: TMouseButton; Shift: TShiftState; AX, AY: Single); virtual;
    procedure MouseMoveF(Shift: TShiftState; AX, AY: Single); virtual;
    procedure MouseUpF(Button: TMouseButton; Shift: TShiftState; AX, AY: Single); virtual;
    procedure MouseWheelF(Shift: TShiftState; WheelDelta: Integer; var Handled: Boolean); virtual;
    procedure MouseEnter; virtual;
    procedure MouseLeave; virtual;
    procedure MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Single); override;
    procedure MouseMove(Shift: TShiftState; X, Y: Single); override;
    procedure MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Single); override;
    procedure MouseWheel(Shift: TShiftState; WheelDelta: Integer; var Handled: Boolean); override;
    procedure DoMouseEnter; override;
    procedure DoMouseLeave; override;
  end;

const
  alNone = TAlignLayout.None;
  alTop = TAlignLayout.Top;
  alBottom = TAlignLayout.Bottom;
  alLeft = TAlignLayout.Left;
  alRight = TAlignLayout.Right;
  alClient = TAlignLayout.Client;

implementation

procedure TViewControl.PaintF;
begin
end;

procedure TViewControl.Paint;
begin
  PaintF;
end;

procedure TViewControl.MouseDownF(Button: TMouseButton; Shift: TShiftState; AX, AY: Single);
begin
end;

procedure TViewControl.MouseMoveF(Shift: TShiftState; AX, AY: Single);
begin
end;

procedure TViewControl.MouseUpF(Button: TMouseButton; Shift: TShiftState; AX, AY: Single);
begin
end;

procedure TViewControl.MouseWheelF(Shift: TShiftState; WheelDelta: Integer; var Handled: Boolean);
begin
end;

procedure TViewControl.MouseEnter;
begin
end;

procedure TViewControl.MouseLeave;
begin
end;

procedure TViewControl.MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Single);
begin
  inherited;
  MouseDownF(Button, Shift, X, Y);
end;

procedure TViewControl.MouseMove(Shift: TShiftState; X, Y: Single);
begin
  inherited;
  MouseMoveF(Shift, X, Y);
end;

procedure TViewControl.MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Single);
begin
  inherited;
  MouseUpF(Button, Shift, X, Y);
end;

procedure TViewControl.MouseWheel(Shift: TShiftState; WheelDelta: Integer; var Handled: Boolean);
begin
  inherited;
  MouseWheelF(Shift, WheelDelta, Handled);
end;

procedure TViewControl.DoMouseEnter;
begin
  inherited;
  MouseEnter;
end;

procedure TViewControl.DoMouseLeave;
begin
  inherited;
  MouseLeave;
end;

end.
