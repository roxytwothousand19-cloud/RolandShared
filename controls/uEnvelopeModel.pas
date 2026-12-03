unit uEnvelopeModel;

{$IFDEF FPC}
  {$MODE Delphi}
{$ENDIF}

{ De rekenkant van de envelope-tekening: de hoekpunten van de vorm uit attack, decay en release.
  Geen tekenwerk en geen LCL of FMX, zodat het testbaar is en voor beide frameworks hetzelfde blijft.

  Let op: de MC-303 heeft GEEN sustain-parameter (alleen attack, decay en release, als een relatieve
  verandering van -50..+50 ten opzichte van de klank). Het plateau en zijn hoogte zijn daarom vast;
  alleen de lengte van de drie andere delen volgt de waarden. Het is een hulp om te zien of een
  klank sneller of trager wordt, niet een meting van de echte tijden. }

interface

type
  TEnvPoint = record
    X, Y: Single;
  end;

  { De vijf hoekpunten: start, top van de attack, einde van de decay, einde van het plateau en het
    einde van de release. Y = 0 is de bovenkant, AHeight de onderkant (de nullijn). }
  TEnvelopeShape = array[0..4] of TEnvPoint;

{ Rekent de hoekpunten uit voor een gebied van AWidth x AHeight. AMin..AMax is de schaal van de
  waarden (voor de MC-303 14..114); een hogere waarde is een langer deel. }
function EnvelopeShape(AAttack, ADecay, ARelease, AMin, AMax: Integer;
  AWidth, AHeight: Single): TEnvelopeShape;

const
  ENV_SHORTEST = 0.05;               // een deel is minstens zo veel van de breedte
  ENV_LONGEST = 0.27;                // en hooguit zo veel
  ENV_PLATEAU = 0.14;                // het vaste plateau
  ENV_SUSTAIN_HEIGHT = 0.45;         // de vaste hoogte van het plateau, vanaf de nullijn

implementation

function Fraction(AValue, AMin, AMax: Integer): Double;
begin
  if AMax <= AMin then
    Exit(0);
  Result := (AValue - AMin) / (AMax - AMin);
  if Result < 0 then Result := 0;
  if Result > 1 then Result := 1;
end;

function EnvelopeShape(AAttack, ADecay, ARelease, AMin, AMax: Integer;
  AWidth, AHeight: Single): TEnvelopeShape;
var
  lA, lD, lR, lX, lSustainY: Single;
begin
  lA := AWidth * (ENV_SHORTEST + (ENV_LONGEST - ENV_SHORTEST) * Fraction(AAttack, AMin, AMax));
  lD := AWidth * (ENV_SHORTEST + (ENV_LONGEST - ENV_SHORTEST) * Fraction(ADecay, AMin, AMax));
  lR := AWidth * (ENV_SHORTEST + (ENV_LONGEST - ENV_SHORTEST) * Fraction(ARelease, AMin, AMax));
  lSustainY := AHeight * (1 - ENV_SUSTAIN_HEIGHT);
  lX := 0;
  Result[0].X := lX;
  Result[0].Y := AHeight;
  lX := lX + lA;
  Result[1].X := lX;
  Result[1].Y := 0;
  lX := lX + lD;
  Result[2].X := lX;
  Result[2].Y := lSustainY;
  lX := lX + AWidth * ENV_PLATEAU;
  Result[3].X := lX;
  Result[3].Y := lSustainY;
  lX := lX + lR;
  Result[4].X := lX;
  Result[4].Y := AHeight;
end;

end.
