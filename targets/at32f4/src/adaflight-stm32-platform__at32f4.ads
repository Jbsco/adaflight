--  The AT32F435's clocks as the run-time library sets them, the timers at twice
--  their bus, and the section the DMA buffers go to, the main RAM. F4 is set for
--  its USB core, which is an STM32F4's.
with Adaflight.STM32.Clocks;
package Adaflight.STM32.Platform is
   F4            : constant Boolean := True;
   Core_Hz       : constant := Adaflight.STM32.Clocks.Core_Hz;
   APB1_Hz       : constant := Adaflight.STM32.Clocks.APB1_Hz;
   APB2_Hz       : constant := Adaflight.STM32.Clocks.APB2_Hz;
   APB1_Timer_Hz : constant := 2 * APB1_Hz;
   APB2_Timer_Hz : constant := 2 * APB2_Hz;
   DMA_Section   : constant String := ".bss";
   --  Bit-banged DShot: whether the automatic choice takes it only with
   --  telemetry, whether a motor pin needs a timer channel, and its pins'
   --  drive strength setting.
   Bitbang_Needs_Telemetry : constant Boolean := False;
   Bitbang_Needs_Channel   : constant Boolean := False;
   Bitbang_Pin_Speed       : constant := 1;
end Adaflight.STM32.Platform;
