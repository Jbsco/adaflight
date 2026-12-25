# Anti gravity element stays blank outside launch control

Betaflight 2026.12 (master as of 2026-10-08). Finding F397, `DESIGN.md` D1045. Not reported upstream.

## Betaflight

The OSD's anti gravity element shows AG while pidOsdAntiGravityActive returns true. That function compares itermAccelerator with a level derived from the anti gravity gain. pidController sets itermAccelerator before its axis loop and clears it when it reaches yaw, since yaw gets no boost. The OSD task runs after a whole PID loop, so it reads zero and the element stays blank. During launch control, pidController does not clear it.

This began in 4.4, which removed the boost on yaw.

Run on a workstation with a default profile and throttle steps between 2 and 94 percent, two each second:

| PID loop | Loops | Boost above the level | Function true |
|---|---|---|---|
| 125 µs | 72,000 | 19,129 | 0 |
| 250 µs | 36,000 | 9,716 | 0 |
| 1,000 µs | 9,000 | 2,460 | 0 |

With launch control active, the function was true after every loop with a boost above the level.

## adaflight

The PID loop saves the accelerator before its axis loop, and the element reads that saved value.

## Proposed change for Betaflight

Compare itermAccelerator with its level before the axis loop, save the result, and return it from pidOsdAntiGravityActive. The boost of each axis stays as it is.
