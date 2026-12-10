unit uRdacBits;

{$IFDEF FPC}
  {$MODE Delphi}
{$ENDIF}

{ Bitbewerkingen waar de RDAC-decoders uit bestaan: tekenuitbreiding, opschuiven met
  afrondingsbit, interpolatie en begrenzen. Rekent met 32-bit Integers, net als de C-code. }

interface

{ Breidt een waarde van ABits bits uit tot een Integer met teken. }
function RdacSignExtend(AValue, ABits: Integer): Integer;
{ Schuift AShift bits naar links en zet daaronder een 1 (halve stap, de "afronding"). }
function RdacShiftRound(AValue, AShift: Integer): Integer;
{ Geeft het gemiddelde van twee samples, afgerond naar nul zoals de C-code:
  bij een negatieve som wordt eerst 1 afgetrokken. }
function RdacInterpolate(AFirst, ASecond: Integer): Integer;
{ Begrenst een waarde tot het bereik van een Integer met ABits bits (16 of 24). }
function RdacLimit(AValue, ABits: Integer): Integer;

implementation

function RdacSignExtend(AValue, ABits: Integer): Integer;
begin
  Result := (-(AValue and (1 shl (ABits - 1)))) or AValue;
end;

function RdacShiftRound(AValue, AShift: Integer): Integer;
begin
  Result := (AValue shl AShift) or (1 shl (AShift - 1));
end;

function RdacInterpolate(AFirst, ASecond: Integer): Integer;
var
  lSum: Integer;
begin
  lSum := AFirst + ASecond;
  if lSum < 0 then
    Result := (lSum - 1) div 2
  else
    Result := lSum div 2;
end;

function RdacLimit(AValue, ABits: Integer): Integer;
var
  lMax: Integer;
begin
  lMax := (1 shl (ABits - 1)) - 1;
  if AValue > lMax then
    Result := lMax
  else if AValue < -lMax - 1 then
    Result := -lMax - 1
  else
    Result := AValue;
end;

end.
