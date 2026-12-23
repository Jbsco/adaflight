# Simulator time leaps after two packets close together

Betaflight 2026.12 (master as of 2026-10-08). Finding F392, `DESIGN.md` D1031. Not reported upstream.

## Betaflight

SITL's updateState measures its simulator rate, simRate, as a packet's timestamp step over monotonic time since its last packet. micros64 and millis64 multiply real time by that rate until another packet sets a new one.

A busy host can keep SITL's packet thread off its CPU while two packets queue. It then reads them back to back. The second packet's step of some milliseconds is divided by microseconds, and simRate rises a hundredfold or more. That rate stays until a later packet, so time leaps ahead by the wait for that packet times simRate. With 10 ms steps, two packets 0.3 ms apart and a third one 80 ms later, time leaps by 2.7 s. A receiver's signal times out within such a leap, and failsafe takes over an armed craft.

Read from source; not reproduced on Betaflight.

## adaflight

A rate above one ends once image time has covered the timestamp step that gave it. Image time then follows real time until another packet arrives. Host smoke feeds an image pairs of packets and compares its uptime with real time.

## Proposed change for Betaflight

In updateState, keep deltaSim beside simRate. Let micros64, millis64 and delayMicroseconds apply a rate above one until that step is covered, and real time after it.
