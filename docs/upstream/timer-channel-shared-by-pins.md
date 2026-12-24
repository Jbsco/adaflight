# Timer channel goes to a second pin's owner

Betaflight 2026.12 (master as of 2026-10-08). Finding F395, `DESIGN.md` D1034. Not reported upstream.

## Betaflight

timerAllocate asks timerGetOwner whether a pin's timer channel is free. timerGetOwner looks for an owner of the same row of the timer table, and that table has a row for each pin of a channel. While one pin of a channel is taken, its other pins still read as free.

Two owners then write one compare register, and each sets that timer's rate and period. Default timer maps bring such pairs: motors 2 and 6 of AIRBOTSUPERF4 are both on channel 3 of TIM8, and motor 7 and the LED strip of DAKEFPVH743PRO are both on channel 3 of TIM3.

In release 4.2 timerGetOwner compared timer number and channel, and answered for the first entry of the timer map that had both. A second pin was refused where the taken pin came first in that map. "Added indication for N-channel timers to 'resource show all'" of July 2021 (#10863) made it compare table rows. Since release 4.3 no order of that map refuses a second pin.

We ran timerAllocate on a workstation with an STM32F405's timer table. A motor on PD12 and a beeper on PB6 both got channel 1 of TIM4. No board was measured.

## adaflight

A channel that is held through one pin is refused to every other pin that has it, on its normal or its complementary output. Channels of motors in the mix are kept for them while other outputs start.

## Proposed change for Betaflight

In timerAllocate, refuse a channel for which timerGetAllocatedByNumberAndChannel returns a timer. It compares timer number and channel, and also knows timers that bit-banged DShot uses. timerGetOwner can stay as it is for lists of timers.
