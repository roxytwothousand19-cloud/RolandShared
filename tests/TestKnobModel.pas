program TestKnobModel;

{$MODE Delphi}
{$APPTYPE CONSOLE}

{ Controleert de rekenkant van de draaiknop (uKnobModel). Bouwen met FPC, vanuit deze map:
    fpc -Fu..\controls -FE..\.build -FU..\.build TestKnobModel.pas }

uses
  SysUtils, uKnobModel;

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

function F(AValue: Double): string;
begin
  Result := FormatFloat('0.###', AValue, DefaultFormatSettings);
end;

var
  m127, m7, m1: TKnobModel;
  v, a: Integer;
  lBad: Integer;
begin
  DefaultFormatSettings.DecimalSeparator := '.';
  m127 := KnobModel(0, 127, 64);
  m7 := KnobModel(0, 7, 4);
  m1 := KnobModel(5, 5, 5);

  { Model }
  Check('omgedraaid bereik', '2..9', Format('%d..%d', [KnobModel(9, 2, 0).Min, KnobModel(9, 2, 0).Max]));
  Check('standaard binnen bereik', '7', IntToStr(KnobModel(0, 7, 99).Default));
  Check('clamp onder', '0', IntToStr(KnobClamp(m127, -5)));
  Check('clamp boven', '127', IntToStr(KnobClamp(m127, 500)));

  { Hoek }
  Check('hoek minimum', '-135', F(KnobAngle(m127, 0)));
  Check('hoek maximum', '135', F(KnobAngle(m127, 127)));
  Check('hoek midden 0..8', '0', F(KnobAngle(KnobModel(0, 8, 0), 4)));
  Check('hoek buiten bereik wordt vastgezet', '135', F(KnobAngle(m127, 999)));
  Check('hoek bij een enkele waarde', '-135', F(KnobAngle(m1, 5)));
  Check('fractie 0..127 op 64', '0.504', F(KnobFraction(m127, 64)));

  { Hoek -> waarde: elke waarde komt er heel uit }
  lBad := 0;
  for v := 0 to 127 do
    if KnobValueFromAngle(m127, KnobAngle(m127, v)) <> v then Inc(lBad);
  Check('rondje 0..127', '0', IntToStr(lBad));
  lBad := 0;
  for v := 0 to 7 do
    if KnobValueFromAngle(m7, KnobAngle(m7, v)) <> v then Inc(lBad);
  Check('rondje 0..7', '0', IntToStr(lBad));

  { Dode zone }
  Check('dode zone rechts', '127', IntToStr(KnobValueFromAngle(m127, 160)));
  Check('dode zone links', '0', IntToStr(KnobValueFromAngle(m127, -160)));
  Check('precies 180', '127', IntToStr(KnobValueFromAngle(m127, 180)));
  Check('op 90 graden (3 uur)', '106', IntToStr(KnobValueFromAngle(m127, 90)));

  { Punt -> hoek, met de klok mee vanaf 12 uur }
  Check('boven', '0', F(KnobAngleOfPoint(0, -10)));
  Check('rechts', '90', F(KnobAngleOfPoint(10, 0)));
  Check('links', '-90', F(KnobAngleOfPoint(-10, 0)));
  Check('onder', '180', F(KnobAngleOfPoint(0, 10)));
  Check('rechtsboven', '45', F(KnobAngleOfPoint(10, -10)));

  { Slepen: omhoog is meer }
  Check('sleep 150 px omhoog', '127', IntToStr(KnobDragValue(m127, 0, 150)));
  Check('sleep 75 px omhoog', '64', IntToStr(KnobDragValue(m127, 0, 75)));
  Check('sleep omlaag', '0', IntToStr(KnobDragValue(m127, 10, -500)));
  Check('sleep omhoog boven max', '127', IntToStr(KnobDragValue(m127, 100, 500)));
  Check('fijn: 150 px is een kwart', '32', IntToStr(KnobDragValue(m127, 0, 150, True)));
  Check('geen beweging', '64', IntToStr(KnobDragValue(m127, 64, 0)));
  Check('kleine knop 0..7 over 150 px', '7', IntToStr(KnobDragValue(m7, 0, 150)));

  { Wiel en toetsen }
  Check('wiel omhoog', '65', IntToStr(KnobStepValue(m127, 64, 1)));
  Check('wiel omlaag', '63', IntToStr(KnobStepValue(m127, 64, -1)));
  Check('groot (0..127)', '76', IntToStr(KnobStepValue(m127, 64, 1, True)));
  Check('groot (0..7) is 1', '5', IntToStr(KnobStepValue(m7, 4, 1, True)));
  Check('wiel stopt bij max', '127', IntToStr(KnobStepValue(m127, 126, 5)));
  Check('wiel stopt bij min', '0', IntToStr(KnobStepValue(m127, 1, -5)));

  a := gFails;
  WriteLn(gChecks - gFails, ' van ', gChecks, ' controles goed');
  if a > 0 then Halt(1);
end.
