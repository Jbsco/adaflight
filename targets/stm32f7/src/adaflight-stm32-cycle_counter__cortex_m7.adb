--  The lock access register of a Cortex-M7's data watchpoint unit. Its key
--  lets software write that unit's registers.
with Interfaces;
with System;
package body Adaflight.STM32.Cycle_Counter is
   DWT_LAR : Interfaces.Unsigned_32
     with Import, Volatile, Address => System'To_Address (16#E000_1FB0#);
   Key     : constant Interfaces.Unsigned_32 := 16#C5AC_CE55#;

   procedure Unlock is
   begin
      DWT_LAR := Key;
   end Unlock;
end Adaflight.STM32.Cycle_Counter;
