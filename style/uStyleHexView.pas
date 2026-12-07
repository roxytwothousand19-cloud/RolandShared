unit uStyleHexView;

{$IFDEF FPC}
  {$MODE Delphi}
{$ENDIF}

{ Hex- en tekstweergave van een rij bytes met hun adres (7 bits per adresbyte, 4 bytes), in de
  default style. De bytes komen op aanvraag (OnGetByte), dus de rij mag groot zijn. Een klik
  kiest een byte; gemarkeerde bytes (bijvoorbeeld verschillen) krijgen de indicatorkleur. }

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
  TStyleGetByte = procedure(Sender: TObject; AIndex: Integer; out AAddress: Integer;
    out AValue: Byte; out AMarked: Boolean) of object;

  TStyleHexView = class(TStyleControl)
  private
    FCount: Integer;
    FTopRow: Integer;
    FSelected: Integer;
    FOnGetByte: TStyleGetByte;
    FOnSelect: TNotifyEvent;
    function Rows: Integer;
    function VisibleRows: Integer;
    procedure ScrollTo(ARow: Integer);
  protected
    procedure PaintF; override;
    procedure MouseDownF(Button: TMouseButton; Shift: TShiftState; AX, AY: Single); override;
    procedure MouseWheelF(Shift: TShiftState; WheelDelta: Integer; var Handled: Boolean); override;
  public
    constructor Create(AOwner: TComponent); override;
    procedure SetCount(ACount: Integer);
    { Kiest een byte (-1 = geen) en bladert ernaartoe, zonder OnSelect. }
    procedure Select(AIndex: Integer);
    property Selected: Integer read FSelected;
    property OnGetByte: TStyleGetByte read FOnGetByte write FOnGetByte;
    property OnSelect: TNotifyEvent read FOnSelect write FOnSelect;
  end;

{ Een adres als vier hex-bytes van 7 bits, bijv. '50 00 01 00'. }
function SevenBitAddressText(AAddress: Integer): string;

implementation

const
  cPerRow = 16;
  cRow = 15;
  cAddrWidth = 88;
  cHexWidth = 21;
  cCharWidth = 9;
  cTextLeft = cAddrWidth + cPerRow * cHexWidth + 12;

function SevenBitAddressText(AAddress: Integer): string;
begin
  Result := Format('%.2x %.2x %.2x %.2x', [(AAddress shr 21) and $7F, (AAddress shr 14) and $7F,
    (AAddress shr 7) and $7F, AAddress and $7F]);
end;

constructor TStyleHexView.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FSelected := -1;
end;

function TStyleHexView.Rows: Integer;
begin
  Result := (FCount + cPerRow - 1) div cPerRow;
end;

function TStyleHexView.VisibleRows: Integer;
begin
  Result := Max(1, Trunc((Height - 6) / cRow));
end;

procedure TStyleHexView.ScrollTo(ARow: Integer);
begin
  FTopRow := Max(0, Min(ARow, Rows - VisibleRows));
  Repaint;
end;

procedure TStyleHexView.SetCount(ACount: Integer);
begin
  FCount := ACount;
  if FSelected >= FCount then
    FSelected := -1;
  ScrollTo(FTopRow);
end;

procedure TStyleHexView.Select(AIndex: Integer);
var
  lRow: Integer;
begin
  if (AIndex < 0) or (AIndex >= FCount) then
    FSelected := -1
  else
  begin
    FSelected := AIndex;
    lRow := AIndex div cPerRow;
    if (lRow < FTopRow) or (lRow >= FTopRow + VisibleRows) then
      ScrollTo(lRow - VisibleRows div 2);
  end;
  Repaint;
end;

procedure TStyleHexView.PaintF;
var
  lRow, lCol, lIndex, lAddress: Integer;
  lY, lX, lBar, lPos: Single;
  lValue: Byte;
  lMarked: Boolean;
  lColor: TAlphaColor;
  lChar: string;
begin
  PaintBack;
  FillBox(Canvas, LocalRect, clInk, 3);
  if not Assigned(FOnGetByte) then
    Exit;
  for lRow := 0 to VisibleRows - 1 do
  begin
    lY := 3 + lRow * cRow;
    for lCol := 0 to cPerRow - 1 do
    begin
      lIndex := (FTopRow + lRow) * cPerRow + lCol;
      if lIndex >= FCount then
        Break;
      FOnGetByte(Self, lIndex, lAddress, lValue, lMarked);
      if lCol = 0 then
        DrawLabel(Canvas, RectF(6, lY, cAddrWidth, lY + cRow), SevenBitAddressText(lAddress),
          clAccent, 8, TTextAlign.Leading);
      lX := cAddrWidth + lCol * cHexWidth;
      lColor := clText;
      if lMarked then
      begin
        FillBox(Canvas, RectF(lX, lY, lX + cHexWidth - 2, lY + cRow), clIndicator, 2);
        lColor := clInk;
      end;
      if lIndex = FSelected then
        StrokeBox(Canvas, RectF(lX, lY, lX + cHexWidth - 2, lY + cRow), clText, 1, 2);
      DrawLabel(Canvas, RectF(lX, lY, lX + cHexWidth - 2, lY + cRow), IntToHex(lValue, 2),
        lColor, 8);
      if (lValue >= 32) and (lValue < 127) then
        lChar := Chr(lValue)
      else
        lChar := '.';
      lX := cTextLeft + lCol * cCharWidth;
      DrawLabel(Canvas, RectF(lX, lY, lX + cCharWidth, lY + cRow), lChar, clTextDim, 8);
    end;
  end;
  if Rows > VisibleRows then
  begin
    lBar := Max(12, (Height - 4) * VisibleRows / Rows);
    lPos := 2 + (Height - 4 - lBar) * FTopRow / (Rows - VisibleRows);
    FillBox(Canvas, RectF(Width - 6, lPos, Width - 2, lPos + lBar), clAccent, 2);
  end;
end;

procedure TStyleHexView.MouseDownF(Button: TMouseButton; Shift: TShiftState; AX, AY: Single);
var
  lRow, lCol, lIndex: Integer;
begin
  if (Button <> TMouseButton.mbLeft) or (FCount = 0) then
    Exit;
  if AX > Width - 12 then                      // op de schuifbalk: naar die plaats springen
  begin
    ScrollTo(Round(AY / Height * Rows) - VisibleRows div 2);
    Exit;
  end;
  lRow := FTopRow + Trunc((AY - 3) / cRow);
  if (AX >= cAddrWidth) and (AX < cAddrWidth + cPerRow * cHexWidth) then
    lCol := Trunc((AX - cAddrWidth) / cHexWidth)
  else if (AX >= cTextLeft) and (AX < cTextLeft + cPerRow * cCharWidth) then
    lCol := Trunc((AX - cTextLeft) / cCharWidth)
  else
    Exit;
  lIndex := lRow * cPerRow + lCol;
  if (lIndex < 0) or (lIndex >= FCount) then
    Exit;
  FSelected := lIndex;
  Repaint;
  if Assigned(FOnSelect) then
    FOnSelect(Self);
end;

procedure TStyleHexView.MouseWheelF(Shift: TShiftState; WheelDelta: Integer; var Handled: Boolean);
begin
  if ssShift in Shift then
    ScrollTo(FTopRow - Sign(WheelDelta) * VisibleRows)
  else
    ScrollTo(FTopRow - Sign(WheelDelta) * 3);
  Handled := True;
end;

end.
