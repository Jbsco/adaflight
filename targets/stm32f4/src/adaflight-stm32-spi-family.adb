package body Adaflight.STM32.SPI.Family is
   --  AF5, and AF6 for SPI3.
   function Function_Of (B : Bus; P : Pin) return Adaflight.STM32.GPIO.Alternate_Function is
      pragma Unreferenced (P);
   begin
      return (if B = SPI3 then 6 else 5);
   end Function_Of;

   --  SPI2 and SPI3 on the bus clock half of SPI1's.
   function Half_Clock (B : Bus) return Boolean is (B in SPI2 | SPI3);

   function Max_Hz return Interfaces.Unsigned_32 is (Interfaces.Unsigned_32'Last);
end Adaflight.STM32.SPI.Family;
