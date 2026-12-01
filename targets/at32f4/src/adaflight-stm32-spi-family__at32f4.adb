package body Adaflight.STM32.SPI.Family is
   --  AF5, and AF6 for SPI3 and SPI4, but AF4 for SPI1 on PE13 to PE15, AF6
   --  for SPI2 on PD1, PD3 and PD4, AF7 for SPI2 on PC1 and SPI3 on PB0, PB2
   --  and PB12, and AF5 for SPI4 on PA1 and PD0.
   function Function_Of (B : Bus; P : Pin) return Adaflight.STM32.GPIO.Alternate_Function is
     (case B is
         when SPI1 => (if P.Port = Port_E then 4 else 5),
         when SPI2 =>
           (if P = (Port_C, 1) then 7 elsif P.Port = Port_D then 6 else 5),
         when SPI3 =>
           (if P = (Port_B, 0) or else P = (Port_B, 2) or else P = (Port_B, 12) then 7 else 6),
         when SPI4 => (if P = (Port_A, 1) or else P = (Port_D, 0) then 5 else 6),
         when SPI5 | SPI6 => 5);

   --  Every bus on the same 144 MHz clock.
   function Half_Clock (B : Bus) return Boolean is
      pragma Unreferenced (B);
   begin
      return False;
   end Half_Clock;

   function Max_Hz return Interfaces.Unsigned_32 is (36_000_000);
end Adaflight.STM32.SPI.Family;
