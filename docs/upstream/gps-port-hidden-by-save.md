# Save hides the port of a GPS provider that needs none

Betaflight 2026.12 (master as of 2026-10-08). Finding F394, `DESIGN.md` D1033. Not reported upstream.

## Betaflight

validateAndFixConfig removes gps_uart's port from the serial port list where the GPS provider needs no port: MSP, DroneCAN or the virtual one. At a start it runs before serialInit fills that list, so the port is there after each start.

A save runs it again with the list filled. Until the next restart, MSP replies with the serial configuration leave that port out, and nothing can open it. This was read from source.

## adaflight

A save leaves that port in its list.

## Proposed change for Betaflight

Leave serialRemovePort out of validateAndFixConfig, or call it after serialInit if such a port shall stay out of the list.
