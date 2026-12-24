# Command lines behind exit noreboot

Betaflight 2026.12 (master as of 2026-10-27). Finding F380, `DESIGN.md` D1021. Not reported upstream. Read from source
and run in a test of its command line, not measured on a board.

## Betaflight

`exit noreboot` closes the command line, but the loop that reads its port goes on until no byte is waiting. Within two
seconds of entering the command line, a client that sends more lines with that one has them run as commands. After two
seconds the next byte ends that loop, and the others go to MSP.

The first line runs as typed. A command that ran with the command line closed does not clear its text, so the next line
runs with that text in front of it.

With `exit noreboot`, `save noreboot` and `motor 1 1200` in one read, that last line runs as
`save norebootmotor 1 1200`.
Its argument is not `noreboot`, so it writes the configuration again and restarts the board.

## adaflight

A line that ends its session is the last one of its read. Bytes behind it stay for that port's MSP.

## Proposed change for Betaflight

End that loop once the command line has closed.
