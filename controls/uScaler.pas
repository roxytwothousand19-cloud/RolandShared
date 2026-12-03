unit uScaler;

{$mode objfpc}{$H+}

{ Schaalt een pagina of het hele scherm naar een percentage (bijvoorbeeld 70% voor een kleiner venster
  of een paneel in de VSR-880). Alles is op vaste plekken neergezet (op 100%), dus de schaal rekent
  elke plek en maat steeds vanaf die ontwerpmaat om: wisselen van 100% naar 70% en terug geeft precies
  het begin terug, zonder dat afrondingen zich ophopen.

  Een besturing die pas na de eerste keer schalen wordt gebouwd (de rijen van de drum-setup) wordt bij
  de volgende Apply op zijn ontwerpmaat gezet, mits hij op 100% gemaakt is. Besturingen die uitgelijnd
  zijn (Align) houden de maat die hun uitlijning geeft; alleen de dikte van een balk (alTop, alBottom,
  alLeft, alRight) schaalt mee. De letters schalen mee via Font.Height. Gebruik: een TScaler per
  pagina; ontwerpmaten blijven staan zolang de besturingen leven. }

interface

uses
  Classes, SysUtils, Controls, Graphics;

type
  TScaler = class
  private
    FCtls: TFPList;                              // de besturingen die we kennen
    FBase: array of record
      L, T, W, H, FontH: Integer;                // de ontwerpmaat (op 100%)
    end;
    FPercent: Integer;
    procedure ApplyTo(AParent: TWinControl);
    procedure ApplyOne(ACtl: TControl);
  public
    constructor Create;
    destructor Destroy; override;
    { Zet alles onder ARoot op APercent (25..200). }
    procedure Apply(ARoot: TWinControl; APercent: Integer);
    property Percent: Integer read FPercent;
  end;

const
  { Een besturing met deze Tag wordt niet geschaald (de baan achter een oplichtende rij). }
  cScaleSkipTag = -77;

{ AValue (op 100%) naar het percentage, afgerond. }
function ScaleValue(AValue, APercent: Integer): Integer;

implementation

function ScaleValue(AValue, APercent: Integer): Integer;
begin
  Result := (AValue * APercent + 50) div 100;
  if (Result = 0) and (AValue > 0) then
    Result := 1;
end;

constructor TScaler.Create;
begin
  inherited Create;
  FCtls := TFPList.Create;
  FPercent := 100;
end;

destructor TScaler.Destroy;
begin
  FCtls.Free;
  inherited Destroy;
end;

procedure TScaler.ApplyOne(ACtl: TControl);
var
  i: Integer;
  lL, lT, lW, lH: Integer;
begin
  if ACtl.Tag = cScaleSkipTag then Exit;
  i := FCtls.IndexOf(ACtl);
  if i < 0 then
  begin
    // nieuw: de huidige maat is de ontwerpmaat
    i := FCtls.Add(ACtl);
    SetLength(FBase, FCtls.Count);
    FBase[i].L := ACtl.Left;
    FBase[i].T := ACtl.Top;
    FBase[i].W := ACtl.Width;
    FBase[i].H := ACtl.Height;
    FBase[i].FontH := ACtl.Font.Height;
  end;
  lL := ScaleValue(FBase[i].L, FPercent);
  lT := ScaleValue(FBase[i].T, FPercent);
  lW := ScaleValue(FBase[i].W, FPercent);
  lH := ScaleValue(FBase[i].H, FPercent);
  case ACtl.Align of
    alNone: ACtl.SetBounds(lL, lT, lW, lH);
    alTop, alBottom: ACtl.Height := lH;
    alLeft, alRight: ACtl.Width := lW;
  end;
  if FBase[i].FontH <> 0 then
    ACtl.Font.Height := ScaleValue(Abs(FBase[i].FontH), FPercent) * (FBase[i].FontH div Abs(FBase[i].FontH));
end;

procedure TScaler.ApplyTo(AParent: TWinControl);
var
  i: Integer;
  lCtl: TControl;
begin
  for i := 0 to AParent.ControlCount - 1 do
  begin
    lCtl := AParent.Controls[i];
    ApplyOne(lCtl);
    if lCtl is TWinControl then
      ApplyTo(TWinControl(lCtl));
  end;
end;

procedure TScaler.Apply(ARoot: TWinControl; APercent: Integer);
begin
  if APercent < 25 then APercent := 25;
  if APercent > 200 then APercent := 200;
  FPercent := APercent;
  ARoot.DisableAlign;
  try
    ApplyTo(ARoot);
  finally
    ARoot.EnableAlign;
  end;
end;

end.
