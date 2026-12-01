with Adaflight.STM32.Memory;
package body Adaflight.STM32.I2C.Family is
   use type Adaflight.Pins.Port_Name;

   --  AF4, and the family's own for I2C4 on port B.
   function Alternate_Function (B : Bus; P : Adaflight.Pins.Pin) return Adaflight.STM32.GPIO.Alternate_Function is
     (if B = I2C4 and then P.Port = Adaflight.Pins.Port_B then Adaflight.STM32.Memory.I2C4_Port_B_Function else 4);

   function Digital_Filter return Natural is (0);
end Adaflight.STM32.I2C.Family;
