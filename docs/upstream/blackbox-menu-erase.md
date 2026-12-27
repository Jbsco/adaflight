# Menu flash erase leaves the next log without a header

Betaflight 2026.12 (master as of 2026-10-08). Finding F412, `DESIGN.md` D1095. Not reported upstream.

## Betaflight

`cmsx_EraseFlash` calls `flashfsEraseCompletely` and waits until the chip is ready. It does not stop the recorder. With `blackbox_mode = ALWAYS` the recorder is running at that time, so it goes on in the same state after the erase and writes frames only. Headers are written once at the start of a log, so the log that begins at address 0 has none.

`blackboxEraseAll`, which serves an erase over MSP and the erase mode, calls `blackboxInit` first for this reason.

Observed on a Lumenier LUX F4 OSD (STM32F405, 2 MB flash chip) with `blackbox_mode = ALWAYS`, `blackbox_sample_rate = 1/16` and stick inputs sent over MSP. The log began with `H Product:` before the erase. Afterwards 94,836 bytes were in use and the first 1,024 bytes had no header line.

A chip that is full before the erase does not show this: a full chip stops the recorder, and it starts a new log with a header.

## adaflight

A menu erase starts the recorder over first where flash is the stored log device.

## Proposed change for Betaflight

Call `blackboxEraseAll` in `cmsx_EraseFlash` where flash is the log device, and `flashfsEraseCompletely` with any other log device.
