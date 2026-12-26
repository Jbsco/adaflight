# VTX overlay on the LED strip stays black for a transmitter set by frequency

Betaflight 2026.12 (master as of 2026-10-08). Finding F401, `DESIGN.md` D1060. Not reported upstream.

## Betaflight

LEDs with a VTX overlay take the color of a transmitter's frequency. The layer looks that frequency up in the VTX table, by the band and channel that a transmitter reports. A transmitter set with `vtx_band = 0` and `vtx_freq` reports band 0 and channel 0, so that lookup gives zero and its LEDs stay black. The SmartAudio, Tramp and RTC6705 drivers know the frequency, and `vtxCommonGetFrequency` returns it. A race profile with a black color has followed a frequency set this way since #13096.

Observed by running Betaflight's own strip and VTX code on a workstation, against models of three transmitters set to 5800 MHz by frequency: SmartAudio 2, Tramp and RTC6705. Three of four overlay LEDs first blinked to show the changed settings. All four then stayed black for the rest of the ten-second run. A SmartAudio 2 transmitter on a race band channel gave its LED the color of 5769 MHz.

## adaflight

The overlay takes the frequency that a transmitter reports, whether set by band and channel or directly. LED strip vectors were recorded from a host build of Betaflight's strip with that change.

## Proposed change for Betaflight

In the LED strip's VTX layer, read the frequency with `vtxCommonGetFrequency` in place of that table lookup, and use zero where a driver does not know it. The MSP driver answers that query with a table lookup as well, so an MSP transmitter also needs [a change of its frequency getter](msp-vtx-frequency-readback.md).
