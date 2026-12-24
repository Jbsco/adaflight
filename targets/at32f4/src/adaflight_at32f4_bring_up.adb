--  The AT32F435 image so far: a banner on UART1 at 115200 baud, every byte
--  received there sent back, and the board's first LED blinking at 1 Hz.
with Ada.Real_Time; use Ada.Real_Time;
with Adaflight.Board;
with Adaflight.Bytes; use Adaflight.Bytes;
with Adaflight.STM32.EXTI_Dispatch; pragma Unreferenced (Adaflight.STM32.EXTI_Dispatch);
with Adaflight.STM32.GPIO;
with Adaflight.STM32.USART; use Adaflight.STM32.USART;

procedure Adaflight_At32f4_Bring_Up is
   Line  : Port := (Which => UART1);
   Data  : Byte_Array (1 .. 64);
   Count : Natural;
   Ticks : Natural := 0;
   Next  : Time := Clock;
begin
   Adaflight.STM32.GPIO.Enable_Port (Adaflight.Board.LED0_Pin.Port);
   Adaflight.STM32.GPIO.Set_Output (Adaflight.Board.LED0_Pin);
   Init (UART1, 115_200);
   Put (Line, "adaflight AT32F435" & ASCII.CR & ASCII.LF);
   loop
      Take (UART1, Data, Count);
      if Count > 0 then
         Put (Line, Data (Data'First .. Data'First + Count - 1));
      end if;
      Ticks := (Ticks + 1) mod 50;
      if Ticks = 0 then
         Adaflight.STM32.GPIO.Toggle (Adaflight.Board.LED0_Pin);
      end if;
      Next := Next + Milliseconds (10);
      delay until Next;
   end loop;
end Adaflight_At32f4_Bring_Up;
