unit uMidiMessages;

{$IFDEF FPC}
  {$MODE Delphi}
{$ENDIF}

{ Gewone MIDI-berichten (geen SysEx) als byte-arrays, en het teruglezen van NRPN. Geen MIDI-toegang
  en geen UI. Kanalen zijn hier 1..16, zoals op de apparaten staat. }

interface

uses
{$IFDEF FPC}
  SysUtils;
{$ELSE}
  System.SysUtils;
{$ENDIF}

type
  TMidiMessages = array of TBytes;

{ Note On op kanaal AChannel (1..16). Alle waarden worden op hun bereik begrensd. }
function MidiNoteOn(AChannel, ANote, AVelocity: Integer): TBytes;
{ Note Off, als Note On met velocity 0. }
function MidiNoteOff(AChannel, ANote: Integer): TBytes;
{ Control Change. }
function MidiControlChange(AChannel, AController, AValue: Integer): TBytes;
{ Program Change; AProgram is 0..127. }
function MidiProgramChange(AChannel, AProgram: Integer): TBytes;
{ Bank Select (CC0 en CC32) gevolgd door Program Change: drie berichten. }
function MidiBankProgram(AChannel, ABankMsb, ABankLsb, AProgram: Integer): TMidiMessages;
{ NRPN kiezen (CC99, CC98) en de waarde zetten (CC6): drie berichten. }
function MidiNrpn(AChannel, AMsb, ALsb, AValue: Integer): TMidiMessages;
{ Song Select (F3). }
function MidiSongSelect(ASong: Integer): TBytes;
{ System Realtime: Start (FA), Continue (FB) en Stop (FC). }
function MidiStart: TBytes;
function MidiContinue: TBytes;
function MidiStop: TBytes;
{ All Sound Off (CC120) op een kanaal. }
function MidiAllSoundOff(AChannel: Integer): TBytes;

type
  { Onthoudt per kanaal welke NRPN gekozen is, zodat een Data Entry gelezen kan worden. }
  TMidiNrpnDecoder = class
  private
    FMsb: array[1..16] of Integer;
    FLsb: array[1..16] of Integer;
  public
    constructor Create;
    { True als AMsg een Data Entry (CC6) voor een gekozen NRPN is; dan staan kanaal, NRPN en
      waarde in de out-parameters. Andere berichten werken alleen de stand bij. }
    function Feed(const AMsg: TBytes; out AChannel, ANrpnMsb, ANrpnLsb, AValue: Integer): Boolean;
  end;

implementation

function Limit(AValue, AMin, AMax: Integer): Integer;
begin
  if AValue < AMin then
    Result := AMin
  else if AValue > AMax then
    Result := AMax
  else
    Result := AValue;
end;

function Status(AKind, AChannel: Integer): Byte;
begin
  Result := Byte(AKind or (Limit(AChannel, 1, 16) - 1));
end;

function Two(AStatus: Byte; A: Integer): TBytes;
begin
  Result := nil;
  SetLength(Result, 2);
  Result[0] := AStatus;
  Result[1] := Byte(Limit(A, 0, 127));
end;

function Three(AStatus: Byte; A, B: Integer): TBytes;
begin
  Result := nil;
  SetLength(Result, 3);
  Result[0] := AStatus;
  Result[1] := Byte(Limit(A, 0, 127));
  Result[2] := Byte(Limit(B, 0, 127));
end;

function One(AStatus: Byte): TBytes;
begin
  Result := nil;
  SetLength(Result, 1);
  Result[0] := AStatus;
end;

function MidiNoteOn(AChannel, ANote, AVelocity: Integer): TBytes;
begin
  Result := Three(Status($90, AChannel), ANote, AVelocity);
end;

function MidiNoteOff(AChannel, ANote: Integer): TBytes;
begin
  Result := Three(Status($90, AChannel), ANote, 0);
end;

function MidiControlChange(AChannel, AController, AValue: Integer): TBytes;
begin
  Result := Three(Status($B0, AChannel), AController, AValue);
end;

function MidiProgramChange(AChannel, AProgram: Integer): TBytes;
begin
  Result := Two(Status($C0, AChannel), AProgram);
end;

function MidiBankProgram(AChannel, ABankMsb, ABankLsb, AProgram: Integer): TMidiMessages;
begin
  Result := nil;
  SetLength(Result, 3);
  Result[0] := MidiControlChange(AChannel, 0, ABankMsb);
  Result[1] := MidiControlChange(AChannel, 32, ABankLsb);
  Result[2] := MidiProgramChange(AChannel, AProgram);
end;

function MidiNrpn(AChannel, AMsb, ALsb, AValue: Integer): TMidiMessages;
begin
  Result := nil;
  SetLength(Result, 3);
  Result[0] := MidiControlChange(AChannel, 99, AMsb);
  Result[1] := MidiControlChange(AChannel, 98, ALsb);
  Result[2] := MidiControlChange(AChannel, 6, AValue);
end;

function MidiSongSelect(ASong: Integer): TBytes;
begin
  Result := Two($F3, ASong);
end;

function MidiStart: TBytes;
begin
  Result := One($FA);
end;

function MidiContinue: TBytes;
begin
  Result := One($FB);
end;

function MidiStop: TBytes;
begin
  Result := One($FC);
end;

function MidiAllSoundOff(AChannel: Integer): TBytes;
begin
  Result := MidiControlChange(AChannel, 120, 0);
end;

{ TMidiNrpnDecoder }

constructor TMidiNrpnDecoder.Create;
var
  lI: Integer;
begin
  inherited Create;
  for lI := 1 to 16 do
  begin
    FMsb[lI] := -1;
    FLsb[lI] := -1;
  end;
end;

function TMidiNrpnDecoder.Feed(const AMsg: TBytes; out AChannel, ANrpnMsb, ANrpnLsb,
  AValue: Integer): Boolean;
begin
  Result := False;
  AChannel := 0;
  ANrpnMsb := 0;
  ANrpnLsb := 0;
  AValue := 0;
  if (Length(AMsg) <> 3) or ((AMsg[0] and $F0) <> $B0) then
    Exit;
  AChannel := (AMsg[0] and $0F) + 1;
  case AMsg[1] of
    99: FMsb[AChannel] := AMsg[2];
    98: FLsb[AChannel] := AMsg[2];
    100, 101:                         // een RPN heft de gekozen NRPN op
      begin
        FMsb[AChannel] := -1;
        FLsb[AChannel] := -1;
      end;
    6:
      if (FMsb[AChannel] >= 0) and (FLsb[AChannel] >= 0) then
      begin
        ANrpnMsb := FMsb[AChannel];
        ANrpnLsb := FLsb[AChannel];
        AValue := AMsg[2];
        Result := True;
      end;
  end;
end;

end.
