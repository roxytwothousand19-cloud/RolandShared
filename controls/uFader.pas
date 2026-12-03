unit uFader;

{$mode objfpc}{$H+}

{ Een fader (schuifregelaar) als LCL-besturing, liggend of staand. De rekenkant staat in uFaderModel
  (en het bereik in uKnobModel), het tekenen in uFaderPaint; hier zit alleen wat bij het venster
  hoort: muis, wiel, toetsen en focus.

  Bediening
    muis      klikken zet het hendel daar, daarna slepen; met Shift beweegt het hendel vier keer zo
              langzaam mee met de muis (nauwkeurig instellen);
    wiel      een stap per klik, met Shift een tiende van het bereik;
    toetsen   pijlen = een stap, PgUp/PgDn = groot, Home/End = minimum/maximum;
    dubbelklik zet de fader terug op de standaardwaarde.

  Geen geregistreerde component: maak hem in code, bijvoorbeeld
    lFader := TFader.Create(Self); lFader.Parent := Self; lFader.SetRange(0, 127, 100);

  OnChange komt bij elke verandering door de gebruiker of via Value. SetValueSilent past de fader aan
  zonder OnChange, voor als de waarde van de MC-303 zelf komt. }

interface

uses
  Classes, SysUtils, Math, Types, Controls, Graphics, LCLType, BGRABitmap, BGRABitmapTypes,
  uKnobModel, uFaderModel, uFaderPaint;

type
  TFader = class(TCustomControl)
  private
    FModel: TKnobModel;
    FValue: Integer;
    FVertical: Boolean;
    FBmp: TBGRABitmap;
    FOnChange: TNotifyEvent;
    FDragging: Boolean;
    FDragStartPos: Double;                      // de muisplek (langs de baan) bij het begin van een sleep
    FDragStartValue: Integer;
    FFine: Boolean;
    procedure SetValue(AValue: Integer);
    procedure SetVertical(AValue: Boolean);
    function GetMin: Integer;
    function GetMax: Integer;
    function GetDefaultValue: Integer;
    procedure ChangeTo(AValue: Integer);
    function MouseAlong(X, Y: Integer): Double;
  protected
    procedure Paint; override;
    procedure MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
    procedure MouseMove(Shift: TShiftState; X, Y: Integer); override;
    procedure MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
    procedure DblClick; override;
    function DoMouseWheel(Shift: TShiftState; WheelDelta: Integer; MousePos: TPoint): Boolean;
      override;
    procedure KeyDown(var Key: Word; Shift: TShiftState); override;
    procedure DoEnter; override;
    procedure DoExit; override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    procedure SetRange(AMin, AMax, ADefault: Integer);
    procedure SetValueSilent(AValue: Integer);
    property Min: Integer read GetMin;
    property Max: Integer read GetMax;
    property DefaultValue: Integer read GetDefaultValue;
    { De waarde, binnen Min..Max. }
    property Value: Integer read FValue write SetValue;
    { Staand (het minimum onderaan) in plaats van liggend. }
    property Vertical: Boolean read FVertical write SetVertical;
    property OnChange: TNotifyEvent read FOnChange write FOnChange;
    property Color;
    property ParentColor;
    property TabStop;
    property TabOrder;
    property Enabled;
    property Visible;
  end;

implementation

constructor TFader.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FModel := KnobModel(0, 127, 64);
  FValue := FModel.Default;
  ParentColor := True;
  TabStop := True;
  ControlStyle := ControlStyle + [csOpaque];
  Width := 90;
  Height := 20;
end;

destructor TFader.Destroy;
begin
  FBmp.Free;
  inherited Destroy;
end;

procedure TFader.SetRange(AMin, AMax, ADefault: Integer);
begin
  FModel := KnobModel(AMin, AMax, ADefault);
  FValue := KnobClamp(FModel, FValue);
  Invalidate;
end;

function TFader.GetMin: Integer;
begin
  Result := FModel.Min;
end;

function TFader.GetMax: Integer;
begin
  Result := FModel.Max;
end;

function TFader.GetDefaultValue: Integer;
begin
  Result := FModel.Default;
end;

procedure TFader.SetValue(AValue: Integer);
begin
  ChangeTo(AValue);
end;

procedure TFader.SetValueSilent(AValue: Integer);
begin
  AValue := KnobClamp(FModel, AValue);
  if AValue = FValue then Exit;
  FValue := AValue;
  Invalidate;
end;

procedure TFader.ChangeTo(AValue: Integer);
begin
  AValue := KnobClamp(FModel, AValue);
  if AValue = FValue then Exit;
  FValue := AValue;
  Invalidate;
  if Assigned(FOnChange) then
    FOnChange(Self);
end;

procedure TFader.SetVertical(AValue: Boolean);
begin
  if FVertical = AValue then Exit;
  FVertical := AValue;
  Invalidate;
end;

{ De plek van de muis langs de baan: x bij een liggende fader, y bij een staande. }
function TFader.MouseAlong(X, Y: Integer): Double;
begin
  if FVertical then
    Result := Y
  else
    Result := X;
end;

procedure TFader.Paint;
var
  lFraction: Double;
begin
  if (FBmp = nil) or (FBmp.Width <> Width) or (FBmp.Height <> Height) then
  begin
    FBmp.Free;
    FBmp := TBGRABitmap.Create(Width, Height);
  end;
  FBmp.Fill(ColorToBGRA(ColorToRGB(Color)));
  lFraction := KnobFraction(FModel, FValue);
  DrawFader(FBmp, Rect(0, 0, Width, Height), lFraction, FVertical, Focused, Enabled);
  FBmp.Draw(Canvas, 0, 0, True);
end;

procedure TFader.MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
var
  lStart, lLength: Double;
begin
  inherited MouseDown(Button, Shift, X, Y);
  if Button <> mbLeft then Exit;
  if CanFocus then SetFocus;
  FDragging := True;
  FFine := ssShift in Shift;
  MouseCapture := True;
  FaderTrack(Rect(0, 0, Width, Height), FVertical, lStart, lLength);
  if FFine then
  begin
    // nauwkeurig: het hendel blijft staan, alleen de beweging telt
    FDragStartPos := MouseAlong(X, Y);
    FDragStartValue := FValue;
  end
  else
    ChangeTo(FaderValueAt(FModel, MouseAlong(X, Y), lStart, lLength));
end;

procedure TFader.MouseMove(Shift: TShiftState; X, Y: Integer);
var
  lStart, lLength: Double;
begin
  inherited MouseMove(Shift, X, Y);
  if not FDragging then Exit;
  FaderTrack(Rect(0, 0, Width, Height), FVertical, lStart, lLength);
  if ssShift in Shift then
  begin
    if not FFine then
    begin
      // net op nauwkeurig overgeschakeld: vanaf hier beginnen
      FFine := True;
      FDragStartPos := MouseAlong(X, Y);
      FDragStartValue := FValue;
    end;
    // een kwart van de gewone verschuiving
    ChangeTo(FDragStartValue + Round((MouseAlong(X, Y) - FDragStartPos) / lLength *
      (FModel.Max - FModel.Min) / 4));
  end
  else
  begin
    FFine := False;
    ChangeTo(FaderValueAt(FModel, MouseAlong(X, Y), lStart, lLength));
  end;
end;

procedure TFader.MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  inherited MouseUp(Button, Shift, X, Y);
  if Button <> mbLeft then Exit;
  FDragging := False;
  MouseCapture := False;
end;

procedure TFader.DblClick;
begin
  inherited DblClick;
  ChangeTo(FModel.Default);
end;

function TFader.DoMouseWheel(Shift: TShiftState; WheelDelta: Integer; MousePos: TPoint): Boolean;
begin
  ChangeTo(KnobStepValue(FModel, FValue, WheelDelta div 120, ssShift in Shift));
  Result := True;
end;

procedure TFader.KeyDown(var Key: Word; Shift: TShiftState);
begin
  inherited KeyDown(Key, Shift);
  case Key of
    VK_UP, VK_RIGHT: ChangeTo(KnobStepValue(FModel, FValue, 1));
    VK_DOWN, VK_LEFT: ChangeTo(KnobStepValue(FModel, FValue, -1));
    VK_PRIOR: ChangeTo(KnobStepValue(FModel, FValue, 1, True));
    VK_NEXT: ChangeTo(KnobStepValue(FModel, FValue, -1, True));
    VK_HOME: ChangeTo(FModel.Min);
    VK_END: ChangeTo(FModel.Max);
  else
    Exit;
  end;
  Key := 0;
end;

procedure TFader.DoEnter;
begin
  inherited DoEnter;
  Invalidate;
end;

procedure TFader.DoExit;
begin
  inherited DoExit;
  Invalidate;
end;

end.
