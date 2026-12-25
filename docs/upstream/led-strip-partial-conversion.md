# LED strip turned off during an update leaves LEDs lit

Betaflight 2026.12 (master as of 2026-10-08). Finding F405, `DESIGN.md` D1066. Not reported upstream.

## Betaflight

`ws2811UpdateStrip` converts LEDs in passes of about 20 µs and keeps its place between them in a static `ledIndex`. When LED low or the menu turns the strip off, `ledStripDisable` sets every LED to black and converts from that place on. LEDs before it were already converted with their old color, and no later pass reaches them while the strip is off. A change of the layout keeps that place too.

Observed by running Betaflight's own strip code on a workstation, with 16 blinking red LEDs. LED low came on with seven of them converted, and these seven then stayed red. In a second run LED 3 was taken out of the layout at that place, and LEDs 3 to 6 stayed red.

## adaflight

A strip that is turned off, or that gets a new layout, converts every LED from the first one on.

## Proposed change for Betaflight

Move `ledIndex` to file scope, and set it to zero in `setUsedLedCount` and before the conversion in `ledStripDisable`.
