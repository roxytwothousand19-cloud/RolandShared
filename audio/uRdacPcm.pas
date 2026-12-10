unit uRdacPcm;

{$IFDEF FPC}
  {$MODE Delphi}
{$ENDIF}

{ Decodeert een blok van de onbewerkte (PCM) modi M16, M24 en CDR. Geen bestanden en geen UI. }

interface

uses
{$IFDEF FPC}
  SysUtils,
{$ELSE}
  System.SysUtils,
{$ENDIF}
  uRdacCompressed;

{ M16: 32 bytes, 16 samples van 16 bit, big-endian. }
procedure RdacDecodeM16(const AIn: TBytes; AOffset: Integer; var AOut: TRdacSamples);
{ M24: 48 bytes, 16 samples van 24 bit, big-endian. }
procedure RdacDecodeM24(const AIn: TBytes; AOffset: Integer; var AOut: TRdacSamples);
{ CDR: 64 bytes, 16 stereoparen van 16 bit, little-endian. AOut krijgt links en rechts om en om
  (32 waarden). }
procedure RdacDecodeCdr(const AIn: TBytes; AOffset: Integer; var AOut: TRdacSamples);

implementation

uses
  uRdacBits;

procedure RdacDecodeM16(const AIn: TBytes; AOffset: Integer; var AOut: TRdacSamples);
var
  lI: Integer;
begin
  for lI := 0 to 15 do
    AOut[lI] := RdacSignExtend((AIn[AOffset + lI * 2] shl 8) or AIn[AOffset + lI * 2 + 1], 16);
end;

procedure RdacDecodeM24(const AIn: TBytes; AOffset: Integer; var AOut: TRdacSamples);
var
  lI, lP: Integer;
begin
  for lI := 0 to 15 do
  begin
    lP := AOffset + lI * 3;
    AOut[lI] := RdacSignExtend((AIn[lP] shl 16) or (AIn[lP + 1] shl 8) or AIn[lP + 2], 24);
  end;
end;

procedure RdacDecodeCdr(const AIn: TBytes; AOffset: Integer; var AOut: TRdacSamples);
var
  lI, lP: Integer;
begin
  for lI := 0 to 15 do
  begin
    lP := AOffset + lI * 4;
    AOut[lI * 2] := RdacSignExtend((AIn[lP + 1] shl 8) or AIn[lP], 16);
    AOut[lI * 2 + 1] := RdacSignExtend((AIn[lP + 3] shl 8) or AIn[lP + 2], 16);
  end;
end;

end.
