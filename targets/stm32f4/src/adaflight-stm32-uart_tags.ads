with Adaflight.Config_Groups;
with Adaflight.UART_Pins;
with Interfaces;

--  The pin tags of each hardware UART: its board's until the configuration gives others.
package Adaflight.STM32.UART_Tags is
   use type Interfaces.Unsigned_8;

   --  Sets the pins from the configuration. A pin that the table does not list for its UART becomes zero.
   procedure Configure (Pins : Adaflight.Config_Groups.Serial_Pin_Config_Record; C : Adaflight.UART_Pins.Chip);

   --  Zero for a line without a pin.
   function TX (U : Adaflight.UART_Pins.UART_Number) return Interfaces.Unsigned_8;
   function RX (U : Adaflight.UART_Pins.UART_Number) return Interfaces.Unsigned_8;
   function Pinned (U : Adaflight.UART_Pins.UART_Number) return Boolean is (TX (U) /= 0 or else RX (U) /= 0);

end Adaflight.STM32.UART_Tags;
