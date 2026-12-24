# Anti gravity element that never shows

Betaflight 2026.12 (master as of 2026-10-08). Finding F397, `DESIGN.md` D1045. Not reported upstream.

## Betaflight

The OSD's anti gravity element shows AG while pidOsdAntiGravityActive returns true. That function compares itermAccelerator with a level derived from the anti gravity gain. pidController sets itermAccelerator before its axis loop and clears it when it reaches yaw, since yaw gets no boost. OSD tasks run after a whole PID loop, so they read zero and the element stays blank. Launch control skips that clear.

This began in 4.4, which removed the boost on yaw.

Run on a workstation with a default profile and throttle steps between 2 and 94 percent, two each second:

| PID loop | Loops | Boost above the level | Function true |
|---|---|---|---|
| 125 µs | 72,000 | 19,129 | 0 |
| 250 µs | 36,000 | 9,716 | 0 |
| 1,000 µs | 9,000 | 2,460 | 0 |

With launch control active, the function was true after every loop with a boost above the level.

## adaflight

The element reads the accelerator that roll and pitch had, from before yaw clears it.

## Proposed change for Betaflight

Leave itermAccelerator as it is in the axis loop, and add it to each axis's integral gain except on yaw.
