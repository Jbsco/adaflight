# Battery profile change leaves sag compensation on the previous warning voltage

Betaflight 2026.12 (master as of 2026-10-08). Finding F389, `DESIGN.md` D1028. Not reported upstream.

## Betaflight

mixerInitProfile computes the voltage range for vbat_sag_compensation from the selected battery profile's warning voltage. It runs at start-up, at a PID profile change and at an advanced PID write over MSP. A battery profile change does not call it.

With 3.50 V in the previous profile and 3.00 V in the selected one, compensation works on 0.70 V per cell in place of 1.20 V until a PID profile change. This was read from source.

## adaflight

A battery profile change computes the range again.

## Proposed change for Betaflight

Move the sag compensation terms out of mixerInitProfile into a function of their own, and call it from changeBatteryProfile too. A full mixerInitProfile would also start the RPM limiter and dynamic idle over.
