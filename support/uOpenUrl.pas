unit uOpenUrl;

{$IFDEF FPC}
  {$MODE Delphi}
{$ENDIF}

{ Een link openen in de browser van het systeem (bijv. de PayPal-pagina).
  Lazarus: LCLIntf.OpenURL. Delphi: per platform (Windows, macOS, Android, iOS). Geen UI, geen MIDI. }

interface

{ Opent AUrl; False als dat niet lukte (dan kan de aanroeper de link tonen). }
function OpenUrl(const AUrl: string): Boolean;

implementation

{$IFDEF FPC}

uses
  LCLIntf;

function OpenUrl(const AUrl: string): Boolean;
begin
  Result := LCLIntf.OpenURL(AUrl);
end;

{$ELSE}

uses
  System.SysUtils
{$IF Defined(MSWINDOWS)}
  , Winapi.Windows, Winapi.ShellAPI
{$ELSEIF Defined(ANDROID)}
  , Androidapi.JNI.GraphicsContentViewText, Androidapi.JNI.Net, Androidapi.Helpers
{$ELSEIF Defined(IOS)}
  , iOSapi.Helpers, Macapi.Helpers
{$ELSEIF Defined(MACOS)}
  , Posix.Stdlib
{$ENDIF}
  ;

function OpenUrl(const AUrl: string): Boolean;
{$IF Defined(ANDROID)}
var
  lIntent: JIntent;
{$ENDIF}
begin
  Result := False;
  try
{$IF Defined(MSWINDOWS)}
    Result := ShellExecute(0, 'open', PChar(AUrl), nil, nil, SW_SHOWNORMAL) > 32;
{$ELSEIF Defined(ANDROID)}
    lIntent := TJIntent.JavaClass.init(TJIntent.JavaClass.ACTION_VIEW,
      TJnet_Uri.JavaClass.parse(StringToJString(AUrl)));
    TAndroidHelper.Activity.startActivity(lIntent);
    Result := True;
{$ELSEIF Defined(IOS)}
    Result := TiOSHelper.SharedApplication.openURL(StrToNSUrl(AUrl));
{$ELSEIF Defined(MACOS)}
    // de link is een vaste tekst uit het programma, geen invoer van de gebruiker
    Result := _system(PAnsiChar(AnsiString('open "' + AUrl + '"'))) = 0;
{$ENDIF}
  except
    Result := False;
  end;
end;

{$ENDIF}

end.
