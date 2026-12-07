unit uRolandMidiView;

{$IFDEF FPC}
  {$MODE Delphi}
{$ENDIF}

{ Het MIDI-tabblad van de VSR-recorder als zelfstandige control voor Lazarus (LCL + BGRABitmap) en
  Delphi FireMonkey: oranje met zwarte letters, per instelling een regel met een vinkje als die klopt,
  anders een kruisje en hoe je het oplost, en onderaan de eindmelding. De control weet niets van MIDI:
  de host geeft de regels met SetChecks en reageert op OnCheckClick en OnClose.

  Teksten: '|' is een regeleinde; een te lange regel wordt op een spatie afgebroken. Onder Detail
  passen een regel, onder Fix twee.

  Maten zijn die van de recorder, in logische eenheden (1 = 1 pixel bij 96 DPI). Onder Lazarus schaalt de
  control zelf mee met het scherm; PreferredWidth en PreferredHeight geven de maat in de eenheden van
  SetBounds. }

interface

uses
{$IFDEF FPC}
  Classes, SysUtils, Types, Math, Controls, Graphics, Forms, LCLType, BGRABitmap, BGRABitmapTypes;
{$ELSE}
  System.Classes, System.SysUtils, System.Types, System.UITypes, System.Math, FMX.Types, FMX.Controls,
  FMX.Graphics;
{$ENDIF}

type
  { Een regel: de instelling, wat er nu staat, hoe je het oplost (alleen getoond als Ok False is), of het
    klopt en of een klik op de regel iets doet. }
  TMidiCheck = record
    Caption: string;
    Detail: string;
    Fix: string;
    Ok: Boolean;
    Clickable: Boolean;
  end;
  TMidiChecks = array of TMidiCheck;

  TMidiCheckClickEvent = procedure(Sender: TObject; AIndex: Integer) of object;

  TRolandMidiView = class({$IFDEF FPC}TCustomControl{$ELSE}TControl{$ENDIF})
  private
    FChecks: TMidiChecks;
    FTitle: string;
    FOkText: string;
    FNotOkText: string;
    FBottomMargin: Integer;
    FOpenBottom: Boolean;
    FFixedScale: Single;
    FOnCheckClick: TMidiCheckClickEvent;
    FOnClose: TNotifyEvent;
{$IFDEF FPC}
    FBmp: TBGRABitmap;
{$ENDIF}
    function UiScale: Single;
    function LogicalWidth: Single;
    function LogicalHeight: Single;
    function CheckRect(AIndex: Integer): TRectF;
    function CloseRect: TRectF;
    function GetAllOk: Boolean;
    procedure SetTitle(const AValue: string);
    procedure SetBottomMargin(AValue: Integer);
    procedure Refresh_;
    procedure Click_(AX, AY: Single);
    procedure FillBox(const ARect: TRectF; AColor: Cardinal; ARadius: Single);
    procedure StrokeBox(const ARect: TRectF; AColor: Cardinal; AThickness, ARadius: Single);
    procedure Line_(AX1, AY1, AX2, AY2: Single; AColor: Cardinal; AThickness: Single);
    procedure Ellipse_(ACx, ACy, ARadius: Single; AColor: Cardinal; AFill: Boolean);
    procedure Label_(const ARect: TRectF; const AText: string; ASize: Single; ABold, ACentered: Boolean);
    function TextW(const AText: string; ASize: Single): Single;
    procedure Lines(const AText: string; ALeft, ATop, ARight, APitch, ASize: Single; AMaxLines: Integer);
    procedure PaintAll;
  protected
    procedure Paint; override;
{$IFDEF FPC}
    procedure MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
    procedure EraseBackground(DC: HDC); override;
{$ELSE}
    procedure MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Single); override;
{$ENDIF}
  public
    constructor Create(AOwner: TComponent); override;
{$IFDEF FPC}
    destructor Destroy; override;
{$ENDIF}
    { Zet de regels; tekent alleen opnieuw als er iets veranderd is. }
    procedure SetChecks(const AChecks: TMidiChecks);
    { De breedte en de hoogte (bij ACount regels) waarvoor de control getekend is. }
    function PreferredWidth: Integer;
    function PreferredHeight(ACount: Integer): Integer;
    { True als er regels zijn en ze allemaal kloppen. }
    property AllOk: Boolean read GetAllOk;
    property Title: string read FTitle write SetTitle;
    { De eindmelding als alles klopt, en als dat niet zo is. }
    property OkText: string read FOkText write FOkText;
    property NotOkText: string read FNotOkText write FNotOkText;
    { Ruimte (logische eenheden) die onderaan vrij blijft, bijvoorbeeld voor tabbladen van de host. }
    property BottomMargin: Integer read FBottomMargin write SetBottomMargin;
    { Geen onderrand, voor een host die de control in een eigen omrand paneel zet. }
    property OpenBottom: Boolean read FOpenBottom write FOpenBottom;
    { Pixels per logische eenheid van de host (alleen Lazarus); 0 = die van het scherm. }
    property FixedScale: Single read FFixedScale write FFixedScale;
    property OnCheckClick: TMidiCheckClickEvent read FOnCheckClick write FOnCheckClick;
    { Klik op de X rechtsboven. }
    property OnClose: TNotifyEvent read FOnClose write FOnClose;
  end;

implementation

const
  { De kleuren van de recorder (uTheme: clWarn en clWarnDark), als $AARRGGBB. }
  cWarn: Cardinal = $FFFF9800;
  cWarnDark: Cardinal = $FFD97F00;
  cInk: Cardinal = $FF000000;
  cBad: Cardinal = $FFE00000;

  cWidth = 370;
  cHeaderH = 28;
  cCheckH = 62;
  cFootH = 32;

{$IFDEF MSWINDOWS}
  cFontName = 'Consolas';
{$ELSE}
  cFontName = 'Menlo';
{$ENDIF}

{$IFDEF FPC}
function ToBGRA(AColor: Cardinal): TBGRAPixel;
begin
  Result := BGRA((AColor shr 16) and $FF, (AColor shr 8) and $FF, AColor and $FF, AColor shr 24);
end;
{$ENDIF}

constructor TRolandMidiView.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FTitle := 'MIDI SETUP';
  FOkText := 'ALL SETTINGS OK - YOU CAN CLOSE THIS SCREEN';
  FNotOkText := 'THE DEVICE CANNOT BE CONTROLLED YET';
  Cursor := crHandPoint;
{$IFNDEF FPC}
  HitTest := True;
{$ENDIF}
end;

{$IFDEF FPC}
destructor TRolandMidiView.Destroy;
begin
  FBmp.Free;
  inherited Destroy;
end;

procedure TRolandMidiView.EraseBackground(DC: HDC);
begin
  // niets: Paint vult de hele control
end;
{$ENDIF}

function TRolandMidiView.UiScale: Single;
begin
{$IFDEF FPC}
  if FFixedScale > 0 then Exit(FFixedScale);
  if Screen.PixelsPerInch > 96 then Result := Screen.PixelsPerInch / 96 else Result := 1;
{$ELSE}
  Result := 1;      // FireMonkey rekent zelf al in logische eenheden
{$ENDIF}
end;

function TRolandMidiView.LogicalWidth: Single;
begin
  Result := Width / UiScale;
end;

function TRolandMidiView.LogicalHeight: Single;
begin
  Result := Height / UiScale;
end;

function TRolandMidiView.PreferredWidth: Integer;
begin
  Result := Round(cWidth * UiScale);
end;

function TRolandMidiView.PreferredHeight(ACount: Integer): Integer;
begin
  Result := Round((cHeaderH + 6 + ACount * cCheckH + cFootH + FBottomMargin) * UiScale);
end;

function TRolandMidiView.CheckRect(AIndex: Integer): TRectF;
begin
  Result := RectF(6, cHeaderH + 6 + AIndex * cCheckH, LogicalWidth - 6, cHeaderH + 6 + (AIndex + 1) * cCheckH - 4);
end;

function TRolandMidiView.CloseRect: TRectF;
begin
  Result := RectF(LogicalWidth - 32, 3, LogicalWidth - 6, cHeaderH - 3);
end;

function TRolandMidiView.GetAllOk: Boolean;
var
  i: Integer;
begin
  Result := Length(FChecks) > 0;
  for i := 0 to High(FChecks) do
    if not FChecks[i].Ok then
      Result := False;
end;

procedure TRolandMidiView.Refresh_;
begin
{$IFDEF FPC}
  Invalidate;
{$ELSE}
  Repaint;
{$ENDIF}
end;

procedure TRolandMidiView.SetTitle(const AValue: string);
begin
  FTitle := AValue;
  Refresh_;
end;

procedure TRolandMidiView.SetBottomMargin(AValue: Integer);
begin
  FBottomMargin := AValue;
  Refresh_;
end;

procedure TRolandMidiView.SetChecks(const AChecks: TMidiChecks);
var
  i: Integer;
  lSame: Boolean;
begin
  lSame := Length(AChecks) = Length(FChecks);
  if lSame then
    for i := 0 to High(AChecks) do
      if (AChecks[i].Caption <> FChecks[i].Caption) or (AChecks[i].Detail <> FChecks[i].Detail)
        or (AChecks[i].Fix <> FChecks[i].Fix) or (AChecks[i].Ok <> FChecks[i].Ok)
        or (AChecks[i].Clickable <> FChecks[i].Clickable) then
        lSame := False;
  if lSame then Exit;
  SetLength(FChecks, Length(AChecks));
  for i := 0 to High(AChecks) do
    FChecks[i] := AChecks[i];
  Refresh_;
end;

procedure TRolandMidiView.Click_(AX, AY: Single);
var
  i: Integer;
begin
  if CloseRect.Contains(PointF(AX, AY)) then
  begin
    if Assigned(FOnClose) then FOnClose(Self);
    Exit;
  end;
  for i := 0 to High(FChecks) do
    if FChecks[i].Clickable and CheckRect(i).Contains(PointF(AX, AY)) then
    begin
      if Assigned(FOnCheckClick) then FOnCheckClick(Self, i);
      Exit;
    end;
end;

{$IFDEF FPC}
procedure TRolandMidiView.MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  inherited MouseDown(Button, Shift, X, Y);
  if Button = mbLeft then Click_(X / UiScale, Y / UiScale);
end;
{$ELSE}
procedure TRolandMidiView.MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Single);
begin
  inherited;
  if Button = TMouseButton.mbLeft then Click_(X, Y);
end;
{$ENDIF}

{ ---- tekenen: de enige plek waar Lazarus en FireMonkey verschillen ---- }

procedure TRolandMidiView.FillBox(const ARect: TRectF; AColor: Cardinal; ARadius: Single);
{$IFDEF FPC}
var
  s: Single;
begin
  s := UiScale;
  FBmp.FillRoundRectAntialias(ARect.Left * s, ARect.Top * s, ARect.Right * s, ARect.Bottom * s,
    ARadius * s, ARadius * s, ToBGRA(AColor));
end;
{$ELSE}
begin
  Canvas.Fill.Kind := TBrushKind.Solid;
  Canvas.Fill.Color := AColor;
  Canvas.FillRect(ARect, ARadius, ARadius, AllCorners, 1);
end;
{$ENDIF}

procedure TRolandMidiView.StrokeBox(const ARect: TRectF; AColor: Cardinal; AThickness, ARadius: Single);
{$IFDEF FPC}
var
  s: Single;
begin
  s := UiScale;
  FBmp.RoundRectAntialias(ARect.Left * s, ARect.Top * s, ARect.Right * s, ARect.Bottom * s,
    ARadius * s, ARadius * s, ToBGRA(AColor), AThickness * s);
end;
{$ELSE}
begin
  Canvas.Stroke.Kind := TBrushKind.Solid;
  Canvas.Stroke.Color := AColor;
  Canvas.Stroke.Thickness := AThickness;
  Canvas.DrawRect(ARect, ARadius, ARadius, AllCorners, 1);
end;
{$ENDIF}

procedure TRolandMidiView.Line_(AX1, AY1, AX2, AY2: Single; AColor: Cardinal; AThickness: Single);
{$IFDEF FPC}
var
  s: Single;
begin
  s := UiScale;
  FBmp.DrawLineAntialias(AX1 * s, AY1 * s, AX2 * s, AY2 * s, ToBGRA(AColor), AThickness * s);
end;
{$ELSE}
begin
  Canvas.Stroke.Kind := TBrushKind.Solid;
  Canvas.Stroke.Color := AColor;
  Canvas.Stroke.Thickness := AThickness;
  Canvas.DrawLine(PointF(AX1, AY1), PointF(AX2, AY2), 1);
end;
{$ENDIF}

procedure TRolandMidiView.Ellipse_(ACx, ACy, ARadius: Single; AColor: Cardinal; AFill: Boolean);
{$IFDEF FPC}
var
  s: Single;
begin
  s := UiScale;
  if AFill then
    FBmp.FillEllipseAntialias(ACx * s, ACy * s, ARadius * s, ARadius * s, ToBGRA(AColor))
  else
    FBmp.EllipseAntialias(ACx * s, ACy * s, ARadius * s, ARadius * s, ToBGRA(AColor), 1.2 * s);
end;
{$ELSE}
var
  lRect: TRectF;
begin
  lRect := RectF(ACx - ARadius, ACy - ARadius, ACx + ARadius, ACy + ARadius);
  if AFill then
  begin
    Canvas.Fill.Kind := TBrushKind.Solid;
    Canvas.Fill.Color := AColor;
    Canvas.FillEllipse(lRect, 1);
  end
  else
  begin
    Canvas.Stroke.Kind := TBrushKind.Solid;
    Canvas.Stroke.Color := AColor;
    Canvas.Stroke.Thickness := 1.2;
    Canvas.DrawEllipse(lRect, 1);
  end;
end;
{$ENDIF}

{ Zwarte tekst, verticaal gecentreerd in ARect; ASize in punten, zoals in de recorder. }
procedure TRolandMidiView.Label_(const ARect: TRectF; const AText: string; ASize: Single;
  ABold, ACentered: Boolean);
{$IFDEF FPC}
var
  s: Single;
  lStyle: TTextStyle;
  lRect: TRect;
begin
  if AText = '' then Exit;
  s := UiScale;
  FBmp.FontName := cFontName;
  FBmp.FontHeight := -Round(ASize * 96 / 72 * s);
  FBmp.FontQuality := fqFineAntialiasing;
  if ABold then FBmp.FontStyle := [fsBold] else FBmp.FontStyle := [];
  lRect := Rect(Round(ARect.Left * s), Round(ARect.Top * s), Round(ARect.Right * s), Round(ARect.Bottom * s));
  lStyle := Default(TTextStyle);
  if ACentered then lStyle.Alignment := taCenter else lStyle.Alignment := taLeftJustify;
  lStyle.Layout := tlCenter;
  lStyle.SingleLine := True;
  lStyle.Clipping := True;
  FBmp.TextRect(lRect, lRect.Left, lRect.Top, AText, lStyle, ToBGRA(cInk));
end;
{$ELSE}
var
  lAlign: TTextAlign;
begin
  if AText = '' then Exit;
  Canvas.Font.Family := cFontName;
  Canvas.Font.Size := ASize;
  if ABold then Canvas.Font.Style := [TFontStyle.fsBold] else Canvas.Font.Style := [];
  Canvas.Fill.Kind := TBrushKind.Solid;
  Canvas.Fill.Color := cInk;
  if ACentered then lAlign := TTextAlign.Center else lAlign := TTextAlign.Leading;
  Canvas.FillText(ARect, AText, False, 1, [], lAlign, TTextAlign.Center);
end;
{$ENDIF}

{ De breedte van een tekst in logische eenheden. }
function TRolandMidiView.TextW(const AText: string; ASize: Single): Single;
begin
{$IFDEF FPC}
  FBmp.FontName := cFontName;
  FBmp.FontHeight := -Round(ASize * 96 / 72 * UiScale);
  FBmp.FontStyle := [];
  Result := FBmp.TextSize(AText).cx / UiScale;
{$ELSE}
  Canvas.Font.Family := cFontName;
  Canvas.Font.Size := ASize;
  Canvas.Font.Style := [];
  Result := Canvas.TextWidth(AText);
{$ENDIF}
end;

{ Meer regels onder elkaar: splitst op '|' en breekt een te lange regel op een spatie af. }
procedure TRolandMidiView.Lines(const AText: string; ALeft, ATop, ARight, APitch, ASize: Single;
  AMaxLines: Integer);
var
  lRest, lPart, lLine: string;
  lPos, lCount: Integer;
  lY: Single;
begin
  lRest := AText;
  lY := ATop;
  lCount := 0;
  while (lRest <> '') and (lCount < AMaxLines) do
  begin
    lPos := Pos('|', lRest);
    if lPos = 0 then lPos := Length(lRest) + 1;
    lPart := Copy(lRest, 1, lPos - 1);
    Delete(lRest, 1, lPos);
    repeat
      lPos := Length(lPart);
      // te breed: terug tot de vorige spatie tot het past
      while (lPos > 1) and (TextW(Copy(lPart, 1, lPos), ASize) > ARight - ALeft) do
      begin
        repeat Dec(lPos) until (lPos <= 1) or (lPart[lPos + 1] = ' ');
      end;
      lLine := Copy(lPart, 1, lPos);
      lPart := TrimLeft(Copy(lPart, lPos + 1, MaxInt));
      Label_(RectF(ALeft, lY, ARight, lY + APitch + 1), lLine, ASize, False, False);
      lY := lY + APitch;
      Inc(lCount);
    until (lPart = '') or (lCount >= AMaxLines);
  end;
end;

procedure TRolandMidiView.PaintAll;
var
  i: Integer;
  lRect, lBox: TRectF;
  lW, lH, lAngle, lX, lY: Single;
begin
  lW := LogicalWidth;
  lH := LogicalHeight;
  FillBox(RectF(0, 0, lW, lH), cWarn, 4);
  if FOpenBottom then
    StrokeBox(RectF(0.75, 0.75, lW - 0.75, lH + 8), cInk, 1.5, 4)
  else
    StrokeBox(RectF(0.75, 0.75, lW - 0.75, lH - 0.75), cInk, 1.5, 4);
  // het MIDI-symbool: een DIN-connector met vijf stipjes
  Ellipse_(20, cHeaderH / 2, 9, cInk, False);
  for i := 0 to 4 do
  begin
    lAngle := Pi * i / 4;
    lX := 20 + Cos(lAngle) * 9 * 0.55;
    lY := cHeaderH / 2 - Sin(lAngle) * 9 * 0.55 + 9 * 0.2;
    Ellipse_(lX, lY, 1, cInk, True);
  end;
  Label_(RectF(36, 4, lW - 40, cHeaderH - 2), FTitle, 12, True, False);
  FillBox(CloseRect, cWarnDark, 2);
  Label_(CloseRect, 'X', 11, True, True);

  for i := 0 to High(FChecks) do
  begin
    lRect := CheckRect(i);
    StrokeBox(lRect, cInk, 1, 3);
    Label_(RectF(lRect.Left + 10, lRect.Top + 4, lRect.Right - 44, lRect.Top + 22), FChecks[i].Caption, 12, True, False);
    // een regel die klopt heeft geen uitleg: dan is er plaats voor twee detailregels
    Lines(FChecks[i].Detail, lRect.Left + 10, lRect.Top + 20, lRect.Right - 44, 13, 10, 1 + Ord(FChecks[i].Ok));
    if not FChecks[i].Ok then
      Lines(FChecks[i].Fix, lRect.Left + 10, lRect.Top + 34, lRect.Right - 8, 12, 9, 2);
    // vinkje of kruisje in een vierkantje rechts
    lBox := RectF(lRect.Right - 36, lRect.Top + 6, lRect.Right - 8, lRect.Top + 34);
    StrokeBox(lBox, cInk, 2, 3);
    if FChecks[i].Ok then
    begin
      Line_(lBox.Left + 5, lBox.Top + 13, lBox.Left + 10, lBox.Top + 19, cInk, 3);
      Line_(lBox.Left + 10, lBox.Top + 19, lBox.Left + 20, lBox.Top + 6, cInk, 3);
    end
    else
    begin
      Line_(lBox.Left + 6, lBox.Top + 6, lBox.Right - 6, lBox.Bottom - 6, cBad, 3.5);
      Line_(lBox.Right - 6, lBox.Top + 6, lBox.Left + 6, lBox.Bottom - 6, cBad, 3.5);
    end;
  end;

  lY := lH - FBottomMargin - 26;
  if GetAllOk then
    Label_(RectF(10, lY, lW - 10, lY + 20), FOkText, 11, True, True)
  else
    Label_(RectF(10, lY, lW - 10, lY + 20), FNotOkText, 11, True, True);
end;

procedure TRolandMidiView.Paint;
begin
{$IFDEF FPC}
  if (Width <= 0) or (Height <= 0) then Exit;
  if FBmp = nil then FBmp := TBGRABitmap.Create;
  if (FBmp.Width <> Width) or (FBmp.Height <> Height) then FBmp.SetSize(Width, Height);
  FBmp.Fill(ToBGRA(cWarn));
  PaintAll;
  FBmp.Draw(Canvas, 0, 0, True);
{$ELSE}
  PaintAll;
{$ENDIF}
end;

end.
