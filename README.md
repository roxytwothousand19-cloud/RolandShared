# RolandShared

Gedeelde Pascal-units voor programma's die met Roland-apparaten praten via MIDI SysEx, en de
besturingselementen (knoppen, faders, displays) die ze daarbij gebruiken. Bedoeld voor Delphi
(FireMonkey) en Lazarus / Free Pascal. De units zijn gewone bronbestanden zonder
componentregistratie: zet de map in het zoekpad van je project. Zet elke unit die je project gebruikt
ook in de projectbestanden, zodat hij in de IDE bij het project staat: in Lazarus in de `uses` van de
`.lpr` en in de `.lpi` (Project Inspector), in Delphi in de `uses` van de `.dpr` (met `in '<pad>'`) en
in de `.dproj`. Ook een unit die je alleen via een andere unit gebruikt (zoals `uRolandWatch`, die
`uRolandChannel`, `uRolandConnection` en `uRolandMidiCheck` nodig heeft).

Gebruikt door:

- de VSR-880-recorder (`VSR880_fmx`)
- de MC-303-editor (`MC303_Editor`)
- de VM-3100Pro-editor (`VM3100Pro`)
- de DR-202-editor (`DR202`)
- de VS-840EX-afstandsbediening (`VS840`)

## Inhoud

| Bestand | Wat het doet |
|---|---|
| `uRolandSysEx.pas` | RQ1- en DT1-berichten bouwen en lezen, Roland-checksum, adressen. Geen MIDI-toegang en geen UI. |
| `uRolandChannel.pas` | Een SysEx-kanaal naar een Roland-apparaat: MIDI-poorten openen, een wachtrij met minimale afstand tussen berichten, ontvangen DT1-berichten doorgeven. Geen UI. |
| `uRolandConnection.pas` | Wat elk editorvenster rond de verbinding doet: `RolandReadPorts` / `RolandWritePorts` (sectie `[midi]`), `RolandFindPort` (bewaarde poort terugvinden), `RolandConnect` (openen plus Identity Request) en `RolandLogMidi`. Geen UI. |
| `uRolandPaths.pas` | Waar het programma zijn eigen bestanden schrijft: `RolandDataDir` (op macOS `~/Library/Application Support/<programma>/`, elders de map van het programma) en `RolandIniName` (het ini-bestand daarin). Alleen SysUtils, Delphi-compatibel. |
| `uRolandWatch.pas` | `TRolandWatch`: bewaakt de verbinding zoals het MIDI-tabblad van de VSR (poort kiezen met `CyclePort`, regelmatig een Identity Request, TX/RX/antwoord in de laatste 8 s, `RunTest`). `RolandWatchChecks` maakt de vier regels voor `TRolandMidiView`; een editor zet er eigen regels achter. De poort- en antwoordfuncties zijn virtueel: de VSR-recorder (`TVsrConnection`) vult ze in met zijn eigen MIDI-objecten, de andere editors gebruiken een `TRolandChannel`. `OnAsk` vraagt bij elke controle iets extra's (een RQ1 voor een apparaat zonder Identity Request), `NoteAnswer` meldt een antwoord dat het kanaal niet herkent (een apparaat dat geen Roland is). Geen UI. |
| `uRolandMidiSetup.pas` | Het MIDI SETUP-venster voor elk Roland-apparaat (LCL, VSR-oranje): per apparaat kies je de controles (poort in/uit, uit open, in open, antwoord op SysEx, ontvangt C.C./MTC/SysEx/noten/programma) met `RolandSetupSpec`; eigen uitleg met `RolandSetupHint`; `RunRolandMidiSetup(Channel, Spec, In, Out)`. De verbinding bewaakt het met `TRolandWatch`: een klik op de poortregel kiest de volgende poort met een ingang en uitgang met dezelfde naam. |
| `uRolandMidiCheck.pas` | De regels van zo'n MIDI-scherm (`TMidiChecks`) met `MidiChecksAllOk` en `MidiChecksEqual`. Geen UI, dus de code die de regels maakt is met gewone FPC te testen. |
| `controls\uRolandMidiView.pas` | Het MIDI-tabblad van de VSR als losse control (Lazarus en FMX): regels met vinkje of kruis, uitleg en eindmelding. Weet niets van MIDI: `SetChecks`, `OnCheckClick`, `OnClose`; `ShowClose` uit voor een vaste pagina (MC-303). |
| `controls\` | De besturingselementen die hergebruikt worden: knop, LED-display, fader, LED-schakelaar, glasknop, keuzebox, envelope-tekening en een schaalhulp. Zie "Besturingselementen". |
| `uMidiMessages.pas` | Noten, controllers, bank/program, NRPN, song en transport als bytes, en NRPN teruglezen. |
| `uRolandScan.pas` | `TRolandScanner`: zoekt laag voor laag welke adressen een apparaat zonder adresdocumentatie beantwoordt (RQ1 sturen, DT1 terug). Geen MIDI en geen klok. |
| `uRolandGuess.pas` | Raadt het Model-ID uit een ontvangen RQ1- of DT1-bericht. Geen MIDI en geen UI. |
| `uMidiMmc.pas` | MIDI Machine Control (MMC): transport, locate, locators en Track Record Ready bouwen en lezen. Geen MIDI-toegang en geen UI. |
| `uSysExFile.pas` | `.syx`-bestanden splitsen, lezen en schrijven. |
| `uRolandBulk.pas` | `TRolandBulkDump`: een bulk dump (DT1-berichten) bewaren, per byte lezen en wijzigen, op adres vergelijken. |
| `uRolandBulkTransfer.pas` | Verloop van ontvangen (wanneer is de dump compleet) en terugsturen (met pauzes), zonder MIDI en zonder klok. |
| `style\` | De default style voor Lazarus en FMX. Zie "Default style". |
| `rtmidi\` | RtMidi: de Pascal-koppeling, DLL's, statische bibliotheken en het buildscript. Zie `rtmidi\README-RtMidi.md`. |
| `tests/TestRolandScan.pas` | Controleert de scanner met een nagebootst apparaat en het raden van het Model-ID. |
| `tests/TestMidiMmc.pas` | Controleert `uMidiMmc` met de berichten uit de MMC-beschrijving van de VS-840EX. |
| `tests/TestRolandSysEx.pas` | Consoleprogramma dat `uRolandSysEx` controleert met berichten uit de Roland-documentatie. |
| `tests/TestKnobModel.pas`, `TestSegModel.pas`, `TestFaderModel.pas`, `TestEnvelope.pas` | Consoleprogramma's voor de rekenlagen van knop, display, fader en envelope. |
| `tests/KnobSheet.lpr` | Tekent knoppen, displays en faders en slaat ze op als PNG, om het uiterlijk te bekijken. |
| `tests/TestRolandChannel.pas` | Controleert de wachtrij, en het echt verzenden en ontvangen als er een virtuele MIDI-poort is die terugstuurt (VSLoop-A, VSLoop-B of loopMIDI). |
| `tests/TestRolandWatch.pas` | Controleert `uRolandWatch` met een nagebootst apparaat: poortparen, volgende poort, de timers, de test en de regels. |
| `tests/TestRolandConnection.pas` | Controleert poorten terugvinden, de ini en het logboek van `uRolandConnection`. |
| `tests/TestRolandPaths.pas` | Controleert de gegevensmap per platform en het ini-bestand van `uRolandPaths`. |

## uRolandSysEx

Roland-apparaten gebruiken allemaal dezelfde berichtopbouw, alleen de lengte van het model-ID en van
het adres verschilt. Dat zit in een `TRolandProfile`:

| Apparaat | Model-ID | Adres en grootte |
|---|---|---|
| VSR-880 | `00 29` (VS-880EX-modus: `00 14`) | 3 bytes |
| MC-303 | `00 03` | 4 bytes |

```
RQ1  F0 41 <dev> <model> 11 <adres> <grootte> <sum> F7
DT1  F0 41 <dev> <model> 12 <adres> <data..>  <sum> F7
```

Een adres is hier één `Integer` met 7 bits per byte, zodat je ermee kunt rekenen:
`RolandAddr([$01, $00, $18]) + 20` is het adres 20 bytes verderop.

```pascal
uses uRolandSysEx;

var
  MC303: TRolandProfile;
  Msg: TBytes;
begin
  MC303 := RolandProfile([$00, $03], 4);

  // Reverb Macro (00 40 01 30) op Delay (06) zetten
  Msg := BuildDT1(MC303, $10, RolandAddr([$00, $40, $01, $30]), [$06]);
  // F0 41 10 00 03 12 00 40 01 30 06 09 F7

  // Een ontvangen bericht lezen
  if ParseDT1(MC303, Received, DeviceId, Address, Data) then
    ...
end;
```

Functies:

- `RolandProfile(ModelId, AddrLen)` maakt een profiel.
- `BuildRQ1`, `BuildDT1` en `ParseDT1` bouwen en lezen berichten.
- `RolandChecksum`, `RolandAddr` en `RolandAddrBytes` zijn de hulpfuncties.

Regels:

- Een databyte, adresbyte of model-ID boven `7F` geeft een `ERolandSysEx`.
- Een DT1 mag hooguit 128 databytes hebben (`ROLAND_MAX_DT1_DATA`). Langere data moet in pakketten
  worden verstuurd, met minstens 40 ms ertussen (MC-303). Dat splitsen en wachten hoort bij de code
  die de berichten verstuurt, niet in deze unit.
- `ParseDT1` geeft `False` bij een verkeerd model-ID, een foute checksum, een te kort bericht of een
  ander commando dan DT1. Een apparaat dat meerdere model-ID's gebruikt (zoals de VSR-880) krijgt
  daarom één profiel per model-ID.

## uRolandChannel

Het kanaal naar het apparaat. Het heeft geen eigen klok: `Poll` krijgt de tijd (in ms) van de
aanroeper, bijvoorbeeld vanuit een timer van 10 ms.

```pascal
uses uRolandSysEx, uRolandChannel;

Channel := TRolandChannel.Create(RolandProfile([$00, $03], 4), $10, 40, 'MC303');
Channel.OnDt1 := @Dt1Ontvangen;               // elk ontvangen, geldig DT1
Channel.Open('Steinberg UR22-1', 'Steinberg UR22-1');   // een deel van de poortnaam is genoeg

// elke 10 ms:
Channel.Poll(GetTickCount64);

Channel.SendData(adres, [waarde]);            // DT1
Channel.RequestData(adres, 1);                // RQ1
Channel.RequestIdentity;                      // universele Identity Request
```

- De wachtrij houdt minstens `AMinIntervalMs` (hier 40 ms) tussen twee berichten, want Roland-apparaten
  verwerken geen berichten die te dicht op elkaar komen. `Poll` stuurt er hooguit een per keer.
- Een `SendData` naar een adres dat al in de wachtrij staat vervangt de wachtende waarde. Draait
  iemand aan een knop, dan gaat alleen de laatste waarde mee en loopt de wachtrij niet achter.
- `OnMidi` meldt elk verstuurd en ontvangen bericht, voor een monitor of logboek.
- Windows zet een volgnummer achter de poortnamen (`Steinberg UR22-1 0`) dat kan veranderen. Geef
  daarom bij `Open` de naam zonder volgnummer.
- Het kanaal heeft RtMidi nodig: zet ook `RolandShared\rtmidi\rtmidi-dll` in het zoekpad.

`SendNow(bericht)` stuurt meteen, buiten de wachtrij om (noten, controllers, bulk dump).

Voor poortnamen en logboeken: `RolandStripPortIndex(naam)` haalt het volgnummer van Windows weg en
`RolandHexString(bytes)` geeft de bytes als hex.

## Audio (audio\)

Units voor Roland VS-audio: RDAC-bestanden van een VS-recorder ontcijferen en als WAV schrijven. Alles
zonder UI, in `{$MODE Delphi}` en bedoeld om ook onder Delphi (FMX) te compileren (daar nog niet
gecontroleerd). Gebruikt door `rdac2wav`. De decoder is een Pascal-bewerking van de C-code van Randy
Gordon (<https://github.com/randygordon/rdac>, LGPL).

| Unit | Wat het doet |
|---|---|
| `uRdacTypes` | Modi (MTP, VSR, MT1, MT2, M16, M24, CDR), modellen en wat per modus vastligt (bloklengte, bitdiepte, kanalen). |
| `uRdacBits` | Tekenuitbreiding, opschuiven met afrondingsbit, interpolatie en begrenzen. |
| `uRdacPatternTypes`, `uRdacPatternData` | De patroontabellen als gegevens. `uRdacPatternData` is gegenereerd (`rdac2wav\tools\genpatterns.pl`): niet met de hand aanpassen. |
| `uRdacCompressed` | Een blok MTP, MT1 of MT2 decoderen naar 16 samples (`RdacDecodeCompressed`). |
| `uRdacPcm` | Een blok M16, M24 of CDR decoderen. |
| `uRdacDecoder` | `TRdacDecoder`: onthoudt het vorige sample en kiest per modus de blokdecoder. |
| `uRdacLayout` | Blokken per cluster en opvulbytes (MT2, M24), aantal blokken in een bestand. |
| `uByteSwap` | Omgewisselde bytepaartjes (bestand uit een schijfkopie) rechtzetten. |
| `uWavWriter` | WAV-header bouwen en samples inpakken (16 of 24 bit). |
| `uVsSongInfo` | Het SONG-bestand lezen: model, songnaam, samplefrequentie en modus. |
| `uRdacAnalyze` | De modus raden uit de bytes (gladheid van het ontcijferde geluid). |
| `uRdacDetect` | Alles automatisch bepalen: SONG-bestand, extensie, analyse, standaardwaarden. |
| `uRdacConvert` | Een RDAC-bestand omzetten naar WAV, met voortgang en annuleren. |
| `uRdacBlockReader` | Een RDAC-bestand blok voor blok lezen vanaf een gekozen blok (met opvulling en omgewisselde bytes). |
| `uVsEventList` | De EVENTLST lezen (VS-1680, VS-1880): welke stukken van welke opname op welke V-track en tijd staan. |
| `uVsVTrackExport` | Een V-track als WAV schrijven zoals hij in de song klinkt (stilte, stukken uit de opnames). |

Zoekpad: `..\RolandShared\audio`.

Tests (vanuit `tests`): `TestRdacDecode.pas` vergelijkt de decoder met `uRdacReference.pas`, een letterlijke
Pascal-vertaling van de C-code die `rdac2wav\tools\genreference.pl` genereert; `TestRdacConvert.pas`
test indeling, WAV, SONG, detectie en het omzetten van hele bestanden; `TestVsEventList.pas` test EVENTLST,
`uRdacBlockReader` (tegen het omzetten van hele bestanden) en de V-track export.

```
fpc -Fu..\audio -FE..\.build -FU..\.build TestRdacDecode.pas
..\.build\TestRdacDecode.exe
fpc -Fu..\audio -FE..\.build -FU..\.build TestRdacConvert.pas
..\.build\TestRdacConvert.exe
fpc -Fu..\audio -FE..\.build -FU..\.build TestVsEventList.pas
..\.build\TestVsEventList.exe
```

## Ondersteuning en startscherm (support\)

Startscherm en hartknop voor programma's die gratis zijn maar waar je vrijwillig voor kunt betalen. Er is
geen code of sleutel: de gebruiker maakt zelf een bedrag over via de betaalpagina (PayPal.Me) en het
programma werkt altijd volledig.

| Unit | Inhoud |
|---|---|
| `uSupport` | Zonder UI: `SUPPORT_PAYPAL_URL` en `SplashSuppressed` (`-nosplash`, `-snap`). Delphi-compatibel. |
| `uSupportUi` | Lazarus, in de default style: `ShowSupportSplash(titel, ondertitel)` (kort scherm met knop naar PayPal, sluit na 4 s of bij een klik) en `OpenSupportPage`. |
| `uOpenUrl` | Opent een link in de browser (kopie uit VSR-FMX). |

De hartknop is een `TToolButton` met `Icon := tiHeart`, `IconColor := clHot`, die `OpenSupportPage` aanroept.

## Default style (style\)

De stijl van de VSR-recorder met een kleurenschema per apparaat. Alle maten in logische eenheden en
dezelfde broncode voor Lazarus (met BGRABitmap) en Delphi FMX. De FMX-kant van de nieuwe units is nog
niet in Delphi gecompileerd.

| Unit | Wat het is |
|---|---|
| `uTheme` | De kleuren als `TColorScheme`; `ApplyColorScheme` vóór het maken van de schermen. |
| `uGfxLcl`, `uGfxFmx`, `uDraw` | Tekenlaag: `TViewControl` en tekenhulpjes (ook van de VSR-recorder; schaal met de omgevingsvariabele `ROLAND_SCALE`). |
| `uToolButton` | Knop met tekst of pictogram. |
| `uStyleControl`, `uStylePage` | Basisbesturing, en een pagina met panelen en teksten die de besturingen maakt (`AddButton`, `AddKnob`, ...). |
| `uStyleKnob`, `uStyleStepper`, `uStylePad` | Draaiknop (rekent met `controls\uKnobModel`), keuze met pijlen, speelpad. |
| `uStyleList`, `uStyleHexView`, `uStyleLcd` | Lijst (logboek), hex-weergave met adressen, tweeregelig display. |
| `uStyleProgress` | Voortgangsbalk (`Value` 0 tot 1). |
| `uStylePlatform` | Bestandsvensters, ja/nee-vraag, klok en plaatsen van controls. |

Zoekpad: `..\RolandShared\style` en `..\RolandShared\controls`.

## Besturingselementen (controls)

In `controls\` staan de besturingselementen van de MC-303-editor. Het zijn gewone units zonder
componentregistratie: maak ze in code (`TKnob.Create(Self)`, `Parent` zetten) en zet de map in het
zoekpad. Ze zijn gemaakt voor Lazarus (LCL) en tekenen met
[BGRABitmap](https://github.com/bgrabitmap/bgrabitmap), dat naast `RolandShared` moet staan zoals in de
README van de MC-303-editor (`..\..\lazarus-packages\bgrabitmap\bgrabitmap` vanaf een projectmap naast
`RolandShared`). De rekenlagen (`...Model`) hebben geen tekenwerk en geen LCL nodig en zijn dus ook los te
testen en te gebruiken in FMX.

| Unit | Wat het is |
|---|---|
| `uKnob`, `uKnobModel`, `uKnobPaint` | `TKnob`: een draaiknop, als ronde knop met een ring van streepjes of als keuzeknop met de namen van de standen eromheen. Model: waarde, hoek en hoe muis, wiel en toetsen de waarde veranderen. Paint: tekent op een BGRABitmap. |
| `uSegDisplay`, `uSegModel`, `uSegPaint` | `TSegDisplay`: het rode zevensegmentdisplay. `Value` toont een getal in `Digits` cijfers (`070`; te groot: `---`), `Text` letters die met zeven segmenten kunnen, `LitColor` de kleur. |
| `uFader`, `uFaderModel`, `uFaderPaint` | `TFader`: een schuif, liggend of staand (`Vertical`), met dezelfde bediening als de knop. |
| `uLedSwitch` | `TLedSwitch`: een kleine schakelaar met een ledje (standaard groen). |
| `uGlassButton` | `TGlassButton`: een knop in de vorm van de VSR-880-knopjes, van wit doorschijnend glas met een ledje bovenin dat rood brandt als de knop aan staat (`Down`). `AutoToggle` laat een klik wisselen, `GroupIndex` maakt van knoppen een groep waarvan er een aan staat, en `Tint` geeft het glas een kleur (oranje voor een tabblad dat aandacht vraagt). De API lijkt op die van `TSpeedButton`. |
| `uChoiceBox` | `TChoiceBox`: een keuzebesturing in de stijl van de stappers van de VSR-880, in plaats van een uitklaplijstje: een pijl naar links, het gekozen item in een zwart vak en een pijl naar rechts. De pijlen, het muiswiel en de pijltoetsen kiezen het vorige of volgende item (rondlopend); een klik op het vak opent een lijst, zwart op wit met het item onder de muis wit op zwart. `AddHeader` zet een kopje in de lijst (wit op zwart, niet te kiezen) en `AddItem` geeft een item een getal mee (`Tag`). `Items`, `ItemIndex`, `Text` en `OnChange` werken als bij een `TComboBox`; `OnChange` komt alleen bij een keuze van de gebruiker. |
| `uEnvelopeView`, `uEnvelopeModel` | Een schets van een omhullende (attack, decay, release met een vast plateau), voor een apparaat zonder sustain-parameter. |
| `uScaler` | `TScaler`: schaalt alles onder een besturing naar een percentage, steeds vanaf de ontwerpmaat (op 100%), dus zonder afrondingsverschil als je terugschaalt. Besturingen die later bijkomen worden op de huidige schaal gezet; een besturing met `Tag = cScaleSkipTag` doet niet mee. |

Bediening van knop en fader: slepen (met Shift fijn), klikken (keuzeknop: rond de knop), het muiswiel
(een stap, met Shift een tiende van het bereik), de toetsen (pijlen, PgUp/PgDn, Home/End) en
dubbelklikken (terug naar de standaardwaarde). `SetValueSilent` zet een waarde zonder `OnChange`, voor
een waarde die van het apparaat zelf komt.

`tests\KnobSheet.lpr` tekent knoppen, displays en faders in een venster en slaat dat op als PNG, om het
uiterlijk te controleren zonder een programma te starten (`lazbuild KnobSheet.lpi`, dan
`..\.build\KnobSheet.exe knobs.png`).

### VSR-recorderstijl (`uVsr*`)

Besturingen in het uiterlijk van de VSR-recorder (donkerblauw, Consolas, blauw accent), voor Lazarus
(LCL) met BGRABitmap. Ze kennen geen MIDI en geen apparaat: je koppelt ze via `OnChange` en `Value`.

| Unit | Wat het is |
|---|---|
| `uVsrTheme` | De kleuren (`clVsr...`, BGR) en het lettertype (`VSR_FONT`). |
| `uVsrControl` | `TVsrControl`: de basis (BGRA-buffer, hover, `Title`). |
| `uVsrKnob`, `uVsrFader` | `TVsrKnob` (ook bipolair) en `TVsrFader` (staand, met nulstreepje): slepen, shift voor fijn, wiel, toetsen, dubbelklik reset. |
| `uVsrButton` | `TVsrButton`: knop in de soorten accent, mute, solo, rec, led en tab; `GroupIndex` voor tabs. |
| `uVsrChoice` | `TVsrChoice`: pijlen plus een uitklaplijst in kolommen. |
| `uVsrMatrix` | `TVsrMatrix`: een raster van rijen en kolommen met schakelaars en sendknoppen. |
| `uVsrStrip` | `TVsrStrip`: een complete mixerstrip zoals bij de VSR: titel, ingang, twee sends met schakelaar, busknoppen (`SetBuses(['12','34','56','78'])`), EQ, pan, waarde, fader en M/S/R/L. `Parts` kiest wat erop staat; de fader krijgt de overgebleven hoogte. De besturingen zijn properties (`Fader`, `PanKnob`, `Bus[i]`, ...) om aan eigen gegevens te koppelen. |

## Gebruik in een project

Voeg de map toe aan het zoekpad. Staat `RolandShared` naast je project, dan is dat `..\RolandShared`, en een map
dieper (bijvoorbeeld `Lazarus\VSR-FMX`) `..\..\RolandShared`. Voor de besturingselementen komt daar `controls`
bij (`..\RolandShared\controls`) en BGRABitmap.

De units van de SysEx-code compileren onder Delphi en onder Free Pascal (`{$MODE Delphi}`). De
besturingselementen zijn voor Lazarus.

## Compileren

Ik compileer alleen met Lazarus / Free Pascal (`lazbuild`, `fpc`). Delphi Community Edition heeft geen
commandoregel-compiler die ik kan aanroepen, dus Delphi-projecten (zoals VSR-FMX) bouw ik in de Delphi-IDE.
Of de units ook onder Delphi/FMX compileren, controleer ik daar met de hand.

## Tests

Met Free Pascal, vanuit de map `tests`:

```
mkdir ..\.build
fpc -Fu.. -FE..\.build -FU..\.build TestRolandSysEx.pas
..\.build\TestRolandSysEx.exe
fpc -Fu.. -Fu..\rtmidi\rtmidi-dll -FE..\.build -FU..\.build TestRolandChannel.pas
..\.build\TestRolandChannel.exe
fpc -Fu.. -FE..\.build -FU..\.build TestRolandBulk.pas
..\.build\TestRolandBulk.exe
fpc -Fu.. -Fu..\rtmidi\rtmidi-dll -FE..\.build -FU..\.build TestRolandConnection.pas
..\.build\TestRolandConnection.exe
fpc -Fu..\controls -FE..\.build -FU..\.build TestKnobModel.pas
fpc -Fu..\controls -FE..\.build -FU..\.build TestSegModel.pas
fpc -Fu..\controls -FE..\.build -FU..\.build TestFaderModel.pas
fpc -Fu..\controls -FE..\.build -FU..\.build TestEnvelope.pas
```

De vier laatste testen de rekenlagen van de besturingselementen (knop, display, fader en envelope) en
draaien met gewone Free Pascal, zonder LCL of BGRABitmap. Draai ze met `..\.build\TestKnobModel.exe`
enzovoort. `TestFrame` in de MC-303-editor test de besturingselementen zelf (met LCL).

Het programma meldt hoeveel controles slagen en stopt met een foutcode als er een mislukt. De
verwachte berichten komen uit de MIDI Implementation van de MC-303 en uit de VSR-880-notities.
