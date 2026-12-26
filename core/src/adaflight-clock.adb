package body Adaflight.Clock with SPARK_Mode is

   --  A counter's wrapping difference in the signed range. The compiler turns
   --  this form into one subtraction, also when it inlines the function.
   function Elapsed (Later : Interfaces.Unsigned_32; Earlier : Interfaces.Unsigned_32) return Interfaces.Integer_32 is
      use type Interfaces.Unsigned_32;
      D : constant Interfaces.Unsigned_32 := Later - Earlier;
   begin
      pragma Assert
        (Interfaces.Integer_64 (D) =
           (if Later >= Earlier then Difference (Later, Earlier) else Difference (Later, Earlier) + 2 ** 32));
      return (if D < 2 ** 31 then Interfaces.Integer_32 (D)
              else Interfaces.Integer_32 (Interfaces.Integer_64 (D) - 2 ** 32));
   end Elapsed;

end Adaflight.Clock;
