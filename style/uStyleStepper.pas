unit uStyleStepper;

{$IFDEF FPC}
  {$MODE Delphi}
{$ENDIF}

{ Keuzebesturing in de default style: een titel, een pijl naar links, het gekozen item in een
  donker vak en een pijl naar rechts. Klik op een pijl of draai het muiswiel (met Shift tien
  stappen). OnChange komt alleen bij een keuze van de gebruiker. }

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
  TStyleStepper = class(TStyleControl)
  private
    FItems: TStringList;
    FIndex: Integer;
    FTitle: string;
    FTitleWidth: Single;
    FOnChange: TNotifyEvent;
    procedure ItemsChanged(Sender: TObject);
    procedure SetTitle(const AValue: string);
    procedure Step(ADelta: Integer);
  protected
    procedure PaintF; override;
    procedure MouseDownF(Button: TMouseButton; Shift: TShiftState; AX, AY: Single); override;
    procedure MouseWheelF(Shift: TShiftState; WheelDelta: Integer; var Handled: Boolean); override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    { Zet de keuze zonder OnChange. }
    procedure SetIndexSilent(AIndex: Integer);
    { Vult de lijst met de getallen AFrom..ATo. }
    procedure SetNumbers(AFrom, ATo: Integer);
    function Text: string;
    property Items: TStringList read FItems;
    property ItemIndex: Integer read FIndex;
    property Title: string read FTitle write SetTitle;
    { Breedte van de titel links van de pijlen (0 = geen titel). }
    property TitleWidth: Single read FTitleWidth write FTitleWidth;
    property OnChange: TNotifyEvent read FOnChange write FOnChange;
  end;

implementation

const
  cArrow = 20;

constructor TStyleStepper.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FItems := TStringList.Create;
  FItems.OnChange := ItemsChanged;
  FIndex := -1;
end;

destructor TStyleStepper.Destroy;
begin
  FItems.Free;
  inherited Destroy;
end;

procedure TStyleStepper.ItemsChanged(Sender: TObject);
begin
  if FIndex >= FItems.Count then
    FIndex := FItems.Count - 1;
  if (FIndex < 0) and (FItems.Count > 0) then
    FIndex := 0;
  Repaint;
end;

procedure TStyleStepper.SetTitle(const AValue: string);
begin
  FTitle := AValue;
  Repaint;
end;

procedure TStyleStepper.SetIndexSilent(AIndex: Integer);
begin
  if (AIndex >= 0) and (AIndex < FItems.Count) then
  begin
    FIndex := AIndex;
    Repaint;
  end;
end;

procedure TStyleStepper.SetNumbers(AFrom, ATo: Integer);
var
  lI: Integer;
begin
  FItems.BeginUpdate;
  try
    FItems.Clear;
    for lI := AFrom to ATo do
      FItems.Add(IntToStr(lI));
  finally
    FItems.EndUpdate;
  end;
end;

function TStyleStepper.Text: string;
begin
  if (FIndex >= 0) and (FIndex < FItems.Count) then
    Result := FItems[FIndex]
  else
    Result := '';
end;

procedure TStyleStepper.Step(ADelta: Integer);
var
  lNew: Integer;
begin
  if FItems.Count = 0 then
    Exit;
  lNew := Max(0, Min(FItems.Count - 1, FIndex + ADelta));
  if lNew = FIndex then
    Exit;
  FIndex := lNew;
  Repaint;
  if Assigned(FOnChange) then
    FOnChange(Self);
end;

procedure TStyleStepper.PaintF;
var
  lX, lMid: Single;
begin
  PaintBack;
  lX := FTitleWidth;
  lMid := Height / 2;
  if FTitleWidth > 0 then
    DrawLabel(Canvas, RectF(0, 0, FTitleWidth, Height), FTitle, clAccent, 8,
      TTextAlign.Leading, True);
  FillBox(Canvas, RectF(lX + cArrow, 0, Width - cArrow, Height), clInk, 3);
  StrokeBox(Canvas, RectF(lX + cArrow + 0.5, 0.5, Width - cArrow - 0.5, Height - 0.5),
    clKnobEdge, 1, 3);
  DrawLabel(Canvas, RectF(lX + cArrow + 2, 0, Width - cArrow - 2, Height), Text, clText, 9,
    TTextAlign.Center, True);
  FillPoly(Canvas, [PointF(lX + 5, lMid), PointF(lX + 15, lMid - 6), PointF(lX + 15, lMid + 6)],
    clAccent);
  FillPoly(Canvas, [PointF(Width - 5, lMid), PointF(Width - 15, lMid - 6),
    PointF(Width - 15, lMid + 6)], clAccent);
end;

procedure TStyleStepper.MouseDownF(Button: TMouseButton; Shift: TShiftState; AX, AY: Single);
begin
  if (Button <> TMouseButton.mbLeft) or (AX < FTitleWidth) then
    Exit;
  if AX < FTitleWidth + cArrow then
    Step(-1)
  else if AX > Width - cArrow then
    Step(1);
end;

procedure TStyleStepper.MouseWheelF(Shift: TShiftState; WheelDelta: Integer; var Handled: Boolean);
begin
  if ssShift in Shift then
    Step(Sign(WheelDelta) * 10)
  else
    Step(Sign(WheelDelta));
  Handled := True;
end;

end.
