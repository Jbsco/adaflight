--  The board's motor outputs in DShot or the analog protocols from the
--  timers. Each motor's pin comes from the stored configuration through its
--  output order, and its timer channel from the board's timer map and the
--  processor's timer table. In DShot the stream of the map's DMA option
--  writes a frame's sixteen bits and two zero slots into the channel's
--  compare register at each compare event, twenty counts a bit at the
--  protocol's bit clock: an update loads its motors' frames into their
--  buffers, then arms their streams, restarts each timer and asks for the
--  transfers.
--
--  With burst output one stream per timer writes all four of its compare
--  registers at each update event.
--
--  In PWM, OneShot, MultiShot and brushed a write sets the compare register
--  to the motor value's pulse, and without continuous updates each timer's
--  first motor forces an overflow that starts the pulses before the
--  registers clear.
--
--  The bit-banged DShot driver instead groups the motors by GPIO port: a
--  TIM8 or TIM1 channel paces each group's stream, which writes the frames'
--  set and reset words into the port, three a bit, and with bidirectional
--  DShot samples the port's input register for the replies.
with Interfaces;
with Adaflight.Config_Groups;
with Adaflight.DShot;
with Adaflight.DShot_Bitbang;
with Adaflight.MSP_Motor_In;
with Adaflight.Pins;
package Adaflight.STM32.Motors is
   --  The outputs of the mixer's motors from the configuration; every motor
   --  needs its timer channel, and its stream in DShot, or none is driven.
   --  The analog protocols' idle pulse is the 3D neutral pulse when 3D runs.
   procedure Init (C : Adaflight.Config_Groups.Configuration; Count : Natural; Three_D : Boolean);
   --  The writes start once the start of the flight software is done, and
   --  stop while the command line or MSP sends blocking DShot commands; the
   --  stop clears the analog pulses.
   procedure Enable;
   procedure Disable;
   --  The outputs stopped before a reboot: the analog pulses cleared, the
   --  writes stopped, and a wait of 1.5 ms, half a second more for PWM,
   --  OneShot and MultiShot so their ESCs disarm.
   procedure Shutdown;
   --  The configured outputs' pins driven high as plain outputs, the level an
   --  ESC's serial link idles at.
   procedure Hold_Idle;
   function Enabled return Boolean;
   function Motor_Enabled (Index : Natural) return Boolean with Inline_Always;
   --  Whether a motor's output has a pin, and that pin, which the 4-way
   --  interface takes as an ESC's signal line.
   function Has_Pin (Index : Natural) return Boolean;
   function Pin_Of (Index : Natural) return Adaflight.Pins.Pin
     with Pre => Has_Pin (Index);
   --  A motor's pin back on its output's setting, and whether it has one.
   procedure Reinstate_Pin (Index : Natural; OK : out Boolean);
   --  The DMA stream a motor's frames go out on, numbered from 1 for the
   --  first controller's stream 0 to 16 for the second's stream 7, or 0 for
   --  a motor without an output.
   function Stream_Of (Index : Natural) return Natural
     with Post => Stream_Of'Result <= 16;
   --  The number of a motor's timer whose update request paces that stream
   --  with burst output, zero otherwise.
   function Burst_Timer (Index : Natural) return Natural
     with Post => Burst_Timer'Result <= 8;
   --  The motor count and the output device the MSP replies report.
   function Count return Natural;
   function Device return Adaflight.MSP_Motor_In.Device_Kind;
   --  Whether the configured protocol drives the motors' pins.
   function Uses_Pins (C : Adaflight.Config_Groups.Configuration) return Boolean;
   --  The frames of Count motors from First, each motor's value with its
   --  telemetry request, loaded for the next transfers. A motor that is not
   --  enabled gets none.
   type Frame_Values is array (Adaflight.DShot.Motor_Index) of Interfaces.Unsigned_16;
   type Frame_Requests is array (Adaflight.DShot.Motor_Index) of Boolean;
   procedure Load_Frames
     (Values : Frame_Values; Requests : Frame_Requests; First : Adaflight.DShot.Motor_Index;
      Count  : Adaflight.DShot.Motor_Total);
   --  The loaded frames' streams armed, then each timer used restarts and
   --  asks for its motors' transfers.
   procedure Start_Transfers;
   --  An analog motor's value as its pulse, and the end of an update: without
   --  continuous updates each timer's first motor forces its overflow and
   --  every compare register clears.
   procedure Write_Pulse (Index : Natural; Value : Float);
   procedure Complete_Pulses;
   --  Whether the motors run bidirectional DShot: the configured telemetry
   --  with a DShot protocol on an output that captures the replies, from the
   --  configuration before the outputs start, and once they have.
   function Telemetry_Configured (C : Adaflight.Config_Groups.Configuration) return Boolean;
   function Telemetry_On return Boolean;
   --  Each motor's reply decoded from its buffer after the last frame
   --  (DShot.Read_Replies). Motors whose captures were read then leave input.
   procedure Read_Captures
     (T : in out Adaflight.DShot.Telemetry; Counts : in out Adaflight.DShot.Read_Counts;
      Q : in out Adaflight.DShot.Qualities; Commands : Adaflight.DShot.Command_List;
      Now_Ms : Interfaces.Unsigned_32; Done : out Boolean);
   --  The cycle counter at the last frame's end, and once that motor's channel
   --  had changed to input: both zero for the bit-banged driver.
   procedure Direction_Change (Began, Ended : out Interfaces.Unsigned_32);
   --  Whether the configuration chooses the bit-banged driver, whether the
   --  driver runs, and whether its setup gave every motor a group.
   function Bitbang_Active (C : Adaflight.Config_Groups.Configuration) return Boolean;
   function Bitbang_On return Boolean;
   function Bitbang_OK return Boolean;
   --  The bit-banged groups' pacers, streams and periods, once the other
   --  owners took their timers and the streams that Busy marks.
   procedure Post_Init (C : Adaflight.Config_Groups.Configuration; Busy : Adaflight.DShot_Bitbang.Stream_Flags);
   --  The bit-banged setup, its groups' streams and pacers for the listings.
   function Bitbang_Setup return Adaflight.DShot_Bitbang.Setup;
   --  The groups' frames cleared before an update's writes.
   procedure Update_Init;
   --  The wait before an update until no group still samples its replies, or
   --  the reply timeout, which marks the groups still sampling as aborted.
   procedure Telemetry_Wait (Ports : in out Adaflight.DShot_Bitbang.Port_Inputs);
   --  The motors' replies read from the groups' last samples, where their
   --  streams wrote them (DShot_Bitbang.Read_Replies).
   procedure Read_Replies
     (T : in out Adaflight.DShot.Telemetry; Counts : in out Adaflight.DShot.Read_Counts;
      Q : in out Adaflight.DShot.Qualities; D : in out Adaflight.DShot.Edge_Decoder;
      Ports : in out Adaflight.DShot_Bitbang.Port_Inputs; Commands : Adaflight.DShot.Command_List;
      Now_Us : Adaflight.DShot.Time_Us; Now_Ms : Adaflight.DShot.Time_Ms);
private
   Enabled_Motors : array (Adaflight.DShot.Motor_Index) of Boolean := (others => False);

   function Motor_Enabled (Index : Natural) return Boolean is
     (Index <= Adaflight.DShot.Motor_Index'Last and then Enabled_Motors (Index));
end Adaflight.STM32.Motors;
