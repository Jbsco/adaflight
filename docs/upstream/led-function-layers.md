# Satellite bar on the LED strip flashes like a GPS LED

Betaflight 2026.12 (master as of 2026-10-08). Finding F88, `DESIGN.md` D1065. Not reported upstream.

## Betaflight

The LED strip's battery, signal and GPS layers select their LEDs by a bit mask made from their function number (3, 4 or 5). An LED whose function number contains the same bits matches too. The GPS layer therefore paints satellite bar LEDs (7). The signal layer also blanks GPS (5), ring (6) and satellite bar LEDs. With a low battery, the battery layer blanks satellite bar LEDs.

Observed by running Betaflight's own strip code on a workstation, with six satellite bar LEDs and a GPS LED. With five satellites and a fix, all seven LEDs flash green together. With nine satellites and a 10 % signal, they also go dark for 125 ms in every 250 ms.

## adaflight

Each of these layers paints only LEDs that have its function. A satellite bar lights one LED per satellite, up to its length. Without satellites it lights one red LED. LED strip vectors were recorded from a host build of Betaflight's strip with this change and those of D1060.

## Proposed change for Betaflight

In these three layers, read each LED's function number with `ledGetFunction` and compare it with the layer's own number, in place of testing a bit mask.
