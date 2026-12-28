package body Adaflight.Thumb_Filter with SPARK_Mode is

   use type Interfaces.Unsigned_8;
   use type Interfaces.Unsigned_32;

   procedure Restore (Code : in out Byte_Array; Base : Interfaces.Unsigned_32) is
      subtype U32 is Interfaces.Unsigned_32;
      I : Natural;
   begin
      if Code'Length < 4 then
         return;
      end if;
      I := Code'First;
      --  A branch and link is two halfwords, the first with 11110 in its top
      --  bits and the second with 11111, with 22 bits of target between them.
      while I <= Code'Last - 3 loop
         pragma Loop_Invariant (I >= Code'First);
         pragma Loop_Variant (Increases => I);
         if (Code (I + 1) and 16#F8#) = 16#F0# and then (Code (I + 3) and 16#F8#) = 16#F8# then
            declare
               Target : constant U32 :=
                 Interfaces.Shift_Left (U32 (Code (I + 1) and 7), 19) or Interfaces.Shift_Left (U32 (Code (I)), 11)
                 or Interfaces.Shift_Left (U32 (Code (I + 3) and 7), 8) or U32 (Code (I + 2));
               Here   : constant U32 := Interfaces.Shift_Right (Base + U32 (I - Code'First) + 4, 1);
               Offset : constant U32 := (Target - Here) and 16#3F_FFFF#;
            begin
               Code (I + 1) := 16#F0# or Byte (Interfaces.Shift_Right (Offset, 19) and 7);
               Code (I) := Byte (Interfaces.Shift_Right (Offset, 11) and 16#FF#);
               Code (I + 3) := 16#F8# or Byte (Interfaces.Shift_Right (Offset, 8) and 7);
               Code (I + 2) := Byte (Offset and 16#FF#);
            end;
            I := I + 4;
         else
            I := I + 2;
         end if;
      end loop;
   end Restore;

end Adaflight.Thumb_Filter;
