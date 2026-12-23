# USB text before a restart

Betaflight 2026.12 (master as of 2026-10-27). Finding F379, `DESIGN.md` D1020. Not reported upstream. Read from source,
not measured.

## Betaflight

Before a restart, the command line and MSP wait until their port has finished transmitting. The USB port answers that
question with a constant: its transmit buffer is always empty. Its bytes wait in a buffer that a start of frame
interrupt empties once in 16 frames on STM32F4. With DShot motors, a restart comes about 2 ms after that wait. A client
then loses `Rebooting` or an MSP reply where no transfer started in between.

## adaflight

A restart waits until the host took every byte, for up to 300 ms.

## Proposed change for Betaflight

Compare that buffer's read and write positions in the USB port's query, and check its transfer state.
