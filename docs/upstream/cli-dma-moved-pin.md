# DMA option of a moved timer pin

Betaflight 2026.12 (master as of 2026-10-27). Finding F376, `DESIGN.md` D1013. Not reported upstream.

## Betaflight

The dma section of `dump` and `diff` first goes through the configuration's timer map. After those pins it prints
`dma pin X NONE` for each default pin with a DMA option that the map no longer has. The first pass marks a default pin
as seen by its slot in the configuration's map, and the second pass reads those marks by its slot in the default map.

A pin gets another slot when it leaves the map and comes back, since `timer` gives it the first free one. Take a board
with B00 and B01 in slots 1 and 2 by default, and B01 on AF3 with DMA option 1. There `timer B00 NONE`, `timer B01 NONE`
and `timer B01 AF3` move B01 to slot 1. After `dma pin B01 0`, `diff` prints that line and then `dma pin B01 NONE`. A
replay of that `diff` leaves B01 without a DMA option.

That mark can also fall on a pin that did leave the map, whose `NONE` line is then missing. A replay is unaffected,
since that pin's `timer X NONE` line removes its entry.

## adaflight

A default pin with any slot in the configuration's map gets no second line.

## Proposed change for Betaflight

Mark the pin's slot in the default map, as the timer section does.
