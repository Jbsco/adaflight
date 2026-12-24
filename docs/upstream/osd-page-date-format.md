# Date line of the statistics page has another element's format

Betaflight 2026.12 (master as of 2026-10-08). Finding F396, `DESIGN.md` D1046. Not reported upstream.

## Betaflight

osdFormatRtcDateTime picks one of three date formats by the active element's variant, and the OSD makes each element active when it draws it. The statistics page and boot screen call that function too, while no element is drawn. That page's date line has the format of the last element drawn. A boot screen always uses variant 1.

If the last element drawn uses variant 3, that page shows a time without a date. Variants of the date element came with 2025.12. Before that, every caller got a full date.

Run on a workstation with random variants: 55 statistics pages had a date line. For each variant of the date element, date lines appeared in all three formats.

## adaflight

The boot screen and statistics page show a date in the date element's own variant.

## Proposed change for Betaflight

Give osdFormatRtcDateTime a variant parameter. The date element passes its active variant. Boot screen and statistics page pass the variant from that element's stored position.
