--  The external interrupt lines of the STM32F405. A pin's line is armed on its
--  rising edge, or set to its falling edge and left masked. A line is masked
--  and unmasked. A vector's enabled and pending lines are taken with their
--  pending flags cleared.
with Adaflight.EXTI_Lines;
with Adaflight.Pins; use Adaflight.Pins;
package Adaflight.STM32.EXTI is
   procedure Enable_Rising (P : Pin);
   procedure Configure_Falling (P : Pin);
   procedure Unmask (P : Pin);
   procedure Mask (P : Pin);
   procedure Take_Pending (Mask : Adaflight.EXTI_Lines.Line_Mask; Active : out Adaflight.EXTI_Lines.Line_Mask);
   --  The enabled lines with their pending flags set, and those flags cleared.
   function Pending return Adaflight.EXTI_Lines.Line_Mask;
   procedure Clear (Lines : Adaflight.EXTI_Lines.Line_Mask);
end Adaflight.STM32.EXTI;
