unit uRdacLayout;

{$IFDEF FPC}
  {$MODE Delphi}
{$ENDIF}

{ Hoe de blokken van een RDAC-bestand over de schijfclusters zijn verdeeld. Bij MT2 en M24 staat
  na een vast aantal blokken per cluster een stukje opvulling. Alleen rekenwerk, geen bestanden. }

interface

uses
  uRdacTypes;

{ Bytes per cluster (pagina): 32768 of 65536. }
function RdacPageBytes(ACluster: TRdacClusterSize): Integer;
{ Aantal blokken per pagina bij MT2 en M24; 0 bij modi zonder opvulling. }
function RdacBlocksPerPage(AMode: TRdacMode; ACluster: TRdacClusterSize): Integer;
{ Aantal opvulbytes aan het eind van elke pagina (0 bij modi zonder opvulling). }
function RdacPadBytes(AMode: TRdacMode; ACluster: TRdacClusterSize): Integer;
{ Aantal volledige blokken in een bestand van AFileSize bytes. Een restje dat geen blok meer
  vult, valt af. }
function RdacTotalBlocks(AMode: TRdacMode; AFileSize: Int64; ACluster: TRdacClusterSize): Int64;

implementation

function RdacPageBytes(ACluster: TRdacClusterSize): Integer;
begin
  if ACluster = csK64 then
    Result := 65536
  else
    Result := 32768;
end;

function RdacBlocksPerPage(AMode: TRdacMode; ACluster: TRdacClusterSize): Integer;
begin
  if not cRdacModeInfo[AMode].Paged then
    Result := 0
  else if ACluster = csK64 then
    { Zoals in de C-code: tweemaal het aantal van 32K (5460 en 1364), niet 65536 div bloklengte. }
    Result := 2 * (32768 div cRdacModeInfo[AMode].BlockBytes)
  else
    Result := 32768 div cRdacModeInfo[AMode].BlockBytes;
end;

function RdacPadBytes(AMode: TRdacMode; ACluster: TRdacClusterSize): Integer;
begin
  if not cRdacModeInfo[AMode].Paged then
    Result := 0
  else
    Result := RdacPageBytes(ACluster) - RdacBlocksPerPage(AMode, ACluster) *
      cRdacModeInfo[AMode].BlockBytes;
end;

function RdacTotalBlocks(AMode: TRdacMode; AFileSize: Int64; ACluster: TRdacClusterSize): Int64;
var
  lPage: Int64;
  lPerPage: Integer;
begin
  if not cRdacModeInfo[AMode].Paged then
  begin
    Result := AFileSize div cRdacModeInfo[AMode].BlockBytes;
    Exit;
  end;
  lPage := RdacPageBytes(ACluster);
  lPerPage := RdacBlocksPerPage(AMode, ACluster);
  Result := (AFileSize div lPage) * lPerPage + (AFileSize mod lPage) div cRdacModeInfo[AMode].BlockBytes;
end;

end.
