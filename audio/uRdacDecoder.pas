unit uRdacDecoder;

{$IFDEF FPC}
  {$MODE Delphi}
{$ENDIF}

{ Een decoder voor een stroom RDAC-blokken in een vaste modus. Onthoudt het laatste sample van
  het vorige blok (nodig voor de interpolatie) en kiest per modus de juiste blokdecoder.
  Geen bestanden en geen UI. }

interface

uses
{$IFDEF FPC}
  SysUtils,
{$ELSE}
  System.SysUtils,
{$ENDIF}
  uRdacTypes, uRdacPatternTypes, uRdacCompressed;

type
  TRdacDecoder = class
  private
    FMode: TRdacMode;
    FD0: Integer;
    FTable: PRdacPatternTable;
  public
    constructor Create(AMode: TRdacMode);
    { Begint opnieuw (het vorige sample is weer 0), bijvoorbeeld voor een nieuw bestand. }
    procedure Reset;
    { Decodeert een blok uit ABuf op AOffset (cRdacModeInfo[Mode].BlockBytes bytes) naar AOut.
      AOut moet van blok tot blok dezelfde variabele zijn: een patroon dat niet bestaat laat
      AOut ongewijzigd, zoals in de C-code. Geeft het aantal waarden in AOut (16, bij stereo 32). }
    function DecodeBlock(const ABuf: TBytes; AOffset: Integer; var AOut: TRdacSamples): Integer;
    property Mode: TRdacMode read FMode;
  end;

implementation

uses
  uRdacPcm;

constructor TRdacDecoder.Create(AMode: TRdacMode);
begin
  inherited Create;
  FMode := AMode;
  FTable := RdacPatternTableFor(AMode);
  FD0 := 0;
end;

procedure TRdacDecoder.Reset;
begin
  FD0 := 0;
end;

function TRdacDecoder.DecodeBlock(const ABuf: TBytes; AOffset: Integer;
  var AOut: TRdacSamples): Integer;
var
  lI: Integer;
begin
  Result := RDAC_BLOCK_SAMPLES;
  case FMode of
    rmMTP, rmMT1, rmMT2:
      begin
        RdacDecodeCompressed(FTable^, FD0, ABuf, AOffset, AOut);
        FD0 := AOut[RDAC_BLOCK_SAMPLES - 1];
      end;
    rmVSR:
      begin
        RdacDecodeCompressed(FTable^, FD0, ABuf, AOffset, AOut);
        FD0 := AOut[RDAC_BLOCK_SAMPLES - 1];
        { De VSR-modus is als MTP, maar heeft deze nabewerking nodig (uit de C-code). }
        for lI := 0 to RDAC_BLOCK_SAMPLES - 1 do
          if AOut[lI] >= 65536 then
            AOut[lI] := AOut[lI] - 65536
          else if AOut[lI] <= -65536 then
            AOut[lI] := AOut[lI] + 65536
          else
            AOut[lI] := 0;
      end;
    rmM16: RdacDecodeM16(ABuf, AOffset, AOut);
    rmM24: RdacDecodeM24(ABuf, AOffset, AOut);
    rmCDR:
      begin
        RdacDecodeCdr(ABuf, AOffset, AOut);
        Result := 2 * RDAC_BLOCK_SAMPLES;
      end;
  end;
end;

end.
