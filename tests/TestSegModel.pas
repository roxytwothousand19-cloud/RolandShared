program TestSegModel;

{$MODE Delphi}
{$APPTYPE CONSOLE}

{ Controleert de rekenkant van de LED-display (uSegModel). Bouwen met FPC, vanuit deze map:
    fpc -Fu..\controls -FE..\.build -FU..\.build TestSegModel.pas }

uses
  SysUtils, uSegModel;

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
    WriteLn('  verwacht: [', AExpected, ']');
    WriteLn('  gekregen: [', AActual, ']');
  end;
end;

function M(ACh: Char): string;
begin
  Result := IntToHex(SegMask(ACh), 2);
end;

var
  i: Integer;
  lAllDistinct: Boolean;
begin
  { de cijfers }
  Check('0', '3F', M('0'));
  Check('1', '06', M('1'));
  Check('2', '5B', M('2'));
  Check('3', '4F', M('3'));
  Check('4', '66', M('4'));
  Check('5', '6D', M('5'));
  Check('6', '7D', M('6'));
  Check('7', '07', M('7'));
  Check('8', '7F', M('8'));
  Check('9', '6F', M('9'));

  { cijfers zijn allemaal verschillend }
  lAllDistinct := True;
  for i := Ord('0') to Ord('8') do
    if SegMask(Chr(i)) = SegMask(Chr(i + 1)) then lAllDistinct := False;
  Check('cijfers verschillen', 'True', BoolToStr(lAllDistinct, True));

  { overig }
  Check('spatie is donker', '00', M(' '));
  Check('min', '40', M('-'));
  Check('streepje onder', '08', M('_'));
  Check('onbekend teken is donker', '00', M('#'));
  Check('hoofd- en kleine letter hetzelfde', M('L'), M('l'));
  Check('E', '79', M('E'));
  Check('L', '38', M('L'));
  Check('P', '73', M('P'));
  Check('punt', '80', M('.'));

  { een getal opmaken }
  Check('70 in 3', '070', SegFormatNumber(70, 3));
  Check('0 in 3', '000', SegFormatNumber(0, 3));
  Check('127 in 3', '127', SegFormatNumber(127, 3));
  Check('5 in 3 zonder nullen', '  5', SegFormatNumber(5, 3, False));
  Check('0 in 1', '0', SegFormatNumber(0, 1));
  Check('-5 in 3', '-05', SegFormatNumber(-5, 3));
  Check('-5 in 3 zonder nullen', ' -5', SegFormatNumber(-5, 3, False));
  Check('-63 in 3', '-63', SegFormatNumber(-63, 3));
  Check('-63 in 3 zonder nullen', '-63', SegFormatNumber(-63, 3, False));
  Check('1000 past niet', '---', SegFormatNumber(1000, 3));
  Check('-100 past niet', '---', SegFormatNumber(-100, 3));
  Check('-1 in 1 past niet', '-', SegFormatNumber(-1, 1));
  Check('10 in 1 past niet', '-', SegFormatNumber(10, 1));
  Check('5 in 0', '', SegFormatNumber(5, 0));
  Check('lengte altijd gelijk', 'True',
    BoolToStr((Length(SegFormatNumber(99999, 4)) = 4) and (Length(SegFormatNumber(-7, 4, False)) = 4), True));

  { een tekst passend maken }
  Check('kort wordt aangevuld', '  Ab', SegFitText('Ab', 4));
  Check('lang wordt links afgekapt', 'cdef', SegFitText('abcdef', 4));
  Check('precies', 'abc', SegFitText('abc', 3));
  Check('leeg', '   ', SegFitText('', 3));

  WriteLn(gChecks - gFails, ' van ', gChecks, ' controles goed');
  if gFails > 0 then Halt(1);
end.
