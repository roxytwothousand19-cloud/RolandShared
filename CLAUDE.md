# Werkafspraken voor de projecten in deze map

Dit bestand geldt voor alle projecten hieronder en voor `RolandShared`. Lees het aan het begin van elke sessie.
Projecten: `MC303_Editor` (Lazarus), `VM3100pro` (Lazarus), `VSR-FMX` (Delphi FMX), `DR202` (Lazarus met FMX-directives), `Venom` (Lazarus met FMX-directives; M-Audio, geen Roland), `JDXi` (Lazarus met FMX-directives), `RolandShared` (gedeelde units).

## Taal
- Opmerkingen, README's en uitleg zijn in het Nederlands. Identifiers zijn Engels/vakjargon (`BuildDT1`, `SetFromDevice`).
- Alles wat een programma op het scherm toont (captions, knoppen, meldingen, dialogen, foutmeldingen, ook uit `RolandShared`) is in het Engels. Noemt een README een knop of scherm, gebruik dan de Engelse naam zoals in het programma.

## Gedeelde code
- `RolandShared` is de vaste plek voor alle gedeelde code. Alles wat meer dan een programma gebruikt of kan gebruiken staat daar, ook nieuwe code. Kijk daar eerst voordat je iets nieuws schrijft.
- Wat in `RolandShared` hoort: de stijl (thema, kleuren, lettertype, besturingselementen en dit stijldocument), MIDI (SysEx, kanalen, RtMidi), audio-bibliotheken en andere hulpcode. Zet dit nooit in een los project.
- Een nieuwe categorie (bijvoorbeeld audio) krijgt een eigen submap in `RolandShared`, met een eigen sectie in `RolandShared\README.md`.
- Pas een RolandShared-unit alleen aan als dat bedoeld is, en controleer dat de andere projecten er niet door breken.
- Alles in `RolandShared` moet ook onder Delphi FireMonkey (FMX) compileren, naast Lazarus/Free Pascal (`{$MODE Delphi}` voor de gedeelde units). Het VSR-FMX-project is het voorbeeld: volg dat, dan werkt het al.
- Eigen UI-code in `RolandShared` mag dus niet alleen van LCL of BGRABitmap afhangen.

## Default style
- "Default style" is de stijl van de VSR-recorder: dezelfde opbouw, besturingselementen en lettertype. Elke editor gebruikt de default style, tenzij de eigenaar iets anders vraagt.
- Het kleurenschema hoort bij het apparaat: een editor gebruikt de kleuren van zijn eigen apparaat (de DR-202 editor die van de DR-202). De vorm van de default style verandert daarbij niet.
- Uitzondering: de Venom-editor en de JD-Xi-editor gebruiken het VSR-880-schema (`VsrColorScheme`), op verzoek van de eigenaar.
- De default style staat in `RolandShared\style\` (voor Lazarus en FMX). Nieuwe editors gebruiken die; het kleurenschema zet je met `ApplyColorScheme` (`uTheme`).
- Ook het VSR-programma (`..\Lazarus\VSR-FMX`) gebruikt deze units; zijn eigen kleuren en maten (tijdlijn, tracks) staan daar in `src\uRecorderTheme.pas`. Een wijziging in `style\` raakt dus ook de recorder.
- De `uVsr*`-units in `controls\` zijn de oudere, alleen-Lazarus variant (VM-3100Pro). Gebruik ze niet voor nieuw werk.

## Naamgeving
- Units: `uNaam.pas`. Types: `TNaam`.
- Prefixen (vast, in alle projecten): `l` = lokale variabele (`lI`, `lPart`), `A` = argument/parameter (`ANaam`), `F` = member/veld (`FNaam`).
- Constanten: `cNaam` of `UPPER_SNAKE` voor vaste waarden uit apparaatdocumentatie (`VM_CHANNELS`, `ROLAND_MAX_DT1_DATA`).
- Roland-specifiek: prefix `uRoland...` (gedeeld), `uVm...` (VM-3100Pro), `uVsr...` (VSR-stijl).

## Opbouw
- Scheid model, MIDI/SysEx en UI. Een model heeft geen UI en geen MIDI; een kanaal heeft geen UI.
- Een waarde van het apparaat gaat via `SetFromDevice` (niet terugsturen), een waarde van de gebruiker via `SetFromUser`.
- Beschrijf bij elke publieke declaratie in `{ ... }` wat hij doet en wat hij teruggeeft, boven de declaratie.

## Projectbestanden
- Een nieuwe unit, eigen of uit `RolandShared`, zet je ook in de projectbestanden, zodat hij in de IDE bij het project staat. Dat wil de eigenaar als programmeur. Ook als het project hem alleen via een andere unit gebruikt.
  - Lazarus: in de `uses` van de `.lpr` en als unit in de `.lpi` (`<Unit>` met `IsPartOfProject`, de Project Inspector).
  - Delphi: in de `uses` van de `.dpr` met `in '<pad>'`, en als `DCCReference` in de `.dproj` als die er is. Een `.dpr` zonder `.dproj` vindt een unit die er niet in staat niet.
- Verwijder je een unit, haal hem dan ook uit die bestanden.

## Projectmap
- `src\` bronnen, `tests\` console-tests (fpc), `docs\` documentatie, `tools\` scripts, `bin\` uitvoer, `.build\` tijdelijke build, `backup\`.
- Elk project heeft een `README.md` met build-opdracht, tests en bekende beperkingen.

## Bouwen en testen
- Lazarus-projecten: `lazbuild <Project>.lpi`. Tests: `fpc` vanuit `tests\` met uitvoer naar `..\.build`.
- Alleen Lazarus/Free Pascal kan vanaf de commandoregel bouwen. Delphi Community Edition niet: Delphi-projecten (VSR-FMX) bouwt de eigenaar zelf in de IDE. Probeer Delphi dus niet te compileren.
- Draai na een wijziging de relevante tests voordat je klaar meldt.

## Webpagina
- Elke editor krijgt een pagina op de site van de eigenaar: `..\..\X10WebHosting\public_html`, gezien vanuit `RolandShared` (geen git; maak eerst een kopie van wat je aanpast).
- Neem een bestaande pagina als voorbeeld (`dr202.html`, `vm3100pro.html`) en gebruik `style.css`. De site is in het Engels.
- Naam van de pagina: `<apparaat>.html`, bijvoorbeeld `dr202.html`.
- Opbouw: menu, titel met status `in development`, korte tagline, beschrijving, Download (`coming soon` zolang er geen download is), screenshots met bijschrift, voettekst met merknamen.
- Screenshots staan in `img\` als `<apparaat>-<scherm>.png`. Zeg erbij of het demo- of voorbeelddata is, en of het met een echt apparaat is getest.
- Voeg de pagina ook toe aan het menu van alle andere pagina's (voor `Source code`) en als kaart op `index.html`, met de merknaam in de voettekst en de beschrijving daar.
- De eigenaar uploadt de site zelf. Maak alleen de bestanden in `public_html`; upload niets.
- Weet je iets niet, vraag het de eigenaar punt voor punt en schrijf het antwoord hier op.

## Niet doen
- Geen nieuwe afhankelijkheden zonder te vragen.
- Niet in mappen buiten de hierboven genoemde projecten werken, behalve de websitemap hierboven.
- Geen gegenereerde bestanden met de hand aanpassen (bijv. `uVmFxData.pas`, gemaakt met `tools\genfx.pl`).

## Git
- De repository heet hetzelfde als de projectmap en staat sinds december 2026 op GitHub (eerder Codeberg): `https://github.com/roxytwothousand19-cloud/<map>.git`. Uitzondering: `VSR880_fmx` heet daar `VSR880_FMX`.
- Zet bij een commit naar de repos van de eigenaar geen `Co-Authored-By` van Claude en geen andere Claude-vermelding in het commitbericht of in een pull request.
