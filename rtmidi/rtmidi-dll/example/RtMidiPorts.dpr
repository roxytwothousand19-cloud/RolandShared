program RtMidiPorts;

{ Console-voorbeeld: toont de RtMidi-versie en alle MIDI-in- en uitgangen.
  Optioneel: stuurt een MMC "Stop" naar de eerste uitgang waarvan de naam
  het opgegeven deel bevat (bijv.:  RtMidiPorts.exe stop VSR). }

{$APPTYPE CONSOLE}

uses
  System.SysUtils,
  RtMidi in '..\RtMidi.pas';

var
  MidiIn: TRtMidiInput;
  MidiOut: TRtMidiOutput;
  i: Integer;
begin
  try
    Writeln('RtMidi versie: ', RtMidiVersion);

    MidiIn := TRtMidiInput.Create;
    MidiOut := TRtMidiOutput.Create;
    try
      Writeln;
      Writeln('MIDI-ingangen (', MidiIn.PortCount, '):');
      for i := 0 to MidiIn.PortCount - 1 do
        Writeln('  ', i, ': ', MidiIn.PortName(i));

      Writeln;
      Writeln('MIDI-uitgangen (', MidiOut.PortCount, '):');
      for i := 0 to MidiOut.PortCount - 1 do
        Writeln('  ', i, ': ', MidiOut.PortName(i));

      if (ParamCount = 2) and SameText(ParamStr(1), 'stop') then
      begin
        i := MidiOut.FindPort(ParamStr(2));
        if i < 0 then
          Writeln(#13#10'Geen uitgang gevonden met "', ParamStr(2), '"')
        else
        begin
          MidiOut.Open(i);
          MidiOut.SendMmc(mmcStop);
          Writeln(#13#10'MMC Stop verstuurd naar: ', MidiOut.PortName(i));
        end;
      end;
    finally
      MidiOut.Free;
      MidiIn.Free;
    end;
  except
    on E: Exception do
      Writeln('Fout: ', E.ClassName, ': ', E.Message);
  end;
  Writeln;
  Writeln('Druk op Enter om af te sluiten...');
  Readln;
end.
