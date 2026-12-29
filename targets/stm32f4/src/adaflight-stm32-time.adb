with Ada.Real_Time; use Ada.Real_Time;
with Ada.Unchecked_Conversion;
with Interfaces; use Interfaces;
with System;
with System.Machine_Code;
with Adaflight.STM32.Cycle_Counter;
package body Adaflight.STM32.Time is
   --  The debug exception and monitor control register enables the trace
   --  unit whose cycle counter the data watchpoint block keeps.
   DEMCR : Unsigned_32
     with Import, Volatile, Address => System'To_Address (16#E000_EDFC#);
   DWT_CTRL : Unsigned_32
     with Import, Volatile, Address => System'To_Address (16#E000_1000#);
   DWT_CYCCNT : Unsigned_32
     with Import, Volatile, Address => System'To_Address (16#E000_1004#);
   Trace_Enable         : constant Unsigned_32 := 2 ** 24;
   Cycle_Counter_Enable : constant Unsigned_32 := 1;

   --  Microseconds at a cycle count, to which Micros adds the cycles since,
   --  and the same instant as whole milliseconds and the microseconds past
   --  them. The anchor moves with interrupts off, before the 32-bit count can
   --  wrap past it, and is in use from Init on. Each move changes Generation.
   --  These values are in one record, so a read of several loads one address.
   type Anchor_Point is record
      Us         : Unsigned_32 := 0;
      Cycles     : Unsigned_32 := 0;
      Ms         : Unsigned_32 := 0;
      Sub_Us     : Unsigned_32 range 0 .. 999 := 0;
      Generation : Unsigned_32 := 0;
      Set        : Boolean := False;
   end record;
   Anchor       : Anchor_Point with Volatile;
   Stale_Cycles : constant := 2 ** 31;

   procedure Clock_Sample (Total_Us : out Unsigned_64; Cycles : out Unsigned_32);

   --  The anchor at a count of all microseconds since boot.
   procedure Set_Anchor (Total_Us : Unsigned_64; Cycles : Unsigned_32) is
   begin
      Anchor.Us := Unsigned_32 (Total_Us mod 2 ** 32);
      Anchor.Ms := Unsigned_32 ((Total_Us / 1_000) mod 2 ** 32);
      Anchor.Sub_Us := Unsigned_32 (Total_Us mod 1_000);
      Anchor.Cycles := Cycles;
      Anchor.Generation := Anchor.Generation + 1;
   end Set_Anchor;

   --  The anchor moved up by whole microseconds.
   procedure Advance_Anchor (Whole : Unsigned_32; Cycles : Unsigned_32) is
      Sub : constant Unsigned_32 := Anchor.Sub_Us + Whole;
   begin
      Anchor.Us := Anchor.Us + Whole;
      Anchor.Ms := Anchor.Ms + Sub / 1_000;
      Anchor.Sub_Us := Sub mod 1_000;
      Anchor.Cycles := Cycles;
      Anchor.Generation := Anchor.Generation + 1;
   end Advance_Anchor;

   function Mask_Interrupts return Unsigned_32 is
      Was : Unsigned_32;
   begin
      System.Machine_Code.Asm
        ("mrs %0, primask" & ASCII.LF & ASCII.HT & "cpsid i",
         Outputs => Unsigned_32'Asm_Output ("=r", Was), Volatile => True);
      return Was;
   end Mask_Interrupts;

   procedure Restore_Interrupts (Was : Unsigned_32) is
   begin
      System.Machine_Code.Asm ("msr primask, %0", Inputs => Unsigned_32'Asm_Input ("r", Was), Volatile => True);
   end Restore_Interrupts;

   procedure Init is
      Was : constant Unsigned_32 := Mask_Interrupts;
   begin
      DEMCR := DEMCR or Trace_Enable;
      Cycle_Counter.Unlock;
      DWT_CYCCNT := 0;
      DWT_CTRL := DWT_CTRL or Cycle_Counter_Enable;
      declare
         Total  : Unsigned_64;
         Cycles : Unsigned_32;
      begin
         Clock_Sample (Total, Cycles);
         Set_Anchor (Total, Cycles);
      end;
      Anchor.Set := True;
      Restore_Interrupts (Was);
   end Init;

   --  The runtime clock counts ticks in the 64-bit word of the pinned
   --  toolchain's runtime. Its count does not start at zero, so Ticks
   --  subtracts its value at elaboration.
   pragma Warnings (Off, "representation of ""Time"" values may change between GNAT versions");
   function Word_Of is new Ada.Unchecked_Conversion (Ada.Real_Time.Time, Unsigned_64);
   pragma Warnings (On, "representation of ""Time"" values may change between GNAT versions");
   Boot : constant Unsigned_64 := Word_Of (Clock);
   function Ticks (T : Ada.Real_Time.Time) return Unsigned_64 is (Word_Of (T) - Boot);
   Ticks_Per_Us : constant Unsigned_32 := Unsigned_32 (Microseconds (1) / Time_Span_Unit);

   --  N divided by D below 2 ** 16: a long division in 16-bit digits, each
   --  step one 32-bit hardware divide.
   function Divide (N : Unsigned_64; D : Unsigned_32) return Unsigned_64 is
      Q : Unsigned_64 := 0;
      R : Unsigned_32 := 0;
   begin
      for K in reverse 0 .. 3 loop
         declare
            Digit : constant Unsigned_32 := Unsigned_32 (Shift_Right (N, 16 * K) and 16#FFFF#);
            Part  : constant Unsigned_32 := Shift_Left (R, 16) or Digit;
         begin
            Q := Shift_Left (Q, 16) or Unsigned_64 (Part / D);
            R := Part mod D;
         end;
      end loop;
      return Q;
   end Divide;

   --  Division by a constant as a shift and a multiplication, exact below Limit.
   type Reciprocal is record
      Exact : Boolean;
      Limit : Unsigned_64;
      Shift : Natural;
      Times : Unsigned_64;
      K     : Natural;
   end record;

   function Reciprocal_Of (D : Unsigned_32) return Reciprocal is
      Odd   : Unsigned_32 := D;
      Shift : Natural := 0;
      Bits  : Natural := 0;
   begin
      while Odd mod 2 = 0 loop
         Odd := Odd / 2;
         Shift := Shift + 1;
      end loop;
      while Shift_Left (Unsigned_32 (1), Bits) < Odd loop
         Bits := Bits + 1;
      end loop;
      declare
         L : constant Natural := Natural'Min (52, 63 + Shift - Bits);
         K : constant Natural := L - Shift + Bits;
      begin
         if K < 33 then
            return (Exact => False, Limit => 0, Shift => 0, Times => 0, K => 33);
         end if;
         return (Exact => True, Limit => Shift_Left (Unsigned_64 (1), L), Shift => Shift, K => K,
                 Times => (Shift_Left (Unsigned_64 (1), K) + Unsigned_64 (Odd) - 1) / Unsigned_64 (Odd));
      end;
   end Reciprocal_Of;

   --  Bits K and up of the 128-bit product of X and M, K from 33 to 63.
   function Multiply_High (X, M : Unsigned_64; K : Natural) return Unsigned_64 with Inline_Always is
      X0   : constant Unsigned_64 := X and 16#FFFF_FFFF#;
      X1   : constant Unsigned_64 := Shift_Right (X, 32);
      M0   : constant Unsigned_64 := M and 16#FFFF_FFFF#;
      M1   : constant Unsigned_64 := Shift_Right (M, 32);
      P00  : constant Unsigned_64 := X0 * M0;
      P01  : constant Unsigned_64 := X0 * M1;
      P10  : constant Unsigned_64 := X1 * M0;
      Mid  : constant Unsigned_64 := Shift_Right (P00, 32) + (P01 and 16#FFFF_FFFF#) + (P10 and 16#FFFF_FFFF#);
      Low  : constant Unsigned_64 := (P00 and 16#FFFF_FFFF#) or Shift_Left (Mid, 32);
      High : constant Unsigned_64 := X1 * M1 + Shift_Right (P01, 32) + Shift_Right (P10, 32) + Shift_Right (Mid, 32);
   begin
      return Shift_Left (High, 64 - K) or Shift_Right (Low, K);
   end Multiply_High;

   Per_Us : constant Reciprocal := Reciprocal_Of (Ticks_Per_Us);
   Per_Ms : constant Reciprocal := Reciprocal_Of (Ticks_Per_Us * 1_000);

   function Fast (N : Unsigned_64; R : Reciprocal) return Boolean is (R.Exact and then N < R.Limit);

   function Clock_Millis return Unsigned_32 is
      N : constant Unsigned_64 := Ticks (Clock);
   begin
      if Fast (N, Per_Ms) then
         return Unsigned_32 (Multiply_High (Shift_Right (N, Per_Ms.Shift), Per_Ms.Times, Per_Ms.K) mod 2 ** 32);
      end if;
      return Unsigned_32 (Divide (Divide (N, Ticks_Per_Us), 1_000) mod 2 ** 32);
   end Clock_Millis;

   function Total_Us_Of (N : Unsigned_64) return Unsigned_64 is
     (if Fast (N, Per_Us) then Multiply_High (Shift_Right (N, Per_Us.Shift), Per_Us.Times, Per_Us.K)
      else Divide (N, Ticks_Per_Us));

   --  Slow paths of a microsecond count are not inlined, so that a read of the
   --  cycle counter saves few registers.
   function Clock_Micros return Unsigned_32 is (Unsigned_32 (Total_Us_Of (Ticks (Clock)) mod 2 ** 32)) with No_Inline;

   --  The runtime clock's whole microseconds since boot, and the cycle count
   --  read next less the cycles the clock had counted past that microsecond.
   procedure Clock_Sample (Total_Us : out Unsigned_64; Cycles : out Unsigned_32) is
      N      : constant Unsigned_64 := Ticks (Clock);
      Count  : constant Unsigned_32 := DWT_CYCCNT;
      Past   : Unsigned_32;
   begin
      Total_Us := Total_Us_Of (N);
      Past := Unsigned_32 (N - Total_Us * Unsigned_64 (Ticks_Per_Us));
      Cycles := Count - Past * Cycles_Per_Us / Ticks_Per_Us;
   end Clock_Sample;

   --  The anchor moved up to the last whole microsecond.
   procedure Refresh is
      Was   : constant Unsigned_32 := Mask_Interrupts;
      Whole : constant Unsigned_32 := (DWT_CYCCNT - Anchor.Cycles) / Cycles_Per_Us;
   begin
      Advance_Anchor (Whole, Anchor.Cycles + Whole * Cycles_Per_Us);
      Restore_Interrupts (Was);
   end Refresh;

   function Millis return Unsigned_32 is
      Ms     : Unsigned_32;
      Sub    : Unsigned_32;
      Cycles : Unsigned_32;
      Seen   : Unsigned_32;
   begin
      if not Anchor.Set then
         return Clock_Millis;
      end if;
      loop
         loop
            Seen := Anchor.Generation;
            Ms := Anchor.Ms;
            Sub := Anchor.Sub_Us;
            Cycles := DWT_CYCCNT - Anchor.Cycles;
            exit when Seen = Anchor.Generation;
         end loop;
         exit when Cycles < Stale_Cycles;
         Refresh;
      end loop;
      return Ms + (Sub + Cycles / Cycles_Per_Us) / 1_000;
   end Millis;

   function Refreshed_Micros return Unsigned_32 with No_Inline;
   function Refreshed_Micros return Unsigned_32 is
   begin
      Refresh;
      return Anchor.Us + (DWT_CYCCNT - Anchor.Cycles) / Cycles_Per_Us;
   end Refreshed_Micros;

   function Counter_Micros return Unsigned_32 is
      Us     : Unsigned_32;
      Cycles : Unsigned_32;
   begin
      loop
         Us := Anchor.Us;
         Cycles := DWT_CYCCNT - Anchor.Cycles;
         exit when Us = Anchor.Us;
      end loop;
      return (if Cycles < Stale_Cycles then Us + Cycles / Cycles_Per_Us else Refreshed_Micros);
   end Counter_Micros;

   function Micros return Unsigned_32 is (if Anchor.Set then Counter_Micros else Clock_Micros);

   procedure Resync is
      Was    : Unsigned_32;
      Total  : Unsigned_64;
      Cycles : Unsigned_32;
   begin
      if not Anchor.Set then
         return;
      end if;
      Was := Mask_Interrupts;
      Clock_Sample (Total, Cycles);
      declare
         --  A sample within a microsecond of the anchor can fall a few
         --  cycles before it, which counts as none.
         Elapsed : constant Unsigned_32 := Cycles - Anchor.Cycles;
         Whole   : constant Unsigned_32 := (if Elapsed < Stale_Cycles then Elapsed / Cycles_Per_Us else 0);
         Counted : constant Unsigned_32 := Anchor.Us + Whole;
      begin
         --  The count never steps back: the later of the two.
         if Unsigned_32 (Total mod 2 ** 32) - Counted < 2 ** 31 then
            Set_Anchor (Total, Cycles);
         else
            Advance_Anchor (Whole, Anchor.Cycles + Whole * Cycles_Per_Us);
         end if;
      end;
      Restore_Interrupts (Was);
   end Resync;

   function Cycle_Count return Unsigned_32 is (DWT_CYCCNT);

   procedure Delay_Ms (Ms : Natural) is
   begin
      delay until Clock + Milliseconds (Ms);
      Resync;
   end Delay_Ms;

   procedure Delay_Us (Us : Natural) is
      Start  : constant Unsigned_32 := DWT_CYCCNT;
      Cycles : constant Unsigned_32 := Unsigned_32 (Us) * Cycles_Per_Us;
   begin
      while DWT_CYCCNT - Start < Cycles loop
         null;
      end loop;
   end Delay_Us;
end Adaflight.STM32.Time;
