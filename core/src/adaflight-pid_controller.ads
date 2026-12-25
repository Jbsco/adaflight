--  The PID rate loop: the P, I, D, and F terms per axis from the gyro rate
--  and the setpoint, with the acceleration limit, the angle and horizon
--  level modes that turn the setpoint into an angle error rate, iterm relax,
--  iterm rotation, the D-term filter chain and D-max, the throttle-side TPA
--  factor and anti-gravity terms, and a wing build's airspeed TPA, S term,
--  setpoint scaling, setpoint attenuation, pitch offset and passthrough, in
--  the operation order of the reference.

with Interfaces;
with Adaflight.Axes; use Adaflight.Axes;
with Adaflight.Maths; use Adaflight.Maths;
with Adaflight.Filters; use Adaflight.Filters;
with Adaflight.PID_Profile; use Adaflight.PID_Profile;
with Adaflight.PID_Config; use Adaflight.PID_Config;
with Adaflight.PID_Filters;
with Adaflight.Chirp;
with Adaflight.Debug_Build;

package Adaflight.PID_Controller with SPARK_Mode, Pure is

   subtype Axis is Adaflight.Axes.Axis;

   Anti_Gravity_KI : constant Float := 0.34;
   Iterm_Relax_Setpoint_Threshold : constant Float := 40.0;

   --  Rates in degrees per second as the gyro and the setpoint provide them.
   Rate_Bound : constant := 2.0 ** 13;
   subtype Rate is Float range -Rate_Bound .. Rate_Bound;
   type Axis_Rates is array (Axis) of Rate;

   --  The anti-gravity throttle derivative saturates here before the gain.
   Throttle_D_Bound : constant := 2.0 ** 24;
   subtype Throttle_D is Float range 0.0 .. Throttle_D_Bound;

   --  The I term stays within its limit after every loop; the bound leaves
   --  room for the rotation between loops.
   Iterm_Bound : constant := 2.0 ** 22;
   subtype Iterm is Float range -Iterm_Bound .. Iterm_Bound;

   type Terms is record
      P   : Signal := 0.0;
      I   : Iterm := 0.0;
      D   : Signal := 0.0;
      F   : Signal := 0.0;
      S   : Signal := 0.0;
      Sum : Signal := 0.0;
   end record;

   type Axis_Terms is array (Axis) of Terms;

   --  The level modes read the attitude in decidegrees less the trims, the
   --  stick deflections, and the rate the rates give at full deflection.
   subtype Level_Axis is PID_Filters.Level_Axis;
   subtype Decidegrees is Integer range -1_800 .. 1_800;
   subtype Trim is Integer range -300 .. 300;
   subtype Deflection is Float range -1.0 .. 1.0;
   subtype Max_Rate is Float range 0.5 .. 2_000.0;
   --  The level angle targets reach past ninety degrees in a wing launch,
   --  whose climb angle takes the pitch offset; the autopilot's angles stay
   --  within the launch's range.
   subtype Angle_Degrees is Float range -3_600.0 .. 3_600.0;
   subtype Autopilot_Degrees is Float range -255.0 .. 255.0;
   type Level_Angles is array (Level_Axis) of Decidegrees;
   type Level_Trims is array (Level_Axis) of Trim;
   type Axis_Deflections is array (Axis) of Deflection;
   type Axis_Max_Rates is array (Axis) of Max_Rate;
   type Level_Targets is array (Level_Axis) of Angle_Degrees;
   type Autopilot_Angles is array (Level_Axis) of Autopilot_Degrees;
   type Axis_Flags is array (Axis) of Boolean;

   --  One loop's inputs. After the controller, the mixer reads time, arming,
   --  modes, sticks, rates and attitude from the same record.
   type Inputs is record
      Gyro                      : Axis_Rates := (others => 0.0);
      Setpoint                  : Axis_Rates := (others => 0.0);
      Feedforward               : Axis_Rates := (others => 0.0);
      Anti_Gravity_Enabled      : Boolean := False;
      Zero_Throttle_Iterm_Reset : Boolean := False;
      Angle_Mode                : Boolean := False;
      Horizon_Mode              : Boolean := False;
      Attitude                  : Level_Angles := (others => 0);
      Trims                     : Level_Trims := (others => 0);
      Deflection                : Axis_Deflections := (others => 0.0);
      Max_RC_Rate               : Axis_Max_Rates := (others => 670.0);
      Now_Us                    : Interfaces.Unsigned_32 := 0;
      --  The crash recovery reads the arming state, the accelerometer's
      --  presence, the gyro overflow, and the mixer's motor range.
      Armed                     : Boolean := False;
      Acc_Present               : Boolean := False;
      Gyro_Overflow             : Boolean := False;
      Motor_Mix_Range           : Signal := 0.0;
      --  Launch control takes the setpoints from the sticks' deflections while
      --  the craft sits on the ground, on the yaw axis too in its full mode.
      Launch_Control_Active     : Boolean := False;
      --  The modes an autopilot drives, with its roll and pitch angles in
      --  degrees, its largest angle, and whether it holds the position
      --  itself.
      GPS_Rescue_Mode           : Boolean := False;
      Alt_Hold_Mode             : Boolean := False;
      Pos_Hold_Mode             : Boolean := False;
      Autopilot_Angle           : Autopilot_Angles := (others => 0.0);
      Autopilot_Max_Angle       : Natural range 0 .. 90 := 50;
      Autopilot_In_Control      : Boolean := False;
      --  The gyro's yaw spin detection: the yaw setpoint drops to zero, the
      --  I terms clear, and roll and pitch keep no terms.
      Yaw_Spin_Detected         : Boolean := False;
      --  The landing disarm reads whether the throttle has risen since
      --  arming, whether the craft is below the autopilot's landing
      --  altitude, the largest stick deflection, the RC throttle, and the
      --  accelerometer's jerk magnitude.
      Throttle_Raised           : Boolean := False;
      Below_Landing_Altitude    : Boolean := False;
      Max_Deflection            : Float range 0.0 .. 1.0 := 0.0;
      RC_Throttle               : Float range 0.0 .. 1.0 := 0.0;
      Jerk_Magnitude            : Float range 0.0 .. 1.0E30 := 0.0;
      --  A fixed wing in a wing build drops every term in passthrough.
      Passthru_Mode             : Boolean := False;
      --  A wing launch levels the craft to the autopilot's angles, handing
      --  the targets back to the pilot as the handover rises to one.
      Launch_Mode               : Boolean := False;
      Launch_Handover           : Unit_Interval := 0.0;
      --  The chirp mode, which runs the chirp excitation on its axis.
      Chirp_Mode                : Boolean := False;
      --  Whether the selected debug mode shows this controller's values.
      Recording                 : Boolean := False;
   end record;

   --  Whether a loop keeps its debug values, which a build without them never does.
   function Recorded (Inp : Inputs) return Boolean is (Adaflight.Debug_Build.Values and then Inp.Recording);

   --  A wing's airspeed model reads the motors' RMS output over their range,
   --  the battery's latest voltage in hundredths of a volt, and the attitude.
   subtype Motor_RMS is Float range 0.0 .. 2.0;
   type Wing_Inputs is record
      Motor_Output_RMS : Motor_RMS := 0.0;
      Battery_Latest   : Natural range 0 .. 65_535 := 0;
      Roll             : Decidegrees := 0;
      Pitch            : Decidegrees := 0;
   end record;

   --  The airspeed holds within this bound, far above any flight.
   Wing_Speed_Bound : constant := 1.0e10;

   type Axis_Attenuations is array (Axis) of Unit_Interval;

   --  What debug values read of the last recorded loop and throttle update: the
   --  wing's attitude, throttle and TPA argument when its speed model ran,
   --  the throttle derivative raw and smoothed, which level axes ran with
   --  roll's feedforward and earth reference sine, the attenuated yaw
   --  setpoint, roll's I term relax values, the raw D deltas and the D before
   --  TPA on roll and pitch, each axis's D max factors, the S terms before
   --  and after their factor, the wing setpoints before and after adjustment,
   --  pitch's P boost, and on the acro trainer's debug axis when it ran, its
   --  angle, axis state, setpoint and projected angle. The I term accelerator
   --  before yaw clears it is kept of every loop, since the OSD shows it too.
   type Level_Flags is array (Level_Axis) of Boolean;
   type Level_Taps is array (Level_Axis) of Float;
   type Axis_Taps is array (Axis) of Float;
   type Debug_Taps is record
      Wing_TPA_Ran          : Boolean := False;
      Wing_Roll             : Float := 0.0;
      Wing_Pitch            : Float := 0.0;
      Wing_Throttle         : Float := 0.0;
      Wing_Argument         : Unit_Interval := 0.0;
      Throttle_D_Raw        : Float := 0.0;
      Throttle_D_Smooth     : Signal := 0.0;
      Iterm_Accelerator     : Float := 0.0;
      Level_Ran             : Level_Flags := (others => False);
      Angle_Feedforward     : Signal := 0.0;
      Sin_Angle             : Cosine := 0.0;
      Yaw_Attenuated_Set    : Boolean := False;
      Yaw_Attenuated        : Rate := 0.0;
      Relax_Set             : Boolean := False;
      Relax_Hpf             : Signal := 0.0;
      Relax_Factor          : Unit_Interval := 0.0;
      Relax_Error           : Signal := 0.0;
      Previous_Raw_Gyro     : Axis_Rates := (others => 0.0);
      D_Raw_Delta           : Level_Taps := (others => 0.0);
      D_Pre_TPA             : Level_Taps := (others => 0.0);
      D_Max_Set             : Axis_Flags := (others => False);
      D_Max_Gyro_Factor     : Axis_Taps := (others => 0.0);
      D_Max_Setpoint_Factor : Axis_Taps := (others => 0.0);
      D_Max_Multiplier      : Axis_Taps := (others => 0.0);
      S_Base                : Axis_Signals := (others => 0.0);
      S_After               : Axis_Signals := (others => 0.0);
      Wing_Setpoint_In      : Axis_Rates := (others => 0.0);
      Wing_Setpoint_Out     : Axis_Rates := (others => 0.0);
      P_Boost               : Float := 0.0;
      Acro_Set              : Boolean := False;
      Acro_Angle            : Float := 0.0;
      Acro_State            : Integer range -1 .. 1 := 0;
      Acro_Correction       : Float := 0.0;
      Acro_Projected        : Float := 0.0;
      Chirp_Sin_Arg         : Float := 0.0;
      Chirp_Debug_Axis      : Integer range -1 .. 2 := -1;
      Chirp_Excitation      : Float := 0.0;
   end record;

   --  The acro trainer's limit per level axis: none, or the sign of the
   --  angle it holds the craft to.
   subtype Trainer_State is Integer range -1 .. 1;
   type Trainer_States is array (Level_Axis) of Trainer_State;

   --  The chirp excitation's run: its sweep and shaping filter, the repeats
   --  left, its axis, whether the series finished, the mode as the last loop
   --  saw it, whether the next axis is due, and the end of a settling time.
   type Chirp_Run is record
      Sweep             : Adaflight.Chirp.Generator;
      Filter            : Filters.Phase_Comp;
      Repeats_Remaining : Natural range 0 .. 8 := 0;
      Active_Axis       : Axis := Roll;
      Series_Finished   : Boolean := False;
      Mode_Previous     : Boolean := False;
      Axis_Toggle       : Boolean := False;
      Settle_Until_Us   : Interfaces.Unsigned_32 := 0;
   end record;

   type State is record
      Data                    : Axis_Terms;
      Filters                 : PID_Filters.State;
      Previous_Gyro_Dterm     : Axis_Signals := (others => 0.0);
      Previous_Setpoint       : Axis_Rates := (others => 0.0);
      Previous_PID_Setpoint   : Axis_Rates := (others => 0.0);
      Iterm_Accelerator       : Float range 0.0 .. Throttle_D_Bound * 251.0 * 0.35 := 0.0;
      Anti_Gravity_Throttle_D : Float range 0.0 .. Throttle_D_Bound * 251.0 := 0.0;
      Previous_Throttle       : Unit_Interval := 0.0;
      TPA_Factor              : Signal := 0.0;
      TPA_Low_Faded           : Boolean := False;
      TPA_Factor_Yaw          : Signal := 0.0;
      TPA_Factor_S            : Axis_Signals := (others => 0.0);
      Wing_Speed              : Float range 0.0 .. Wing_Speed_Bound := 0.0;
      SPA                     : Axis_Attenuations := (others => 1.0);
      Stabilisation_Enabled   : Boolean := False;
      Angle_Target            : Level_Targets := (others => 0.0);
      Angle_Yaw_Setpoint      : Rate := 0.0;
      Axis_In_Angle_Mode      : Axis_Flags := (others => False);
      Level_Mode_Start_Us     : Interfaces.Unsigned_32 := 0;
      Previous_External       : Boolean := False;
      In_Crash_Recovery       : Boolean := False;
      Crash_Detected_Us       : Interfaces.Unsigned_32 := 0;
      Crash_Beep              : Boolean := False;
      Crash_Disarm_Requested  : Boolean := False;
      Landing_Disarm_Requested : Boolean := False;
      Acro_Trainer_Active     : Boolean := False;
      Acro_Trainer_Axis_State : Trainer_States := (others => 0);
      Chirp                   : Chirp_Run;
      Taps                    : Debug_Taps;
   end record;

   --  Prepares the controller from a profile and its runtime constants.
   procedure Init (S : out State; P : Profile; R : Runtime);

   --  Filters and the chirp's sweep start over from changed settings while the
   --  controller runs; its terms, its modes and a wing's airspeed stay.
   procedure Restart_Filters (S : in out State; P : Profile; R : Runtime);

   --  A changed cutoff on the running relax filter, which keeps its value.
   procedure Set_Relax_Cutoff (S : in out State; R : Runtime);

   --  The chirp series starts over at its first axis.
   procedure Restart_Chirp_Series (S : in out State);

   --  The throttle-side terms the mixer refreshes every loop: the
   --  anti-gravity throttle derivative and the TPA factor, from the throttle
   --  or, for a fixed wing in a wing build, from the airspeed; a wing build
   --  adds the yaw and S term factors.
   procedure Update_Throttle_Terms
     (S : in out State; R : Runtime; P : Profile; Throttle : Unit_Interval; Wing : Wing_Inputs);

   --  The airspeed back to rest, as the wing launch arms.
   procedure Reset_TPA_Speed (S : in out State);

   --  Every I term back to zero, as a launch control trigger asks.
   procedure Reset_Iterm (S : in out State)
     with Post => (for all A in Axis => S.Data (A).I = 0.0);

   procedure Set_Stabilisation (S : in out State; Enabled : Boolean);

   --  The acro trainer's limits cleared, as arming and the trainer's start
   --  clear them.
   procedure Acro_Trainer_Init (S : in out State)
     with Post => S.Acro_Trainer_Axis_State = (Roll .. Pitch => 0)
                  and then S.Acro_Trainer_Active = S.Acro_Trainer_Active'Old;

   --  The acro trainer on or off, its limits cleared as it turns on.
   procedure Set_Acro_Trainer_State (S : in out State; New_State : Boolean)
     with Post => S.Acro_Trainer_Active = New_State
                  and then (if New_State and then not S.Acro_Trainer_Active'Old
                            then S.Acro_Trainer_Axis_State = (Roll .. Pitch => 0));

   function Crash_Recovery_Active (S : State) return Boolean is (S.In_Crash_Recovery);

   --  Whether anti gravity raises the I terms of roll and pitch above the
   --  level from which the OSD shows it. Outside launch control yaw clears
   --  the accelerator in every loop, so this reads the value saved before
   --  the axis loop.
   function Anti_Gravity_Active (S : State; R : Runtime) return Boolean is
     (S.Taps.Iterm_Accelerator > R.Anti_Gravity_Osd_Cutoff);

   --  Motor output shaped so that thrust grows with the command, and the
   --  inverse applied to the base throttle so hover is preserved.
   subtype Motor_Command is Float range -512.0 .. 512.0;
   function Apply_Thrust_Linearization (R : Runtime; Motor : Motor_Command) return Float
     with Post => Apply_Thrust_Linearization'Result in -2.0 ** 30 .. 2.0 ** 30;
   function Compensate_Thrust_Linearization (R : Runtime; Throttle : Unit_Interval) return Float
     with Post => Compensate_Thrust_Linearization'Result in -1.0 .. 1.0;

   --  One loop of the rate controller.
   procedure Update (S : in out State; R : Runtime; P : Profile; Inp : Inputs);

   --  The chirp series as the OSD reads it: one sweep finished, its axis,
   --  the repeats asked for and the one running, and the series finished.
   function Chirp_Finished (S : State) return Boolean is (S.Chirp.Sweep.Is_Finished);
   function Chirp_Axis_Of (S : State) return Axis is (S.Chirp.Active_Axis);
   function Chirp_Repeat_Total (R : Runtime) return Natural is (R.Chirp_Repeat);
   function Chirp_Repeat_Current (S : State; R : Runtime) return Integer is
     (R.Chirp_Repeat - S.Chirp.Repeats_Remaining);
   function Chirp_Series_Finished (S : State) return Boolean is (S.Chirp.Series_Finished);

end Adaflight.PID_Controller;
