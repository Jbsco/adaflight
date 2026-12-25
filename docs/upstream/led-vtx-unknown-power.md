# VTX overlay on the LED strip shows an unknown power as the highest

Betaflight 2026.12 (master as of 2026-10-08). Finding F403, `DESIGN.md` D1060. Not reported upstream.

## Betaflight

After a change of settings, the LED strip's VTX layer lights one orange overlay LED per power step, five at most. Its power value starts at 255 and changes only when a driver returns a power index. The Tramp driver returns none while a transmitter's power is not in the VTX table, so five orange LEDs show a power that can be low.

Observed by running Betaflight's own strip and Tramp code on a workstation, with a table of 25, 200 and 600 mW. A transmitter at 100 mW lit five orange LEDs. One at 600 mW lit three.

## adaflight

A transmitter without a power index lights no orange LED. LED strip vectors were recorded from a host build of Betaflight's strip with that change.

## Proposed change for Betaflight

In the LED strip's VTX layer, set the power value to zero before each call of `vtxCommonGetPowerIndex`.
