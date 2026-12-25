--  The board's beeper: a pin driven high or low, or at a frequency a square
--  wave at half duty from the pin's timer channel, silent without one.
with Adaflight.Config_Groups;
package Adaflight.STM32.Sound is
   procedure Init (C : Adaflight.Config_Groups.Configuration);
   procedure Set (On : Boolean);
end Adaflight.STM32.Sound;
