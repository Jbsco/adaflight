with Interfaces; use Interfaces;

--  The pins of each microcontroller's I2C buses with their alternate functions, by pin tag.
package Adaflight.I2C_Pins with Pure, SPARK_Mode is

   type Chip is (STM32F405, STM32F411, STM32F446, STM32F722, STM32F745, STM32H7, AT32F435);
   subtype Bus_Number is Positive range 1 .. 4;
   type Line is (SCL, SDA);
   --  Zero for a pin that is not on that line of the bus.
   subtype Pin_Function is Natural range 0 .. 9;

   function Function_Of (C : Chip; B : Bus_Number; L : Line; Tag : Unsigned_8) return Pin_Function
   with Global => null, Post => (if Tag < 16 then Function_Of'Result = 0);

end Adaflight.I2C_Pins;
