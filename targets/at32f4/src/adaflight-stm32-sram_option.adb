with Interfaces; use Interfaces;
with System;
with Adaflight.STM32.MCU;
package body Adaflight.STM32.SRAM_Option is
   Base       : constant := 16#4002_3C00#;
   UNLOCK     : Unsigned_32 with Volatile, Import, Address => System'To_Address (Base + 16#04#);
   USD_UNLOCK : Unsigned_32 with Volatile, Import, Address => System'To_Address (Base + 16#08#);
   STS        : Unsigned_32 with Volatile, Import, Address => System'To_Address (Base + 16#0C#);
   CTRL       : Unsigned_32 with Volatile, Import, Address => System'To_Address (Base + 16#10#);
   USD_STATUS : Unsigned_32 with Volatile, Import, Address => System'To_Address (Base + 16#1C#);
   UNLOCK2    : Unsigned_32 with Volatile, Import, Address => System'To_Address (Base + 16#44#);

   FAP_Address   : constant System.Address := System'To_Address (16#1FFF_C000#);
   EOPB0_Address : constant System.Address := System'To_Address (16#1FFF_C010#);
   USD_EOPB0     : Unsigned_16 with Volatile, Import, Address => EOPB0_Address;

   Key_1 : constant Unsigned_32 := 16#4567_0123#;
   Key_2 : constant Unsigned_32 := 16#CDEF_89AB#;

   Busy           : constant Unsigned_32 := 2 ** 0;
   Program_Error  : constant Unsigned_32 := 2 ** 2;
   Protect_Error  : constant Unsigned_32 := 2 ** 4;
   USD_Program    : constant Unsigned_32 := 2 ** 4;
   USD_Erase      : constant Unsigned_32 := 2 ** 5;
   Erase_Start    : constant Unsigned_32 := 2 ** 6;
   USD_Unlocked   : constant Unsigned_32 := 2 ** 9;
   Access_Locked  : constant Unsigned_32 := 2 ** 1;
   Relieve_Key    : constant Unsigned_16 := 16#00A5#;
   SRAM_Mask      : constant Unsigned_16 := 2#111#;
   SRAM_192K      : constant Unsigned_16 := 16#05#;
   Spins          : constant := 10_000_000;

   procedure Wait_Idle is
   begin
      for Spin in 1 .. Spins loop
         exit when (STS and Busy) = 0;
      end loop;
   end Wait_Idle;

   procedure Unlock_USD is
   begin
      USD_UNLOCK := Key_1;
      USD_UNLOCK := Key_2;
      for Spin in 1 .. Spins loop
         exit when (CTRL and USD_Unlocked) /= 0;
      end loop;
   end Unlock_USD;

   procedure Program (At_Address : System.Address; Value : Unsigned_16) is
      Half : Unsigned_16 with Volatile, Import, Address => At_Address;
   begin
      CTRL := CTRL or USD_Program;
      Half := Value;
      Wait_Idle;
      CTRL := CTRL and not USD_Program;
   end Program;

   procedure Check is
      Relieve : Boolean;
   begin
      if (USD_EOPB0 and SRAM_Mask) = SRAM_192K then
         return;
      end if;
      UNLOCK := Key_1;
      UNLOCK := Key_2;
      UNLOCK2 := Key_1;
      UNLOCK2 := Key_2;
      Relieve := (USD_STATUS and Access_Locked) = 0;
      Unlock_USD;
      CTRL := CTRL or USD_Erase;
      CTRL := CTRL or Erase_Start;
      Wait_Idle;
      CTRL := CTRL and not USD_Erase;
      if Relieve and then (STS and (Busy or Program_Error or Protect_Error)) = 0 then
         Program (FAP_Address, Relieve_Key);
      end if;
      Unlock_USD;
      Program (EOPB0_Address, SRAM_192K);
      Adaflight.STM32.MCU.Reset;
   end Check;
end Adaflight.STM32.SRAM_Option;
