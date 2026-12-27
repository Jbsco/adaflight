# Paused time counts as stable flight in the runaway takeoff check

Betaflight 2026.12 (master as of 2026-10-08). Finding F415, `DESIGN.md` D1102. Not reported upstream.

## Betaflight

`MSP_SET_ARMING_DISABLED` can pause the runaway takeoff check of an armed craft and resume it. `processRx` collects stable flight in spells: a spell's start time is set when stable flight begins, and its length is added when it ends. During a pause that code does not run, and an open spell keeps its start time. The first step after the pause counts from that old start time, with the whole pause included.

Once the sum passes `runaway_takeoff_deactivate_delay`, the check is disabled until a restart.

Observed by running Betaflight's own arming code on a workstation with a delay of 1000 ms. The craft had 54 ms of stable flight, then a pause of 4.6 s, and flight was not stable at the resume. The check counted 4.7 s and was disabled at the next stable step.

Betaflight's configurator disables arming when it connects, which disarms the craft. Its motor tests pause the check of a disarmed craft, and arming clears any open spell, so they do not reach this. A client reaches it by pausing the check in stable flight and then resuming it. That comes from reading both sources.

## adaflight

The first receiver step of a pause ends an open spell. Only time up to that step counts.

## Proposed change for Betaflight

In `processRx`, while `runawayTakeoffTemporarilyDisabled` is set and `runawayTakeoffDeactivateUs` is not zero, add the elapsed time to `runawayTakeoffAccumulatedUs` once and set `runawayTakeoffDeactivateUs` to zero.
