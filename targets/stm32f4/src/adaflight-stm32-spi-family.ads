--  What an SPI bus takes from its MCU family: its registers' address, a bus
--  pin's alternate function, whether the bus runs from a clock half of
--  Bus_Clock_Hz, and the highest SPI clock a divisor is chosen for and
--  reported.
with System;
with Adaflight.Pins; use Adaflight.Pins;
with Adaflight.STM32.GPIO;
private package Adaflight.STM32.SPI.Family is
   Base : constant array (Bus) of System.Address :=
     (SPI1 => System'To_Address (16#4001_3000#),
      SPI2 => System'To_Address (16#4000_3800#),
      SPI3 => System'To_Address (16#4000_3C00#),
      SPI4 => System'To_Address (16#4001_3400#),
      SPI5 => System'To_Address (16#4001_5000#),
      SPI6 => System'To_Address (16#4001_5400#));
   function Function_Of (B : Bus; P : Pin) return Adaflight.STM32.GPIO.Alternate_Function;
   function Half_Clock (B : Bus) return Boolean;
   function Max_Hz return Interfaces.Unsigned_32;
end Adaflight.STM32.SPI.Family;
