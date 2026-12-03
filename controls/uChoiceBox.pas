unit uChoiceBox;

{$mode objfpc}{$H+}

{ TChoiceBox: een keuzebesturing in de stijl van de stappers van de VSR-880 (algoritme en groep in de
  effecteneditor): een knop met een pijl naar links, het gekozen item in een zwart vak en een knop met
  een pijl naar rechts. De pijlen (en het muiswiel en de pijltoetsen) kiezen het vorige of volgende
  item, rondlopend. Een klik op het vak opent een lijst met alle items om uit te kiezen, zwart op wit
  met het item onder de muis wit op zwart; tussenkopjes (AddHeader) staan wit op zwart en zijn niet te
  kiezen. Zo vervangt het een TComboBox, ook voor lange lijsten zoals de instrumenten.

  Een gewone TComboBox-API is er ook: Items, ItemIndex, Text en OnChange. OnChange komt alleen bij een
  keuze van de gebruiker, niet als de code ItemIndex zet. Elk item kan een getal (Tag) meekrijgen,
  zoals de toonwaarde van een instrument. }

interface

uses
  Classes, SysUtils, Types, Controls, Forms, Graphics, StdCtrls, LCLType;

type
  TChoiceBox = class(TCustomControl)
  private
    FItems: TStringList;
    FHeaders: array of Boolean;
    FItemIndex: Integer;
    FText: string;
    FHot: Integer;                         // 0 niets, 1 pijl links, 2 pijl rechts, 3 het vak
    FArrowSize: Integer;
    FOnChange: TNotifyEvent;
    procedure ItemsChanged(Sender: TObject);
    function GetText: string;
    procedure SetText(const AValue: string);
    procedure SetItemIndex(AValue: Integer);
    function GetTag(AIndex: Integer): PtrInt;
    function ArrowWidth: Integer;
    function PartAt(AX: Integer): Integer;
    procedure UserSelect(AIndex: Integer);
    procedure OpenList;
  protected
    procedure Paint; override;
    procedure MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
    procedure MouseMove(Shift: TShiftState; X, Y: Integer); override;
    procedure MouseLeave; override;
    function DoMouseWheel(Shift: TShiftState; WheelDelta: Integer; MousePos: TPoint): Boolean; override;
    procedure KeyDown(var Key: Word; Shift: TShiftState); override;
    procedure DoEnter; override;
    procedure DoExit; override;
    procedure CreateWnd; override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    procedure Clear;
    procedure AddItem(const AText: string; ATag: PtrInt = 0);
    procedure AddHeader(const AText: string);
    function IsHeader(AIndex: Integer): Boolean;
    function IndexOfTag(ATag: PtrInt): Integer;
    { Het vorige (-1) of volgende (+1) item dat geen kopje is, rondlopend, als de gebruiker. }
    procedure Step(ADirection: Integer);
    property Items: TStringList read FItems;
    property Tags[AIndex: Integer]: PtrInt read GetTag;
    { -1: geen item; dan toont het vak Text. Zetten geeft geen OnChange. }
    property ItemIndex: Integer read FItemIndex write SetItemIndex;
    property Text: string read GetText write SetText;
    property OnChange: TNotifyEvent read FOnChange write FOnChange;
    { De breedte van de pijlknoppen; 0 is zo breed als het besturingselement hoog is. Een smalle box
      houdt zo meer ruimte voor de tekst. }
    property ArrowSize: Integer read FArrowSize write FArrowSize;
  published
    property Font;
    property Hint;
    property ShowHint;
    property TabStop default True;
  end;

implementation

const
  cButtonColor = $504848;                  // de pijlknoppen (BGR)
  cButtonHot = $807878;
  cBoxColor = $111111;                     // het zwarte vak

{ ---- de lijst die opent ---- }

type
  TChoiceList = class(TForm)
  private
    FBox: TChoiceBox;
    FList: TListBox;
    FChosen: Integer;
    procedure DrawItem(Control: TWinControl; Index: Integer; ARect: TRect; State: TOwnerDrawState);
    procedure ListMouseMove(Sender: TObject; Shift: TShiftState; X, Y: Integer);
    procedure ListMouseUp(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
    procedure ListKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure Deactivated(Sender: TObject);
    function NextSelectable(AFrom, ADirection: Integer): Integer;
  public
    constructor CreateFor(ABox: TChoiceBox);
    property Chosen: Integer read FChosen;
  end;

constructor TChoiceList.CreateFor(ABox: TChoiceBox);
var
  i, lWidest, lRows, lItemHeight: Integer;
  lBounds: TRect;
  lPoint: TPoint;
  lMonitor: TMonitor;
  lWork: TRect;
  lWidth, lHeight, lLeft, lTop: Integer;
begin
  inherited CreateNew(nil);
  FBox := ABox;
  FChosen := -1;
  BorderStyle := bsNone;
  BorderWidth := 1;
  Color := clBlack;
  ShowInTaskBar := stNever;
  OnDeactivate := @Deactivated;
  Font.Assign(ABox.Font);

  FList := TListBox.Create(Self);
  FList.Parent := Self;
  FList.Align := alClient;
  FList.Style := lbOwnerDrawFixed;
  FList.BorderStyle := bsNone;
  FList.Font.Assign(ABox.Font);
  FList.Items.Assign(ABox.Items);
  lItemHeight := FList.Canvas.TextHeight('Ag') + 6;
  FList.ItemHeight := lItemHeight;
  FList.OnDrawItem := @DrawItem;
  FList.OnMouseMove := @ListMouseMove;
  FList.OnMouseUp := @ListMouseUp;
  FList.OnKeyDown := @ListKeyDown;

  lWidest := ABox.Width;
  FList.Canvas.Font.Style := [fsBold];
  for i := 0 to ABox.Items.Count - 1 do
    if FList.Canvas.TextWidth(ABox.Items[i]) + 30 > lWidest then
      lWidest := FList.Canvas.TextWidth(ABox.Items[i]) + 30;

  lRows := ABox.Items.Count;
  if lRows > 18 then lRows := 18;
  if lRows < 1 then lRows := 1;
  lWidth := lWidest + 2;
  lHeight := lRows * lItemHeight + 2;
  lPoint := ABox.ClientToScreen(Point(0, ABox.Height));
  lMonitor := Screen.MonitorFromPoint(lPoint);
  if lMonitor <> nil then lWork := lMonitor.WorkareaRect
  else lWork := Rect(0, 0, Screen.Width, Screen.Height);
  lLeft := lPoint.X;
  lTop := lPoint.Y;
  if lLeft + lWidth > lWork.Right then lLeft := lWork.Right - lWidth;
  if lLeft < lWork.Left then lLeft := lWork.Left;
  if lTop + lHeight > lWork.Bottom then
  begin
    // geen plek onder het vak: boven het vak, of zo hoog als het kan
    lBounds := Rect(0, 0, 0, 0);
    lTop := ABox.ClientToScreen(Point(0, 0)).Y - lHeight;
    if lTop < lWork.Top then
    begin
      lTop := lWork.Top;
      lHeight := lWork.Bottom - lWork.Top;
    end;
  end;
  Position := poDesigned;
  SetBounds(lLeft, lTop, lWidth, lHeight);
  if ABox.ItemIndex >= 0 then
    FList.ItemIndex := ABox.ItemIndex;
end;

function TChoiceList.NextSelectable(AFrom, ADirection: Integer): Integer;
var
  i: Integer;
begin
  Result := -1;
  i := AFrom + ADirection;
  while (i >= 0) and (i < FBox.Items.Count) do
  begin
    if not FBox.IsHeader(i) then Exit(i);
    Inc(i, ADirection);
  end;
end;

procedure TChoiceList.DrawItem(Control: TWinControl; Index: Integer; ARect: TRect;
  State: TOwnerDrawState);
var
  lBack, lFore: TColor;
  lStyle: TFontStyles;
begin
  if FBox.IsHeader(Index) then
  begin
    lBack := clBlack;
    lFore := clWhite;
    lStyle := [fsBold];
  end
  else if Index = FList.ItemIndex then
  begin
    lBack := clBlack;                        // het item onder de muis: wit op zwart
    lFore := clWhite;
    lStyle := [];
  end
  else
  begin
    lBack := clWhite;                        // de rest: zwart op wit
    lFore := clBlack;
    lStyle := [];
  end;
  if (Index = FBox.ItemIndex) and not FBox.IsHeader(Index) then
    lStyle := [fsBold];                      // wat nu gekozen is, is vet
  with FList.Canvas do
  begin
    Brush.Color := lBack;
    FillRect(ARect);
    Font.Color := lFore;
    Font.Style := lStyle;
    Brush.Style := bsClear;
    TextOut(ARect.Left + 8, ARect.Top + (ARect.Bottom - ARect.Top - TextHeight('Ag')) div 2,
      FBox.Items[Index]);
    Brush.Style := bsSolid;
  end;
end;

procedure TChoiceList.ListMouseMove(Sender: TObject; Shift: TShiftState; X, Y: Integer);
var
  i: Integer;
begin
  i := FList.ItemAtPos(Point(X, Y), True);
  if (i >= 0) and not FBox.IsHeader(i) and (i <> FList.ItemIndex) then
    FList.ItemIndex := i;
end;

procedure TChoiceList.ListMouseUp(Sender: TObject; Button: TMouseButton; Shift: TShiftState;
  X, Y: Integer);
var
  i: Integer;
begin
  if Button <> mbLeft then Exit;
  i := FList.ItemAtPos(Point(X, Y), True);
  if (i >= 0) and not FBox.IsHeader(i) then
  begin
    FChosen := i;
    ModalResult := mrOK;
  end;
end;

procedure TChoiceList.ListKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
var
  i: Integer;
begin
  case Key of
    VK_ESCAPE:
      begin
        ModalResult := mrCancel;
        Key := 0;
      end;
    VK_RETURN:
      begin
        if (FList.ItemIndex >= 0) and not FBox.IsHeader(FList.ItemIndex) then
        begin
          FChosen := FList.ItemIndex;
          ModalResult := mrOK;
        end;
        Key := 0;
      end;
    VK_UP, VK_DOWN:
      begin
        if Key = VK_UP then i := NextSelectable(FList.ItemIndex, -1)
        else i := NextSelectable(FList.ItemIndex, 1);
        if i >= 0 then FList.ItemIndex := i;
        Key := 0;
      end;
  end;
end;

procedure TChoiceList.Deactivated(Sender: TObject);
begin
  if ModalResult = mrNone then
    ModalResult := mrCancel;                 // een klik ernaast sluit de lijst
end;

{ ---- het besturingselement ---- }

constructor TChoiceBox.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FItems := TStringList.Create;
  FItems.OnChange := @ItemsChanged;
  FItemIndex := -1;
  TabStop := True;
  Width := 150;
  Height := 24;
  Font.Color := clWhite;
  ControlStyle := ControlStyle + [csOpaque];
end;

destructor TChoiceBox.Destroy;
begin
  FItems.Free;
  inherited Destroy;
end;

procedure TChoiceBox.CreateWnd;
begin
  inherited CreateWnd;
  Invalidate;
end;

procedure TChoiceBox.ItemsChanged(Sender: TObject);
begin
  if FItems.Count = 0 then
  begin
    SetLength(FHeaders, 0);
    FItemIndex := -1;
  end
  else if FItemIndex >= FItems.Count then
    FItemIndex := -1;
  Invalidate;
end;

procedure TChoiceBox.Clear;
begin
  FItems.Clear;
end;

procedure TChoiceBox.AddItem(const AText: string; ATag: PtrInt);
begin
  FItems.AddObject(AText, TObject(ATag));
end;

procedure TChoiceBox.AddHeader(const AText: string);
var
  lIndex: Integer;
begin
  lIndex := FItems.AddObject(AText, TObject(PtrInt(0)));
  if Length(FHeaders) <= lIndex then
    SetLength(FHeaders, lIndex + 1);
  FHeaders[lIndex] := True;
end;

function TChoiceBox.IsHeader(AIndex: Integer): Boolean;
begin
  Result := (AIndex >= 0) and (AIndex < Length(FHeaders)) and FHeaders[AIndex];
end;

function TChoiceBox.GetTag(AIndex: Integer): PtrInt;
begin
  Result := PtrInt(FItems.Objects[AIndex]);
end;

function TChoiceBox.IndexOfTag(ATag: PtrInt): Integer;
var
  i: Integer;
begin
  for i := 0 to FItems.Count - 1 do
    if not IsHeader(i) and (PtrInt(FItems.Objects[i]) = ATag) then Exit(i);
  Result := -1;
end;

function TChoiceBox.GetText: string;
begin
  if (FItemIndex >= 0) and (FItemIndex < FItems.Count) then
    Result := FItems[FItemIndex]
  else
    Result := FText;
end;

procedure TChoiceBox.SetText(const AValue: string);
begin
  FText := AValue;
  FItemIndex := -1;
  Invalidate;
end;

procedure TChoiceBox.SetItemIndex(AValue: Integer);
begin
  if (AValue < -1) or (AValue >= FItems.Count) then AValue := -1;
  FItemIndex := AValue;
  Invalidate;
end;

procedure TChoiceBox.UserSelect(AIndex: Integer);
begin
  if (AIndex < 0) or (AIndex >= FItems.Count) or IsHeader(AIndex) then Exit;
  if AIndex = FItemIndex then Exit;
  FItemIndex := AIndex;
  Invalidate;
  if Assigned(FOnChange) then FOnChange(Self);
end;

procedure TChoiceBox.Step(ADirection: Integer);
var
  i, lCount, lStart: Integer;
begin
  lCount := FItems.Count;
  if lCount = 0 then Exit;
  if FItemIndex < 0 then
  begin
    if ADirection > 0 then lStart := -1 else lStart := lCount;
  end
  else
    lStart := FItemIndex;
  i := lStart;
  repeat
    i := (i + ADirection + lCount) mod lCount;
    if not IsHeader(i) then
    begin
      UserSelect(i);
      Exit;
    end;
  until i = lStart;
end;

function TChoiceBox.ArrowWidth: Integer;
begin
  if FArrowSize > 0 then
    Result := FArrowSize
  else
    Result := Height;
  if Result > Width div 3 then Result := Width div 3;
end;

function TChoiceBox.PartAt(AX: Integer): Integer;
begin
  if AX < ArrowWidth then Result := 1
  else if AX >= Width - ArrowWidth then Result := 2
  else Result := 3;
end;

procedure TChoiceBox.OpenList;
var
  lList: TChoiceList;
begin
  if FItems.Count = 0 then Exit;
  lList := TChoiceList.CreateFor(Self);
  try
    if lList.ShowModal = mrOK then
      UserSelect(lList.Chosen);
  finally
    lList.Free;
  end;
end;

procedure TChoiceBox.Paint;
var
  lAw, lSide, lMid: Integer;

  procedure Arrow(ALeft: Boolean; ARect: TRect; AHot: Boolean);
  var
    cx, cy, s: Integer;
  begin
    if AHot then Canvas.Brush.Color := cButtonHot else Canvas.Brush.Color := cButtonColor;
    Canvas.Pen.Style := psClear;
    Canvas.RoundRect(ARect.Left, ARect.Top, ARect.Right + 1, ARect.Bottom + 1, 5, 5);
    Canvas.Pen.Style := psSolid;
    cx := (ARect.Left + ARect.Right) div 2;
    cy := (ARect.Top + ARect.Bottom) div 2;
    s := (ARect.Bottom - ARect.Top) div 5 + 1;
    Canvas.Brush.Color := clWhite;
    Canvas.Pen.Color := clWhite;
    if ALeft then
      Canvas.Polygon([Point(cx + s div 2 + 1, cy - s), Point(cx + s div 2 + 1, cy + s), Point(cx - s, cy)])
    else
      Canvas.Polygon([Point(cx - s div 2 - 1, cy - s), Point(cx - s div 2 - 1, cy + s), Point(cx + s, cy)]);
  end;

var
  lText: string;
  lRect: TRect;
  lStyle: TTextStyle;
begin
  lAw := ArrowWidth;
  lSide := 2;
  Canvas.Brush.Color := Parent.Color;
  Canvas.FillRect(ClientRect);
  Arrow(True, Rect(0, 0, lAw - 1, Height - 1), FHot = 1);
  Arrow(False, Rect(Width - lAw, 0, Width - 1, Height - 1), FHot = 2);
  // het zwarte vak
  lRect := Rect(lAw + lSide, 0, Width - lAw - lSide, Height - 1);
  Canvas.Brush.Color := cBoxColor;
  Canvas.Pen.Style := psClear;
  Canvas.RoundRect(lRect.Left, lRect.Top, lRect.Right + 1, lRect.Bottom + 1, 5, 5);
  Canvas.Pen.Style := psSolid;
  if Focused then
  begin
    Canvas.Pen.Color := clWhite;
    Canvas.Brush.Style := bsClear;
    Canvas.RoundRect(lRect.Left, lRect.Top, lRect.Right + 1, lRect.Bottom + 1, 5, 5);
    Canvas.Brush.Style := bsSolid;
  end;
  Canvas.Font.Assign(Font);
  Canvas.Font.Color := clWhite;
  Canvas.Brush.Style := bsClear;
  lText := GetText;
  lMid := (lRect.Top + lRect.Bottom - Canvas.TextHeight('Ag')) div 2;
  // de tekst past of krijgt een ... aan het eind
  InflateRect(lRect, -3, 0);
  while (Length(lText) > 1) and (Canvas.TextWidth(lText) > lRect.Right - lRect.Left) do
    lText := Copy(lText, 1, Length(lText) - 4) + '...';
  Canvas.TextOut((lRect.Left + lRect.Right - Canvas.TextWidth(lText)) div 2, lMid, lText);
  Canvas.Brush.Style := bsSolid;
end;

procedure TChoiceBox.MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  inherited MouseDown(Button, Shift, X, Y);
  if Button <> mbLeft then Exit;
  if CanFocus then SetFocus;
  case PartAt(X) of
    1: Step(-1);
    2: Step(1);
  else
    OpenList;
  end;
end;

procedure TChoiceBox.MouseMove(Shift: TShiftState; X, Y: Integer);
var
  lPart: Integer;
begin
  inherited MouseMove(Shift, X, Y);
  lPart := PartAt(X);
  if lPart <> FHot then
  begin
    FHot := lPart;
    Invalidate;
  end;
end;

procedure TChoiceBox.MouseLeave;
begin
  inherited MouseLeave;
  FHot := 0;
  Invalidate;
end;

function TChoiceBox.DoMouseWheel(Shift: TShiftState; WheelDelta: Integer; MousePos: TPoint): Boolean;
begin
  if WheelDelta > 0 then Step(-1) else if WheelDelta < 0 then Step(1);
  Result := True;
end;

procedure TChoiceBox.KeyDown(var Key: Word; Shift: TShiftState);
begin
  inherited KeyDown(Key, Shift);
  case Key of
    VK_LEFT, VK_UP: begin Step(-1); Key := 0; end;
    VK_RIGHT, VK_DOWN: begin Step(1); Key := 0; end;
    VK_RETURN, VK_SPACE: begin OpenList; Key := 0; end;
  end;
end;

procedure TChoiceBox.DoEnter;
begin
  inherited DoEnter;
  Invalidate;
end;

procedure TChoiceBox.DoExit;
begin
  inherited DoExit;
  Invalidate;
end;

end.
