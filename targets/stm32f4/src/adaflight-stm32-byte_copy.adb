with Interfaces.C;
with System;
package body Adaflight.STM32.Byte_Copy is

   procedure Copy (To : out Adaflight.Bytes.Byte_Array; From : Adaflight.Bytes.Byte_Array) is
      procedure Memory_Copy (Target, Source : System.Address; Count : Interfaces.C.size_t)
        with Import, Convention => C, External_Name => "memcpy";
   begin
      if From'Length > 0 then
         Memory_Copy (To'Address, From'Address, Interfaces.C.size_t (From'Length));
      end if;
   end Copy;
end Adaflight.STM32.Byte_Copy;
