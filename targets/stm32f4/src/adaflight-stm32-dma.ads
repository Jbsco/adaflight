--  DMA for the drivers: a stream's clock and request, its flags, and its
--  stop, reset, setup, start and transfer count, on the stream registers of
--  an STM32F4, F7 or H7, or on an AT32F435's channels.
with System;
with Interfaces; use Interfaces;
with Adaflight.STM32.Timers;
package Adaflight.STM32.DMA is

   subtype Stream is Adaflight.STM32.Timers.DMA_Stream;

   type Direction is (From_Peripheral, To_Peripheral);
   type Data_Size is (Bits_8, Bits_16, Bits_32);
   type Level is (Low, Medium, High, Very_High);

   --  A transfer's form: its direction, sizes, memory increment, circular
   --  mode, priority, transfer complete interrupt, and whether it goes
   --  through the FIFO, at a quarter full or full, or straight to the
   --  peripheral.
   type Setup is record
      Toward           : Direction;
      Peripheral_Size  : Data_Size;
      Memory_Size      : Data_Size;
      Memory_Increment : Boolean := True;
      Circular         : Boolean := False;
      Priority         : Level := High;
      Complete_IRQ     : Boolean := False;
      FIFO             : Boolean := False;
      FIFO_Full        : Boolean := False;
   end record;

   --  The stream's controller clock on and its request routed to it.
   procedure Enable (S : Stream);
   --  The stream's flags cleared.
   procedure Clear_Flags (S : Stream);
   --  The stream off, then a wait of at most Spins reads for it to stop.
   procedure Stop (S : Stream; Spins : Positive);
   --  The stream off without a wait.
   procedure Halt (S : Stream) with Inline;
   --  A wait of at most Spins reads for a halted stream to stop.
   procedure Wait_Stopped (S : Stream; Spins : Positive);
   --  The stream's registers at their reset values.
   procedure Reset (S : Stream);
   --  The stream set up, still off: its form, then the count of transfers
   --  and the peripheral and memory addresses.
   procedure Configure (S : Stream; Form : Setup; Count : Natural; Peripheral : Unsigned_32; Memory : Unsigned_32)
   with Inline;
   --  The stream on.
   procedure Start (S : Stream) with Inline;
   --  A new count of transfers for a stopped stream.
   procedure Set_Count (S : Stream; Count : Natural) with Inline;
   --  A stream's registers and flags, found once for operations that repeat.
   type Handle is private;
   function Handle_Of (S : Stream) return Handle;
   --  A stream started again with a new count of transfers: where it still
   --  runs, off and a wait of at most Spins reads for it to stop, then its
   --  flags cleared, the count, on.
   procedure Restart (H : Handle; Count : Natural; Spins : Positive);
   function Transfer_Complete (H : Handle) return Boolean with Inline;
   --  Its flags cleared, and whether they had a transfer error.
   procedure Take_Flags (H : Handle; Failed : out Boolean) with Inline;
   procedure Halt (H : Handle) with Inline;
   procedure Stop (H : Handle; Spins : Positive; Stopped : out Boolean) with Inline;
   --  A transfer's register values, worked out once: its form, its count and
   --  its peripheral address.
   type Transfer is private;
   function Transfer_Of (S : Stream; Form : Setup; Count : Natural; Peripheral : Unsigned_32) return Transfer;
   --  A stopped stream set up for that transfer, still off, and its start.
   procedure Load (H : Handle; T : Transfer; Memory : Unsigned_32) with Inline;
   procedure Start (H : Handle; T : Transfer) with Inline;
   function Running (S : Stream) return Boolean with Inline;
   function Remaining (S : Stream) return Natural with Inline;
   --  A stopped stream turned to a direction, with or without its transfer
   --  complete interrupt, the rest of its setup kept.
   procedure Set_Toward (S : Stream; Toward : Direction; Complete_IRQ : Boolean) with Inline;

   --  A stream's interrupt enabled at the lowest interrupt priority.
   procedure Enable_Interrupt (S : Stream);

private

   type Handle is record
      Registers : System.Address := System.Null_Address;
      Clear     : System.Address := System.Null_Address;
      Flags     : Unsigned_32 := 0;
      Complete  : Unsigned_32 := 0;
   end record;

   type Transfer is record
      Control    : Unsigned_32 := 0;
      FIFO       : Unsigned_32 := 0;
      Count      : Unsigned_32 := 0;
      Peripheral : Unsigned_32 := 0;
   end record;

end Adaflight.STM32.DMA;
