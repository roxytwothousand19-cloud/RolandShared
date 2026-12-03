program KnobSheet;

{$mode objfpc}{$H+}

{ Tekent een aantal draaiknoppen, LED-displays en faders in een venster en slaat dat op als PNG, om
  het uiterlijk te controleren zonder de editor te starten. Bouwen: lazbuild KnobSheet.lpi (vanuit deze map).
  Gebruik: KnobSheet.exe [bestand.png]   (standaard knobs.png naast de exe) }

uses
  Interfaces, Classes, SysUtils, Forms, Controls, Graphics, uKnob, uKnobPaint, uSegDisplay,
  uFader;

const
  cGrey = $A4A0A0;                   // het grijs van het oude programma (BGR)
  cDialValues: array[0..4] of Integer = (0, 32, 64, 96, 127);

var
  lForm: TForm;
  lFile: string;

function NewKnob(AX, AY, AValue, AMin, AMax: Integer; AStyle: TKnobStyle;
  const ALabels: array of string; AWidth: Integer = 44; AHeight: Integer = 44): TKnob;
var
  i: Integer;
begin
  Result := TKnob.Create(lForm);
  Result.Parent := lForm;
  Result.SetBounds(AX, AY, AWidth, AHeight);
  Result.Style := AStyle;
  Result.SetRange(AMin, AMax, (AMin + AMax) div 2);
  for i := 0 to High(ALabels) do
    Result.Labels.Add(ALabels[i]);
  Result.Value := AValue;
end;

function NewDisplay(AX, AY, ADigits, AValue: Integer; AColor: TColor = TColor($1414E4);
  const AText: string = ''; AZeroPad: Boolean = True): TSegDisplay;
begin
  Result := TSegDisplay.Create(lForm);
  Result.Parent := lForm;
  Result.Digits := ADigits;
  Result.ZeroPad := AZeroPad;
  Result.LitColor := AColor;
  Result.Left := AX;
  Result.Top := AY;
  if AText <> '' then
    Result.Text := AText
  else
    Result.Value := AValue;
end;

function NewFader(AX, AY, AWidth, AHeight, AValue: Integer; AVertical: Boolean = False): TFader;
begin
  Result := TFader.Create(lForm);
  Result.Parent := lForm;
  Result.SetBounds(AX, AY, AWidth, AHeight);
  Result.Vertical := AVertical;
  Result.SetRange(0, 127, 100);
  Result.Value := AValue;
end;

var
  i: Integer;
  lKnob: TKnob;
  lFader: TFader;
begin
  Application.Initialize;
  lForm := TForm.CreateNew(Application);
  lForm.Color := cGrey;
  lForm.BorderStyle := bsSingle;
  lForm.ClientWidth := 690;
  lForm.ClientHeight := 410;
  lForm.Position := poScreenCenter;

  // rij 1: doorlopende knoppen op 0, 32, 64, 96 en 127, daarna een uitgeschakelde
  for i := 0 to 4 do
    NewKnob(20 + i * 56, 16, cDialValues[i], 0, 127, ksDial, []);
  lKnob := NewKnob(300, 16, 80, 0, 127, ksDial, []);
  lKnob.Enabled := False;
  lKnob := NewKnob(356, 16, 80, 0, 127, ksDial, []);   // met focus

  // rij 2: keuzeknoppen
  NewKnob(20, 90, 3, 0, 7, ksSelector,
    ['Room 1', 'Room 2', 'Room 3', 'Hall 1', 'Hall 2', 'Plate', 'Delay', 'Panning Delay'], 220, 76);
  NewKnob(280, 90, 5, 0, 7, ksSelector, ['0', '1', '2', '3', '4', '5', '6', '7'], 110, 76);
  NewKnob(420, 90, 2, 0, 7, ksSelector,
    ['Chorus 1', 'Chorus 2', 'Chorus 3', 'Chorus 4', 'Feedback chorus', 'Flanger',
     'Short Delay', 'Short Delay (FB)'], 240, 76);

  // rij 3: LED-displays: waarden, zonder voorloopnullen, negatief, te groot, groen, tekst
  NewDisplay(20, 180, 3, 70);
  NewDisplay(80, 180, 3, 0);
  NewDisplay(140, 180, 3, 127);
  NewDisplay(200, 180, 3, 5, TColor($1414E4), '', False);
  NewDisplay(260, 180, 3, -63);
  NewDisplay(320, 180, 3, 1000);
  NewDisplay(380, 180, 2, 8, TColor($28C828));
  NewDisplay(425, 180, 4, 0, TColor($1414E4), 'PAn');
  NewDisplay(490, 180, 5, 0, TColor($1414E4), 'EdIt 0');
  NewDisplay(580, 180, 3, 303);
  NewDisplay(20, 214, 3, 64).Height := 32;

  // rij 4: faders: liggend op 0, 50, 100 en 127, een uitgeschakelde, een met focus, en staand
  NewFader(20, 270, 100, 20, 0);
  NewFader(130, 270, 100, 20, 50);
  NewFader(240, 270, 100, 20, 100);
  NewFader(350, 270, 100, 20, 127);
  NewFader(460, 270, 100, 20, 80).Enabled := False;
  lFader := NewFader(570, 270, 100, 20, 80);
  NewFader(20, 300, 160, 28, 90);
  NewFader(190, 300, 160, 28, 30);
  NewFader(430, 296, 20, 100, 70, True);
  NewFader(460, 296, 20, 100, 0, True);
  NewFader(490, 296, 28, 100, 127, True);

  lForm.Show;
  lFader.SetFocus;
  lKnob.SetFocus;
  Application.ProcessMessages;

  if ParamCount >= 1 then
    lFile := ParamStr(1)
  else
    lFile := ExtractFilePath(ParamStr(0)) + 'knobs.png';
  with TPortableNetworkGraphic.Create do
  try
    Assign(lForm.GetFormImage);
    SaveToFile(lFile);
  finally
    Free;
  end;
  WriteLn(lFile);
end.
