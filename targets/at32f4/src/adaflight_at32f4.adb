--  The AT32F435 image: the flight software of the F4 crate on an AT32F435
--  board, started and run pass by pass.
with Adaflight.STM32.CCM_Clear; pragma Unreferenced (Adaflight.STM32.CCM_Clear);
with Adaflight.STM32.Data_Pack; pragma Unreferenced (Adaflight.STM32.Data_Pack);
with Adaflight.STM32.Flight;

procedure Adaflight_At32f4 is
begin
   Adaflight.STM32.Flight.Init;
   loop
      Adaflight.STM32.Flight.Pass;
   end loop;
end Adaflight_At32f4;
