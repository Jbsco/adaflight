--  The host image's clock: the real monotonic time scaled by the simulator's
--  rate, as the reference's simulator build scales its microseconds. The
--  rate is one until a simulator link sets it from its packets.
with Interfaces;
package Adaflight.Host_Clock is
   --  A rate above one lasts for Step_Ns of scaled time, the step of the
   --  packet that gave it. The clock then runs in real time until the next
   --  rate, so a late packet cannot make it leap.
   procedure Set_Rate (Rate : Long_Float; Step_Ns : Interfaces.Unsigned_64);
   --  The scaled nanoseconds since the image started.
   function Elapsed_Ns return Interfaces.Unsigned_64;
   --  The real nanoseconds that a wait of that much scaled time takes.
   function Real_Wait_Ns (Scaled_Ns : Interfaces.Unsigned_64) return Interfaces.Unsigned_64;
end Adaflight.Host_Clock;
