unit RtMidi;

{$IFDEF FPC}
  {$MODE Delphi}
{$ENDIF}

{ Delphi-import van de C-interface van RtMidi (rtmidi_c.h) plus kleine hulpklassen.

  Gebruik de DLL die past bij het doelplatform:
    Win32 -> rtmidi-dll\Win32\rtmidi.dll
    Win64 -> rtmidi-dll\Win64\rtmidi.dll
  Zet de DLL naast de .exe.

  De functies zijn 'delayed' geimporteerd: ontbreekt de DLL, dan start de app
  wel en volgt pas een foutmelding op het moment dat MIDI wordt gebruikt.

  Een RtMidi-apparaat hoort bij EEN thread. Gebruik GetMessage (pollen, bijv.
  vanuit een TTimer) in plaats van de callback als je met de FMX-UI werkt. }

interface

{$IFnDEF FPC}
uses
  System.SysUtils;
{$ELSE}
uses
  SysUtils;
{$ENDIF}


{ ---- Koppeling per platform ----------------------------------------------------

  Free Pascal (Lazarus), alleen 64-bit:
    Windows x86_64   dynamisch: rtmidi-dll\Win64\rtmidi.dll naast de exe (standaard).
                     Statisch koppelen kan met -dRTMIDI_STATIC_WIN, zie README-RtMidi.md
                     (experimenteel: mingw-C++ in FPC vraagt extra runtime-bibliotheken).
    Linux x86_64     statisch: librtmidi.a (+ libstdc++, libgcc_s, ALSA) (getest: bouwt en start)
    Linux aarch64    statisch: librtmidi.a (+ libstdc++, libgcc_s, ALSA) (Raspberry Pi OS 64-bit)
    macOS arm64/x64  statisch: librtmidi.a (+ libc++, CoreMIDI ...)
    iOS arm64        statisch: librtmidi.a (+ libc++, CoreMIDI ...)    (alleen FPC zonder LCL)
  De statische bibliotheken staan in rtmidi-lib\<cpu>-<os>\librtmidi.a en worden gemaakt
  door rtmidi-lib\build.sh (zie README-RtMidi.md). Het pad wordt aan de compiler gegeven
  via -Fl, bijv. rtmidi-lib\$(TargetCPU)-$(TargetOS) in de projectopties.

  Delphi (FMX): dynamisch per platform; iOS vraagt een statische .a (zie README-RtMidi.md). }

{$IFDEF FPC}
  {$IFDEF MSWINDOWS}
    {$IFDEF RTMIDI_STATIC_WIN}
      {$DEFINE RTMIDI_STATIC}
      {$LINKLIB rtmidi}
      {$LINKLIB stdc++}
      {$LINKLIB mingwex}
      {$LINKLIB gcc_eh}
      {$LINKLIB gcc}
      {$LINKLIB winpthread}
      {$LINKLIB ucrt}
      {$LINKLIB kernel32}
      {$LINKLIB winmm}
    {$ELSE}
      {$DEFINE RTMIDI_DYNLOAD}      // FPC kent geen 'delayed': DLL zelf laden
    {$ENDIF}
  {$ELSE}
    {$DEFINE RTMIDI_STATIC}
    {$LINKLIB rtmidi}
    {$IFDEF DARWIN}
      {$LINKLIB c++}
      {$LINKFRAMEWORK CoreMIDI}
      {$LINKFRAMEWORK CoreAudio}
      {$LINKFRAMEWORK CoreFoundation}
      {$IFNDEF IOS}
        {$LINKFRAMEWORK CoreServices}
      {$ENDIF}
    {$ELSE}
      {$LINKLIB stdc++}
      {$LINKLIB gcc_s}              // _Unwind_Resume e.d. voor de C++-code
      {$LINKLIB asound}
      {$LINKLIB pthread}
    {$ENDIF}
  {$ENDIF}
{$ELSE}
  {$IFDEF MSWINDOWS}
    {$DEFINE RTMIDI_DELAYED}      // alleen Delphi voor Windows kent 'delayed'
  {$ENDIF}
{$ENDIF}

const
{$IFDEF FPC}
  RtMidiLib = {$IFDEF MSWINDOWS}'rtmidi.dll'{$ELSE}'rtmidi'{$ENDIF};   // bij statisch niet gebruikt
{$ELSE}
  {$IF DEFINED(MSWINDOWS)}
  RtMidiLib = 'rtmidi.dll';
  {$ELSEIF DEFINED(IOS)}
  RtMidiLib = 'librtmidi.a';      // statisch: .a aan het project toevoegen
  {$ELSEIF DEFINED(MACOS)}
  RtMidiLib = 'librtmidi.dylib';
  {$ELSE}
  RtMidiLib = 'librtmidi.so';
  {$ENDIF}
{$ENDIF}

{$A8}

type
  { struct RtMidiWrapper }
  PRtMidiWrapper = ^TRtMidiWrapper;
  TRtMidiWrapper = record
    ptr: Pointer;
    callback_proxy: Pointer;
    error_callback_proxy: Pointer;
    ok: ByteBool;          // C: bool (1 byte)
    msg: PAnsiChar;
  end;

  RtMidiPtr    = PRtMidiWrapper;
  RtMidiInPtr  = PRtMidiWrapper;
  RtMidiOutPtr = PRtMidiWrapper;

  { enum RtMidiApi (C-enum = 32 bit) }
  TRtMidiApi = Integer;

const
  RTMIDI_API_UNSPECIFIED          = 0;
  RTMIDI_API_MACOSX_CORE          = 1;
  RTMIDI_API_LINUX_ALSA           = 2;
  RTMIDI_API_UNIX_JACK            = 3;
  RTMIDI_API_WINDOWS_MM           = 4;
  RTMIDI_API_RTMIDI_DUMMY         = 5;
  RTMIDI_API_WEB_MIDI_API         = 6;
  RTMIDI_API_WINDOWS_UWP          = 7;
  RTMIDI_API_ANDROID              = 8;
  RTMIDI_API_WINDOWS_MIDI_SERVICES = 9;

type
  TRtMidiCCallback = procedure(timeStamp: Double; AMessage: PByte;
    messageSize: NativeUInt; userData: Pointer); cdecl;

  TRtMidiErrorCCallback = procedure(errorType: Integer; errorText: PAnsiChar;
    userData: Pointer); cdecl;

{ ---- Ruwe C-functies ---- }

{$IFDEF RTMIDI_DYNLOAD}
{ De DLL wordt bij het opstarten zelf geladen (zie LoadRtMidi): zo start de app ook zonder
  rtmidi.dll en volgt pas een foutmelding zodra MIDI wordt gebruikt (zoals 'delayed' in Delphi). }
var
  rtmidi_get_version: function: PAnsiChar; cdecl;
  rtmidi_get_compiled_api: function(apis: PInteger; apis_size: Cardinal): Integer; cdecl;
  rtmidi_api_name: function(api: TRtMidiApi): PAnsiChar; cdecl;
  rtmidi_api_display_name: function(api: TRtMidiApi): PAnsiChar; cdecl;
  rtmidi_open_port: procedure(device: RtMidiPtr; portNumber: Cardinal; portName: PAnsiChar); cdecl;
  rtmidi_open_virtual_port: procedure(device: RtMidiPtr; portName: PAnsiChar); cdecl;
  rtmidi_close_port: procedure(device: RtMidiPtr); cdecl;
  rtmidi_get_port_count: function(device: RtMidiPtr): Cardinal; cdecl;
  rtmidi_get_port_name: function(device: RtMidiPtr; portNumber: Cardinal; bufOut: PAnsiChar; bufLen: PInteger): Integer; cdecl;
  rtmidi_in_create_default: function: RtMidiInPtr; cdecl;
  rtmidi_in_create: function(api: TRtMidiApi; clientName: PAnsiChar; queueSizeLimit: Cardinal): RtMidiInPtr; cdecl;
  rtmidi_in_free: procedure(device: RtMidiInPtr); cdecl;
  rtmidi_in_get_current_api: function(device: RtMidiPtr): TRtMidiApi; cdecl;
  rtmidi_in_set_callback: procedure(device: RtMidiInPtr; callback: TRtMidiCCallback; userData: Pointer); cdecl;
  rtmidi_in_cancel_callback: procedure(device: RtMidiInPtr); cdecl;
  rtmidi_in_ignore_types: procedure(device: RtMidiInPtr; midiSysex, midiTime, midiSense: ByteBool); cdecl;
  rtmidi_in_get_message: function(device: RtMidiInPtr; AMessage: PByte; size: PNativeUInt): Double; cdecl;
  rtmidi_out_create_default: function: RtMidiOutPtr; cdecl;
  rtmidi_out_create: function(api: TRtMidiApi; clientName: PAnsiChar): RtMidiOutPtr; cdecl;
  rtmidi_out_free: procedure(device: RtMidiOutPtr); cdecl;
  rtmidi_out_get_current_api: function(device: RtMidiPtr): TRtMidiApi; cdecl;
  rtmidi_out_send_message: function(device: RtMidiOutPtr; AMessage: PByte; length: Integer): Integer; cdecl;
  rtmidi_set_error_callback: procedure(device: RtMidiPtr; callback: TRtMidiErrorCCallback; userData: Pointer); cdecl;
{$ELSE}
function rtmidi_get_version: PAnsiChar; cdecl;
  external {$IFNDEF RTMIDI_STATIC}RtMidiLib{$ENDIF} name 'rtmidi_get_version'{$IFDEF RTMIDI_DELAYED} delayed{$ENDIF};
function rtmidi_get_compiled_api(apis: PInteger; apis_size: Cardinal): Integer; cdecl;
  external {$IFNDEF RTMIDI_STATIC}RtMidiLib{$ENDIF} name 'rtmidi_get_compiled_api'{$IFDEF RTMIDI_DELAYED} delayed{$ENDIF};
function rtmidi_api_name(api: TRtMidiApi): PAnsiChar; cdecl;
  external {$IFNDEF RTMIDI_STATIC}RtMidiLib{$ENDIF} name 'rtmidi_api_name'{$IFDEF RTMIDI_DELAYED} delayed{$ENDIF};
function rtmidi_api_display_name(api: TRtMidiApi): PAnsiChar; cdecl;
  external {$IFNDEF RTMIDI_STATIC}RtMidiLib{$ENDIF} name 'rtmidi_api_display_name'{$IFDEF RTMIDI_DELAYED} delayed{$ENDIF};

procedure rtmidi_open_port(device: RtMidiPtr; portNumber: Cardinal; portName: PAnsiChar); cdecl;
  external {$IFNDEF RTMIDI_STATIC}RtMidiLib{$ENDIF} name 'rtmidi_open_port'{$IFDEF RTMIDI_DELAYED} delayed{$ENDIF};
procedure rtmidi_open_virtual_port(device: RtMidiPtr; portName: PAnsiChar); cdecl;
  external {$IFNDEF RTMIDI_STATIC}RtMidiLib{$ENDIF} name 'rtmidi_open_virtual_port'{$IFDEF RTMIDI_DELAYED} delayed{$ENDIF};
procedure rtmidi_close_port(device: RtMidiPtr); cdecl;
  external {$IFNDEF RTMIDI_STATIC}RtMidiLib{$ENDIF} name 'rtmidi_close_port'{$IFDEF RTMIDI_DELAYED} delayed{$ENDIF};
function rtmidi_get_port_count(device: RtMidiPtr): Cardinal; cdecl;
  external {$IFNDEF RTMIDI_STATIC}RtMidiLib{$ENDIF} name 'rtmidi_get_port_count'{$IFDEF RTMIDI_DELAYED} delayed{$ENDIF};
function rtmidi_get_port_name(device: RtMidiPtr; portNumber: Cardinal;
  bufOut: PAnsiChar; bufLen: PInteger): Integer; cdecl;
  external {$IFNDEF RTMIDI_STATIC}RtMidiLib{$ENDIF} name 'rtmidi_get_port_name'{$IFDEF RTMIDI_DELAYED} delayed{$ENDIF};

function rtmidi_in_create_default: RtMidiInPtr; cdecl;
  external {$IFNDEF RTMIDI_STATIC}RtMidiLib{$ENDIF} name 'rtmidi_in_create_default'{$IFDEF RTMIDI_DELAYED} delayed{$ENDIF};
function rtmidi_in_create(api: TRtMidiApi; clientName: PAnsiChar;
  queueSizeLimit: Cardinal): RtMidiInPtr; cdecl;
  external {$IFNDEF RTMIDI_STATIC}RtMidiLib{$ENDIF} name 'rtmidi_in_create'{$IFDEF RTMIDI_DELAYED} delayed{$ENDIF};
procedure rtmidi_in_free(device: RtMidiInPtr); cdecl;
  external {$IFNDEF RTMIDI_STATIC}RtMidiLib{$ENDIF} name 'rtmidi_in_free'{$IFDEF RTMIDI_DELAYED} delayed{$ENDIF};
function rtmidi_in_get_current_api(device: RtMidiPtr): TRtMidiApi; cdecl;
  external {$IFNDEF RTMIDI_STATIC}RtMidiLib{$ENDIF} name 'rtmidi_in_get_current_api'{$IFDEF RTMIDI_DELAYED} delayed{$ENDIF};
procedure rtmidi_in_set_callback(device: RtMidiInPtr; callback: TRtMidiCCallback;
  userData: Pointer); cdecl;
  external {$IFNDEF RTMIDI_STATIC}RtMidiLib{$ENDIF} name 'rtmidi_in_set_callback'{$IFDEF RTMIDI_DELAYED} delayed{$ENDIF};
procedure rtmidi_in_cancel_callback(device: RtMidiInPtr); cdecl;
  external {$IFNDEF RTMIDI_STATIC}RtMidiLib{$ENDIF} name 'rtmidi_in_cancel_callback'{$IFDEF RTMIDI_DELAYED} delayed{$ENDIF};
procedure rtmidi_in_ignore_types(device: RtMidiInPtr; midiSysex, midiTime,
  midiSense: ByteBool); cdecl;
  external {$IFNDEF RTMIDI_STATIC}RtMidiLib{$ENDIF} name 'rtmidi_in_ignore_types'{$IFDEF RTMIDI_DELAYED} delayed{$ENDIF};
function rtmidi_in_get_message(device: RtMidiInPtr; AMessage: PByte;
  size: PNativeUInt): Double; cdecl;
  external {$IFNDEF RTMIDI_STATIC}RtMidiLib{$ENDIF} name 'rtmidi_in_get_message'{$IFDEF RTMIDI_DELAYED} delayed{$ENDIF};

function rtmidi_out_create_default: RtMidiOutPtr; cdecl;
  external {$IFNDEF RTMIDI_STATIC}RtMidiLib{$ENDIF} name 'rtmidi_out_create_default'{$IFDEF RTMIDI_DELAYED} delayed{$ENDIF};
function rtmidi_out_create(api: TRtMidiApi; clientName: PAnsiChar): RtMidiOutPtr; cdecl;
  external {$IFNDEF RTMIDI_STATIC}RtMidiLib{$ENDIF} name 'rtmidi_out_create'{$IFDEF RTMIDI_DELAYED} delayed{$ENDIF};
procedure rtmidi_out_free(device: RtMidiOutPtr); cdecl;
  external {$IFNDEF RTMIDI_STATIC}RtMidiLib{$ENDIF} name 'rtmidi_out_free'{$IFDEF RTMIDI_DELAYED} delayed{$ENDIF};
function rtmidi_out_get_current_api(device: RtMidiPtr): TRtMidiApi; cdecl;
  external {$IFNDEF RTMIDI_STATIC}RtMidiLib{$ENDIF} name 'rtmidi_out_get_current_api'{$IFDEF RTMIDI_DELAYED} delayed{$ENDIF};
function rtmidi_out_send_message(device: RtMidiOutPtr; AMessage: PByte;
  length: Integer): Integer; cdecl;
  external {$IFNDEF RTMIDI_STATIC}RtMidiLib{$ENDIF} name 'rtmidi_out_send_message'{$IFDEF RTMIDI_DELAYED} delayed{$ENDIF};

procedure rtmidi_set_error_callback(device: RtMidiPtr;
  callback: TRtMidiErrorCCallback; userData: Pointer); cdecl;
  external {$IFNDEF RTMIDI_STATIC}RtMidiLib{$ENDIF} name 'rtmidi_set_error_callback'{$IFDEF RTMIDI_DELAYED} delayed{$ENDIF};

{$ENDIF}

{ ---- Hulpklassen ---- }

type
  ERtMidiError = class(Exception);

  { MMC-commando's (MIDI Machine Control), bedoeld voor o.a. de VSR-880. }
  TMmcCommand = (mmcStop = $01, mmcPlay = $02, mmcDeferredPlay = $03,
    mmcFastForward = $04, mmcRewind = $05, mmcRecordStrobe = $06,
    mmcRecordExit = $07, mmcPause = $09);

  TRtMidiOutput = class
  private
    FDev: RtMidiOutPtr;
  public
    constructor Create(const AClientName: string = 'VSR880');
    destructor Destroy; override;
    function PortCount: Integer;
    function PortName(AIndex: Integer): string;
    function FindPort(const ANamePart: string): Integer;   // -1 = niet gevonden
    procedure Open(AIndex: Integer; const APortName: string = 'VSR880 out');
    procedure Close;
    procedure Send(const ABytes: array of Byte);
    { Stuurt een MMC-commando (SysEx F0 7F <id> 06 <cmd> F7). $7F = alle apparaten. }
    procedure SendMmc(ACommand: TMmcCommand; ADeviceId: Byte = $7F);
  end;

  TRtMidiInput = class
  private
    FDev: RtMidiInPtr;
  public
    { ASysex = True: ontvang ook SysEx (RtMidi negeert dat standaard).
      ATimeCode = True: ontvang ook MTC quarter frames en MIDI clock (F1/F8). }
    constructor Create(const AClientName: string = 'VSR880'; ASysex: Boolean = True;
      ATimeCode: Boolean = False);
    destructor Destroy; override;
    function PortCount: Integer;
    function PortName(AIndex: Integer): string;
    function FindPort(const ANamePart: string): Integer;   // -1 = niet gevonden
    procedure Open(AIndex: Integer; const APortName: string = 'VSR880 in');
    procedure Close;
    { Haalt het volgende bericht uit de wachtrij; False als de wachtrij leeg is.
      Roep dit herhaaldelijk aan (bijv. via een TTimer) tot het False geeft. }
    function GetMessage(out AData: TBytes; out AStamp: Double): Boolean;
  end;

function RtMidiVersion: string;

implementation

{$IFDEF RTMIDI_STATIC_WIN}
uses
  RtMidiShim;      // atexit en _assert voor de mingw-C++-bibliotheken
{$ENDIF}

{$IFDEF RTMIDI_DYNLOAD}
uses
  dynlibs;
{$ENDIF}

{$IFDEF RTMIDI_DYNLOAD}
procedure RtMidiNotLoaded; cdecl;
begin
  raise ERtMidiError.Create(RtMidiLib + ' niet gevonden: zet hem naast de .exe');
end;

{ Ontwikkelgemak: de exe staat in een map als lib<cpu>-<os>, binelease<cpu>-<os> of
  binstatic<cpu>-<os>, de DLL's in rtmidi-dllWin32 en rtmidi-dllWin64 van het project.
  Zoek daar als de DLL niet naast de exe staat, zodat het draaien in de IDE meteen werkt. }
function LoadFromProjectTree: TLibHandle;
const
{$IFDEF CPUX86_64}
  cSub = 'Win64';
{$ELSE}
  cSub = 'Win32';
{$ENDIF}
  { Waar de DLL's staan, gerekend vanaf elke map boven de exe: in het project zelf, of in de
    gedeelde repo RolandShared (map "RolandShared" naast de projecten). }
  cSubDirs: array[0..1] of string = ('rtmidi-dll\', 'RolandShared\rtmidi\rtmidi-dll\');
var
  lExe, lPath: string;
  lUp, lIndex, lDir: Integer;
begin
  Result := NilHandle;
  lExe := ExtractFilePath(ParamStr(0));
  for lUp := 1 to 4 do
    for lDir := 0 to High(cSubDirs) do
    begin
      lPath := lExe;
      for lIndex := 1 to lUp do
        lPath := lPath + '..\';
      lPath := ExpandFileName(lPath + cSubDirs[lDir] + cSub + '\' + RtMidiLib);
      if FileExists(lPath) then
      begin
        Result := LoadLibrary(lPath);
        if Result <> NilHandle then
          Exit;
      end;
    end;
end;

procedure LoadRtMidi;
var
  lLib: TLibHandle;

  procedure Bind(var AFunc; const AName: AnsiString);
  var
    lAddr: Pointer;
  begin
    lAddr := nil;
    if lLib <> NilHandle then
      lAddr := GetProcedureAddress(lLib, AName);
    if lAddr = nil then
      lAddr := @RtMidiNotLoaded;      // cdecl: de aanroeper ruimt de stack op, dus een andere signatuur is veilig
    Pointer(AFunc) := lAddr;
  end;

begin
  lLib := LoadLibrary(RtMidiLib);        // eerst naast de .exe (zoals Windows het doet)
  if lLib = NilHandle then
    lLib := LoadFromProjectTree;
  Bind(rtmidi_get_version, 'rtmidi_get_version');
  Bind(rtmidi_get_compiled_api, 'rtmidi_get_compiled_api');
  Bind(rtmidi_api_name, 'rtmidi_api_name');
  Bind(rtmidi_api_display_name, 'rtmidi_api_display_name');
  Bind(rtmidi_open_port, 'rtmidi_open_port');
  Bind(rtmidi_open_virtual_port, 'rtmidi_open_virtual_port');
  Bind(rtmidi_close_port, 'rtmidi_close_port');
  Bind(rtmidi_get_port_count, 'rtmidi_get_port_count');
  Bind(rtmidi_get_port_name, 'rtmidi_get_port_name');
  Bind(rtmidi_in_create_default, 'rtmidi_in_create_default');
  Bind(rtmidi_in_create, 'rtmidi_in_create');
  Bind(rtmidi_in_free, 'rtmidi_in_free');
  Bind(rtmidi_in_get_current_api, 'rtmidi_in_get_current_api');
  Bind(rtmidi_in_set_callback, 'rtmidi_in_set_callback');
  Bind(rtmidi_in_cancel_callback, 'rtmidi_in_cancel_callback');
  Bind(rtmidi_in_ignore_types, 'rtmidi_in_ignore_types');
  Bind(rtmidi_in_get_message, 'rtmidi_in_get_message');
  Bind(rtmidi_out_create_default, 'rtmidi_out_create_default');
  Bind(rtmidi_out_create, 'rtmidi_out_create');
  Bind(rtmidi_out_free, 'rtmidi_out_free');
  Bind(rtmidi_out_get_current_api, 'rtmidi_out_get_current_api');
  Bind(rtmidi_out_send_message, 'rtmidi_out_send_message');
  Bind(rtmidi_set_error_callback, 'rtmidi_set_error_callback');

end;
{$ENDIF}

function PtrToStr(P: PAnsiChar): string;
begin
  if P = nil then
    Result := ''
  else
    Result := TEncoding.UTF8.GetString(BytesOf(AnsiString(P)));
end;

procedure Check(ADev: PRtMidiWrapper);
begin
  if (ADev <> nil) and (not ADev^.ok) then
    raise ERtMidiError.Create(PtrToStr(ADev^.msg));
end;

function DevPortName(ADev: PRtMidiWrapper; AIndex: Integer): string;
var
  Len: Integer;
  Buf: TBytes;
begin
  Len := 0;
  rtmidi_get_port_name(ADev, AIndex, nil, @Len);
  Check(ADev);
  if Len <= 0 then
    Exit('');
  SetLength(Buf, Len + 1);          // +1: zeker een afsluitende #0
  FillChar(Buf[0], Length(Buf), 0);
  rtmidi_get_port_name(ADev, AIndex, PAnsiChar(@Buf[0]), @Len);
  Check(ADev);
  Result := PtrToStr(PAnsiChar(@Buf[0]));
end;

function DevFindPort(ADev: PRtMidiWrapper; const ANamePart: string): Integer;
var
  i: Integer;
begin
  for i := 0 to Integer(rtmidi_get_port_count(ADev)) - 1 do
    if DevPortName(ADev, i).ToLower.Contains(ANamePart.ToLower) then
      Exit(i);
  Result := -1;
end;

function RtMidiVersion: string;
begin
  Result := PtrToStr(rtmidi_get_version);
end;

{ TRtMidiOutput }

constructor TRtMidiOutput.Create(const AClientName: string);
begin
  inherited Create;
  FDev := rtmidi_out_create(RTMIDI_API_UNSPECIFIED,
    PAnsiChar(UTF8String(AClientName)));
  if FDev = nil then
    raise ERtMidiError.Create('Kan RtMidi-uitvoer niet aanmaken');
  Check(FDev);
end;

destructor TRtMidiOutput.Destroy;
begin
  if FDev <> nil then
  begin
    rtmidi_close_port(FDev);
    rtmidi_out_free(FDev);
  end;
  inherited;
end;

function TRtMidiOutput.PortCount: Integer;
begin
  Result := rtmidi_get_port_count(FDev);
  Check(FDev);
end;

function TRtMidiOutput.PortName(AIndex: Integer): string;
begin
  Result := DevPortName(FDev, AIndex);
end;

function TRtMidiOutput.FindPort(const ANamePart: string): Integer;
begin
  Result := DevFindPort(FDev, ANamePart);
end;

procedure TRtMidiOutput.Open(AIndex: Integer; const APortName: string);
begin
  rtmidi_open_port(FDev, AIndex, PAnsiChar(UTF8String(APortName)));
  Check(FDev);
end;

procedure TRtMidiOutput.Close;
begin
  rtmidi_close_port(FDev);
  Check(FDev);
end;

procedure TRtMidiOutput.Send(const ABytes: array of Byte);
begin
  if Length(ABytes) = 0 then
    Exit;
  rtmidi_out_send_message(FDev, @ABytes[0], Length(ABytes));
  Check(FDev);
end;

procedure TRtMidiOutput.SendMmc(ACommand: TMmcCommand; ADeviceId: Byte);
begin
  Send([$F0, $7F, ADeviceId, $06, Byte(ACommand), $F7]);
end;

{ TRtMidiInput }

constructor TRtMidiInput.Create(const AClientName: string; ASysex: Boolean;
  ATimeCode: Boolean);
begin
  inherited Create;
  FDev := rtmidi_in_create(RTMIDI_API_UNSPECIFIED,
    PAnsiChar(UTF8String(AClientName)), 100);
  if FDev = nil then
    raise ERtMidiError.Create('Kan RtMidi-invoer niet aanmaken');
  Check(FDev);
  // (sysex, time, sense): "time" = MTC + MIDI clock; active sensing negeren we altijd
  rtmidi_in_ignore_types(FDev, not ASysex, not ATimeCode, True);
end;

destructor TRtMidiInput.Destroy;
begin
  if FDev <> nil then
  begin
    rtmidi_close_port(FDev);
    rtmidi_in_free(FDev);
  end;
  inherited;
end;

function TRtMidiInput.PortCount: Integer;
begin
  Result := rtmidi_get_port_count(FDev);
  Check(FDev);
end;

function TRtMidiInput.PortName(AIndex: Integer): string;
begin
  Result := DevPortName(FDev, AIndex);
end;

function TRtMidiInput.FindPort(const ANamePart: string): Integer;
begin
  Result := DevFindPort(FDev, ANamePart);
end;

procedure TRtMidiInput.Open(AIndex: Integer; const APortName: string);
begin
  rtmidi_open_port(FDev, AIndex, PAnsiChar(UTF8String(APortName)));
  Check(FDev);
end;

procedure TRtMidiInput.Close;
begin
  rtmidi_close_port(FDev);
  Check(FDev);
end;

function TRtMidiInput.GetMessage(out AData: TBytes; out AStamp: Double): Boolean;
var
  Buf: TBytes;
  Size: NativeUInt;
begin
  SetLength(Buf, 1024);
  while True do
  begin
    Size := Length(Buf);
    AStamp := rtmidi_in_get_message(FDev, @Buf[0], @Size);
    if (not FDev^.ok) and (Size > NativeUInt(Length(Buf))) then
    begin
      // Bericht (bijv. SysEx) groter dan de buffer: groter maken en opnieuw proberen
      SetLength(Buf, Size);
      Continue;
    end;
    Check(FDev);
    Break;
  end;
  Result := Size > 0;
  if Result then
    AData := Copy(Buf, 0, Size)
  else
    AData := nil;
end;


{$IFDEF RTMIDI_DYNLOAD}
initialization
  LoadRtMidi;
{$ENDIF}

end.
