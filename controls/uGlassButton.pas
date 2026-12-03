unit uGlassButton;

{$mode objfpc}{$H+}

{ Een knop in de stijl van de knopjes van de VSR-880 (een afgeronde rechthoek met een opschrift), maar
  van wit doorschijnend glas: het paneel schemert erdoorheen. Bovenin zit een ledje dat rood brandt als
  de knop aan staat (Down) en donkerrood is als hij uit staat. Het opschrift staat eronder.

  Gebruik:
    - een gewone knop (GroupIndex 0): een klik roept OnClick aan; het ledje volgt wat de code in Down
      zet (bijvoorbeeld "verbonden");
    - AutoToggle: een klik wisselt Down (een aan/uit-knop);
    - een groep (GroupIndex <> 0): er staat er hoogstens een van de knoppen met dezelfde GroupIndex en
      dezelfde ouder aan, zoals bij de tabbladen en de partknoppen.
  Geen geregistreerde component: maak hem in code. De API lijkt op die van TSpeedButton (Caption, Down,
  GroupIndex, AllowAllUp, OnClick, Click), zodat hij daar zonder veel moeite voor in de plaats kan. }

interface

uses
  Classes, SysUtils, Math, Controls, Graphics, BGRABitmap, BGRABitmapTypes;

type
  TGlassButton = class(TGraphicControl)
  private
    FDown: Boolean;
    FHover: Boolean;
    FPressed: Boolean;
    FGroupIndex: Integer;
    FAllowAllUp: Boolean;
    FAutoToggle: Boolean;
    FLitColor: TColor;
    FTint: TColor;
    FBmp: TBGRABitmap;
    procedure SetTint(AValue: TColor);
    procedure SetDown(AValue: Boolean);
    procedure SetLitColor(AValue: TColor);
    procedure SetGroupIndex(AValue: Integer);
    procedure ReleaseGroup;
  protected
    procedure Paint; override;
    procedure MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
    procedure MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
    procedure MouseEnter; override;
    procedure MouseLeave; override;
    procedure TextChanged; override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    { Een klik (ook van de code): in een groep komt de knop aan te staan, bij AutoToggle wisselt hij,
      daarna volgt OnClick. }
    procedure Click; override;
    { Aan: het ledje brandt. In een groep gaan de andere knoppen uit. }
    property Down: Boolean read FDown write SetDown;
    property GroupIndex: Integer read FGroupIndex write SetGroupIndex;
    { In een groep: mag een klik op de knop die aan staat hem uitzetten? Standaard niet. }
    property AllowAllUp: Boolean read FAllowAllUp write FAllowAllUp;
    property AutoToggle: Boolean read FAutoToggle write FAutoToggle;
    { De kleur van het ledje als het brandt (standaard rood). }
    property LitColor: TColor read FLitColor write SetLitColor;
    { De kleur van het glas, bijvoorbeeld oranje voor een tabblad dat aandacht vraagt. clNone is wit. }
    property Tint: TColor read FTint write SetTint;
    property Caption;
    property Font;
    property OnClick;
    property Enabled;
    property Visible;
  end;

implementation

constructor TGlassButton.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FLitColor := TColor($2828FF);                   // rood (BGR)
  FTint := clNone;
  Cursor := crHandPoint;
  Width := 60;
  Height := 28;
  Font.Style := [fsBold];
  Font.Size := 8;
  Font.Color := TColor($202020);
  ControlStyle := ControlStyle + [csOpaque];
end;

destructor TGlassButton.Destroy;
begin
  FBmp.Free;
  inherited Destroy;
end;

procedure TGlassButton.SetLitColor(AValue: TColor);
begin
  if FLitColor = AValue then Exit;
  FLitColor := AValue;
  Invalidate;
end;

procedure TGlassButton.SetTint(AValue: TColor);
begin
  if FTint = AValue then Exit;
  FTint := AValue;
  Invalidate;
end;

procedure TGlassButton.SetGroupIndex(AValue: Integer);
begin
  if FGroupIndex = AValue then Exit;
  FGroupIndex := AValue;
  if FDown and (AValue <> 0) then
    ReleaseGroup;
end;

{ Zet de andere knoppen van de groep uit. }
procedure TGlassButton.ReleaseGroup;
var
  i: Integer;
  lOther: TControl;
begin
  if (FGroupIndex = 0) or (Parent = nil) then Exit;
  for i := 0 to Parent.ControlCount - 1 do
  begin
    lOther := Parent.Controls[i];
    if (lOther <> Self) and (lOther is TGlassButton) and
       (TGlassButton(lOther).FGroupIndex = FGroupIndex) and TGlassButton(lOther).FDown then
    begin
      TGlassButton(lOther).FDown := False;
      TGlassButton(lOther).Invalidate;
    end;
  end;
end;

procedure TGlassButton.SetDown(AValue: Boolean);
begin
  if FDown = AValue then Exit;
  FDown := AValue;
  if FDown then
    ReleaseGroup;
  Invalidate;
end;

procedure TGlassButton.TextChanged;
begin
  inherited TextChanged;
  Invalidate;
end;

procedure TGlassButton.Click;
begin
  if Enabled then
  begin
    if FGroupIndex <> 0 then
    begin
      if FDown and FAllowAllUp then
        SetDown(False)
      else
        SetDown(True);
    end
    else if FAutoToggle then
      SetDown(not FDown);
  end;
  inherited Click;
end;

procedure TGlassButton.MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  inherited MouseDown(Button, Shift, X, Y);
  if (Button = mbLeft) and Enabled then
  begin
    FPressed := True;
    Invalidate;
  end;
end;

procedure TGlassButton.MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  inherited MouseUp(Button, Shift, X, Y);
  FPressed := False;                              // de klik zelf geeft TControl via Click
  Invalidate;
end;

procedure TGlassButton.MouseEnter;
begin
  inherited MouseEnter;
  FHover := True;
  Invalidate;
end;

procedure TGlassButton.MouseLeave;
begin
  inherited MouseLeave;
  FHover := False;
  FPressed := False;
  Invalidate;
end;

procedure TGlassButton.Paint;
var
  lLit, lTint: TBGRAPixel;
  lBody, lGloss, lBorder: Byte;
  lLedR, lLedX, lLedY: Single;
  lTextTop, lTextH: Integer;
  lCaption: string;
begin
  if (FBmp = nil) or (FBmp.Width <> Width) or (FBmp.Height <> Height) then
  begin
    FBmp.Free;
    FBmp := TBGRABitmap.Create(Width, Height);
  end;
  // het paneel eronder: de kleur van de ouder (het glas is doorschijnend)
  FBmp.Fill(ColorToBGRA(ColorToRGB(Parent.Color)));

  if FPressed then
  begin
    lBody := 40; lGloss := 30; lBorder := 150;
  end
  else if FDown then
  begin
    lBody := 105; lGloss := 80; lBorder := 235;
  end
  else if FHover then
  begin
    lBody := 80; lGloss := 70; lBorder := 210;
  end
  else
  begin
    lBody := 62; lGloss := 60; lBorder := 190;
  end;
  if not Enabled then
  begin
    lBody := lBody div 2; lGloss := lGloss div 2; lBorder := lBorder div 2;
  end;

  // het glas: een witte vulling met een glans op de bovenste helft en een lichte rand
  if FTint = clNone then
    FBmp.FillRoundRectAntialias(0.5, 0.5, Width - 1.5, Height - 1.5, 4, 4, BGRA(255, 255, 255, lBody))
  else
  begin
    // gekleurd glas: een sterkere vulling in de kleur, zodat het tabblad opvalt
    lTint := ColorToBGRA(ColorToRGB(FTint));
    FBmp.FillRoundRectAntialias(0.5, 0.5, Width - 1.5, Height - 1.5, 4, 4,
      BGRA(lTint.red, lTint.green, lTint.blue, Min(255, Integer(lBody) + 130)));
  end;
  FBmp.FillRoundRectAntialias(2, 1.5, Width - 3, Height / 2, 3, 3, BGRA(255, 255, 255, lGloss));
  FBmp.RoundRectAntialias(0.5, 0.5, Width - 1.5, Height - 1.5, 4, 4, BGRA(255, 255, 255, lBorder), 1);
  FBmp.RoundRectAntialias(1.5, 1.5, Width - 2.5, Height - 2.5, 3, 3, BGRA(0, 0, 0, 38), 1);

  // het ledje bovenin
  lLedR := Max(2.5, Min(3.5, Height / 9));
  lLedX := Width / 2;
  lLedY := 3 + lLedR + 0.5;
  lLit := ColorToBGRA(ColorToRGB(FLitColor));
  if FDown then
  begin
    FBmp.FillEllipseAntialias(lLedX, lLedY, lLedR + 3, lLedR + 3, BGRA(lLit.red, lLit.green, lLit.blue, 55));
    FBmp.FillEllipseAntialias(lLedX, lLedY, lLedR + 1.5, lLedR + 1.5, BGRA(lLit.red, lLit.green, lLit.blue, 90));
    FBmp.FillEllipseAntialias(lLedX, lLedY, lLedR, lLedR, lLit);
    FBmp.FillEllipseAntialias(lLedX - lLedR * 0.3, lLedY - lLedR * 0.3, lLedR * 0.4, lLedR * 0.4,
      BGRA(255, 220, 210, 230));
  end
  else
  begin
    FBmp.FillEllipseAntialias(lLedX, lLedY, lLedR, lLedR, BGRA(lLit.red div 4, lLit.green div 4, lLit.blue div 4));
    FBmp.EllipseAntialias(lLedX, lLedY, lLedR, lLedR, BGRA(0, 0, 0, 120), 1);
    FBmp.FillEllipseAntialias(lLedX - lLedR * 0.3, lLedY - lLedR * 0.3, lLedR * 0.3, lLedR * 0.3,
      BGRA(255, 255, 255, 70));
  end;
  FBmp.Draw(Canvas, 0, 0, True);

  // het opschrift onder het ledje
  lCaption := Caption;
  if lCaption <> '' then
  begin
    Canvas.Font.Assign(Font);
    if not Enabled then
      Canvas.Font.Color := TColor($606060);
    Canvas.Brush.Style := bsClear;
    lTextH := Canvas.TextHeight(lCaption);
    lTextTop := Round(lLedY + lLedR) + 1 + (Height - Round(lLedY + lLedR) - 1 - lTextH) div 2;
    Canvas.TextOut((Width - Canvas.TextWidth(lCaption)) div 2, lTextTop, lCaption);
  end;
end;

end.
