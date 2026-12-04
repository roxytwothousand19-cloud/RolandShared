unit uVsrMatrix;

{$mode objfpc}{$H+}

{ Een schakelmatrix in de stijl van de recorder: rijen (bijvoorbeeld de kanalen) tegen kolommen (de
  bestemmingen), met in elke cel een schakelaar. Bedoeld voor routing: je ziet in een oogopslag wat waarheen
  gaat en een klik legt of verbreekt een verbinding.

  Het besturingselement bewaart zelf geen waarden: de cellen komen uit OnGetCell (0 = uit, 1 = aan, 2 = een
  tweede stand zoals Post) en een klik komt als OnCellClick, zodat de gegevens op een plek blijven
  (het model) en de matrix altijd laat zien wat daar staat; Invalidate ververst hem.

  Een kolom is een schakelaar (ckToggle: rondje gevuld = aan) of een send (ckSend: Off, Pre, Pst met
  een opschrift in de cel). Een kolomkop kan een tweede regel hebben (bijvoorbeeld het bustype) en is
  klikbaar (OnColClick); een rijkop ook (OnRowClick). De rij en kolom onder de muis lichten op en
  OnHoverCell meldt de cel, zodat je ziet wat je aanwijst (OnHover meldt alleen of de muis erin staat). }

interface

uses
  Classes, SysUtils, Math, Types, Controls, Graphics, LCLType, BGRABitmap, BGRABitmapTypes, uVsrTheme,
  uVsrControl;

type
  TVsrCellKind = (ckToggle, ckSend);

  TVsrCellEvent = procedure(Sender: TObject; ARow, ACol: Integer) of object;
  TVsrCellClickEvent = procedure(Sender: TObject; ARow, ACol: Integer; AButton: TMouseButton) of object;
  TVsrCellValueEvent = function(Sender: TObject; ARow, ACol: Integer): Integer of object;
  TVsrIndexEvent = procedure(Sender: TObject; AIndex: Integer; AButton: TMouseButton) of object;

  TVsrMatrix = class(TVsrControl)
  private
    FRowLabels: TStringList;
    FColLabels: TStringList;
    FColSubs: TStringList;
    FColKinds: array of TVsrCellKind;
    FColGapAfter: array of Boolean;
    FRowGapAfter: array of Boolean;
    FRowLit: array of Boolean;                   // een rij met een lichte kop (bijvoorbeeld het gekozen kanaal)
    FLabelW, FHeadH, FCellW, FCellH, FGap: Integer;
    FHotRow, FHotCol: Integer;
    FSelRow: Integer;
    FOnGetCell: TVsrCellValueEvent;
    FOnCellClick: TVsrCellClickEvent;
    FOnHoverCell: TVsrCellEvent;
    FOnRowClick: TVsrIndexEvent;
    FOnColClick: TVsrIndexEvent;
    procedure SetSelRow(AValue: Integer);
    function RowCount: Integer;
    function ColCount: Integer;
    procedure HitTest(X, Y: Integer; out ARow, ACol: Integer);
  protected
    procedure Paint; override;
    procedure MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
    procedure MouseMove(Shift: TShiftState; X, Y: Integer); override;
    procedure MouseLeave; override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    procedure ClearAll;
    procedure AddRow(const ALabel: string; AGapAfter: Boolean = False);
    procedure AddCol(const ALabel: string; AKind: TVsrCellKind = ckToggle; AGapAfter: Boolean = False);
    procedure SetColSub(ACol: Integer; const ASub: string);
    procedure SetColKind(ACol: Integer; AKind: TVsrCellKind);
    function RowTop(ARow: Integer): Integer;
    function ColLeft(ACol: Integer): Integer;
    { De maten van alles bij elkaar, zodat de eigenaar de besturing precies zo groot kan maken. }
    function PreferredWidth: Integer;
    function PreferredHeight: Integer;
    property LabelWidth: Integer read FLabelW write FLabelW;
    property HeadHeight: Integer read FHeadH write FHeadH;
    property CellWidth: Integer read FCellW write FCellW;
    property CellHeight: Integer read FCellH write FCellH;
    property SelectedRow: Integer read FSelRow write SetSelRow;
    property OnGetCell: TVsrCellValueEvent read FOnGetCell write FOnGetCell;
    property OnCellClick: TVsrCellClickEvent read FOnCellClick write FOnCellClick;
    property OnHoverCell: TVsrCellEvent read FOnHoverCell write FOnHoverCell;
    property OnRowClick: TVsrIndexEvent read FOnRowClick write FOnRowClick;
    property OnColClick: TVsrIndexEvent read FOnColClick write FOnColClick;
  end;

implementation

const
  cGroupGap = 8;

constructor TVsrMatrix.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FRowLabels := TStringList.Create;
  FColLabels := TStringList.Create;
  FColSubs := TStringList.Create;
  FLabelW := 54;
  FHeadH := 40;
  FCellW := 56;
  FCellH := 22;
  FGap := 2;
  FHotRow := -1;
  FHotCol := -1;
  FSelRow := -1;
end;

destructor TVsrMatrix.Destroy;
begin
  FColSubs.Free;
  FColLabels.Free;
  FRowLabels.Free;
  inherited Destroy;
end;

procedure TVsrMatrix.ClearAll;
begin
  FRowLabels.Clear;
  FColLabels.Clear;
  FColSubs.Clear;
  SetLength(FColKinds, 0);
  SetLength(FColGapAfter, 0);
  SetLength(FRowGapAfter, 0);
  Invalidate;
end;

procedure TVsrMatrix.AddRow(const ALabel: string; AGapAfter: Boolean);
begin
  FRowLabels.Add(ALabel);
  SetLength(FRowGapAfter, FRowLabels.Count);
  FRowGapAfter[FRowLabels.Count - 1] := AGapAfter;
end;

procedure TVsrMatrix.AddCol(const ALabel: string; AKind: TVsrCellKind; AGapAfter: Boolean);
begin
  FColLabels.Add(ALabel);
  FColSubs.Add('');
  SetLength(FColKinds, FColLabels.Count);
  SetLength(FColGapAfter, FColLabels.Count);
  FColKinds[FColLabels.Count - 1] := AKind;
  FColGapAfter[FColLabels.Count - 1] := AGapAfter;
end;

procedure TVsrMatrix.SetColSub(ACol: Integer; const ASub: string);
begin
  if (ACol < 0) or (ACol >= FColSubs.Count) then Exit;
  if FColSubs[ACol] = ASub then Exit;
  FColSubs[ACol] := ASub;
  Invalidate;
end;

procedure TVsrMatrix.SetColKind(ACol: Integer; AKind: TVsrCellKind);
begin
  if (ACol < 0) or (ACol >= Length(FColKinds)) or (FColKinds[ACol] = AKind) then Exit;
  FColKinds[ACol] := AKind;
  Invalidate;
end;

procedure TVsrMatrix.SetSelRow(AValue: Integer);
begin
  if FSelRow = AValue then Exit;
  FSelRow := AValue;
  Invalidate;
end;

function TVsrMatrix.RowCount: Integer;
begin
  Result := FRowLabels.Count;
end;

function TVsrMatrix.ColCount: Integer;
begin
  Result := FColLabels.Count;
end;

function TVsrMatrix.RowTop(ARow: Integer): Integer;
var
  i: Integer;
begin
  Result := FHeadH + ARow * (FCellH + FGap);
  for i := 0 to ARow - 1 do
    if FRowGapAfter[i] then Inc(Result, cGroupGap);
end;

function TVsrMatrix.ColLeft(ACol: Integer): Integer;
var
  i: Integer;
begin
  Result := FLabelW + ACol * (FCellW + FGap);
  for i := 0 to ACol - 1 do
    if FColGapAfter[i] then Inc(Result, cGroupGap);
end;

function TVsrMatrix.PreferredWidth: Integer;
begin
  if ColCount = 0 then Exit(FLabelW);
  Result := ColLeft(ColCount - 1) + FCellW + 2;
end;

function TVsrMatrix.PreferredHeight: Integer;
begin
  if RowCount = 0 then Exit(FHeadH);
  Result := RowTop(RowCount - 1) + FCellH + 2;
end;

procedure TVsrMatrix.HitTest(X, Y: Integer; out ARow, ACol: Integer);
var
  i: Integer;
begin
  ARow := -1;
  ACol := -1;
  for i := 0 to RowCount - 1 do
    if (Y >= RowTop(i)) and (Y < RowTop(i) + FCellH + FGap) then ARow := i;
  for i := 0 to ColCount - 1 do
    if (X >= ColLeft(i)) and (X < ColLeft(i) + FCellW + FGap) then ACol := i;
  if Y < FHeadH then ARow := -2;           // de kolomkoppen
  if X < FLabelW then ACol := -2;          // de rijkoppen
end;

procedure TVsrMatrix.Paint;
var
  lBmp: TBGRABitmap;
  lR, lC, lState, lL, lT: Integer;
  lFill: TColor;
  lCx, lCy: Single;
  lHot: Boolean;
  lSub: string;
begin
  lBmp := BeginDraw(clVsrBackground);
  for lR := 0 to RowCount - 1 do
  begin
    lT := RowTop(lR);
    // de rijkop
    if lR = FSelRow then lFill := clVsrAccent
    else if lR = FHotRow then lFill := clVsrHeaderFill
    else lFill := clVsrLane;
    lBmp.FillRoundRectAntialias(0.5, lT, FLabelW - 3, lT + FCellH, 3, 3, VsrBGRA(lFill));
    for lC := 0 to ColCount - 1 do
    begin
      lL := ColLeft(lC);
      lHot := (lR = FHotRow) or (lC = FHotCol);
      if (lR = FHotRow) and (lC = FHotCol) then lFill := clVsrHeaderFill
      else if lHot then lFill := clVsrLaneBorder
      else lFill := clVsrLane;
      lBmp.FillRoundRectAntialias(lL, lT, lL + FCellW, lT + FCellH, 3, 3, VsrBGRA(lFill));
      if Assigned(FOnGetCell) then lState := FOnGetCell(Self, lR, lC) else lState := 0;
      lCx := lL + FCellW / 2;
      lCy := lT + FCellH / 2;
      if FColKinds[lC] = ckToggle then
      begin
        if lState <> 0 then
          lBmp.FillEllipseAntialias(lCx, lCy, 6, 6, VsrBGRA(clVsrAccent))
        else
          lBmp.EllipseAntialias(lCx, lCy, 5, 5, VsrBGRA(clVsrTextDim), 1);
      end
      else
      begin
        case lState of
          1: lBmp.FillRoundRectAntialias(lL + 3, lT + 3, lL + FCellW - 3, lT + FCellH - 3, 3, 3,
               VsrBGRA(clVsrAccent));
          2: lBmp.FillRoundRectAntialias(lL + 3, lT + 3, lL + FCellW - 3, lT + FCellH - 3, 3, 3,
               VsrBGRA(clVsrGold));
        else
          lBmp.RoundRectAntialias(lL + 3, lT + 3, lL + FCellW - 3, lT + FCellH - 3, 3, 3,
            VsrBGRA(clVsrLaneBorder), 1);
        end;
      end;
    end;
  end;
  // de kolomkoppen (een vlak achter de tekst)
  for lC := 0 to ColCount - 1 do
  begin
    lL := ColLeft(lC);
    if lC = FHotCol then lFill := clVsrHeaderFill else lFill := clVsrLane;
    lBmp.FillRoundRectAntialias(lL, 0.5, lL + FCellW, FHeadH - 3, 3, 3, VsrBGRA(lFill));
  end;
  EndDraw;

  for lR := 0 to RowCount - 1 do
    if lR = FSelRow then
      PaintText(Rect(2, RowTop(lR), FLabelW - 3, RowTop(lR) + FCellH), FRowLabels[lR], TColor($111111), 11, taCenter, True)
    else
      PaintText(Rect(2, RowTop(lR), FLabelW - 3, RowTop(lR) + FCellH), FRowLabels[lR], clVsrAccent, 11, taCenter, True);
  for lC := 0 to ColCount - 1 do
  begin
    lL := ColLeft(lC);
    lSub := FColSubs[lC];
    if lSub = '' then
      PaintText(Rect(lL, 0, lL + FCellW, FHeadH - 3), FColLabels[lC], clVsrAccent, 11, taCenter, True)
    else
    begin
      PaintText(Rect(lL, 2, lL + FCellW, 18), FColLabels[lC], clVsrAccent, 11, taCenter, True);
      PaintText(Rect(lL, 19, lL + FCellW, FHeadH - 4), lSub, clVsrGold, 10, taCenter, True);
    end;
  end;
  // per cel in een send-kolom het opschrift
  for lR := 0 to RowCount - 1 do
    for lC := 0 to ColCount - 1 do
      if FColKinds[lC] = ckSend then
      begin
        if Assigned(FOnGetCell) then lState := FOnGetCell(Self, lR, lC) else lState := 0;
        lL := ColLeft(lC);
        lT := RowTop(lR);
        case lState of
          1: PaintText(Rect(lL, lT, lL + FCellW, lT + FCellH), 'PRE', TColor($111111), 10, taCenter, True);
          2: PaintText(Rect(lL, lT, lL + FCellW, lT + FCellH), 'PST', TColor($111111), 10, taCenter, True);
        else
          PaintText(Rect(lL, lT, lL + FCellW, lT + FCellH), 'off', clVsrTextDim, 10, taCenter);
        end;
      end;
end;

procedure TVsrMatrix.MouseMove(Shift: TShiftState; X, Y: Integer);
var
  lR, lC: Integer;
begin
  inherited MouseMove(Shift, X, Y);
  HitTest(X, Y, lR, lC);
  if lR < 0 then lR := -1;
  if lC < 0 then lC := -1;
  if (lR <> FHotRow) or (lC <> FHotCol) then
  begin
    FHotRow := lR;
    FHotCol := lC;
    Invalidate;
    if Assigned(FOnHoverCell) then FOnHoverCell(Self, lR, lC);
  end;
end;

procedure TVsrMatrix.MouseLeave;
begin
  FHotRow := -1;
  FHotCol := -1;
  if Assigned(FOnHoverCell) then FOnHoverCell(Self, -1, -1);
  inherited MouseLeave;
end;

procedure TVsrMatrix.MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
var
  lR, lC: Integer;
begin
  inherited MouseDown(Button, Shift, X, Y);
  HitTest(X, Y, lR, lC);
  if (lR >= 0) and (lC >= 0) then
  begin
    if Assigned(FOnCellClick) then FOnCellClick(Self, lR, lC, Button);
    Invalidate;
  end
  else if (lR = -2) and (lC >= 0) then
  begin
    if Assigned(FOnColClick) then FOnColClick(Self, lC, Button);
    Invalidate;
  end
  else if (lC = -2) and (lR >= 0) then
  begin
    if Assigned(FOnRowClick) then FOnRowClick(Self, lR, Button);
    Invalidate;
  end;
end;

end.
