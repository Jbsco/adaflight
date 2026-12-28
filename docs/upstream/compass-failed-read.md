# A failed compass read counts as a new sample

Betaflight 2026.12 (master as of 2026-10-08). Finding F418, `DESIGN.md` D1107. Not reported upstream.

## Betaflight

Compass drivers start a read of six bytes and convert their buffer in the next step. An I2C error ends such a read
early and sets an error flag. The HMC5883, QMC5883, IST8310, LIS3MDL, LIS2MDL and AK8975 drivers do not check that
flag, and neither does the compass task. They convert the bytes left in their buffer and report a new sample. The
QMC5883P variant first drops a field whose bytes are all zero or all one.

The HMC5883 driver ran on a host, over a bus whose reads end early:

| Read | X at the chip | X from the driver | New sample |
|---|---|---|---|
| complete | 300 | 300 | yes |
| ends without a byte | 100 | 300 | yes |
| complete | 255 | 255 | yes |
| ends after one byte | 256 | 511 | yes |

A read that ends after one byte mixes old and new bytes, so its value is one that the chip never had. A compass
calibration and heading then use that value.

## adaflight

A compass sample is dropped when the read of its field failed. The last field stays until a complete read arrives.

## Proposed change for Betaflight

Check the error flag before a field is converted, and report no new sample after a failed read.
