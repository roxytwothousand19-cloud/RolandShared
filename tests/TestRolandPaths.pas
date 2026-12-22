program TestRolandPaths;

{$MODE Delphi}
{$APPTYPE CONSOLE}

{ Controleert uRolandPaths: de gegevensmap per platform en het ini-bestand daarin.
    fpc -Fu.. -FE..\.build -FU..\.build TestRolandPaths.pas }

uses
  SysUtils, uRolandPaths;

var
  gChecks, gFails: Integer;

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

procedure TestDataDir;
var
  lDir, lExpected: string;
begin
  lDir := RolandDataDir;
  Check('map eindigt op PathDelim', PathDelim, Copy(lDir, Length(lDir), 1));
  Check('map bestaat', 'True', BoolToStr(DirectoryExists(lDir), True));
{$IF (DEFINED(DARWIN) OR DEFINED(MACOS)) AND NOT DEFINED(IOS)}
  lExpected := IncludeTrailingPathDelimiter(GetEnvironmentVariable('HOME')) +
    'Library/Application Support/' + ChangeFileExt(ExtractFileName(ParamStr(0)), '') + PathDelim;
{$ELSE}
  lExpected := ExtractFilePath(ParamStr(0));
{$IFEND}
  Check('map voor dit platform', lExpected, lDir);
end;

procedure TestIniName;
begin
  Check('ini in de gegevensmap', RolandDataDir + ChangeFileExt(ExtractFileName(ParamStr(0)), '.ini'),
    RolandIniName);
  Check('naam van het programma', 'TestRolandPaths.ini', ExtractFileName(RolandIniName));
end;

begin
  TestDataDir;
  TestIniName;
  WriteLn(gChecks - gFails, ' van ', gChecks, ' controles goed');
  if gFails > 0 then
    Halt(1);
end.
