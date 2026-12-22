unit uRolandPaths;

{$IFDEF FPC}
  {$MODE Delphi}
{$ENDIF}

{ Waar een programma zijn eigen bestanden schrijft: het ini-bestand, het logboek, templates.

  Op macOS is dat ~/Library/Application Support/<programma>/. Een app-bundle is geen plek om te
  schrijven: bij opnieuw installeren is alles weg en de handtekening van de app klopt niet meer.
  Op de andere platforms is het de map van het programma, zoals altijd.

    lIni := TIniFile.Create(RolandIniName);
    lLog := RolandDataDir + 'midi.log';

  Alleen SysUtils, geen MIDI en geen UI, zodat ook console-tests de unit kunnen gebruiken. }

interface

{ De map voor wat het programma zelf schrijft, met PathDelim aan het eind. Maakt de map aan als die
  er nog niet is. }
function RolandDataDir: string;
{ Het ini-bestand in RolandDataDir: de naam van het programma met .ini. }
function RolandIniName: string;

implementation

uses
{$IFDEF FPC}
  SysUtils;
{$ELSE}
  System.SysUtils;
{$ENDIF}

function RolandDataDir: string;
begin
{$IF (DEFINED(DARWIN) OR DEFINED(MACOS)) AND NOT DEFINED(IOS)}
  Result := IncludeTrailingPathDelimiter(GetEnvironmentVariable('HOME')) +
    'Library/Application Support/' + ChangeFileExt(ExtractFileName(ParamStr(0)), '') + PathDelim;
  ForceDirectories(Result);
{$ELSE}
  Result := ExtractFilePath(ParamStr(0));
{$IFEND}
end;

function RolandIniName: string;
begin
  Result := RolandDataDir + ChangeFileExt(ExtractFileName(ParamStr(0)), '.ini');
end;

end.
