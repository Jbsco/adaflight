--  What an I2C bus takes from its MCU family: the length of the digital
--  noise filter in clock cycles.
private package Adaflight.STM32.I2C.Family is
   function Digital_Filter return Natural;
end Adaflight.STM32.I2C.Family;
