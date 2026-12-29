# `tasks` shows no check function load after a long gap

Betaflight 2026.12 (master as of 2026-10-08). Finding F423, `DESIGN.md` D1121. Not reported upstream.

## Betaflight

`tasks` divides the time that check functions took since its last listing by that listing's age. This age
is a signed 32-bit count of microseconds. It is negative when a listing comes 35.8 to 71.6 minutes after a start
or after the last listing. The negative result is then converted to an unsigned number, which C leaves undefined.

Betaflight's load calculation ran on an emulated Cortex-M4, compiled with `-Os -ffast-math` as its CLI is. Check
functions took 1% of the time:

| Listing, minutes after start | Time since the last one | Load |
|---|---|---|
| 10 | 10 minutes | 1.0% |
| 40 | 30 minutes | 0.9% |
| 80 | 40 minutes | 0.0% |
| 81 | 1 minute | 1.0% |

A first listing 80 minutes after start gave 9.5%, since the microsecond clock had wrapped.

This was not run in a full firmware image. Only the load of the "Check Functions" line is wrong. The next listing is
correct if it comes within 35.8 minutes.

## adaflight

Both differences are unsigned. A listing up to 71.6 minutes after the last one gives its load.

## Proposed change for Betaflight

Keep both differences as `uint32_t` in `cliTasks`.
