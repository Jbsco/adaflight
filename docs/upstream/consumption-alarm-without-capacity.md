# Consumption alarm goes on under a battery profile without a capacity

Betaflight 2026.12 (master as of 2026-10-08). Finding F390, `DESIGN.md` D1028. Not reported upstream.

## Betaflight

batteryUpdateConsumptionState computes the consumption state only while the selected battery profile has a capacity. With no capacity it leaves the state as it was. The battery state is the worse of voltage and consumption state.

Where a used up capacity has caused a warning or a critical alarm, a selected profile without a capacity therefore keeps that alarm until the battery is connected again. A capacity set to zero over MSP does the same. This was read from source.

## adaflight

The consumption state is OK wherever consumption alerts are off or no capacity is set.

## Proposed change for Betaflight

Set consumptionState to BATTERY_OK in batteryUpdateConsumptionState where a battery is present and the first condition does not apply.
