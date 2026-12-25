with Interfaces; use Interfaces;
with System.Storage_Elements;
package body Adaflight.STM32.NVIC is

   --  The run-time library's own mapping: its last interrupt priority is the controller's 1, in the upper four bits.
   Lowest : constant Unsigned_8 :=
     16 * Unsigned_8 (System.Interrupt_Priority'Last - System.Interrupt_Priority'First + 1);

   procedure Enable (Vector : Ada.Interrupts.Interrupt_ID) is
      use System.Storage_Elements;
      Number     : constant Integer_Address := Integer_Address (Vector);
      Priority   : Unsigned_8 with Volatile, Import, Address => To_Address (16#E000_E400# + Number);
      Set_Enable : Unsigned_32 with Volatile, Import, Address => To_Address (16#E000_E100# + 4 * (Number / 32));
   begin
      Priority := Lowest;
      Set_Enable := Shift_Left (1, Natural (Vector) mod 32);
   end Enable;

end Adaflight.STM32.NVIC;
