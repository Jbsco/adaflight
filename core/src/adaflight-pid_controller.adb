with Ada.Numerics.Elementary_Functions;
with Adaflight.PWL;
with Adaflight.Clock;
with Adaflight.Maths.Saturation;

package body Adaflight.PID_Controller with SPARK_Mode is

   use type Interfaces.Unsigned_32;

   function Saturate (X : Float) return Signal renames Adaflight.Maths.Saturation.Saturate;

   --  Up to this product of throttle derivative and anti-gravity gain, the P boost rounds to one at any P gain. The
   --  derivative's filter only approaches zero after a throttle change.
   Small_Throttle_D : constant := 2.0 ** (-20);

   --  A wing build takes the yaw axis's factor from the yaw factor and also
   --  scales P with the S term's mode.
   function TPA_Factor_Of (S : State; R : Runtime; A : Axis) return Signal is
     (if In_Wing_Build (R) and then A = Yaw then S.TPA_Factor_Yaw else S.TPA_Factor);
   function Scales_P (R : Runtime; Mode : TPA_Mode) return Boolean is
     (Mode = PD or else (In_Wing_Build (R) and then Mode = PDS));

   ----------
   -- Init --
   ----------

   --  The chirp's shaping filter centred between its lag and lead, at the
   --  phase their ratio gives, and its sweep. A lag or lead of zero is held
   --  at one, and the centre at four tenths of the loop rate.
   procedure Init_Chirp (S : in out State; R : Runtime)
     with Global => null
   is
      use Ada.Numerics.Elementary_Functions;
      Lag    : constant Float range 1.0 .. 255.0 := Float'Max (1.0, R.Chirp_Lag_Freq_Hz);
      Lead   : constant Float range 1.0 .. 255.0 := Float'Max (1.0, R.Chirp_Lead_Freq_Hz);
      Alpha  : constant Float range 1.0 / 256.0 .. 256.0 := Constrain_F (Lead / Lag, 1.0 / 256.0, 256.0);
      --  The root of the ratio and the arcsine within their ranges.
      Root   : constant Float range 0.0 .. 16.0 := Constrain_F (Sqrt (Alpha), 0.0, 16.0);
      Angle  : constant Float range -2.0 .. 2.0 :=
        Constrain_F (Arcsin (Constrain_F ((1.0 - Alpha) / (1.0 + Alpha), -1.0, 1.0)), -2.0, 2.0);
      Center : constant Float := Constrain_F (Lag * Root, 1.0, 399_000.0 / Float (R.Loop_Us));
      Phase  : constant Float := Constrain_F (Angle / Rad_Per_Degree, -89.0, 89.0);
   begin
      Filters.Phase_Comp_Init (S.Chirp.Filter, Center, Phase, R.Loop_Us);
      Adaflight.Chirp.Init
        (S.Chirp.Sweep, R.Chirp_Frequency_Start_Hz, R.Chirp_Frequency_End_Hz, R.Chirp_Time_Seconds,
         Interfaces.Unsigned_32 (R.Loop_Us));
   end Init_Chirp;

   procedure Init (S : out State; P : Profile; R : Runtime) is
   begin
      S := (others => <>);
      Restart_Filters (S, P, R);
   end Init;

   procedure Restart_Filters (S : in out State; P : Profile; R : Runtime) is
   begin
      PID_Filters.Init (S.Filters, P, R);
      S.Angle_Yaw_Setpoint := 0.0;
      S.SPA := (others => 1.0);
      Init_Chirp (S, R);
   end Restart_Filters;

   procedure Set_Relax_Cutoff (S : in out State; R : Runtime) is
      K : constant Unit_Interval := Filters.PT1_Gain (Float (R.Iterm_Relax_Cutoff), R.Dt);
   begin
      for A in Axis loop
         Filters.PT1_Update_Cutoff (S.Filters.Windup (A), K);
      end loop;
   end Set_Relax_Cutoff;

   procedure Restart_Chirp_Series (S : in out State) is
   begin
      S.Chirp.Repeats_Remaining := 0;
      S.Chirp.Active_Axis := Roll;
      S.Chirp.Series_Finished := False;
   end Restart_Chirp_Series;

   procedure Set_Stabilisation (S : in out State; Enabled : Boolean) is
   begin
      S.Stabilisation_Enabled := Enabled;
   end Set_Stabilisation;

   procedure Acro_Trainer_Init (S : in out State) is
   begin
      S.Acro_Trainer_Axis_State := (others => 0);
   end Acro_Trainer_Init;

   procedure Set_Acro_Trainer_State (S : in out State; New_State : Boolean) is
   begin
      if S.Acro_Trainer_Active /= New_State then
         if New_State then
            Acro_Trainer_Init (S);
         end if;
         S.Acro_Trainer_Active := New_State;
      end if;
   end Set_Acro_Trainer_State;

   function Apply_Thrust_Linearization (R : Runtime; Motor : Motor_Command) return Float is
      E      : constant Float := R.Thrust_Linearization;
      Inv    : constant Float := 1.0 - Motor;
      Scaled : constant Float := E * Inv;
      Inner  : constant Float := 1.0 + E * (Inv - Motor);
   begin
      pragma Assert (Inv in -511.0 .. 513.0 and then Scaled in -770.0 .. 770.0 and then Inner in -1600.0 .. 1600.0);
      return Motor * (1.0 + Scaled * Inner);
   end Apply_Thrust_Linearization;

   function Compensate_Thrust_Linearization (R : Runtime; Throttle : Unit_Interval) return Float is
      E : constant Float := R.Thrust_Linearization;
   begin
      if E /= 0.0 then
         return Throttle * (1.0 - E * (1.0 - Throttle));
      else
         return Throttle;
      end if;
   end Compensate_Thrust_Linearization;

   ---------------------------
   -- Update_Throttle_Terms --
   ---------------------------

   --  The classic TPA factor: past the low breakpoint, or once the low
   --  range has faded, the rate above the breakpoint; below it, the low rate.
   procedure Classic_TPA (R : Runtime; Argument : Unit_Interval; Faded : in out Boolean; Factor : out Signal) is
      TPA_Rate : Float;
   begin
      if Argument >= R.TPA_Low_Breakpoint or else R.TPA_Low_Breakpoint <= 0.01 or else Faded then
         TPA_Rate := R.TPA_Multiplier * Float'Max (Argument - R.TPA_Breakpoint, 0.0);
         if not R.TPA_Low_Always and then not Faded then
            Faded := True;
         end if;
      else
         TPA_Rate := R.TPA_Low_Multiplier * (R.TPA_Low_Breakpoint - Argument);
      end if;
      pragma Assert (TPA_Rate in -1281.0 .. 1281.0);
      Factor := 1.0 - TPA_Rate;
   end Classic_TPA;

   Wing_Radians_Per_Degree : constant Float := 0.017_453_292_5;

   --  The wing's TPA argument, its airspeed over the top speed: the speed
   --  grows with the thrust of the motors' output, scaled by the battery's
   --  share of its full voltage and limited by the propeller's pitch speed,
   --  and with gravity along the pitch the offset corrects, and drops with
   --  the drag.
   procedure Wing_TPA_Argument (S : in out State; R : Runtime; Wing : Wing_Inputs; Argument : out Unit_Interval) is
      M              : TPA_Speed_Model renames R.TPA_Speed;
      Battery_Factor : Unit_Interval := 1.0;
      Pitch_Radians  : constant Float range -3.2 .. 3.2 := Float (Wing.Pitch) / 10.0 * Wing_Radians_Per_Degree;
      Roll_Radians   : constant Float range -3.2 .. 3.2 := Float (Wing.Roll) / 10.0 * Wing_Radians_Per_Degree;
      Corrected      : Float range -62.0 .. 62.0;
      Throttle       : Float range 0.0 .. 2.0;
      Thrust         : Float;
      Drag           : Float;
      Acceleration   : Float;
      Speed          : Float;
   begin
      if M.Max_Voltage > 0.0 then
         Battery_Factor := Constrain_F (Float (Wing.Battery_Latest) / 100.0 / M.Max_Voltage, 0.0, 1.0);
      end if;
      Throttle := Wing.Motor_Output_RMS * Battery_Factor;
      S.Taps.Wing_Roll := Float (Wing.Roll);
      S.Taps.Wing_Pitch := Float (Wing.Pitch);
      S.Taps.Wing_Throttle := Throttle;
      Corrected := Pitch_Radians + Cos_Approx (Pitch_Radians) * Cos_Approx (Roll_Radians) * M.Pitch_Offset;
      Thrust := (Throttle * Throttle - Throttle * S.Wing_Speed * M.Inverse_Prop_Speed) * M.Thrust_Weight
        * G_Acceleration;
      Drag := S.Wing_Speed * S.Wing_Speed * M.Drag_Mass;
      Acceleration := Thrust - Drag + G_Acceleration * Sin_Approx (Corrected);
      Speed := S.Wing_Speed + Acceleration * R.Dt;
      if 0.0 > Speed then
         Speed := 0.0;
      end if;
      S.Wing_Speed := (if Speed > Wing_Speed_Bound then Wing_Speed_Bound else Speed);
      Argument := Constrain_F (S.Wing_Speed / M.Max_Speed, 0.0, 1.0);
      S.Taps.Wing_Argument := Argument;
   end Wing_TPA_Argument;

   --  The S term's factor per axis: the TPA factor, the yaw factor for the
   --  yaw axis with differential thrust, and on the hyperbolic curve scaled
   --  down so that it times the S gain stays within one.
   procedure Update_S_Factors (S : in out State; R : Runtime; P : Profile) is
   begin
      for A in Axis loop
         declare
            Factor : Signal :=
              (if A = Yaw and then P.Yaw_Type = Diff_Thrust then S.TPA_Factor_Yaw else S.TPA_Factor);
         begin
            if R.TPA_Curve_Type = Hyperbolic then
               declare
                  Max_S_Term : constant Float := Factor * Float (P.Gains (A).S) * S_Term_Scale;
               begin
                  if Max_S_Term > 1.0 then
                     Factor := Saturate (Factor * (1.0 / Max_S_Term));
                  end if;
               end;
            end if;
            S.TPA_Factor_S (A) := Factor;
         end;
      end loop;
   end Update_S_Factors;

   procedure Update_Throttle_Terms
     (S : in out State; R : Runtime; P : Profile; Throttle : Unit_Interval; Wing : Wing_Inputs)
   is
      Throttle_Inv : constant Unit_Interval := 1.0 - Throttle;
      Derivative   : Float := abs (Throttle - S.Previous_Throttle) * R.PID_Frequency;
      Filtered     : Signal;
      Argument     : Unit_Interval := Throttle;
   begin
      pragma Assert (Derivative in 0.0 .. 1.0e6);
      S.Taps.Throttle_D_Raw := Derivative;
      S.Taps.Wing_TPA_Ran := False;
      Derivative := Derivative * (Throttle_Inv * Throttle_Inv);
      if Throttle > S.Previous_Throttle then
         Derivative := Derivative * (Throttle_Inv * 0.5);
      end if;
      S.Previous_Throttle := Throttle;
      PT2_Apply (S.Filters.Anti_Gravity, Derivative, Filtered);
      S.Taps.Throttle_D_Smooth := Filtered;
      S.Anti_Gravity_Throttle_D := Constrain_F (Filtered, 0.0, Throttle_D_Bound);
      if In_Wing_Build (R) and then R.Fixed_Wing then
         Wing_TPA_Argument (S, R, Wing, Argument);
         S.Taps.Wing_TPA_Ran := True;
      end if;
      case R.TPA_Curve_Type is
         when Hyperbolic =>
            S.TPA_Factor := Saturate (PWL.Interpolate (R.TPA_Curve, Argument));
         when Classic =>
            Classic_TPA (R, Argument, S.TPA_Low_Faded, S.TPA_Factor);
      end case;
      if In_Wing_Build (R) then
         case P.Yaw_Type is
            when Diff_Thrust =>
               Classic_TPA (R, Argument, S.TPA_Low_Faded, S.TPA_Factor_Yaw);
            when Rudder =>
               S.TPA_Factor_Yaw := S.TPA_Factor;
         end case;
         Update_S_Factors (S, R, P);
      end if;
   end Update_Throttle_Terms;

   procedure Reset_TPA_Speed (S : in out State) is
   begin
      S.Wing_Speed := 0.0;
   end Reset_TPA_Speed;

   -----------------
   -- Reset_Iterm --
   -----------------

   procedure Reset_Iterm (S : in out State) is
   begin
      for A in Axis loop
         S.Data (A).I := 0.0;
         pragma Loop_Invariant (for all B in Axis'First .. A => S.Data (B).I = 0.0);
      end loop;
   end Reset_Iterm;

   --  A wing's setpoint outside the level modes, scaled by the S term's
   --  factor over the TPA factor. The S factor never exceeds the TPA
   --  factor, so the quotient stays within the setpoint and the holds are
   --  inert.
   function Wing_Setpoint (Setpoint : Rate; S_Factor : Signal; TPA_Factor : Signal) return Rate
     with Pre => S_Factor > 0.0 and then TPA_Factor > 0.0
   is
      Product : constant Float := Setpoint * S_Factor;
   begin
      if abs Product <= TPA_Factor * 2.0 ** 64 then
         return Constrain_F (Product / TPA_Factor, -Rate_Bound, Rate_Bound);
      else
         return (if Product > 0.0 then Rate_Bound else -Rate_Bound);
      end if;
   end Wing_Setpoint;

   --  Limits the setpoint change per loop to the configured velocity.
   procedure Acceleration_Limit (S : in out State; A : Axis; R : Runtime; Setpoint : in out Rate)
     with Pre => R.Max_Velocity (A) in 0.0 .. 5000.0
   is
      Velocity : constant Float := Setpoint - S.Previous_Setpoint (A);
   begin
      if abs Velocity > R.Max_Velocity (A) then
         Setpoint := Constrain_F
           ((if Velocity > 0.0 then S.Previous_Setpoint (A) + R.Max_Velocity (A)
             else S.Previous_Setpoint (A) - R.Max_Velocity (A)),
            -Rate_Bound, Rate_Bound);
      end if;
      S.Previous_Setpoint (A) := Setpoint;
   end Acceleration_Limit;

   subtype Small_Angle is Float range -15.0 .. 15.0;
   type Angle_Vector is array (Axis) of Small_Angle;
   type Iterm_Vector is array (Axis) of Float;

   --  One pass of the small-angle rotation about axis I, which grows the
   --  other two components by at most the rotation angle times their size.
   procedure Rotate_Pass (V : in out Iterm_Vector; Rotation : Angle_Vector; I : Axis; Bound : Float)
     with Pre  => Bound in 1.0 .. Iterm_Bound * 289.0
            and then (for all A in Axis => abs V (A) <= Bound),
          Post => (for all A in Axis => abs V (A) <= Bound * 17.0)
   is
      I1    : constant Axis := Axis'Val ((Axis'Pos (I) + 1) mod 3);
      I2    : constant Axis := Axis'Val ((Axis'Pos (I) + 2) mod 3);
      New_V : constant Float := V (I1) + V (I2) * Rotation (I);
   begin
      V (I2) := V (I2) - V (I1) * Rotation (I);
      V (I1) := New_V;
   end Rotate_Pass;

   --  Rotates the I terms by the angle the gyro turned through this loop.
   procedure Rotate_Iterm (S : in out State; R : Runtime; Gyro : Axis_Rates)
     with Post => (for all A in Axis => abs S.Data (A).I <= Iterm_Bound)
   is
      Gyro_To_Angle : constant Float := R.Dt * Rad_Per_Degree;
      Rotation : Angle_Vector;
      V        : Iterm_Vector;
   begin
      pragma Assert (Gyro_To_Angle in 0.0 .. 0.0018);
      for A in Axis loop
         Rotation (A) := Gyro (A) * Gyro_To_Angle;
      end loop;
      for A in Axis loop
         V (A) := S.Data (A).I;
      end loop;
      Rotate_Pass (V, Rotation, Roll, Iterm_Bound);
      Rotate_Pass (V, Rotation, Pitch, Iterm_Bound * 17.0);
      Rotate_Pass (V, Rotation, Yaw, Iterm_Bound * 289.0);
      for A in Axis loop
         S.Data (A).I := Constrain_F (V (A), -Iterm_Bound, Iterm_Bound);
      end loop;
   end Rotate_Iterm;

   --  Attenuates the I term error while the setpoint moves fast.
   procedure Apply_Iterm_Relax
     (S : in out State; A : Axis; R : Runtime; Previous_Iterm : Iterm; Gyro_Rate : Rate;
      Iterm_Error_Rate : in out Signal; Current_Setpoint : Rate; Angle_Mode, Recording : Boolean)
   is
      Setpoint_Lpf : Signal;
      Setpoint_Hpf : Deadband_Width_F;
      --  Angle mode relaxes at a fifth of the setpoint threshold.
      Threshold    : constant Float range 8.0 .. 40.0 :=
        (if Angle_Mode then Iterm_Relax_Setpoint_Threshold * 0.2 else Iterm_Relax_Setpoint_Threshold);
   begin
      PT1_Apply (S.Filters.Windup (A), Current_Setpoint, Setpoint_Lpf);
      Setpoint_Hpf := Constrain_F (abs (Current_Setpoint - Setpoint_Lpf), 0.0, Signal_Bound);
      if R.Iterm_Relax /= Off then
         if A /= Yaw or else R.Iterm_Relax in RPY | RPY_Inc then
            declare
               Factor : constant Unit_Interval :=
                 Float'Max (0.0, 1.0 - Setpoint_Hpf / Threshold);
               Decreasing : constant Boolean :=
                 (Previous_Iterm > 0.0 and then Iterm_Error_Rate < 0.0)
                 or else (Previous_Iterm < 0.0 and then Iterm_Error_Rate > 0.0);
            begin
               if R.Iterm_Relax in RP_Inc | RPY_Inc and then Decreasing then
                  null;
               elsif R.Iterm_Relax_Type = Setpoint then
                  Iterm_Error_Rate := Iterm_Error_Rate * Factor;
               else
                  Iterm_Error_Rate :=
                    Apply_Deadband_F (Saturate (Setpoint_Lpf - Gyro_Rate), Setpoint_Hpf);
               end if;
               if Recording and then A = Roll then
                  S.Taps.Relax_Set := True;
                  S.Taps.Relax_Hpf := Setpoint_Hpf;
                  S.Taps.Relax_Factor := Factor;
                  S.Taps.Relax_Error := Iterm_Error_Rate;
               end if;
            end;
         end if;
      end if;
   end Apply_Iterm_Relax;

   ------------
   -- Update --
   ------------

   type Level_Kind is (Level_Off, Level_Roll, Level_Roll_Pitch);

   --  The horizon strength: full levelling flat with centered sticks, none
   --  at the angle and stick limits, held to the gain, and smoothed on the
   --  way up. The type bound is the product of the configuration bounds; the
   --  value stays within one in practice.
   subtype Strength is Float range 0.0 .. 600.0;

   procedure Horizon_Strength (S : in out State; R : Runtime; Inp : Inputs; H : out Strength) is
      Inclination : constant Float range 0.0 .. 181.0 :=
        Float (Integer'Max (abs Inp.Attitude (Roll), abs Inp.Attitude (Pitch))) * 0.1;
      Stick       : constant Float range 0.0 .. 1.0 :=
        Float'Max (abs Inp.Deflection (Roll), abs Inp.Deflection (Pitch));
      By_Angle    : constant Float range -20.0 .. 28.0 :=
        (R.Horizon_Limit_Degrees - Inclination) * R.Horizon_Limit_Degrees_Inv;
      By_Sticks   : constant Float range -10.0 .. 21.0 :=
        (R.Horizon_Limit_Sticks - Stick) * R.Horizon_Limit_Sticks_Inv;
      Level       : Float range 0.0 .. 600.0 := (if By_Angle > 0.0 then By_Angle else 0.0);
      Smoothed    : Signal;
   begin
      Level := Level * (if By_Sticks > R.Horizon_Ignore_Sticks then By_Sticks else R.Horizon_Ignore_Sticks);
      Level := Level * R.Horizon_Gain;
      PT1_Apply (S.Filters.Horizon_Smoothing, Level, Smoothed);
      --  The smoothed strength is never negative, which the filter's type
      --  cannot say; the final branch is inert.
      H := (if Level < Smoothed then Level elsif Smoothed > 0.0 then Smoothed else 0.0);
   end Horizon_Strength;

   --  The pitch angle target with a wing's offset in tenths of a degree.
   function Offset_Pitch (Target : Float; Offset : Integer) return Float
     with Global => null,
          Pre  => Target in -1.6e6 .. 1.6e6 and then Offset in -32_768 .. 32_767,
          Post => Offset_Pitch'Result in -1.61e6 .. 1.61e6
   is
   begin
      return Target + Float (Offset) / 10.0;
   end Offset_Pitch;

   --  A wing launch's angle target: the autopilot's, with the pitch offset on
   --  the pitch axis.
   function Launch_Target_Of (Autopilot : Autopilot_Degrees; Offset : Integer; Pitch_Axis : Boolean) return Float
     with Global => null,
          Pre  => Offset in -32_768 .. 32_767,
          Post => Launch_Target_Of'Result in -3_532.0 .. 3_532.0
   is
   begin
      return (if Pitch_Axis then Autopilot + Float (Offset) / 10.0 else Autopilot);
   end Launch_Target_Of;

   --  The pilot's angle target handed over from the launch's by the handover.
   function Blend_Target (Launch : Float; Target : Float; Handover : Unit_Interval) return Float
     with Global => null,
          Pre  => Launch in -3_532.0 .. 3_532.0 and then Target in -1.61e6 .. 1.61e6,
          Post => Blend_Target'Result in -1.62e6 .. 1.62e6
   is
   begin
      return Launch + (Target - Launch) * Handover;
   end Blend_Target;

   --  The angle error rate of a level axis from the stick's angle target,
   --  with a wing build's pitch offset, or the autopilot's in GPS rescue and,
   --  outside a wing build, in position hold while it holds,
   --  the attitude less the trim, the angle feedforward, and the yaw
   --  compensation while rolled or pitched, blended into the acro setpoint
   --  by the horizon strength outside the angle and autopilot modes.
   procedure Level_Setpoint (
      S        : in out State;
      R        : Runtime;
      P        : Profile;
      Inp      : Inputs;
      A        : Level_Axis;
      H        : Strength;
      Setpoint : in out Rate
   ) with Global => null is
      Angle_Limit : constant Float range 10.0 .. 90.0 := Float (P.Angle_Limit);
      Inv         : constant Float range 0.0004 .. 2.1 := 1.0 / Inp.Max_RC_Rate (A);
      Raw_FF      : constant Float range -4.0e6 .. 4.0e6 :=
        Angle_Limit * Inp.Feedforward (A) * R.Angle_Feedforward_Gain * Inv;
      Feedforward : Signal;
      Limit       : Float range 0.0 .. 3_600.0 := Angle_Limit;
      Wanted      : Float range -2.0e6 .. 2.0e6 := Angle_Limit * Setpoint * Inv;
      Target      : Angle_Degrees;
      Current     : constant Float range -211.0 .. 211.0 := Float (Inp.Attitude (A) - Inp.Trims (A)) / 10.0;
      Other       : constant Level_Axis := (if A = Roll then Pitch else Roll);
      Sin_Angle   : Cosine := Sin_Approx (S.Angle_Target (Other) * Rad_Per_Degree);
      Earth_Gain  : constant Float range 0.0 .. 1.0 :=
        (if Inp.GPS_Rescue_Mode or else Inp.Alt_Hold_Mode then 1.0 else R.Angle_Earth_Ref);
      Angle_Rate  : Signal;
      Filtered    : Signal;
   begin
      PT3_Apply (S.Filters.Angle_Feedforward (A), Raw_FF, Feedforward);
      if In_Wing_Build (R) and then A = Pitch then
         Wanted := Offset_Pitch (Wanted, P.Angle_Pitch_Offset);
      end if;
      if Inp.GPS_Rescue_Mode then
         Wanted := Inp.Autopilot_Angle (A);
         Limit := Float (Inp.Autopilot_Max_Angle);
         Feedforward := 0.0;
      end if;
      if Inp.Pos_Hold_Mode and then not In_Wing_Build (R) then
         Feedforward := 0.0;
         if Inp.Autopilot_In_Control then
            Wanted := Inp.Autopilot_Angle (A);
            Limit := 85.0;
         end if;
         Limit := Float'Min (Float (Inp.Autopilot_Max_Angle), Limit);
      end if;
      if In_Wing_Build (R) and then Inp.Launch_Mode then
         declare
            Launch_Target : constant Float range -3_532.0 .. 3_532.0 :=
              Launch_Target_Of (Inp.Autopilot_Angle (A), P.Angle_Pitch_Offset, A = Pitch);
         begin
            Wanted := Blend_Target (Launch_Target, Wanted, Inp.Launch_Handover);
            Limit := Float'Max (Limit, abs Launch_Target);
            Feedforward := Feedforward * Inp.Launch_Handover;
         end;
      end if;
      Target := Constrain_F (Wanted, -Limit, Limit);
      declare
         Error : constant Float range -4_000.0 .. 4_000.0 := Target - Current;
      begin
         Angle_Rate := Saturate (Error * R.Angle_Gain + Feedforward);
      end;
      if A = Roll then
         Sin_Angle := -Sin_Angle;
      end if;
      Angle_Rate := Saturate (Angle_Rate + S.Angle_Yaw_Setpoint * Sin_Angle * Earth_Gain);
      S.Angle_Target (A) := Target;
      S.Taps.Level_Ran (A) := True;
      if A = Roll then
         S.Taps.Angle_Feedforward := Feedforward;
         S.Taps.Sin_Angle := Sin_Angle;
      end if;
      PT3_Apply (S.Filters.Attitude (A), Angle_Rate, Filtered);
      if Inp.Angle_Mode or else Inp.GPS_Rescue_Mode or else Inp.Pos_Hold_Mode or else Inp.Launch_Mode then
         Setpoint := Constrain_F (Filtered, -Rate_Bound, Rate_Bound);
      else
         Setpoint := Constrain_F (Setpoint * (1.0 - H) + Filtered * H, -Rate_Bound, Rate_Bound);
      end if;
   end Level_Setpoint;

   --  The yaw setpoint attenuated by the cosine of the larger angle target
   --  while the craft is levelled, and kept for the roll and pitch
   --  compensation.
   procedure Attenuate_Yaw (
      S        : in out State;
      R        : Runtime;
      Inp      : Inputs;
      H        : Strength;
      Setpoint : in out Rate
   ) with Post => (if not Inp.GPS_Rescue_Mode and then R.Angle_Earth_Ref = 0.0
                   then Setpoint = Setpoint'Old and then S = S'Old);
   procedure Attenuate_Yaw (
      S        : in out State;
      R        : Runtime;
      Inp      : Inputs;
      H        : Strength;
      Setpoint : in out Rate
   ) is
      Gain : constant Float range 0.0 .. 1.0 := (if Inp.GPS_Rescue_Mode then 1.0 else R.Angle_Earth_Ref);
   begin
      if Gain /= 0.0 then
         S.Angle_Yaw_Setpoint := Setpoint;
         declare
            Largest : Float range 0.0 .. 2.2e6 :=
              Gain * Float'Max (abs S.Angle_Target (Roll), abs S.Angle_Target (Pitch));
         begin
            if Inp.Horizon_Mode then
               Largest := Largest * H;
            end if;
            Setpoint := Setpoint * Cos_Approx (Largest * Rad_Per_Degree);
         end;
         S.Taps.Yaw_Attenuated := Setpoint;
         S.Taps.Yaw_Attenuated_Set := True;
      end if;
   end Attenuate_Yaw;

   Chirp_Settle_Time_Us : constant := 750_000;

   --  The chirp excitation for this loop, shaped by its filter: in chirp
   --  mode the sweep on the chirp axis, a sine where that axis levels and
   --  otherwise a cosine scaled down below one hertz, with the sweep repeated
   --  after a settling time until its repeats run out; out of chirp mode the
   --  next axis is taken and everything starts again.
   procedure Chirp_Step
     (C : in out Chirp_Run; Taps : in out Debug_Taps; R : Runtime; Inp : Inputs; Level : Level_Kind;
      Filtered : out Signal)
     with Global => null, No_Inline
   is
      use type Interfaces.Integer_32;
      Excitation : Float range -1.0 .. 1.0 := 0.0;
      Sin_Arg    : Float := 0.0;
      Mode_Now   : constant Boolean := Inp.Chirp_Mode;
      Starting   : constant Boolean := Mode_Now and then not C.Mode_Previous;
      Running    : Boolean;
   begin
      C.Mode_Previous := Mode_Now;
      if Starting then
         Filters.Phase_Comp_Reset (C.Filter);
         C.Repeats_Remaining := R.Chirp_Repeat - 1;
         C.Series_Finished := False;
         C.Settle_Until_Us := 0;
      end if;
      if Mode_Now then
         C.Axis_Toggle := True;
         if C.Settle_Until_Us /= 0 then
            if Clock.Elapsed (Inp.Now_Us, C.Settle_Until_Us) >= 0 then
               C.Settle_Until_Us := 0;
               Adaflight.Chirp.Reset (C.Sweep);
               Filters.Phase_Comp_Reset (C.Filter);
            end if;
         else
            Adaflight.Chirp.Update (C.Sweep, Running);
            if Running then
               Sin_Arg := C.Sweep.Sin_Arg;
               if C.Active_Axis /= Yaw
                 and then (Level = Level_Roll_Pitch or else (Level = Level_Roll and then C.Active_Axis = Roll))
               then
                  Excitation := Sin_Approx (Sin_Arg);
               else
                  Excitation := Cos_Approx (Sin_Arg);
                  if C.Sweep.F_Chirp < 1.0 then
                     Excitation := Excitation * C.Sweep.F_Chirp;
                  end if;
               end if;
            elsif C.Sweep.Is_Finished then
               if C.Repeats_Remaining > 0 then
                  C.Repeats_Remaining := C.Repeats_Remaining - 1;
                  C.Settle_Until_Us := Inp.Now_Us + Chirp_Settle_Time_Us;
               else
                  C.Series_Finished := True;
               end if;
            end if;
         end if;
      elsif C.Axis_Toggle then
         C.Axis_Toggle := False;
         C.Active_Axis := (if C.Active_Axis = Yaw then Roll else Axis'Succ (C.Active_Axis));
         Adaflight.Chirp.Reset (C.Sweep);
         C.Settle_Until_Us := 0;
         C.Repeats_Remaining := 0;
         C.Series_Finished := False;
         Filters.Phase_Comp_Reset (C.Filter);
      end if;
      Filters.Phase_Comp_Apply (C.Filter, Excitation, Filtered);
      Taps.Chirp_Sin_Arg := Sin_Arg;
      Taps.Chirp_Debug_Axis := (if Mode_Now then Axis'Pos (C.Active_Axis) else -1);
      Taps.Chirp_Excitation := Excitation;
   end Chirp_Step;

   Acro_Trainer_Lookahead_Rate_Limit : constant := 500.0;
   Acro_Trainer_Setpoint_Limit       : constant := 1_000.0;

   function Trainer_Sign (X : Float) return Trainer_State is (if X > 0.0 then 1 else -1);

   --  The acro trainer on a level axis outside the angle, horizon, rescue
   --  and hold modes. Past the angle limit with the stick toward it, the
   --  axis holds that limit until the stick reverses, with the setpoint
   --  levelling back to it; short of it, a look ahead that grows with the
   --  gyro rate limits the setpoint before the angle passes it. Either limit
   --  drops the I term. A setpoint past the rate bound is held to it.
   procedure Apply_Acro_Trainer
     (R : Runtime; Inp : Inputs; A : Level_Axis; Axis_State : in out Trainer_State; I_Term : in out Iterm;
      Taps : in out Debug_Taps; Setpoint : in out Rate)
     with Global => null, No_Inline
   is
      Reset_Iterm   : Boolean := False;
      Projected     : Float range -2.0 ** 12 .. 2.0 ** 12 := 0.0;
      Setpoint_Sign : constant Trainer_State := Trainer_Sign (Setpoint);
      Current_Angle : constant Float range -210.0 .. 210.0 := Float (Inp.Attitude (A) - Inp.Trims (A)) / 10.0;
      Angle_Sign    : constant Trainer_State := Trainer_Sign (Current_Angle);
      Result        : Float range -2.0 ** 17 .. 2.0 ** 17 := Setpoint;
   begin
      if Inp.Angle_Mode or else Inp.Horizon_Mode or else Inp.GPS_Rescue_Mode or else Inp.Alt_Hold_Mode
        or else Inp.Pos_Hold_Mode
      then
         return;
      end if;
      if Axis_State /= 0 and then Axis_State /= Setpoint_Sign then
         Axis_State := 0;
      end if;
      if abs Current_Angle > R.Acro_Trainer_Angle_Limit and then Axis_State = 0 and then Angle_Sign = Setpoint_Sign then
         Axis_State := Angle_Sign;
         Reset_Iterm := True;
      end if;
      if Axis_State /= 0 then
         Result := Constrain_F
           ((R.Acro_Trainer_Angle_Limit * Float (Angle_Sign) - Current_Angle) * R.Acro_Trainer_Gain,
            -Acro_Trainer_Setpoint_Limit, Acro_Trainer_Setpoint_Limit);
      else
         declare
            Check_Interval : constant Float range 0.0 .. 0.2 :=
              Constrain_F (abs Inp.Gyro (A) / Acro_Trainer_Lookahead_Rate_Limit, 0.0, 1.0) * R.Acro_Trainer_Lookahead;
            Projected_Sign : Trainer_State;
         begin
            Projected := Inp.Gyro (A) * Check_Interval + Current_Angle;
            Projected_Sign := Trainer_Sign (Projected);
            if abs Projected > R.Acro_Trainer_Angle_Limit and then Projected_Sign = Setpoint_Sign then
               Result := (R.Acro_Trainer_Angle_Limit * Float (Projected_Sign) - Projected) * R.Acro_Trainer_Gain;
               Reset_Iterm := True;
            end if;
         end;
      end if;
      if Reset_Iterm then
         I_Term := 0.0;
      end if;
      if Axis'Pos (A) = R.Acro_Trainer_Debug_Axis then
         Taps.Acro_Set := True;
         Taps.Acro_Angle := Current_Angle;
         Taps.Acro_State := Axis_State;
         Taps.Acro_Correction := Result;
         Taps.Acro_Projected := Projected;
      end if;
      Setpoint := Constrain_F (Result, -Rate_Bound, Rate_Bound);
   end Apply_Acro_Trainer;

   use type Interfaces.Integer_32;

   Crash_Detection_Delay_Us : constant := 1_000_000;

   --  Crash recovery once the delay after the detection has passed: the yaw
   --  error held to its limit, roll and pitch levelled through the angle gain
   --  while an accelerometer is present, the I term dropped, and the recovery
   --  ended after its time limit or once the craft is slow and, with an
   --  accelerometer, level.
   procedure Handle_Crash_Recovery
     (S : in out State; R : Runtime; Mode : Crash_Recovery_Mode; Inp : Inputs; A : Axis;
      Gyro_Rate : Rate; Setpoint : in out Rate; Error_Rate : in out Float)
     with Pre  => Error_Rate in -2.0 * Rate_Bound .. 2.0 * Rate_Bound,
          Post => Error_Rate in -2.0 * Rate_Bound .. 2.0 * Rate_Bound
   is
      function Since return Interfaces.Integer_32 is (Clock.Elapsed (Inp.Now_Us, S.Crash_Detected_Us));
   begin
      if not S.In_Crash_Recovery or else Since <= R.Crash_Time_Delay_Us then
         return;
      end if;
      if Mode = Beep then
         S.Crash_Beep := True;
      end if;
      if A = Yaw then
         Error_Rate := Constrain_F (Error_Rate, -R.Crash_Limit_Yaw, R.Crash_Limit_Yaw);
      elsif Inp.Acc_Present then
         declare
            Error_Angle : constant Float range -210.0 .. 210.0 :=
              Float (-(Inp.Attitude (A) - Inp.Trims (A))) / 10.0;
         begin
            Setpoint := Error_Angle * R.Angle_Gain;
            Error_Rate := Setpoint - Gyro_Rate;
         end;
      end if;
      S.Data (A).I := 0.0;
      if Since > R.Crash_Time_Limit_Us
        or else (Inp.Motor_Mix_Range < 1.0
                 and then abs Inp.Gyro (Roll) < R.Crash_Recovery_Rate
                 and then abs Inp.Gyro (Pitch) < R.Crash_Recovery_Rate
                 and then abs Inp.Gyro (Yaw) < R.Crash_Recovery_Rate)
      then
         if Inp.Acc_Present then
            if Interfaces.Integer_32 (abs (Inp.Attitude (Roll) - Inp.Trims (Roll))) < R.Crash_Recovery_Angle_Dd
              and then Interfaces.Integer_32 (abs (Inp.Attitude (Pitch) - Inp.Trims (Pitch)))
                       < R.Crash_Recovery_Angle_Dd
            then
               S.In_Crash_Recovery := False;
               S.Crash_Beep := False;
            end if;
         else
            S.In_Crash_Recovery := False;
            S.Crash_Beep := False;
         end if;
      end if;
   end Handle_Crash_Recovery;

   --  Crash detection while armed with the gyro in range: a saturated mixer,
   --  a D term delta and an error rate past their thresholds, and a setpoint
   --  under its threshold start the recovery, or request the disarm when so
   --  configured; a recovery still inside its delay ends when the error rate
   --  drops or the setpoint rises, and any recovery ends when disarmed.
   procedure Detect_Crash
     (S : in out State; R : Runtime; Mode : Crash_Recovery_Mode; Inp : Inputs; A : Axis;
      Delta_Rate : Signal; Error_Rate : Float)
     with Post => (if not Inp.Armed then not S.In_Crash_Recovery)
   is
   begin
      if Inp.Armed then
         if Inp.Motor_Mix_Range >= 1.0 and then not S.In_Crash_Recovery
           and then abs Delta_Rate > R.Crash_Dterm_Threshold
           and then abs Error_Rate > R.Crash_Gyro_Threshold
           and then abs Inp.Setpoint (A) < R.Crash_Setpoint_Threshold
         then
            if Mode = Disarm then
               S.Crash_Disarm_Requested := True;
            else
               S.In_Crash_Recovery := True;
               S.Crash_Detected_Us := Inp.Now_Us;
            end if;
         end if;
         if S.In_Crash_Recovery
           and then Clock.Elapsed (Inp.Now_Us, S.Crash_Detected_Us) < R.Crash_Time_Delay_Us
           and then (abs Error_Rate < R.Crash_Gyro_Threshold
                     or else abs Inp.Setpoint (A) > R.Crash_Setpoint_Threshold)
         then
            S.In_Crash_Recovery := False;
            S.Crash_Beep := False;
         end if;
      elsif S.In_Crash_Recovery then
         S.In_Crash_Recovery := False;
         S.Crash_Beep := False;
      end if;
   end Detect_Crash;

   Launch_Max_Rate     : constant Float := 100.0;
   Launch_Min_Rate     : constant Float := 5.0;
   Launch_Angle_Window : constant Float := 10.0;
   Launch_Yaw_Iterm_Limit : constant Float := 50.0;

   --  The launch control setpoint: twice the stick's deflection within a
   --  half, scaled to the launch rate, on pitch alone or on every axis, and
   --  on pitch run down to the minimum rate over the last ten degrees before
   --  the angle limit, zero past it.
   function Launch_Setpoint (R : Runtime; Inp : Inputs; A : Axis) return Rate
     with Post => abs Launch_Setpoint'Result <= Launch_Max_Rate
   is
      Result : Float range -Launch_Max_Rate .. Launch_Max_Rate := 0.0;
   begin
      if A = Pitch or else R.Launch_Control /= Pitch_Only then
         declare
            Stick : constant Float range -0.5 .. 0.5 :=
              Constrain_F (Inp.Deflection (A), -0.5, 0.5);
         begin
            Result := Launch_Max_Rate * Stick * 2.0;
         end;
      end if;
      if A = Pitch and then R.Launch_Control_Angle_Limit > 0 and then Result > 0.0 then
         declare
            Current_Angle : constant Float range -210.0 .. 210.0 :=
              Float (Inp.Attitude (Pitch) - Inp.Trims (Pitch)) / 10.0;
            Limit         : constant Float range 1.0 .. 80.0 := Float (R.Launch_Control_Angle_Limit);
         begin
            if Current_Angle >= Limit then
               Result := 0.0;
            else
               declare
                  Angle_Delta : constant Float range 0.0 .. 300.0 := Limit - Current_Angle;
               begin
                  if Angle_Delta <= Launch_Angle_Window then
                     Result :=
                       Constrain_F (Scale_Range_F (Angle_Delta, 0.0, Launch_Angle_Window, Launch_Min_Rate, Result),
                                    -Launch_Max_Rate, Launch_Max_Rate);
                  end if;
               end;
            end if;
         end;
      end if;
      return Result;
   end Launch_Setpoint;

   --  The terms held while launch control is active: the yaw I term within
   --  its launch limit, and in the pitch-only mode the roll P and I terms
   --  and the yaw P term at zero and the pitch I term at or above zero.
   procedure Hold_Launch_Terms (S : in out State; Mode : Launch_Control_Mode)
     with Post => S.Previous_Gyro_Dterm = S.Previous_Gyro_Dterm'Old
                  and then S.Level_Mode_Start_Us = S.Level_Mode_Start_Us'Old
   is
      Yaw_Limit : constant Float := (if Mode = Full then Launch_Yaw_Iterm_Limit else 0.0);
   begin
      S.Data (Yaw).I := Constrain_F (S.Data (Yaw).I, -Yaw_Limit, Yaw_Limit);
      if Mode = Pitch_Only then
         S.Data (Roll).P := 0.0;
         S.Data (Roll).I := 0.0;
         S.Data (Yaw).P := 0.0;
         S.Data (Pitch).I := (if 0.0 > S.Data (Pitch).I then 0.0 else S.Data (Pitch).I);
      end if;
   end Hold_Launch_Terms;

   --  The landing disarm: once the throttle has risen, with the sticks
   --  centred and the RC throttle low, or below the landing altitude while
   --  altitude hold or GPS rescue owns the throttle, a jerk past the
   --  threshold requests the disarm, half again as sensitive below that
   --  altitude under the autopilot.
   procedure Disarm_On_Impact (S : in out State; R : Runtime; Inp : Inputs)
     with Global => null
   is
      Autopilot   : constant Boolean := Inp.Alt_Hold_Mode or else Inp.GPS_Rescue_Mode;
      Sensitivity : constant Float range 1.0 .. 1.5 :=
        (if Autopilot and then Inp.Below_Landing_Altitude then 1.5 else 1.0);
   begin
      if Inp.Throttle_Raised
        and then (if Autopilot then Inp.Below_Landing_Altitude
                  else Inp.Max_Deflection < 0.05 and then Inp.RC_Throttle < 0.05)
        and then Inp.Jerk_Magnitude * Sensitivity > R.Landing_Disarm_Threshold
      then
         S.Landing_Disarm_Requested := True;
      end if;
   end Disarm_On_Impact;

   --  The S term: the unscaled setpoint over the axis's largest rate times
   --  the S gain, times its factor.
   function S_Term_Of (Setpoint : Rate; Max_RC_Rate : Max_Rate; S_Gain : Gain; Factor : Signal) return Signal
     with Global => null
   is
      Base : constant Float := Setpoint / Max_RC_Rate * 1000.0 * Float (S_Gain) * S_Term_Scale;
   begin
      pragma Assert (Base in -4.2e7 .. 4.2e7);
      return Saturate (Base * Factor);
   end S_Term_Of;

   --  A wing's setpoint attenuation: one below the axis's window, falling
   --  smoothly to zero above it. A zero-width window steps at its center and
   --  gives one there.
   function SPA_Of (Setpoint : Rate; Center : Setting_16; Width : Setting_16) return Unit_Interval is
     (1.0 - (if Width = 0 then (if abs Setpoint > Float (Center) then 1.0 else 0.0)
             else Smooth_Step_Up_Transition (abs Setpoint, Float (Center), Float (Width))));

   --  The terms the setpoint attenuation scales in its mode, none in a level
   --  mode.
   procedure Apply_SPA (T : in out Terms; Mode : SPA_Kind; SPA : Unit_Interval) is
   begin
      case Mode is
         when PID_Terms =>
            T.P := T.P * SPA;
            T.D := T.D * SPA;
            T.I := T.I * SPA;
         when I_Term =>
            T.I := T.I * SPA;
         when PD_I_Freeze =>
            T.P := T.P * SPA;
            T.D := T.D * SPA;
         when I_Freeze | Off =>
            null;
      end case;
   end Apply_SPA;

   procedure Update (S : in out State; R : Runtime; P : Profile; Inp : Inputs) is
      External   : constant Boolean := Inp.GPS_Rescue_Mode or else Inp.Alt_Hold_Mode or else Inp.Pos_Hold_Mode
        or else (In_Wing_Build (R) and then Inp.Launch_Mode);
      Recording  : constant Boolean := Recorded (Inp);
      --  Outside chirp mode one more step resets the excitation, which then stays zero.
      Chirping   : constant Boolean := Inp.Chirp_Mode or else S.Chirp.Axis_Toggle;
      P_Scaled   : constant Boolean := Scales_P (R, P.TPA_Terms);
      Gyro_Dterm : Axis_Signals;
      Level      : Level_Kind := Level_Off;
      H          : Strength := 0.0;
      Chirp_Filtered : Signal := 0.0;
      Detecting  : Boolean;
   begin
      if In_Wing_Build (R) then
         for A in Axis loop
            S.SPA (A) := SPA_Of (Inp.Setpoint (A), P.SPA_Center (A), P.SPA_Width (A));
         end loop;
      end if;
      S.Crash_Disarm_Requested := False;
      S.Landing_Disarm_Requested := False;
      if Inp.Angle_Mode or else Inp.Horizon_Mode or else Inp.GPS_Rescue_Mode or else Inp.Launch_Mode then
         Level := (if R.Level_Race_Mode and then not External then Level_Roll else Level_Roll_Pitch);
         if S.Level_Mode_Start_Us = 0 or else (External and then not S.Previous_External) then
            S.Level_Mode_Start_Us := Inp.Now_Us;
         end if;
         if Inp.Horizon_Mode then
            Horizon_Strength (S, R, Inp, H);
         end if;
      else
         S.Level_Mode_Start_Us := 0;
      end if;
      S.Previous_External := External;
      Detecting := (P.Crash_Recovery /= Off or else Inp.GPS_Rescue_Mode) and then not Inp.Gyro_Overflow
        and then Clock.Elapsed (Inp.Now_Us, S.Level_Mode_Start_Us) > Crash_Detection_Delay_Us;
      if Inp.Anti_Gravity_Enabled then
         S.Anti_Gravity_Throttle_D := Constrain_F
           (S.Anti_Gravity_Throttle_D * Float (R.Anti_Gravity_Gain), 0.0, Throttle_D_Bound * 251.0);
         S.Iterm_Accelerator := S.Anti_Gravity_Throttle_D * Anti_Gravity_KI;
      else
         S.Anti_Gravity_Throttle_D := 0.0;
         S.Iterm_Accelerator := 0.0;
      end if;
      S.Taps.Iterm_Accelerator := S.Iterm_Accelerator;
      if Recording then
         S.Taps.Level_Ran := (others => False);
         S.Taps.Yaw_Attenuated_Set := False;
         S.Taps.Relax_Set := False;
         S.Taps.D_Max_Set := (others => False);
         S.Taps.P_Boost := 1.0;
         S.Taps.Acro_Set := False;
         for A in Level_Axis loop
            S.Taps.D_Raw_Delta (A) := (S.Taps.Previous_Raw_Gyro (A) - Inp.Gyro (A)) * R.PID_Frequency / 25.0;
            S.Taps.Previous_Raw_Gyro (A) := Inp.Gyro (A);
         end loop;
      end if;
      for A in Axis loop
         PID_Filters.Apply_Dterm (S.Filters, A, Inp.Gyro (A), Gyro_Dterm (A));
      end loop;
      if R.Iterm_Rotation then
         Rotate_Iterm (S, R, Inp.Gyro);
      end if;
      if R.Landing_Disarm_Threshold > 0.0 then
         Disarm_On_Impact (S, R, Inp);
      end if;
      if Chirping then
         Chirp_Step (S.Chirp, S.Taps, R, Inp, Level, Chirp_Filtered);
      end if;
      for A in Axis loop
         declare
            Setpoint       : Rate := Inp.Setpoint (A);
            Gyro_Rate      : constant Rate := Inp.Gyro (A);
            Previous_Iterm : Iterm;
            Error_Rate     : Float;
            Iterm_Error    : Signal;
            Ki             : Float;
            Iterm_Limit    : Float;
            Iterm_Change   : Float;
            Setpoint_Delta : Rate := Inp.Feedforward (A);
            Term           : Float;
            Unscaled_Setpoint : Rate;
         begin
            if R.Max_Velocity (A) /= 0.0 then
               Acceleration_Limit (S, A, R, Setpoint);
            end if;
            if Chirping and then A = S.Chirp.Active_Axis then
               Setpoint := Constrain_F (Setpoint + R.Chirp_Amplitude (A) * Chirp_Filtered, -Rate_Bound, Rate_Bound);
            end if;
            S.Axis_In_Angle_Mode (A) := False;
            if A /= Yaw then
               if Level = Level_Roll_Pitch or else (Level = Level_Roll and then A = Roll) then
                  S.Axis_In_Angle_Mode (A) := True;
                  Level_Setpoint (S, R, P, Inp, A, H, Setpoint);
               end if;
            elsif Level = Level_Roll_Pitch then
               Attenuate_Yaw (S, R, Inp, H, Setpoint);
            end if;
            Unscaled_Setpoint := Setpoint;
            if In_Wing_Build (R) then
               if not S.Axis_In_Angle_Mode (A) and then S.TPA_Factor_S (A) > 0.0 and then S.TPA_Factor > 0.0
                 and then not (A = Yaw and then P.Yaw_Type = Diff_Thrust)
               then
                  Setpoint := Wing_Setpoint (Setpoint, S.TPA_Factor_S (A), S.TPA_Factor);
               end if;
               if Recording then
                  S.Taps.Wing_Setpoint_In (A) := Unscaled_Setpoint;
                  S.Taps.Wing_Setpoint_Out (A) := Setpoint;
               end if;
            end if;
            if A /= Yaw and then S.Acro_Trainer_Active and then not S.In_Crash_Recovery
              and then not Inp.Launch_Control_Active
            then
               Apply_Acro_Trainer
                 (R, Inp, A, S.Acro_Trainer_Axis_State (A), S.Data (A).I, S.Taps, Setpoint);
            end if;
            if Inp.Angle_Mode and then S.Axis_In_Angle_Mode (A) then
               Setpoint_Delta := 0.0;
            end if;
            if Inp.Launch_Control_Active then
               Setpoint := Launch_Setpoint (R, Inp, A);
            end if;
            if A = Yaw and then Inp.Yaw_Spin_Detected then
               Setpoint := 0.0;
            end if;
            Error_Rate := Setpoint - Gyro_Rate;
            Handle_Crash_Recovery (S, R, P.Crash_Recovery, Inp, A, Gyro_Rate, Setpoint, Error_Rate);
            Previous_Iterm := S.Data (A).I;
            Iterm_Error := Error_Rate;
            if not Inp.Launch_Control_Active and then not S.In_Crash_Recovery then
               Apply_Iterm_Relax
                 (S, A, R, Previous_Iterm, Gyro_Rate, Iterm_Error, Setpoint, Inp.Angle_Mode, Recording);
               Error_Rate := Setpoint - Gyro_Rate;
            end if;
            Term := R.Coefficient (A).Kp * Error_Rate;
            S.Data (A).P := Saturate (if P_Scaled then Term * TPA_Factor_Of (S, R, A) else Term);
            if A = Yaw then
               declare
                  Filtered : Signal;
               begin
                  PID_Filters.Apply_Yaw_P (S.Filters, S.Data (A).P, Filtered);
                  S.Data (A).P := Filtered;
               end;
            end if;
            Ki := R.Coefficient (A).Ki;
            Iterm_Limit := R.Iterm_Limit;
            if Inp.Launch_Control_Active then
               Ki := R.Launch_Control_Ki;
            elsif A = Yaw then
               Iterm_Limit := R.Iterm_Limit_Yaw;
               S.Iterm_Accelerator := 0.0;
            end if;
            Iterm_Change := (Ki + S.Iterm_Accelerator) * R.Dt;
            Iterm_Change := Iterm_Change * Iterm_Error;
            if In_Wing_Build (R) and then P.SPA_Mode (A) /= Off then
               Iterm_Change := Iterm_Change * S.SPA (A);
            end if;
            S.Data (A).I := Adaflight.Maths.Saturation.Saturate_Within (Previous_Iterm + Iterm_Change, Iterm_Limit);
            S.Previous_PID_Setpoint (A) := Setpoint;
            if R.Coefficient (A).Kd > 0.0 and then not Inp.Launch_Control_Active then
               declare
                  Gyro_Delta : constant Signal :=
                    Saturate ((-(Gyro_Dterm (A) - S.Previous_Gyro_Dterm (A))) * R.PID_Frequency);
                  Pre_TPA_D  : Float := R.Coefficient (A).Kd * Gyro_Delta;
                  Multiplier : Float := 1.0;
                  Range_Out  : Signal;
                  Smoothed   : Signal;
               begin
                  if Detecting then
                     Detect_Crash (S, R, P.Crash_Recovery, Inp, A, Gyro_Delta, Error_Rate);
                  end if;
                  if R.D_Max_Percent (A) > 1.0 then
                     PT2_Apply (S.Filters.D_Max_Range (A), Gyro_Delta, Range_Out);
                     declare
                        Gyro_Factor     : constant Float := abs Range_Out * R.D_Max_Gyro_Gain;
                        Setpoint_Factor : constant Float := abs Setpoint_Delta * R.D_Max_Setpoint_Gain;
                        Boost           : constant Float := Float'Max (Gyro_Factor, Setpoint_Factor);
                     begin
                        Multiplier := Multiplier + (R.D_Max_Percent (A) - 1.0) * Boost;
                        PT2_Apply (S.Filters.D_Max_Lowpass (A), Saturate (Multiplier), Smoothed);
                        Multiplier := Float'Min (Smoothed, R.D_Max_Percent (A));
                        if Recording then
                           S.Taps.D_Max_Set (A) := True;
                           S.Taps.D_Max_Gyro_Factor (A) := Gyro_Factor;
                           S.Taps.D_Max_Setpoint_Factor (A) := Setpoint_Factor;
                           S.Taps.D_Max_Multiplier (A) := Multiplier;
                        end if;
                     end;
                  end if;
                  Pre_TPA_D := Pre_TPA_D * Multiplier;
                  if Recording and then A /= Yaw then
                     S.Taps.D_Pre_TPA (A) := Pre_TPA_D;
                  end if;
                  S.Data (A).D := Saturate (Pre_TPA_D * TPA_Factor_Of (S, R, A));
               end;
            else
               S.Data (A).D := 0.0;
               if Recording and then A /= Yaw then
                  S.Taps.D_Pre_TPA (A) := 0.0;
               end if;
            end if;
            S.Previous_Gyro_Dterm (A) := Gyro_Dterm (A);
            S.Data (A).F := (if Inp.Launch_Control_Active then 0.0 else R.Coefficient (A).Kf) * Setpoint_Delta;
            if Inp.Yaw_Spin_Detected then
               S.Data (A).I := 0.0;
               if A /= Yaw then
                  S.Data (A).P := 0.0;
                  S.Data (A).D := 0.0;
                  S.Data (A).F := 0.0;
               end if;
            end if;
            if Inp.Launch_Control_Active then
               Hold_Launch_Terms (S, R.Launch_Control);
            end if;
            if A /= Yaw and then S.Anti_Gravity_Throttle_D > Small_Throttle_D then
               declare
                  Attenuated : constant Float range 0.0 .. Throttle_D_Bound * 251.0 :=
                    (if abs Setpoint <= 50.0 then S.Anti_Gravity_Throttle_D
                     else S.Anti_Gravity_Throttle_D / Float'Max (abs Setpoint / 50.0, 1.0));
                  Boost      : constant Float := 1.0 + Attenuated * R.Anti_Gravity_P_Gain;
               begin
                  S.Data (A).P := Saturate (S.Data (A).P * Boost);
                  if Recording and then A = Pitch then
                     S.Taps.P_Boost := Boost;
                  end if;
               end;
            end if;
            if In_Wing_Build (R) then
               S.Data (A).S := S_Term_Of
                 (Unscaled_Setpoint, Inp.Max_RC_Rate (A), P.Gains (A).S,
                  (if P.TPA_Terms = PDS then S.TPA_Factor_S (A) else 1.0));
               if Recording then
                  S.Taps.S_Base (A) := S_Term_Of (Unscaled_Setpoint, Inp.Max_RC_Rate (A), P.Gains (A).S, 1.0);
                  S.Taps.S_After (A) := S.Data (A).S;
               end if;
               Apply_SPA (S.Data (A), (if S.Axis_In_Angle_Mode (A) then Off else P.SPA_Mode (A)), S.SPA (A));
               S.Data (A).Sum :=
                 Saturate (S.Data (A).P + S.Data (A).I + S.Data (A).D + S.Data (A).F + S.Data (A).S);
            else
               S.Data (A).Sum := Saturate (S.Data (A).P + S.Data (A).I + S.Data (A).D + S.Data (A).F);
            end if;
         end;
      end loop;
      if not S.Stabilisation_Enabled or else Inp.Gyro_Overflow
        or else (In_Wing_Build (R) and then R.Fixed_Wing and then Inp.Passthru_Mode)
      then
         for A in Axis loop
            S.Data (A) := (others => 0.0);
         end loop;
      elsif Inp.Zero_Throttle_Iterm_Reset then
         for A in Axis loop
            S.Data (A).I := 0.0;
         end loop;
      end if;
   end Update;

end Adaflight.PID_Controller;
