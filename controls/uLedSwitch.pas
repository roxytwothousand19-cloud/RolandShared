unit uLedSwitch;

{$mode objfpc}{$H+}

{ Een aan/uit-schakelaar in de vorm van een LED (het groene vierkantje van het oude programma).
  Klikken wisselt. Geen geregistreerde component: maak hem in code, bijvoorbeeld
    lSwitch := TLedSwitch.Create(Self); lSwitch.Parent := Self; lSwitch.OnChange := @Gewijzigd;

  OnChange komt bij elke verandering door de gebruiker of via Checked. SetCheckedSilent past hem aan
  zonder OnChange, voor als de waarde van de MC-303 zelf komt. }

interface

uses
  Classes, SysUtils, Math, Controls, Graphics, BGRABitmap, BGRABitmapTypes;

type
  TLedSwitch = class(TGraphicControl)
  private
    FChecked: Boolean;
    FLitColor: TColor;
    FBackColor: TColor;
    FOnChange: TNotifyEvent;
    FBmp: TBGRABitmap;
    procedure SetChecked(AValue: Boolean);
    procedure SetLitColor(AValue: TColor);
    procedure SetBackColor(AValue: TColor);
  protected
    procedure Paint; override;
    procedure Click; override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    procedure SetCheckedSilent(AValue: Boolean);
    property Checked: Boolean read FChecked write SetChecked;
    { De kleur als hij aan staat (standaard groen). }
    property LitColor: TColor read FLitColor write SetLitColor;
    { De kleur om de schakelaar; clNone (standaard) = die van de ouder. Voor een rij die oplicht. }
    property BackColor: TColor read FBackColor write SetBackColor;
    property OnChange: TNotifyEvent read FOnChange write FOnChange;
    property Visible;
    property Enabled;
  end;

implementation

constructor TLedSwitch.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FLitColor := TColor($28D228);                   // groen (BGR)
  FBackColor := clNone;
  Width := 16;
  Height := 11;
end;

destructor TLedSwitch.Destroy;
begin
  FBmp.Free;
  inherited Destroy;
end;

procedure TLedSwitch.SetChecked(AValue: Boolean);
begin
  if FChecked = AValue then Exit;
  FChecked := AValue;
  Invalidate;
  if Assigned(FOnChange) then
    FOnChange(Self);
end;

procedure TLedSwitch.SetCheckedSilent(AValue: Boolean);
begin
  if FChecked = AValue then Exit;
  FChecked := AValue;
  Invalidate;
end;

procedure TLedSwitch.SetLitColor(AValue: TColor);
begin
  if FLitColor = AValue then Exit;
  FLitColor := AValue;
  Invalidate;
end;

procedure TLedSwitch.SetBackColor(AValue: TColor);
begin
  if FBackColor = AValue then Exit;
  FBackColor := AValue;
  Invalidate;
end;

procedure TLedSwitch.Click;
begin
  inherited Click;
  if Enabled then
    SetChecked(not FChecked);
end;

procedure TLedSwitch.Paint;
var
  lLit, lBody, lInner: TBGRAPixel;
begin
  if (FBmp = nil) or (FBmp.Width <> Width) or (FBmp.Height <> Height) then
  begin
    FBmp.Free;
    FBmp := TBGRABitmap.Create(Width, Height);
  end;
  lLit := ColorToBGRA(ColorToRGB(FLitColor));
  if not Enabled then
    lLit := BGRA(lLit.red div 3 + 50, lLit.green div 3 + 50, lLit.blue div 3 + 50);
  if FChecked then
  begin
    lBody := lLit;
    lInner := BGRA(Min(255, lLit.red + 70), Min(255, lLit.green + 70), Min(255, lLit.blue + 70));
  end
  else
  begin
    lBody := BGRA(lLit.red div 5, lLit.green div 5, lLit.blue div 5);
    lInner := BGRA(lLit.red div 4, lLit.green div 4, lLit.blue div 4);
  end;
  if FBackColor <> clNone then
    FBmp.Fill(ColorToBGRA(ColorToRGB(FBackColor)))
  else
    FBmp.Fill(ColorToBGRA(ColorToRGB(Parent.Color)));
  FBmp.FillRoundRectAntialias(0.5, 0.5, Width - 1.5, Height - 1.5, 2, 2, BGRA(8, 8, 8));
  FBmp.FillRoundRectAntialias(2, 2, Width - 3, Height - 3, 1.5, 1.5, lBody);
  if FChecked then
    FBmp.FillRoundRectAntialias(3.5, 3.5, Width - 5, Height - 5, 1, 1, lInner);
  FBmp.Draw(Canvas, 0, 0, True);
end;

end.
