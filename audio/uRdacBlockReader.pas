unit uRdacBlockReader;

{$IFDEF FPC}
  {$MODE Delphi}
{$ENDIF}

{ Leest een RDAC-bestand blok voor blok vanaf een gekozen blok, met de opvulling van MT2 en M24 en
  omgewisselde bytepaartjes. Nodig om een stuk uit het midden van een opname te halen (V-track
  export, uVsVTrackExport).

  De gecomprimeerde modi (MTP, VSR, MT1, MT2) hebben voor elk blok het laatste sample van het
  vorige blok nodig, dus Seek decodeert daar vanaf het begin (of vanaf de huidige positie als die
  ervoor ligt) tot het gevraagde blok. Vooruit zoeken is dus goedkoop, terug zoeken begint
  opnieuw. Bij M16, M24 en CDR springt Seek meteen. Leest bestanden maar heeft geen UI. }

interface

uses
{$IFDEF FPC}
  SysUtils, Classes,
{$ELSE}
  System.SysUtils, System.Classes,
{$ENDIF}
  uRdacTypes, uRdacCompressed, uRdacDecoder, uRdacConvert;

type
  TRdacBlockReader = class
  private
    FStream: TFileStream;
    FOptions: TRdacConvertOptions;
    FInfo: TRdacModeInfo;
    FDecoder: TRdacDecoder;
    FTotal: Int64;
    FPos: Int64;
    FBuf: TBytes;
    FBufStart: Int64;
    FBufLen: Integer;
    FSamples: TRdacSamples;
    function BlockByteOffset(ABlock: Int64): Int64;
    function DecodeAt(ABlock: Int64; out ACount: Integer): Boolean;
  public
    { Opent AFileName met de modus, clustergrootte en bytevolgorde uit AOptions. Geeft een
      exception als het bestand niet te openen is. }
    constructor Create(const AFileName: string; const AOptions: TRdacConvertOptions);
    destructor Destroy; override;
    { Zet de leespositie op blok ABlock (vanaf 0). Voorbij het eind is toegestaan: ReadBlock
      geeft dan False. }
    procedure Seek(ABlock: Int64);
    { Decodeert het blok op de leespositie naar AOut en schuift een blok op. ACount is het aantal
      waarden (16, bij stereo 32). Geeft False (en ACount = 0) aan het eind van het bestand. }
    function ReadBlock(var AOut: TRdacSamples; out ACount: Integer): Boolean;
    { Aantal volledige blokken in het bestand. }
    property TotalBlocks: Int64 read FTotal;
    { Het blok dat ReadBlock hierna geeft. }
    property Position: Int64 read FPos;
  end;

implementation

uses
  uRdacLayout, uByteSwap;

const
  { Grootte van de leesbuffer: een veelvoud van beide clustergroottes. }
  cBufBytes = 65536;

constructor TRdacBlockReader.Create(const AFileName: string; const AOptions: TRdacConvertOptions);
begin
  inherited Create;
  FOptions := AOptions;
  FInfo := cRdacModeInfo[AOptions.Mode];
  FStream := TFileStream.Create(AFileName, fmOpenRead or fmShareDenyNone);
  FTotal := RdacTotalBlocks(AOptions.Mode, FStream.Size, AOptions.Cluster);
  FDecoder := TRdacDecoder.Create(AOptions.Mode);
  SetLength(FBuf, cBufBytes);
  FBufStart := -1;
  FBufLen := 0;
  FPos := 0;
  FillChar(FSamples, SizeOf(FSamples), 0);
end;

destructor TRdacBlockReader.Destroy;
begin
  FDecoder.Free;
  FStream.Free;
  inherited Destroy;
end;

function TRdacBlockReader.BlockByteOffset(ABlock: Int64): Int64;
var
  lPerPage: Integer;
begin
  if FInfo.Paged then
  begin
    lPerPage := RdacBlocksPerPage(FOptions.Mode, FOptions.Cluster);
    Result := (ABlock div lPerPage) * RdacPageBytes(FOptions.Cluster) +
      (ABlock mod lPerPage) * FInfo.BlockBytes;
  end
  else
    Result := ABlock * FInfo.BlockBytes;
end;

{ Decodeert blok ABlock met de decoder (die de toestand van het vorige blok moet hebben). Laadt de
  buffer opnieuw als het blok er niet helemaal in staat; de buffer begint op het blok zelf, dat
  altijd op een even byte staat, zodat het omwisselen van paartjes klopt. }
function TRdacBlockReader.DecodeAt(ABlock: Int64; out ACount: Integer): Boolean;
var
  lOffset: Int64;
begin
  ACount := 0;
  Result := False;
  if (ABlock < 0) or (ABlock >= FTotal) then
    Exit;
  lOffset := BlockByteOffset(ABlock);
  if (FBufStart < 0) or (lOffset < FBufStart) or
    (lOffset + FInfo.BlockBytes > FBufStart + FBufLen) then
  begin
    FStream.Position := lOffset;
    FBufLen := FStream.Read(FBuf[0], cBufBytes);
    FBufStart := lOffset;
    if FOptions.Swapped then
      SwapBytePairs(FBuf, FBufLen);
    if FBufLen < FInfo.BlockBytes then
      Exit;
  end;
  ACount := FDecoder.DecodeBlock(FBuf, Integer(lOffset - FBufStart), FSamples);
  Result := True;
end;

procedure TRdacBlockReader.Seek(ABlock: Int64);
var
  lCount: Integer;
begin
  if ABlock < 0 then
    ABlock := 0;
  if not FInfo.Compressed then
  begin
    FPos := ABlock;
    Exit;
  end;
  if ABlock < FPos then
  begin
    FDecoder.Reset;
    FillChar(FSamples, SizeOf(FSamples), 0);
    FPos := 0;
  end;
  if ABlock > FTotal then
    ABlock := FTotal;
  while FPos < ABlock do
  begin
    DecodeAt(FPos, lCount);
    Inc(FPos);
  end;
end;

function TRdacBlockReader.ReadBlock(var AOut: TRdacSamples; out ACount: Integer): Boolean;
begin
  Result := DecodeAt(FPos, ACount);
  if Result then
  begin
    AOut := FSamples;
    Inc(FPos);
  end;
end;

end.
