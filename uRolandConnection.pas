unit uRolandConnection;

{$IFDEF FPC}
  {$MODE Delphi}
{$ENDIF}

{ Wat elk editorvenster rond de MIDI-verbinding doet: de bewaarde poorten terugvinden, de keuze in het
  ini-bestand lezen en bewaren, verbinden en het MIDI-logboek bijhouden. Geen UI: de lijsten en het
  logboek zijn gewone TStrings (de Items van een keuzelijst, de Lines van een memo).

    RolandReadPorts(lIni, lIn, lOut);
    lI := RolandFindPort(InBox.Items, lIn);          // -1: de bewaarde poort is er niet
    ...
    if RolandConnect(Channel, InBox.Text, OutBox.Text) then RequestEverything;

  In het ini-bestand staan de poorten in sectie [midi], sleutels in en out. }

interface

uses
{$IFDEF FPC}
  SysUtils, Classes, IniFiles,
{$ELSE}
  System.SysUtils, System.Classes, System.IniFiles,
{$ENDIF}
  uRolandChannel;

{ Het ini-bestand naast het programma (naam van het programma met .ini). }
function RolandIniName: string;
{ De plek van de bewaarde poort ASaved in APorts: eerst dezelfde naam, anders dezelfde naam zonder het
  volgnummer van Windows. -1 als de poort er niet is of ASaved leeg is. }
function RolandFindPort(APorts: TStrings; const ASaved: string): Integer;
{ De bewaarde poortnamen; leeg als er niets bewaard is. }
procedure RolandReadPorts(AIni: TCustomIniFile; out AInName, AOutName: string);
{ Bewaart de poortnamen. Een lege naam wordt niet geschreven, zodat de vorige keuze blijft staan. }
procedure RolandWritePorts(AIni: TCustomIniFile; const AInName, AOutName: string);
{ Opent de gekozen poorten (het volgnummer telt niet), vergeet het vorige antwoord en stuurt een
  Identity Request. False als er geen poort gekozen is of het openen mislukt (zie AChannel.LastError). }
function RolandConnect(AChannel: TRolandChannel; const AInName, AOutName: string): Boolean;
{ Zet een bericht als regel 'TX F0 41 ..' of 'RX ..' in het logboek en houdt hooguit AMaxLines regels. }
procedure RolandLogMidi(ALines: TStrings; AOutgoing: Boolean; const ABytes: TBytes; AMaxLines: Integer);

implementation

const
  cSection = 'midi';

function RolandIniName: string;
begin
  Result := ChangeFileExt(ParamStr(0), '.ini');
end;

function RolandFindPort(APorts: TStrings; const ASaved: string): Integer;
var
  lI: Integer;
begin
  Result := -1;
  if ASaved = '' then Exit;
  for lI := 0 to APorts.Count - 1 do
    if APorts[lI] = ASaved then
      Exit(lI);
  for lI := 0 to APorts.Count - 1 do
    if RolandStripPortIndex(APorts[lI]) = RolandStripPortIndex(ASaved) then
      Exit(lI);
end;

procedure RolandReadPorts(AIni: TCustomIniFile; out AInName, AOutName: string);
begin
  AInName := AIni.ReadString(cSection, 'in', '');
  AOutName := AIni.ReadString(cSection, 'out', '');
end;

procedure RolandWritePorts(AIni: TCustomIniFile; const AInName, AOutName: string);
begin
  if AInName <> '' then
    AIni.WriteString(cSection, 'in', AInName);
  if AOutName <> '' then
    AIni.WriteString(cSection, 'out', AOutName);
end;

function RolandConnect(AChannel: TRolandChannel; const AInName, AOutName: string): Boolean;
begin
  // een lege naam zou bij Open op elke poort passen
  Result := (AInName <> '') and (AOutName <> '') and
    AChannel.Open(RolandStripPortIndex(AInName), RolandStripPortIndex(AOutName));
  if Result then
  begin
    AChannel.ResetAnswer;
    AChannel.RequestIdentity;
  end;
end;

procedure RolandLogMidi(ALines: TStrings; AOutgoing: Boolean; const ABytes: TBytes; AMaxLines: Integer);
const
  cDirection: array[Boolean] of string = ('RX ', 'TX ');
begin
  ALines.Add(cDirection[AOutgoing] + RolandHexString(ABytes));
  while ALines.Count > AMaxLines do
    ALines.Delete(0);
end;

end.
