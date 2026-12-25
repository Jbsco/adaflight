# OSD profile 0 shows memory before the profile names

Betaflight 2026.12 (master as of 2026-10-08). Finding F399, `DESIGN.md` D1050. Not reported upstream.

## Betaflight

changeOsdProfileIndex accepts profile 0 and stores it. An MSP_SET_OSD_CONFIG request can ask for that profile, which is outside the range 1 to 3 of osd_profile. The display then shows the elements of profile 1. Its profile name element reads the name at index -1, which is 17 bytes of other OSD settings.

Run on a workstation with default settings: with profile 0 that element shows `(`, character 40, and with profile 1 it shows OSD_1. The first of those 17 bytes is osd_ah_max_rol, 40 by default, and a zero byte follows it.

A profile above 3 changes nothing. A profile change over MSP came with 4.0, and that element's names with 4.1.

## adaflight

adaflight rejects a request with profile 0. If 0 is stored anyway, the name element shows profile 1's name.

## Proposed change for Betaflight

Let changeOsdProfileIndex accept only 1 to OSD_PROFILE_COUNT.
