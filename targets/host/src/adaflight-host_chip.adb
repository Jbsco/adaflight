with Adaflight.Board;
package body Adaflight.Host_Chip is

   function Board_Chip return Adaflight.I2C_Pins.Chip is
      use Adaflight.I2C_Pins;
      Name : String renames Adaflight.Board.MCU_Name;
   begin
      for C in Chip loop
         if Name'Length >= Chip'Image (C)'Length
           and then Name (Name'First .. Name'First + Chip'Image (C)'Length - 1) = Chip'Image (C)
         then
            return C;
         end if;
      end loop;
      return STM32F405;
   end Board_Chip;

end Adaflight.Host_Chip;
