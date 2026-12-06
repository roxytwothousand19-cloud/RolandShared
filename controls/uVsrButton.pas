unit uVsrButton;

{$mode objfpc}{$H+}

{ Een knop in de stijl van de knoppen van de recorder (M, S, R, EQ en de gereedschapsknoppen): een
  afgeronde rechthoek met een opschrift. Aan of uit (Down), of een gewone drukknop (AutoToggle uit).
  Het soort (Kind) geeft de kleuren: Mute rood, Solo geel, Rec felrood, Accent het blauw van de
  recorder, Led groen. Bij Accent en Led is een uitgeschakelde knop donker met blauw opschrift.

  OnChange komt als Down verandert door een klik of via Down; SetDownSilent zonder OnChange. Bij een
  drukknop (AutoToggle = False) komt OnClick. }

interface

uses
  Classes, SysUtils, Controls, Graphics, LCLType, BGRABitmap, BGRABitmapTypes, uVsrTheme, uVsrControl;

type
  TVsrButtonKind = (vbAccent, vbMute, vbSolo, vbRec, vbLed, vbTab);

  TVsrButton = class(TVsrControl)
  private
    FKind: TVsrButtonKind;
    FDown: Boolean;
    FAutoToggle: Boolean;
    FPressed: Boolean;
    FFontSize: Integer;
    FGroupIndex: Integer;
    FOnChange: TNotifyEvent;
    procedure SetKind(AValue: TVsrButtonKind);
    procedure SetDown(AValue: Boolean);
    procedure SetFontSize(AValue: Integer);
    procedure ReleaseGroup;
  protected
    procedure Paint; override;
    procedure MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
    procedure MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
    procedure TextChanged; override;
  public
    constructor Create(AOwner: TComponent); override;
    procedure SetDownSilent(AValue: Boolean);
    function ValueText: string; override;
    property Kind: TVsrButtonKind read FKind write SetKind;
    property Down: Boolean read FDown write SetDown;
    { Aan: een klik wisselt Down. Uit: een drukknop (alleen OnClick). }
    property AutoToggle: Boolean read FAutoToggle write FAutoToggle;
    { Een groep (<> 0): van de knoppen met dezelfde GroupIndex en ouder staat er een aan (tabbladen). }
    property GroupIndex: Integer read FGroupIndex write FGroupIndex;
    property FontSize: Integer read FFontSize write SetFontSize;
    property OnChange: TNotifyEvent read FOnChange write FOnChange;
    property Caption;
    property OnClick;
  end;

implementation

constructor TVsrButton.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FAutoToggle := True;
  FFontSize := 11;
  Width := 24;
  Height := 18;
  Cursor := crHandPoint;
end;

procedure TVsrButton.SetKind(AValue: TVsrButtonKind);
begin
  if FKind = AValue then Exit;
  FKind := AValue;
  Invalidate;
end;

procedure TVsrButton.SetFontSize(AValue: Integer);
begin
  if FFontSize = AValue then Exit;
  FFontSize := AValue;
  Invalidate;
end;

procedure TVsrButton.TextChanged;
begin
  inherited TextChanged;
  Invalidate;
end;

procedure TVsrButton.ReleaseGroup;
var
  i: Integer;
  lOther: TControl;
begin
  if (FGroupIndex = 0) or (Parent = nil) then Exit;
  for i := 0 to Parent.ControlCount - 1 do
  begin
    lOther := Parent.Controls[i];
    if (lOther <> Self) and (lOther is TVsrButton) and (TVsrButton(lOther).GroupIndex = FGroupIndex) then
      TVsrButton(lOther).SetDownSilent(False);
  end;
end;

procedure TVsrButton.SetDown(AValue: Boolean);
begin
  if FDown = AValue then Exit;
  FDown := AValue;
  if FDown then ReleaseGroup;
  Invalidate;
  if Assigned(FOnChange) then FOnChange(Self);
end;

procedure TVsrButton.SetDownSilent(AValue: Boolean);
begin
  if FDown = AValue then Exit;
  FDown := AValue;
  if FDown then ReleaseGroup;
  Invalidate;
end;

function TVsrButton.ValueText: string;
begin
  if FDown then Result := 'on' else Result := 'off';
end;

procedure TVsrButton.Paint;
var
  lBmp: TBGRABitmap;
  lFill, lText: TColor;
  lOn: Boolean;
begin
  lOn := FDown;
  case FKind of
    vbMute: begin if lOn then lFill := clVsrMuteOn else lFill := clVsrMuteOff; lText := clWhite; end;
    vbSolo: begin if lOn then lFill := clVsrSoloOn else lFill := clVsrSoloOff;
      if lOn then lText := TColor($111111) else lText := clWhite; end;
    vbRec: begin if lOn then lFill := clVsrRecOn else lFill := clVsrRecOff;
      if lOn then lText := clWhite else lText := TColor($4444FF); end;
    vbLed: begin if lOn then lFill := clVsrGreenOn else lFill := clVsrInk2;
      if lOn then lText := TColor($111111) else lText := clVsrAccent; end;
    vbTab: begin if lOn then lFill := clVsrOrange else lFill := clVsrLane;
      if lOn then lText := TColor($111111) else lText := clVsrTextDim; end;
  else
    begin
      if lOn then lFill := clVsrOrange else lFill := clVsrBtnFill;
      if lOn then lText := TColor($000000) else lText := clVsrAccent;
    end;
  end;
  if not Enabled then
  begin
    lFill := VsrShade(lFill, 60);
    lText := VsrShade(lText, 60);
  end;
  lBmp := BeginDraw;
  if FPressed then lFill := VsrShade(lFill, 80)
  else if Hover and not lOn then lFill := VsrShade(lFill, 125);
  lBmp.FillRoundRectAntialias(0.5, 0.5, Width - 0.5, Height - 0.5, 3, 3, VsrBGRA(lFill));
  if Hover then
    lBmp.RoundRectAntialias(0.5, 0.5, Width - 1, Height - 1, 3, 3, VsrBGRA(clVsrAccent), 1);
  EndDraw;
  PaintText(Rect(0, 0, Width, Height), Caption, lText, FFontSize, taCenter, True);
end;

procedure TVsrButton.MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  inherited MouseDown(Button, Shift, X, Y);
  if Button = mbLeft then
  begin
    FPressed := True;
    Invalidate;
  end;
end;

procedure TVsrButton.MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
var
  lInside: Boolean;
begin
  inherited MouseUp(Button, Shift, X, Y);
  lInside := FPressed and (X >= 0) and (Y >= 0) and (X < Width) and (Y < Height);
  FPressed := False;
  Invalidate;
  if (Button <> mbLeft) or not lInside or not Enabled then Exit;
  if FGroupIndex <> 0 then
    SetDown(True)
  else if FAutoToggle then
    SetDown(not FDown);
end;

end.
