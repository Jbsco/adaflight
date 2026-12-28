--  The I2C buses as masters at up to 400 kHz, for the register devices on them:
--  a bus started on its pins, a register read of a device as one write of
--  the register and one read of the bytes, and a register write as one
--  write of two bytes, each failed by a missing acknowledge or a bus that
--  does not finish in time.
with Interfaces;
with Adaflight.Bytes; use Adaflight.Bytes;
with Adaflight.Pins;
package Adaflight.STM32.I2C is
   type Bus is (I2C1, I2C2, I2C3, I2C4);
   subtype Speed_KHz is Positive range 100 .. 400;
   --  The register that a transfer leaves out, for a device without registers.
   No_Register : constant Byte := 16#FF#;
   procedure Init (B : Bus; SCL, SDA : Adaflight.Pins.Pin; Speed : Speed_KHz := Speed_KHz'Last);
   function Started (B : Bus) return Boolean;
   --  Data'Length bytes from the device's register, OK when every byte was
   --  acknowledged and the transfer finished.
   procedure Read (B : Bus; Address : Byte; Register : Byte; Data : out Byte_Array; OK : out Boolean)
     with Pre => Data'Length in 1 .. 255;
   procedure Write (B : Bus; Address : Byte; Register : Byte; Value : Byte; OK : out Boolean);
   --  The transfers failed since the start, on every bus together.
   function Errors return Interfaces.Unsigned_16;
   --  Longest wait for one step of a transfer. One byte takes 23 microseconds.
   Timeout_Us : constant Interfaces.Unsigned_32 := 1_000;
end Adaflight.STM32.I2C;
