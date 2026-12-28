# A failed barometer read gives a false altitude

Betaflight 2026.12 (master as of 2026-10-08). Finding F416, `DESIGN.md` D1107. Not reported upstream.

## Betaflight

Barometer drivers start a read, wait until the bus is free and then take the bytes from a buffer. The call that checks
for a free bus also returns an error flag. The BMP280 driver reads that flag, and the BMP5xx driver checks the result
of its read. The BMP085, MS5611, DPS310, BMP388, LPS22DF, QMP6988 and 2SMPB-02B drivers do neither, and convert
whatever bytes their buffer has after a failed read.

Temperature and pressure of an MS5611 are read into the same three bytes, so a failed pressure read leaves
temperature bytes in place of a pressure.

The driver ran on a host with the calibration words and readings of the MS5611 data sheet's example, over a bus whose
reads fail without a byte:

| Failed read | Pressure | Altitude |
|---|---|---|
| none | 100009 Pa | 110.1 m |
| pressure | 90128 Pa | 976.9 m |
| temperature and pressure | 103360 Pa | -168.1 m |

## adaflight

A barometer sample is used only if every transfer since the previous sample succeeded. After a failed transfer,
altitude keeps its last value.

## Proposed change for Betaflight

Check the error flag in `get_up` and `get_ut` of these drivers, and set the pressure to zero when a read failed, as
the BMP280 driver does. The barometer code already skips a pressure of zero.
