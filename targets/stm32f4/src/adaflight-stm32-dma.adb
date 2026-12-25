with Ada.Interrupts.Names;
with System;
with System.Storage_Elements;
with Adaflight.STM32.NVIC;
package body Adaflight.STM32.DMA is
   use Adaflight.STM32.Timers;
   package Names renames Ada.Interrupts.Names;

   PL      : constant array (Level) of Unsigned_32 := (0, 2 ** 16, 2 * 2 ** 16, 3 * 2 ** 16);
   PSIZE   : constant array (Data_Size) of Unsigned_32 := (0, 2 ** 11, 2 ** 12);
   MSIZE   : constant array (Data_Size) of Unsigned_32 := (0, 2 ** 13, 2 ** 14);
   TCIE    : constant Unsigned_32 := 2 ** 4;
   CIRC    : constant Unsigned_32 := 2 ** 8;
   DIR     : constant Unsigned_32 := 2#11# * 2 ** 6;
   FTH_Full : constant Unsigned_32 := 2#11#;
   Shifts  : constant array (0 .. 3) of Natural := (0, 6, 16, 22);

   Vectors : constant array (1 .. 2, 0 .. 7) of Ada.Interrupts.Interrupt_ID :=
     ((Names.DMA1_Stream0_Interrupt, Names.DMA1_Stream1_Interrupt, Names.DMA1_Stream2_Interrupt,
       Names.DMA1_Stream3_Interrupt, Names.DMA1_Stream4_Interrupt, Names.DMA1_Stream5_Interrupt,
       Names.DMA1_Stream6_Interrupt, Names.DMA1_Stream7_Interrupt),
      (Names.DMA2_Stream0_Interrupt, Names.DMA2_Stream1_Interrupt, Names.DMA2_Stream2_Interrupt,
       Names.DMA2_Stream3_Interrupt, Names.DMA2_Stream4_Interrupt, Names.DMA2_Stream5_Interrupt,
       Names.DMA2_Stream6_Interrupt, Names.DMA2_Stream7_Interrupt));

   procedure Enable (S : Stream) renames Timers.Enable_DMA;

   procedure Clear_Flags (S : Stream) renames Timers.Clear_Flags;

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

   function Transfer_Of (S : Stream; Form : Setup; Count : Natural; Peripheral : Unsigned_32) return Transfer is
     (Control    => Request_Bits (S) or PL (Form.Priority) or MSIZE (Form.Memory_Size) or PSIZE (Form.Peripheral_Size)
        or (if Form.Memory_Increment then MINC else 0) or (if Form.Circular then CIRC else 0)
        or (if Form.Toward = To_Peripheral then DIR_M2P else 0) or (if Form.Complete_IRQ then TCIE else 0),
      FIFO       => (if Form.FIFO then DMDIS or (if Form.FIFO_Full then FTH_Full else 0) else 0),
      Count      => Unsigned_32 (Count),
      Peripheral => Peripheral);

   procedure Load (R : in out Stream_Registers; T : Transfer; Memory : Unsigned_32) with Inline;
   procedure Load (R : in out Stream_Registers; T : Transfer; Memory : Unsigned_32) is
   begin
      R.CR := T.Control;
      R.FCR := T.FIFO;
      R.NDTR := T.Count;
      R.PAR := T.Peripheral;
      R.M0AR := Memory;
   end Load;

   procedure Configure (S : Stream; Form : Setup; Count : Natural; Peripheral : Unsigned_32; Memory : Unsigned_32)
   is
      R : Stream_Registers with Import, Address => Stream_Address (S);
   begin
      Load (R, Transfer_Of (S, Form, Count, Peripheral), Memory);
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

   function Handle_Of (S : Stream) return Handle is
     (Registers => Stream_Address (S), Clear => Flag_Clear_Address (S), Flags => Flag_Clear_Value (S),
      Complete  => Shift_Left (16#20#, Shifts (S.Stream mod 4)));

   --  The status register of a handle's flags is two words below the one
   --  that clears them.
   function Status (H : Handle) return Unsigned_32 with Inline;
   function Status (H : Handle) return Unsigned_32 is
      R : Unsigned_32 with Volatile, Import, Address => System.Storage_Elements."-" (H.Clear, 8);
   begin
      return R;
   end Status;

   function Transfer_Complete (H : Handle) return Boolean is ((Status (H) and H.Complete) /= 0);

   --  The transfer error flag is two bits below the transfer complete flag.
   procedure Take_Flags (H : Handle; Failed : out Boolean) is
      Clear : Unsigned_32 with Volatile, Import, Address => H.Clear;
   begin
      Failed := (Status (H) and Shift_Right (H.Complete, 2)) /= 0;
      Clear := H.Flags;
   end Take_Flags;

   procedure Halt (H : Handle) is
      R : Stream_Registers with Import, Address => H.Registers;
   begin
      R.CR := R.CR and not EN;
   end Halt;

   procedure Stop (H : Handle; Spins : Positive; Stopped : out Boolean) is
      R : Stream_Registers with Import, Address => H.Registers;
   begin
      Halt (H);
      Stopped := False;
      for Spin in 1 .. Spins loop
         if (R.CR and EN) = 0 then
            Stopped := True;
            exit;
         end if;
      end loop;
   end Stop;

   procedure Load (H : Handle; T : Transfer; Memory : Unsigned_32) is
      R : Stream_Registers with Import, Address => H.Registers;
   begin
      Load (R, T, Memory);
   end Load;

   procedure Start (H : Handle; T : Transfer) is
      R : Stream_Registers with Import, Address => H.Registers;
   begin
      R.CR := T.Control or EN;
   end Start;

   procedure Restart (H : Handle; Count : Natural; Spins : Positive) is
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

   procedure Set_Toward (S : Stream; Toward : Direction; Complete_IRQ : Boolean) is
      R : Stream_Registers with Import, Address => Stream_Address (S);
   begin
      R.CR := (R.CR and not (DIR or TCIE)) or (if Toward = To_Peripheral then DIR_M2P else 0)
        or (if Complete_IRQ then TCIE else 0);
   end Set_Toward;

   procedure Enable_Interrupt (S : Stream) is
   begin
      NVIC.Enable (Vectors (S.Controller, S.Stream));
   end Enable_Interrupt;

end Adaflight.STM32.DMA;
