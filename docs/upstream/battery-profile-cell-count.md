# Wrong battery profile's cell count stays under the next profile

Betaflight 2026.12 (master as of 2026-10-08). Finding F391, `DESIGN.md` D1028. Not reported upstream.

## Betaflight

A battery profile can force a cell count. After a change to a profile that forces none, changeBatteryProfile detects cells again only where the voltage state is OK.

A forced count that is too high makes a good battery critical. Under the next profile that count stays, and with it the critical alarm, until the battery is connected again. A pilot who connects four cells under a six cell profile and then selects the right one gets there.

Where the state is OK, detection reads the present voltage. Six cells at 3.55 V then become five, with lower warning voltages. This was read from source.

## adaflight

The voltage at a battery's connection is kept. A profile that forces no count detects cells from that voltage, so a selection gives what a connection under that profile would have given.

## Proposed change for Betaflight

Keep the display voltage in batteryUpdatePresence and detect from it in autoDetectCellCount. Drop the conditions on voltage state and previous profile in changeBatteryProfile.
