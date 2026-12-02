program TestRolandSysEx;

{$MODE Delphi}
{$APPTYPE CONSOLE}

{ Controleert uRolandSysEx met berichten uit de documentatie van Roland (MC-303) en uit de
  notities van het VSR-880-project. Bouwen met FPC:
    fpc -Fu..  TestRolandSysEx.pas }

uses
  SysUtils, uRolandSysEx;

var
  gFails: Integer = 0;
  gChecks: Integer = 0;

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

procedure CheckTrue(const AName: string; AValue: Boolean);
begin
  if AValue then Check(AName, 'True', 'True') else Check(AName, 'True', 'False');
end;

var
  MC303, VSR, VSREx: TRolandProfile;
  Msg, Data: TBytes;
  Dev: Byte;
  Addr: Integer;
  Raised: Boolean;
begin
  MC303 := RolandProfile([$00, $03], 4);
  VSR   := RolandProfile([$00, $29], 3);
  VSREx := RolandProfile([$00, $14], 3);

  { Checksum: voorbeeld uit MC-303 Supplemental Notes, bytes boven 7F (som 107h) -> 79h }
  Check('checksum 80 40 01 40 06', '79', IntToHex(RolandChecksum([$80, $40, $01, $40, $06]), 2));

  { Adres }
  Check('addr 3 bytes', '004018', IntToHex(RolandAddr([$01, $00, $00]) + $18, 6));
  Check('addr 4 bytes', '001000B0', IntToHex(RolandAddr([$00, $40, $01, $30]), 8));
  Check('addr -> bytes', '00 40 01 30', Hex(RolandAddrBytes(RolandAddr([$00, $40, $01, $30]), 4)));

  { MC-303 DT1: Reverb Macro = Delay (Supplemental Notes p. 5) }
  Msg := BuildDT1(MC303, $10, RolandAddr([$00, $40, $01, $30]), [$06]);
  Check('MC303 reverb macro delay', 'F0 41 10 00 03 12 00 40 01 30 06 09 F7', Hex(Msg));

  { MC-303 DT1: reverb macro = Room 3 (Owner's Manual p. 114) }
  Msg := BuildDT1(MC303, $10, RolandAddr([$00, $40, $01, $30]), [$02]);
  Check('MC303 reverb macro room 3', 'F0 41 10 00 03 12 00 40 01 30 02 0D F7', Hex(Msg));

  { MC-303 DT1: part 1 naar MIDI-kanaal 16 }
  Msg := BuildDT1(MC303, $10, RolandAddr([$00, $40, $18, $02]), [$0F]);
  Check('MC303 part 1 kanaal 16', 'F0 41 10 00 03 12 00 40 18 02 0F 17 F7', Hex(Msg));

  { MC-303 DT1: chorus macro = flanger }
  Msg := BuildDT1(MC303, $10, RolandAddr([$00, $40, $01, $38]), [$05]);
  Check('MC303 chorus macro flanger', 'F0 41 10 00 03 12 00 40 01 38 05 02 F7', Hex(Msg));

  { MC-303 DT1: Rx. Note Message uit Mc303sys.pdf, part 1 uit }
  Msg := BuildDT1(MC303, $10, RolandAddr([$00, $40, $18, $08]), [$00]);
  Check('MC303 part 1 rx note off', 'F0 41 10 00 03 12 00 40 18 08 00 20 F7', Hex(Msg));

  { MC-303 RQ1: level van drum map 1, noot 75 (Owner's Manual p. 114) }
  Msg := BuildRQ1(MC303, $10, RolandAddr([$00, $41, $02, $4B]), 1);
  Check('MC303 RQ1 drum level', 'F0 41 10 00 03 11 00 41 02 4B 00 00 00 01 71 F7', Hex(Msg));

  { VSR-880 DT1: loopstart 10 s bij 48 kHz (README-R880-notes) }
  Msg := BuildDT1(VSR, $10, RolandAddr([$03, $00, $20]), [$00, $01, $6A, $30]);
  Check('VSR loop start', 'F0 41 10 00 29 12 03 00 20 00 01 6A 30 42 F7', Hex(Msg));

  { VSR-880 RQ1: 3-byte adres en grootte }
  Msg := BuildRQ1(VSR, $10, RolandAddr([$03, $00, $20]), 8);
  Check('VSR RQ1', 'F0 41 10 00 29 11 03 00 20 00 00 08 55 F7', Hex(Msg));

  { Parsen: eigen berichten komen er heel uit }
  Msg := BuildDT1(MC303, $11, RolandAddr([$00, $40, $01, $30]), [$06]);
  CheckTrue('parse MC303', ParseDT1(MC303, Msg, Dev, Addr, Data));
  Check('parse MC303 device', '11', IntToHex(Dev, 2));
  Check('parse MC303 adres', '001000B0', IntToHex(Addr, 8));
  Check('parse MC303 data', '06', Hex(Data));

  Msg := BuildDT1(VSR, $10, RolandAddr([$03, $00, $20]), [$00, $01, $6A, $30]);
  CheckTrue('parse VSR', ParseDT1(VSR, Msg, Dev, Addr, Data));
  Check('parse VSR adres', '00C020', IntToHex(Addr, 6));
  Check('parse VSR data', '00 01 6A 30', Hex(Data));

  { Een DT1 zonder data is geldig }
  Msg := BuildDT1(VSR, $10, RolandAddr([$03, $00, $20]), []);
  CheckTrue('parse zonder data', ParseDT1(VSR, Msg, Dev, Addr, Data));
  Check('parse zonder data lengte', '0', IntToStr(Length(Data)));

  { Afwijzen }
  Msg := BuildDT1(VSR, $10, RolandAddr([$03, $00, $20]), [$01]);
  CheckTrue('verkeerd model', not ParseDT1(MC303, Msg, Dev, Addr, Data));
  CheckTrue('VS-880EX-model is een ander profiel', not ParseDT1(VSREx, Msg, Dev, Addr, Data));
  Msg[Length(Msg) - 2] := Msg[Length(Msg) - 2] xor 1;
  CheckTrue('foute checksum', not ParseDT1(VSR, Msg, Dev, Addr, Data));
  Msg := BuildRQ1(VSR, $10, RolandAddr([$03, $00, $20]), 8);
  CheckTrue('een RQ1 is geen DT1', not ParseDT1(VSR, Msg, Dev, Addr, Data));
  SetLength(Msg, 5);
  CheckTrue('te kort', not ParseDT1(VSR, Msg, Dev, Addr, Data));
  CheckTrue('leeg', not ParseDT1(VSR, nil, Dev, Addr, Data));

  { Fouten bij het bouwen }
  Raised := False;
  try BuildDT1(VSR, $10, 0, [$80]); except on ERolandSysEx do Raised := True; end;
  CheckTrue('databyte boven 7F', Raised);
  Raised := False;
  try BuildDT1(VSR, $10, 1 shl 21, [$00]); except on ERolandSysEx do Raised := True; end;
  CheckTrue('adres te groot voor 3 bytes', Raised);
  Raised := False;
  try RolandAddr([$80]); except on ERolandSysEx do Raised := True; end;
  CheckTrue('adresbyte boven 7F', Raised);
  Raised := False;
  try RolandProfile([$00, $03], 5); except on ERolandSysEx do Raised := True; end;
  CheckTrue('adreslengte 5', Raised);

  WriteLn(gChecks - gFails, ' van ', gChecks, ' controles goed');
  if gFails > 0 then Halt(1);
end.
