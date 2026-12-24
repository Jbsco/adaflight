# Date line of the statistics page has another element's format

Betaflight 2026.12 (master as of 2026-10-08). Finding F396, `DESIGN.md` D1046. Not reported upstream.

## Betaflight

osdFormatRtcDateTime picks one of three date formats by the active element's variant, and each element's draw makes itself active. Statistics page and boot screen call that function too, outside any element's draw. A page's date line then has the format of whichever element was drawn last, and a boot screen always has that of variant 1.

With a last element in variant 3, a page shows a time without a date. Variants of this element came with 2025.12. Before that, every caller got a full date.

Run on a workstation with random variants: among 55 date lines of statistics pages, each variant of the date element got all three formats.

## adaflight

Boot screen and statistics page show a date in the date element's own variant.

## Proposed change for Betaflight

Give osdFormatRtcDateTime a variant parameter. The date element passes its active variant. Boot screen and statistics page pass the variant from that element's stored position.
