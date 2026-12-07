unit uStylePlatform;

{$IFDEF FPC}
  {$MODE Delphi}
{$ENDIF}

{ Wat tussen Lazarus en FMX verschilt en geen tekenwerk is: bestandsvensters, een ja/nee-vraag,
  de klok en het plaatsen van een gewone control in logische eenheden. }

interface

uses
{$IFDEF FPC}
  Classes, SysUtils, Controls, Dialogs, uGfxLcl;
{$ELSE}
  System.Classes, System.SysUtils, System.UITypes, FMX.Controls, FMX.Dialogs,
  FMX.DialogService;
{$ENDIF}

{ Vraagt een bestaand bestand; False bij annuleren. AExt zonder punt, bijv. 'syx'. }
function AskOpenFile(const ATitle, AExt: string; var AFileName: string): Boolean;
{ Vraagt een naam om in op te slaan; False bij annuleren. }
function AskSaveFile(const ATitle, AExt: string; var AFileName: string): Boolean;
{ Ja/nee-vraag; True bij ja. }
function AskYesNo(const AText: string): Boolean;
{ Een stijgende klok in milliseconden. }
function NowMs: Int64;
{ Zet een control in logische eenheden (1 = 1 pixel bij 96 DPI). }
procedure PlaceControl(AControl: TControl; ALeft, ATop, AWidth, AHeight: Single);

implementation

function Filter(const AExt: string): string;
begin
  Result := Format('%s (*.%s)|*.%s|All files (*.*)|*.*', [UpperCase(AExt), AExt, AExt]);
end;

function RunDialog(ADialog: TOpenDialog; const ATitle, AExt: string; var AFileName: string): Boolean;
begin
  try
    ADialog.Title := ATitle;
    ADialog.DefaultExt := AExt;
    ADialog.Filter := Filter(AExt);
    ADialog.FileName := AFileName;
    Result := ADialog.Execute;
    if Result then
      AFileName := ADialog.FileName;
  finally
    ADialog.Free;
  end;
end;

function AskOpenFile(const ATitle, AExt: string; var AFileName: string): Boolean;
var
  lDialog: TOpenDialog;
begin
  lDialog := TOpenDialog.Create(nil);
  lDialog.Options := lDialog.Options + [TOpenOption.ofFileMustExist];
  Result := RunDialog(lDialog, ATitle, AExt, AFileName);
end;

function AskSaveFile(const ATitle, AExt: string; var AFileName: string): Boolean;
var
  lDialog: TSaveDialog;
begin
  lDialog := TSaveDialog.Create(nil);
  lDialog.Options := lDialog.Options + [TOpenOption.ofOverwritePrompt];
  Result := RunDialog(lDialog, ATitle, AExt, AFileName);
end;

function AskYesNo(const AText: string): Boolean;
{$IFDEF FPC}
begin
  Result := MessageDlg(AText, mtConfirmation, [mbYes, mbNo], 0) = mrYes;
end;
{$ELSE}
var
  lAnswer: Boolean;
begin
  lAnswer := False;
  // op het bureaublad wordt de afhandeling uitgevoerd voordat de aanroep terugkeert
  TDialogService.PreferredMode := TDialogService.TPreferredMode.Sync;
  TDialogService.MessageDialog(AText, TMsgDlgType.mtConfirmation,
    [TMsgDlgBtn.mbYes, TMsgDlgBtn.mbNo], TMsgDlgBtn.mbNo, 0,
    procedure(const AResult: TModalResult)
    begin
      lAnswer := AResult = mrYes;
    end);
  Result := lAnswer;
end;
{$ENDIF}

function NowMs: Int64;
begin
{$IFDEF FPC}
  Result := Int64(SysUtils.GetTickCount64);
{$ELSE}
  Result := Int64(TThread.GetTickCount64);
{$ENDIF}
end;

procedure PlaceControl(AControl: TControl; ALeft, ATop, AWidth, AHeight: Single);
begin
{$IFDEF FPC}
  SetBoundsF(AControl, ALeft, ATop, AWidth, AHeight);
{$ELSE}
  AControl.SetBounds(ALeft, ATop, AWidth, AHeight);
{$ENDIF}
end;

end.
