program midirelay;

{$MODE Delphi}
{$APPTYPE CONSOLE}

{ Doorgeefstation voor MIDI, om te zien wat een ander programma (bijv. LogicVS) naar de
  VSR-880 stuurt. Alles wat het programma verstuurt en alles wat de VSR terugstuurt wordt
  doorgegeven EN als hex in midirelay.log geschreven.

    LogicVS  --uitgang-->  [poort A]  -->  midirelay  -->  [UR22 uit]  -->  VSR
    LogicVS  <--ingang---  [poort B]  <--  midirelay  <--  [UR22 in]   <--  VSR

  Gebruik:
    midirelay                        toont alle MIDI-poorten
    midirelay <A> <B> [<hardware>]   <A>, <B>, <hardware> = (een deel van) de poortnamen
                                     hardware is standaard "UR22"
  MTC (F1) en MIDI clock (F8) worden wel doorgegeven maar niet gelogd (te veel regels). }

uses
  SysUtils, RtMidi;

var
  GLog: TextFile;
  GStart: TDateTime;
  GMtc: Integer = 0;

procedure Log(const ADirection: string; const AMsg: TBytes);
var
  lLine: string;
  i: Integer;
begin
  lLine := FormatDateTime('hh:nn:ss.zzz', Now) + ' ' + ADirection;
  for i := 0 to Length(AMsg) - 1 do
    lLine := lLine + ' ' + IntToHex(AMsg[i], 2);
  WriteLn(GLog, lLine);
  Flush(GLog);
  WriteLn(lLine);
end;

procedure ListPorts;
var
  lIn: TRtMidiInput;
  lOut: TRtMidiOutput;
  i: Integer;
begin
  lIn := TRtMidiInput.Create('relay-list');
  lOut := TRtMidiOutput.Create('relay-list');
  try
    WriteLn('MIDI-ingangen:');
    for i := 0 to lIn.PortCount - 1 do
      WriteLn('  ', i, ': ', lIn.PortName(i));
    WriteLn('MIDI-uitgangen:');
    for i := 0 to lOut.PortCount - 1 do
      WriteLn('  ', i, ': ', lOut.PortName(i));
  finally
    lOut.Free;
    lIn.Free;
  end;
end;

procedure Relay(const APartA, APartB, AHw: string);
var
  lInA, lInHw: TRtMidiInput;
  lOutHw, lOutB: TRtMidiOutput;
  lMsg: TBytes;
  lStamp: Double;
  lIdx: Integer;
  lBusy: Boolean;

  procedure Forward(AOut: TRtMidiOutput; const ADir: string);
  var
    lArr: array of Byte;
    j: Integer;
  begin
    if (lMsg[0] = $F1) or (lMsg[0] = $F8) then
      Inc(GMtc)
    else
      Log(ADir, lMsg);
    SetLength(lArr, Length(lMsg));
    for j := 0 to Length(lMsg) - 1 do
      lArr[j] := lMsg[j];
    AOut.Send(lArr);
  end;

begin
  lInA := TRtMidiInput.Create('relay-in-a', True, True);
  lInHw := TRtMidiInput.Create('relay-in-hw', True, True);
  lOutHw := TRtMidiOutput.Create('relay-out-hw');
  lOutB := TRtMidiOutput.Create('relay-out-b');
  try
    lIdx := lInA.FindPort(APartA);
    if lIdx < 0 then begin WriteLn('Geen ingang met "', APartA, '"'); Exit; end;
    lInA.Open(lIdx, 'relay A');
    lIdx := lInHw.FindPort(AHw);
    if lIdx < 0 then begin WriteLn('Geen ingang met "', AHw, '"'); Exit; end;
    lInHw.Open(lIdx, 'relay hw in');
    lIdx := lOutHw.FindPort(AHw);
    if lIdx < 0 then begin WriteLn('Geen uitgang met "', AHw, '"'); Exit; end;
    lOutHw.Open(lIdx, 'relay hw out');
    lIdx := lOutB.FindPort(APartB);
    if lIdx < 0 then begin WriteLn('Geen uitgang met "', APartB, '"'); Exit; end;
    lOutB.Open(lIdx, 'relay B');

    WriteLn('Relay actief. Sluit dit venster (of Ctrl+C) om te stoppen. Log: midirelay.log');
    repeat
      lBusy := False;
      while lInA.GetMessage(lMsg, lStamp) do
      begin
        lBusy := True;
        Forward(lOutHw, 'LogicVS->VSR');
      end;
      while lInHw.GetMessage(lMsg, lStamp) do
      begin
        lBusy := True;
        Forward(lOutB, 'VSR->LogicVS');
      end;
      if not lBusy then
        Sleep(1);
    until False;
  finally
    lOutB.Free;
    lOutHw.Free;
    lInHw.Free;
    lInA.Free;
  end;
end;

begin
  GStart := Now;
  AssignFile(GLog, ChangeFileExt(ParamStr(0), '.log'));
  Rewrite(GLog);
  try
    if ParamCount < 2 then
    begin
      ListPorts;
      WriteLn;
      WriteLn('Gebruik: midirelay <poort A> <poort B> [hardware, standaard UR22]');
    end
    else if ParamCount >= 3 then
      Relay(ParamStr(1), ParamStr(2), ParamStr(3))
    else
      Relay(ParamStr(1), ParamStr(2), 'UR22');
  finally
    CloseFile(GLog);
  end;
end.
