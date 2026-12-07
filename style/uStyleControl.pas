unit uStyleControl;

{$IFDEF FPC}
  {$MODE Delphi}
{$ENDIF}

{ De basis van de besturingen van de default style: een zelfgetekende view die zijn eigen
  achtergrond vult (BackColor), zodat hij op een paneel en op het venster goed staat. }

interface

uses
{$IFDEF FPC}
  Classes, SysUtils, Types, Controls, Graphics, uGfxLcl,
{$ELSE}
  System.Classes, System.SysUtils, System.Types, System.UITypes, FMX.Types, FMX.Controls,
  FMX.Graphics, uGfxFmx,
{$ENDIF}
  uDraw, uTheme;

type
  TStyleControl = class(TViewControl)
  private
    FBackColor: TAlphaColor;
    procedure SetBackColor(AValue: TAlphaColor);
  protected
    { Vult de achtergrond; elke afgeleide roept dit als eerste aan in PaintF. }
    procedure PaintBack;
  public
    constructor Create(AOwner: TComponent); override;
    property BackColor: TAlphaColor read FBackColor write SetBackColor;
  end;

implementation

constructor TStyleControl.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FBackColor := clBackground;
end;

procedure TStyleControl.SetBackColor(AValue: TAlphaColor);
begin
  FBackColor := AValue;
{$IFDEF FPC}
  Color := ToColor(AValue);          // kinderen vullen hun hoeken met de kleur van de ouder
{$ENDIF}
  Repaint;
end;

procedure TStyleControl.PaintBack;
begin
  FillBox(Canvas, LocalRect, FBackColor);
end;

end.
