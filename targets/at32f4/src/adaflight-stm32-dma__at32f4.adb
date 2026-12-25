with Ada.Interrupts.Names;
with System;
with System.Storage_Elements;
with Adaflight.STM32.Memory;
with Adaflight.STM32.NVIC;
package body Adaflight.STM32.DMA is
   package Names renames Ada.Interrupts.Names;

   type Channel_Registers is record
      CTRL  : Unsigned_32;
      DTCNT : Unsigned_32;
      PADDR : Unsigned_32;
      MADDR : Unsigned_32;
   end record
     with Volatile;
   for Channel_Registers use record
      CTRL  at 16#0# range 0 .. 31;
      DTCNT at 16#4# range 0 .. 31;
      PADDR at 16#8# range 0 .. 31;
      MADDR at 16#C# range 0 .. 31;
   end record;

   CHEN   : constant Unsigned_32 := 2 ** 0;
   FDTIEN : constant Unsigned_32 := 2 ** 1;
   DTD    : constant Unsigned_32 := 2 ** 4;
   LM     : constant Unsigned_32 := 2 ** 5;
   MINCM  : constant Unsigned_32 := 2 ** 7;
   PWIDTH : constant array (Data_Size) of Unsigned_32 := (0, 2 ** 8, 2 ** 9);
   MWIDTH : constant array (Data_Size) of Unsigned_32 := (0, 2 ** 10, 2 ** 11);
   CHPL   : constant array (Level) of Unsigned_32 := (0, 2 ** 12, 2 * 2 ** 12, 3 * 2 ** 12);
   TBLSEL : constant Unsigned_32 := 2 ** 0;

   Clock_Bits : constant array (1 .. 2) of Natural := (22, 24);

   Vectors : constant array (1 .. 2, 1 .. 7) of Ada.Interrupts.Interrupt_ID :=
     ((Names.DMA1_Channel1_Interrupt, Names.DMA1_Channel2_Interrupt, Names.DMA1_Channel3_Interrupt,
       Names.DMA1_Channel4_Interrupt, Names.DMA1_Channel5_Interrupt, Names.DMA1_Channel6_Interrupt,
       Names.DMA1_Channel7_Interrupt),
      (Names.DMA2_Channel1_Interrupt, Names.DMA2_Channel2_Interrupt, Names.DMA2_Channel3_Interrupt,
       Names.DMA2_Channel4_Interrupt, Names.DMA2_Channel5_Interrupt, Names.DMA2_Channel6_Interrupt,
       Names.DMA2_Channel7_Interrupt));

   function Base (S : Stream) return Unsigned_32 is
     (if S.Controller = 1 then Adaflight.STM32.Memory.DMA1_Base else Adaflight.STM32.Memory.DMA2_Base);

   function Channel_Address (S : Stream) return System.Address is
     (System'To_Address (Base (S) + 16#08# + 16#14# * Unsigned_32 (S.Stream - 1)));

   function Shift (S : Stream) return Natural is (4 * (S.Stream - 1));

   procedure Enable (S : Stream) is
      CRM_AHBEN1 : Unsigned_32 with Volatile, Import,
        Address => System'To_Address (Adaflight.STM32.Memory.RCC_DMA_Enable);
      MUXSEL     : Unsigned_32 with Volatile, Import, Address => System'To_Address (Base (S) + 16#100#);
      MUXCTRL    : Unsigned_32 with Volatile, Import,
        Address => System'To_Address (Base (S) + 16#104# + 4 * Unsigned_32 (S.Stream - 1));
   begin
      CRM_AHBEN1 := CRM_AHBEN1 or Shift_Left (1, Clock_Bits (S.Controller));
      MUXSEL := MUXSEL or TBLSEL;
      MUXCTRL := (MUXCTRL and not 16#7F#) or (Unsigned_32 (S.Channel) and 16#7F#);
   end Enable;

   function Clear_Address (S : Stream) return System.Address is (System'To_Address (Base (S) + 16#04#));

   function Clear_Value (S : Stream) return Unsigned_32 is (Shift_Left (16#F#, Shift (S)));

   procedure Clear_Flags (S : Stream) is
      CLR : Unsigned_32 with Volatile, Import, Address => Clear_Address (S);
   begin
      CLR := Clear_Value (S);
   end Clear_Flags;

   procedure Stop (S : Stream; Spins : Positive) is
   begin
      Halt (S);
      Wait_Stopped (S, Spins);
   end Stop;

   procedure Halt (S : Stream) is
      R : Channel_Registers with Import, Address => Channel_Address (S);
   begin
      R.CTRL := R.CTRL and not CHEN;
   end Halt;

   procedure Wait_Stopped (S : Stream; Spins : Positive) is
      R : Channel_Registers with Import, Address => Channel_Address (S);
   begin
      for Spin in 1 .. Spins loop
         exit when (R.CTRL and CHEN) = 0;
      end loop;
   end Wait_Stopped;

   procedure Reset (S : Stream) is
      R : Channel_Registers with Import, Address => Channel_Address (S);
   begin
      R.CTRL := 0;
      R.DTCNT := 0;
      R.PADDR := 0;
      R.MADDR := 0;
   end Reset;

   --  These channels have no FIFO setting. With a FIFO selected, memory is
   --  written at the peripheral's size.
   function Transfer_Of (S : Stream; Form : Setup; Count : Natural; Peripheral : Unsigned_32) return Transfer is
      pragma Unreferenced (S);
      Size : constant Data_Size := (if Form.FIFO then Form.Peripheral_Size else Form.Memory_Size);
   begin
      return
        (Control    => CHPL (Form.Priority) or MWIDTH (Size) or PWIDTH (Form.Peripheral_Size)
           or (if Form.Memory_Increment then MINCM else 0) or (if Form.Circular then LM else 0)
           or (if Form.Toward = To_Peripheral then DTD else 0) or (if Form.Complete_IRQ then FDTIEN else 0),
         FIFO       => 0,
         Count      => Unsigned_32 (Count),
         Peripheral => Peripheral);
   end Transfer_Of;

   procedure Load (R : in out Channel_Registers; T : Transfer; Memory : Unsigned_32) with Inline;
   procedure Load (R : in out Channel_Registers; T : Transfer; Memory : Unsigned_32) is
   begin
      R.CTRL := T.Control;
      R.DTCNT := T.Count;
      R.PADDR := T.Peripheral;
      R.MADDR := Memory;
   end Load;

   procedure Configure (S : Stream; Form : Setup; Count : Natural; Peripheral : Unsigned_32; Memory : Unsigned_32)
   is
      R : Channel_Registers with Import, Address => Channel_Address (S);
   begin
      Load (R, Transfer_Of (S, Form, Count, Peripheral), Memory);
   end Configure;

   procedure Start (S : Stream) is
      R : Channel_Registers with Import, Address => Channel_Address (S);
   begin
      R.CTRL := R.CTRL or CHEN;
   end Start;

   procedure Set_Count (S : Stream; Count : Natural) is
      R : Channel_Registers with Import, Address => Channel_Address (S);
   begin
      R.DTCNT := Unsigned_32 (Count);
   end Set_Count;

   function Handle_Of (S : Stream) return Handle is
     (Registers => Channel_Address (S), Clear => Clear_Address (S), Flags => Clear_Value (S),
      Complete  => Shift_Left (2#0010#, Shift (S)));

   --  The status register is the word below the one that clears its flags.
   function Status (H : Handle) return Unsigned_32 with Inline;
   function Status (H : Handle) return Unsigned_32 is
      STS : Unsigned_32 with Volatile, Import, Address => System.Storage_Elements."-" (H.Clear, 4);
   begin
      return STS;
   end Status;

   function Transfer_Complete (H : Handle) return Boolean is ((Status (H) and H.Complete) /= 0);

   --  The transfer error flag is two bits above the transfer complete flag.
   procedure Take_Flags (H : Handle; Failed : out Boolean) is
      Clear : Unsigned_32 with Volatile, Import, Address => H.Clear;
   begin
      Failed := (Status (H) and Shift_Left (H.Complete, 2)) /= 0;
      Clear := H.Flags;
   end Take_Flags;

   procedure Halt (H : Handle) is
      R : Channel_Registers with Import, Address => H.Registers;
   begin
      R.CTRL := R.CTRL and not CHEN;
   end Halt;

   procedure Stop (H : Handle; Spins : Positive; Stopped : out Boolean) is
      R : Channel_Registers with Import, Address => H.Registers;
   begin
      Halt (H);
      Stopped := False;
      for Spin in 1 .. Spins loop
         if (R.CTRL and CHEN) = 0 then
            Stopped := True;
            exit;
         end if;
      end loop;
   end Stop;

   procedure Load (H : Handle; T : Transfer; Memory : Unsigned_32) is
      R : Channel_Registers with Import, Address => H.Registers;
   begin
      Load (R, T, Memory);
   end Load;

   procedure Start (H : Handle; T : Transfer) is
      R : Channel_Registers with Import, Address => H.Registers;
   begin
      R.CTRL := T.Control or CHEN;
   end Start;

   procedure Restart (H : Handle; Count : Natural; Spins : Positive) is
      R       : Channel_Registers with Import, Address => H.Registers;
      Clear   : Unsigned_32 with Volatile, Import, Address => H.Clear;
      Stopped : constant Unsigned_32 := R.CTRL and not CHEN;
   begin
      if R.CTRL /= Stopped then
         R.CTRL := Stopped;
         for Spin in 1 .. Spins loop
            exit when (R.CTRL and CHEN) = 0;
         end loop;
      end if;
      Clear := H.Flags;
      R.DTCNT := Unsigned_32 (Count);
      R.CTRL := Stopped or CHEN;
   end Restart;

   function Running (S : Stream) return Boolean is
      R : Channel_Registers with Import, Address => Channel_Address (S);
   begin
      return (R.CTRL and CHEN) /= 0;
   end Running;

   function Remaining (S : Stream) return Natural is
      R : Channel_Registers with Import, Address => Channel_Address (S);
   begin
      return Natural (R.DTCNT and 16#FFFF#);
   end Remaining;

   procedure Set_Toward (S : Stream; Toward : Direction; Complete_IRQ : Boolean) is
      R : Channel_Registers with Import, Address => Channel_Address (S);
   begin
      R.CTRL := (R.CTRL and not (DTD or FDTIEN)) or (if Toward = To_Peripheral then DTD else 0)
        or (if Complete_IRQ then FDTIEN else 0);
   end Set_Toward;

   procedure Enable_Interrupt (S : Stream) is
   begin
      NVIC.Enable (Vectors (S.Controller, S.Stream));
   end Enable_Interrupt;

end Adaflight.STM32.DMA;
