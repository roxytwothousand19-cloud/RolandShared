unit uSupportUi;

{$MODE Delphi}

{ De schermen rond vrijwillig steunen, in de default style (alleen Lazarus):
  - het startscherm: titel, een korte tekst en een knop naar de betaalpagina; het sluit na een
    paar seconden of bij een klik.
  - OpenSupportPage: de knop met het hartje in het programma roept dit aan.
  Er is geen code en niets wordt onthouden. Alle teksten zijn Engels. }

interface

{ Toont het startscherm (tenzij -nosplash of -snap) en wacht tot het gesloten is. Aanroepen na
  Application.Initialize en voor het hoofdvenster. ATitle is de naam van het programma, ASubtitle
  een korte omschrijving. }
procedure ShowSupportSplash(const ATitle, ASubtitle: string);
{ Opent de betaalpagina in de browser; bij een fout verschijnt een melding met de link. }
procedure OpenSupportPage;

implementation

uses
  Classes, SysUtils, StrUtils, Forms, Controls, Graphics, ExtCtrls, Dialogs, uGfxLcl, uTheme,
  uStylePage, uStylePlatform, uSupport, uOpenUrl;

const
  SAsk = 'This program is free to use. If it is useful to you, you can support it with a ' +
    'small contribution. That is entirely up to you.';
  SContinue = 'CONTINUE';
  SSupport = 'SUPPORT (PAYPAL)';
  SPayOpenFailed = 'The browser could not be opened. Please go to %s';
  cSplashSeconds = 4;
  cFormWidth = 480;
  cFormHeight = 220;

procedure OpenSupportPage;
begin
  if not OpenUrl(SUPPORT_PAYPAL_URL) then
    ShowMessage(Format(SPayOpenFailed, [SUPPORT_PAYPAL_URL]));
end;

type
  TSupportSplashForm = class(TForm)
  private
    FTimer: TTimer;
    FPage: TStylePage;
    procedure PayClick(Sender: TObject);
    procedure ContinueClick(Sender: TObject);
    procedure Tick(Sender: TObject);
  public
    constructor CreateSplash(const ATitle, ASubtitle: string);
  end;

constructor TSupportSplashForm.CreateSplash(const ATitle, ASubtitle: string);
var
  lLines: TStringList;
  lIdx, lI: Integer;
begin
  inherited CreateNew(nil);
  BorderStyle := bsNone;
  Position := poScreenCenter;
  Color := ToColor(clBackground);
  ClientWidth := Px(cFormWidth);
  ClientHeight := Px(cFormHeight);
  Caption := ATitle;

  FPage := TStylePage.Create(Self);
  FPage.Parent := Self;
  PlaceControl(FPage, 0, 0, cFormWidth, cFormHeight);
  FPage.AddPanel(6, 6, cFormWidth - 12, cFormHeight - 12, '');
  lIdx := FPage.AddText(24, 20, cFormWidth - 48, 36, ATitle, 20, TTextAlign.Leading, True);
  FPage.SetTextColor(lIdx, clAccent);
  FPage.AddText(24, 58, cFormWidth - 48, 18, ASubtitle, 9);

  lLines := TStringList.Create;
  try
    lLines.Text := WrapText(SAsk, sLineBreak, [' '], 58);
    for lI := 0 to lLines.Count - 1 do
      FPage.AddText(24, 92 + lI * 18, cFormWidth - 48, 18, lLines[lI], 10);
  finally
    lLines.Free;
  end;

  FPage.AddButton(24, cFormHeight - 56, 160, 32, SSupport, PayClick);
  FPage.AddButton(cFormWidth - 24 - 112, cFormHeight - 56, 112, 32, SContinue, ContinueClick);
  FPage.OnClick := ContinueClick;            // een klik op de achtergrond sluit het scherm

  FTimer := TTimer.Create(Self);
  FTimer.Interval := cSplashSeconds * 1000;
  FTimer.OnTimer := Tick;
  FTimer.Enabled := True;
end;

procedure TSupportSplashForm.PayClick(Sender: TObject);
begin
  FTimer.Enabled := False;                   // niet sluiten terwijl de gebruiker kiest
  OpenSupportPage;
end;

procedure TSupportSplashForm.ContinueClick(Sender: TObject);
begin
  ModalResult := mrOk;
end;

procedure TSupportSplashForm.Tick(Sender: TObject);
begin
  FTimer.Enabled := False;
  ModalResult := mrOk;
end;

procedure ShowSupportSplash(const ATitle, ASubtitle: string);
var
  lForm: TSupportSplashForm;
begin
  if SplashSuppressed then
    Exit;
  lForm := TSupportSplashForm.CreateSplash(ATitle, ASubtitle);
  try
    lForm.ShowModal;
  finally
    lForm.Free;
  end;
end;

end.
