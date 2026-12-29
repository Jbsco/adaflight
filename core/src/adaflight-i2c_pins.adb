package body Adaflight.I2C_Pins with SPARK_Mode is

   PA : constant := 16#10#;
   PB : constant := 16#20#;
   PC : constant := 16#30#;
   PD : constant := 16#40#;
   PF : constant := 16#60#;
   PH : constant := 16#80#;

   function STM32_Function (C : Chip; B : Bus_Number; L : Line; Tag : Unsigned_8) return Pin_Function is
     (case B is
         when 1 =>
           (case L is
               when SCL => (if Tag in PB + 6 | PB + 8 then 4 else 0),
               when SDA => (if Tag in PB + 7 | PB + 9 then 4 else 0)),
         when 2 =>
           (case L is
               when SCL => (if Tag in PB + 10 | PF + 1 then 4 else 0),
               when SDA =>
                 (if Tag = PF + 0 or else Tag = (if C = STM32F446 then PC + 12 else PB + 11) then 4
                  elsif C = STM32F411 and then Tag in PB + 3 | PB + 9 then 9
                  else 0)),
         when 3 =>
           (case L is
               when SCL => (if Tag = PA + 8 then 4 else 0),
               when SDA =>
                 (if Tag = PC + 9 then 4 elsif C = STM32F411 and then Tag in PB + 4 | PB + 8 then 9 else 0)),
         when 4 =>
           (if C not in STM32F745 | STM32H7 then 0
            else
              (case L is
                  when SCL =>
                    (if Tag in PD + 12 | PF + 14 then 4 elsif C = STM32H7 and then Tag in PB + 6 | PB + 8 then 6
                     else 0),
                  when SDA =>
                    (if Tag in PD + 13 | PF + 15 then 4 elsif C = STM32H7 and then Tag in PB + 7 | PB + 9 then 6
                     else 0))));

   function AT32_Function (B : Bus_Number; L : Line; Tag : Unsigned_8) return Pin_Function is
     (case B is
         when 1 =>
           (case L is
               when SCL => (if Tag = PA + 9 then 8 elsif Tag in PB + 6 | PB + 8 | PC + 6 then 4 else 0),
               when SDA => (if Tag = PA + 10 then 8 elsif Tag in PB + 7 | PB + 9 | PC + 7 then 4 else 0)),
         when 2 =>
           (case L is
               when SCL => (if Tag in PA + 0 | PA + 11 | PB + 10 | PD + 12 | PH + 2 then 4 else 0),
               when SDA =>
                 (if Tag = PB + 9 then 7
                  elsif Tag in PA + 1 | PA + 12 | PB + 3 | PB + 11 | PC + 12 | PD + 13 | PH + 3 then 4
                  else 0)),
         when 3 =>
           (case L is
               when SCL => (if Tag = PB + 13 then 7 elsif Tag in PA + 8 | PB + 15 | PC + 0 | PD + 14 then 4 else 0),
               when SDA => (if Tag in PB + 4 | PB + 14 | PC + 1 | PC + 9 | PD + 15 then 4 else 0)),
         when 4 => 0);

   function Function_Of (C : Chip; B : Bus_Number; L : Line; Tag : Unsigned_8) return Pin_Function is
     (if C = AT32F435 then AT32_Function (B, L, Tag) else STM32_Function (C, B, L, Tag));

end Adaflight.I2C_Pins;
