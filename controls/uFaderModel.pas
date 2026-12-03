unit uFaderModel;

{$IFDEF FPC}
  {$MODE Delphi}
{$ENDIF}

{ De rekenkant van een fader (schuifregelaar): waar het hendel staat voor een waarde en welke waarde bij
  een plek op de baan hoort. Geen tekenwerk en geen LCL of FMX, zodat het testbaar is en voor beide
  frameworks hetzelfde blijft. Het bereik is hetzelfde als dat van de draaiknop (uKnobModel).

  De baan is een lijn van het minimum (AStart) naar het maximum, AStart + ALength. Bij een liggende fader
  loopt hij naar rechts (ALength positief), bij een staande omhoog (ALength negatief, want y loopt naar
  beneden). Zo werkt dezelfde formule voor beide. }

interface

uses
{$IFnDEF FPC}
  System.Types,
{$ELSE}
  Types,
{$ENDIF}
  uKnobModel;

const
  FADER_PAD = 3;                    // ruimte rond de baan, in pixels

{ De baan van het middelpunt van het hendel in een fader die het gebied AArea vult. AStart is de plek van het
  minimum, ALength het stuk tot het maximum (negatief bij een staande fader). }
procedure FaderTrack(const AArea: TRect; AVertical: Boolean; out AStart, ALength: Double);

{ De breedte van het hendel langs de baan, voor een gebied dat ACross pixels breed (liggend: hoog) is. }
function FaderHandleSize(ACross: Integer): Double;

{ De plek van het hendel voor een waarde. }
function FaderPos(const AModel: TKnobModel; AValue: Integer; AStart, ALength: Double): Double;

{ De waarde die bij een plek op de baan hoort (afgerond; buiten de baan is het minimum of maximum). }
function FaderValueAt(const AModel: TKnobModel; APos, AStart, ALength: Double): Integer;

implementation

function FaderHandleSize(ACross: Integer): Double;
begin
  Result := ACross * 0.55;
  if Result < 7 then Result := 7;
end;

procedure FaderTrack(const AArea: TRect; AVertical: Boolean; out AStart, ALength: Double);
var
  lHandle, lAlong, lCross: Double;
begin
  if AVertical then
  begin
    lAlong := AArea.Bottom - AArea.Top;
    lCross := AArea.Right - AArea.Left;
  end
  else
  begin
    lAlong := AArea.Right - AArea.Left;
    lCross := AArea.Bottom - AArea.Top;
  end;
  lHandle := FaderHandleSize(Round(lCross));
  // het middelpunt van het hendel kan van een half hendel (plus de rand) tot het andere uiteinde
  if AVertical then
  begin
    AStart := AArea.Bottom - FADER_PAD - lHandle / 2;           // het minimum onderaan
    ALength := -(lAlong - 2 * FADER_PAD - lHandle);
  end
  else
  begin
    AStart := AArea.Left + FADER_PAD + lHandle / 2;
    ALength := lAlong - 2 * FADER_PAD - lHandle;
  end;
  if ALength = 0 then
    ALength := 1;                  // een heel klein gebied: voorkom delen door nul
end;

function FaderPos(const AModel: TKnobModel; AValue: Integer; AStart, ALength: Double): Double;
begin
  Result := AStart + KnobFraction(AModel, AValue) * ALength;
end;

function FaderValueAt(const AModel: TKnobModel; APos, AStart, ALength: Double): Integer;
var
  lFraction: Double;
begin
  lFraction := (APos - AStart) / ALength;
  if lFraction < 0 then lFraction := 0;
  if lFraction > 1 then lFraction := 1;
  Result := AModel.Min + Round(lFraction * (AModel.Max - AModel.Min));
end;

end.
