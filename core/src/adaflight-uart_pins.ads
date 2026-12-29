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

   --  The functions of a port's two lines, zero for a line that stays unused, and whether the UART exchanges them.
   --  A half duplex port uses its transmit pin alone. The exchange moves both lines, so a receive pin that needs a
   --  different setting from its transmit pin stays unused.
   type Port_Lines is record
      TX, RX : Pin_Function := 0;
      Swap   : Boolean := False;
   end record;

   function Lines_Of (C : Chip; U : UART_Number; TX_Tag, RX_Tag : Unsigned_8; Half_Duplex : Boolean) return Port_Lines
   with
     Global => null,
     Post   =>
       Lines_Of'Result.TX = Use_Of (C, U, TX, TX_Tag).AF
       and then (if Half_Duplex then Lines_Of'Result.RX = 0)
       and then (if Lines_Of'Result.TX /= 0 then Lines_Of'Result.Swap = Use_Of (C, U, TX, TX_Tag).Swapped)
       and then (if Lines_Of'Result.RX /= 0
                 then Lines_Of'Result.RX = Use_Of (C, U, RX, RX_Tag).AF
                   and then Lines_Of'Result.Swap = Use_Of (C, U, RX, RX_Tag).Swapped)
       and then (if not Half_Duplex
                   and then (Use_Of (C, U, TX, TX_Tag).AF = 0
                             or else Use_Of (C, U, TX, TX_Tag).Swapped = Use_Of (C, U, RX, RX_Tag).Swapped)
                 then Lines_Of'Result.RX = Use_Of (C, U, RX, RX_Tag).AF)
       and then (if Lines_Of'Result.TX = 0 and then Lines_Of'Result.RX = 0 then not Lines_Of'Result.Swap);

end Adaflight.UART_Pins;
