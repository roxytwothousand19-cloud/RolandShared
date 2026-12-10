unit uSupport;

{$IFDEF FPC}
  {$MODE Delphi}
{$ENDIF}

{ Vrijwillig steunen van een programma: er is geen code of sleutel. De gebruiker kan zelf een
  bedrag overmaken via de betaalpagina; het programma werkt altijd volledig. Geen UI. }

interface

const
  { De betaalpagina (PayPal.Me). }
  SUPPORT_PAYPAL_URL = 'https://paypal.me/roxyroxtar';

{ Heeft de gebruiker -nosplash of -snap meegegeven (dan geen startscherm)? }
function SplashSuppressed: Boolean;

implementation

uses
{$IFDEF FPC}
  SysUtils;
{$ELSE}
  System.SysUtils;
{$ENDIF}

function SplashSuppressed: Boolean;
var
  lI: Integer;
begin
  Result := False;
  for lI := 1 to ParamCount do
    if SameText(ParamStr(lI), '-nosplash') or SameText(ParamStr(lI), '/nosplash') or
       SameText(ParamStr(lI), '-snap') then
      Result := True;
end;

end.
