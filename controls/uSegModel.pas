unit uSegModel;

{$IFDEF FPC}
  {$MODE Delphi}
{$ENDIF}

{ De rekenkant van een LED-display met zeven segmenten: welke segmenten bij een teken branden en
  hoe een getal in een vast aantal cijfers wordt gezet. Geen tekenwerk en geen LCL of FMX, zodat
  het testbaar is en voor beide frameworks hetzelfde blijft.

  Een segmentmasker heeft een bit per segment:

        aaa          bit 0 = a (boven)        bit 4 = e (linksonder)
       f   b         bit 1 = b (rechtsboven)  bit 5 = f (linksboven)
       f   b         bit 2 = c (rechtsonder)  bit 6 = g (midden)
        ggg          bit 3 = d (onder)        bit 7 = punt
       e   c
       e   c
        ddd   (punt) }

interface

const
  SEG_A = $01;
  SEG_B = $02;
  SEG_C = $04;
  SEG_D = $08;
  SEG_E = $10;
  SEG_F = $20;
  SEG_G = $40;
  SEG_DP = $80;

{ Het masker van een teken: cijfers, spatie, '-', '_' en de letters die op zeven segmenten te
  maken zijn (hoofd- en kleine letters geven hetzelfde). Een teken dat niet kan geeft 0 (donker). }
function SegMask(ACh: Char): Byte;

{ Zet een getal in precies ADigits tekens. Met AZeroPad vooraan nullen ('070'), anders spaties
  ('  5'). Een negatief getal krijgt een '-' vooraan. Past het getal niet, dan staan er ADigits
  streepjes ('---'). }
function SegFormatNumber(AValue, ADigits: Integer; AZeroPad: Boolean = True): string;

{ Zet een tekst in precies ADigits tekens: links aangevuld met spaties, en te lang is links
  afgekapt (de rechterkant blijft staan). }
function SegFitText(const AText: string; ADigits: Integer): string;

implementation

uses
{$IFnDEF FPC}
  System.SysUtils;
{$ELSE}
  SysUtils;
{$ENDIF}

function SegMask(ACh: Char): Byte;
begin
  case UpCase(ACh) of
    '0', 'O': Result := SEG_A or SEG_B or SEG_C or SEG_D or SEG_E or SEG_F;
    '1': Result := SEG_B or SEG_C;
    '2', 'Z': Result := SEG_A or SEG_B or SEG_D or SEG_E or SEG_G;
    '3': Result := SEG_A or SEG_B or SEG_C or SEG_D or SEG_G;
    '4': Result := SEG_B or SEG_C or SEG_F or SEG_G;
    '5', 'S': Result := SEG_A or SEG_C or SEG_D or SEG_F or SEG_G;
    '6': Result := SEG_A or SEG_C or SEG_D or SEG_E or SEG_F or SEG_G;
    '7': Result := SEG_A or SEG_B or SEG_C;
    '8': Result := SEG_A or SEG_B or SEG_C or SEG_D or SEG_E or SEG_F or SEG_G;
    '9': Result := SEG_A or SEG_B or SEG_C or SEG_D or SEG_F or SEG_G;
    'A': Result := SEG_A or SEG_B or SEG_C or SEG_E or SEG_F or SEG_G;
    'B': Result := SEG_C or SEG_D or SEG_E or SEG_F or SEG_G;
    'C': Result := SEG_A or SEG_D or SEG_E or SEG_F;
    'D': Result := SEG_B or SEG_C or SEG_D or SEG_E or SEG_G;
    'E': Result := SEG_A or SEG_D or SEG_E or SEG_F or SEG_G;
    'F': Result := SEG_A or SEG_E or SEG_F or SEG_G;
    'G': Result := SEG_A or SEG_C or SEG_D or SEG_E or SEG_F;
    'H': Result := SEG_B or SEG_C or SEG_E or SEG_F or SEG_G;
    'I': Result := SEG_E or SEG_F;
    'J': Result := SEG_B or SEG_C or SEG_D or SEG_E;
    'L': Result := SEG_D or SEG_E or SEG_F;
    'N': Result := SEG_C or SEG_E or SEG_G;
    'P': Result := SEG_A or SEG_B or SEG_E or SEG_F or SEG_G;
    'R': Result := SEG_E or SEG_G;
    'U': Result := SEG_B or SEG_C or SEG_D or SEG_E or SEG_F;
    '-': Result := SEG_G;
    '_': Result := SEG_D;
    '.': Result := SEG_DP;
  else
    Result := 0;
  end;
end;

function SegFormatNumber(AValue, ADigits: Integer; AZeroPad: Boolean): string;
var
  lDigits: string;
  lNegative: Boolean;
  lPad, i: Integer;
begin
  if ADigits < 1 then
    Exit('');
  lNegative := AValue < 0;
  lDigits := IntToStr(Abs(AValue));
  if Length(lDigits) + Ord(lNegative) > ADigits then
  begin
    // past niet: allemaal streepjes
    SetLength(Result, ADigits);
    for i := 1 to ADigits do
      Result[i] := '-';
    Exit;
  end;
  lPad := ADigits - Length(lDigits) - Ord(lNegative);
  if AZeroPad then
  begin
    // het minteken vooraan, dan de nullen
    Result := StringOfChar('0', lPad) + lDigits;
    if lNegative then Result := '-' + Result;
  end
  else
  begin
    // de spaties vooraan, het minteken vlak voor het eerste cijfer
    Result := lDigits;
    if lNegative then Result := '-' + Result;
    Result := StringOfChar(' ', lPad) + Result;
  end;
end;

function SegFitText(const AText: string; ADigits: Integer): string;
begin
  if ADigits < 1 then
    Exit('');
  Result := AText;
  if Length(Result) > ADigits then
    Result := Copy(Result, Length(Result) - ADigits + 1, ADigits);
  while Length(Result) < ADigits do
    Result := ' ' + Result;
end;

end.
