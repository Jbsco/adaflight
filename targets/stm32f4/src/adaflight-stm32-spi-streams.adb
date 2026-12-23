with System.Storage_Elements;
with Adaflight.STM32.DMA;
with Adaflight.STM32.SPI.Family;
package body Adaflight.STM32.SPI.Streams is
   use type Interfaces.Unsigned_32;

   type Registers is record
      CR2 : Unsigned_32;
      SR  : Unsigned_32;
      DR  : Unsigned_32;
   end record with Volatile;
   for Registers use record
      CR2 at 16#04# range 0 .. 31;
      SR  at 16#08# range 0 .. 31;
      DR  at 16#0C# range 0 .. 31;
   end record;

   Receive_Requests  : constant Unsigned_32 := 2 ** 0;
   Transmit_Requests : constant Unsigned_32 := 2 ** 1;
   Receive_Not_Empty : constant Unsigned_32 := 2 ** 0;
   Transmit_Empty    : constant Unsigned_32 := 2 ** 1;
   Busy              : constant Unsigned_32 := 2 ** 7;

   --  The most register reads a stream's or the bus's stop takes.
   Stop_Spins : constant := 1_000;

   --  The buses of an STM32F405, each with its streams. A start leaves
   --  zeroed memory, a bus without streams.
   subtype Stream_Bus is Bus range SPI1 .. SPI3;
   type Stream_Pair is record
      Owned     : Boolean;
      Transmit  : DMA.Stream;
      Receive   : DMA.Stream;
      Sending   : DMA.Restart_Handle;
      Receiving : DMA.Restart_Handle;
   end record;
   Pairs : array (Stream_Bus) of Stream_Pair with Suppress_Initialization;

   procedure Assign (B : Bus; Transmit, Receive : Adaflight.Timer_Tables.DMA_Stream) is
      function Stream_Of (S : Adaflight.Timer_Tables.DMA_Stream) return DMA.Stream is
        (Controller => S.Controller, Stream => S.Stream, Channel => S.Channel);
   begin
      if B in Stream_Bus then
         Pairs (B) :=
           (Owned     => True, Transmit => Stream_Of (Transmit), Receive => Stream_Of (Receive),
            Sending   => DMA.Handle_Of (Stream_Of (Transmit)),
            Receiving => DMA.Handle_Of (Stream_Of (Receive)));
      end if;
   end Assign;

   function Assigned (B : Bus) return Boolean is (B in Stream_Bus and then Pairs (B).Owned);

   procedure Set_Up (B : Bus; Tx, Rx : System.Address) is
      function Value (A : System.Address) return Unsigned_32 is
        (Unsigned_32 (System.Storage_Elements.To_Integer (A)));
      R : Registers with Import, Address => Family.Base (B);
      P : Stream_Pair renames Pairs (B);

      procedure Prepare (S : DMA.Stream; Toward : DMA.Direction; Priority : DMA.Level; Memory : System.Address) is
      begin
         DMA.Enable (S);
         DMA.Stop (S, Stop_Spins);
         DMA.Reset (S);
         DMA.Configure
           (S,
            (Toward => Toward, Peripheral_Size => DMA.Bits_8, Memory_Size => DMA.Bits_8, Priority => Priority,
             others => <>),
            0, Value (R.DR'Address), Value (Memory));
      end Prepare;
   begin
      Prepare (P.Receive, DMA.From_Peripheral, DMA.Medium, Rx);
      Prepare (P.Transmit, DMA.To_Peripheral, DMA.Low, Tx);
   end Set_Up;

   procedure Prepare (B : Bus; Count : Positive) is
      R : Registers with Import, Address => Family.Base (B);
   begin
      R.CR2 := Receive_Requests;
      DMA.Restart (Pairs (B).Receiving, Count, Stop_Spins);
   end Prepare;

   --  Requests for bytes to send come last, since they start the clock.
   procedure Start (B : Bus; Count : Positive) is
      R : Registers with Import, Address => Family.Base (B);
   begin
      DMA.Restart (Pairs (B).Sending, Count, Stop_Spins);
      R.CR2 := Receive_Requests or Transmit_Requests;
   end Start;

   function Complete (B : Bus) return Boolean is (DMA.Transfer_Complete (Pairs (B).Receive));

   procedure Finish (B : Bus) is
      R : Registers with Import, Address => Family.Base (B);
   begin
      R.CR2 := 0;
   end Finish;

   procedure Give_Up (B : Bus) is
      R      : Registers with Import, Address => Family.Base (B);
      P      : Stream_Pair renames Pairs (B);
      Unused : Unsigned_32;
   begin
      DMA.Stop (P.Transmit, Stop_Spins);
      DMA.Stop (P.Receive, Stop_Spins);
      R.CR2 := 0;
      for Spin in 1 .. Stop_Spins loop
         exit when (R.SR and (Receive_Not_Empty or Transmit_Empty or Busy)) = Transmit_Empty;
         Unused := R.DR;
      end loop;
   end Give_Up;
end Adaflight.STM32.SPI.Streams;
