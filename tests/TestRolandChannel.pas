program TestRolandChannel;

{$MODE Delphi}
{$APPTYPE CONSOLE}

{ Controleert uRolandChannel: de wachtrij (zonder MIDI) en, als er een virtuele MIDI-poort is die
  terugstuurt (VSLoop-A, VSLoop-B of loopMIDI), het echte verzenden en ontvangen. Bouwen met FPC,
  vanuit deze map:
    fpc -Fu.. -Fu..\rtmidi\rtmidi-dll -FE..\.build -FU..\.build TestRolandChannel.pas
  De exe staat in ..\.build; RtMidi zoekt de DLL zelf in shared\rtmidi\rtmidi-dll\Win32. }

uses
  SysUtils, Classes, uRolandSysEx, uRolandChannel;

type
  TSink = class
    Dt1Count: Integer;
    LastAddress: Integer;
    LastData: TBytes;
    TxCount, RxCount: Integer;
    procedure OnDt1(Sender: TObject; AAddress: Integer; const AData: TBytes);
    procedure OnMidi(Sender: TObject; AOutgoing: Boolean; const ABytes: TBytes);
  end;

var
  gFails: Integer = 0;
  gChecks: Integer = 0;

procedure TSink.OnDt1(Sender: TObject; AAddress: Integer; const AData: TBytes);
begin
  Inc(Dt1Count);
  LastAddress := AAddress;
  LastData := Copy(AData);
end;

procedure TSink.OnMidi(Sender: TObject; AOutgoing: Boolean; const ABytes: TBytes);
begin
  if AOutgoing then Inc(TxCount) else Inc(RxCount);
end;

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

function Hex(const ABytes: TBytes): string;
var
  i: Integer;
begin
  Result := '';
  for i := 0 to High(ABytes) do
  begin
    if i > 0 then Result := Result + ' ';
    Result := Result + IntToHex(ABytes[i], 2);
  end;
end;

function B(const AValues: array of Byte): TBytes;
var
  i: Integer;
begin
  SetLength(Result, Length(AValues));
  for i := 0 to High(AValues) do
    Result[i] := AValues[i];
end;

{ Draait Poll tot het opgegeven aantal ms voorbij is, in stappen van 5 ms echte tijd. }
procedure Pump(AChannel: TRolandChannel; AMs: Integer);
var
  lStart: QWord;
begin
  lStart := GetTickCount64;
  while GetTickCount64 - lStart < QWord(AMs) do
  begin
    AChannel.Poll(GetTickCount64);
    Sleep(5);
  end;
end;

procedure TestQueue;
var
  q: TRolandSendQueue;
  m: TBytes;
begin
  q := TRolandSendQueue.Create(40);
  try
    q.Enqueue(B([1]));
    q.Enqueue(B([2]));
    q.Enqueue(B([3]));
    Check('poortnaam zonder volgnummer', 'Steinberg UR22-1', RolandStripPortIndex('Steinberg UR22-1 0'));
    Check('poortnaam zonder volgnummer erachter', 'Steinberg UR22-1', RolandStripPortIndex('Steinberg UR22-1'));
    Check('hex voor het log', 'F0 41 0A F7', RolandHexString(B([$F0, $41, $0A, $F7])));
    Check('hex van niets', '', RolandHexString(nil));
    Check('wachtrij: aantal', '3', IntToStr(q.Count));
    Check('t=0 eerste mag meteen', 'True 01', BoolToStr(q.TryDequeue(0, m), True) + ' ' + Hex(m));
    Check('t=10 te vroeg', 'False', BoolToStr(q.TryDequeue(10, m), True));
    Check('t=39 te vroeg', 'False', BoolToStr(q.TryDequeue(39, m), True));
    Check('t=40 tweede', 'True 02', BoolToStr(q.TryDequeue(40, m), True) + ' ' + Hex(m));
    Check('t=79 te vroeg', 'False', BoolToStr(q.TryDequeue(79, m), True));
    Check('t=80 derde', 'True 03', BoolToStr(q.TryDequeue(80, m), True) + ' ' + Hex(m));
    Check('t=200 leeg', 'False', BoolToStr(q.TryDequeue(200, m), True));
    // na een lange pauze mag het volgende bericht meteen
    q.Enqueue(B([4]));
    Check('na pauze meteen', 'True 04', BoolToStr(q.TryDequeue(1000, m), True) + ' ' + Hex(m));

    // samenvoegen op sleutel
    q.Clear;
    q.Enqueue(B([10]), 5);
    q.Enqueue(B([20]), 6);
    q.Enqueue(B([11]), 5);
    q.Enqueue(B([99]));
    q.Enqueue(B([98]));
    Check('samenvoegen: aantal', '4', IntToStr(q.Count));
    Check('samenvoegen: nieuwste waarde, oude plek', 'True 0B', BoolToStr(q.TryDequeue(5000, m), True) + ' ' + Hex(m));
    Check('samenvoegen: tweede sleutel', 'True 14', BoolToStr(q.TryDequeue(5040, m), True) + ' ' + Hex(m));
    Check('zonder sleutel niet samengevoegd 1', 'True 63', BoolToStr(q.TryDequeue(5080, m), True) + ' ' + Hex(m));
    Check('zonder sleutel niet samengevoegd 2', 'True 62', BoolToStr(q.TryDequeue(5120, m), True) + ' ' + Hex(m));

    // een leeggemaakte rij begint weer schoon
    q.Enqueue(B([1]));
    q.Clear;
    Check('clear', '0', IntToStr(q.Count));
  finally
    q.Free;
  end;
end;

procedure TestLoopback;
var
  lPorts: array[0..2] of string = ('VSLoop-A', 'VSLoop-B', 'loopMIDI');
  lProfile: TRolandProfile;
  lChannel: TRolandChannel;
  lSink: TSink;
  lIns, lOuts: TStringList;
  i: Integer;
  lPort: string;
  lAddr: Integer;
begin
  lProfile := RolandProfile([$00, $03], 4);
  lAddr := RolandAddr([$00, $40, $01, $30]);
  lChannel := TRolandChannel.Create(lProfile, $10, 40, 'channel test');
  lSink := TSink.Create;
  lIns := TStringList.Create;
  lOuts := TStringList.Create;
  try
    lChannel.OnDt1 := lSink.OnDt1;
    lChannel.OnMidi := lSink.OnMidi;
    lChannel.ListPorts(lIns, lOuts);

    lPort := '';
    for i := 0 to High(lPorts) do
      if (lPort = '') and lChannel.Open(lPorts[i], lPorts[i]) then
        lPort := lPorts[i];
    if lPort = '' then
    begin
      WriteLn('Geen virtuele MIDI-poort die terugstuurt gevonden: loopback-tests overgeslagen.');
      Exit;
    end;
    WriteLn('Loopback via ', lPort);
    Check('verbonden', 'True', BoolToStr(lChannel.Connected, True));

    // een DT1 gaat de deur uit en komt terug als DT1
    lChannel.SendData(lAddr, [$06]);
    Pump(lChannel, 150);
    Check('loopback: DT1 ontvangen', '1', IntToStr(lSink.Dt1Count));
    Check('loopback: adres', IntToHex(lAddr, 8), IntToHex(lSink.LastAddress, 8));
    Check('loopback: data', '06', Hex(lSink.LastData));
    Check('loopback: Answered', 'True', BoolToStr(lChannel.Answered, True));

    // snel achter elkaar naar hetzelfde adres: alleen de laatste waarde blijft over
    lSink.Dt1Count := 0;
    lChannel.ResetAnswer;
    for i := 1 to 5 do
      lChannel.SendData(lAddr, [i]);
    Check('5 keer zelfde adres: een bericht in de wachtrij', '1', IntToStr(lChannel.Pending));
    Pump(lChannel, 200);
    Check('5 keer zelfde adres: een DT1 terug', '1', IntToStr(lSink.Dt1Count));
    Check('5 keer zelfde adres: de laatste waarde', '05', Hex(lSink.LastData));

    // een RQ1 gaat ook de deur uit; het is geen DT1, dus het komt niet als DT1 terug
    lSink.Dt1Count := 0;
    lSink.TxCount := 0;
    lChannel.RequestData(lAddr, 1);
    Pump(lChannel, 150);
    Check('RQ1 verstuurd', '1', IntToStr(lSink.TxCount));
    Check('RQ1 is geen DT1', '0', IntToStr(lSink.Dt1Count));

    // de afstand tussen berichten: drie verschillende adressen in 50 ms
    lSink.TxCount := 0;
    lChannel.SendData(lAddr + 1, [1]);
    lChannel.SendData(lAddr + 2, [2]);
    lChannel.SendData(lAddr + 3, [3]);
    Pump(lChannel, 50);
    Check('afstand: na 50 ms hooguit 2 verstuurd', 'True', BoolToStr(lSink.TxCount <= 2, True));
    Pump(lChannel, 150);
    Check('afstand: daarna alle 3', '3', IntToStr(lSink.TxCount));

    lChannel.Close;
    Check('dicht', 'False', BoolToStr(lChannel.Connected, True));
    Check('open met een onbekende poort', 'False',
      BoolToStr(lChannel.Open('bestaat niet', 'bestaat niet'), True));
    Check('foutmelding gevuld', 'True', BoolToStr(lChannel.LastError <> '', True));
  finally
    lOuts.Free;
    lIns.Free;
    lSink.Free;
    lChannel.Free;
  end;
end;

begin
  try
    TestQueue;
    TestLoopback;
  except
    on E: Exception do
    begin
      WriteLn('FOUT: ', E.ClassName, ': ', E.Message);
      Halt(2);
    end;
  end;
  WriteLn(gChecks - gFails, ' van ', gChecks, ' controles goed');
  if gFails > 0 then Halt(1);
end.
