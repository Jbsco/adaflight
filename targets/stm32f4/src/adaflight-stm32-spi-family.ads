--  What an SPI bus takes from its MCU family: a bus pin's alternate
--  function, whether the bus runs from a clock half of Bus_Clock_Hz, and the
--  highest SPI clock a divisor is chosen for and reported.
with Adaflight.Pins; use Adaflight.Pins;
with Adaflight.STM32.GPIO;
private package Adaflight.STM32.SPI.Family is
   function Function_Of (B : Bus; P : Pin) return Adaflight.STM32.GPIO.Alternate_Function;
   function Half_Clock (B : Bus) return Boolean;
   function Max_Hz return Interfaces.Unsigned_32;
end Adaflight.STM32.SPI.Family;
