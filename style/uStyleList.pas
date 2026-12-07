unit uStyleList;

{$IFDEF FPC}
  {$MODE Delphi}
{$ENDIF}

{ Een lijst met tekstregels in de default style, voor een logboek of een lijst met verschillen.
  De regels komen op aanvraag (OnGetLine), dus de lijst mag lang zijn. Bladeren met het muiswiel;
  een klik kiest een regel. }

interface

uses
{$IFDEF FPC}
  Classes, SysUtils, Types, Math, Controls, Graphics, uGfxLcl,
{$ELSE}
  System.Classes, System.SysUtils, System.Types, System.UITypes, System.Math, FMX.Types,
  FMX.Controls, FMX.Graphics, uGfxFmx,
{$ENDIF}
  uDraw, uTheme, uStyleControl;

type
  TStyleGetLine = function(Sender: TObject; AIndex: Integer): string of object;
  TStyleSelectLine = procedure(Sender: TObject; AIndex: Integer) of object;

  TStyleList = class(TStyleControl)
  private
    FCount: Integer;
    FTop: Integer;
    FSelected: Integer;
    FOnGetLine: TStyleGetLine;
    FOnSelect: TStyleSelectLine;
    function Visible_: Integer;
    procedure ScrollTo(ATop: Integer);
  protected
    procedure PaintF; override;
    procedure MouseDownF(Button: TMouseButton; Shift: TShiftState; AX, AY: Single); override;
    procedure MouseWheelF(Shift: TShiftState; WheelDelta: Integer; var Handled: Boolean); override;
  public
    constructor Create(AOwner: TComponent); override;
    { Zet het aantal regels. AFollow: naar het einde bladeren. }
    procedure SetCount(ACount: Integer; AFollow: Boolean = False);
    property Count: Integer read FCount;
    property OnGetLine: TStyleGetLine read FOnGetLine write FOnGetLine;
    property OnSelect: TStyleSelectLine read FOnSelect write FOnSelect;
  end;

implementation

const
  cRow = 15;

constructor TStyleList.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FSelected := -1;
end;

function TStyleList.Visible_: Integer;
begin
  Result := Max(1, Trunc((Height - 6) / cRow));
end;

procedure TStyleList.ScrollTo(ATop: Integer);
begin
  FTop := Max(0, Min(ATop, FCount - Visible_));
  Repaint;
end;

procedure TStyleList.SetCount(ACount: Integer; AFollow: Boolean);
begin
  FCount := ACount;
  if FSelected >= FCount then
    FSelected := -1;
  if AFollow then
    ScrollTo(FCount)
  else
    ScrollTo(FTop);
end;

procedure TStyleList.PaintF;
var
  lI, lIndex: Integer;
  lY, lBar, lPos: Single;
begin
  PaintBack;
  FillBox(Canvas, LocalRect, clInk, 3);
  if not Assigned(FOnGetLine) then
    Exit;
  for lI := 0 to Visible_ - 1 do
  begin
    lIndex := FTop + lI;
    if lIndex >= FCount then
      Break;
    lY := 3 + lI * cRow;
    if lIndex = FSelected then
      FillBox(Canvas, RectF(2, lY, Width - 8, lY + cRow), clHeaderFill);
    DrawLabel(Canvas, RectF(6, lY, Width - 10, lY + cRow), FOnGetLine(Self, lIndex), clText, 8,
      TTextAlign.Leading);
  end;
  if FCount > Visible_ then
  begin
    lBar := Max(12, (Height - 4) * Visible_ / FCount);
    lPos := 2 + (Height - 4 - lBar) * FTop / (FCount - Visible_);
    FillBox(Canvas, RectF(Width - 6, lPos, Width - 2, lPos + lBar), clAccent, 2);
  end;
end;

procedure TStyleList.MouseDownF(Button: TMouseButton; Shift: TShiftState; AX, AY: Single);
var
  lIndex: Integer;
begin
  if Button <> TMouseButton.mbLeft then
    Exit;
  lIndex := FTop + Trunc((AY - 3) / cRow);
  if (lIndex < 0) or (lIndex >= FCount) then
    Exit;
  FSelected := lIndex;
  Repaint;
  if Assigned(FOnSelect) then
    FOnSelect(Self, lIndex);
end;

procedure TStyleList.MouseWheelF(Shift: TShiftState; WheelDelta: Integer; var Handled: Boolean);
begin
  if ssShift in Shift then
    ScrollTo(FTop - Sign(WheelDelta) * Visible_)
  else
    ScrollTo(FTop - Sign(WheelDelta) * 3);
  Handled := True;
end;

end.
