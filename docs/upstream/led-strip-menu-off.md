# LED strip turned off in the menu lights up again

Betaflight 2026.12 (master as of 2026-10-08). Finding F414, `DESIGN.md` D1097. Not reported upstream.

## Betaflight

Leaving the LED strip menu with `ENABLED` off calls `ledStripDisable`, which sets every LED to black, and clears the running `LED_STRIP` feature. The LED strip task was enabled at the start and goes on. `ledStripUpdate` looks at LED low alone: while that mode is off it calls `ledStripEnable`, so its next run turns the strip on again. The LEDs then light up at the next color update. After a save and a restart the strip stays off.

Observed by running Betaflight's own strip code on a workstation, with one red LED and the calls that this menu makes. The LED went black, and the strip was on again one task run later. At 60 task runs a second the LED was red again after 56 runs (0.93 s) with the race and beacon profiles, and after 3 runs (0.05 s) with the status profile.

## adaflight

The LED strip task keeps a strip dark while LED low is on or while the running `LED_STRIP` feature is off.

## Proposed change for Betaflight

In `ledStripUpdate`, treat a cleared `FEATURE_LED_STRIP` like an active LED low: turn an enabled strip off, and call `ledStripEnable` only with that feature set.
