# Gyro read by DMA keeps its last sample once its data ready line stops

Betaflight 2026.12 (master as of 2026-10-08). Finding F375, `DESIGN.md` D1012. Not reported upstream.

## Betaflight

A gyro on a SPI bus with DMA starts each read in its data ready interrupt. Its gyro task takes that receive buffer
without asking whether a read has ended since its last run. A board selects this mode once, at start-up. Where data
ready interrupts stop in flight, from a broken trace or a gyro that reset itself, that buffer never changes again. Every
later gyro task run filters one old sample as a new one, and rate control works on a rotation rate that stays the same.

Without DMA, a gyro task reads its registers itself and gets fresh values in that same case. Read from the source.

## adaflight

A gyro task counts its runs without a new read. After eight in a row, that gyro is polled until the next start.

## Proposed change for Betaflight

Count gyro task runs since the last DMA read began, and go back to polled reads past a small limit.
