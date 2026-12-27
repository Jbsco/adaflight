--  The stick command path: deadbands, the throttle curve with the low voltage
--  cutoff and the 3D throttle from the receiver channels, the headfree turn of
--  the sticks, the deflections and
--  rates into raw setpoints, feedforward from the setpoint motion, and the
--  smoothing filters whose cutoffs follow the receiver frame rate, in the
--  operation order of the reference.

with Interfaces;
with Adaflight.Axes; use Adaflight.Axes;
with Adaflight.Maths; use Adaflight.Maths;
with Adaflight.Filters; use Adaflight.Filters;
with Adaflight.Rates;
with Adaflight.Vectors;
with Adaflight.PID_Config; use Adaflight.PID_Config;

package Adaflight.RC_Command with SPARK_Mode, Pure is

   subtype Axis is Adaflight.Axes.Axis;
   subtype Unsigned_32 is Interfaces.Unsigned_32;

   Throttle_Points : constant := 12;
   subtype Table_Index is Natural range 0 .. Throttle_Points - 1;
   subtype Pulse is Natural range 1000 .. 2000;
   type Throttle_Table is array (Table_Index) of Pulse;

   subtype Channel is Natural range 0 .. 3;
   Throttle_Channel : constant Channel := 3;
   subtype Channel_Value is Float range 750.0 .. 2250.0;
   type Channel_Values is array (Channel) of Channel_Value;

   type Receiver_Settings is record
      Mid_RC               : Natural range 1200 .. 1700 := 1500;
      Min_Check            : Natural range 750 .. 1999 := 1050;
      Smoothing            : Boolean := True;
      Auto_Factor_Setpoint : Natural range 0 .. 250 := 30;
      Auto_Factor_Throttle : Natural range 0 .. 250 := 30;
      Setpoint_Cutoff      : Natural range 0 .. 255 := 0;
      Throttle_Cutoff      : Natural range 0 .. 255 := 0;
      --  The FPV camera's tilt in degrees, zero for no camera angle mix.
      Camera_Angle         : Natural range 0 .. 90 := 0;
   end record;

   type Control_Settings is record
      Deadband     : Natural range 0 .. 32 := 0;
      Yaw_Deadband : Natural range 0 .. 100 := 0;
      Yaw_Reversed : Boolean := False;
   end record;

   type Config is record
      Rates        : Adaflight.Rates.Profile;
      Receiver     : Receiver_Settings;
      Controls     : Control_Settings;
      Loop_Time    : PID_Config.Loop_Time_Us := 125;
      --  The 3D feature, and its switched mode, where the 3D switch reverses
      --  the motors instead of mapping the stick around the middle.
      Feature_3D       : Boolean := False;
      Switched_Mode_3D : Boolean := False;
   end record;

   --  What the throttle reads from the other units: the 3D switch, failsafe,
   --  and the battery's low voltage cutoff with its throttle percentage.
   type Command_Inputs is record
      Box_3D          : Boolean := False;
      Failsafe_Active : Boolean := False;
      LVC_Enabled     : Boolean := False;
      LVC_Percentage  : Natural range 0 .. 100 := 100;
   end record;

   subtype Divider is Float range 400.0 .. 500.0;
   subtype Interval_Us is Natural range 800 .. 65_500;
   subtype Rate_Hz is Float range 15.0 .. 1250.0;
   subtype Cutoff_Hz is Natural range 0 .. 65_535;
   subtype Averaging_Count is Natural range 0 .. 3;

   type Command_Values is array (Channel) of Float range -500.0 .. 2000.0;
   type Axis_Values is array (Axis) of Signal;
   type Axis_Deflections is array (Axis) of Float range -1.0 .. 1.0;
   type Axis_Magnitudes is array (Axis) of Float range 0.0 .. 1.0;
   type Axis_PT1 is array (Axis) of Filters.PT1;
   type Axis_PT3 is array (Axis) of Filters.PT3;
   type Channel_PT3 is array (Channel) of Filters.PT3;
   type Level_PT3 is array (Axis range Roll .. Pitch) of Filters.PT3;
   type Axis_Averages is array (Axis) of Moving_Average;
   type Axis_Flags is array (Axis) of Boolean;
   type Axis_Intervals is array (Axis) of Float range 0.0 .. 0.1;

   --  What the debug values read of the refreshes and command passes: whether
   --  a refresh ran with its raw interval and the frame time when one arrived,
   --  the outlier and valid counts as the smoothing decision took them, the
   --  smoothed rate at the last cutoff update and at the last feedforward
   --  filter update with its gain, whether a pass with new data ran with its
   --  interval and its smoothing decision, each axis's rate before its limit,
   --  and each axis's feedforward terms: speed before smoothing, boost, jitter
   --  attenuation, value before averaging, and yaw's value without and with
   --  its hold. Each tap holds what its site last wrote.
   type Axis_Taps is array (Axis) of Float;
   type Debug_Taps is record
      Refreshed         : Boolean := False;
      Delta_Us          : Integer := 0;
      Rx_Time_Set       : Boolean := False;
      Rx_Time_Us        : Unsigned_32 := 0;
      Counts_Set        : Boolean := False;
      Outliers          : Natural range 0 .. 3 := 0;
      Valids            : Natural range 0 .. 3 := 0;
      Cutoffs_Set       : Boolean := False;
      Cutoff_Rate_Hz    : Rate_Hz := 100.0;
      FF_Filters_Set    : Boolean := False;
      FF_Gain           : Unit_Interval := 0.0;
      FF_Rate_Hz        : Rate_Hz := 100.0;
      Passed            : Boolean := False;
      Pass_Interval_Us  : Interval_Us := 800;
      Smoothing_Updated : Boolean := False;
      Angle_Rate        : Axis_Taps := (others => 0.0);
      Speed_Unsmoothed  : Axis_Taps := (others => 0.0);
      Boost             : Axis_Taps := (others => 0.0);
      Jitter            : Axis_Taps := (others => 0.0);
      FF_Before_Average : Axis_Taps := (others => 0.0);
      Yaw_FF_No_Hold    : Float := 0.0;
      Yaw_Hold          : Float := 0.0;
   end record;

   type State is record
      Table                 : Throttle_Table := (others => 1000);
      Command_Divider       : Divider := 500.0;
      Yaw_Divider           : Divider := 500.0;
      Max_Rate              : Axis_Values := (others => 0.0);
      Auto_Setpoint_Factor  : Float range 0.0 .. 1.5 := 1.5;
      Auto_Throttle_Factor  : Float range 0.0 .. 1.5 := 1.5;
      Setpoint_Cutoff_Hz    : Cutoff_Hz := 0;
      Throttle_Cutoff_Hz    : Cutoff_Hz := 0;
      Setpoint_Filters      : Channel_PT3;
      Deflection_Filters    : Level_PT3;
      Feedforward_Filters   : Axis_PT3;
      Speed_Filters         : Axis_PT1;
      Delta_Filters         : Axis_PT1;
      Yaw_Hold_Filter       : Filters.PT1;
      Averaging             : Averaging_Count := 0;
      Averages              : Axis_Averages;
      Prev_Command          : Axis_Values := (others => 0.0);
      Prev_Delta_Abs        : Axis_Values := (others => 0.0);
      Prev_Setpoint         : Axis_Values := (others => 0.0);
      Prev_Speed            : Axis_Values := (others => 0.0);
      Prev_Speed_Delta      : Axis_Values := (others => 0.0);
      Prev_Duplicate        : Axis_Flags := (others => False);
      Prev_Interval         : Axis_Intervals := (others => 0.0);
      Command               : Command_Values := (others => 0.0);
      Raw_Setpoint          : Axis_Values := (others => 0.0);
      Setpoint_Rate         : Axis_Values := (others => 0.0);
      Deflection            : Axis_Deflections := (others => 0.0);
      Deflection_Abs        : Axis_Magnitudes := (others => 0.0);
      Deflection_Smoothed   : Axis_Deflections := (others => 0.0);
      Max_Deflection_Abs    : Float range 0.0 .. 1.0 := 0.0;
      Feedforward_Raw       : Axis_Values := (others => 0.0);
      Feedforward_Smoothed  : Axis_Values := (others => 0.0);
      To_Smooth             : Axis_Values := (others => 0.0);
      Throttle_To_Smooth    : Float range -500.0 .. 2000.0 := 0.0;
      Last_Rx_Time_Us       : Unsigned_32 := 0;
      Current_Interval_Us   : Interval_Us := 800;
      Previous_Interval_Us  : Interval_Us := 800;
      Current_Rate_Hz       : Rate_Hz := 1250.0;
      Smoothed_Rate_Hz      : Rate_Hz := 100.0;
      Rate_Valid            : Boolean := False;
      Data_New              : Boolean := False;
      Valid_Count           : Natural range 0 .. 3 := 0;
      Outlier_Count         : Natural range 0 .. 3 := 0;
      Prev_Outlier_Negative : Boolean := False;
      --  The switched 3D mode's motor reversal.
      Motors_Reversed       : Boolean := False;
      Taps                  : Debug_Taps;
   end record;

   --  Prepares the throttle table, the dividers, the rate maxima, and the
   --  filters from the settings and runtime constants.
   procedure Init (S : out State; C : Config; R : Runtime);

   --  The same from changed settings while the commands run: commands,
   --  setpoints, smoothing filters and the receiver's rate stay, and
   --  feedforward starts from zero.
   procedure Reload (S : in out State; C : Config; R : Runtime);

   --  The sticks' dividers and the rates at full deflection. No state starts
   --  over.
   procedure Set_Stick_Scales (S : in out State; C : Config);

   --  Tracks the receiver frame interval and rate from the frame times.
   procedure Update_Refresh_Rate
     (S : in out State; Time_Us : Unsigned_32; Receiving : Boolean; Frame_Time_Us : Unsigned_32);

   --  Commands from the channels: deadbands on the sticks, the curve on the throttle.
   procedure Update_Commands (S : in out State; C : Config; Data : Channel_Values; Inp : Command_Inputs);

   --  The stick commands headfree mode turns: roll and pitch, and yaw unless
   --  a level or hold mode is on.
   function Headfree_Vector (S : State; Level_Or_Hold : Boolean) return Vectors.Vector3 is
     ((X => S.Command (Axis'Pos (Roll)), Y => S.Command (Axis'Pos (Pitch)),
       Z => (if Level_Or_Hold then 0.0 else S.Command (Axis'Pos (Yaw)))));

   --  The turned commands back on the sticks, scaled together so that no
   --  deflection passes one (D6).
   procedure Apply_Headfree (S : in out State; Turned : Vectors.Vector3; Level_Or_Hold : Boolean)
     with Pre  => Vectors.Bounded (Turned, 2.0 ** 16),
          Post => abs S.Command (Axis'Pos (Roll)) <= S.Command_Divider
                  and then abs S.Command (Axis'Pos (Pitch)) <= S.Command_Divider
                  and then (if Level_Or_Hold then S.Command (Axis'Pos (Yaw)) = S.Command'Old (Axis'Pos (Yaw))
                            else abs S.Command (Axis'Pos (Yaw)) <= S.Yaw_Divider)
                  and then S.Command (Throttle_Channel) = S.Command'Old (Throttle_Channel)
                  and then S.Command_Divider = S.Command_Divider'Old and then S.Yaw_Divider = S.Yaw_Divider'Old;

   --  The autopilot's yaw: whether its yaw controller holds the yaw in a
   --  mode it serves, the rate it asks for, and the stick deadband in
   --  receiver units inside which the yaw stick leaves the yaw to it.
   type Autopilot_Yaw is record
      Active   : Boolean := False;
      Rate_Dps : Float range -1_000.0 .. 1_000.0 := 0.0;
      Deadband : Natural range 0 .. 500 := 0;
   end record;

   --  Deflections, raw setpoints, feedforward, and the smoothing filters; runs
   --  every loop and does the receiver-side work when the data is new. The
   --  autopilot's rate takes the yaw setpoint while it holds the yaw and the
   --  yaw stick stays inside its deadband, with no yaw deflection. In horizon
   --  mode with RC smoothing on, roll and pitch deflections pass smoothing
   --  filters of their own. With Camera_Mix and a camera angle, new roll and
   --  yaw setpoints turn by that angle about the pitch axis, so the yaw stick
   --  turns the camera's view about its vertical axis.
   procedure Process
     (S : in out State; C : Config; R : Runtime; Horizon : Boolean; Autopilot : Autopilot_Yaw := (others => <>);
      Camera_Mix : Boolean := False);

   function Setpoint_Rate (S : State; C : Config; A : Axis) return Signal is
     (if C.Receiver.Smoothing then S.Setpoint_Rate (A) else S.Raw_Setpoint (A));

   function Feedforward (S : State; C : Config; A : Axis) return Signal is
     (if C.Receiver.Smoothing then S.Feedforward_Smoothed (A) else S.Feedforward_Raw (A));

   --  Signed deflection that controller and mixer read.
   function Stick_Deflection (S : State; C : Config; A : Axis) return Float is
     (if C.Receiver.Smoothing then S.Deflection_Smoothed (A) else S.Deflection (A))
     with Post => Stick_Deflection'Result in -1.0 .. 1.0;

end Adaflight.RC_Command;
