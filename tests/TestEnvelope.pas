program TestEnvelope;

{$MODE Delphi}
{$APPTYPE CONSOLE}

{ Controleert de berekening van de envelope-tekening (uEnvelopeModel). Bouwen met FPC, vanuit deze
  map:
    fpc -Fu..\controls -FE..\.build -FU..\.build TestEnvelope.pas }

uses
  SysUtils, uEnvelopeModel;

var
  gFails: Integer = 0;
  gChecks: Integer = 0;

procedure Check(const AName, AExpected, AActual: string);
begin
  Inc(gChecks);
  if AExpected <> AActual then
  begin
    Inc(gFails);
    WriteLn('FOUT  ', AName);
    WriteLn('  verwacht: ', AExpected);
    WriteLn('  gekregen: ', AActual);
  end;
end;

function Len(const S: TEnvelopeShape; AIndex: Integer): Single;
begin
  Result := S[AIndex].X - S[AIndex - 1].X;
end;

var
  lShort, lLong, lMid: TEnvelopeShape;
  i: Integer;
  lMonotone: Boolean;
begin
  DefaultFormatSettings.DecimalSeparator := '.';
  lShort := EnvelopeShape(14, 14, 14, 14, 114, 200, 60);
  lLong := EnvelopeShape(114, 114, 114, 14, 114, 200, 60);
  lMid := EnvelopeShape(64, 64, 64, 14, 114, 200, 60);

  { de vorm begint linksonder en eindigt op de nullijn }
  Check('start x', '0', FormatFloat('0.###', lShort[0].X));
  Check('start y (nullijn)', '60', FormatFloat('0.###', lShort[0].Y));
  Check('top van de attack', '0', FormatFloat('0.###', lShort[1].Y));
  Check('einde op de nullijn', '60', FormatFloat('0.###', lShort[4].Y));
  Check('plateau is vlak', 'True', BoolToStr(lShort[2].Y = lShort[3].Y, True));
  Check('plateau hoogte', '33', FormatFloat('0.###', lShort[2].Y));

  { een hogere waarde is een langer deel }
  Check('attack langer', 'True', BoolToStr(Len(lLong, 1) > Len(lShort, 1), True));
  Check('decay langer', 'True', BoolToStr(Len(lLong, 2) > Len(lShort, 2), True));
  Check('release langer', 'True', BoolToStr(Len(lLong, 4) > Len(lShort, 4), True));
  Check('plateau altijd even lang', 'True', BoolToStr(Len(lLong, 3) = Len(lShort, 3), True));
  Check('midden ligt ertussen', 'True',
    BoolToStr((Len(lMid, 1) > Len(lShort, 1)) and (Len(lMid, 1) < Len(lLong, 1)), True));

  { de kortste en langste lengte komen uit de constanten }
  Check('kortste attack', FormatFloat('0.###', 200 * ENV_SHORTEST), FormatFloat('0.###', Len(lShort, 1)));
  Check('langste attack', FormatFloat('0.###', 200 * ENV_LONGEST), FormatFloat('0.###', Len(lLong, 1)));

  { alles past in de breedte, en x loopt op }
  Check('langste vorm past', 'True', BoolToStr(lLong[4].X <= 200, True));
  lMonotone := True;
  for i := 1 to 4 do
    if lLong[i].X <= lLong[i - 1].X then lMonotone := False;
  Check('x loopt op', 'True', BoolToStr(lMonotone, True));

  { waarden buiten de schaal worden vastgezet }
  Check('onder de schaal = kortste', FormatFloat('0.###', Len(lShort, 1)),
    FormatFloat('0.###', Len(EnvelopeShape(-50, 14, 14, 14, 114, 200, 60), 1)));
  Check('boven de schaal = langste', FormatFloat('0.###', Len(lLong, 1)),
    FormatFloat('0.###', Len(EnvelopeShape(999, 14, 14, 14, 114, 200, 60), 1)));
  Check('lege schaal geeft geen fout', 'True',
    BoolToStr(EnvelopeShape(5, 5, 5, 7, 7, 200, 60)[4].X > 0, True));

  { evenredig met de breedte }
  Check('breedte schaalt mee', FormatFloat('0.###', Len(lMid, 1) * 2),
    FormatFloat('0.###', Len(EnvelopeShape(64, 64, 64, 14, 114, 400, 60), 1)));

  WriteLn(gChecks - gFails, ' van ', gChecks, ' controles goed');
  if gFails > 0 then Halt(1);
end.
