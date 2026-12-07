unit uStylePage;

{$IFDEF FPC}
  {$MODE Delphi}
{$ENDIF}

{ Een pagina in de default style: tekent panelen met een opschrift en losse teksten, en maakt de
  besturingen erop. Alle maten in logische eenheden, gelijk voor Lazarus en FMX. Een editor leidt
  zijn pagina's hiervan af en bouwt ze in Build. }

interface

uses
{$IFDEF FPC}
  Classes, SysUtils, Types, Controls, Graphics, uGfxLcl,
{$ELSE}
  System.Classes, System.SysUtils, System.Types, System.UITypes, FMX.Types, FMX.Controls,
  FMX.Graphics, uGfxFmx,
{$ENDIF}
  uDraw, uTheme, uStyleControl, uToolButton, uStyleKnob, uStyleStepper, uStylePad;

type
  TStylePanel = record
    Rect: TRectF;
    Title: string;
    Color: TAlphaColor;
  end;

  TStyleText = record
    Rect: TRectF;
    Text: string;
    Color: TAlphaColor;
    Size: Single;
    Align: TTextAlign;
    Bold: Boolean;
  end;

  TStylePage = class(TStyleControl)
  private
    FPanels: array of TStylePanel;
    FTexts: array of TStyleText;
  protected
    procedure PaintF; override;
    { De achtergrondkleur op een plaats: die van het paneel daar, anders die van de pagina. }
    function ColorAt(AX, AY: Single): TAlphaColor;
  public
    procedure AddPanel(ALeft, ATop, AWidth, AHeight: Single; const ATitle: string);
    { Geeft het nummer van de tekst, voor SetText. }
    function AddText(ALeft, ATop, AWidth, AHeight: Single; const AText: string;
      ASize: Single = 9; AAlign: TTextAlign = TTextAlign.Leading; ABold: Boolean = False): Integer;
    procedure SetText(AIndex: Integer; const AText: string);
    procedure SetTextColor(AIndex: Integer; AColor: TAlphaColor);
    function AddButton(ALeft, ATop, AWidth, AHeight: Single; const ACaption: string;
      AOnClick: TNotifyEvent): TToolButton;
    function AddKnob(ALeft, ATop, AWidth, AHeight: Single; const ATitle: string;
      AMin, AMax, ADefault: Integer; AOnChange: TNotifyEvent): TStyleKnob;
    function AddStepper(ALeft, ATop, AWidth, AHeight: Single; const ATitle: string;
      ATitleWidth: Single; AOnChange: TNotifyEvent): TStyleStepper;
    function AddPad(ALeft, ATop, AWidth, AHeight: Single): TStylePad;
    { Zet een zelfgemaakte besturing op de pagina. }
    procedure AddControl(AControl: TStyleControl; ALeft, ATop, AWidth, AHeight: Single);
  end;

implementation

function TStylePage.ColorAt(AX, AY: Single): TAlphaColor;
var
  lI: Integer;
begin
  Result := BackColor;
  for lI := 0 to High(FPanels) do
    if (AX >= FPanels[lI].Rect.Left) and (AX < FPanels[lI].Rect.Right) and
       (AY >= FPanels[lI].Rect.Top) and (AY < FPanels[lI].Rect.Bottom) then
      Result := FPanels[lI].Color;
end;

procedure TStylePage.PaintF;
var
  lI: Integer;
  lRect: TRectF;
begin
  PaintBack;
  for lI := 0 to High(FPanels) do
  begin
    lRect := FPanels[lI].Rect;
    FillBox(Canvas, lRect, FPanels[lI].Color, 6);
    StrokeBox(Canvas, RectF(lRect.Left + 0.5, lRect.Top + 0.5, lRect.Right - 0.5,
      lRect.Bottom - 0.5), clLaneBorder, 1, 6);
    DrawLabel(Canvas, RectF(lRect.Left + 10, lRect.Top + 4, lRect.Right - 10, lRect.Top + 22),
      FPanels[lI].Title, clAccent, 9, TTextAlign.Leading, True);
  end;
  for lI := 0 to High(FTexts) do
    DrawLabel(Canvas, FTexts[lI].Rect, FTexts[lI].Text, FTexts[lI].Color, FTexts[lI].Size,
      FTexts[lI].Align, FTexts[lI].Bold);
end;

procedure TStylePage.AddPanel(ALeft, ATop, AWidth, AHeight: Single; const ATitle: string);
var
  lI: Integer;
begin
  lI := Length(FPanels);
  SetLength(FPanels, lI + 1);
  FPanels[lI].Rect := RectF(ALeft, ATop, ALeft + AWidth, ATop + AHeight);
  FPanels[lI].Title := ATitle;
  FPanels[lI].Color := clLane;
  Repaint;
end;

function TStylePage.AddText(ALeft, ATop, AWidth, AHeight: Single; const AText: string;
  ASize: Single; AAlign: TTextAlign; ABold: Boolean): Integer;
begin
  Result := Length(FTexts);
  SetLength(FTexts, Result + 1);
  FTexts[Result].Rect := RectF(ALeft, ATop, ALeft + AWidth, ATop + AHeight);
  FTexts[Result].Text := AText;
  FTexts[Result].Color := clText;
  FTexts[Result].Size := ASize;
  FTexts[Result].Align := AAlign;
  FTexts[Result].Bold := ABold;
  Repaint;
end;

procedure TStylePage.SetText(AIndex: Integer; const AText: string);
begin
  if FTexts[AIndex].Text <> AText then
  begin
    FTexts[AIndex].Text := AText;
    Repaint;
  end;
end;

procedure TStylePage.SetTextColor(AIndex: Integer; AColor: TAlphaColor);
begin
  FTexts[AIndex].Color := AColor;
  Repaint;
end;

procedure TStylePage.AddControl(AControl: TStyleControl; ALeft, ATop, AWidth, AHeight: Single);
begin
  AControl.Parent := Self;
  AControl.BackColor := ColorAt(ALeft, ATop);
  AControl.SetBounds(ALeft, ATop, AWidth, AHeight);
end;

function TStylePage.AddButton(ALeft, ATop, AWidth, AHeight: Single; const ACaption: string;
  AOnClick: TNotifyEvent): TToolButton;
begin
  Result := TToolButton.Create(Self);
  Result.Parent := Self;
  Result.Icon := tiNone;
  Result.LabelText := ACaption;
  Result.OnClick := AOnClick;
  Result.SetBounds(ALeft, ATop, AWidth, AHeight);
end;

function TStylePage.AddKnob(ALeft, ATop, AWidth, AHeight: Single; const ATitle: string;
  AMin, AMax, ADefault: Integer; AOnChange: TNotifyEvent): TStyleKnob;
begin
  Result := TStyleKnob.Create(Self);
  Result.Title := ATitle;
  Result.SetRange(AMin, AMax, ADefault);
  Result.ShowPlus := AMin < 0;
  Result.OnChange := AOnChange;
  AddControl(Result, ALeft, ATop, AWidth, AHeight);
end;

function TStylePage.AddStepper(ALeft, ATop, AWidth, AHeight: Single; const ATitle: string;
  ATitleWidth: Single; AOnChange: TNotifyEvent): TStyleStepper;
begin
  Result := TStyleStepper.Create(Self);
  Result.Title := ATitle;
  Result.TitleWidth := ATitleWidth;
  Result.OnChange := AOnChange;
  AddControl(Result, ALeft, ATop, AWidth, AHeight);
end;

function TStylePage.AddPad(ALeft, ATop, AWidth, AHeight: Single): TStylePad;
begin
  Result := TStylePad.Create(Self);
  AddControl(Result, ALeft, ATop, AWidth, AHeight);
end;

end.
