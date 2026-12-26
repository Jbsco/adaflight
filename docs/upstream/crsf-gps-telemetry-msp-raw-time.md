# CRSF GPS telemetry stays silent with raw GPS solutions over MSP

Betaflight 2026.12 (master as of 2026-10-08). Finding F411, `DESIGN.md` D1084. Not reported upstream.

## Betaflight

CRSF telemetry on a serial receiver sends a GPS frame when the solution's time differs from the time of the last GPS
frame sent. An extended GPS frame follows the same rule once version 3 speed negotiation has finished. A GPS time
frame also needs a valid GPS date.

With the MSP provider a solution arrives in one of two messages. The MSP GPS sensor message handler sets the
solution's time from that message's time of week. The raw GPS message handler writes fix, satellite count, position,
altitude and ground speed, and no time. The GPS task writes none either when it takes that solution. Neither handler
writes a GPS date.

With raw messages alone the time stays at zero, so a serial Crossfire or ExpressLRS receiver gets no GPS frame and no
extended GPS frame. It gets no GPS time frame with either message, since no date is valid.

Betaflight's MSP processor and its telemetry scheduler were each built for a host from source at af0638839 and run.
Three raw GPS messages to the MSP processor left a solution time of 777 as it was. Two sensor messages set it to their
times of week.

The telemetry scheduler ran 2,500 passes 2 ms apart, with a new position every 100 ms and no GPS date. With a time
that was never written it sent 270 frames, none of them a GPS frame. With a time that moved 100 ms per solution it
sent 50 GPS frames in 270 frames. Neither case had a GPS time frame.

With a valid GPS date and a time from the clock it sent 50 GPS frames and one GPS time frame in 271 frames. Version 3
negotiation did not run, so no extended GPS frame was due in any case.

## adaflight

The board stamps each solution with the clock as it arrives, from either message, and gives the telemetry that stamp
as the solution's time. A host image with the MSP provider sends GPS frames for raw solutions and for an MSP GPS
sensor's solutions. No MSP solution has a valid GPS date, so it sends no GPS time frame for either.

## Proposed change for Betaflight

Set the solution's time to the clock in the raw GPS message handler, as the DroneCAN and virtual providers do.
