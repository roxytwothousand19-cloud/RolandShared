unit uRdacCompressed;

{$IFDEF FPC}
  {$MODE Delphi}
{$ENDIF}

{ Decodeert een blok van de gecomprimeerde RDAC-modi (MTP, MT1, MT2) naar 16 samples.
  Het patroon van het blok (de eerste vier bits van byte 0 en byte 2) bepaalt hoe de bits
  over de 16 samples zijn verdeeld; de patronen staan als gegevens in uRdacPatternData.
  Geen bestanden en geen UI. }

interface

uses
{$IFDEF FPC}
  SysUtils,
{$ELSE}
  System.SysUtils,
{$ENDIF}
  uRdacTypes, uRdacPatternTypes;

type
  { De 16 samples van een blok (bij CDR 32: links en rechts om en om). }
  TRdacSamples = array[0..2 * RDAC_BLOCK_SAMPLES - 1] of Integer;

{ Geeft de patroontabel van MTP, VSR (zelfde als MTP), MT1 of MT2. Voor andere modi nil. }
function RdacPatternTableFor(AMode: TRdacMode): PRdacPatternTable;

{ Decodeert een blok. AD0 is het laatste sample van het vorige blok (0 bij het eerste blok),
  AIn[AOffset..] het blok. Bij een patroon dat niet bestaat blijft AOut ongewijzigd,
  net als in de C-code. }
procedure RdacDecodeCompressed(const ATable: TRdacPatternTable; AD0: Integer; const AIn: TBytes;
  AOffset: Integer; var AOut: TRdacSamples);

implementation

uses
  uRdacBits, uRdacPatternData;

type
  { Een interpolatiestap: AOut[Target] := AOut[Target] + gemiddelde van A en B.
    A = -1 betekent AD0. }
  TInterpStep = record
    Target, A, B: ShortInt;
  end;

const
  { De volgorde is die van de macro's INTERPOLATE_2/_4/_8 in de C-code. }
  cInterp2: array[0..13] of TInterpStep = (
    (Target: 3; A: -1; B: 7), (Target: 1; A: -1; B: 3), (Target: 5; A: 3; B: 7),
    (Target: 11; A: 7; B: 15), (Target: 9; A: 7; B: 11), (Target: 13; A: 11; B: 15),
    (Target: 0; A: -1; B: 1), (Target: 2; A: 1; B: 3), (Target: 4; A: 3; B: 5),
    (Target: 6; A: 5; B: 7), (Target: 8; A: 7; B: 9), (Target: 10; A: 9; B: 11),
    (Target: 12; A: 11; B: 13), (Target: 14; A: 13; B: 15));
  cInterp4: array[0..11] of TInterpStep = (
    (Target: 1; A: -1; B: 3), (Target: 5; A: 3; B: 7), (Target: 9; A: 7; B: 11),
    (Target: 13; A: 11; B: 15), (Target: 0; A: -1; B: 1), (Target: 2; A: 1; B: 3),
    (Target: 4; A: 3; B: 5), (Target: 6; A: 5; B: 7), (Target: 8; A: 7; B: 9),
    (Target: 10; A: 9; B: 11), (Target: 12; A: 11; B: 13), (Target: 14; A: 13; B: 15));
  cInterp8: array[0..7] of TInterpStep = (
    (Target: 0; A: -1; B: 1), (Target: 2; A: 1; B: 3), (Target: 4; A: 3; B: 5),
    (Target: 6; A: 5; B: 7), (Target: 8; A: 7; B: 9), (Target: 10; A: 9; B: 11),
    (Target: 12; A: 11; B: 13), (Target: 14; A: 13; B: 15));

function RdacPatternTableFor(AMode: TRdacMode): PRdacPatternTable;
begin
  case AMode of
    rmMTP, rmVSR: Result := @cMtpPatterns;
    rmMT1: Result := @cMt1Patterns;
    rmMT2: Result := @cMt2Patterns;
  else
    Result := nil;
  end;
end;

{ Voert een rij interpolatiestappen uit. }
procedure RunInterp(const ASteps: array of TInterpStep; AD0: Integer; var AOut: TRdacSamples);
var
  lI, lA: Integer;
begin
  for lI := 0 to High(ASteps) do
  begin
    if ASteps[lI].A < 0 then
      lA := AD0
    else
      lA := AOut[ASteps[lI].A];
    AOut[ASteps[lI].Target] := AOut[ASteps[lI].Target] + RdacInterpolate(lA, AOut[ASteps[lI].B]);
  end;
end;

{ Leest een sample uit de bytes volgens zijn beschrijving. }
function ReadSample(const ASample: TRdacSample; const AIn: TBytes; AOffset: Integer): Integer;
var
  lT, lByte: Integer;
begin
  Result := 0;
  for lT := 0 to ASample.Count - 1 do
  begin
    lByte := AIn[AOffset + ASample.Idx[lT]] and ASample.Mask[lT];
    if ASample.Shift[lT] >= 0 then
      Result := Result or (lByte shl ASample.Shift[lT])
    else
      Result := Result or (lByte shr (-ASample.Shift[lT]));
  end;
  if ASample.SignBits > 0 then
    Result := RdacSignExtend(Result, ASample.SignBits);
  if ASample.RoundShift > 0 then
    Result := RdacShiftRound(Result, ASample.RoundShift);
end;

procedure RdacDecodeCompressed(const ATable: TRdacPatternTable; AD0: Integer; const AIn: TBytes;
  AOffset: Integer; var AOut: TRdacSamples);
var
  lIndex, lI: Integer;
  lPat: ^TRdacPattern;
begin
  lIndex := (AIn[AOffset] and $F0) or ((AIn[AOffset + 2] and $F0) shr 4);
  lPat := @ATable[cRdacPatternOf[lIndex]];
  case lPat^.Kind of
    pkNone:
      Exit;
    pkZero:
      begin
        for lI := 0 to RDAC_BLOCK_SAMPLES - 1 do
          AOut[lI] := 0;
        Exit;
      end;
  end;
  for lI := 0 to RDAC_BLOCK_SAMPLES - 1 do
    AOut[lI] := ReadSample(lPat^.Samples[lI], AIn, AOffset);
  if lPat^.DoubleOdds then
  begin
    lI := 0;
    while lI < RDAC_BLOCK_SAMPLES do
    begin
      AOut[lI] := AOut[lI] shl 1;
      Inc(lI, 2);
    end;
  end;
  case lPat^.Interp of
    2: RunInterp(cInterp2, AD0, AOut);
    4: RunInterp(cInterp4, AD0, AOut);
    8: RunInterp(cInterp8, AD0, AOut);
  end;
  if lPat^.Limit > 0 then
    for lI := 0 to RDAC_BLOCK_SAMPLES - 1 do
      AOut[lI] := RdacLimit(AOut[lI], lPat^.Limit);
end;

end.
