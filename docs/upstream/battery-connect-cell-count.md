# Battery connected to a running board may count as one cell

Betaflight 2026.12 (master as of 2026-10-08). Finding F393, `DESIGN.md` D1032. Not reported upstream.

## Betaflight

batteryUpdatePresence counts cells once voltageIsStable is true, which asks for ten of the last twelve 100 ms periods without a change above 0.1 V. Those periods also count while no battery is there. A board that has run on USB power for more than a second has all twelve set, at 0 V.

When a battery is then connected, its display filter climbs from zero. With its default period, a pack of three to six cells passes from 3.0 V to 4.3 V within 20 to 80 ms, often before a third period has seen a change. isVoltageFromBattery is true in that range, for a single cell. If the presence check, which runs five times a second, falls into that time, autoDetectCellCount returns one.

A divider may also read a USB supply as 3.0 to 4.3 V. The board then counts one cell before the battery comes. That count stays, since cells are counted from BATTERY_NOT_PRESENT and BATTERY_INIT alone, unless a presence check meets the voltage between 4.3 and 6.0 V. A pulled pack keeps its count on such a board for the same reason, and the next pack gets it.

Warning and critical voltages are then those of one cell, so no low voltage alarm comes in flight. A PID profile set for one cell by auto_profile_cell_count is selected too. A voltage from ESC telemetry starts from zero in the same way, since telemetry begins after the flight controller has started.

We compiled this battery code for a workstation and connected packs at every step between its voltage task and its presence check, with default settings. After three seconds at 0 V it miscounted 12 % of connections at 11.1 V, 24 % at 14.8 V, 28 % at 16.8 V and 32 % at 22.2 V. Some six cell packs counted as two.

After ten seconds at 3.5 V it kept one cell in 68 % of connections at 7.4 V, 42 % at 11.1 V, 50 % at 14.8 V and 80 % at 22.2 V. No board was measured.

This rule came with "battery - fix BATTERY_NOT_PRESENT detection, detection logic change" of May 2024 and is in release 2025.12.

## adaflight

Stable periods count from when a rising voltage enters the range of one cell or of several. One detected cell is counted again at a stable voltage of several cells, which is above 6.0 V. Several are counted again at one cell's voltage, after twelve periods without a change. The same connections then give no wrong count.

Packs well above 3.0 or 6.0 V are counted as early as before, others up to one second later.

## Proposed change for Betaflight

In batteryUpdateVoltage, read the filtered voltage and its range (none, one cell, several cells) before the meter's update. Where the voltage has risen into another battery range, clear voltageStableBits ahead of voltageStableUpdate.

In batteryUpdatePresence, count cells also where no count is forced and batteryCellCount does not fit that range: one at several cells' voltage, or more at one cell's voltage with all twelve bits set.
