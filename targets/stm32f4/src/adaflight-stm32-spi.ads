--  The SPI buses of the STM32F405 as masters in mode 3 unless a device sets
--  mode 0, eight bits, most significant bit first, with the select pins
--  driven by the devices: a polled full duplex transfer, and the clock
--  divisor from the bus clock of SPI1. Where the family runs a bus from a
--  clock of half that, its divisor is halved to give the same SPI clock.
with Interfaces;
with Adaflight.Bytes; use Adaflight.Bytes;
with Adaflight.Pins; use Adaflight.Pins;
with Adaflight.STM32.Platform;
package Adaflight.STM32.SPI is
   type Bus is (SPI1, SPI2, SPI3, SPI4, SPI5, SPI6);
   Bus_Clock_Hz : constant := Adaflight.STM32.Platform.APB2_Hz;
   procedure Init (B : Bus; SCK, SDI, SDO : Pin);
   --  Whether the bus was started.
   function Started (B : Bus) return Boolean;
   --  A device takes the bus, how many did, and whether one did.
   procedure Register (B : Bus);
   function Devices (B : Bus) return Natural;
   function Registered (B : Bus) return Boolean is (Devices (B) > 0);
   --  The smallest power of two from 2 to 256 that brings the clock to Hz
   --  or below.
   function Divider (Hz : Interfaces.Unsigned_32) return Interfaces.Unsigned_16;
   --  The SPI clock of a divisor.
   function Clock_Of (Divisor : Interfaces.Unsigned_16) return Interfaces.Unsigned_32;
   procedure Set_Divisor (B : Bus; Divisor : Interfaces.Unsigned_16);
   --  Mode 0, which samples on the clock's leading edge, or mode 3; between
   --  transfers only.
   procedure Set_Mode (B : Bus; Leading_Edge : Boolean);
   --  Every byte of Tx out, each byte in to Rx from its first index.
   procedure Transfer (B : Bus; Tx : Byte_Array; Rx : out Byte_Array)
     with Pre => Rx'Length >= Tx'Length;
end Adaflight.STM32.SPI;
