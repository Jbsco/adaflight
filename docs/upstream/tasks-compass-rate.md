# `tasks` shows no rate and no load for a compass

Betaflight 2026.12 (master as of 2026-10-08). Finding F424, `DESIGN.md` D1122. Not reported upstream.

## Betaflight

A task run that calls `schedulerIgnoreTaskExecRate` stays out of that task's rate. `compassUpdate` calls it when its bus
is busy and when a compass has no new data. It also calls it after a run that completed a read, so no compass run
counts. Average time between runs stays 0, and `tasks` then gives a rate of 0 and loads of 0.0%.

This was run with a MATEKF405CTR image, built with `USE_MAG`, on an emulated STM32F405 with an HMC5883:

| COMPASS | Value |
|---|---|
| Runs in one second | 170 to 172 |
| Average time between runs, as the scheduler keeps it | 0 |
| Load, as the scheduler keeps it | 0 |

These values were read from memory, and no `tasks` listing was printed. A real board was not tried. Compass samples
arrive as they should. The "Total" line of `tasks` leaves out compass load too.

## adaflight

A compass run without a completed read stays out of the rate, so `tasks` gives completed reads per second.

## Proposed change for Betaflight

Remove the `schedulerIgnoreTaskExecRate` call right before `compassUpdate` returns `compassReadIntervalUs`.
