unit uByteSwap;

{$IFDEF FPC}
  {$MODE Delphi}
{$ENDIF}

{ Roland schrijft op de schijf elk paar bytes omgewisseld. Een bestand dat rechtstreeks uit een
  schijfkopie komt, moet daarom eerst worden rechtgezet; de bestanden die de VS-tools zelf
  exporteren, zijn dat al. Geen bestanden, geen UI. }

interface

uses
{$IFDEF FPC}
  SysUtils;
{$ELSE}
  System.SysUtils;
{$ENDIF}

{ Wisselt in de eerste ACount bytes van ABuf elk paar (0,1), (2,3), ... om. Een los laatste
  byte blijft staan. }
procedure SwapBytePairs(var ABuf: TBytes; ACount: Integer);

implementation

procedure SwapBytePairs(var ABuf: TBytes; ACount: Integer);
var
  lI: Integer;
  lTmp: Byte;
begin
  lI := 0;
  while lI + 1 < ACount do
  begin
    lTmp := ABuf[lI];
    ABuf[lI] := ABuf[lI + 1];
    ABuf[lI + 1] := lTmp;
    Inc(lI, 2);
  end;
end;

end.
