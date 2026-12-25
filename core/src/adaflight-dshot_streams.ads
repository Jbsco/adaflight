--  DMA streams of DShot outputs on timers: one stream per motor, paced by its
--  channel's request, or one per timer, paced by its update request, when a
--  timer's frames go out in bursts. Motors start only when each output has a
--  stream that no other output takes.
with Interfaces; use Interfaces;
with Adaflight.Timer_Tables; use Adaflight.Timer_Tables;

package Adaflight.DShot_Streams with SPARK_Mode is

   subtype Motor_Index is Natural range 0 .. 7;
   subtype Motor_Total is Natural range 0 .. 8;

   --  A motor's timer channel and the DMA option of its timer map entry.
   type Motor_Output is record
      Timer   : Timer_Number := 1;
      Channel : Channel_Number := 1;
      Option  : Integer := -1;
   end record;
   type Output_List is array (Motor_Index) of Motor_Output;
   type Stream_List is array (Motor_Index) of DMA_Stream;

   --  Whether frames go out in bursts: with dshot_burst on or automatic, on
   --  a family whose update streams are listed. With bidirectional DShot each
   --  channel captures a reply into a stream of its own.
   function Burst_Active (Setting : Unsigned_8; Telemetry : Boolean) return Boolean is
     (Lists_Update_Streams and then not Telemetry and then Setting in 1 | 2)
     with Global => null;

   function Same_Stream (A, B : DMA_Stream) return Boolean is
     (A.Controller = B.Controller and then A.Stream = B.Stream);

   --  Each motor's stream, or OK False when an output has none or two outputs
   --  need the same one.
   procedure Assign
     (Outputs : Output_List; Count : Motor_Total; Burst : Boolean; Streams : out Stream_List; OK : out Boolean)
     with Global => null,
          Post   =>
            (if OK then
               (for all I in 0 .. Count - 1 =>
                  (for all J in 0 .. Count - 1 =>
                     (if I /= J and then Same_Stream (Streams (I), Streams (J))
                      then Burst and then Outputs (I).Timer = Outputs (J).Timer)))
               and then
               (if Burst then
                  (for all I in 0 .. Count - 1 =>
                     Has_Update_Stream (Outputs (I).Timer)
                     and then Streams (I) = Update_Stream (Outputs (I).Timer))));

end Adaflight.DShot_Streams;
