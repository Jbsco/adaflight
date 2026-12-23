# An adjusted rate keeps the old maximum rate in feedforward and yaw spin recovery

Betaflight 2026.12 (master as of 2026-10-08). Finding F384, `DESIGN.md` D1026. Not reported upstream.

## Betaflight

initRcProcessing computes each axis's maximum rate and gives yaw's to initYawSpinRecovery. In-flight adjustments of RC rate, RC expo and rates change the rate profile without calling initRcProcessing, where the throttle expo adjustment does call it. Setpoints follow the new rates at once, since applyRates reads the rate profile.

Two readers then have an old maximum until initRcProcessing runs again, at a rate profile change, an MSP RC tuning write, a throttle expo adjustment or a save:

- Feedforward's limit on roll and pitch is the maximum rate minus the setpoint. Past the old maximum it is zero or negative, and feedforward is zero there.
- With yaw_spin_recovery at AUTO, a spin starts at the maximum yaw rate plus a quarter of it, or plus 200 degrees per second where that is more. A yaw rate raised by adjustment can put a commanded yaw above the old threshold. Recovery then cuts roll and pitch control in a turn that the pilot asked for.

This was read from source.

## adaflight

Maximum rates and the yaw spin threshold are computed again after every settings change, adjustments included.

## Proposed change for Betaflight

Move the maximum rates and initYawSpinRecovery out of initRcProcessing into a function of their own, and call it after a rate adjustment too. A full initRcProcessing would also start feedforward from zero at each step.
