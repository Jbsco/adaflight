# LED strip takes a barometer's clock pin with no LED set up

Betaflight 2026.12 (master as of 2026-10-08). Finding F417, `DESIGN.md` D1108. Not reported upstream.

## Betaflight

MATEKF405CTR has its LED strip and the clock line of I2C1 on pin PB6. Its barometer is on I2C1. An unconfigured board
turns the LED strip feature on, even with no LED set up.

I2C1 starts first and the barometer is found. Later in the start, the LED strip driver sets PB6 to its timer without
checking that the bus owns that pin. From then on the bus has no clock. The barometer gives no sample, its
calibration never ends and the board refuses to arm.

An unmodified MATEKF405CTR image ran under Renode with default settings and a simulated BMP280 on I2C1. In this
simulation the bus stops while PB6 is set to another function.

| LED strip feature | Barometer | PB6 | Samples after 5 s | Arming flag for calibration |
|---|---|---|---|---|
| on (default) | found | timer | 0 | stays set |
| off | found | I2C1 | 120 | cleared |

MATEKF405STD and MATEKF405STD_CLONE have the same shared pin. Their images were not run. The fault has not been
checked on a board.

## adaflight

A shared pin belongs to the LED strip only when an LED is set up. The bus then does not start. Without an LED, the bus
gets the pin and the LED strip does not start on it.

## Proposed change for Betaflight

Skip the LED strip's start when no LED is set up, or when its pin already has an owner.
