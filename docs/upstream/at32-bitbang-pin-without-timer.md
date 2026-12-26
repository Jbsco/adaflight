# Motor pin without a timer channel on AT32F435 bit-banged DShot

Betaflight 2026.12 (master as of 2026-10-08). Finding F406, `DESIGN.md` D1072. Not reported upstream.

## Betaflight

At start, bit-banged DShot looks up each motor pin's timer record and takes the pin's output flags from it. A pin outside the timer map has no record. STM32's driver refuses that pin with a motor pin conflict. AT32F435's driver has no such check and reads the flags through a null pointer. The same happens for a motor without a pin.

SKYSTARSF435 has motors 1, 3 and 4 on pins outside its timer map, and AT32F435 uses this driver for DShot by default.

Run on a workstation, that start code stops with an access fault at motor 1. On an AT32F435, address 0 maps to flash memory. The read then gives a byte of the reset handler's address, and motor start continues. In an image built for SKYSTARSF435 that byte is 0x07, which marks an inverted output. These pins then get a pull-down, where a pin with a record gets a pull-up. Another build can place the reset handler elsewhere and give another result. This was not run on a board.

## adaflight

On AT32F435 a motor pin without a timer channel has no output flags, so it gets a pull-up. A motor without a pin stops motor start with a pin conflict.

## Proposed change for Betaflight

Take no output flags for a pin without a timer record on AT32F435, and refuse a motor without a pin there.
