package body Adaflight.STM32.I2C.Family is
   use type Adaflight.Pins.Port_Name;
   use type Adaflight.Pins.Pin_Number;

   --  AF4, but AF8 for I2C1 on PA9 and PA10, and AF7 for I2C2 on PB9 and
   --  I2C3 on PB13.
   function Alternate_Function (B : Bus; P : Adaflight.Pins.Pin) return Adaflight.STM32.GPIO.Alternate_Function is
     (if B = I2C1 and then P.Port = Adaflight.Pins.Port_A then 8
      elsif B = I2C2 and then P.Port = Adaflight.Pins.Port_B and then P.Number = 9 then 7
      elsif B = I2C3 and then P.Port = Adaflight.Pins.Port_B and then P.Number = 13 then 7
      else 4);

   function Digital_Filter return Natural is (15);
end Adaflight.STM32.I2C.Family;
