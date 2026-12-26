# VTX overlay on the LED strip blinks for a transmitter without a pit mode

Betaflight 2026.12 (master as of 2026-10-08). Finding F402, `DESIGN.md` D1060. Not reported upstream.

## Betaflight

The LED strip's VTX layer starts with every status bit set, pit mode among them. It changes that word only when a driver returns a status. The SmartAudio driver returns none for a version 1 transmitter, which has no pit mode, so the strip shows such a transmitter as in pit mode for good. Its overlay LEDs blink between the frequency's color and a dim one, and no orange LED shows its power after a change of settings.

Observed by running Betaflight's own strip and SmartAudio code on a workstation, against a model of a version 1 transmitter at 5769 MHz. Its overlay LED still blinked after ten seconds. With a version 2 transmitter on the same channel it had one steady color after 1.8 seconds.

## adaflight

A transmitter that reports its power without a pit mode is shown as out of pit mode. One that has not reported yet is shown as in pit mode. LED strip vectors were recorded from a host build of Betaflight's strip with that change.

## Proposed change for Betaflight

In the LED strip's VTX layer, set the status word to zero when a driver returns a power index and no status.
