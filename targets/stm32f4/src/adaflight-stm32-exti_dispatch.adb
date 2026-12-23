with Ada.Interrupts.Names;
with System;
with Adaflight.EXTI_Lines;
with Adaflight.STM32.EXTI;
package body Adaflight.STM32.EXTI_Dispatch is
   package Lines renames Adaflight.EXTI_Lines;
   use type Lines.Line_Mask;

   Callbacks    : array (Pin_Number) of Callback := (others => null) with Atomic_Components;
   Direct_Lines : Lines.Line_Mask := 0 with Atomic;

   procedure Register (Line : Pin_Number; C : Callback; Direct : Boolean := False) is
      Bit : constant Lines.Line_Mask := Lines.Bit (Lines.Line (Line));
   begin
      Direct_Lines := Direct_Lines and not Bit;
      Callbacks (Line) := C;
      if Direct then
         Direct_Lines := Direct_Lines or Bit;
      end if;
   end Register;

   procedure Call (Active : Lines.Line_Mask) is
      Pending : Lines.Line_Mask := Active;
      Taken   : Lines.Line;
   begin
      while Pending /= 0 loop
         Lines.Take_Highest (Pending, Taken);
         if Callbacks (Pin_Number (Taken)) /= null then
            Callbacks (Pin_Number (Taken)).all;
         end if;
      end loop;
   end Call;

   procedure Dispatch (V : Lines.Vector) is
      Active : Lines.Line_Mask;
   begin
      EXTI.Take_Pending (Lines.Lines_Of (V), Active);
      Call (Active);
   end Dispatch;

   --  The run-time library's interrupt entry. It finds its handler by the
   --  exception number.
   procedure Library_Entry with Import, Convention => Asm, External_Name => "__gnat_irq_trap";

   --  The entry of all seven vectors in the vector table. It runs the pending
   --  lines where all of them are direct.
   procedure Line_Trap with Export, Convention => Asm, External_Name => "adaflight_exti_trap";
   procedure Line_Trap is
      Pending : constant Lines.Line_Mask := EXTI.Pending;
   begin
      if (Pending and not Direct_Lines) = 0 then
         EXTI.Clear (Pending);
         Call (Pending);
      else
         Library_Entry;
      end if;
   end Line_Trap;

   protected Handlers with Interrupt_Priority => System.Interrupt_Priority'First is
   private
      procedure Line_0 with Attach_Handler => Ada.Interrupts.Names.EXTI0_Interrupt;
      procedure Line_1 with Attach_Handler => Ada.Interrupts.Names.EXTI1_Interrupt;
      procedure Line_2 with Attach_Handler => Ada.Interrupts.Names.EXTI2_Interrupt;
      procedure Line_3 with Attach_Handler => Ada.Interrupts.Names.EXTI3_Interrupt;
      procedure Line_4 with Attach_Handler => Ada.Interrupts.Names.EXTI4_Interrupt;
      procedure Lines_9_5 with Attach_Handler => Ada.Interrupts.Names.EXTI9_5_Interrupt;
      procedure Lines_15_10 with Attach_Handler => Ada.Interrupts.Names.EXTI15_10_Interrupt;
   end Handlers;

   protected body Handlers is
      procedure Line_0 is
      begin
         Dispatch (Lines.EXTI0);
      end Line_0;

      procedure Line_1 is
      begin
         Dispatch (Lines.EXTI1);
      end Line_1;

      procedure Line_2 is
      begin
         Dispatch (Lines.EXTI2);
      end Line_2;

      procedure Line_3 is
      begin
         Dispatch (Lines.EXTI3);
      end Line_3;

      procedure Line_4 is
      begin
         Dispatch (Lines.EXTI4);
      end Line_4;

      procedure Lines_9_5 is
      begin
         Dispatch (Lines.EXTI9_5);
      end Lines_9_5;

      procedure Lines_15_10 is
      begin
         Dispatch (Lines.EXTI15_10);
      end Lines_15_10;
   end Handlers;
end Adaflight.STM32.EXTI_Dispatch;
