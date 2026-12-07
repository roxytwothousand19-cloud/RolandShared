program TestRolandBulk;

{$MODE Delphi}
{$APPTYPE CONSOLE}

{ Controleert uMidiMessages, uSysExFile, uRolandBulk en uRolandBulkTransfer. }

uses
  SysUtils, uRolandSysEx, uMidiMessages, uSysExFile, uRolandBulk, uRolandBulkTransfer;

var
  Passed: Integer = 0;
  Failed: Integer = 0;

procedure Check(ACondition: Boolean; const AName: string);
begin
  if ACondition then
    Inc(Passed)
  else
  begin
    Inc(Failed);
    WriteLn('MISLUKT: ', AName);
  end;
end;

function Hex(const ABytes: TBytes): string;
var
  lI: Integer;
begin
  Result := '';
  for lI := 0 to Length(ABytes) - 1 do
    Result := Result + IntToHex(ABytes[lI], 2) + ' ';
  Result := Trim(Result);
end;

procedure TestMessages;
var
  lMsgs: TMidiMessages;
  lDecoder: TMidiNrpnDecoder;
  lChannel, lMsb, lLsb, lValue, lI: Integer;
  lFound: Boolean;
begin
  Check(Hex(MidiNoteOn(10, 36, 100)) = '99 24 64', 'note on');
  Check(Hex(MidiNoteOff(1, 36)) = '90 24 00', 'note off');
  Check(Hex(MidiControlChange(16, 7, 300)) = 'BF 07 7F', 'cc begrensd');
  Check(Hex(MidiProgramChange(2, 5)) = 'C1 05', 'program change');
  lMsgs := MidiBankProgram(10, 81, 0, 3);
  Check((Length(lMsgs) = 3) and (Hex(lMsgs[0]) = 'B9 00 51') and (Hex(lMsgs[1]) = 'B9 20 00') and
    (Hex(lMsgs[2]) = 'C9 03'), 'bank en program');
  Check((Hex(MidiStart) = 'FA') and (Hex(MidiStop) = 'FC') and (Hex(MidiSongSelect(4)) = 'F3 04'),
    'systeemberichten');

  lDecoder := TMidiNrpnDecoder.Create;
  try
    lMsgs := MidiNrpn(10, $15, 36, 80);
    lFound := False;
    for lI := 0 to High(lMsgs) do
      lFound := lDecoder.Feed(lMsgs[lI], lChannel, lMsb, lLsb, lValue);
    Check(lFound and (lChannel = 10) and (lMsb = $15) and (lLsb = 36) and (lValue = 80),
      'NRPN teruglezen');
    Check(not lDecoder.Feed(MidiControlChange(1, 6, 10), lChannel, lMsb, lLsb, lValue),
      'data entry zonder NRPN');
    lDecoder.Feed(MidiControlChange(10, 101, 0), lChannel, lMsb, lLsb, lValue);
    Check(not lDecoder.Feed(MidiControlChange(10, 6, 10), lChannel, lMsb, lLsb, lValue),
      'RPN heft NRPN op');
  finally
    lDecoder.Free;
  end;
end;

procedure TestSplit;
var
  lBytes: TBytes;
  lMsgs: TMidiMessages;
  lData: array[0..9] of Byte = ($00, $F0, $01, $F7, $F0, $02, $03, $F7, $F0, $04);
  lI: Integer;
begin
  SetLength(lBytes, Length(lData));
  for lI := 0 to High(lData) do
    lBytes[lI] := lData[lI];
  lMsgs := SplitSysEx(lBytes);
  Check((Length(lMsgs) = 2) and (Hex(lMsgs[0]) = 'F0 01 F7') and (Hex(lMsgs[1]) = 'F0 02 03 F7'),
    'splitsen, rommel en half bericht overgeslagen');
end;

procedure TestBulk;
var
  lProfile: TRolandProfile;
  lA, lB: TRolandBulkDump;
  lDiffs: TRolandBulkDiffs;
  lFile: string;
  lIgnored, lAddress: Integer;
  lDevice: Byte;
  lData: TBytes;
  lBad: TBytes;
begin
  lProfile := RolandProfile([$00, $13], 4);
  lA := TRolandBulkDump.Create(lProfile);
  lB := TRolandBulkDump.Create(lProfile);
  try
    Check(lA.AddMessage(BuildDT1(lProfile, $10, 0, [1, 2, 3])), 'DT1 toevoegen');
    Check(lA.AddMessage(BuildDT1(lProfile, $10, 200, [4, 5])), 'tweede DT1');
    Check(not lA.AddMessage(BuildRQ1(lProfile, $10, 0, 1)), 'RQ1 geweigerd');
    lBad := BuildDT1(lProfile, $10, 0, [1]);
    lBad[High(lBad) - 1] := lBad[High(lBad) - 1] xor 1;
    Check(not lA.AddMessage(lBad), 'foute checksum geweigerd');
    Check((lA.PacketCount = 2) and (lA.ByteCount = 5), 'aantallen');
    Check((lA.ByteAddress(2) = 2) and (lA.ByteAddress(3) = 200) and (lA.ByteValue(4) = 5),
      'doorlopende index');
    Check((lA.IndexOfAddress(201) = 4) and (lA.IndexOfAddress(100) = -1), 'zoeken op adres');
    Check((lA.BytesInRange(0, 128) = 3) and (lA.BytesInRange(2, 199) = 2), 'bytes in bereik');
    Check(lA.MessageFor(0, $11)[2] = $11, 'device-ID bij versturen');
    Check(ParseDT1(lProfile, lA.MessageFor(0, $11), lDevice, lAddress, lData),
      'checksum blijft geldig met ander device-ID');

    lB.AddMessage(BuildDT1(lProfile, $10, 0, [1, 2, 3]));
    lB.AddMessage(BuildDT1(lProfile, $10, 200, [4, 5]));
    Check(Length(lA.Diff(lB)) = 0, 'gelijke dumps');
    Check(not lA.Modified, 'nog niet gewijzigd');
    lA.SetByteValue(3, 99);
    Check(lA.Modified and (lA.ByteValue(3) = 99), 'byte wijzigen');
    Check(ParseDT1(lProfile, lA.MessageFor(1, $10), lDevice, lAddress, lData) and (lData[0] = 99),
      'checksum opnieuw berekend');
    lDiffs := lA.Diff(lB);
    Check((Length(lDiffs) = 1) and (lDiffs[0].Address = 200) and (lDiffs[0].OldValue = 4) and
      (lDiffs[0].NewValue = 99), 'verschil gevonden');
    lB.AddMessage(BuildDT1(lProfile, $10, 300, [7]));
    lDiffs := lA.Diff(lB);
    Check((Length(lDiffs) = 2) and (lDiffs[1].Address = 300) and (lDiffs[1].NewValue = -1),
      'adres dat ontbreekt');

    lFile := GetTempDir(False) + 'testrolandbulk.syx';
    lA.SaveToFile(lFile);
    Check(not lA.Modified, 'na opslaan niet meer gewijzigd');
    lB.LoadFromFile(lFile, lIgnored);
    Check((lIgnored = 0) and (lB.ByteCount = 5) and (Length(lA.Diff(lB)) = 0), 'opslaan en laden');
    SysUtils.DeleteFile(lFile);
  finally
    lB.Free;
    lA.Free;
  end;
end;

procedure TestTransfer;
var
  lProfile: TRolandProfile;
  lDump: TRolandBulkDump;
  lReceiver: TRolandBulkReceiver;
  lSender: TRolandBulkSender;
  lMsg: TBytes;
begin
  lProfile := RolandProfile([$00, $13], 4);
  lDump := TRolandBulkDump.Create(lProfile);
  lReceiver := TRolandBulkReceiver.Create(lDump);
  lSender := TRolandBulkSender.Create;
  try
    lReceiver.Start(1000, 3000, 2000);
    Check(not lReceiver.Poll(3999) and lReceiver.Busy, 'wacht');
    Check(lReceiver.Poll(4000) and (lReceiver.State = rrNoAnswer), 'geen antwoord');
    Check(not lReceiver.Feed(BuildDT1(lProfile, $10, 0, [1]), 4001), 'niet luisterend');
    lReceiver.Start(5000);
    Check(not lReceiver.Poll(999999), 'zonder tijdslimiet blijft wachten');
    Check(lReceiver.Feed(BuildDT1(lProfile, $10, 0, [1]), 6000), 'ontvangen');
    lReceiver.Feed(BuildDT1(lProfile, $10, 1, [2]), 6100);
    Check(not lReceiver.Poll(8099), 'nog niet stil genoeg');
    Check(lReceiver.Poll(8100) and (lReceiver.State = rrDone), 'klaar');

    lSender.Start(lDump, $12, 40);
    Check(lSender.Next(0, lMsg) and (lMsg[2] = $12), 'eerste meteen');
    Check(not lSender.Next(39, lMsg), 'tussentijd');
    Check(lSender.Next(40, lMsg) and not lSender.Active and (lSender.Sent = 2), 'laatste');
    Check(not lSender.Next(1000, lMsg), 'niets meer');
  finally
    lSender.Free;
    lReceiver.Free;
    lDump.Free;
  end;
end;

begin
  TestMessages;
  TestSplit;
  TestBulk;
  TestTransfer;
  WriteLn(Passed, ' geslaagd, ', Failed, ' mislukt');
  if Failed > 0 then
    Halt(1);
end.
