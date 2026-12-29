# Flight elements drawn over an opening menu

Betaflight 2026.12 (master as of 2026-10-08). Finding F425, `DESIGN.md` D1125. Not reported upstream.

## Betaflight

The OSD task draws a frame in many short steps. It reads once whether a menu has the display before it draws
elements. Every later step of that frame draws without checking again. The steps that draw the statistics page do not
check either.

The menu task can run between two of these steps. A menu that opens there clears the screen and draws its page. The
rest of the frame then writes its flight elements over that page. Nothing removes them until the menu changes page or
closes.

Betaflight's OSD task ran in a test program with its display grabbed at random steps. It cleared the display or wrote
text in steps after its one check. This was not run in a full firmware image. How often a menu opens within a frame in
Betaflight was not measured.

## adaflight

Each step that draws elements, the statistics page or the pre-arm screen checks for a menu. A frame that has not begun
to draw elements ends there. In a frame under way, the remaining steps run and draw nothing.

## Proposed change for Betaflight

End the frame in `osdUpdate` at `OSD_STATE_UPDATE_CANVAS` when `displayIsGrabbed` is true. In
`OSD_STATE_REFRESH_STATS` and in the drawing states after the canvas update, leave out clears and writes while the
display is grabbed.
