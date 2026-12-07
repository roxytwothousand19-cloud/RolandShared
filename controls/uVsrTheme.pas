unit uVsrTheme;

{$mode objfpc}{$H+}

{ Uiterlijk van de VSR-recorder (RolandShared\style\uTheme) voor de LCL-besturingen die zijn uiterlijk volgen:
  het donkere blauwgrijs van het voorpaneel van de VSR-880, paneelblauw voor strips en headers, een
  lichter blauw als accent, en Consolas. De kleuren zijn dezelfde als die van de recorder, hier als TColor
  (BGR) omdat de LCL dat gebruikt. Geen afhankelijkheden. }

interface

uses
  Graphics;

const
  { De recorder: #2E3248 achtergrond, #3A3F5A banen, #565D84 randen, #4B5073 knopvulling,
    #5B6080 headers en strips (paneelblauw), #8FA8FF accent, #9AA0BE gedempte tekst, #FF0055 hot. }
  clVsrBackground = TColor($48322E);
  clVsrLane       = TColor($5A3F3A);
  clVsrLaneBorder = TColor($845D56);
  clVsrRuler      = TColor($684A44);
  clVsrBtnFill    = TColor($73504B);
  clVsrHeaderFill = TColor($80605B);
  clVsrAccent     = TColor($FFA88F);
  clVsrHot        = TColor($5500FF);
  clVsrGold       = TColor($00CCFF);
  clVsrOrange     = TColor($0098FF);       // geselecteerde knoppen: het oranje (clWarn, #FF9800) van de recorder
  clVsrTextDim    = TColor($BEA09A);
  clVsrInk        = TColor($111111);       // knopvlak, fader-baan, waardevakken
  clVsrInk2       = TColor($201B1B);       // een stap lichter, voor een uitgeschakelde knop
  clVsrKnobEdge   = TColor($423C3A);
  clVsrHandle     = TColor($CCCCCC);       // fader-hendel
  clVsrListBg     = TColor($120F0E);       // keuzelijst

  { M / S / R zoals in de mixer van de recorder }
  clVsrMuteOff = TColor($22227A);  clVsrMuteOn = TColor($3A3AE0);
  clVsrSoloOff = TColor($14738A);  clVsrSoloOn = TColor($1ED2FF);
  clVsrRecOff  = TColor($333333);  clVsrRecOn  = TColor($2A2AFF);
  clVsrGreenOn = TColor($50C878);

  VSR_FONT = 'Consolas';

implementation

end.
