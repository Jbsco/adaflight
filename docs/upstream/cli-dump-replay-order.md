# Order of servo reversals and timer pins in a dump

Betaflight 2026.12 (master as of 2026-10-27). Findings F377 and F378, `DESIGN.md` D1019. Not reported upstream.

## Betaflight

`dump` prints its `smix reverse` lines with the servos, ahead of `smix reset`. That command clears each servo's reversed
inputs, so a replay of a `dump` loses every servo reversal.

The timer section of `dump` and `diff` prints the configuration's pins first. `timer X NONE` lines for default pins that
left the timer map come after them. A timer map has 21 entries, and the board configurations of MINI_H743_HD, OMNINXT4
and OMNINXT7 fill them all. Take such a board where a new pin has a removed pin's place. A replay of its `diff` after
`defaults` finds no free entry for the new pin, prints `PIN TIMER MAP FULL` and leaves that pin without a timer.

## adaflight

`smix reverse` lines come after the servo rules. `NONE` lines come first in the timer section.

## Proposed change for Betaflight

Print both groups of lines in that order.
