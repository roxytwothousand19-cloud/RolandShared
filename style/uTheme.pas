unit uTheme;

{$IFDEF FPC}
  {$MODE Delphi}
{$ENDIF}

{ De kleuren en het lettertype van de default style. De vorm is die van de VSR-recorder; het
  kleurenschema hoort bij het apparaat. Een editor roept ApplyColorScheme aan voordat hij zijn
  schermen maakt; zonder aanroep gelden de VSR-kleuren. }

interface

uses
{$IFDEF FPC}
  uGfxLcl;
{$ELSE}
  System.UITypes;
{$ENDIF}

type
  { Een kleurenschema, elke kleur als $AARRGGBB. }
  TColorScheme = record
    Background: TAlphaColor;     // het venster
    Panel: TAlphaColor;          // panelen en lijsten
    PanelBorder: TAlphaColor;
    ButtonFill: TAlphaColor;     // knoppen en pads
    HoverFill: TAlphaColor;      // knop onder de muis
    Accent: TAlphaColor;         // opschriften, randen van knoppen, wijzers
    Hot: TAlphaColor;            // nadruk: de grote draaiknop, waarschuwing
    Indicator: TAlphaColor;      // waarde-indicator en markering
    LightFill: TAlphaColor;      // lichte knoppen
    Ink: TAlphaColor;            // knopvlak en waardevakken
    KnobEdge: TAlphaColor;
    Text: TAlphaColor;
    TextDim: TAlphaColor;
    Lcd: TAlphaColor;            // achtergrond van het display
    LcdText: TAlphaColor;
  end;

{ Het schema van de VSR-recorder. }
function VsrColorScheme: TColorScheme;
{ Zet de kleuren van de default style. }
procedure ApplyColorScheme(const AScheme: TColorScheme);

var
  clBackground: TAlphaColor;
  clLane: TAlphaColor;
  clLaneBorder: TAlphaColor;
  clBtnFill: TAlphaColor;
  clHeaderFill: TAlphaColor;
  clAccent: TAlphaColor;
  clHot: TAlphaColor;
  clIndicator: TAlphaColor;
  clLightFill: TAlphaColor;
  clInk: TAlphaColor;
  clKnobEdge: TAlphaColor;
  clText: TAlphaColor;
  clTextDim: TAlphaColor;
  clLcd: TAlphaColor;
  clLcdText: TAlphaColor;

const
{$IFDEF MSWINDOWS}
  MonoFont = 'Consolas';
{$ELSE}
  MonoFont = 'Menlo';
{$ENDIF}

implementation

function VsrColorScheme: TColorScheme;
begin
  Result.Background := $FF2E3248;
  Result.Panel := $FF3A3F5A;
  Result.PanelBorder := $FF565D84;
  Result.ButtonFill := $FF4B5073;
  Result.HoverFill := $FF5B6080;
  Result.Accent := $FF8FA8FF;
  Result.Hot := $FFFF0055;
  Result.Indicator := $FFFF9A1F;
  Result.LightFill := $FFB5B4C3;
  Result.Ink := $FF111111;
  Result.KnobEdge := $FF3A3C42;
  Result.Text := $FFFFFFFF;
  Result.TextDim := $FF9AA0BE;
  Result.Lcd := $FF111111;
  Result.LcdText := $FF8FA8FF;
end;

procedure ApplyColorScheme(const AScheme: TColorScheme);
begin
  clBackground := AScheme.Background;
  clLane := AScheme.Panel;
  clLaneBorder := AScheme.PanelBorder;
  clBtnFill := AScheme.ButtonFill;
  clHeaderFill := AScheme.HoverFill;
  clAccent := AScheme.Accent;
  clHot := AScheme.Hot;
  clIndicator := AScheme.Indicator;
  clLightFill := AScheme.LightFill;
  clInk := AScheme.Ink;
  clKnobEdge := AScheme.KnobEdge;
  clText := AScheme.Text;
  clTextDim := AScheme.TextDim;
  clLcd := AScheme.Lcd;
  clLcdText := AScheme.LcdText;
end;

initialization
  ApplyColorScheme(VsrColorScheme);

end.
