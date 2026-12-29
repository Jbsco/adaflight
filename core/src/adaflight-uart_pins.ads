with Adaflight.I2C_Pins;
with Interfaces; use Interfaces;

--  The pins of each microcontroller's UARTs with their alternate functions, by pin tag.
package Adaflight.UART_Pins with Pure, SPARK_Mode is

   subtype Chip is I2C_Pins.Chip;
   subtype UART_Number is Positive range 1 .. 6;
   type Line is (TX, RX);
   subtype Pin_Function is Natural range 0 .. 14;

   --  Function is zero for a pin that the UART cannot use. Swapped is set for a pin of the opposite line. UARTs of
   --  STM32F7, STM32H7 and AT32F435 can exchange their two lines.
   type Pin_Use is record
      AF      : Pin_Function := 0;
      Swapped : Boolean := False;
   end record;

   function Use_Of (C : Chip; U : UART_Number; L : Line; Tag : Unsigned_8) return Pin_Use
   with
     Global => null,
     Post   =>
       (if Tag < 16 then Use_Of'Result.AF = 0)
       and then (if Use_Of'Result.Swapped then Use_Of'Result.AF /= 0 and then C not in I2C_Pins.STM32F405
                 | I2C_Pins.STM32F411 | I2C_Pins.STM32F446);

end Adaflight.UART_Pins;
