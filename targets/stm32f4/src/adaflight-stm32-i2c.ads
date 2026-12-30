--  The I2C buses as masters at up to 400 kHz, for the register devices on them:
--  a bus started on its pins, a register read of a device as one write of
--  the register and one read of the bytes, and a register write as one
--  write of two bytes, each failed by a missing acknowledge or a bus that
--  does not finish in time. A caller either waits for a transfer's end, or
--  starts one and asks later whether it has ended.
with Interfaces;
with System;
with Adaflight.Bytes; use Adaflight.Bytes;
with Adaflight.Pins;
package Adaflight.STM32.I2C is
   type Bus is (I2C1, I2C2, I2C3, I2C4);
   subtype Speed_KHz is Positive range 100 .. 400;
   --  The register that a transfer leaves out, for a device without registers.
   No_Register : constant Byte := 16#FF#;
   --  Whether the microcontroller has the bus on a pair of pin tags.
   function On_Bus (B : Bus; SCL, SDA : Interfaces.Unsigned_8) return Boolean;
   procedure Init (B : Bus; SCL, SDA : Adaflight.Pins.Pin; Speed : Speed_KHz := Speed_KHz'Last);
   function Started (B : Bus) return Boolean;
   --  Data'Length bytes from the device's register, OK when every byte was
   --  acknowledged and the transfer finished.
   procedure Read (B : Bus; Address : Byte; Register : Byte; Data : out Byte_Array; OK : out Boolean)
     with Pre => Data'Length in 1 .. 255;
   procedure Write (B : Bus; Address : Byte; Register : Byte; Value : Byte; OK : out Boolean);
   --  Who started a transfer, so that each one gets the result of its own.
   --  Read and Write start theirs as Other.
   type User is (Barometer, Compass, Pitot, Other);
   --  A transfer whose caller does not wait for its end. Started is false only while
   --  the bus runs another transfer. The Length bytes at Into stay in place
   --  until the bus is no longer busy.
   procedure Start_Read
     (B : Bus; By : User; Address : Byte; Register : Byte; Into : System.Address; Length : Positive;
      Started : out Boolean)
     with Pre => Length <= 255;
   procedure Start_Write (B : Bus; By : User; Address : Byte; Register : Byte; Value : Byte; Started : out Boolean);
   --  Whether the bus runs a transfer, and whether the last one that this
   --  user started failed.
   procedure Check (B : Bus; By : User; Busy : out Boolean; Failed : out Boolean);
   --  The transfers failed since the start, on every bus together.
   function Errors return Interfaces.Unsigned_16;
   --  Bus restarts with clocks after a fault, on every bus together. Each
   --  takes its caller 0.1 ms, or 0.5 ms with a clock line kept low.
   --  STM32F4 alone has them.
   function Restarts return Interfaces.Unsigned_16;
   --  Limit of a transfer before its bytes' time. One byte takes 23 microseconds.
   Timeout_Us : constant Interfaces.Unsigned_32 := 1_000;
   --  Added to it for each byte of a transfer.
   Byte_Timeout_Us : constant Interfaces.Unsigned_32 := 100;
end Adaflight.STM32.I2C;
