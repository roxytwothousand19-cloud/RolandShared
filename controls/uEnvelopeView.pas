unit uEnvelopeView;

{$mode objfpc}{$H+}

{ Een schematische tekening van de omhullende (envelope) van een klank: attack in rood, decay in
  blauw, een vast plateau in grijs en release in groen, zoals in het oude programma.

  Let op: de MC-303 heeft GEEN sustain-parameter (alleen attack, decay en release, als een relatieve
  verandering van -50..+50 ten opzichte van de klank). Het plateau en zijn hoogte zijn daarom vast;
  alleen de lengte van de drie andere delen volgt de waarden. Het is een hulp om te zien of een
  klank sneller of trager wordt, niet een meting van de echte tijden.

  De berekening staat los van het tekenen (EnvelopeShape), zodat het testbaar is. }

interface

uses
  Classes, Math, Controls, Graphics, BGRABitmap, BGRABitmapTypes, uEnvelopeModel;

type
  TEnvelopeView = class(TGraphicControl)
  private
    FAttack, FDecay, FRelease: Integer;
    FMin, FMax: Integer;
    FBmp: TBGRABitmap;
    procedure SetAttack(AValue: Integer);
    procedure SetDecay(AValue: Integer);
    procedure SetRelease(AValue: Integer);
  protected
    procedure Paint; override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    procedure SetRange(AMin, AMax: Integer);
    property Attack: Integer read FAttack write SetAttack;
    property Decay: Integer read FDecay write SetDecay;
    property Release: Integer read FRelease write SetRelease;
  end;

implementation

{ TEnvelopeView }

constructor TEnvelopeView.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FMin := 14;
  FMax := 114;
  FAttack := 64;
  FDecay := 64;
  FRelease := 64;
  Width := 200;
  Height := 60;
end;

destructor TEnvelopeView.Destroy;
begin
  FBmp.Free;
  inherited Destroy;
end;

procedure TEnvelopeView.SetRange(AMin, AMax: Integer);
begin
  FMin := AMin;
  FMax := AMax;
  Invalidate;
end;

procedure TEnvelopeView.SetAttack(AValue: Integer);
begin
  if FAttack = AValue then Exit;
  FAttack := AValue;
  Invalidate;
end;

procedure TEnvelopeView.SetDecay(AValue: Integer);
begin
  if FDecay = AValue then Exit;
  FDecay := AValue;
  Invalidate;
end;

procedure TEnvelopeView.SetRelease(AValue: Integer);
begin
  if FRelease = AValue then Exit;
  FRelease := AValue;
  Invalidate;
end;

procedure TEnvelopeView.Paint;
const
  cPad = 6;
var
  lShape: TEnvelopeShape;
  lW, lH: Single;
  i: Integer;
  lColors: array[0..3] of TBGRAPixel;

  function P(AIndex: Integer): TPointF;
  begin
    Result := PointF(cPad + lShape[AIndex].X, cPad + lShape[AIndex].Y);
  end;

begin
  if (FBmp = nil) or (FBmp.Width <> Width) or (FBmp.Height <> Height) then
  begin
    FBmp.Free;
    FBmp := TBGRABitmap.Create(Width, Height);
  end;
  FBmp.Fill(BGRA(160, 168, 190));                     // het blauwgrijs van het oude programma
  FBmp.RectangleAntialias(0.5, 0.5, Width - 1.5, Height - 1.5, BGRA(95, 100, 120), 1);

  lColors[0] := BGRA(230, 20, 20);                    // attack
  lColors[1] := BGRA(30, 60, 235);                    // decay
  lColors[2] := BGRA(128, 128, 128);                  // plateau
  lColors[3] := BGRA(30, 215, 30);                    // release
  lW := Width - 2 * cPad;
  lH := Height - 2 * cPad;
  // de breedte laten passen: de vorm kan hooguit zo breed worden als hij met alle delen lang is
  lShape := EnvelopeShape(FAttack, FDecay, FRelease, FMin, FMax, lW, lH);
  for i := 0 to 3 do
    FBmp.DrawLineAntialias(P(i).x, P(i).y, P(i + 1).x, P(i + 1).y, lColors[i], 2.2);
  FBmp.Draw(Canvas, 0, 0, True);
end;

end.
