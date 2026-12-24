# An MSP filter write leaves the D term's dynamic lowpass on its old settings

Betaflight 2026.12 (master as of 2026-10-08). Finding F385, `DESIGN.md` D1025. Not reported upstream.

## Betaflight

An MSP filter config write stores the type, dynamic range and curve of the D term's first lowpass filter and calls pidInitFilters. That starts the filter with its new type. pidInitConfig is what copies type, range and curve for dynLpfDTermUpdate, and this write does not call it.

Until a PID write or a save, dynLpfDTermUpdate moves the cutoff within the old range. After a change of type it also updates the filter as the old type: all types share one union, so a cutoff meant for a PT1 filter overwrites part of a state variable filter's coefficients. This was read from source.

## adaflight

A filter write takes every setting of the PID profile into use, and filters start from them.

## Proposed change for Betaflight

Call pidInitConfig before pidInitFilters after an MSP filter config write.
