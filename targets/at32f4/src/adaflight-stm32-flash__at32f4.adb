with Interfaces;
package body Adaflight.STM32.Flash is
   use type Interfaces.Unsigned_32;
   function Shift_Left (Value : Unsigned_32; Amount : Natural) return Unsigned_32 renames Interfaces.Shift_Left;

   Base   : constant := 16#4002_3C00#;
   UNLOCK : Unsigned_32 with Volatile, Import, Address => System'To_Address (Base + 16#04#);
   STS    : Unsigned_32 with Volatile, Import, Address => System'To_Address (Base + 16#0C#);
   CTRL   : Unsigned_32 with Volatile, Import, Address => System'To_Address (Base + 16#10#);
   ADDR   : Unsigned_32 with Volatile, Import, Address => System'To_Address (Base + 16#14#);

   OBF     : constant Unsigned_32 := 2 ** 0;
   PRGMERR : constant Unsigned_32 := 2 ** 2;
   EPPERR  : constant Unsigned_32 := 2 ** 4;
   ODF     : constant Unsigned_32 := 2 ** 5;
   FPRGM   : constant Unsigned_32 := 2 ** 0;
   SECERS  : constant Unsigned_32 := 2 ** 1;
   ERSTR   : constant Unsigned_32 := 2 ** 6;
   OPLK    : constant Unsigned_32 := 2 ** 7;

   Key_1 : constant Unsigned_32 := 16#4567_0123#;
   Key_2 : constant Unsigned_32 := 16#CDEF_89AB#;

   Page_Size : constant := Adaflight.STM32.Memory.Flash_Page_Size;

   subtype Word_Index is Natural range 0 .. Config_Size / 4 - 1;
   Words : array (Word_Index) of Unsigned_32
     with Import, Volatile, Address => System'To_Address (Config_Address);

   procedure Wait is
   begin
      while (STS and OBF) /= 0 loop
         null;
      end loop;
   end Wait;

   function Error return Boolean is ((STS and (PRGMERR or EPPERR)) /= 0);

   procedure Clear_Flags is
   begin
      STS := ODF or PRGMERR or EPPERR;
   end Clear_Flags;

   procedure Write (Data : Byte_Array; OK : out Boolean) is
      Count : constant Natural := (Data'Length + 3) / 4;
      Pages : constant Natural := (4 * Count + Page_Size - 1) / Page_Size;
      Word  : Unsigned_32;
   begin
      Wait;
      if (CTRL and OPLK) /= 0 then
         UNLOCK := Key_1;
         UNLOCK := Key_2;
      end if;
      Clear_Flags;
      for P in 0 .. Pages - 1 loop
         CTRL := CTRL or SECERS;
         ADDR := Unsigned_32 (Config_Address + P * Page_Size);
         CTRL := CTRL or ERSTR;
         Wait;
         CTRL := CTRL and not SECERS;
         exit when Error;
      end loop;
      if not Error then
         for I in 0 .. Count - 1 loop
            Word := 0;
            for K in reverse 0 .. 3 loop
               Word := Shift_Left (Word, 8);
               if 4 * I + K < Data'Length then
                  Word := Word or Unsigned_32 (Data (Data'First + 4 * I + K));
               else
                  Word := Word or 16#FF#;
               end if;
            end loop;
            CTRL := CTRL or FPRGM;
            Words (I) := Word;
            Wait;
            CTRL := CTRL and not FPRGM;
            exit when Error;
         end loop;
      end if;
      OK := not Error;
      Clear_Flags;
      CTRL := CTRL or OPLK;
   end Write;
end Adaflight.STM32.Flash;
