package body Adaflight.Maths.Saturation with SPARK_Mode is

   --  The condition is negated so that a NaN fails it and is clamped too.
   procedure Fit (A, B : in out Wide; Bound : Wide_Bound)
   with Inline_Always,
        Post => A = Clamped (A'Old, Bound) and then B = Clamped (B'Old, Bound);
   procedure Fit (A, B, C : in out Wide; Bound : Wide_Bound)
   with Inline_Always,
        Post => A = Clamped (A'Old, Bound) and then B = Clamped (B'Old, Bound)
                and then C = Clamped (C'Old, Bound);

   ---------
   -- Fit --
   ---------

   procedure Fit (A, B : in out Wide; Bound : Wide_Bound) is
   begin
      if not (abs A + abs B <= Bound) then
         A := Clamped (A, Bound);
         B := Clamped (B, Bound);
      end if;
   end Fit;

   procedure Fit (A, B, C : in out Wide; Bound : Wide_Bound) is
   begin
      if not (abs A + abs B + abs C <= Bound) then
         A := Clamped (A, Bound);
         B := Clamped (B, Bound);
         C := Clamped (C, Bound);
      end if;
   end Fit;

   -------------------
   -- Saturate_Each --
   -------------------

   procedure Saturate_Each (A, B : in out Wide; Bound : Wide_Bound) is
   begin
      if Likely (abs A + abs B <= Bound) then
         Fit (A, B, Bound);
      else
         Fit (A, B, Bound);
      end if;
   end Saturate_Each;

   procedure Saturate_Each (A, B, C : in out Wide; Bound : Wide_Bound) is
   begin
      if Likely (abs A + abs B + abs C <= Bound) then
         Fit (A, B, C, Bound);
      else
         Fit (A, B, C, Bound);
      end if;
   end Saturate_Each;

end Adaflight.Maths.Saturation;
