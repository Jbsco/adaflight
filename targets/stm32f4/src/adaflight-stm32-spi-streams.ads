--  An SPI bus's DMA streams for one device's reads: the pair the flight unit
--  allocated for the bus, set up once for the device's bytes out and in, and
--  started for each read. The device's select pin is the caller's. A bus
--  makes no polled transfer between a read's start and its Finish or
--  Give_Up.
with System;
with Adaflight.Timer_Tables;
package Adaflight.STM32.SPI.Streams is

   --  A bus's streams, and whether it has them.
   procedure Assign (B : Bus; Transmit, Receive : Adaflight.Timer_Tables.DMA_Stream);
   function Assigned (B : Bus) return Boolean;

   --  The streams set up, still off, to send from Tx and to store at Rx.
   procedure Set_Up (B : Bus; Tx, Rx : System.Address);
   --  A read of Count bytes in two steps: its receive stream set, then its
   --  transmit stream, whose requests start the clock.
   procedure Prepare (B : Bus; Count : Positive);
   procedure Start (B : Bus; Count : Positive);
   --  Whether the started read stored all its bytes.
   function Complete (B : Bus) return Boolean;
   --  The bus back to polled transfers after a complete read, or with a read
   --  given up and its bytes dropped.
   procedure Finish (B : Bus);
   procedure Give_Up (B : Bus);
end Adaflight.STM32.SPI.Streams;
