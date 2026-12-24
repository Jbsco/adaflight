--  Values held to a bound. Within the bound a value passes unchanged, and
--  beyond it takes the bound of its sign.

package Adaflight.Maths.Saturation with SPARK_Mode, Pure is

   function Clamped (X : Float; Bound : Float) return Float is
     (if abs X <= Bound then X elsif X > 0.0 then Bound else -Bound)
   with Inline_Always, Pre => Bound >= 0.0;

   --  The condition itself, which the compiler lays out as the usual case. No
   --  proof reads its result: both arms after it are the same.
   function Likely (Condition : Boolean) return Boolean
   with Import, Convention => Intrinsic, External_Name => "__builtin_likely", Global => null;

   function Saturate_Within (X : Float; Bound : Float) return Float is
     (if Likely (abs X <= Bound) then Clamped (X, Bound) else Clamped (X, Bound))
   with Inline_Always,
        Pre  => Bound >= 0.0,
        Post => (if X < -Bound then Saturate_Within'Result = -Bound
                 elsif X > Bound then Saturate_Within'Result = Bound
                 else Saturate_Within'Result = X);

   function Saturate (X : Float) return Signal is (Saturate_Within (X, Signal_Bound))
   with Inline_Always;

   --  Several values held to one bound. No magnitude exceeds the sum of all, so
   --  one comparison of that sum passes them together.
   subtype Wide is Float range -2.0 ** 100 .. 2.0 ** 100;
   subtype Wide_Bound is Float range 0.0 .. 2.0 ** 100;

   procedure Saturate_Each (A, B : in out Wide; Bound : Wide_Bound)
   with Inline_Always,
        Post => A = Clamped (A'Old, Bound) and then B = Clamped (B'Old, Bound);
   procedure Saturate_Each (A, B, C : in out Wide; Bound : Wide_Bound)
   with Inline_Always,
        Post => A = Clamped (A'Old, Bound) and then B = Clamped (B'Old, Bound)
                and then C = Clamped (C'Old, Bound);

end Adaflight.Maths.Saturation;
