# Low voltage cutoff stays on for the next battery and after a battery profile change

Betaflight 2026.12 (master as of 2026-10-08). Finding F388, `DESIGN.md` D1028. Not reported upstream.

## Betaflight

With vbat_cutoff_percent below 100, a critical battery starts a throttle limit that comes down to that percentage within ten seconds. The flag for it is set at the first critical state and cleared in batteryInit alone, at start-up.

A new battery resets percentage and start time, and leaves that flag set. The next update finds more than ten seconds since time 0 and applies the full limit at once. A flight controller that stays powered through a battery change, over USB for example, then limits throttle on a full battery.

A battery profile change leaves the flag alone as well. A profile that forces too many cells makes a good battery read as critical, and the limit goes on after the right profile is back. This was read from source.

## adaflight

A new battery ends the cutoff. So does a profile change where the battery is above the new warning voltage. The limit then goes back up by one percent at each update, and a cutoff that starts again goes on from there.

## Proposed change for Betaflight

Clear lowVoltageCutoff.enabled in batteryUpdatePresence, and in changeBatteryProfile where the voltage is above the new warning voltage. Raise the percentage step by step while the cutoff is off, so that throttle does not jump in flight.
