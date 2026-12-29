# One UART pin of the opposite line exchanges both lines

Betaflight 2026.12 (master as of 2026-10-08). Finding F421, `DESIGN.md` D1118. Not reported upstream.

## Betaflight

UARTs of STM32F7, STM32H7 and AT32F435 can exchange their transmit and receive lines with one register bit. Betaflight sets that bit when either configured pin of a UART belongs to its opposite line. The bit acts on both lines, so a pin on its own line then has the wrong one.

Observed by running Betaflight's own table and `uartPinConfigure` on a workstation: UART1 with PA9 for transmit and PB6 for receive gets the exchange bit on STM32F722, STM32F745, STM32H743, STM32H730 and AT32F435. PA9 is a transmit pin of UART1, and so is PB6. PA9 with PA10 does not get it.

Read from source, not run on a board: PA9 is then the receive line, and the port sends on PB6. A half duplex port uses its transmit pin alone. It gets the exchange too, so its one pin is on the wrong line and the port neither sends nor receives.

No board file sets such a pair. A pilot reaches this with a `resource` command.

## adaflight

The bit follows the transmit pin. A receive pin that needs the other setting stays unused, and a half duplex port ignores its receive pin. A port without a usable transmit pin takes the setting from its receive pin.

## Proposed change for Betaflight

Set the exchange from the transmit pin where there is one, and leave out a receive pin that does not match it.
