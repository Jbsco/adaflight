--  MAVLink telemetry: the stream messages the flight controller sends,
--  each packed in the library's wire order, framed as MAVLink 2 with its
--  payload's trailing zeros trimmed, numbered on the link's sequence and
--  checked with the message's CRC extra; the streams' intervals from the
--  settings' rates or per message from the ground station; and the arming
--  report as a status text when the disable reasons change. The port, the
--  receiver's link and the readings stay with the target.
with Interfaces;
with Adaflight.Arming;
with Adaflight.Battery;
with Adaflight.MAVLink_Frames;

package Adaflight.MAVLink_Telemetry with SPARK_Mode is
   use type Interfaces.Unsigned_8;
   use type Interfaces.Unsigned_16;
   use type Interfaces.Unsigned_32;
   use type Interfaces.Integer_32;
   use type Interfaces.Integer_64;
   use type Adaflight.Arming.Disable_Set;

   subtype Unsigned_8 is Interfaces.Unsigned_8;
   subtype Unsigned_16 is Interfaces.Unsigned_16;
   subtype Unsigned_32 is Interfaces.Unsigned_32;
   subtype Integer_16 is Interfaces.Integer_16;
   subtype Integer_32 is Interfaces.Integer_32;
   subtype Integer_64 is Interfaces.Integer_64;

   --  The stream messages in the reference's table order.
   type Output_Message is
     (Sys_Status, RC_Channels_Raw, GPS_Raw_Int, Global_Position_Int, GPS_Global_Origin, Home_Position, Attitude,
      Heartbeat, VFR_HUD, Battery_Status);

   type Stream is (Extended_Status, RC_Channels, Position, Extra1, Extra2, Extra3);

   Stream_Of : constant array (Output_Message) of Stream :=
     (Sys_Status => Extended_Status, RC_Channels_Raw => RC_Channels,
      GPS_Raw_Int | Global_Position_Int | GPS_Global_Origin | Home_Position => Position, Attitude => Extra1,
      Heartbeat | VFR_HUD => Extra2, Battery_Status => Extra3);

   Id_Of : constant array (Output_Message) of Natural := (1, 35, 24, 33, 49, 242, 30, 0, 74, 147);

   Disabled        : constant Unsigned_32 := Unsigned_32'Last;
   Min_Interval_Ms : constant := 20;
   Delay_Us        : constant := 20_000;

   type Stream_Rates is array (Stream) of Unsigned_8;

   --  The streams' rates in hertz, zero off; the charge drawn shown as the
   --  heading over a divisor; the cell voltages reported one by one.
   type Settings is record
      Rates               : Stream_Rates :=
        (Extended_Status => 2, RC_Channels => 1, Position => 2, Extra1 => 2, Extra2 => 2, Extra3 => 1);
      MAh_Heading_Divisor : Unsigned_16 := 0;
      Report_Cell_Voltage : Boolean := False;
   end record;

   type Schedule is record
      Interval_Ms : Unsigned_32 := Disabled;
      Due_Ms      : Unsigned_32 := 0;
   end record;
   type Schedules is array (Output_Message) of Schedule;

   --  The streams' schedules, the link's sequence, the disable reasons last
   --  reported, the time the last pass began and what the next step does.
   --  Debug slots two to seven count the system status, RC channels, GPS
   --  raw, attitude, heartbeat and battery status messages sent, modulo 100.
   subtype Counted_Slot is Natural range 2 .. 7;
   subtype Transmit_Count is Natural range 0 .. 99;
   type Transmit_Counts is array (Counted_Slot) of Transmit_Count;
   type Slot_Flags is array (Counted_Slot) of Boolean;

   --  What a telemetry pass wrote where upstream records a debug value: the
   --  count before each counted message it sent.
   type Debug_Taps is record
      Sent   : Slot_Flags := (others => False);
      Counts : Transmit_Counts := (others => 0);
   end record;

   --  A step looks for a due pass, sends one stream message or sends the
   --  arming report.
   subtype Step is Natural range 0 .. Output_Message'Pos (Output_Message'Last) + 2;
   Watch  : constant Step := 0;
   Report : constant Step := Step'Last;
   subtype Message_Step is Step range Watch + 1 .. Report - 1;

   type State is record
      Streams         : Schedules;
      Next            : Step := Watch;
      Tx_Seq          : Unsigned_8 := 0;
      Last_Flags      : Adaflight.Arming.Disable_Set := (others => False);
      Last_Message_Us : Unsigned_32 := 0;
      Transmits       : Transmit_Counts := (others => 0);
      Taps            : Debug_Taps;
   end record;

   subtype RC_Value is Float range 0.0 .. 65_535.0;
   type RC_Values is array (0 .. 7) of RC_Value;
   Altitude_Bound : constant := 214_748_364;
   subtype Altitude_Range is Integer_32 range -Altitude_Bound .. Altitude_Bound;
   RTC_Bound : constant := 2 ** 53;

   --  What the messages read: the battery, the RSSI and channels, the
   --  attitude, the sensors, the GPS solution and home, the altitude, the
   --  mixer, arming, failsafe and flight modes, the clock and the arming
   --  disable reasons.
   type Inputs is record
      Battery             : Adaflight.Battery.Battery_State := Adaflight.Battery.OK;
      Voltage_Configured  : Boolean := False;
      Amperage_Configured : Boolean := False;
      Pack_Voltage        : Unsigned_16 := 0;
      Cell_Voltage        : Unsigned_16 := 0;
      Amperage            : Integer_32 := 0;
      MAh_Drawn           : Integer_32 := 0;
      Battery_Percent     : Unsigned_8 := 0;
      Cell_Count          : Unsigned_8 := 0;
      RSSI                : Unsigned_16 := 0;
      Channel_Count       : Natural range 0 .. 18 := 0;
      RC                  : RC_Values := (others => 1500.0);
      Roll                : Integer_16 := 0;
      Pitch               : Integer_16 := 0;
      Yaw                 : Integer_16 := 0;
      GPS_Present         : Boolean := False;
      Mag_Present         : Boolean := False;
      Baro_Present        : Boolean := False;
      GPS_Fix             : Boolean := False;
      GPS_Fix_Home        : Boolean := False;
      Latitude            : Integer_32 := 0;
      Longitude           : Integer_32 := 0;
      Altitude_Cm         : Altitude_Range := 0;
      HDOP                : Unsigned_16 := 0;
      VDOP                : Unsigned_16 := 0;
      Ground_Speed        : Unsigned_16 := 0;
      Ground_Course       : Unsigned_16 := 0;
      Satellites          : Unsigned_8 := 0;
      H_Acc               : Unsigned_32 := 0;
      V_Acc               : Unsigned_32 := 0;
      S_Acc               : Unsigned_32 := 0;
      Vel_N               : Integer_16 := 0;
      Vel_E               : Integer_16 := 0;
      Vel_D               : Integer_16 := 0;
      Home_Latitude       : Integer_32 := 0;
      Home_Longitude      : Integer_32 := 0;
      Home_Altitude_Cm    : Altitude_Range := 0;
      Estimated_Alt_Cm    : Altitude_Range := 0;
      Mixer_Mode          : Unsigned_8 := 3;
      Armed               : Boolean := False;
      Failsafe_Active     : Boolean := False;
      Modes               : Unsigned_16 := 0;
      Has_Time            : Boolean := False;
      RTC_Ms              : Integer_64 range -RTC_Bound .. RTC_Bound := 0;
      Disable_Flags       : Adaflight.Arming.Disable_Set := (others => False);
   end record;

   --  Which readings each stream message sends. A target updates these before
   --  that message's step. Other readings may be old.
   type Input_Group is
     (Battery_Inputs, Receiver_Inputs, Attitude_Inputs, Sensor_Inputs, GPS_Inputs, Home_Inputs, Altitude_Inputs,
      Flight_Inputs, Clock_Inputs);
   type Input_Groups is array (Input_Group) of Boolean;
   Reads : constant array (Output_Message) of Input_Groups :=
     (Sys_Status          => (Battery_Inputs | Sensor_Inputs | Clock_Inputs => True, others => False),
      RC_Channels_Raw     => (Receiver_Inputs => True, others => False),
      GPS_Raw_Int         => (Sensor_Inputs | GPS_Inputs => True, others => False),
      Global_Position_Int => (Attitude_Inputs | Sensor_Inputs | GPS_Inputs | Altitude_Inputs => True, others => False),
      GPS_Global_Origin   => (Sensor_Inputs | Home_Inputs => True, others => False),
      Home_Position       => (Home_Inputs => True, others => False),
      Attitude            => (Attitude_Inputs => True, others => False),
      Heartbeat           => (Flight_Inputs => True, others => False),
      VFR_HUD             => (Clock_Inputs | Flight_Inputs | Home_Inputs => False, others => True),
      Battery_Status      => (Battery_Inputs => True, others => False));

   --  Room for one step, which takes 79 bytes at most with no payload trimmed.
   Max_Output : constant := 80;
   subtype Output_Bytes is Adaflight.MAVLink_Frames.Byte_Buffer (1 .. Max_Output);
   type Output is record
      Data   : Output_Bytes := (others => 0);
      Length : Natural range 0 .. Max_Output := 0;
   end record;

   --  The streams' intervals from the settings, each first due one interval
   --  and three milliseconds a place from now, a stream off staying off.
   procedure Configure_Intervals (S : in out State; C : Settings; Now_Ms : Unsigned_32)
     with Post => S.Next = Watch;

   --  A message's interval in microseconds, at most Integer_32'Last: minus one
   --  when off, zero when not a stream message.
   function Message_Interval_Us (S : State; Id : Natural) return Integer_32;

   --  A message's interval set by the ground station: zero restores the
   --  setting's, anything under twenty milliseconds takes twenty.
   procedure Set_Message_Interval
     (S : in out State; C : Settings; Id : Natural; Interval_Ms : Unsigned_32; Found : out Boolean);

   --  Whether a pass runs at these times: the receiver's buffer report asks
   --  for it, or twenty milliseconds have passed since the last pass without
   --  one.
   function Pass_Due (S : State; Now_Us : Unsigned_32; Tx_Valid, Tx_Should_Send : Boolean) return Boolean is
     (if Tx_Valid then Tx_Should_Send else Now_Us - S.Last_Message_Us >= Delay_Us);

   function Message_Due (S : State; M : Output_Message; Now_Ms : Unsigned_32) return Boolean is
     (S.Streams (M).Interval_Ms /= Disabled and then Now_Ms >= S.Streams (M).Due_Ms);

   --  The step after this one in a pass: the next message due in table order,
   --  then a report of changed disable reasons, then a watch for a new pass.
   function Following
     (S : State; After : Step; Now_Ms : Unsigned_32; Disable_Flags : Adaflight.Arming.Disable_Set) return Step
     with Global => null,
          Pre    => After < Report,
          Post   => Following'Result = Watch or else Following'Result > After;

   --  A step with nothing to do: it sends nothing and marks no debug count
   --  as written.
   procedure Skip_Pass (S : in out State)
     with Global => null,
          Post   => S.Streams = S.Streams'Old and then S.Tx_Seq = S.Tx_Seq'Old
                    and then S.Next = S.Next'Old
                    and then S.Last_Flags = S.Last_Flags'Old and then S.Last_Message_Us = S.Last_Message_Us'Old
                    and then S.Transmits = S.Transmits'Old and then S.Taps.Counts = S.Taps.Counts'Old
                    and then (for all K in Counted_Slot => not S.Taps.Sent (K));

   --  One step of a telemetry pass. A watch sends nothing and starts a pass
   --  when one is due. Every other step sends its own message or the arming
   --  report. A stream message reads its inputs. Other steps read only the
   --  disable reasons.
   procedure Handle
     (S : in out State; C : Settings; Inp : Inputs; Now_Us, Now_Ms : Unsigned_32; Tx_Valid, Tx_Should_Send : Boolean;
      O : out Output)
     with Post => S.Next = Watch or else S.Next > S.Next'Old;

end Adaflight.MAVLink_Telemetry;
