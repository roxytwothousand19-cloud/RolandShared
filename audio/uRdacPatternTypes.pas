unit uRdacPatternTypes;

{$IFDEF FPC}
  {$MODE Delphi}
{$ENDIF}

{ De typen waarmee de RDAC-patronen als gegevens worden beschreven. De tabellen zelf staan in
  uRdacPatternData (gegenereerd uit de C-code van Randy Gordon, zie tools\genpatterns.pl).
  Geen logica, geen UI. }

interface

const
  { Aantal samples in een RDAC-blok. }
  RDAC_BLOCK_SAMPLES = 16;
  { Een sample bestaat uit hooguit zoveel stukjes (bitvelden) uit de invoerbytes. }
  RDAC_MAX_TERMS = 3;
  { Aantal patronen per tabel (patroonnummers 0..RDAC_PATTERN_COUNT-1). }
  RDAC_PATTERN_COUNT = 64;

type
  { Een sample: de OR van maximaal drie stukjes (invoerbyte AND masker, daarna geschoven),
    dan tekenuitbreiding en bijvullen met een afrondingsbit.
    Shift > 0 is naar links, Shift < 0 naar rechts. SignBits = 0: geen tekenuitbreiding.
    RoundShift = 0: niet opschuiven; anders x := (x shl n) or (1 shl (n-1)). }
  TRdacSample = record
    Count: Byte;
    Idx: array[0..RDAC_MAX_TERMS - 1] of Byte;
    Mask: array[0..RDAC_MAX_TERMS - 1] of Byte;
    Shift: array[0..RDAC_MAX_TERMS - 1] of ShortInt;
    SignBits: Byte;
    RoundShift: Byte;
  end;

  { pkNone: patroon komt niet voor (uitvoer blijft ongewijzigd, zoals in de C-code).
    pkDecode: samples uitlezen. pkZero: 16 nullen. }
  TRdacPatternKind = (pkNone, pkDecode, pkZero);

  { Een patroon: de 16 samples en wat daarna gebeurt.
    Interp = 0 (alle 16 zijn gelezen), 2, 4 of 8 (aantal "lineaire" samples waartussen wordt
    geinterpoleerd). DoubleOdds: oneven samples (0-gebaseerd 0,2,4..) verdubbelen.
    Limit = 0 (niet begrenzen), 16 of 24 bit. }
  TRdacPattern = record
    Kind: TRdacPatternKind;
    Interp: Byte;
    Limit: Byte;
    DoubleOdds: Boolean;
    Samples: array[0..RDAC_BLOCK_SAMPLES - 1] of TRdacSample;
  end;

  TRdacPatternTable = array[0..RDAC_PATTERN_COUNT - 1] of TRdacPattern;
  PRdacPatternTable = ^TRdacPatternTable;

  { Van de eerste vier bits van byte 0 en byte 2 naar een patroonnummer. }
  TRdacPatternIndex = array[0..255] of Byte;

implementation

end.
