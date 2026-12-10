unit uRdacConvert;

{$IFDEF FPC}
  {$MODE Delphi}
{$ENDIF}

{ Zet een RDAC-bestand om naar een WAV-bestand: leest in blokken, decodeert en schrijft.
  Bestandstoegang en voortgang; de beslissingen (welke modus) komen van de aanroeper,
  bijvoorbeeld uit uRdacDetect. Geen UI. }

interface

uses
{$IFDEF FPC}
  SysUtils, Classes,
{$ELSE}
  System.SysUtils, System.Classes,
{$ENDIF}
  uRdacTypes;

type
  { Meldt de voortgang (0..1). Zet ACancel op True om te stoppen. }
  TRdacProgressEvent = procedure(AFraction: Double; var ACancel: Boolean) of object;

  TRdacConvertOptions = record
    Mode: TRdacMode;
    SampleRate: Integer;
    { Bitdiepte van het WAV-bestand: 16 of 24. }
    BitDepth: Integer;
    Cluster: TRdacClusterSize;
    { Bytepaartjes eerst omwisselen (bestand rechtstreeks van een schijfkopie). }
    Swapped: Boolean;
  end;

  TRdacConvertResult = record
    { Aantal omgezette blokken van 16 samples per kanaal. }
    Blocks: Int64;
    Frames: Int64;
    OutputBytes: Int64;
    Cancelled: Boolean;
  end;

{ Standaardopties voor een modus: 44100 Hz, de eigen bitdiepte van de modus, 32K-clusters. }
function RdacDefaultOptions(AMode: TRdacMode): TRdacConvertOptions;

{ Zet AInFile om naar AOutFile (een bestaand bestand wordt vervangen). Bij annuleren wordt het
  halve uitvoerbestand verwijderd. Geeft een exception als een bestand niet te openen is. }
function ConvertRdacFile(const AInFile, AOutFile: string; const AOptions: TRdacConvertOptions;
  AProgress: TRdacProgressEvent = nil): TRdacConvertResult;

implementation

uses
  uRdacCompressed, uRdacDecoder, uRdacLayout, uWavWriter, uByteSwap;

const
  { Blokken per leesronde bij modi zonder opvulling. }
  cChunkBlocks = 4096;

function RdacDefaultOptions(AMode: TRdacMode): TRdacConvertOptions;
begin
  Result.Mode := AMode;
  Result.SampleRate := 44100;
  Result.BitDepth := cRdacModeInfo[AMode].NativeBits;
  Result.Cluster := csK32;
  Result.Swapped := False;
end;

function ConvertRdacFile(const AInFile, AOutFile: string; const AOptions: TRdacConvertOptions;
  AProgress: TRdacProgressEvent): TRdacConvertResult;
var
  lInfo: TRdacModeInfo;
  lIn, lOut: TFileStream;
  lDecoder: TRdacDecoder;
  lSamples: TRdacSamples;
  lTotalBlocks, lDone: Int64;
  lUnitBytes, lUnitBlocks, lRead, lBlocks, lI, lCount, lPos: Integer;
  lInBuf, lOutBuf, lHeader: TBytes;
  lCancel: Boolean;
begin
  if (AOptions.BitDepth <> 16) and (AOptions.BitDepth <> 24) then
    raise Exception.CreateFmt('Unsupported bit depth: %d', [AOptions.BitDepth]);
  lInfo := cRdacModeInfo[AOptions.Mode];
  Result.Blocks := 0;
  Result.Frames := 0;
  Result.OutputBytes := 0;
  Result.Cancelled := False;

  lIn := TFileStream.Create(AInFile, fmOpenRead or fmShareDenyNone);
  try
    lTotalBlocks := RdacTotalBlocks(AOptions.Mode, lIn.Size, AOptions.Cluster);
    if lInfo.Paged then
    begin
      lUnitBytes := RdacPageBytes(AOptions.Cluster);
      lUnitBlocks := RdacBlocksPerPage(AOptions.Mode, AOptions.Cluster);
    end
    else
    begin
      lUnitBytes := cChunkBlocks * lInfo.BlockBytes;
      lUnitBlocks := cChunkBlocks;
    end;
    SetLength(lInBuf, lUnitBytes);
    SetLength(lOutBuf, lUnitBlocks * 2 * 16 * 3);

    lHeader := WavHeader(lTotalBlocks * 16, AOptions.SampleRate, AOptions.BitDepth, lInfo.Channels);
    lOut := TFileStream.Create(AOutFile, fmCreate);
    try
      lOut.WriteBuffer(lHeader[0], Length(lHeader));
      lDecoder := TRdacDecoder.Create(AOptions.Mode);
      try
        FillChar(lSamples, SizeOf(lSamples), 0);
        lDone := 0;
        lCancel := False;
        while lDone < lTotalBlocks do
        begin
          lRead := lIn.Read(lInBuf[0], lUnitBytes);
          if lRead <= 0 then
            Break;
          if AOptions.Swapped then
            SwapBytePairs(lInBuf, lRead);
          lBlocks := lRead div lInfo.BlockBytes;
          if lBlocks > lUnitBlocks then
            lBlocks := lUnitBlocks;
          if lBlocks > lTotalBlocks - lDone then
            lBlocks := lTotalBlocks - lDone;
          lPos := 0;
          for lI := 0 to lBlocks - 1 do
          begin
            lCount := lDecoder.DecodeBlock(lInBuf, lI * lInfo.BlockBytes, lSamples);
            WavPackSamples(lSamples, lCount, lInfo.NativeBits, AOptions.BitDepth, lOutBuf, lPos);
          end;
          if lPos > 0 then
            lOut.WriteBuffer(lOutBuf[0], lPos);
          Inc(lDone, lBlocks);
          if Assigned(AProgress) then
          begin
            AProgress(lDone / lTotalBlocks, lCancel);
            if lCancel then
            begin
              Result.Cancelled := True;
              Break;
            end;
          end;
        end;
        Result.Blocks := lDone;
        Result.Frames := lDone * 16;
      finally
        lDecoder.Free;
      end;
      Result.OutputBytes := lOut.Size;
    finally
      lOut.Free;
    end;
  finally
    lIn.Free;
  end;
  if Result.Cancelled then
    DeleteFile(AOutFile);
end;

end.
