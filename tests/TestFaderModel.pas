program TestFaderModel;

{$MODE Delphi}
{$APPTYPE CONSOLE}

{ Controleert de rekenkant van de fader (uFaderModel). Bouwen met FPC, vanuit deze map:
    fpc -Fu..\controls -FE..\.build -FU..\.build TestFaderModel.pas }

uses
  SysUtils, Types, uKnobModel, uFaderModel;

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
  m127, m7: TKnobModel;
  lStart, lLength: Double;
  v, lBad: Integer;
  lVStart, lVLength: Double;
begin
  DefaultFormatSettings.DecimalSeparator := '.';
  m127 := KnobModel(0, 127, 100);
  m7 := KnobModel(0, 7, 4);

  { de baan van een liggende fader van 100 x 20: hendel 11 breed, rand 3 }
  Check('hendelbreedte bij 20', '11', F(FaderHandleSize(20)));
  Check('hendelbreedte is minstens 7', '7', F(FaderHandleSize(8)));
  FaderTrack(Rect(0, 0, 100, 20), False, lStart, lLength);
  Check('start liggend', '8.5', F(lStart));
  Check('lengte liggend', '83', F(lLength));

  { de plek voor een waarde }
  Check('plek bij het minimum', '8.5', F(FaderPos(m127, 0, lStart, lLength)));
  Check('plek bij het maximum', '91.5', F(FaderPos(m127, 127, lStart, lLength)));
  Check('plek in het midden (0..8)', '50', F(FaderPos(KnobModel(0, 8, 0), 4, lStart, lLength)));
  Check('buiten het bereik wordt vastgezet', '91.5', F(FaderPos(m127, 999, lStart, lLength)));

  { de waarde voor een plek, en elke waarde komt er heel uit }
  lBad := 0;
  for v := 0 to 127 do
    if FaderValueAt(m127, FaderPos(m127, v, lStart, lLength), lStart, lLength) <> v then Inc(lBad);
  Check('rondje 0..127', '0', IntToStr(lBad));
  lBad := 0;
  for v := 0 to 7 do
    if FaderValueAt(m7, FaderPos(m7, v, lStart, lLength), lStart, lLength) <> v then Inc(lBad);
  Check('rondje 0..7', '0', IntToStr(lBad));
  Check('links van de baan', '0', IntToStr(FaderValueAt(m127, -50, lStart, lLength)));
  Check('rechts van de baan', '127', IntToStr(FaderValueAt(m127, 500, lStart, lLength)));
  Check('precies op het begin', '0', IntToStr(FaderValueAt(m127, lStart, lStart, lLength)));
  Check('precies op het einde', '127', IntToStr(FaderValueAt(m127, lStart + lLength, lStart, lLength)));

  { een staande fader van 20 x 100: het minimum onderaan, de baan loopt omhoog }
  FaderTrack(Rect(0, 0, 20, 100), True, lVStart, lVLength);
  Check('start staand (onderaan)', '91.5', F(lVStart));
  Check('lengte staand (negatief)', '-83', F(lVLength));
  Check('staand: minimum onderaan', '91.5', F(FaderPos(m127, 0, lVStart, lVLength)));
  Check('staand: maximum bovenaan', '8.5', F(FaderPos(m127, 127, lVStart, lVLength)));
  Check('staand: hoog = veel', '127', IntToStr(FaderValueAt(m127, 0, lVStart, lVLength)));
  Check('staand: laag = weinig', '0', IntToStr(FaderValueAt(m127, 200, lVStart, lVLength)));
  lBad := 0;
  for v := 0 to 127 do
    if FaderValueAt(m127, FaderPos(m127, v, lVStart, lVLength), lVStart, lVLength) <> v then Inc(lBad);
  Check('staand: rondje 0..127', '0', IntToStr(lBad));

  { een erg klein gebied geeft geen deling door nul }
  FaderTrack(Rect(0, 0, 5, 20), False, lStart, lLength);
  Check('klein gebied: lengte niet nul', 'True', BoolToStr(lLength <> 0, True));
  Check('klein gebied: waarde bestaat', 'True',
    BoolToStr(FaderValueAt(m127, 3, lStart, lLength) in [0..127], True));

  { een bereik van een waarde }
  Check('een waarde: plek is het begin', F(lStart), F(FaderPos(KnobModel(5, 5, 5), 5, lStart, lLength)));

  WriteLn(gChecks - gFails, ' van ', gChecks, ' controles goed');
  if gFails > 0 then Halt(1);
end.
