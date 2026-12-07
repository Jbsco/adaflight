--  A value held to the Signal bound with one comparison in the common case:
--  within the bound it passes unchanged, and beyond it takes the bound of
--  its sign.

package Adaflight.Maths.Saturation with SPARK_Mode, Pure is

   function Saturate (X : Float) return Signal is
     (if abs X <= Signal_Bound then X elsif X > 0.0 then Signal_Bound else -Signal_Bound)
   with Inline_Always;

end Adaflight.Maths.Saturation;
