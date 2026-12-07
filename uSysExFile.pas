unit uSysExFile;

{$IFDEF FPC}
  {$MODE Delphi}
{$ENDIF}

{ Lezen en schrijven van .syx-bestanden: achter elkaar geplakte SysEx-berichten (F0 .. F7).
  Geen MIDI-toegang en geen UI. }

interface

uses
{$IFDEF FPC}
  SysUtils, Classes, uMidiMessages;
{$ELSE}
  System.SysUtils, System.Classes, uMidiMessages;
{$ENDIF}

{ Splitst een reeks bytes in volledige SysEx-berichten. Wat buiten F0..F7 staat en een bericht
  zonder F7 worden overgeslagen. }
function SplitSysEx(const ABytes: TBytes): TMidiMessages;
{ Leest alle SysEx-berichten uit een bestand. }
function LoadSysExFile(const AFileName: string): TMidiMessages;
{ Schrijft de berichten achter elkaar in een bestand (een bestaand bestand wordt vervangen). }
procedure SaveSysExFile(const AFileName: string; const AMessages: TMidiMessages);

implementation

function SplitSysEx(const ABytes: TBytes): TMidiMessages;
var
  lI, lStart, lCount: Integer;
begin
  Result := nil;
  lCount := 0;
  lStart := -1;
  for lI := 0 to Length(ABytes) - 1 do
    if ABytes[lI] = $F0 then
      lStart := lI
    else if (ABytes[lI] = $F7) and (lStart >= 0) then
    begin
      if lCount = Length(Result) then
        SetLength(Result, lCount * 2 + 64);
      Result[lCount] := Copy(ABytes, lStart, lI - lStart + 1);
      Inc(lCount);
      lStart := -1;
    end;
  SetLength(Result, lCount);
end;

function LoadSysExFile(const AFileName: string): TMidiMessages;
var
  lStream: TFileStream;
  lBytes: TBytes;
begin
  lStream := TFileStream.Create(AFileName, fmOpenRead or fmShareDenyWrite);
  try
    lBytes := nil;
    SetLength(lBytes, lStream.Size);
    if Length(lBytes) > 0 then
      lStream.ReadBuffer(lBytes[0], Length(lBytes));
  finally
    lStream.Free;
  end;
  Result := SplitSysEx(lBytes);
end;

procedure SaveSysExFile(const AFileName: string; const AMessages: TMidiMessages);
var
  lStream: TFileStream;
  lI: Integer;
begin
  lStream := TFileStream.Create(AFileName, fmCreate);
  try
    for lI := 0 to Length(AMessages) - 1 do
      if Length(AMessages[lI]) > 0 then
        lStream.WriteBuffer(AMessages[lI][0], Length(AMessages[lI]));
  finally
    lStream.Free;
  end;
end;

end.
