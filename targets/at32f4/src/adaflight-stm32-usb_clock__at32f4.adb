with Interfaces; use Interfaces;
with System;
with Adaflight.STM32.Clocks;
--  The AT32F435's USB clock: the PLL, its reset source for USB, divided by
--  six from 288 MHz to 48 MHz.
package body Adaflight.STM32.USB_Clock is
   pragma Compile_Time_Error (Adaflight.STM32.Clocks.Core_Hz /= 288_000_000, "USB divider set for 288 MHz");

   CRM_MISC2 : Unsigned_32 with Volatile, Import, Address => System'To_Address (16#4002_38A4#);

   USB_Divider : constant Unsigned_32 := 16#F# * 2 ** 12;
   Divide_By_6 : constant Unsigned_32 := 16#B# * 2 ** 12;

   procedure Start is
   begin
      CRM_MISC2 := (CRM_MISC2 and not USB_Divider) or Divide_By_6;
   end Start;
end Adaflight.STM32.USB_Clock;
