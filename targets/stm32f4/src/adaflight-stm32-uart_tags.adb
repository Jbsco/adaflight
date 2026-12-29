with Adaflight.Board;
package body Adaflight.STM32.UART_Tags is
   use Adaflight.UART_Pins;

   type Tags is array (UART_Number) of Interfaces.Unsigned_8;
   TX_Tags : Tags :=
     (Adaflight.Board.UART1_TX_Tag, Adaflight.Board.UART2_TX_Tag, Adaflight.Board.UART3_TX_Tag,
      Adaflight.Board.UART4_TX_Tag, Adaflight.Board.UART5_TX_Tag, Adaflight.Board.UART6_TX_Tag);
   RX_Tags : Tags :=
     (Adaflight.Board.UART1_RX_Tag, Adaflight.Board.UART2_RX_Tag, Adaflight.Board.UART3_RX_Tag,
      Adaflight.Board.UART4_RX_Tag, Adaflight.Board.UART5_RX_Tag, Adaflight.Board.UART6_RX_Tag);

   procedure Configure (Pins : Adaflight.Config_Groups.Serial_Pin_Config_Record; C : Chip) is
      function Usable (U : UART_Number; L : Line; Tag : Interfaces.Unsigned_8) return Interfaces.Unsigned_8 is
        (if Use_Of (C, U, L, Tag).AF /= 0 then Tag else 0);
   begin
      for U in UART_Number loop
         TX_Tags (U) := Usable (U, Adaflight.UART_Pins.TX, Pins.Io_Tag_Tx (U - 1));
         RX_Tags (U) := Usable (U, Adaflight.UART_Pins.RX, Pins.Io_Tag_Rx (U - 1));
      end loop;
   end Configure;

   function TX (U : UART_Number) return Interfaces.Unsigned_8 is (TX_Tags (U));
   function RX (U : UART_Number) return Interfaces.Unsigned_8 is (RX_Tags (U));

end Adaflight.STM32.UART_Tags;
