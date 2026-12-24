# Dynamic lowpass filters stay at their minimum cutoff after a filter restart

Betaflight 2026.12 (master as of 2026-10-08). Finding F382, `DESIGN.md` D1025. Not reported upstream.

## Betaflight

gyroInitFilters and pidInitFilters start the first lowpass filters of gyro and D term at their dynamic range's minimum cutoff. updateDynLpfCutoffs then moves both to the cutoff for the current throttle, and does so only when that throttle, in steps of one percent, differs from the last one it used. It keeps that last step in a static variable that a filter restart does not reset.

After an MSP filter write at a steady throttle, both filters therefore stay at their minimum cutoff until throttle moves by a step. A PID profile change runs pidInitFilters alone, so there the D term's filter stays at its minimum and the gyro's goes on. At high throttle that is more filter delay than the settings ask for. This was read from source.

## adaflight

A filter restart also clears the last throttle step, so the mixer's next cutoff update, at most 5 ms later, sets both.

## Proposed change for Betaflight

Have gyroInitFilters and pidInitFilters reset the last quantized throttle to -1, its value at start-up.
