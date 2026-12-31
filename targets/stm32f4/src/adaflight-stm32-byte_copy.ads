--  Byte copies between buffers that start on any byte boundary.
with Adaflight.Bytes;
package Adaflight.STM32.Byte_Copy is
   --  Copies From to To with the image's memcpy. The two arrays do not overlap.
   procedure Copy (To : out Adaflight.Bytes.Byte_Array; From : Adaflight.Bytes.Byte_Array)
     with Pre => To'Length = From'Length;
end Adaflight.STM32.Byte_Copy;
