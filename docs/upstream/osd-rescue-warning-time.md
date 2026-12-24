# Time limit of the rescue warning depends on the OSD task

Betaflight 2026.12 (master as of 2026-10-08). Finding F398, `DESIGN.md` D1047. Not reported upstream.

## Betaflight

renderOsdWarning shows RESCUE N/A for five seconds from arming while GPS rescue is configured but not available. It compares armed_time of the OSD statistics with that limit, and only the OSD task advances armed_time. MSP2_GET_OSD_WARNINGS calls renderOsdWarning too. While the OSD feature is off, that task does not run, so the reply names RESCUE N/A until disarming and never gets to a later warning.

The comparison uses a signed 32-bit difference. With the OSD task running, RESCUE N/A comes back after 35.9 minutes armed and stays until that time wraps at 71.6 minutes.

Run on a workstation, armed, with a configured rescue that is not available and has no heading:

| OSD task | Time armed | Warning |
|---|---|---|
| off | 0 to 60 s | RESCUE N/A |
| running | 0 and 3 s | RESCUE N/A |
| running | 6 s to 32 minutes | HEADING N/A |
| running | 36 to 68 minutes | RESCUE N/A |
| running | 72 to 80 minutes | HEADING N/A |

RESCUE N/A got its limit in 2026.6. RESCUE OFF had the same comparison from 4.0 on, and the MSP reply came with 4.3.

## adaflight

A board counts the armed time from its last arming, with or without an OSD task, and keeps it at ten seconds after that.

## Proposed change for Betaflight

Store millis() at arming, and let renderOsdWarning compare the unsigned time since then with the limit.
