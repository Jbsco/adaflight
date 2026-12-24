# A PID profile change sets up filters from the previous profile

Betaflight 2026.12 (master as of 2026-10-08). Finding F383, `DESIGN.md` D1025. Not reported upstream.

## Betaflight

pidInit calls pidInitFilters before pidInitConfig. pidInitFilters takes the I term relax filter's cutoff and the chirp's frequencies, duration and shaping from pidRuntime, and pidInitConfig is what copies those from the PID profile.

At start-up pidInit runs twice, so the second run reads the right values. A PID profile change runs it once. Afterwards the I term relax filter has the previous profile's cutoff, and a chirp sweeps with the previous profile's settings, until pidInitFilters runs again.

With I term relax off in the previous profile, pidInitFilters skips that filter, so its gain can still be zero. Its output then stays zero, relax takes the whole setpoint as fast stick movement, and I term stops accumulating at any setpoint above 40 degrees per second. An MSP PID advanced write that turns relax on does the same, since it calls pidInitConfig alone. A new relax cutoff in such a write has no effect either until filters are set up again. This was read from source.

## adaflight

Runtime settings come from the selected PID profile first, and filters start from them. The relax filter starts with the others whether relax is on or off, and a new cutoff goes to the running filter.

## Proposed change for Betaflight

Call pidInitConfig before pidInitFilters in pidInit, set up the relax filter in pidInitFilters whether relax is on or off, and update its gain in pidInitConfig.
