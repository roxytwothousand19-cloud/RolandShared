unit uKnobModel;

{$IFDEF FPC}
  {$MODE Delphi}
{$ENDIF}

{ De rekenkant van een draaiknop: waarde, hoek en hoe muis en wiel de waarde veranderen. Geen
  tekenwerk en geen LCL of FMX, zodat het testbaar is en voor beide frameworks hetzelfde blijft.

  Een knop draait over 270 graden. De hoek is in graden met de klok mee vanaf 12 uur: het
  minimum staat op -135 (7:30 uur, linksonder) en het maximum op +135 (4:30 uur, rechtsonder).
  Onderin, tussen 135 en 225 graden, is de dode zone. }

interface

const
  KNOB_START_DEG = -135.0;
  KNOB_SWEEP_DEG = 270.0;

type
  TKnobModel = record
    Min, Max: Integer;
    Default: Integer;
  end;

function KnobModel(AMin, AMax, ADefault: Integer): TKnobModel;

{ Houdt een waarde binnen Min..Max. }
function KnobClamp(const AModel: TKnobModel; AValue: Integer): Integer;

{ 0..1: waar de waarde in het bereik staat. Bij een bereik van één waarde is het 0. }
function KnobFraction(const AModel: TKnobModel; AValue: Integer): Double;

{ De hoek van de wijzer voor een waarde, in graden met de klok mee vanaf 12 uur. }
function KnobAngle(const AModel: TKnobModel; AValue: Integer): Double;

{ De dichtstbijzijnde waarde bij een hoek (-180..180, met de klok mee vanaf 12 uur). Een hoek in
  de dode zone geeft het dichtstbijzijnde uiteinde: tussen 135 en 180 het maximum, tussen -180 en
  -135 het minimum. }
function KnobValueFromAngle(const AModel: TKnobModel; ADegrees: Double): Integer;

{ De hoek (-180..180) van een punt ten opzichte van het middelpunt, met de klok mee vanaf 12 uur.
  ADx is naar rechts positief, ADy naar beneden (schermcoördinaten). }
function KnobAngleOfPoint(ADx, ADy: Double): Double;

{ Verticaal slepen: omhoog is meer. ADeltaPixels = beginpositie minus huidige positie (omhoog is
  positief). Een sleep over APixelsPerRange pixels beslaat het hele bereik; met AFine is dat vier
  keer zoveel pixels, voor nauwkeurig instellen. }
function KnobDragValue(const AModel: TKnobModel; AStartValue, ADeltaPixels: Integer;
  AFine: Boolean = False; APixelsPerRange: Integer = 150): Integer;

{ Muiswiel of toetsen: ANotches stappen (positief is meer). Met ALarge is een stap een tiende van
  het bereik, minstens 1. }
function KnobStepValue(const AModel: TKnobModel; ACurrent, ANotches: Integer;
  ALarge: Boolean = False): Integer;

implementation

uses
  Math;

function KnobModel(AMin, AMax, ADefault: Integer): TKnobModel;
begin
  if AMax < AMin then
  begin
    Result.Min := AMax;
    Result.Max := AMin;
  end
  else
  begin
    Result.Min := AMin;
    Result.Max := AMax;
  end;
  Result.Default := KnobClamp(Result, ADefault);
end;

function KnobClamp(const AModel: TKnobModel; AValue: Integer): Integer;
begin
  Result := AValue;
  if Result < AModel.Min then Result := AModel.Min;
  if Result > AModel.Max then Result := AModel.Max;
end;

function KnobFraction(const AModel: TKnobModel; AValue: Integer): Double;
begin
  if AModel.Max = AModel.Min then
    Exit(0);
  Result := (KnobClamp(AModel, AValue) - AModel.Min) / (AModel.Max - AModel.Min);
end;

function KnobAngle(const AModel: TKnobModel; AValue: Integer): Double;
begin
  Result := KNOB_START_DEG + KNOB_SWEEP_DEG * KnobFraction(AModel, AValue);
end;

function KnobValueFromAngle(const AModel: TKnobModel; ADegrees: Double): Integer;
var
  lFraction: Double;
begin
  if ADegrees > KNOB_START_DEG + KNOB_SWEEP_DEG then
    lFraction := 1                                  // dode zone rechts: maximum
  else if ADegrees < KNOB_START_DEG then
    lFraction := 0                                  // dode zone links: minimum
  else
    lFraction := (ADegrees - KNOB_START_DEG) / KNOB_SWEEP_DEG;
  Result := AModel.Min + Round(lFraction * (AModel.Max - AModel.Min));
end;

function KnobAngleOfPoint(ADx, ADy: Double): Double;
begin
  // omhoog is -ADy; met de klok mee vanaf 12 uur
  Result := RadToDeg(ArcTan2(ADx, -ADy));
end;

function KnobDragValue(const AModel: TKnobModel; AStartValue, ADeltaPixels: Integer;
  AFine: Boolean; APixelsPerRange: Integer): Integer;
var
  lPixels: Integer;
begin
  lPixels := APixelsPerRange;
  if lPixels < 1 then lPixels := 1;
  if AFine then lPixels := lPixels * 4;
  Result := KnobClamp(AModel, AStartValue +
    Round(ADeltaPixels / lPixels * (AModel.Max - AModel.Min)));
end;

function KnobStepValue(const AModel: TKnobModel; ACurrent, ANotches: Integer;
  ALarge: Boolean): Integer;
var
  lStep: Integer;
begin
  lStep := 1;
  if ALarge then
    lStep := Max(1, (AModel.Max - AModel.Min) div 10);
  Result := KnobClamp(AModel, ACurrent + ANotches * lStep);
end;

end.
