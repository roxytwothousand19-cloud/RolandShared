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
| `tests/TestRolandSysEx.pas` | Consoleprogramma dat de unit controleert met berichten uit de Roland-documentatie. |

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

## Gebruik in een project

Voeg de map toe aan het zoekpad. Staat `shared` naast je project, dan is dat `..\shared`, en een map
dieper (bijvoorbeeld `Lazarus\VSR-FMX`) `..\..\shared`.

De unit compileert onder Delphi en onder Free Pascal (`{$MODE Delphi}`).

## Tests

Met Free Pascal, vanuit de map `tests`:

```
mkdir ..\.build
fpc -Fu.. -FE..\.build -FU..\.build TestRolandSysEx.pas
..\.build\TestRolandSysEx.exe
```

Het programma meldt hoeveel controles slagen en stopt met een foutcode als er een mislukt. De
verwachte berichten komen uit de MIDI Implementation van de MC-303 en uit de VSR-880-notities.
