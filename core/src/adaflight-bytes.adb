package body Adaflight.Bytes with SPARK_Mode is

   -----------------
   -- CRC16_CCITT --
   -----------------

   function CRC16_CCITT (CRC : Unsigned_16; A : Byte) return Unsigned_16 is
      C : Unsigned_16 := CRC xor Interfaces.Shift_Left (Unsigned_16 (A), 8);
   begin
      for I in 1 .. 8 loop
         if (C and 16#8000#) /= 0 then
            C := Interfaces.Shift_Left (C, 1) xor 16#1021#;
         else
            C := Interfaces.Shift_Left (C, 1);
         end if;
      end loop;
      return C;
   end CRC16_CCITT;

   ------------------------
   -- CRC16_CCITT_Update --
   ------------------------

   function CRC16_CCITT_Update (CRC : Unsigned_16; Data : Byte_Array) return Unsigned_16 is
      C : Unsigned_16 := CRC;
   begin
      for I in Data'Range loop
         C := CRC16_CCITT (C, Data (I));
      end loop;
      return C;
   end CRC16_CCITT_Update;

   --  CRC-8 of each low and high half byte for the DVB-S2 polynomial. A
   --  byte's CRC is the exclusive or of its two entries.
   type Half_Table is array (Byte range 0 .. 15) of Byte;
   DVB_S2_Low  : constant Half_Table :=
     (16#00#, 16#D5#, 16#7F#, 16#AA#, 16#FE#, 16#2B#, 16#81#, 16#54#,
      16#29#, 16#FC#, 16#56#, 16#83#, 16#D7#, 16#02#, 16#A8#, 16#7D#);
   DVB_S2_High : constant Half_Table :=
     (16#00#, 16#52#, 16#A4#, 16#F6#, 16#9D#, 16#CF#, 16#39#, 16#6B#,
      16#EF#, 16#BD#, 16#4B#, 16#19#, 16#72#, 16#20#, 16#D6#, 16#84#);

   ----------
   -- CRC8 --
   ----------

   function CRC8 (CRC : Byte; A : Byte; Poly : Byte) return Byte is
      C : Byte := CRC xor A;
   begin
      if Poly = DVB_S2_Polynomial then
         return DVB_S2_Low (C and 15) xor DVB_S2_High (Interfaces.Shift_Right (C, 4));
      end if;
      for I in 1 .. 8 loop
         if (C and 16#80#) /= 0 then
            C := Interfaces.Shift_Left (C, 1) xor Poly;
         else
            C := Interfaces.Shift_Left (C, 1);
         end if;
      end loop;
      return C;
   end CRC8;

   -----------------
   -- CRC8_Update --
   -----------------

   function CRC8_Update (CRC : Byte; Data : Byte_Array; Poly : Byte) return Byte is
      C : Byte := CRC;
   begin
      for I in Data'Range loop
         C := CRC8 (C, Data (I), Poly);
      end loop;
      return C;
   end CRC8_Update;

   ---------------------
   -- CRC8_Xor_Update --
   ---------------------

   function CRC8_Xor_Update (CRC : Byte; Data : Byte_Array) return Byte is
      C : Byte := CRC;
   begin
      for I in Data'Range loop
         C := C xor Data (I);
      end loop;
      return C;
   end CRC8_Xor_Update;

   ----------------
   -- FNV_Update --
   ----------------

   function FNV_Update (Hash : Unsigned_32; Data : Byte_Array) return Unsigned_32 is
      H : Unsigned_32 := Hash;
   begin
      for I in Data'Range loop
         H := H * FNV_Prime;
         H := H xor Unsigned_32 (Data (I));
      end loop;
      return H;
   end FNV_Update;

end Adaflight.Bytes;
