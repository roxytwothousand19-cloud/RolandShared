# Werkafspraken voor de projecten in deze map

Dit bestand geldt voor alle projecten hieronder en voor `RolandShared`. Lees het aan het begin van elke sessie.
Projecten: `MC303_V2` (Lazarus), `VM3100pro` (Lazarus), `VSR-FMX` (Delphi FMX), `RolandShared` (gedeelde units).

## Taal
- Opmerkingen, README's en uitleg zijn in het Nederlands. Identifiers zijn Engels/vakjargon (`BuildDT1`, `SetFromDevice`).

## Gedeelde code
- `RolandShared` is de vaste plek voor alle gedeelde code. Alles wat meer dan een programma gebruikt of kan gebruiken staat daar, ook nieuwe code. Kijk daar eerst voordat je iets nieuws schrijft.
- Wat in `RolandShared` hoort: de stijl (thema, kleuren, lettertype, besturingselementen en dit stijldocument), MIDI (SysEx, kanalen, RtMidi), audio-bibliotheken en andere hulpcode. Zet dit nooit in een los project.
- Een nieuwe categorie (bijvoorbeeld audio) krijgt een eigen submap in `RolandShared`, met een eigen sectie in `RolandShared\README.md`.
- Pas een RolandShared-unit alleen aan als dat bedoeld is, en controleer dat de andere projecten er niet door breken.
- Alles in `RolandShared` moet ook onder Delphi FireMonkey (FMX) compileren, naast Lazarus/Free Pascal (`{$MODE Delphi}` voor de gedeelde units). Het VSR-FMX-project is het voorbeeld: volg dat, dan werkt het al.
- Eigen UI-code in `RolandShared` mag dus niet alleen van LCL of BGRABitmap afhangen.

## Naamgeving
- Units: `uNaam.pas`. Types: `TNaam`.
- Prefixen (vast, in alle projecten): `l` = lokale variabele (`lI`, `lPart`), `A` = argument/parameter (`ANaam`), `F` = member/veld (`FNaam`).
- Constanten: `cNaam` of `UPPER_SNAKE` voor vaste waarden uit apparaatdocumentatie (`VM_CHANNELS`, `ROLAND_MAX_DT1_DATA`).
- Roland-specifiek: prefix `uRoland...` (gedeeld), `uVm...` (VM-3100Pro), `uVsr...` (VSR-stijl).

## Opbouw
- Scheid model, MIDI/SysEx en UI. Een model heeft geen UI en geen MIDI; een kanaal heeft geen UI.
- Een waarde van het apparaat gaat via `SetFromDevice` (niet terugsturen), een waarde van de gebruiker via `SetFromUser`.
- Beschrijf bij elke publieke declaratie in `{ ... }` wat hij doet en wat hij teruggeeft, boven de declaratie.

## Projectmap
- `src\` bronnen, `tests\` console-tests (fpc), `docs\` documentatie, `tools\` scripts, `bin\` uitvoer, `.build\` tijdelijke build, `backup\`.
- Elk project heeft een `README.md` met build-opdracht, tests en bekende beperkingen.

## Bouwen en testen
- Lazarus-projecten: `lazbuild <Project>.lpi`. Tests: `fpc` vanuit `tests\` met uitvoer naar `..\.build`.
- Alleen Lazarus/Free Pascal kan vanaf de commandoregel bouwen. Delphi Community Edition niet: Delphi-projecten (VSR-FMX) bouwt de eigenaar zelf in de IDE. Probeer Delphi dus niet te compileren.
- Draai na een wijziging de relevante tests voordat je klaar meldt.

## Niet doen
- Geen nieuwe afhankelijkheden zonder te vragen.
- Niet in mappen buiten deze vier werken.
- Geen gegenereerde bestanden met de hand aanpassen (bijv. `uVmFxData.pas`, gemaakt met `tools\genfx.pl`).

## Git
- Zet bij een commit naar de repos van de eigenaar geen `Co-Authored-By` van Claude en geen andere Claude-vermelding in het commitbericht of in een pull request.
