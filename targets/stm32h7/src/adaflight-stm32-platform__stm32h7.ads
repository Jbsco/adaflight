--  The STM32H7's clocks as the generated run-time library sets them. An
--  STM32H743 runs its core at 400 MHz and its peripheral buses at 100 MHz,
--  an STM32H730 at 520 and 130 MHz. Timers run at twice their bus's rate.
--  PLL1's Q output, the kernel clock of SPI and SDMMC, runs at the
--  peripheral buses' rate.
--  DMA buffers go to the D2 RAM, which the DMA reaches and the cache unit
--  keeps uncached.
with Adaflight.STM32.Clocks;
package Adaflight.STM32.Platform is
   F4            : constant Boolean := False;
   Core_Hz       : constant := Adaflight.STM32.Clocks.Core_Hz;
   APB1_Hz       : constant := Adaflight.STM32.Clocks.APB1_Hz;
   APB2_Hz       : constant := Adaflight.STM32.Clocks.APB2_Hz;
   APB1_Timer_Hz : constant := 2 * APB1_Hz;
   APB2_Timer_Hz : constant := 2 * APB2_Hz;
   DMA_Section   : constant String := ".bss.dma";
   --  Bit-banged DShot: whether the automatic choice takes it only with
   --  telemetry, whether a motor pin needs a timer channel, and its pins'
   --  output speed setting.
   Bitbang_Needs_Telemetry : constant Boolean := False;
   Bitbang_Needs_Channel   : constant Boolean := True;
   Bitbang_Pin_Speed       : constant := 0;
end Adaflight.STM32.Platform;
