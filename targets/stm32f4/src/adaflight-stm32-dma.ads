--  DMA for the drivers: a stream's clock and request, its flags, and its
--  stop, reset, setup, start and transfer count, on the stream registers of
--  an STM32F4, F7 or H7.
with Interfaces; use Interfaces;
with Adaflight.STM32.Timers;
package Adaflight.STM32.DMA is

   subtype Stream is Adaflight.STM32.Timers.DMA_Stream;

   type Direction is (From_Peripheral, To_Peripheral);
   type Data_Size is (Bits_8, Bits_16, Bits_32);
   type Level is (Low, Medium, High, Very_High);

   --  A transfer's form: its direction, sizes, memory increment, circular
   --  mode, priority, transfer complete interrupt, and whether it goes
   --  through the FIFO at a quarter full or straight to the peripheral.
   type Setup is record
      Toward           : Direction;
      Peripheral_Size  : Data_Size;
      Memory_Size      : Data_Size;
      Memory_Increment : Boolean := True;
      Circular         : Boolean := False;
      Priority         : Level := High;
      Complete_IRQ     : Boolean := False;
      FIFO             : Boolean := False;
   end record;

   --  The stream's controller clock on and its request routed to it.
   procedure Enable (S : Stream);
   --  The stream's flags cleared.
   procedure Clear_Flags (S : Stream);
   --  The stream off, then a wait of at most Spins reads for it to stop.
   procedure Stop (S : Stream; Spins : Positive; Stopped : out Boolean);
   procedure Stop (S : Stream; Spins : Positive);
   --  The stream off without a wait.
   procedure Halt (S : Stream);
   --  The stream's registers at their reset values.
   procedure Reset (S : Stream);
   --  The stream set up, still off: its form, then the count of transfers
   --  and the peripheral and memory addresses.
   procedure Configure (S : Stream; Form : Setup; Count : Natural; Peripheral : Unsigned_32; Memory : Unsigned_32);
   --  The stream on.
   procedure Start (S : Stream);
   --  A new count of transfers for a stopped stream.
   procedure Set_Count (S : Stream; Count : Natural);
   function Running (S : Stream) return Boolean;
   function Remaining (S : Stream) return Natural;

end Adaflight.STM32.DMA;
