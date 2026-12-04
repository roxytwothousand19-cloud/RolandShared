unit uVsrChoice;

{$mode objfpc}{$H+}

{ Een keuzebesturing in de stijl van de recorder (de keuzeknoppen voor V-track en input): een donker vak
  met het gekozen item, met pijltjes links en rechts. Een klik op het vak opent een lijst direct onder de
  knop, zwart met het gouden huidige item en een blauwe markering onder de muis. Een lange lijst staat in
  kolommen (MaxRows), zodat alles in beeld is zonder scrollen. De pijltjes, het muiswiel en de pijl-
  toetsen kiezen het vorige of volgende item (rondlopend, of niet: Wrap).

  OnChange komt alleen bij een keuze van de gebruiker, niet als de code ItemIndex zet. Elk item kan een
  getal (Tag) meekrijgen. Een item kan een kopje zijn (AddHeader): niet te kiezen. }

interface

uses
  Classes, SysUtils, Math, Types, Controls, Forms, Graphics, LCLType, LCLIntf, BGRABitmap, BGRABitmapTypes,
  uVsrTheme, uVsrControl;

type
  TVsrChoice = class;

  { De lijst zelf: een venster zonder rand dat zichzelf sluit zodra het de aandacht verliest. }
  TVsrChoiceList = class(TForm)
  private
    FOwnerBox: TVsrChoice;
    FHot: Integer;
    FCols, FRows: Integer;
    FItemW, FItemH: Integer;
    function ItemAt(X, Y: Integer): Integer;
    function ItemRect(AIndex: Integer): TRect;
    procedure DoDeactivate(Sender: TObject);
  protected
    procedure Paint; override;
    procedure MouseMove(Shift: TShiftState; X, Y: Integer); override;
    procedure MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
    procedure KeyDown(var Key: Word; Shift: TShiftState); override;
  public
    constructor CreateFor(ABox: TVsrChoice);
  end;

  TVsrChoice = class(TVsrControl)
  private
    FItems: TStringList;
    FShort: TStringList;                // een korte tekst voor in het vak (de lijst toont de hele tekst)
    FHeaders: array of Boolean;
    FItemIndex: Integer;
    FText: string;
    FWrap: Boolean;
    FMaxRows: Integer;
    FPartHot: Integer;                  // 0 niets, 1 links, 2 rechts, 3 vak
    FFontSize: Integer;
    FList: TVsrChoiceList;
    FOnChange: TNotifyEvent;
    procedure SetItemIndex(AValue: Integer);
    procedure SetText(const AValue: string);
    function GetTag(AIndex: Integer): PtrInt;
    function ArrowW: Integer;
    function PartAt(X: Integer): Integer;
    procedure UserSelect(AIndex: Integer);
    procedure OpenList;
    procedure ListClosed;
    function GetCount: Integer;
    function BoxText: string;
  protected
    procedure Paint; override;
    procedure MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
    procedure MouseMove(Shift: TShiftState; X, Y: Integer); override;
    procedure MouseLeave; override;
    function DoMouseWheel(Shift: TShiftState; WheelDelta: Integer; MousePos: TPoint): Boolean; override;
    procedure KeyDown(var Key: Word; Shift: TShiftState); override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    procedure Clear;
    procedure AddItem(const AText: string; ATag: PtrInt = 0);
    procedure AddHeader(const AText: string);
    function IsHeader(AIndex: Integer): Boolean;
    function IndexOfTag(ATag: PtrInt): Integer;
    { Kies het item met deze Tag zonder OnChange (een waarde van het apparaat); onbekend: de Tag als tekst. }
    procedure SelectTagSilent(ATag: PtrInt);
    { Een kortere tekst voor in het vak van item AIndex, voor een smalle box (de lijst blijft de lange tekst tonen). }
    procedure SetShortText(AIndex: Integer; const AText: string);
    procedure Step(ADirection: Integer);
    function ValueText: string; override;
    property Items: TStringList read FItems;
    property Count: Integer read GetCount;
    property Tags[AIndex: Integer]: PtrInt read GetTag;
    property ItemIndex: Integer read FItemIndex write SetItemIndex;
    property Text: string read FText write SetText;
    property Wrap: Boolean read FWrap write FWrap;
    property MaxRows: Integer read FMaxRows write FMaxRows;
    property FontSize: Integer read FFontSize write FFontSize;
    property OnChange: TNotifyEvent read FOnChange write FOnChange;
    property TabStop default True;
  end;

implementation

const
  cItemH = 20;

{ ---- de lijst ---- }

constructor TVsrChoiceList.CreateFor(ABox: TVsrChoice);
var
  i, lMaxW: Integer;
  lCount: Integer;
begin
  inherited CreateNew(nil);
  FOwnerBox := ABox;
  FHot := -1;
  BorderStyle := bsNone;
  FormStyle := fsStayOnTop;
  ShowInTaskBar := stNever;
  KeyPreview := True;
  Color := clVsrListBg;
  OnDeactivate := @DoDeactivate;
  Canvas.Font.Name := VSR_FONT;
  Canvas.Font.Height := -ABox.FontSize;
  lCount := ABox.Items.Count;
  lMaxW := ABox.Width;
  for i := 0 to lCount - 1 do
    lMaxW := Max(lMaxW, Canvas.TextWidth(ABox.Items[i]) + 30);
  FItemW := lMaxW;
  FItemH := cItemH;
  FRows := Min(lCount, Max(1, ABox.MaxRows));
  FCols := (lCount + FRows - 1) div FRows;
  ClientWidth := FItemW * FCols + 2;
  ClientHeight := FItemH * FRows + 2;
end;

function TVsrChoiceList.ItemRect(AIndex: Integer): TRect;
var
  lCol, lRow: Integer;
begin
  lCol := AIndex div FRows;
  lRow := AIndex mod FRows;
  Result := Rect(1 + lCol * FItemW, 1 + lRow * FItemH, 1 + (lCol + 1) * FItemW, 1 + (lRow + 1) * FItemH);
end;

function TVsrChoiceList.ItemAt(X, Y: Integer): Integer;
var
  lCol, lRow: Integer;
begin
  Result := -1;
  if (X < 1) or (Y < 1) then Exit;
  lCol := (X - 1) div FItemW;
  lRow := (Y - 1) div FItemH;
  if (lCol >= FCols) or (lRow >= FRows) then Exit;
  Result := lCol * FRows + lRow;
  if Result >= FOwnerBox.Items.Count then Result := -1;
end;

procedure TVsrChoiceList.Paint;
var
  i: Integer;
  lR: TRect;
  lStyle: TTextStyle;
  lColor: TColor;
begin
  Canvas.Brush.Color := clVsrListBg;
  Canvas.FillRect(0, 0, Width, Height);
  Canvas.Font.Name := VSR_FONT;
  Canvas.Font.Height := -FOwnerBox.FontSize;
  lStyle := Canvas.TextStyle;
  lStyle.Layout := tlCenter;
  lStyle.Opaque := False;
  lStyle.Clipping := True;
  for i := 0 to FOwnerBox.Items.Count - 1 do
  begin
    lR := ItemRect(i);
    if FOwnerBox.IsHeader(i) then
    begin
      Canvas.Brush.Color := clVsrLane;
      Canvas.FillRect(lR);
      lColor := clVsrTextDim;
    end
    else
    begin
      if i = FHot then
      begin
        Canvas.Brush.Color := clVsrBtnFill;
        Canvas.FillRect(lR);
      end;
      if i = FOwnerBox.ItemIndex then lColor := clVsrGold else lColor := TColor($DDDDDD);
    end;
    Canvas.Font.Color := lColor;
    Canvas.Brush.Style := bsClear;
    InflateRect(lR, -8, 0);
    if i = FOwnerBox.ItemIndex then
      Canvas.TextRect(lR, lR.Left, lR.Top, '> ' + FOwnerBox.Items[i], lStyle)
    else
      Canvas.TextRect(lR, lR.Left, lR.Top, '  ' + FOwnerBox.Items[i], lStyle);
    Canvas.Brush.Style := bsSolid;
  end;
  Canvas.Pen.Color := clVsrAccent;
  Canvas.Brush.Style := bsClear;
  Canvas.Rectangle(0, 0, Width, Height);
end;

procedure TVsrChoiceList.MouseMove(Shift: TShiftState; X, Y: Integer);
var
  lHot: Integer;
begin
  inherited MouseMove(Shift, X, Y);
  lHot := ItemAt(X, Y);
  if (lHot >= 0) and FOwnerBox.IsHeader(lHot) then lHot := -1;
  if lHot <> FHot then
  begin
    FHot := lHot;
    Invalidate;
  end;
end;

procedure TVsrChoiceList.MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
var
  lItem: Integer;
begin
  inherited MouseUp(Button, Shift, X, Y);
  lItem := ItemAt(X, Y);
  if (lItem >= 0) and not FOwnerBox.IsHeader(lItem) and (Button = mbLeft) then
    FOwnerBox.UserSelect(lItem);
  Close;
end;

procedure TVsrChoiceList.KeyDown(var Key: Word; Shift: TShiftState);
begin
  inherited KeyDown(Key, Shift);
  if Key = VK_ESCAPE then
  begin
    Key := 0;
    Close;
  end;
end;

procedure TVsrChoiceList.DoDeactivate(Sender: TObject);
begin
  Close;
end;

{ ---- de keuzebox ---- }

constructor TVsrChoice.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FItems := TStringList.Create;
  FShort := TStringList.Create;
  FItemIndex := -1;
  FWrap := True;
  FMaxRows := 14;
  FFontSize := 11;
  TabStop := True;
  Width := 90;
  Height := 20;
  Cursor := crHandPoint;
end;

destructor TVsrChoice.Destroy;
begin
  if FList <> nil then
  begin
    FList.FOwnerBox := nil;
    FList.Free;
  end;
  FShort.Free;
  FItems.Free;
  inherited Destroy;
end;

procedure TVsrChoice.Clear;
begin
  FItems.Clear;
  FShort.Clear;
  SetLength(FHeaders, 0);
  FItemIndex := -1;
  Invalidate;
end;

procedure TVsrChoice.AddItem(const AText: string; ATag: PtrInt);
begin
  FItems.AddObject(AText, TObject(ATag));
  SetLength(FHeaders, FItems.Count);
  FHeaders[FItems.Count - 1] := False;
end;

procedure TVsrChoice.AddHeader(const AText: string);
begin
  FItems.AddObject(AText, nil);
  SetLength(FHeaders, FItems.Count);
  FHeaders[FItems.Count - 1] := True;
end;

function TVsrChoice.GetCount: Integer;
begin
  Result := FItems.Count;
end;

function TVsrChoice.IsHeader(AIndex: Integer): Boolean;
begin
  Result := (AIndex >= 0) and (AIndex < Length(FHeaders)) and FHeaders[AIndex];
end;

function TVsrChoice.GetTag(AIndex: Integer): PtrInt;
begin
  Result := PtrInt(FItems.Objects[AIndex]);
end;

function TVsrChoice.IndexOfTag(ATag: PtrInt): Integer;
var
  i: Integer;
begin
  for i := 0 to FItems.Count - 1 do
    if (not IsHeader(i)) and (PtrInt(FItems.Objects[i]) = ATag) then Exit(i);
  Result := -1;
end;

procedure TVsrChoice.SelectTagSilent(ATag: PtrInt);
var
  lI: Integer;
begin
  lI := IndexOfTag(ATag);
  if lI >= 0 then SetItemIndex(lI) else SetText(IntToStr(ATag));
end;

procedure TVsrChoice.SetItemIndex(AValue: Integer);
begin
  if (AValue < -1) or (AValue >= FItems.Count) then AValue := -1;
  if AValue = FItemIndex then Exit;
  FItemIndex := AValue;
  FText := '';
  Invalidate;
end;

procedure TVsrChoice.SetText(const AValue: string);
begin
  FItemIndex := -1;
  FText := AValue;
  Invalidate;
end;

procedure TVsrChoice.SetShortText(AIndex: Integer; const AText: string);
begin
  while FShort.Count <= AIndex do FShort.Add('');
  FShort[AIndex] := AText;
end;

function TVsrChoice.ValueText: string;
begin
  if (FItemIndex >= 0) and (FItemIndex < FItems.Count) then Result := FItems[FItemIndex] else Result := FText;
end;

function TVsrChoice.BoxText: string;
begin
  if (FItemIndex >= 0) and (FItemIndex < FShort.Count) and (FShort[FItemIndex] <> '') then
    Result := FShort[FItemIndex]
  else
    Result := ValueText;
end;

procedure TVsrChoice.UserSelect(AIndex: Integer);
begin
  if (AIndex < 0) or (AIndex >= FItems.Count) or IsHeader(AIndex) then Exit;
  FItemIndex := AIndex;
  FText := '';
  Invalidate;
  if Assigned(FOnChange) then FOnChange(Self);
end;

procedure TVsrChoice.Step(ADirection: Integer);
var
  lI, lTries: Integer;
begin
  if FItems.Count = 0 then Exit;
  lI := FItemIndex;
  if lI < 0 then
  begin
    if ADirection > 0 then lI := -1 else lI := FItems.Count;
  end;
  for lTries := 1 to FItems.Count do
  begin
    lI := lI + ADirection;
    if lI >= FItems.Count then
    begin
      if not FWrap then Exit;
      lI := 0;
    end
    else if lI < 0 then
    begin
      if not FWrap then Exit;
      lI := FItems.Count - 1;
    end;
    if not IsHeader(lI) then
    begin
      UserSelect(lI);
      Exit;
    end;
  end;
end;

function TVsrChoice.ArrowW: Integer;
begin
  Result := Min(12, Width div 4);
end;

function TVsrChoice.PartAt(X: Integer): Integer;
begin
  if X < ArrowW then Result := 1
  else if X >= Width - ArrowW then Result := 2
  else Result := 3;
end;

procedure TVsrChoice.Paint;
var
  lBmp: TBGRABitmap;
  lAw: Integer;
  lMid: Single;

  procedure Arrow(ALeft, ARight: Single; AHot: Boolean; ADir: Integer);
  var
    lC: TBGRAPixel;
    lX: Single;
  begin
    if AHot then lC := VsrBGRA(clVsrAccent) else lC := VsrBGRA(clVsrTextDim);
    lX := (ALeft + ARight) / 2;
    lBmp.FillPolyAntialias([PointF(lX + ADir * 2.5, lMid - 4), PointF(lX - ADir * 2.5, lMid),
      PointF(lX + ADir * 2.5, lMid + 4)], lC);
  end;

begin
  lBmp := BeginDraw;
  lAw := ArrowW;
  lMid := Height / 2;
  lBmp.FillRoundRectAntialias(0.5, 0.5, Width - 0.5, Height - 0.5, 3, 3, VsrBGRA(clVsrBtnFill));
  lBmp.FillRoundRectAntialias(lAw, 1.5, Width - lAw, Height - 1.5, 2, 2, VsrBGRA(clVsrInk));
  Arrow(0, lAw, FPartHot = 1, 1);
  Arrow(Width - lAw, Width, FPartHot = 2, -1);
  if Focused or Hover then
    lBmp.RoundRectAntialias(0.5, 0.5, Width - 1, Height - 1, 3, 3, VsrBGRA(clVsrAccent), 1);
  EndDraw;
  PaintText(Rect(lAw + 2, 0, Width - lAw - 2, Height), BoxText, clVsrAccent, FFontSize, taCenter);
end;

procedure TVsrChoice.MouseMove(Shift: TShiftState; X, Y: Integer);
var
  lPart: Integer;
begin
  inherited MouseMove(Shift, X, Y);
  lPart := PartAt(X);
  if lPart <> FPartHot then
  begin
    FPartHot := lPart;
    Invalidate;
  end;
end;

procedure TVsrChoice.MouseLeave;
begin
  FPartHot := 0;
  inherited MouseLeave;
end;

procedure TVsrChoice.MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  inherited MouseDown(Button, Shift, X, Y);
  if CanFocus then SetFocus;
  if Button <> mbLeft then Exit;
  case PartAt(X) of
    1: Step(-1);
    2: Step(1);
  else
    OpenList;
  end;
end;

function TVsrChoice.DoMouseWheel(Shift: TShiftState; WheelDelta: Integer; MousePos: TPoint): Boolean;
begin
  if WheelDelta > 0 then Step(-1) else Step(1);
  Result := True;
end;

procedure TVsrChoice.KeyDown(var Key: Word; Shift: TShiftState);
begin
  inherited KeyDown(Key, Shift);
  case Key of
    VK_LEFT, VK_UP: Step(-1);
    VK_RIGHT, VK_DOWN: Step(1);
    VK_RETURN, VK_SPACE: OpenList;
  else
    Exit;
  end;
  Key := 0;
end;

procedure TVsrChoice.OpenList;
var
  lPt: TPoint;
  lMon: TMonitor;
begin
  if FItems.Count = 0 then Exit;
  FreeAndNil(FList);
  FList := TVsrChoiceList.CreateFor(Self);
  lPt := ClientToScreen(Point(0, Height + 1));
  lMon := Screen.MonitorFromPoint(lPt);
  if lPt.X + FList.Width > lMon.WorkareaRect.Right then lPt.X := lMon.WorkareaRect.Right - FList.Width;
  if lPt.Y + FList.Height > lMon.WorkareaRect.Bottom then
    lPt.Y := ClientToScreen(Point(0, 0)).Y - FList.Height - 1;
  FList.Left := Max(lPt.X, lMon.WorkareaRect.Left);
  FList.Top := Max(lPt.Y, lMon.WorkareaRect.Top);
  FList.Position := poDesigned;
  FList.OnClose := nil;
  FList.Show;
end;

procedure TVsrChoice.ListClosed;
begin
  FList := nil;
end;

end.
