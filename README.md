# RolandSysShared

Gedeelde Pascal-units voor programma's die met Roland-apparaten praten via MIDI SysEx. Bedoeld voor
Delphi (FireMonkey) en Lazarus / Free Pascal. De units zijn gewone bronbestanden zonder
componentregistratie: zet de map in het zoekpad van je project.

Gebruikt door:

- de VSR-880-recorder (`VSR880_fmx`)
- de MC-303-editor (`MC303_Editor`)

## Inhoud

| Bestand | Wat het doet |
|---|---|
| `uRolandSysEx.pas` | RQ1- en DT1-berichten bouwen en lezen, Roland-checksum, adressen. Geen MIDI-toegang en geen UI. |
| `uRolandChannel.pas` | Een SysEx-kanaal naar een Roland-apparaat: MIDI-poorten openen, een wachtrij met minimale afstand tussen berichten, ontvangen DT1-berichten doorgeven. Geen UI. |
| `rtmidi\` | RtMidi: de Pascal-koppeling, DLL's, statische bibliotheken en het buildscript. Zie `rtmidi\README-RtMidi.md`. |
| `tests/TestRolandSysEx.pas` | Consoleprogramma dat `uRolandSysEx` controleert met berichten uit de Roland-documentatie. |
| `tests/TestRolandChannel.pas` | Controleert de wachtrij, en het echt verzenden en ontvangen als er een virtuele MIDI-poort is die terugstuurt (VSLoop-A, VSLoop-B of loopMIDI). |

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
- Het kanaal heeft RtMidi nodig: zet ook `shared\rtmidi\rtmidi-dll` in het zoekpad.

## Gebruik in een project

Voeg de map toe aan het zoekpad. Staat `shared` naast je project, dan is dat `..\shared`, en een map
dieper (bijvoorbeeld `Lazarus\VSR-FMX`) `..\..\shared`.

De units compileren onder Delphi en onder Free Pascal (`{$MODE Delphi}`).

## Tests

Met Free Pascal, vanuit de map `tests`:

```
mkdir ..\.build
fpc -Fu.. -FE..\.build -FU..\.build TestRolandSysEx.pas
..\.build\TestRolandSysEx.exe
fpc -Fu.. -Fu..\rtmidi\rtmidi-dll -FE..\.build -FU..\.build TestRolandChannel.pas
..\.build\TestRolandChannel.exe
```

Het programma meldt hoeveel controles slagen en stopt met een foutcode als er een mislukt. De
verwachte berichten komen uit de MIDI Implementation van de MC-303 en uit de VSR-880-notities.
