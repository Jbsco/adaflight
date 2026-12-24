--  The host's SPI buses have no DMA streams, so its gyro models are read by
--  polled transfers.
package body Adaflight.STM32.SPI.Streams is
   procedure Assign (B : Bus; Transmit, Receive : Adaflight.Timer_Tables.DMA_Stream) is null;
   function Assigned (B : Bus) return Boolean is (False);
   procedure Set_Up (B : Bus; Tx, Rx : System.Address) is null;
   procedure Prepare (B : Bus; Count : Positive) is null;
   procedure Start (B : Bus; Count : Positive) is null;
   function Complete (B : Bus) return Boolean is (False);
   procedure Finish (B : Bus) is null;
   procedure Give_Up (B : Bus) is null;
end Adaflight.STM32.SPI.Streams;
