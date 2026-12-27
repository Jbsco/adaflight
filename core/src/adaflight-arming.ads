--  The arming logic: the arming flags and the reasons that block arming,
--  the throttle status and percent from the throttle channel, the arm and
--  disarm paths with their beeps, the stick combinations that arm, disarm,
--  and command the calibrations and profiles, which stop while the board
--  may be a USB joystick or the stick command disable mode is on, the
--  automatic disarm on a low throttle, and the flight modes the mode boxes
--  select.
with Interfaces;
with Adaflight.Clock;
with Adaflight.Axes;
with Adaflight.Modes;
with Adaflight.RC_Command;
with Adaflight.Wing_Launch;
with Adaflight.Acc_Inflight;

package Adaflight.Arming with SPARK_Mode is
   use type Interfaces.Unsigned_32;
   use type Interfaces.Integer_32;
   subtype Time_Us is Clock.Time_Us;

   --  In the reference's bit order, which is its order of severity: the first
   --  set reason is the one the warning beeps count out.
   type Disable_Reason is
     (No_Gyro, Failsafe_Active, Rx_Loss, Not_Disarmed, Box_Failsafe, Runaway_Disarm, Crash_Disarm,
      Throttle, Angle, Boot_Grace, No_Prearm, CPU_Load, Calibrating, CLI_Open, CMS_Open, BST_Open,
      MSP_Open, Paralyzed, No_GPS_Fix, Rescue_Switch, DShot_Telemetry, Reboot_Required,
      DShot_Bitbang, Acc_Uncalibrated, Motor_Protocol, Crash_Flip_Block, Alt_Hold_Switch,
      Pos_Hold_Switch, Autopilot_Switch, Arm_Switch);
   type Disable_Set is array (Disable_Reason) of Boolean;

   --  The reference's name of a reason, as its arming report prints it.
   function Disable_Name (R : Disable_Reason) return String
     with Post => Disable_Name'Result'Length in 3 .. 12;

   --  In the reference's bit order.
   type Flight_Mode is
     (Angle_Mode, Horizon_Mode, Mag_Mode, Alt_Hold_Mode, Pos_Hold_Mode, Headfree_Mode, Chirp_Mode,
      Passthru_Mode, Failsafe_Mode, GPS_Rescue_Mode, Autopilot_Mode, Launch_Mode);
   type Mode_Set is array (Flight_Mode) of Boolean;

   type Disarm_Reason is
     (Arming_Disabled, Failsafe, Throttle_Timeout, Sticks, Switch, Crash_Protection, Runaway_Takeoff,
      GPS_Rescue, Serial_Command, Landing, Crash_Flip, Launch_Abort);

   type Throttle_Level is (Throttle_Low, Throttle_High);

   --  A stick is low at or below the minimum check, high at or above the
   --  maximum check, and unplaced when the checks leave no room between.
   type Stick_Position is (Unplaced, Low, High, Center);
   type Stick_Positions is array (RC_Command.Channel) of Stick_Position;

   --  The beeper requests of a pass, the sounds in the beeper's priority
   --  order; warning and confirmation tones share one priority.
   type Beep is
     (Silence, Disarm_Tone, Arm_Tone, GPS_Fix_Arm_Tone, GPS_No_Fix_Arm_Tone, Rx_Set_Tone, Acc_Calibration_Tone,
      Acc_Calibration_Fail_Tone, Warning_Tones, Confirmation_Tones, Disarm_Repeat_Tone, Armed_Tone, Crash_Flip_Tone);

   subtype Small_Count is Natural range 0 .. 255;

   --  The beeper requests of one pass: their number, the last one, and the
   --  number of tones it asked for. Silenced is set if one was a silence.
   --  Sound is the sound of highest priority requested after the last
   --  silence, and Sound_Count its number of tones.
   type Beeps is record
      Calls       : Small_Count := 0;
      Last        : Beep := Silence;
      Count       : Small_Count := 0;
      Silenced    : Boolean := False;
      Sound       : Beep := Silence;
      Sound_Count : Small_Count := 0;
   end record;

   type Stick_Command is
     (Gyro_Calibration, Baro_Ground_Level, PID_Profile_1, PID_Profile_2, PID_Profile_3, Acc_Calibration,
      Mag_Calibration, Rate_Profile_1, Rate_Profile_2, Rate_Profile_3, Rate_Profile_4,
      Dashboard_Cycling_Off, Dashboard_Cycling_On, VTX_Band_Up, VTX_Band_Down, VTX_Channel_Up, VTX_Channel_Down,
      Camera_Enter, Camera_Left, Camera_Up, Camera_Right, Camera_Down, Camera_Up_Hold);
   type Command_Set is array (Stick_Command) of Boolean with Pack;
   No_Commands : constant Command_Set := (others => False);
   subtype VTX_Command is Stick_Command range VTX_Band_Up .. VTX_Channel_Down;

   subtype Trim_Delta is Integer range -1 .. 1;

   --  The DShot commands arming and disarming send to every motor, and the
   --  log of a pass's commands in order, up to four.
   type DShot_Command is (Extended_Telemetry_Enable, Spin_Direction_Normal, Spin_Direction_Reversed);

   function Command_Code (C : DShot_Command) return Natural is
     (case C is
        when Extended_Telemetry_Enable => 13, when Spin_Direction_Normal => 20, when Spin_Direction_Reversed => 21);

   subtype Command_Slot is Positive range 1 .. 4;
   type Command_List is array (Command_Slot) of DShot_Command;
   type Command_Log is record
      Count : Small_Count := 0;
      Items : Command_List := (others => Spin_Direction_Normal);
   end record;

   --  The OSD statistics screen after a disarm: left as it was, shown, or
   --  suppressed.
   type Stats_Display is (Unchanged, Allow_Stats, Suppress_Stats);

   --  The telemetry's shared serial ports: left as they are, released to
   --  telemetry, or given back to MSP.
   type Port_Change is (No_Port_Change, Release_Shared_Ports, Allocate_Ports);

   --  What one pass asks of the other units.
   type Outputs is record
      Beeper                    : Beeps;
      Commands                  : Command_Set := No_Commands;
      Saves                     : Small_Count := 0;
      Trim_Roll                 : Trim_Delta := 0;
      Trim_Pitch                : Trim_Delta := 0;
      Disarm_Calls              : Small_Count := 0;
      First_Arm_Gyro_Cal        : Small_Count := 0;
      Headfree_Offsets          : Small_Count := 0;
      Start_Failsafe_Monitoring : Boolean := False;
      Stabilisation_On          : Boolean := False;
      Iterm_Reset               : Boolean := True;
      Anti_Gravity              : Boolean := False;
      Iterm_Resets              : Small_Count := 0;
      --  The DShot commands of the pass, the clears of the DShot telemetry
      --  data, and the RPM limiter resets at arming.
      DShot_Commands            : Command_Log;
      Telemetry_Cleans          : Small_Count := 0;
      RPM_Limiter_Resets        : Small_Count := 0;
      --  The GPS home resets, and whether arming stopped the use of the GPS
      --  course over ground for the heading.
      GPS_Home_Resets           : Small_Count := 0;
      GPS_Heading_Blocked       : Boolean := False;
      --  What a pass asks of the flight plan executor: rescue plan
      --  stagings, the rescue descent, engagements, updates and
      --  disengagements, and the waypoint capture's switch with the flight
      --  channels' validity.
      Plan_Stage_Calls          : Small_Count := 0;
      Rescue_Descent_Request    : Boolean := False;
      Plan_Engages              : Small_Count := 0;
      Plan_Updates              : Small_Count := 0;
      Plan_Disengages           : Small_Count := 0;
      Capture_Switch            : Boolean := False;
      Capture_Channels_Valid    : Boolean := False;
      --  The persistent statistics' arm and disarm calls, and the OSD
      --  statistics screen.
      Stats_Arms                : Small_Count := 0;
      Stats_Disarms             : Small_Count := 0;
      --  The RC statistics' arming notices.
      RC_Stats_Arms             : Small_Count := 0;
      --  The wing launch's arming resets the controller's airspeed.
      TPA_Speed_Resets          : Small_Count := 0;
      OSD_Stats                 : Stats_Display := Unchanged;
      --  The modes pass's calls: the in-flight adjustments, the telemetry's
      --  shared ports, the VTX's activated channel and control button, and the
      --  attitude task's fast rate for the level modes.
      Run_Adjustments           : Boolean := False;
      Telemetry_Ports           : Port_Change := No_Port_Change;
      VTX_Channel_Updates       : Small_Count := 0;
      VTX_Button_Checks         : Small_Count := 0;
      Attitude_Fast             : Boolean := False;
   end record;

   type Sensor_Set is record
      Gyro : Boolean := True;
      Acc  : Boolean := True;
      Baro : Boolean := False;
      Mag  : Boolean := False;
   end record;

   --  The arming, system, receiver, 3D and scheduler configuration the
   --  arming logic reads, the features, and the sensors detected at boot.
   type Settings is record
      Gyro_Cal_On_First_Arm      : Boolean := False;
      Auto_Disarm_Delay          : Natural range 0 .. 255 := 5;
      Prearm_Allow_Rearm         : Boolean := False;
      Boot_Grace_Time            : Natural range 0 .. 255 := 5;
      Stick_Arming               : Boolean := False;
      Mid_RC                     : Natural range 1_200 .. 1_700 := 1_500;
      Min_Check                  : Natural range 750 .. 2_250 := 1_050;
      Max_Check                  : Natural range 750 .. 2_250 := 1_900;
      Airmode_Threshold          : Natural range 0 .. 100 := 25;
      Three_D                    : Boolean := False;
      Switched_Mode_3D           : Boolean := False;
      Deadband_3D_Throttle       : Natural range 0 .. 1_000 := 50;
      Motor_Stop                 : Boolean := False;
      Airmode_Feature            : Boolean := False;
      Anti_Gravity_Feature       : Boolean := False;
      Fixed_Wing                 : Boolean := False;
      PID_At_Min_Throttle        : Boolean := True;
      Launch_Control_Angle_Limit : Natural range 0 .. 90 := 0;
      --  The launch trigger throttle in percent and whether a trigger resets
      --  with the switch; the runaway takeoff prevention with its
      --  deactivation delay in milliseconds and throttle in percent.
      Launch_Trigger_Throttle    : Natural range 0 .. 100 := 20;
      Launch_Trigger_Reset       : Boolean := True;
      Runaway_Prevention         : Boolean := True;
      Runaway_Deactivate_Delay   : Natural range 100 .. 1_000 := 500;
      Runaway_Deactivate_Throttle : Natural range 0 .. 100 := 20;
      CPU_Late_Limit             : Natural range 0 .. 65_535 := 10;
      Sensors                    : Sensor_Set;
      --  The DShot protocol, its extended telemetry setting, and the ESC
      --  sensor feature.
      DShot                      : Boolean := False;
      DShot_EDT                  : Boolean := False;
      ESC_Sensor                 : Boolean := False;
      --  Whether turning the crash flip switch off while armed returns to
      --  normal flight, where it otherwise disarms until the pilot disarms.
      Crashflip_Auto_Rearm       : Boolean := False;
      --  The GPS and OSD features, whether the build has GPS rescue, the GPS
      --  rescue failsafe procedure, the rescue's arming without a fix and its
      --  least satellites, the platform's altitude, position and heading
      --  control laws, and a flying wing or airplane mixer.
      GPS_Feature                : Boolean := False;
      GPS_Rescue_Built           : Boolean := True;
      --  Whether the build's GPS rescue can be configured at all; a wing
      --  build's never is.
      Rescue_Available           : Boolean := True;
      OSD_Feature                : Boolean := False;
      Failsafe_GPS_Rescue        : Boolean := False;
      --  A build with the flight plan, and one that flies the GPS rescue as
      --  a staged rescue plan in place of the rescue flight mode.
      Flight_Plan                : Boolean := False;
      Rescue_Plan                : Boolean := False;
      Rescue_Arming_Without_Fix  : Boolean := False;
      Rescue_Min_Sats            : Natural range 0 .. 255 := 8;
      Altitude_Control           : Boolean := True;
      Position_Control           : Boolean := True;
      Heading_Control            : Boolean := True;
      Plane_Mixer                : Boolean := False;
      Telemetry_Feature          : Boolean := False;
      --  A wing build with the launch assist.
      Launch_Wing                : Boolean := False;
      --  The in-flight accelerometer calibration feature.
      Inflight_Acc_Cal           : Boolean := False;
      --  A build with the camera control, whose keys the sticks press.
      Camera_Control             : Boolean := False;
   end record;

   --  The controller's sums, the gyro's absolute rates to the whole degree
   --  per second, and the sticks' absolute deflections, as the runaway check
   --  reads them.
   type Axis_Sums is array (Axes.Axis) of Float range -2.0 ** 32 .. 2.0 ** 32;
   type Axis_Rates_Dps is array (Axes.Axis) of Natural range 0 .. 65_535;
   type Axis_Deflections is array (Axes.Axis) of Float range 0.0 .. 1.0;

   --  What other units report to each modes pass.
   type Inputs is record
      Failsafe_Receiving         : Boolean := True;
      Failsafe_Active            : Boolean := False;
      First_Arm_Gyro_Cal_Running : Boolean := False;
      Headfree_Offset_Set        : Boolean := True;
      Altitude_Available         : Boolean := False;
      --  The OSD menu open, the command line open, and the VTX ready for an
      --  update.
      CMS_In_Menu                : Boolean := False;
      CLI_Mode                   : Boolean := False;
      VTX_Can_Update             : Boolean := True;
      --  For a build with the flight plan: GPS sensor and fix, valid flight
      --  channels, failsafe in its autopilot stage, and whether a rescue plan
      --  stages now. Plan_Aborted is read without a staging, and
      --  Staged_Plan_Aborted after one. Rescue_Plan_Active and
      --  Rescue_Descent_Active are read before this pass's requests.
      GPS_Sensor                 : Boolean := False;
      GPS_Fix                    : Boolean := False;
      Channels_Valid             : Boolean := True;
      Failsafe_Autopilot         : Boolean := False;
      Rescue_Plan_Stages         : Boolean := False;
      Plan_Aborted               : Boolean := False;
      Staged_Plan_Aborted        : Boolean := False;
      Rescue_Plan_Active         : Boolean := False;
      Rescue_Descent_Active      : Boolean := False;
      --  Whether the board may be in use as a USB joystick.
      Joystick_Active            : Boolean := False;
   end record;

   --  What a disarmed craft's status update and an arming attempt read of
   --  other units. Any other pass uses the empty variant.
   type Readiness (Sensed : Boolean := False) is record
      case Sensed is
         when True =>
            Rx_Signal              : Boolean := False;
            Upright                : Boolean := False;
            Gyro_Calibrated        : Boolean := False;
            Acc_Calibrated         : Boolean := True;
            Baro_Calibrated        : Boolean := True;
            Mag_Calibrated         : Boolean := True;
            Acc_Has_Calibration    : Boolean := True;
            Motor_Protocol_Enabled : Boolean := True;
            --  Scheduler's share of tasks run late in its last timing window,
            --  in tenths of a percent.
            Late_Permille          : Interfaces.Unsigned_32 := 0;
            --  DShot command stream's readiness, time of its last beacon
            --  command, DShot telemetry setting with every motor reporting, and
            --  bitbang driver with its status.
            DShot_Streaming        : Boolean := True;
            Last_Beacon_Us         : Time_Us := 0;
            DShot_Telemetry        : Boolean := False;
            DShot_Telemetry_Active : Boolean := True;
            Bitbang_Active         : Boolean := False;
            Bitbang_OK             : Boolean := True;
            --  GPS fix with its satellites, and whether an OSD element needs an
            --  accelerometer.
            GPS_Fix                : Boolean := False;
            GPS_Sats               : Natural range 0 .. 255 := 0;
            OSD_Needs_Acc          : Boolean := False;
            --  Sensors that a wing launch reads to tell whether its airframe is
            --  at rest at arming.
            Launch_Sensed          : Wing_Launch.Inputs;
         when False =>
            null;
      end case;
   end record;

   type Launch_State is (Launch_Disabled, Launch_Active, Launch_Triggered);

   --  An arming the DShot beacon's guard delays, kept until it arms or the
   --  pilot lets go: a normal one, a crash flip, or one into launch control.
   type Arm_Delay is (Not_Trying, Trying_Normal, Trying_Crash_Flip, Trying_Launch_Control);

   subtype Reason_Index is Natural range 0 .. 30;
   subtype Hold_Time is Integer range -32_768 .. 32_767;

   --  What the runaway takeoff check wrote where upstream records a debug
   --  value: from the receiver pass whether the deactivation delay runs and
   --  the stable time in milliseconds, from the PID loop pass whether the
   --  check is enabled and whether its activation delay runs.
   type Runaway_Debug_Taps is record
      Deactivating  : Boolean := False;
      Deactivate_Ms : Time_Us := 0;
      Enabled       : Boolean := False;
      Activating    : Boolean := False;
   end record;

   type State is record
      Armed                : Boolean := False;
      Was_Ever_Armed       : Boolean := False;
      Armed_With_Prearm    : Boolean := False;
      Disabled             : Disable_Set := (others => False);
      Flight_Modes         : Mode_Set := (others => False);
      Sticks_Arm           : Boolean := True;
      Disarm_Requested     : Boolean := False;
      First_Arm_Cal_Started : Boolean := False;
      Disarm_At            : Time_Us := 0;
      Last_Disabled_Reason : Reason_Index := 0;
      Last_Disarm_Us       : Time_Us := 0;
      Last_Disarm_Reason   : Disarm_Reason := Arming_Disabled;
      Throttle_Raised      : Boolean := False;
      --  The rescue switch's staged rescue plan, and its descent once that
      --  plan aborted.
      Rescue_Switch_Staged     : Boolean := False;
      Rescue_Switch_Descending : Boolean := False;
      Airmode_Active       : Boolean := False;
      Had_Rx               : Boolean := False;
      Armed_Beeper_On      : Boolean := False;
      Hold_Ms              : Hold_Time := 0;
      Sticks               : Stick_Positions := (others => Unplaced);
      Disarm_Ticks         : Small_Count := 0;
      Do_Not_Repeat        : Boolean := False;
      Pending_Trim_Save    : Boolean := False;
      Launch               : Launch_State := Launch_Disabled;
      Runaway_Check_Disabled : Boolean := False;
      --  A configurator's pause of the runaway takeoff check.
      Runaway_Paused         : Boolean := False;
      Runaway_Deactivate_Us  : Time_Us := 0;
      Runaway_Accumulated_Us : Time_Us := 0;
      Runaway_Trigger_Us     : Time_Us := 0;
      Runaway_Taps           : Runaway_Debug_Taps;
      Mode_Overrides         : Modes.Mask := (others => False);
      Trying                 : Arm_Delay := Not_Trying;
      Crash_Flip_Active      : Boolean := False;
      Shared_Port_Telemetry  : Boolean := False;
      --  The wing launch, latched as it arms and reset as it disarms; its
      --  flight runs in the PID loop's pass.
      Wing                   : Wing_Launch.Launch;
      --  The in-flight accelerometer calibration, shared with the
      --  accelerometer.
      Inflight               : Acc_Inflight.State;
   end record;

   function Launch_Control_Active (S : State) return Boolean is (S.Launch = Launch_Active);

   function Trying_To_Arm (S : State) return Boolean is (S.Trying /= Not_Trying);

   function Arming_Disabled (S : State) return Boolean is
     (for some R in Disable_Reason => S.Disabled (R));

   --  Boot: the grace time blocks arming, and the sticks arm when no arm
   --  box is configured and stick arming is enabled.
   procedure Init (S : out State; C : Settings; Conds : Modes.Conditions)
     with Post => not S.Armed and then S.Disabled (Boot_Grace);

   function Throttle_Status (C : Settings; Channels : RC_Command.Channel_Values; Three_D_Switch : Boolean)
                             return Throttle_Level;

   --  The throttle above the minimum check in percent, negative for the
   --  reversed thrust of a 3D switch.
   function Throttle_Percent (C : Settings; Channels : RC_Command.Channel_Values; Three_D_Switch : Boolean)
                              return Integer
     with Post => Throttle_Percent'Result in -100 .. 100;

   --  The arming disabled reasons while disarmed, and while armed the release of
   --  the crash flip switch. Gyro_Cal_Starts is True when a gyro calibration
   --  starts in this step.
   procedure Update_Status (
      S               : in out State;
      C               : Settings;
      M               : Modes.State;
      Conds           : Modes.Conditions;
      Ready           : Readiness;
      Channels        : RC_Command.Channel_Values;
      Now_Us          : Time_Us;
      Out_Step        : in out Outputs;
      Gyro_Cal_Starts : Boolean := False
   ) with Pre  => S.Armed or else Ready.Sensed,
          Post => (if S.Armed'Old then S.Armed or else Arming_Disabled (S));

   --  A box a ground station forces on over the switches, or releases; every
   --  disarm releases them all.
   procedure Set_Mode_Override (S : in out State; B : Modes.Box; Enabled : Boolean)
     with Post => S.Armed = S.Armed'Old;

   procedure Clear_Mode_Overrides (S : in out State)
     with Post => S.Armed = S.Armed'Old and then S.Disabled = S.Disabled'Old;

   procedure Disarm
     (S        : in out State;
      C        : Settings;
      M        : Modes.State;
      Reason   : Disarm_Reason;
      Now_Us   : Time_Us;
      Out_Step : in out Outputs)
     with Post => not S.Armed and then S.Disabled = S.Disabled'Old;

   procedure Try_Arm (
      S                          : in out State;
      C                          : Settings;
      M                          : Modes.State;
      Conds                      : Modes.Conditions;
      First_Arm_Gyro_Cal_Running : Boolean;
      Ready                      : Readiness;
      Channels                   : RC_Command.Channel_Values;
      Now_Us                     : Time_Us;
      Out_Step                   : in out Outputs
   ) with Pre => S.Armed or else Ready.Sensed;

   --  The controller pass: the runaway takeoff detection on the controller's
   --  sums and the gyro's rates while armed, which disarms after its delay.
   procedure Process_PID_Loop (
      S            : in out State;
      C            : Settings;
      M            : Modes.State;
      PID_Sums     : Axis_Sums;
      Gyro_Abs_Dps : Axis_Rates_Dps;
      Channels     : RC_Command.Channel_Values;
      Now_Us       : Time_Us;
      Out_Step     : in out Outputs
   );

   --  The receiver pass: the 3D switch disarm, the failsafe monitoring start,
   --  the raised throttle and airmode latches, the stabilisation state, the
   --  runaway check's deactivation in stable flight, and the launch trigger.
   procedure Process_Rx (
      S                   : in out State;
      C                   : Settings;
      M                   : Modes.State;
      Failsafe_Monitoring : Boolean;
      PID_Sums            : Axis_Sums;
      Deflection_Abs      : Axis_Deflections;
      Channels            : RC_Command.Channel_Values;
      Now_Us              : Time_Us;
      Out_Step            : in out Outputs
   );

   --  True when a modes pass may try to arm: while disarmed, and while armed
   --  by sticks with motor stop on, since a throttle timeout may disarm first.
   function May_Arm (S : State; C : Settings) return Boolean is
     (not S.Armed or else (S.Sticks_Arm and then C.Motor_Stop));

   --  The modes pass: the automatic disarm, the stick positions, the mode
   --  update, and the flight mode selection, in the reference's order.
   procedure Process_Rx_Modes (
      S        : in out State;
      C        : Settings;
      M        : in out Modes.State;
      Conds    : Modes.Conditions;
      Aux      : Modes.Aux_Values;
      Sensed   : Inputs;
      Ready    : Readiness;
      Channels : RC_Command.Channel_Values;
      Now_Us   : Time_Us;
      Delta_Us : Natural;
      Out_Step : in out Outputs
   ) with Pre => Ready.Sensed or else not May_Arm (S, C);

end Adaflight.Arming;
