unit uRdacAnalyze;

{$IFDEF FPC}
  {$MODE Delphi}
{$ENDIF}

{ Raadt de opslagmodus van een RDAC-bestand uit de bytes zelf, voor als er geen SONG-bestand is.
  Idee: ontcijfer een stukje met elke kandidaat-modus. Echt geluid is glad (buurmonsters liggen
  dicht bij elkaar), een verkeerde modus geeft ruis. De score is de som van de verschillen tussen
  opeenvolgende samples gedeeld door de som van de amplitudes: laag is goed.
  Beperking: modi die alleen in schaal verschillen (MTP en MT1) zijn zo niet te scheiden. Dan
  is het resultaat niet betrouwbaar (Reliable = False). Geen bestanden en geen UI. }

interface

uses
{$IFDEF FPC}
  SysUtils,
{$ELSE}
  System.SysUtils,
{$ENDIF}
  uRdacTypes;

const
  { Hoeveel bytes van elk monster minstens nodig zijn om iets te zeggen. }
  RDAC_ANALYZE_WINDOW = 65536;

type
  { Stukjes van het bestand, elk op een veelvoud van 64 KB uit het bestand. }
  TRdacWindows = array of TBytes;

  TRdacCandidate = record
    Mode: TRdacMode;
    Swapped: Boolean;
    Score: Double;
  end;

  TRdacCandidates = array of TRdacCandidate;

  TRdacAnalysis = record
    { Alle kandidaten, de beste (laagste score) eerst. }
    Candidates: TRdacCandidates;
    Best: TRdacCandidate;
    { True als de beste duidelijk beter is dan de rest en het geluid echt glad is. }
    Reliable: Boolean;
  end;

{ De score van een enkele kandidaat over alle stukjes. Lager is gladder; 1e30 als er niets te
  meten viel. }
function RdacScoreCandidate(const AWindows: TRdacWindows; AMode: TRdacMode;
  ASwapped: Boolean): Double;

{ Beoordeelt alle modi (zonder VSR, dat net als MTP decodeert), met en zonder omgewisselde
  bytepaartjes. }
function RdacAnalyze(const AWindows: TRdacWindows): TRdacAnalysis;

implementation

uses
  uRdacCompressed, uRdacDecoder, uByteSwap;

const
  cMaxBlocks = 1024;
  cNoScore = 1E30;
  { Volgorde bij gelijke score. }
  cCandidateModes: array[0..5] of TRdacMode = (rmMTP, rmMT1, rmMT2, rmM16, rmM24, rmCDR);

{ Telt in een stukje de verschillen en amplitudes. }
procedure MeasureWindow(const AWindow: TBytes; AMode: TRdacMode; ASwapped: Boolean;
  var ASumDiff, ASumAbs: Double);
var
  lData: TBytes;
  lDecoder: TRdacDecoder;
  lOut: TRdacSamples;
  lBlocks, lBlock, lI, lCount, lStep, lPrev: Integer;
  lHavePrev: Boolean;
  lBlockBytes: Integer;
begin
  lBlockBytes := cRdacModeInfo[AMode].BlockBytes;
  lBlocks := Length(AWindow) div lBlockBytes;
  if lBlocks > cMaxBlocks then
    lBlocks := cMaxBlocks;
  if lBlocks < 2 then
    Exit;
  lData := Copy(AWindow, 0, Length(AWindow));
  if ASwapped then
    SwapBytePairs(lData, Length(lData));
  FillChar(lOut, SizeOf(lOut), 0);
  lDecoder := TRdacDecoder.Create(AMode);
  try
    lHavePrev := False;
    lPrev := 0;
    for lBlock := 0 to lBlocks - 1 do
    begin
      lCount := lDecoder.DecodeBlock(lData, lBlock * lBlockBytes, lOut);
      { Bij stereo alleen het linkerkanaal. }
      lStep := lCount div 16;
      lI := 0;
      while lI < lCount do
      begin
        if lHavePrev then
          ASumDiff := ASumDiff + Abs(lOut[lI] - lPrev);
        ASumAbs := ASumAbs + Abs(lOut[lI]);
        lPrev := lOut[lI];
        lHavePrev := True;
        Inc(lI, lStep);
      end;
    end;
  finally
    lDecoder.Free;
  end;
end;

function RdacScoreCandidate(const AWindows: TRdacWindows; AMode: TRdacMode;
  ASwapped: Boolean): Double;
var
  lI: Integer;
  lDiff, lAbs: Double;
begin
  lDiff := 0;
  lAbs := 0;
  for lI := 0 to High(AWindows) do
    MeasureWindow(AWindows[lI], AMode, ASwapped, lDiff, lAbs);
  if lAbs < 16 then
    Result := cNoScore
  else
    Result := lDiff / lAbs;
end;

function RdacAnalyze(const AWindows: TRdacWindows): TRdacAnalysis;
var
  lM, lI, lJ, lCount: Integer;
  lSwap: Boolean;
  lTmp: TRdacCandidate;
begin
  Result.Candidates := nil;
  lCount := 0;
  SetLength(Result.Candidates, Length(cCandidateModes) * 2);
  for lM := 0 to High(cCandidateModes) do
    for lSwap := False to True do
    begin
      Result.Candidates[lCount].Mode := cCandidateModes[lM];
      Result.Candidates[lCount].Swapped := lSwap;
      Result.Candidates[lCount].Score := RdacScoreCandidate(AWindows, cCandidateModes[lM], lSwap);
      Inc(lCount);
    end;
  { Stabiel sorteren: bij gelijke score blijft de volgorde van de lijst. }
  for lI := 1 to lCount - 1 do
  begin
    lTmp := Result.Candidates[lI];
    lJ := lI - 1;
    while (lJ >= 0) and (Result.Candidates[lJ].Score > lTmp.Score) do
    begin
      Result.Candidates[lJ + 1] := Result.Candidates[lJ];
      Dec(lJ);
    end;
    Result.Candidates[lJ + 1] := lTmp;
  end;
  Result.Best := Result.Candidates[0];
  Result.Reliable := (Result.Best.Score < 0.6) and
    (Result.Candidates[1].Score >= Result.Best.Score * 1.5 + 0.02);
end;

end.
