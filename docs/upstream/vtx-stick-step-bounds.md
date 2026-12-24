# VTX stick commands step the band and channel past the table

Betaflight 2026.12 (master as of 2026-10-25). Finding F69, `DESIGN.md` D85. Not reported upstream.

## Betaflight

Stick commands step a video transmitter's band or channel by adding to its configured byte, with no check against VTX table bounds. A band of eight steps to nine, a channel of eight steps to nine, and a step down from zero wraps to 255. Table lookups then find no frequency, and the device keeps its setting until sticks step back. The CLI bounds both settings to table maxima. This was read in source and reproduced in the VTX control oracle.

## adaflight

A stick step keeps the band or channel that it steps within its count in the table, so a step past either end stays there. The other one stays as it is. VTX control vectors were recorded from a host build of Betaflight's control with these bounds.

## Proposed change for Betaflight

In a stick step, constrain the stepped band to 0 .. vtxTableBandCount or the stepped channel to 0 .. vtxTableChannelCount, with the step taken as a signed value.
