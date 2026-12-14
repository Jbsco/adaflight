--  A value held to a bound with one comparison in the common case: within
--  the bound it passes unchanged, and beyond it takes the bound of its sign.

package Adaflight.Maths.Saturation with SPARK_Mode, Pure is

   function Saturate_Within (X : Float; Bound : Float) return Float is
     (if abs X <= Bound then X elsif X > 0.0 then Bound else -Bound)
   with Inline_Always,
        Pre  => Bound >= 0.0,
        Post => (if X < -Bound then Saturate_Within'Result = -Bound
                 elsif X > Bound then Saturate_Within'Result = Bound
                 else Saturate_Within'Result = X);

   function Saturate (X : Float) return Signal is (Saturate_Within (X, Signal_Bound))
   with Inline_Always;

end Adaflight.Maths.Saturation;
