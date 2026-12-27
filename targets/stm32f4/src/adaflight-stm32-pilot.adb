with Adaflight.RC_Debug;
with Adaflight.Arming_Debug;
with Adaflight.STM32.Debug_Values;
with Adaflight.Launch_Debug;
with Adaflight.STM32.Radio;
with Adaflight.Board;
with Adaflight.Build_Features;
with Adaflight.Plan_Build;
with Adaflight.Config_Runtime;
with Adaflight.DShot_Command;
with Adaflight.Vectors;
with Adaflight.STM32.DShot_Output;
package body Adaflight.STM32.Pilot is
   use type Interfaces.Unsigned_8;
   Arm          : Adaflight.Arming.State;
   Arm_Settings : Adaflight.Arming.Settings;
   M            : Adaflight.Modes.State;
   Conds        : Adaflight.Modes.Conditions;
   RC           : Adaflight.RC_Command.State;
   RC_Config    : Adaflight.RC_Command.Config;
   Runtime      : aliased Adaflight.PID_Config.Runtime;
   PID          : aliased Adaflight.PID_Profile.Profile;
   Mode         : Adaflight.Mixer_Init.Mixer_Mode := Adaflight.Mixer_Init.Quad_X;
   Launch_Set   : Adaflight.Wing_Launch.Settings;
   --  The position controller's yaw from its last run, and the stick
   --  deadband that hands the yaw back to the pilot.
   AP_Yaw_Held  : Boolean := False;
   AP_Yaw_Rate  : Float range -1_000.0 .. 1_000.0 := 0.0;
   AP_Deadband  : Natural range 0 .. 500 := 50;

   --  The selected PID and rate profiles, within their four.
   function Profile_Index (Setting : Interfaces.Unsigned_8) return Natural is
     (Natural'Min (3, Natural (Setting)));

   --  The mode activation conditions, without launch control's in a wing
   --  build, which has no launch control.
   function Built_Conditions (Config : Adaflight.Config_Groups.Configuration) return Adaflight.Modes.Conditions is
      C : Adaflight.Modes.Conditions := Adaflight.Config_Runtime.Conditions_Of (Config.Mode_Activation_Conditions);
   begin
      if Adaflight.Build_Features.Wing then
         for Item of C loop
            if Adaflight.Modes."=" (Item.Mode, Adaflight.Modes.Launch_Control) then
               Item := Adaflight.Modes.Empty;
            end if;
         end loop;
      end if;
      return C;
   end Built_Conditions;

   procedure Configure (Config : Adaflight.Config_Groups.Configuration; Runtime_Features : Interfaces.Unsigned_32;
                        F : Facts) is
      P : constant Natural := Profile_Index (Config.System_Config.Pid_Profile_Index);
      R : constant Natural := Profile_Index (Config.System_Config.Active_Rate_Profile);
      Sample : constant Adaflight.PID_Config.Loop_Time_Us :=
        Adaflight.PID_Config.Loop_Time_Us'Max (100, Adaflight.PID_Config.Loop_Time_Us'Min (100_000, F.Sample_Time_Us));
      Loop_Time : constant Adaflight.PID_Config.Loop_Time_Us :=
        Adaflight.PID_Config.Loop_Time_Us'Min (100_000, Sample * F.Loop_Ratio);
   begin
      Conds := Built_Conditions (Config);
      Arm_Settings := Adaflight.Config_Runtime.Arming_Settings_Of
        (Config.Arming_Config, Config.System_Config, Config.Rx_Config, Config.Flight3_D_Config,
         Config.Mixer_Config, Config.Pid_Config, Config.Scheduler_Config, Config.Motor_Config,
         Config.Failsafe_Config, Config.Gps_Rescue_Config, Config.Pid_Profiles (P), Runtime_Features, F.Sensors);
      Arm_Settings.Camera_Control := Adaflight.Board.Camera_Control_Tag /= 0;
      Arm_Settings.Flight_Plan :=
        Adaflight.Plan_Build.Enabled and then Adaflight.Build_Features.GPS and then not Adaflight.Build_Features.Wing;
      Arm_Settings.Rescue_Plan := Arm_Settings.Flight_Plan;
      if Adaflight.Build_Features.Wing then
         Arm_Settings.Runaway_Prevention := False;
         Arm_Settings.Launch_Wing := True;
         Arm_Settings.Altitude_Control := False;
         Arm_Settings.Position_Control := False;
         Arm_Settings.Heading_Control := False;
         Arm_Settings.Rescue_Available := False;
      end if;
      declare
         L : Adaflight.Config_Groups.Launch_Wing_Config_Record renames Config.Launch_Wing_Config;
      begin
         Launch_Set :=
           (Climb_Angle_Deg => L.Climb_Angle_Deg, Max_Angle_Deg => L.Max_Angle_Deg,
            Detect_Accel_Decig => L.Detect_Accel_Decig, Detect_Velocity_Cms => L.Detect_Velocity_Cm_S,
            Detect_Time_Ms => L.Detect_Time_Ms, Idle_Throttle_Percent => L.Idle_Throttle_Percent,
            Idle_Delay_Ms => L.Idle_Delay_Ms, Throttle_Percent => L.Throttle_Percent,
            Motor_Delay_Ms => L.Motor_Delay_Ms, Spinup_Time_Ms => L.Spinup_Time_Ms, Min_Time_Ms => L.Min_Time_Ms,
            Timeout_Ms => L.Timeout_Ms, Max_Altitude_M => L.Max_Altitude_M, End_Time_Ms => L.End_Time_Ms,
            Abort_Deadband_Percent => L.Abort_Deadband_Percent, Abort_Angle_Deg => L.Abort_Angle_Deg);
      end;
      RC_Config := Adaflight.Config_Runtime.RC_Config_Of
        (Config.Rx_Config, Config.Rc_Controls_Config, Config.Control_Rate_Profiles (R), Config.Pid_Config, Sample,
         Config.Flight3_D_Config, Runtime_Features);
      Adaflight.RC_Command.Set_Stick_Scales (RC, RC_Config);
      PID := Adaflight.Config_Runtime.PID_Profile_Of (Config.Pid_Profiles (P));
      AP_Deadband := Natural'Min (500, Natural (Config.Autopilot_Config.Stick_Deadband));
      if Config.Mixer_Config.Mixer_Mode in
           1 .. Adaflight.Mixer_Init.Mixer_Mode'Pos (Adaflight.Mixer_Init.Mixer_Mode'Last) + 1
      then
         Mode := Adaflight.Mixer_Init.Mixer_Mode'Val (Config.Mixer_Config.Mixer_Mode - 1);
      end if;
      Adaflight.PID_Config.Configure
        (Runtime, PID, Loop_Time, Has_Acc => F.Sensors.Acc, Serial_Rx_Is_CRSF => F.CRSF,
         Wing => (if Adaflight.Build_Features.Wing
                  then (Build => True, Fixed_Wing => Adaflight.Mixer_Init.Is_Fixed_Wing (Mode),
                        Motor_KV => Natural (Config.Motor_Config.Kv))
                  else Adaflight.PID_Config.No_Wing));
      Adaflight.STM32.DShot_Output.Set_Loop_Time (Adaflight.DShot_Command.Loop_Time_Us (Loop_Time));
   end Configure;

   procedure Init is
   begin
      Adaflight.Arming.Init (Arm, Arm_Settings, Conds);
      M := (others => <>);
      Adaflight.Modes.Analyze (M, Conds);
   end Init;

   procedure Reload_RC_Commands is
   begin
      Adaflight.RC_Command.Reload (RC, RC_Config, Runtime);
   end Reload_RC_Commands;

   procedure Reload_Modes (Config : Adaflight.Config_Groups.Configuration) is
   begin
      Conds := Built_Conditions (Config);
      Adaflight.Modes.Analyze (M, Conds);
   end Reload_Modes;

   procedure Receiver_Pass
     (Failsafe_Monitoring : Boolean; PID_Sums : Adaflight.Arming.Axis_Sums;
      Channels : Adaflight.RC_Command.Channel_Values; Now_Us : Time_Us; Step : in out Adaflight.Arming.Outputs) is
   begin
      Adaflight.Arming.Process_Rx
        (Arm, Arm_Settings, M, Failsafe_Monitoring, PID_Sums, Deflections, Channels, Now_Us, Step);
      Adaflight.Arming_Debug.Record_Runaway_Rx (Adaflight.STM32.Debug_Values.State, Arm);
   end Receiver_Pass;

   function May_Arm return Boolean is (Adaflight.Arming.May_Arm (Arm, Arm_Settings));

   procedure Modes_Pass
     (Sensed : Adaflight.Arming.Inputs; Ready : Adaflight.Arming.Readiness;
      Channels : Adaflight.RC_Command.Channel_Values; Aux : Adaflight.Modes.Aux_Values; Now_Us : Time_Us;
      Delta_Us : Natural; Step : in out Adaflight.Arming.Outputs) is
   begin
      Adaflight.Arming.Process_Rx_Modes
        (Arm, Arm_Settings, M, Conds, Aux, Sensed, Ready, Channels, Now_Us, Delta_Us, Step);
   end Modes_Pass;

   procedure Update_Commands
     (Channels : Adaflight.RC_Command.Channel_Values; Inp : Adaflight.RC_Command.Command_Inputs;
      Att : in out Adaflight.Attitude.State)
   is
      use Adaflight.Arming;
      Level_Or_Hold : constant Boolean :=
        Arm.Flight_Modes (Angle_Mode) or else Arm.Flight_Modes (Alt_Hold_Mode) or else Arm.Flight_Modes (Pos_Hold_Mode)
        or else Arm.Flight_Modes (Horizon_Mode) or else Arm.Flight_Modes (GPS_Rescue_Mode);
   begin
      Adaflight.RC_Command.Update_Commands (RC, RC_Config, Channels, Inp);
      if Arm.Flight_Modes (Headfree_Mode) then
         declare
            Stick : Adaflight.Vectors.Vector3 := Adaflight.RC_Command.Headfree_Vector (RC, Level_Or_Hold);
         begin
            Adaflight.Attitude.Headfree_To_Body (Att, Stick);
            Adaflight.RC_Command.Apply_Headfree (RC, Stick, Level_Or_Hold);
         end;
      end if;
   end Update_Commands;

   procedure Update_Status
     (Ready : Adaflight.Arming.Readiness; Channels : Adaflight.RC_Command.Channel_Values; Now_Us : Time_Us;
      Step : in out Adaflight.Arming.Outputs) is
   begin
      Adaflight.Arming.Update_Status (Arm, Arm_Settings, M, Conds, Ready, Channels, Now_Us, Step);
   end Update_Status;

   procedure Update_Refresh_Rate (Now_Us : Time_Us; Receiving : Boolean; Frame_Time_Us : Time_Us) is
   begin
      Adaflight.RC_Command.Update_Refresh_Rate (RC, Now_Us, Receiving, Frame_Time_Us);
   end Update_Refresh_Rate;

   procedure Disarm
     (Reason : Adaflight.Arming.Disarm_Reason; Now_Us : Time_Us; Step : in out Adaflight.Arming.Outputs) is
   begin
      Adaflight.Arming.Disarm (Arm, Arm_Settings, M, Reason, Now_Us, Step);
   end Disarm;

   procedure Set_Failsafe_Mode (On : Boolean; Changed : out Boolean) is
   begin
      Changed := Arm.Flight_Modes (Adaflight.Arming.Failsafe_Mode) /= On;
      Arm.Flight_Modes (Adaflight.Arming.Failsafe_Mode) := On;
   end Set_Failsafe_Mode;

   --  The RC processing with the autopilot's yaw while the controller holds
   --  it in a mode it serves, the modes read now, not at the controller's run.
   procedure Process_Commands is
      use Adaflight.Arming;
      Served : constant Boolean :=
        Arm.Flight_Modes (Autopilot_Mode) or else Arm.Flight_Modes (Pos_Hold_Mode)
        or else Arm.Flight_Modes (Mag_Mode) or else Arm.Flight_Modes (GPS_Rescue_Mode);
   begin
      Adaflight.RC_Command.Process
        (RC, RC_Config, Runtime, Arm.Flight_Modes (Horizon_Mode),
         (Active => AP_Yaw_Held and then Served, Rate_Dps => AP_Yaw_Rate, Deadband => AP_Deadband),
         Camera_Mix => Box_Active (Adaflight.Modes.FPV_Angle_Mix) and then not Arm.Flight_Modes (Headfree_Mode));
      if Adaflight.STM32.Debug_Values.Recording then
         Adaflight.RC_Debug.Record_Pass
           (Adaflight.STM32.Debug_Values.State, RC, Adaflight.STM32.Debug_Values.Axis,
            Natural'Min (100, Natural (Adaflight.STM32.Radio.Link_Quality_Percent)),
            Adaflight.STM32.Radio.Receiving);
      end if;
   end Process_Commands;

   procedure Set_Autopilot_Yaw (Held : Boolean; Rate_Dps : Float) is
   begin
      AP_Yaw_Held := Held;
      AP_Yaw_Rate := Float'Max (-1_000.0, Float'Min (1_000.0, Rate_Dps));
   end Set_Autopilot_Yaw;

   procedure Reset_Yaw is
   begin
      RC.Command (Adaflight.Axes.Axis'Pos (Adaflight.Axes.Yaw)) := 0.0;
      RC.Setpoint_Rate (Adaflight.Axes.Yaw) := 0.0;
   end Reset_Yaw;

   procedure Runaway_Check
     (PID_Sums : Adaflight.Arming.Axis_Sums; Gyro_Abs_Dps : Adaflight.Arming.Axis_Rates_Dps;
      Channels : Adaflight.RC_Command.Channel_Values; Now_Us : Time_Us; Step : in out Adaflight.Arming.Outputs) is
   begin
      Adaflight.Arming.Process_PID_Loop (Arm, Arm_Settings, M, PID_Sums, Gyro_Abs_Dps, Channels, Now_Us, Step);
      if Adaflight.STM32.Debug_Values.Recording then
         Adaflight.Arming_Debug.Record_Runaway_Loop (Adaflight.STM32.Debug_Values.State, Arm);
      end if;
   end Runaway_Check;

   function Loop_Runtime return Runtime_View is (Runtime'Access);

   function Profile return Profile_View is (PID'Access);

   function Mixer_Mode return Adaflight.Mixer_Init.Mixer_Mode is (Mode);

   function Sticks_Arm return Boolean is (Arm.Sticks_Arm);

   function Throttle_Raised return Boolean is (Arm.Throttle_Raised);

   function Crash_Flip_Active return Boolean is (Arm.Crash_Flip_Active);

   function Launch_Control_Active return Boolean is (Adaflight.Arming.Launch_Control_Active (Arm));

   procedure Launch_Update
     (Inp : Adaflight.Wing_Launch.Inputs; Angle_Roll, Angle_Pitch : in out Adaflight.Wing_Launch.Angle_Deg) is
   begin
      Adaflight.Wing_Launch.Update (Arm.Wing, Launch_Set, Inp, Angle_Roll, Angle_Pitch);
      Adaflight.Launch_Debug.Record_Pass (Adaflight.STM32.Debug_Values.State, Arm.Wing);
   end Launch_Update;

   function Launch return Adaflight.Wing_Launch.Launch is (Arm.Wing);

   function Airmode_Enabled return Boolean is (M.Airmode_Enabled);

   function PID_Audio_Present return Boolean is
     (Adaflight.Modes.Condition_Present (Conds, Adaflight.Modes.PID_Audio));

   function Setpoint_Rate (A : Adaflight.Axes.Axis) return Float is
     (Adaflight.RC_Command.Setpoint_Rate (RC, RC_Config, A));

   function Feedforward (A : Adaflight.Axes.Axis) return Float is (Adaflight.RC_Command.Feedforward (RC, RC_Config, A));

   function Deflection (A : Adaflight.Axes.Axis) return Stick_Deflection is
     (Adaflight.RC_Command.Stick_Deflection (RC, RC_Config, A));

   function Deflection_Abs (A : Adaflight.Axes.Axis) return Stick_Magnitude is (RC.Deflection_Abs (A));

   function Max_Deflection_Abs return Stick_Magnitude is (RC.Max_Deflection_Abs);

   function Max_Rate (A : Adaflight.Axes.Axis) return Float is (RC.Max_Rate (A));

   function Throttle_Command return Float is (RC.Command (Adaflight.RC_Command.Throttle_Channel));

   function Motors_Reversed return Boolean is (RC.Motors_Reversed);

   function Throttle_Low (Channels : Adaflight.RC_Command.Channel_Values) return Boolean is
     (Adaflight.Arming."=" (Adaflight.Arming.Throttle_Status
                              (Arm_Settings, Channels, Adaflight.Modes.Is_Active (M, Adaflight.Modes.Three_D)),
                            Adaflight.Arming.Throttle_Low));

   function Throttle_Percent (Channels : Adaflight.RC_Command.Channel_Values) return Integer is
     (Adaflight.Arming.Throttle_Percent
        (Arm_Settings, Channels, Adaflight.Modes.Is_Active (M, Adaflight.Modes.Three_D)));

   procedure Set_Mode_Override (B : Adaflight.Modes.Box; Enabled : Boolean) is
   begin
      Adaflight.Arming.Set_Mode_Override (Arm, B, Enabled);
   end Set_Mode_Override;

   procedure Clear_Mode_Overrides is
   begin
      Adaflight.Arming.Clear_Mode_Overrides (Arm);
   end Clear_Mode_Overrides;

   procedure Set_Reason (Reason : Adaflight.Arming.Disable_Reason; On : Boolean) is
   begin
      Arm.Disabled (Reason) := On;
   end Set_Reason;

   procedure Pause_Runaway_Check (Paused : Boolean) is
   begin
      Arm.Runaway_Paused := Paused;
   end Pause_Runaway_Check;

   procedure Take_Hold_Settings
     (R : Adaflight.Config_Groups.Gps_Rescue_Record; A : Adaflight.Config_Groups.Autopilot_Config_Record)
   is
   begin
      AP_Deadband := Natural'Min (500, Natural (A.Stick_Deadband));
      Arm_Settings.Rescue_Arming_Without_Fix := R.Allow_Arming_Without_Fix /= 0;
      Arm_Settings.Rescue_Min_Sats := Natural (R.Min_Sats);
   end Take_Hold_Settings;

   function Armed return Boolean is (Arm.Armed);

   function Was_Ever_Armed return Boolean is (Arm.Was_Ever_Armed);

   function Last_Disarm_Us return Time_Us is (Arm.Last_Disarm_Us);

   function Trying_To_Arm return Boolean is (Adaflight.Arming.Trying_To_Arm (Arm));

   function Disabled return Adaflight.Arming.Disable_Set is (Arm.Disabled);

   function Reason_Active (Reason : Adaflight.Arming.Disable_Reason) return Boolean is (Arm.Disabled (Reason));

   function Arming_Disabled return Boolean is (Adaflight.Arming.Arming_Disabled (Arm));

   function Flight_Modes return Adaflight.Arming.Mode_Set is (Arm.Flight_Modes);

   function Active_Boxes return Adaflight.Modes.Mask is (M.Active_Mask);

   function Box_Active (B : Adaflight.Modes.Box) return Boolean is (Adaflight.Modes.Is_Active (M, B));

   function Box_Configured (B : Adaflight.Modes.Box) return Boolean is (Adaflight.Modes.Condition_Present (Conds, B));

   function Heading_Hold_Configured return Boolean is
     (Arm_Settings.Heading_Control and then Box_Configured (Adaflight.Modes.Mag));

   function Command (Ch : Adaflight.RC_Command.Channel) return Float is (RC.Command (Ch));

   function Last_Disarm_Reason return Adaflight.Arming.Disarm_Reason is (Arm.Last_Disarm_Reason);

   function Setpoint_Cutoff_Hz return Natural is (RC.Setpoint_Cutoff_Hz);

   function Throttle_Cutoff_Hz return Natural is (RC.Throttle_Cutoff_Hz);

   function RX_Rate_Hz return Float is (RC.Smoothed_Rate_Hz);

   function Current_RX_Rate_Hz return Float is (RC.Current_Rate_Hz);

   function RX_Rate_Valid return Boolean is (RC.Rate_Valid);

   function Deflections return Adaflight.Arming.Axis_Deflections is
   begin
      return Adaflight.Arming.Axis_Deflections (RC.Deflection_Abs);
   end Deflections;
end Adaflight.STM32.Pilot;
