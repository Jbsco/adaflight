# An in-flight adjustment resets a wing's estimated airspeed

Betaflight 2026.12 (master as of 2026-10-08). Finding F381, `DESIGN.md` D1025. Not reported upstream.

## Betaflight

pidInitConfig ends with tpaSpeedInit, which sets the estimated airspeed of throttle PID attenuation to zero. Every step of an in-flight adjustment calls pidInitConfig, whatever setting it steps, and so does an MSP PID write.

A wing with `tpa_speed_type` in use then flies with an airspeed of zero. Its PID gains rise to what the attenuation curve gives at a standstill and fall again as the estimate builds up from thrust and drag. This was read from source and not measured in flight.

## adaflight

A settings change keeps the estimated airspeed. The estimate starts at zero at power-up.

## Proposed change for Betaflight

Set the estimated airspeed to zero in pidInit alone, and leave it out of tpaSpeedInit.
