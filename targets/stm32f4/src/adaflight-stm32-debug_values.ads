--  The debug values the board records and shows: one state every recorder
--  writes and every reader takes, and the gyro configuration's debug axis
--  the recorders follow.
with Adaflight.Axes;
with Adaflight.Debug;
with Adaflight.Debug_Build;
package Adaflight.STM32.Debug_Values is
   State : Adaflight.Debug.State;
   Axis  : Adaflight.Axes.Axis := Adaflight.Axes.Roll;
   --  Whether a debug mode is selected: without one, no recorder keeps a value.
   function Recording return Boolean is (Adaflight.Debug_Build.Values and then State.Selected /= 0)
     with Inline_Always;
end Adaflight.STM32.Debug_Values;
