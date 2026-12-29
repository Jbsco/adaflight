# STM32F405 accepts I2C data pins that it does not have

Betaflight 2026.12 (master as of 2026-10-08). Finding F420, `DESIGN.md` D1116. Not reported upstream.

## Betaflight

The STM32F4 pin table lists PB3 and PB9 as data pins of I2C2, and PB4 and PB8 as data pins of I2C3, with alternate function 9. It does so for an STM32F411 and for an STM32F405. A comment beside those entries lists STM32F401, F410, F411 and F412. ST's header defines function 9 for I2C on those parts and on STM32F413 and F423. It has none for an STM32F405, where function 9 is for CAN and for timers 12 to 14.

Observed by running Betaflight's own table and `i2cPinConfigure` on a workstation, built for an STM32F405: with `resource I2C_SDA 2 B03`, I2C2 gets PB3 with function 9. The same is true of the other three pins.

Read from source and from ST's header, not run on a board: that bus starts with no message, and its data line is not connected to that pin.

No board file for an STM32F405 uses one of these pins. A pilot reaches this with a `resource` command.

## adaflight

An STM32F405 has none of these pins for I2C, and a bus that is set to one does not start.

## Proposed change for Betaflight

List these four pins for `STM32F411xE` alone.
