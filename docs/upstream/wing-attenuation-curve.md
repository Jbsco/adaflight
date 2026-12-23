# An MSP wing write leaves the throttle attenuation curve on its old settings

Betaflight 2026.12 (master as of 2026-10-08). Finding F387, `DESIGN.md` D1025. Not reported upstream.

## Betaflight

The MSP wing write stores the hyperbolic throttle PID attenuation curve in the PID profile: its type, stall throttle, end values and expo. It then calls pidInitConfig. Another function, tpaCurveInit, takes the curve's type into pidRuntime and fills its table, and only pidInit calls it.

A wing therefore flies with its old curve until a save or a PID profile change. S terms and airspeed model from that same write act at once. This was read from source.

## adaflight

Every settings change takes curve type and table from the PID profile.

## Proposed change for Betaflight

Call tpaCurveInit after pidInitConfig in the MSP wing write.
