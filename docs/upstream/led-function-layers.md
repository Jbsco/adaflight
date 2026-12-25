# Satellite bar on the LED strip flashes like a GPS LED

Betaflight 2026.12 (master as of 2026-10-08). Finding F88, `DESIGN.md` D1065. Not reported upstream.

## Betaflight

The LED strip's battery, signal and GPS layers select their LEDs by the bits of a function number: 3, 4 and 5. An LED whose function number contains the same bits matches too. The GPS layer therefore paints satellite bar LEDs (7). The signal layer also blanks GPS (5), ring (6) and satellite bar LEDs, and the battery layer blanks satellite bar LEDs.

Observed by running Betaflight's own strip code on a workstation, with six satellite bar LEDs and a GPS LED. With five satellites and a fix, all seven LEDs flash green together. At a signal of 10 % they also go dark for 125 ms in each quarter of a second.

## adaflight

Each of these three layers paints LEDs of its own function alone. A satellite bar lights one LED per satellite. LED strip vectors were recorded from a host build of Betaflight's strip with that change.

## Proposed change for Betaflight

In these three layers, compare each LED's function number with `ledGetFunction` in place of testing a bit mask.
