unit uRdacTypes;

{$IFDEF FPC}
  {$MODE Delphi}
{$ENDIF}

{ Begrippen rond Roland VS-recorders en het RDAC-formaat: de modi (hoe een audiobestand is
  opgeslagen), de modellen en wat per modus vastligt (bloklengte, bitdiepte, kanalen).
  Geen logica en geen UI. }

interface

type
  { De opslagmodi. MTP en VSR zijn 24 bit gecomprimeerd, MT1 en MT2 zijn 16 bit gecomprimeerd,
    M16 en M24 zijn onbewerkt (PCM), CDR is onbewerkt stereo. }
  TRdacMode = (rmMTP, rmVSR, rmMT1, rmMT2, rmM16, rmM24, rmCDR);

  { Clustergrootte van de schijf: bepaalt na hoeveel bytes bij MT2 en M24 opvulbytes volgen. }
  TRdacClusterSize = (csK32, csK64);

  { Het model recorder waar het bestand van komt. }
  TVsModel = (vmUnknown, vmVS1680, vmVS1880, vmVS2480, vmVS880, vmVS880EX, vmVS890, vmVS840,
    vmVS840GX);

  { Vaste eigenschappen van een modus. BlockBytes: bytes per blok van 16 samples (per kanaal).
    NativeBits: bitdiepte van het gedecodeerde geluid. Paged: na een vast aantal blokken volgen
    opvulbytes tot de clustergrens. }
  TRdacModeInfo = record
    Name: string;
    BlockBytes: Integer;
    NativeBits: Integer;
    Channels: Integer;
    Compressed: Boolean;
    Paged: Boolean;
  end;

const
  cRdacModeInfo: array[TRdacMode] of TRdacModeInfo = (
    (Name: 'MTP'; BlockBytes: 16; NativeBits: 24; Channels: 1; Compressed: True; Paged: False),
    (Name: 'VSR'; BlockBytes: 16; NativeBits: 24; Channels: 1; Compressed: True; Paged: False),
    (Name: 'MT1'; BlockBytes: 16; NativeBits: 16; Channels: 1; Compressed: True; Paged: False),
    (Name: 'MT2'; BlockBytes: 12; NativeBits: 16; Channels: 1; Compressed: True; Paged: True),
    (Name: 'M16'; BlockBytes: 32; NativeBits: 16; Channels: 1; Compressed: False; Paged: False),
    (Name: 'M24'; BlockBytes: 48; NativeBits: 24; Channels: 1; Compressed: False; Paged: True),
    (Name: 'CDR'; BlockBytes: 64; NativeBits: 16; Channels: 2; Compressed: False; Paged: False)
  );

  cVsModelNames: array[TVsModel] of string = ('Unknown', 'VS-1680', 'VS-1880', 'VS-2480',
    'VS-880', 'VS-880EX', 'VS-890', 'VS-840', 'VS-840GX');

{ Geeft de naam van een modus, bijvoorbeeld 'MTP'. }
function RdacModeName(AMode: TRdacMode): string;
{ Zoekt een modus op naam (hoofdletters maken niet uit). Geeft False als de naam onbekend is. }
function RdacModeFromName(const AName: string; out AMode: TRdacMode): Boolean;
{ Geeft de naam van een model, bijvoorbeeld 'VS-1880'. }
function VsModelName(AModel: TVsModel): string;

implementation

uses
{$IFDEF FPC}
  SysUtils;
{$ELSE}
  System.SysUtils;
{$ENDIF}

function RdacModeName(AMode: TRdacMode): string;
begin
  Result := cRdacModeInfo[AMode].Name;
end;

function RdacModeFromName(const AName: string; out AMode: TRdacMode): Boolean;
var
  lMode: TRdacMode;
begin
  Result := False;
  AMode := rmMTP;
  for lMode := Low(TRdacMode) to High(TRdacMode) do
    if SameText(cRdacModeInfo[lMode].Name, AName) then
    begin
      AMode := lMode;
      Result := True;
      Exit;
    end;
end;

function VsModelName(AModel: TVsModel): string;
begin
  Result := cVsModelNames[AModel];
end;

end.
