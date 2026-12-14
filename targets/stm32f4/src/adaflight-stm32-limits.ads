--  Range limits for values the board hands to the core.
package Adaflight.STM32.Limits is
   --  A value brought into a range by two comparisons. A NaN gives the high
   --  bound, as Float'Max (Low, Float'Min (High, X)) does.
   function Within (X, Low, High : Float) return Float is
     (if X <= High then (if X >= Low then X else Low) else High)
     with Inline_Always;
end Adaflight.STM32.Limits;
