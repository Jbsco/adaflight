--  Opens the software lock on a Cortex-M7's cycle counter, before a first
--  write to it. Does nothing on a Cortex-M4.
package Adaflight.STM32.Cycle_Counter is
   procedure Unlock;
end Adaflight.STM32.Cycle_Counter;
