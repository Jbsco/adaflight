--  What an I2C bus takes from its MCU family: a bus pin's alternate
--  function, and the length of the digital noise filter in clock cycles.
with Adaflight.Pins;
with Adaflight.STM32.GPIO;
private package Adaflight.STM32.I2C.Family is
   function Alternate_Function (B : Bus; P : Adaflight.Pins.Pin) return Adaflight.STM32.GPIO.Alternate_Function;
   function Digital_Filter return Natural;
end Adaflight.STM32.I2C.Family;
