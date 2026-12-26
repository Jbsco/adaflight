--  The interrupt controller, for interrupts whose vectors enter the image itself.
with Ada.Interrupts;
package Adaflight.STM32.NVIC is

   --  An interrupt enabled at the lowest interrupt priority, which a task masks with a protected object at
   --  System.Interrupt_Priority'First.
   procedure Enable (Vector : Ada.Interrupts.Interrupt_ID);

end Adaflight.STM32.NVIC;
