with Ada.Interrupts.Names;
with System;
package body Adaflight.STM32.DMA is
   use Adaflight.STM32.Timers;
   package Names renames Ada.Interrupts.Names;

   PL      : constant array (Level) of Unsigned_32 := (0, 2 ** 16, 2 * 2 ** 16, 3 * 2 ** 16);
   PSIZE   : constant array (Data_Size) of Unsigned_32 := (0, 2 ** 11, 2 ** 12);
   MSIZE   : constant array (Data_Size) of Unsigned_32 := (0, 2 ** 13, 2 ** 14);
   TCIE    : constant Unsigned_32 := 2 ** 4;
   CIRC    : constant Unsigned_32 := 2 ** 8;
   DIR     : constant Unsigned_32 := 2#11# * 2 ** 6;
   Shifts  : constant array (0 .. 3) of Natural := (0, 6, 16, 22);

   Slots : constant array (Slot_Index) of Stream :=
     ((1, 0, 0), (1, 1, 0), (1, 2, 0), (1, 3, 0), (1, 4, 0), (1, 5, 0), (1, 6, 0), (1, 7, 0),
      (2, 1, 0), (2, 2, 0), (2, 3, 0), (2, 4, 0), (2, 6, 0), (2, 7, 0));
   Vectors : constant array (Slot_Index) of Ada.Interrupts.Interrupt_ID :=
     (Names.DMA1_Stream0_Interrupt, Names.DMA1_Stream1_Interrupt, Names.DMA1_Stream2_Interrupt,
      Names.DMA1_Stream3_Interrupt, Names.DMA1_Stream4_Interrupt, Names.DMA1_Stream5_Interrupt,
      Names.DMA1_Stream6_Interrupt, Names.DMA1_Stream7_Interrupt, Names.DMA2_Stream1_Interrupt,
      Names.DMA2_Stream2_Interrupt, Names.DMA2_Stream3_Interrupt, Names.DMA2_Stream4_Interrupt,
      Names.DMA2_Stream6_Interrupt, Names.DMA2_Stream7_Interrupt);

   procedure Enable (S : Stream) renames Timers.Enable_DMA;

   procedure Clear_Flags (S : Stream) renames Timers.Clear_Flags;

   procedure Stop (S : Stream; Spins : Positive; Stopped : out Boolean) is
      R : Stream_Registers with Import, Address => Stream_Address (S);
   begin
      Halt (S);
      Stopped := False;
      for Spin in 1 .. Spins loop
         if (R.CR and EN) = 0 then
            Stopped := True;
            exit;
         end if;
      end loop;
   end Stop;

   procedure Stop (S : Stream; Spins : Positive) is
   begin
      Halt (S);
      Wait_Stopped (S, Spins);
   end Stop;

   procedure Halt (S : Stream) is
      R : Stream_Registers with Import, Address => Stream_Address (S);
   begin
      R.CR := R.CR and not EN;
   end Halt;

   procedure Wait_Stopped (S : Stream; Spins : Positive) is
      R : Stream_Registers with Import, Address => Stream_Address (S);
   begin
      for Spin in 1 .. Spins loop
         exit when (R.CR and EN) = 0;
      end loop;
   end Wait_Stopped;

   procedure Reset (S : Stream) is
      R : Stream_Registers with Import, Address => Stream_Address (S);
   begin
      R.CR := 0;
      R.NDTR := 0;
      R.PAR := 0;
      R.M0AR := 0;
      R.M1AR := 0;
      R.FCR := 16#21#;
   end Reset;

   procedure Configure (S : Stream; Form : Setup; Count : Natural; Peripheral : Unsigned_32; Memory : Unsigned_32)
   is
      R : Stream_Registers with Import, Address => Stream_Address (S);
   begin
      R.CR := Request_Bits (S) or PL (Form.Priority) or MSIZE (Form.Memory_Size) or PSIZE (Form.Peripheral_Size)
        or (if Form.Memory_Increment then MINC else 0) or (if Form.Circular then CIRC else 0)
        or (if Form.Toward = To_Peripheral then DIR_M2P else 0) or (if Form.Complete_IRQ then TCIE else 0);
      R.FCR := (if Form.FIFO then DMDIS else 0);
      R.NDTR := Unsigned_32 (Count);
      R.PAR := Peripheral;
      R.M0AR := Memory;
   end Configure;

   procedure Start (S : Stream) is
      R : Stream_Registers with Import, Address => Stream_Address (S);
   begin
      R.CR := R.CR or EN;
   end Start;

   procedure Set_Count (S : Stream; Count : Natural) is
      R : Stream_Registers with Import, Address => Stream_Address (S);
   begin
      R.NDTR := Unsigned_32 (Count);
   end Set_Count;

   function Handle_Of (S : Stream) return Restart_Handle is
     (Registers => Stream_Address (S), Clear => Flag_Clear_Address (S), Flags => Flag_Clear_Value (S));

   procedure Restart (H : Restart_Handle; Count : Natural; Spins : Positive) is
      R       : Stream_Registers with Import, Address => H.Registers;
      Clear   : Unsigned_32 with Volatile, Import, Address => H.Clear;
      Stopped : constant Unsigned_32 := R.CR and not EN;
   begin
      if R.CR /= Stopped then
         R.CR := Stopped;
         for Spin in 1 .. Spins loop
            exit when (R.CR and EN) = 0;
         end loop;
      end if;
      Clear := H.Flags;
      R.NDTR := Unsigned_32 (Count);
      R.CR := Stopped or EN;
   end Restart;

   function Running (S : Stream) return Boolean is
      R : Stream_Registers with Import, Address => Stream_Address (S);
   begin
      return (R.CR and EN) /= 0;
   end Running;

   function Remaining (S : Stream) return Natural is
      R : Stream_Registers with Import, Address => Stream_Address (S);
   begin
      return Natural (R.NDTR and 16#FFFF#);
   end Remaining;

   --  The stream's flags shifted to bit 0, from LISR for streams 0 to 3 and
   --  HISR for streams 4 to 7.
   function Status (S : Stream) return Unsigned_32 is
      R : Unsigned_32 with Volatile, Import,
        Address => System'To_Address (DMA_Base (S.Controller) + (if S.Stream < 4 then 16#00# else 16#04#));
   begin
      return Shift_Right (R, Shifts (S.Stream mod 4));
   end Status;

   function Transfer_Complete (S : Stream) return Boolean is ((Status (S) and 16#20#) /= 0);

   function Transfer_Error (S : Stream) return Boolean is ((Status (S) and 2#1000#) /= 0);

   procedure Set_Toward (S : Stream; Toward : Direction; Complete_IRQ : Boolean) is
      R : Stream_Registers with Import, Address => Stream_Address (S);
   begin
      R.CR := (R.CR and not (DIR or TCIE)) or (if Toward = To_Peripheral then DIR_M2P else 0)
        or (if Complete_IRQ then TCIE else 0);
   end Set_Toward;

   function Slot_Stream (K : Slot_Index) return Stream is (Slots (K));

   function Slot_Vector (K : Slot_Index) return Ada.Interrupts.Interrupt_ID is (Vectors (K));

end Adaflight.STM32.DMA;
