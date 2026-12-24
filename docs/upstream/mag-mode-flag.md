# MAG mode has no effect since heading hold moved into the autopilot

Betaflight 2026.12 (master as of 2026-10-08). Finding F386, `DESIGN.md` D1029. Not reported upstream.

## Betaflight

Commit f5fb2717b of 2026-09-12 moved heading hold from the RC command code into the autopilot. It also removed the lines of processRxModes that set and cleared MAG_MODE with its switch. No other code sets that flag.

MAG mode is still offered with a compass, and the MAGHOLD task runs where a mode range is set for it. Its yaw controller stands down, since it finds no active mode that wants a heading. A pilot who switches MAG mode on gets no heading hold. This was read from source.

A wing build offers MAG mode as well, and its heading hold is an empty function.

updateHeadingHold also returns early while POS_HOLD_MODE is set. That flag follows the POSHOLD switch and any failsafe landing, but the POSHOLD task runs only with the GPS or the optical flow feature. Once MAG_MODE is set again, a craft without both would keep the last yaw rate there, since neither task updates it.

## adaflight

The flag follows its switch where a compass was detected. Heading hold stands aside only for a position hold or rescue whose task runs. A wing build offers no MAG mode.

## Proposed change for Betaflight

Put the flag back into processRxModes, ahead of headfree mode: enable MAG_MODE while its switch is on and a compass is present, and disable it otherwise. In updateHeadingHold, return early only where the POSHOLD task is enabled. Offer BOXMAG only in builds whose updateHeadingHold does something.
