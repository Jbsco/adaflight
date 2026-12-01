--  The AT32F435's SRAM size option: 192 KB, the size the image's layout
--  uses, which leaves the largest flash area without wait states. A chip set
--  otherwise has its user system data erased and the option written, then
--  restarts.
package Adaflight.STM32.SRAM_Option is
   procedure Check;
end Adaflight.STM32.SRAM_Option;
