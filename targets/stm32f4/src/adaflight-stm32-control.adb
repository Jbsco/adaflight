with Adaflight.Debug;
with Adaflight.PID_Debug;
with Adaflight.STM32.Debug_Values;
with Adaflight.Config_Fix;
with Adaflight.Config_Runtime;
with Adaflight.DShot;
with Adaflight.DShot_Debug;
with Adaflight.Gyro_Filters;
with Adaflight.Main_Loop;
with Adaflight.Mixer_Debug;
with Adaflight.Mixer_Init;
with Adaflight.Modes;
with Adaflight.STM32.Blackbox;
with Adaflight.STM32.DShot_Output;
with Adaflight.STM32.GPS;
with Adaflight.STM32.Limits; use Adaflight.STM32.Limits;
with Adaflight.STM32.Motors;
with Adaflight.STM32.Pilot;
with Adaflight.STM32.Radio;
with Adaflight.STM32.Servos;
with Adaflight.STM32.Time;
with Adaflight.Build_Features;
package body Adaflight.STM32.Control is
   use type Interfaces.Unsigned_32;

   Controller_Us_Last      : Interfaces.Unsigned_32 := 0;
   Motor_Start_Us          : Interfaces.Unsigned_32 := 0;
   Previous_Motor_Start_Us : Interfaces.Unsigned_32 := 0;
   Motor_Us_Last           : Interfaces.Unsigned_32 := 0;
   Motor_Interval_Last     : Interfaces.Unsigned_32 := 0;
   Subprocess_Us_Last      : Interfaces.Unsigned_32 := 0;

   function Controller_Us return Interfaces.Unsigned_32 is (Controller_Us_Last);
   function Motor_Us return Interfaces.Unsigned_32 is (Motor_Us_Last);
   function Subprocess_Us return Interfaces.Unsigned_32 is (Subprocess_Us_Last);
   function Motor_Interval_Us return Interfaces.Unsigned_32 is (Motor_Interval_Last);
   Ctl          : Adaflight.PID_Controller.State;
   Mix          : Adaflight.Mixer.State;
   Mix_Config   : Adaflight.Mixer.Config;
   Disarmed     : Adaflight.Mixer.Motor_Outputs := (others => 0.0);
   Iterm_Reset  : Boolean := True;
   Anti_Gravity : Boolean := False;
   Current      : Inputs renames Next;
   Sums         : Adaflight.Arming.Axis_Sums := (others => 0.0);
   Rates        : Adaflight.Arming.Axis_Rates_Dps := (others => 0);
   Channels     : Adaflight.RC_Command.Channel_Values := (others => 1_500.0);
   Step_Changed : Boolean := False;
   --  The mixer's last tuning of the dynamic lowpass filters.
   Tuned_Us     : Interfaces.Unsigned_32 := 0;
   Servo_Settings : Adaflight.Servo_Mixer.Settings;
   Servo_State    : Adaflight.Servo_Mixer.State;

   --  The selected profiles, within their four and three.
   function Index_Of (Setting : Interfaces.Unsigned_8; Last : Natural) return Natural is
     (Natural'Min (Last, Natural (Setting)));

   procedure Reload (Config : Adaflight.Config_Groups.Configuration; Runtime_Features : Interfaces.Unsigned_32;
                     Again : Loop_Parts; Battery_Voltage : Interfaces.Unsigned_16) is
      Options : constant Adaflight.Mixer_Init.Options := (others => <>);
      P       : constant Natural := Index_Of (Config.System_Config.Pid_Profile_Index, 3);
      R       : constant Natural := Index_Of (Config.System_Config.Active_Rate_Profile, 3);
      B       : constant Natural := Index_Of (Config.System_Config.Active_Battery_Profile, 2);
   begin
      Mix_Config := Adaflight.Config_Runtime.Mixer_Config_Of
        (Config.Mixer_Config, Config.Motor_Config, Config.Flight3_D_Config, Config.Rx_Config,
         Config.Control_Rate_Profiles (R), Config.Pid_Profiles (P), Config.Battery_Profiles (B),
         Config.Custom_Motor_Mixer, Runtime_Features, Options);
      if Again.Chirp_Series then
         Adaflight.PID_Controller.Restart_Chirp_Series (Ctl);
      end if;
      if Again.Filters then
         Adaflight.PID_Controller.Restart_Filters
           (Ctl, Adaflight.STM32.Pilot.Profile.all, Adaflight.STM32.Pilot.Loop_Runtime.all);
         --  The mixer's next update tunes the dynamic lowpass filters again.
         Mix.Dyn_LPF_Previous_Step := -1;
      else
         Adaflight.PID_Controller.Set_Relax_Cutoff (Ctl, Adaflight.STM32.Pilot.Loop_Runtime.all);
      end if;
      if Again.RPM_Limiter then
         Adaflight.Mixer.Init_RPM_Limiter (Mix, Mix_Config, Adaflight.STM32.Pilot.Loop_Runtime.all, Battery_Voltage);
      end if;
      Adaflight.Mixer.Init_Dyn_Idle
        (Mix, Mix_Config, Adaflight.STM32.Pilot.Loop_Runtime.all, Adaflight.STM32.Pilot.Profile.all,
         DShot_Telemetry => Adaflight.STM32.Motors.Telemetry_Configured (Config), Motor_Idle => Natural'Min (2_000, Natural (Config.Motor_Config.Motor_Idle)));
   end Reload;

   procedure Set_Servo_Config (Config : Adaflight.Config_Groups.Configuration) is
      use type Interfaces.Unsigned_8;
   begin
      Servo_Settings.Params := Config.Servo_Params;
      Servo_Settings.Lowpass_Hz := Config.Servo_Config.Servo_Lowpass_Freq;
      Servo_Settings.Tri_Unarmed := Config.Servo_Config.Tri_Unarmed_Servo /= 0;
      Servo_Settings.Forward_Start := Natural (Config.Servo_Config.Channel_Forwarding_Start_Channel);
      Servo_Settings.Mixed_Tilt := Config.Gimbal_Config.Mode = 1;
      Servo_Settings.Mid_RC :=
        Interfaces.Unsigned_16'Max (1_200, Interfaces.Unsigned_16'Min (1_700, Config.Rx_Config.Midrc));
      Servo_Settings.Max_Aux_Channel := Natural (Config.Rx_Config.Max_Aux_Channel);
   end Set_Servo_Config;

   procedure Init_Servos
     (Config : Adaflight.Config_Groups.Configuration; Runtime_Features : Interfaces.Unsigned_32;
      Channel_Count : Natural; Loop_Time_Us : Positive)
   is
      Servo_Tilt         : constant Interfaces.Unsigned_32 := 16#0000_0020#;
      Channel_Forwarding : constant Interfaces.Unsigned_32 := 16#0010_0000#;
   begin
      if not Adaflight.Build_Features.Servos then
         return;
      end if;
      Servo_Settings.Mode := Adaflight.STM32.Pilot.Mixer_Mode;
      Servo_Settings.Options := (others => <>);
      Servo_Settings.Servo_Tilt := (Runtime_Features and Servo_Tilt) /= 0;
      Servo_Settings.Channel_Forwarding := (Runtime_Features and Channel_Forwarding) /= 0;
      Servo_Settings.Three_D := (Runtime_Features and Adaflight.Config_Fix.Feature_3D) /= 0;
      Servo_Settings.Custom_Rules := Config.Custom_Servo_Mixers;
      Servo_Settings.Channel_Count := Natural'Min (Adaflight.Servo_Mixer.Max_Channels, Channel_Count);
      Set_Servo_Config (Config);
      Adaflight.Servo_Mixer.Init (Servo_State, Servo_Settings, Float (Loop_Time_Us) * 1.0E-6);
      if Servo_State.Uses_Servos then
         Adaflight.STM32.Servos.Init (Config);
      end if;
   end Init_Servos;

   procedure Load_Servo_Rules (Rules : Adaflight.Config_Groups.Servo_Mixer_Record_List_16) is
   begin
      if Adaflight.Build_Features.Servos then
         Adaflight.Servo_Mixer.Load_Custom_Rules (Servo_State, Rules);
      end if;
   end Load_Servo_Rules;

   function Uses_Servos return Boolean is (Servo_State.Uses_Servos);

   function Servo (Index : Adaflight.Servo_Mixer.Servo_Index) return Interfaces.Integer_16 is
     (Servo_State.Servo (Index));

   procedure Set_Stabilisation (Enabled : Boolean; Iterm_Reset : Boolean) is
   begin
      Control.Iterm_Reset := Iterm_Reset;
      Adaflight.PID_Controller.Set_Stabilisation (Ctl, Enabled);
   end Set_Stabilisation;

   procedure Set_Anti_Gravity (Enabled : Boolean) is
   begin
      Anti_Gravity := Enabled;
   end Set_Anti_Gravity;

   function Anti_Gravity_Active return Boolean is
     (Adaflight.PID_Controller.Anti_Gravity_Active (Ctl, Adaflight.STM32.Pilot.Loop_Runtime.all));

   procedure Set_Acro_Trainer (Enabled : Boolean) is
   begin
      Adaflight.PID_Controller.Set_Acro_Trainer_State (Ctl, Enabled);
   end Set_Acro_Trainer;

   procedure Acro_Trainer_Init is
   begin
      Adaflight.PID_Controller.Acro_Trainer_Init (Ctl);
   end Acro_Trainer_Init;

   function Chirp_Finished return Boolean is (Adaflight.PID_Controller.Chirp_Finished (Ctl));
   function Chirp_Axis return Natural is (Adaflight.Axes.Axis'Pos (Adaflight.PID_Controller.Chirp_Axis_Of (Ctl)));
   function Chirp_Repeat_Total return Natural is
     (Adaflight.PID_Controller.Chirp_Repeat_Total (Adaflight.STM32.Pilot.Loop_Runtime.all));
   function Chirp_Repeat_Current return Natural is
     (Natural'Max (0, Adaflight.PID_Controller.Chirp_Repeat_Current (Ctl, Adaflight.STM32.Pilot.Loop_Runtime.all)));
   function Chirp_Series_Finished return Boolean is (Adaflight.PID_Controller.Chirp_Series_Finished (Ctl));

   procedure Nothing is null;

   --  The wing launch's pass, over the autopilot's angle targets the level
   --  controller reads, as upstream's launch writes them.
   --  A wing build's autopilot angle targets, which only the launch writes
   --  and which stay between passes.
   Wing_Angles : Adaflight.PID_Controller.Autopilot_Angles := (others => 0.0);

   procedure Run_Launch is
      Roll  : Adaflight.Wing_Launch.Angle_Deg := Wing_Angles (Adaflight.Axes.Roll);
      Pitch : Adaflight.Wing_Launch.Angle_Deg := Wing_Angles (Adaflight.Axes.Pitch);
   begin
      Current.Launch.Launch_Mode := Adaflight.STM32.Pilot.Flight_Modes (Adaflight.Arming.Launch_Mode);
      Adaflight.STM32.Pilot.Launch_Update (Current.Launch, Roll, Pitch);
      Wing_Angles := (Adaflight.Axes.Roll => Roll, Adaflight.Axes.Pitch => Pitch);
      Current.Autopilot_Angles := Wing_Angles;
   end Run_Launch;

   --  The controller's loop over the rates, the RC command's setpoints and
   --  feedforward, the modes and the attitude.
   --  PID task's two largest steps run from STM32F7 instruction tightly coupled memory.
   procedure Run_Controller;
   pragma Linker_Section (Run_Controller, ".itcm_text");
   procedure Run_Controller is
      Timed : constant Boolean :=
        Adaflight.Debug.Selected (Adaflight.STM32.Debug_Values.State, Adaflight.Debug.PID_Loop);
      Controller_Start : constant Interfaces.Unsigned_32 := (if Timed then Adaflight.STM32.Time.Micros else 0);
      Inp   : Adaflight.PID_Controller.Inputs;
      Modes : constant Adaflight.Arming.Mode_Set := Adaflight.STM32.Pilot.Flight_Modes;
   begin
      Inp.Gyro := Current.Gyro;
      for A in Adaflight.Axes.Axis loop
         Inp.Setpoint (A) := Within
           (Adaflight.STM32.Pilot.Setpoint_Rate (A), -Adaflight.PID_Controller.Rate_Bound,
            Adaflight.PID_Controller.Rate_Bound);
         Inp.Feedforward (A) := Within
           (Adaflight.STM32.Pilot.Feedforward (A), -Adaflight.PID_Controller.Rate_Bound,
            Adaflight.PID_Controller.Rate_Bound);
         Inp.Max_RC_Rate (A) := Within (Adaflight.STM32.Pilot.Max_Rate (A), 0.5, 2_000.0);
      end loop;
      Inp.Anti_Gravity_Enabled := Anti_Gravity;
      Inp.Zero_Throttle_Iterm_Reset := Iterm_Reset;
      Inp.Angle_Mode := Modes (Adaflight.Arming.Angle_Mode);
      Inp.Horizon_Mode := Modes (Adaflight.Arming.Horizon_Mode);
      Inp.Chirp_Mode := Modes (Adaflight.Arming.Chirp_Mode);
      Inp.Attitude := Current.Attitude;
      Inp.Trims := Current.Trims;
      for A in Adaflight.PID_Controller.Level_Axis loop
         Inp.Deflection (A) := Adaflight.STM32.Pilot.Deflection (A);
      end loop;
      Inp.Now_Us := Current.Now_Us;
      Inp.Armed := Current.Armed;
      Inp.Acc_Present := Current.Acc_Present;
      Inp.Gyro_Overflow := Current.Gyro_Overflow;
      Inp.Motor_Mix_Range := Mix.Mix_Range;
      Inp.Launch_Control_Active := Adaflight.STM32.Pilot.Launch_Control_Active;
      Inp.Yaw_Deflection := Adaflight.STM32.Pilot.Deflection (Adaflight.Axes.Yaw);
      Inp.Yaw_Spin_Detected := Current.Yaw_Spin;
      Inp.Throttle_Raised := Adaflight.STM32.Pilot.Throttle_Raised;
      Inp.Max_Deflection := Adaflight.STM32.Pilot.Max_Deflection_Abs;
      Inp.RC_Throttle := Mix.RC_Throttle;
      Inp.Jerk_Magnitude := Within (Current.Jerk_Magnitude, 0.0, 1.0e30);
      Inp.Passthru_Mode := Modes (Adaflight.Arming.Passthru_Mode);
      Inp.Alt_Hold_Mode := Modes (Adaflight.Arming.Alt_Hold_Mode);
      Inp.Pos_Hold_Mode := Modes (Adaflight.Arming.Pos_Hold_Mode);
      Inp.GPS_Rescue_Mode := Modes (Adaflight.Arming.GPS_Rescue_Mode);
      Inp.Autopilot_Angle := Current.Autopilot_Angles;
      Inp.Autopilot_Max_Angle := Current.Autopilot_Max_Angle;
      Inp.Autopilot_In_Control := Current.Autopilot_Control;
      Inp.Below_Landing_Altitude := Current.Below_Landing;
      Inp.Launch_Mode := Modes (Adaflight.Arming.Launch_Mode);
      Inp.Launch_Handover := Adaflight.STM32.Pilot.Launch.Handover;
      Adaflight.PID_Controller.Update
        (Ctl, Adaflight.STM32.Pilot.Loop_Runtime.all, Adaflight.STM32.Pilot.Profile.all, Inp);
      if Ctl.Crash_Disarm_Requested then
         Adaflight.STM32.Pilot.Set_Reason (Adaflight.Arming.Crash_Disarm, True);
         Step_Written := True;
         Adaflight.STM32.Pilot.Disarm (Adaflight.Arming.Crash_Protection, Adaflight.STM32.Time.Micros, Step);
      end if;
      if Ctl.Landing_Disarm_Requested then
         Adaflight.STM32.Pilot.Set_Reason (Adaflight.Arming.Arm_Switch, True);
         if Adaflight.STM32.Pilot.Armed then
            Step_Written := True;
            Adaflight.STM32.Pilot.Disarm (Adaflight.Arming.Landing, Adaflight.STM32.Time.Micros, Step);
         end if;
      end if;
      if Adaflight.STM32.Debug_Values.Recording then
         Adaflight.PID_Debug.Record_Loop
           (Adaflight.STM32.Debug_Values.State, Ctl, Adaflight.STM32.Pilot.Loop_Runtime.all, Inp,
            Adaflight.STM32.Debug_Values.Axis);
      end if;
      if Timed then
         Controller_Us_Last := Adaflight.STM32.Time.Micros - Controller_Start;
      end if;
   end Run_Controller;

   --  The runaway check reads the sums and rates, and writes the step
   --  through a disarm, only while armed.
   procedure Runaway_Check is
      Was_Armed : constant Boolean := Adaflight.STM32.Pilot.Armed;
   begin
      if Was_Armed then
         Sums := PID_Sums;
         for A in Adaflight.Axes.Axis loop
            Rates (A) := Adaflight.Gyro_Filters.Abs_Rate_Dps (Current.Gyro (A));
         end loop;
      end if;
      Adaflight.STM32.Pilot.Runaway_Check (Sums, Rates, Channels, Current.Now_Us, Step);
      Current.Armed := Adaflight.STM32.Pilot.Armed;
      if Was_Armed and then not Current.Armed then
         Step_Written := True;
      end if;
   end Runaway_Check;

   --  The mixer's loop over the throttle, the arming and the modes, the
   --  stick deflections, the rates, the tilt and the attitude, with the
   --  autopilot's throttle under altitude hold or the GPS rescue. An EZ
   --  landing mixer also takes the GPS speed. The throttle step is noted for
   --  the gyro's dynamic lowpass.
   procedure Run_Mixer;
   pragma Linker_Section (Run_Mixer, ".itcm_text");
   procedure Run_Mixer is
      use type Adaflight.Mixer.Mixer_Kind;
      Inp   : Adaflight.Mixer.Inputs;
      Modes : constant Adaflight.Arming.Mode_Set := Adaflight.STM32.Pilot.Flight_Modes;
   begin
      if Adaflight.Debug.Selected (Adaflight.STM32.Debug_Values.State, Adaflight.Debug.Cycle_Time) then
         Motor_Start_Us := Adaflight.STM32.Time.Micros;
         Motor_Interval_Last := Motor_Start_Us - Previous_Motor_Start_Us;
         Previous_Motor_Start_Us := Motor_Start_Us;
      elsif Adaflight.Debug.Selected (Adaflight.STM32.Debug_Values.State, Adaflight.Debug.PID_Loop) then
         Motor_Start_Us := Adaflight.STM32.Time.Micros;
      end if;
      Inp.RC_Throttle := Within (Adaflight.STM32.Pilot.Throttle_Command, 1_000.0, 2_000.0);
      Inp.RC_Data_Throttle := Current.RC_Data_Throttle;
      Inp.Box_3D := Current.Box_3D;
      Inp.Motors_Reversed := Adaflight.STM32.Pilot.Motors_Reversed;
      Inp.Throttle_Angle_Correction := Integer'Max (-1_000, Integer'Min (1_000, Current.Throttle_Correction));
      Inp.Time_Us := Current.Now_Us;
      Inp.Armed := Current.Armed;
      Inp.Airmode := Adaflight.STM32.Pilot.Airmode_Enabled;
      Inp.Failsafe := Current.Failsafe;
      Inp.Max_Deflection := Adaflight.STM32.Pilot.Max_Deflection_Abs;
      if Mix_Config.Kind = Adaflight.Mixer.Ez_Landing then
         Inp.Speed := Adaflight.STM32.GPS.Speed_3D_M_S;
      end if;
      Inp.Launch_Control_Active := Adaflight.STM32.Pilot.Launch_Control_Active;
      Inp.Yaw_Spin_Detected := Current.Yaw_Spin;
      Inp.Crash_Flip_Active := Adaflight.STM32.Pilot.Crash_Flip_Active;
      Inp.Alt_Hold_Mode := Modes (Adaflight.Arming.Alt_Hold_Mode);
      Inp.Pos_Hold_Mode := Modes (Adaflight.Arming.Pos_Hold_Mode);
      Inp.GPS_Rescue_Mode := Modes (Adaflight.Arming.GPS_Rescue_Mode);
      Inp.Autopilot_Throttle_Valid := True;
      Inp.Autopilot_Throttle := Current.Autopilot_Throttle;
      Inp.Launch_Mode := Modes (Adaflight.Arming.Launch_Mode);
      Inp.Launch_Throttle_Valid := Adaflight.Wing_Launch.Throttle_Valid (Adaflight.STM32.Pilot.Launch);
      Inp.Launch_Throttle := Within (Adaflight.STM32.Pilot.Launch.Throttle, 0.0, 1.0);
      Inp.Launch_Handover := Adaflight.STM32.Pilot.Launch.Handover;
      for A in Adaflight.Axes.Axis loop
         Inp.Deflection (A) := Adaflight.STM32.Pilot.Deflection (A);
         Inp.Deflection_Abs (A) := Adaflight.STM32.Pilot.Deflection_Abs (A);
      end loop;
      Inp.Gyro := Current.Gyro;
      Inp.Acc_Present := Current.Acc_Present;
      Inp.Cos_Tilt := Within (Current.Cos_Tilt, -1.0, 1.0);
      Inp.Attitude := Current.Attitude;
      Inp.Throttle_Raised := Adaflight.STM32.Pilot.Throttle_Raised;
      Inp.Battery_Voltage := Current.Battery_Voltage;
      Inp.Sag_Cell_Voltage := Current.Sag_Cell_Voltage;
      Inp.Battery_Voltage_Latest := Current.Battery_Latest;
      Inp.Motors_Enabled := Adaflight.STM32.Motors.Enabled;
      Inp.DShot_Telemetry := Adaflight.STM32.Motors.Telemetry_On;
      Inp.RPM_Average := Adaflight.STM32.DShot_Output.Rpm_Average;
      Inp.Min_Motor_Frequency :=
        (if Inp.DShot_Telemetry
         then Float'Max (0.0, Float'Min (1.0e6, Adaflight.STM32.DShot_Output.Min_Frequency)) else 0.0);
      for M in Inp.Motor_Enabled'Range loop
         Inp.Motor_Enabled (M) := Adaflight.STM32.Motors.Motor_Enabled (M);
      end loop;
      Adaflight.Mixer.Update
        (Mix, Mix_Config, Ctl, Adaflight.STM32.Pilot.Loop_Runtime.all, Adaflight.STM32.Pilot.Profile.all, Inp);
      if Adaflight.STM32.Debug_Values.Recording then
         Adaflight.Mixer_Debug.Record_Update (Adaflight.STM32.Debug_Values.State, Mix);
      end if;
      if not Inp.Armed then
         for M in 0 .. Mix_Config.Count - 1 loop
            Mix.Motors (M) := Disarmed (M);
         end loop;
      end if;
      Step_Changed := Mix.Dyn_LPF_Last_Update_Us /= Tuned_Us;
      Tuned_Us := Mix.Dyn_LPF_Last_Update_Us;
   end Run_Mixer;

   --  The mix's outputs to the motors.
   procedure Write_Motors is
   begin
      Adaflight.STM32.DShot_Output.Write_All (Mix.Motors);
      if Adaflight.Debug.Selected (Adaflight.STM32.Debug_Values.State, Adaflight.Debug.DShot_RPM_Errors) then
         Adaflight.DShot_Debug.Record_Errors
           (Adaflight.STM32.Debug_Values.State, Adaflight.STM32.DShot_Output.Telemetry,
            Adaflight.STM32.DShot_Output.Qualities, Mix_Config.Count, Adaflight.STM32.Motors.Telemetry_On);
      end if;
      if Adaflight.Debug.Selected (Adaflight.STM32.Debug_Values.State, Adaflight.Debug.PID_Loop) then
         Motor_Us_Last := Adaflight.STM32.Time.Micros - Motor_Start_Us;
      end if;
   end Write_Motors;

   --  The servo mixer's loop over the arming, the passthrough, the servo
   --  and camera stabilization boxes, the RC commands and the PID sums, the
   --  attitude, the first motor and the receiver's channels, then its writes
   --  to the servo outputs in their order.
   procedure Write_Servos is
      Inp   : Adaflight.Servo_Mixer.Inputs;
      W     : Adaflight.Servo_Mixer.Servo_Writes;
      Count : Adaflight.Servo_Mixer.Write_Count;
   begin
      if not Adaflight.Build_Features.Servos then
         return;
      end if;
      Inp.Armed := Current.Armed;
      Inp.Passthru := Adaflight.STM32.Pilot.Flight_Modes (Adaflight.Arming.Passthru_Mode);
      Inp.Servo_Box :=
        (Adaflight.STM32.Pilot.Box_Active (Adaflight.Modes.Servo_1),
         Adaflight.STM32.Pilot.Box_Active (Adaflight.Modes.Servo_2),
         Adaflight.STM32.Pilot.Box_Active (Adaflight.Modes.Servo_3));
      Inp.Camera_Box := Adaflight.STM32.Pilot.Box_Active (Adaflight.Modes.Cam_Stab);
      for A in Adaflight.Servo_Mixer.Axis loop
         Inp.RC_Command (A) := Float'Max (-4_000.0, Float'Min (4_000.0, Adaflight.STM32.Pilot.Command (A)));
         Inp.PID_Sum (A) :=
           Float'Max (-4_000.0, Float'Min (4_000.0, Ctl.Data (Adaflight.Axes.Axis'Val (A)).Sum));
      end loop;
      Inp.Roll := Interfaces.Integer_16
        (Integer'Max (-32_768, Integer'Min (32_767, Current.Attitude (Adaflight.Axes.Roll))));
      Inp.Pitch := Interfaces.Integer_16
        (Integer'Max (-32_768, Integer'Min (32_767, Current.Attitude (Adaflight.Axes.Pitch))));
      Inp.Motor_Device := Adaflight.STM32.Motors.Count > 0;
      Inp.External_Motor :=
        Interfaces.Unsigned_16 (Adaflight.DShot.To_External (Mix.Motors (0), Servo_Settings.Three_D));
      Inp.Motor := Mix.Motors (0);
      for Ch in Adaflight.Servo_Mixer.Channel_Index loop
         Inp.RC_Data (Ch) := Float'Max (-10_000.0, Float'Min (10_000.0, Adaflight.STM32.Radio.Channel (Ch)));
      end loop;
      Adaflight.Servo_Mixer.Write_Servos (Servo_State, Servo_Settings, Inp, W, Count);
      for K in 1 .. Count loop
         Adaflight.STM32.Servos.Write (W (K).Index, W (K).Value);
      end loop;
   end Write_Servos;

   procedure Run_Blackbox is
      Timed : constant Boolean :=
        Adaflight.Debug.Selected (Adaflight.STM32.Debug_Values.State, Adaflight.Debug.PID_Loop);
      Start : constant Interfaces.Unsigned_32 := (if Timed then Adaflight.STM32.Time.Micros else 0);
   begin
      Adaflight.STM32.Blackbox.Update;
      if Timed then
         Subprocess_Us_Last := Adaflight.STM32.Time.Micros - Start;
      end if;
   end Run_Blackbox;

   package Loop_Pass is new Adaflight.Main_Loop
     (Reset_Yaw       => Adaflight.STM32.Pilot.Reset_Yaw,
      RC_Command      => Adaflight.STM32.Pilot.Process_Commands,
      Launch_Wing     => Run_Launch,
      PID_Controller  => Run_Controller,
      Runaway_Check   => Runaway_Check,
      PID_Audio       => Nothing,
      Mix_Table       => Run_Mixer,
      Write_Servos    => Write_Servos,
      Write_Motors    => Write_Motors,
      Blackbox_Update => Run_Blackbox);

   procedure Pass
     (Channels : Adaflight.RC_Command.Channel_Values; Resets_Yaw, Log_Device, CLI_Open, PID_Audio : Boolean) is
   begin
      Control.Channels := Channels;
      if Step_Written then
         Step := (others => <>);
         Step_Written := False;
      end if;
      Step_Changed := False;
      Subprocess_Us_Last := 0;
      Loop_Pass.PID_Loop
        ((Wing_Launch => Adaflight.Build_Features.Wing),
         (Resets_Yaw => Resets_Yaw, Uses_Servos => Servo_State.Uses_Servos, Log_Device => Log_Device,
          CLI_Open => CLI_Open, PID_Audio => PID_Audio));
   end Pass;

   function Held (Value : Float) return Adaflight.Mixer.Motor_Value is
     (Float'Max (0.0, Float'Min (2_048.0, Value)));

   procedure Reset_Disarmed is
   begin
      Disarmed := (others => Mix_Config.Disarm_Output);
   end Reset_Disarmed;

   procedure Set_Disarmed (Values : Adaflight.MSP_Motor_In.Motor_Values) is
   begin
      for M in 0 .. Natural'Min (Mix_Config.Count, Values'Length) - 1 loop
         Disarmed (M) := Held (Values (Values'First + M));
      end loop;
   end Set_Disarmed;

   procedure Set_Disarmed_Motor (Index : Natural; Value : Float) is
   begin
      if Index in Disarmed'Range then
         Disarmed (Index) := Held (Value);
      end if;
   end Set_Disarmed_Motor;

   procedure Set_Disarmed_All (Value : Float) is
   begin
      for M in 0 .. Mix_Config.Count - 1 loop
         Disarmed (M) := Held (Value);
      end loop;
   end Set_Disarmed_All;

   function Motors_Running return Boolean is
     (Adaflight.STM32.Pilot.Armed
      or else (for some M in 0 .. Mix_Config.Count - 1 => Disarmed (M) /= Mix_Config.Disarm_Output));

   procedure Stop_Motors is
   begin
      for M in 0 .. Mix_Config.Count - 1 loop
         Mix.Motors (M) := Held (Mix_Config.Disarm_Output);
      end loop;
      Adaflight.STM32.DShot_Output.Write_All (Mix.Motors);
      Adaflight.STM32.Time.Delay_Ms (50);
   end Stop_Motors;

   procedure Reset_RPM_Limiter (Battery_Voltage : Interfaces.Unsigned_16) is
   begin
      Adaflight.Mixer.Reset_RPM_Limiter (Mix, Mix_Config, Battery_Voltage);
   end Reset_RPM_Limiter;

   procedure Reset_Iterm is
   begin
      Adaflight.PID_Controller.Reset_Iterm (Ctl);
   end Reset_Iterm;

   procedure Reset_TPA_Speed is
   begin
      Adaflight.PID_Controller.Reset_TPA_Speed (Ctl);
   end Reset_TPA_Speed;

   function Throttle return Float is (Mix.Throttle);

   function Throttle_Step_Changed return Boolean is (Step_Changed);

   function Throttle_Step return Float is
     (Float (Integer'Max (0, Mix.Dyn_LPF_Previous_Step)) / Float (Adaflight.Mixer.Dyn_LPF_Throttle_Steps));

   function Motors return Adaflight.Mixer.Motor_Outputs is (Mix.Motors);

   function Motor_Count return Natural is (Mix_Config.Count);

   function Terms (A : Adaflight.Axes.Axis) return Adaflight.PID_Controller.Terms is (Ctl.Data (A));

   function Previous_Setpoint (A : Adaflight.Axes.Axis) return Float is (Ctl.Previous_PID_Setpoint (A));

   function Output_Low return Float is (Mix_Config.Output_Low);

   function Disarm_Output return Float is (Mix_Config.Disarm_Output);

   function Output_High return Float is (Mix_Config.Output_High);

   function Crash_Recovery_Active return Boolean is (Adaflight.PID_Controller.Crash_Recovery_Active (Ctl));

   function PID_Sums return Adaflight.Arming.Axis_Sums is
     (Ctl.Data (Adaflight.Axes.Roll).Sum, Ctl.Data (Adaflight.Axes.Pitch).Sum, Ctl.Data (Adaflight.Axes.Yaw).Sum);
end Adaflight.STM32.Control;
