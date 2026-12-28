with Interfaces;
with Adaflight.Bytes; use Adaflight.Bytes;

--  Thumb code is packed with absolute branch and link targets. Calls of one
--  subprogram then have equal bytes, and such code packs smaller. Restore
--  converts those targets back to offsets.
package Adaflight.Thumb_Filter with SPARK_Mode, Pure is

   --  Base is the address of the first byte of Code.
   procedure Restore (Code : in out Byte_Array; Base : Interfaces.Unsigned_32)
     with Global => null;

end Adaflight.Thumb_Filter;
