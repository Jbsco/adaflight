package body Adaflight.UART_Pins with SPARK_Mode is

   use all type I2C_Pins.Chip;

   PA : constant := 16#10#;
   PB : constant := 16#20#;
   PC : constant := 16#30#;
   PD : constant := 16#40#;
   PE : constant := 16#50#;
   PG : constant := 16#70#;
   PH : constant := 16#80#;

   function STM32_Function (C : Chip; U : UART_Number; L : Line; Tag : Unsigned_8) return Pin_Function is
     (case U is
         when 1 =>
           (case L is
               when TX =>
                 (if Tag in PA + 9 | PB + 6 or else (C = STM32F411 and then Tag = PA + 15) then 7
                  elsif C = STM32H7 and then Tag = PB + 14 then 4
                  else 0),
               when RX =>
                 (if Tag in PA + 10 | PB + 7 or else (C = STM32F411 and then Tag = PB + 3) then 7
                  elsif C = STM32H7 and then Tag = PB + 15 then 4
                  else 0)),
         when 2 =>
           (case L is
               when TX => (if Tag in PA + 2 | PD + 5 then 7 else 0),
               when RX => (if Tag in PA + 3 | PD + 6 then 7 else 0)),
         when 3 =>
           (case L is
               when TX => (if Tag in PB + 10 | PC + 10 | PD + 8 then 7 else 0),
               when RX => (if Tag in PB + 11 | PC + 11 | PD + 9 then 7 else 0)),
         when 4 =>
           (case L is
               when TX =>
                 (if Tag in PA + 0 | PC + 10 or else (C = STM32H7 and then Tag in PB + 9 | PD + 1 | PH + 13) then 8
                  elsif C = STM32H7 and then Tag = PA + 12 then 6
                  else 0),
               when RX =>
                 (if Tag in PA + 1 | PC + 11 or else (C = STM32H7 and then Tag in PB + 8 | PD + 0 | PH + 14) then 8
                  elsif C = STM32H7 and then Tag = PA + 11 then 6
                  else 0)),
         when 5 =>
           (case L is
               when TX =>
                 (if Tag = PC + 12 then 8 elsif C = STM32H7 and then Tag in PB + 6 | PB + 13 then 14 else 0),
               when RX =>
                 (if Tag = PD + 2 then 8 elsif C = STM32H7 and then Tag in PB + 5 | PB + 12 then 14 else 0)),
         when 6 =>
           (case L is
               when TX =>
                 (if Tag = PC + 6 or else Tag = (if C = STM32F411 then PA + 11 else PG + 14)
                  then (if C = STM32H7 then 7 else 8)
                  else 0),
               when RX =>
                 (if Tag = PC + 7 or else Tag = (if C = STM32F411 then PA + 12 else PG + 9)
                  then (if C = STM32H7 then 7 else 8)
                  else 0)));

   function AT32_Function (U : UART_Number; L : Line; Tag : Unsigned_8) return Pin_Function is
     (case U is
         when 1 =>
           (case L is
               when TX => (if Tag in PA + 9 | PA + 15 | PB + 6 then 7 else 0),
               when RX => (if Tag in PA + 10 | PB + 3 | PB + 7 then 7 else 0)),
         when 2 =>
           (case L is
               when TX => (if Tag = PA + 2 then 7 elsif Tag in PA + 8 | PA + 14 then 8 else 0),
               when RX => (if Tag = PA + 3 then 7 elsif Tag = PA + 15 then 8 elsif Tag = PB + 0 then 6 else 0)),
         when 3 =>
           (case L is
               when TX => (if Tag in PB + 10 | PC + 4 | PC + 10 then 7 else 0),
               when RX => (if Tag in PB + 11 | PC + 5 | PC + 11 then 7 else 0)),
         when 4 =>
           (case L is
               when TX => (if Tag in PA + 0 | PC + 10 | PH + 3 then 8 else 0),
               when RX => (if Tag in PA + 1 | PC + 11 | PH + 2 then 8 else 0)),
         when 5 =>
           (case L is
               when TX => (if Tag in PB + 6 | PB + 9 | PC + 12 | PE + 10 then 8 else 0),
               when RX => (if Tag in PB + 5 | PB + 8 | PD + 2 | PE + 11 then 8 else 0)),
         when 6 =>
           (case L is
               when TX => (if Tag in PA + 4 | PA + 11 | PC + 6 | PG + 14 then 8 else 0),
               when RX => (if Tag in PA + 5 | PA + 12 | PC + 7 | PG + 9 then 8 else 0)));

   function Function_Of (C : Chip; U : UART_Number; L : Line; Tag : Unsigned_8) return Pin_Function is
     (if C = AT32F435 then AT32_Function (U, L, Tag)
      elsif C = STM32F411 and then U in 3 .. 5 then 0
      else STM32_Function (C, U, L, Tag));

   function Use_Of (C : Chip; U : UART_Number; L : Line; Tag : Unsigned_8) return Pin_Use is
      Own   : constant Pin_Function := Function_Of (C, U, L, Tag);
      Other : constant Pin_Function := Function_Of (C, U, (if L = TX then RX else TX), Tag);
   begin
      if Own = 0 and then Other /= 0 and then C not in STM32F405 | STM32F411 | STM32F446 then
         return (AF => Other, Swapped => True);
      end if;
      return (AF => Own, Swapped => False);
   end Use_Of;

   function Lines_Of (C : Chip; U : UART_Number; TX_Tag, RX_Tag : Unsigned_8; Half_Duplex : Boolean) return Port_Lines
   is
      Send    : constant Pin_Use := Use_Of (C, U, TX, TX_Tag);
      Receive : constant Pin_Use := Use_Of (C, U, RX, RX_Tag);
   begin
      if Half_Duplex or else Receive.AF = 0 or else (Send.AF /= 0 and then Send.Swapped /= Receive.Swapped) then
         return (TX => Send.AF, RX => 0, Swap => Send.Swapped);
      end if;
      return (TX => Send.AF, RX => Receive.AF, Swap => Receive.Swapped);
   end Lines_Of;

end Adaflight.UART_Pins;
