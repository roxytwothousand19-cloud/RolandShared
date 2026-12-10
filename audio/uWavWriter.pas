unit uWavWriter;

{$IFDEF FPC}
  {$MODE Delphi}
{$ENDIF}

{ Een standaard PCM-WAV-header maken en samples als little-endian bytes inpakken (met omzetten
  tussen 16 en 24 bit). Werkt op gewone arrays en bytes: geen bestanden, geen UI. }

interface

uses
{$IFDEF FPC}
  SysUtils;
{$ELSE}
  System.SysUtils;
{$ENDIF}

const
  { Een WAV-bestand kan met de gewone header niet meer dan dit aantal databytes bevatten. }
  WAV_MAX_DATA_BYTES = Int64($FFFFFFFF) - 36;
  WAV_HEADER_BYTES = 44;

{ Bouwt de 44 bytes van een standaard PCM-header ("RIFF", "fmt " met 16 bytes, "data").
  AFrames is het aantal samples per kanaal, ABits 16 of 24. Geeft een exception als de data
  niet in een gewone WAV past. }
function WavHeader(AFrames: Int64; ASampleRate, ABits, AChannels: Integer): TBytes;

{ Het aantal databytes bij AFrames frames. }
function WavDataBytes(AFrames: Int64; ABits, AChannels: Integer): Int64;

{ Pakt de eerste ACount samples in als little-endian bytes met ADstBits (16 of 24) bit in ABuf
  vanaf APos, en zet APos achter het laatste geschreven byte. ASrcBits (16 of 24) is de
  bitdiepte van de samples: 24 naar 16 laat de laagste byte vallen, 16 naar 24 vult met 0.
  Bij stereo staan links en rechts al om en om in ASamples. }
procedure WavPackSamples(const ASamples: array of Integer; ACount, ASrcBits, ADstBits: Integer;
  var ABuf: TBytes; var APos: Integer);

implementation

procedure PutWord(var ABuf: TBytes; APos: Integer; AValue: Integer);
begin
  ABuf[APos] := AValue and $FF;
  ABuf[APos + 1] := (AValue shr 8) and $FF;
end;

procedure PutDWord(var ABuf: TBytes; APos: Integer; AValue: Int64);
begin
  ABuf[APos] := AValue and $FF;
  ABuf[APos + 1] := (AValue shr 8) and $FF;
  ABuf[APos + 2] := (AValue shr 16) and $FF;
  ABuf[APos + 3] := (AValue shr 24) and $FF;
end;

procedure PutTag(var ABuf: TBytes; APos: Integer; const ATag: string);
var
  lI: Integer;
begin
  for lI := 1 to 4 do
    ABuf[APos + lI - 1] := Ord(ATag[lI]);
end;

function WavDataBytes(AFrames: Int64; ABits, AChannels: Integer): Int64;
begin
  Result := AFrames * (ABits div 8) * AChannels;
end;

function WavHeader(AFrames: Int64; ASampleRate, ABits, AChannels: Integer): TBytes;
var
  lData: Int64;
  lBlockAlign: Integer;
begin
  Result := nil;
  if (ABits <> 16) and (ABits <> 24) then
    raise Exception.CreateFmt('Unsupported bit depth: %d', [ABits]);
  lData := WavDataBytes(AFrames, ABits, AChannels);
  if lData > WAV_MAX_DATA_BYTES then
    raise Exception.Create('The audio is too long for a WAV file (limit 4 GB).');
  lBlockAlign := (ABits div 8) * AChannels;
  SetLength(Result, WAV_HEADER_BYTES);
  PutTag(Result, 0, 'RIFF');
  PutDWord(Result, 4, lData + 36);
  PutTag(Result, 8, 'WAVE');
  PutTag(Result, 12, 'fmt ');
  PutDWord(Result, 16, 16);
  PutWord(Result, 20, 1);
  PutWord(Result, 22, AChannels);
  PutDWord(Result, 24, ASampleRate);
  PutDWord(Result, 28, Int64(ASampleRate) * lBlockAlign);
  PutWord(Result, 32, lBlockAlign);
  PutWord(Result, 34, ABits);
  PutTag(Result, 36, 'data');
  PutDWord(Result, 40, lData);
end;

procedure WavPackSamples(const ASamples: array of Integer; ACount, ASrcBits, ADstBits: Integer;
  var ABuf: TBytes; var APos: Integer);
var
  lI, lV: Integer;
begin
  for lI := 0 to ACount - 1 do
  begin
    lV := ASamples[lI];
    if ASrcBits = 16 then
      lV := lV shl 8;           { naar 24 bit: laagste byte 0 }
    { lV is nu een 24-bit sample }
    if ADstBits = 24 then
    begin
      ABuf[APos] := lV and $FF;
      ABuf[APos + 1] := (lV shr 8) and $FF;
      ABuf[APos + 2] := (lV shr 16) and $FF;
      Inc(APos, 3);
    end
    else
    begin
      ABuf[APos] := (lV shr 8) and $FF;
      ABuf[APos + 1] := (lV shr 16) and $FF;
      Inc(APos, 2);
    end;
  end;
end;

end.
