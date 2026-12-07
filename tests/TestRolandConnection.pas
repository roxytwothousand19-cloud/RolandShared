program TestRolandConnection;

{$MODE Delphi}
{$APPTYPE CONSOLE}

{ Controleert uRolandConnection: poorten terugvinden, de ini en het logboek. Opent geen MIDI-poort.
    fpc -Fu.. -Fu..\rtmidi\rtmidi-dll -FE..\.build -FU..\.build TestRolandConnection.pas }

uses
  SysUtils, Classes, IniFiles, uRolandSysEx, uRolandChannel, uRolandConnection;

var
  gChecks, gFails: Integer;

procedure Check(const AName, AExpected, AActual: string);
begin
  Inc(gChecks);
  if AExpected <> AActual then
  begin
    Inc(gFails);
    WriteLn('FOUT  ', AName);
    WriteLn('  verwacht: ', AExpected);
    WriteLn('  gekregen: ', AActual);
  end;
end;

procedure TestFindPort;
var
  lPorts: TStringList;
begin
  lPorts := TStringList.Create;
  try
    lPorts.Add('Microsoft GS 0');
    lPorts.Add('Steinberg UR22-1 1');
    lPorts.Add('VSLoop-A 2');
    Check('dezelfde naam', '2', IntToStr(RolandFindPort(lPorts, 'VSLoop-A 2')));
    Check('ander volgnummer', '1', IntToStr(RolandFindPort(lPorts, 'Steinberg UR22-1 4')));
    Check('zonder volgnummer', '1', IntToStr(RolandFindPort(lPorts, 'Steinberg UR22-1')));
    Check('verdwenen poort', '-1', IntToStr(RolandFindPort(lPorts, 'USB MIDI 1')));
    Check('niets bewaard', '-1', IntToStr(RolandFindPort(lPorts, '')));
    lPorts.Clear;
    Check('geen poorten', '-1', IntToStr(RolandFindPort(lPorts, 'USB MIDI')));
  finally
    lPorts.Free;
  end;
end;

procedure TestIni;
var
  lFile, lIn, lOut: string;
  lIni: TMemIniFile;
begin
  lFile := GetTempFileName;
  lIni := TMemIniFile.Create(lFile);
  try
    RolandReadPorts(lIni, lIn, lOut);
    Check('leeg bestand', '|', lIn + '|' + lOut);
    RolandWritePorts(lIni, 'A 1', 'B 2');
    RolandReadPorts(lIni, lIn, lOut);
    Check('bewaard en gelezen', 'A 1|B 2', lIn + '|' + lOut);
    RolandWritePorts(lIni, '', 'C');
    RolandReadPorts(lIni, lIn, lOut);
    Check('een lege naam overschrijft niet', 'A 1|C', lIn + '|' + lOut);
    Check('sectie en sleutel als in de bestaande ini', 'A 1', lIni.ReadString('midi', 'in', ''));
  finally
    lIni.Free;
    DeleteFile(lFile);
  end;
end;

procedure TestLog;
var
  lLines: TStringList;
  lMsg: TBytes;
begin
  lLines := TStringList.Create;
  try
    SetLength(lMsg, 2);
    lMsg[0] := $F0;
    lMsg[1] := $F7;
    RolandLogMidi(lLines, True, lMsg, 2);
    RolandLogMidi(lLines, False, lMsg, 2);
    Check('verstuurd en ontvangen', 'TX F0 F7|RX F0 F7', lLines[0] + '|' + lLines[1]);
    RolandLogMidi(lLines, True, lMsg, 2);
    Check('hooguit het maximum', '2 RX F0 F7', IntToStr(lLines.Count) + ' ' + lLines[0]);
  finally
    lLines.Free;
  end;
end;

procedure TestConnectWithoutPorts;
var
  lChannel: TRolandChannel;
begin
  lChannel := TRolandChannel.Create(RolandProfile([$00, $15], 3), $10, 25, 'Test');
  try
    Check('geen poort gekozen', 'False', BoolToStr(RolandConnect(lChannel, '', ''), True));
    Check('alleen een ingang', 'False', BoolToStr(RolandConnect(lChannel, 'X', ''), True));
    Check('en niets open', 'False', BoolToStr(lChannel.Connected, True));
  finally
    lChannel.Free;
  end;
end;

begin
  TestFindPort;
  TestIni;
  TestLog;
  TestConnectWithoutPorts;
  WriteLn(gChecks - gFails, ' van ', gChecks, ' controles goed');
  if gFails > 0 then
    Halt(1);
end.
