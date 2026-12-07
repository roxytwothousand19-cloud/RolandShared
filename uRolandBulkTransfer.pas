unit uRolandBulkTransfer;

{$IFDEF FPC}
  {$MODE Delphi}
{$ENDIF}

{ Het verloop van een bulk dump, los van MIDI en zonder eigen klok (de tijd in ms komt van de
  aanroeper), dus te testen:
    TRolandBulkReceiver  verzamelt DT1-berichten en weet wanneer de stroom is opgehouden;
    TRolandBulkSender    geeft de berichten van een dump een voor een, met een vaste tussentijd. }

interface

uses
{$IFDEF FPC}
  SysUtils, uRolandBulk;
{$ELSE}
  System.SysUtils, uRolandBulk;
{$ENDIF}

type
  TRolandReceiveState = (rrIdle, rrWaiting, rrReceiving, rrDone, rrNoAnswer);

  TRolandBulkReceiver = class
  private
    FDump: TRolandBulkDump;
    FState: TRolandReceiveState;
    FStartMs, FLastMs: Int64;
    FTimeoutMs, FQuietMs: Integer;
  public
    { ADump wordt niet vrijgegeven door deze klasse. }
    constructor Create(ADump: TRolandBulkDump);
    { Begint te wachten. ATimeoutMs: zo lang op het eerste bericht (0 = onbeperkt);
      AQuietMs: zo lang stil na het laatste bericht betekent klaar. }
    procedure Start(ANowMs: Int64; ATimeoutMs: Integer = 0; AQuietMs: Integer = 2000);
    procedure Stop;
    { Biedt een ontvangen bericht aan; True als het aan de dump is toegevoegd. }
    function Feed(const AMsg: TBytes; ANowMs: Int64): Boolean;
    { Werkt de toestand bij; True als die nu naar rrDone of rrNoAnswer is gegaan. }
    function Poll(ANowMs: Int64): Boolean;
    function Busy: Boolean;
    property State: TRolandReceiveState read FState;
  end;

  TRolandBulkSender = class
  private
    FDump: TRolandBulkDump;
    FDeviceId: Byte;
    FIntervalMs: Integer;
    FNext: Integer;
    FLastMs: Int64;
    FActive: Boolean;
    FHasSent: Boolean;
  public
    procedure Start(ADump: TRolandBulkDump; ADeviceId: Byte; AIntervalMs: Integer = 40);
    procedure Cancel;
    { True met het volgende bericht als het aan de beurt is. Na het laatste is Active False. }
    function Next(ANowMs: Int64; out AMsg: TBytes): Boolean;
    property Active: Boolean read FActive;
    property Sent: Integer read FNext;
  end;

implementation

constructor TRolandBulkReceiver.Create(ADump: TRolandBulkDump);
begin
  inherited Create;
  FDump := ADump;
end;

procedure TRolandBulkReceiver.Start(ANowMs: Int64; ATimeoutMs, AQuietMs: Integer);
begin
  FState := rrWaiting;
  FStartMs := ANowMs;
  FTimeoutMs := ATimeoutMs;
  FQuietMs := AQuietMs;
end;

procedure TRolandBulkReceiver.Stop;
begin
  FState := rrIdle;
end;

function TRolandBulkReceiver.Busy: Boolean;
begin
  Result := FState in [rrWaiting, rrReceiving];
end;

function TRolandBulkReceiver.Feed(const AMsg: TBytes; ANowMs: Int64): Boolean;
begin
  Result := Busy and FDump.AddMessage(AMsg);
  if Result then
  begin
    FState := rrReceiving;
    FLastMs := ANowMs;
  end;
end;

function TRolandBulkReceiver.Poll(ANowMs: Int64): Boolean;
begin
  Result := False;
  if (FState = rrReceiving) and (ANowMs - FLastMs >= FQuietMs) then
  begin
    FState := rrDone;
    Result := True;
  end
  else if (FState = rrWaiting) and (FTimeoutMs > 0) and (ANowMs - FStartMs >= FTimeoutMs) then
  begin
    FState := rrNoAnswer;
    Result := True;
  end;
end;

procedure TRolandBulkSender.Start(ADump: TRolandBulkDump; ADeviceId: Byte; AIntervalMs: Integer);
begin
  FDump := ADump;
  FDeviceId := ADeviceId;
  FIntervalMs := AIntervalMs;
  FNext := 0;
  FHasSent := False;
  FActive := (ADump <> nil) and (ADump.PacketCount > 0);
end;

procedure TRolandBulkSender.Cancel;
begin
  FActive := False;
end;

function TRolandBulkSender.Next(ANowMs: Int64; out AMsg: TBytes): Boolean;
begin
  Result := False;
  AMsg := nil;
  if not FActive then
    Exit;
  if FHasSent and (ANowMs - FLastMs < FIntervalMs) then
    Exit;
  AMsg := FDump.MessageFor(FNext, FDeviceId);
  Inc(FNext);
  FLastMs := ANowMs;
  FHasSent := True;
  FActive := FNext < FDump.PacketCount;
  Result := True;
end;

end.
