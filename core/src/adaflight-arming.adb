with Adaflight.Plan_Build;

package body Adaflight.Arming with SPARK_Mode is
   use type Interfaces.Integer_64;

   --  The reason names in one text, each at its start for its length. The text ends with room for a
   --  longest one, so every slice stays within it by its types.
   Disable_Name_Pool_Length : constant := 235;
   Disable_Name_Text : constant String (1 .. Disable_Name_Pool_Length + 12) :=
     "NOGYROFAILSAFERXLOSSNOT_DISARMEDBOXFAILSAFERUNAWAYCRASHTHROTTLEANGLEBOOTGRACENOPREARMLOADCALIBCLICMSBSTM"
     & "SPPARALYZEGPSRESCUE_SWDSHOT_TELEMREBOOT_REQDDSHOT_BBANGNO_ACC_CALMOTOR_PROTOFLIP_SWITCHALT_HOLD_SWPOS_HO"
     & "LD_SWAUTOPILOT_SWARM_SWITCH            ";
   type Disable_Name_Start is range 0 .. Disable_Name_Pool_Length;
   type Disable_Name_Length is range 3 .. 12;
   Disable_Name_Starts : constant array (Disable_Reason) of Disable_Name_Start :=
     (No_Gyro => 0, Failsafe_Active => 6, Rx_Loss => 14, Not_Disarmed => 20, Box_Failsafe => 32,
      Runaway_Disarm => 43, Crash_Disarm => 50, Throttle => 55, Angle => 63, Boot_Grace => 68, No_Prearm => 77,
      CPU_Load => 85, Calibrating => 89, CLI_Open => 94, CMS_Open => 97, BST_Open => 100, MSP_Open => 103,
      Paralyzed => 106, No_GPS_Fix => 114, Rescue_Switch => 117, DShot_Telemetry => 126, Reboot_Required => 137,
      DShot_Bitbang => 148, Acc_Uncalibrated => 159, Motor_Protocol => 169, Crash_Flip_Block => 180,
      Alt_Hold_Switch => 191, Pos_Hold_Switch => 202, Autopilot_Switch => 213, Arm_Switch => 225);
   Disable_Name_Lengths : constant array (Disable_Reason) of Disable_Name_Length :=
     (No_Gyro => 6, Failsafe_Active => 8, Rx_Loss => 6, Not_Disarmed => 12, Box_Failsafe => 11, Runaway_Disarm => 7,
      Crash_Disarm => 5, Throttle => 8, Angle => 5, Boot_Grace => 9, No_Prearm => 8, CPU_Load => 4,
      Calibrating => 5, CLI_Open => 3, CMS_Open => 3, BST_Open => 3, MSP_Open => 3, Paralyzed => 8, No_GPS_Fix => 3,
      Rescue_Switch => 9, DShot_Telemetry => 11, Reboot_Required => 11, DShot_Bitbang => 11, Acc_Uncalibrated => 10,
      Motor_Protocol => 11, Crash_Flip_Block => 11, Alt_Hold_Switch => 11, Pos_Hold_Switch => 11,
      Autopilot_Switch => 12, Arm_Switch => 10);

   function Disable_Name (R : Disable_Reason) return String is
     (Disable_Name_Text (Natural (Disable_Name_Starts (R)) + 1
                         .. Natural (Disable_Name_Starts (R)) + Natural (Disable_Name_Lengths (R))));

   Arm_Delay_Ms               : constant := 500;
   Stick_Delay_Ms             : constant := 50;
   Stick_Autorepeat_Ms        : constant := 250;
   Failsafe_Power_On_Delay_Us : constant := 5_000_000;

   Only_Calibrating : constant Disable_Set := (Calibrating => True, others => False);

   --  A pulse in microseconds on the unit stick range, and a span of pulses.
   subtype Pulse_Us is Float range -1.0e4 .. 1.0e4;
   function Normalized (Pulse : Pulse_Us) return Float is ((Pulse - 1_500.0) * 2.0 / 1_000.0);
   function Span_Normalized (Pulse : Pulse_Us) return Float is (Pulse * 2.0 / 1_000.0);

   function Combo (Roll, Pitch, Yaw, Throttle : Stick_Position) return Stick_Positions is
     (0 => Roll, 1 => Pitch, 2 => Yaw, 3 => Throttle);

   --  Whether the flight plan's part and the rescue plan's part of the mode
   --  selection run: the settings ask for them and the build has the flight
   --  plan, so a build without it leaves that code out.
   function Plan_Built (C : Settings) return Boolean is (Adaflight.Plan_Build.Enabled and then C.Flight_Plan);
   function Rescue_Plan_Built (C : Settings) return Boolean is
     (Adaflight.Plan_Build.Enabled and then C.Rescue_Plan);

   procedure Bump (N : in out Small_Count) is
   begin
      if N < Small_Count'Last then
         N := N + 1;
      end if;
   end Bump;

   procedure Request (B : in out Beeps; Tone : Beep; Count : Small_Count := 0)
     with Global => null,
          Post   => (if Tone = Silence then B.Silenced and then B.Sound = Silence
                     else B.Silenced = B.Silenced'Old and then B.Sound /= Silence)
   is
      function Shared (T : Beep) return Beep is (if T = Confirmation_Tones then Warning_Tones else T);
   begin
      Bump (B.Calls);
      B.Last := Tone;
      B.Count := Count;
      if Tone = Silence then
         B.Silenced := True;
      end if;
      if Tone = Silence or else B.Sound = Silence or else Shared (Tone) <= Shared (B.Sound) then
         B.Sound := Tone;
         B.Sound_Count := Count;
      end if;
   end Request;

   --  The one-based position of the first set reason, zero for none.
   function First_Reason (D : Disable_Set) return Reason_Index is
   begin
      for R in Disable_Reason loop
         if D (R) then
            return Disable_Reason'Pos (R) + 1;
         end if;
      end loop;
      return 0;
   end First_Reason;

   function Is_Calibrating (C : Settings; Ready : Readiness) return Boolean is
     ((C.Sensors.Gyro and then not Ready.Gyro_Calibrated)
      or else (C.Sensors.Acc and then not Ready.Acc_Calibrated)
      or else (C.Sensors.Baro and then not Ready.Baro_Calibrated)
      or else (C.Sensors.Mag and then not Ready.Mag_Calibrated))
     with Pre => Ready.Sensed;

   --  The boxes with a condition present, from one pass over the conditions.
   function Present_Boxes (Conds : Modes.Conditions) return Modes.Mask
     with Post => (for all B in Modes.Box => Present_Boxes'Result (B) = Modes.Condition_Present (Conds, B))
   is
      use type Modes.Box;
      Result : Modes.Mask := (others => False);
   begin
      for I in Modes.Condition_Index loop
         if Modes.Usable (Conds (I).Span) or else Conds (I).Linked_To /= Modes.Arm then
            Result (Conds (I).Mode) := True;
         end if;
         pragma Loop_Invariant
           (for all B in Modes.Box =>
              Result (B) = (for some J in Modes.Condition_Index'First .. I =>
                              Conds (J).Mode = B
                              and then (Modes.Usable (Conds (J).Span) or else Conds (J).Linked_To /= Modes.Arm)));
      end loop;
      return Result;
   end Present_Boxes;

   --  An accelerometer without a calibration blocks arming when a mode or
   --  the launch control angle limit would read it.
   function Acc_Needs_Calibration (C : Settings; Present : Modes.Mask; Ready : Readiness) return Boolean is
     (C.Sensors.Acc and then not Ready.Acc_Has_Calibration
      and then (Present (Modes.Angle)
                or else Present (Modes.Horizon)
                or else Present (Modes.Alt_Hold)
                or else Present (Modes.Pos_Hold)
                or else Present (Modes.GPS_Rescue)
                or else (C.Launch_Wing and then C.Fixed_Wing and then Present (Modes.Launch))
                or else Present (Modes.Cam_Stab)
                or else Present (Modes.Calib)
                or else Present (Modes.Acro_Trainer)
                or else (Present (Modes.Launch_Control) and then C.Launch_Control_Angle_Limit /= 0)
                or else (C.OSD_Feature and then Ready.OSD_Needs_Acc)
                or else (C.GPS_Rescue_Built and then C.Failsafe_GPS_Rescue)))
     with Pre => Ready.Sensed;

   --  GPS rescue is configured as the failsafe procedure or by its box.
   function Rescue_Configured (C : Settings; Rescue_Box : Boolean) return Boolean is
     (C.GPS_Rescue_Built and then C.Rescue_Available and then (C.Failsafe_GPS_Rescue or else Rescue_Box));

   ----------
   -- Init --
   ----------

   procedure Init (S : out State; C : Settings; Conds : Modes.Conditions) is
   begin
      S := (others => <>);
      S.Disabled (Boot_Grace) := True;
      S.Sticks_Arm := not Modes.Condition_Present (Conds, Modes.Arm) and then C.Stick_Arming;
   end Init;

   ---------------------
   -- Throttle_Status --
   ---------------------

   function Throttle_Status (C : Settings; Channels : RC_Command.Channel_Values; Three_D_Switch : Boolean)
                             return Throttle_Level
   is
      Value     : constant Float := Normalized (Channels (RC_Command.Throttle_Channel));
      Min_Check : constant Float := Normalized (Float (C.Min_Check));
   begin
      if C.Three_D then
         if Three_D_Switch or else C.Switched_Mode_3D then
            if Value < Min_Check then
               return Throttle_Low;
            end if;
         elsif abs (Value - Normalized (Float (C.Mid_RC))) < Span_Normalized (Float (C.Deadband_3D_Throttle)) then
            return Throttle_Low;
         end if;
      elsif Value < Min_Check then
         return Throttle_Low;
      end if;
      return Throttle_High;
   end Throttle_Status;

   ----------------------
   -- Throttle_Percent --
   ----------------------

   function Throttle_Percent (C : Settings; Channels : RC_Command.Channel_Values; Three_D_Switch : Boolean)
                              return Integer
   is
      subtype Unit is Float range -1.0 .. 1.0;
      Value    : constant Unit :=
        Float'Max (-1.0, Float'Min (1.0, Normalized (Channels (RC_Command.Throttle_Channel))));
      Fraction : Unit := 0.0;
   begin
      if C.Three_D and then not Three_D_Switch and then not C.Switched_Mode_3D then
         declare
            Mid      : constant Float := Normalized (Float (C.Mid_RC));
            Deadband : constant Float := Span_Normalized (Float (C.Deadband_3D_Throttle));
         begin
            --  The quotients stay within the unit range in the reference's
            --  domain; the bounds and the zero divisor guard are inert there
            --  (DESIGN.md D24).
            if Value > Mid + Deadband then
               declare
                  Divisor : constant Float := 1.0 - Mid - Deadband;
               begin
                  if Divisor > 0.0 then
                     Fraction := Float'Max (-1.0, Float'Min (1.0, (Value - Mid - Deadband) / Divisor));
                  end if;
               end;
            elsif Value < Mid - Deadband then
               declare
                  Divisor : constant Float := Mid - Deadband + 1.0;
               begin
                  if Divisor > 0.0 then
                     Fraction := Float'Max (-1.0, Float'Min (1.0, (Value - Mid + Deadband) / Divisor));
                  end if;
               end;
            end if;
         end;
      else
         declare
            Min_Check : constant Float := Normalized (Float (C.Min_Check));
            Divisor   : constant Float := 1.0 - Min_Check;
         begin
            if Divisor > 0.0 then
               Fraction := Float'Max (0.0, Float'Min (1.0, (Value - Min_Check) / Divisor));
            end if;
            if C.Three_D and then Three_D_Switch and then C.Switched_Mode_3D then
               Fraction := -Fraction;
            end if;
         end;
      end if;
      return Integer (Float'Truncation (Fraction * 100.0));
   end Throttle_Percent;

   -------------------
   -- Update_Status --
   -------------------

   procedure Log (L : in out Command_Log; Command : DShot_Command) is
   begin
      if L.Count < Command_Slot'Last then
         L.Items (L.Count + 1) := Command;
      end if;
      Bump (L.Count);
   end Log;

   --  The motors' spin direction, sent with a DShot protocol outside 3D.
   procedure Set_Spin_Direction (C : Settings; Direction : DShot_Command; Out_Step : in out Outputs) is
   begin
      if C.DShot and then not C.Three_D then
         Log (Out_Step.DShot_Commands, Direction);
      end if;
   end Set_Spin_Direction;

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
   ) is
      Three_D_Switch : constant Boolean := Modes.Is_Active (M, Modes.Three_D);
      Arm_Switch_On  : constant Boolean := Modes.Is_Active (M, Modes.Arm);
      Present        : Modes.Mask;
   begin
      if S.Armed then
         --  The crash flip switch off while armed returns to normal flight,
         --  or disarms and holds arming off until the pilot disarms.
         if S.Crash_Flip_Active and then not Modes.Is_Active (M, Modes.Crash_Flip) then
            if not C.Crashflip_Auto_Rearm then
               S.Disabled (Crash_Flip_Block) := True;
               S.Disarm_Requested := False;
               Disarm (S, C, M, Crash_Flip, Now_Us, Out_Step);
            else
               Set_Spin_Direction (C, Spin_Direction_Normal, Out_Step);
               S.Crash_Flip_Active := False;
            end if;
         end if;
         return;
      end if;
      Present := Present_Boxes (Conds);
      if S.Disabled (Boot_Grace) and then Now_Us / 1_000 >= Time_Us (C.Boot_Grace_Time) * 1_000
        and then (not C.DShot or else Ready.DShot_Streaming)
      then
         S.Disabled (Boot_Grace) := False;
      end if;
      --  An arm switch left on while the link was down must not arm when
      --  the link returns.
      if not S.Sticks_Arm then
         if not S.Had_Rx and then Ready.Rx_Signal and then Arm_Switch_On then
            S.Disabled (Not_Disarmed) := True;
         elsif Ready.Rx_Signal and then not Arm_Switch_On then
            S.Disabled (Not_Disarmed) := False;
         end if;
         S.Had_Rx := Ready.Rx_Signal;
      end if;
      if S.Disabled (Crash_Flip_Block) and then S.Disarm_Requested then
         S.Disabled (Crash_Flip_Block) := False;
      end if;
      S.Disabled (Box_Failsafe) := Modes.Is_Active (M, Modes.Failsafe);
      S.Disabled (Alt_Hold_Switch) := Modes.Is_Active (M, Modes.Alt_Hold);
      S.Disabled (Pos_Hold_Switch) := Modes.Is_Active (M, Modes.Pos_Hold);
      if Plan_Built (C) then
         S.Disabled (Autopilot_Switch) := Modes.Is_Active (M, Modes.Autopilot);
      end if;
      S.Disabled (Throttle) := Throttle_Status (C, Channels, Three_D_Switch) /= Throttle_Low;
      S.Disabled (Angle) := not Ready.Upright and then not Modes.Is_Active (M, Modes.Crash_Flip);
      S.Disabled (CPU_Load) := Ready.Late_Permille > Interfaces.Unsigned_32 (C.CPU_Late_Limit);
      S.Disabled (Calibrating) := (Gyro_Cal_Starts and then C.Sensors.Gyro) or else Is_Calibrating (C, Ready);
      if Present (Modes.Prearm) then
         S.Disabled (No_Prearm) :=
           not (Modes.Is_Active (M, Modes.Prearm) and then (not S.Armed_With_Prearm or else C.Prearm_Allow_Rearm));
      end if;
      --  With GPS rescue configured, arming waits for a fix with enough
      --  satellites, unless allowed without one, armed before, or crash
      --  flipping, and is disabled while the rescue switch is on.
      if Rescue_Configured (C, Present (Modes.GPS_Rescue)) then
         S.Disabled (No_GPS_Fix) :=
           not (C.Rescue_Arming_Without_Fix or else (Ready.GPS_Fix and then Ready.GPS_Sats >= C.Rescue_Min_Sats)
                or else S.Was_Ever_Armed or else Modes.Is_Active (M, Modes.Crash_Flip));
         S.Disabled (Rescue_Switch) := Modes.Is_Active (M, Modes.GPS_Rescue);
      end if;
      S.Disabled (DShot_Telemetry) := Ready.DShot_Telemetry and then not Ready.DShot_Telemetry_Active;
      S.Disabled (DShot_Bitbang) := Ready.Bitbang_Active and then not Ready.Bitbang_OK;
      if Modes.Is_Active (M, Modes.Paralyze) then
         S.Disabled (Paralyzed) := True;
      end if;
      S.Disabled (Acc_Uncalibrated) := Acc_Needs_Calibration (C, Present, Ready);
      if not Ready.Motor_Protocol_Enabled then
         S.Disabled (Motor_Protocol) := True;
      end if;
      if not S.Sticks_Arm then
         if not Arm_Switch_On then
            S.Disabled (Runaway_Disarm) := False;
            S.Disabled (Crash_Disarm) := False;
         end if;
         declare
            --  The calibration alone does not latch the switch when the first
            --  arm calibrates, nor the throttle alone in 3D without its switch.
            Ignore_Gyro     : constant Boolean :=
              C.Gyro_Cal_On_First_Arm
              and then (for all R in Disable_Reason =>
                          (if R /= Arm_Switch and then R /= Calibrating then not S.Disabled (R)));
            Ignore_Throttle : constant Boolean :=
              C.Three_D and then not Three_D_Switch and then not C.Switched_Mode_3D
              and then (for all R in Disable_Reason =>
                          (if R /= Arm_Switch and then R /= Throttle then not S.Disabled (R)));
         begin
            if Arming_Disabled (S) and then not Ignore_Gyro and then not Ignore_Throttle and then Arm_Switch_On then
               S.Disabled (Arm_Switch) := True;
            elsif not Arm_Switch_On then
               S.Disabled (Arm_Switch) := False;
            end if;
         end;
      end if;
   end Update_Status;

   ------------
   -- Disarm --
   ------------

   procedure Set_Mode_Override (S : in out State; B : Modes.Box; Enabled : Boolean) is
   begin
      S.Mode_Overrides (B) := Enabled;
   end Set_Mode_Override;

   procedure Clear_Mode_Overrides (S : in out State) is
   begin
      S.Mode_Overrides := (others => False);
   end Clear_Mode_Overrides;

   procedure Disarm
     (S        : in out State;
      C        : Settings;
      M        : Modes.State;
      Reason   : Disarm_Reason;
      Now_Us   : Time_Us;
      Out_Step : in out Outputs)
   is
   begin
      Clear_Mode_Overrides (S);
      Bump (Out_Step.Disarm_Calls);
      S.Last_Disarm_Reason := Reason;
      if S.Armed then
         if not S.Crash_Flip_Active then
            S.Was_Ever_Armed := True;
         end if;
         S.Armed := False;
         S.Last_Disarm_Us := Now_Us;
         if C.Launch_Wing then
            Wing_Launch.Init (S.Wing);
         end if;
         if Modes.Is_Active (M, Modes.Crash_Flip) or else Launch_Control_Active (S) then
            Out_Step.OSD_Stats := Suppress_Stats;
         end if;
         if not S.Crash_Flip_Active then
            Bump (Out_Step.Stats_Disarms);
         end if;
         S.Crash_Flip_Active := False;
         Set_Spin_Direction (C, Spin_Direction_Normal, Out_Step);
         if not (S.Disabled (Runaway_Disarm) or else S.Disabled (Crash_Disarm)) then
            Request (Out_Step.Beeper, Disarm_Tone);
         end if;
      end if;
   end Disarm;

   -------------
   -- Try_Arm --
   -------------

   --  Launch control arms only by a switch, with the launch box active, the
   --  motors running or airmode on, no 3D, and no flight mode selected.
   function Can_Use_Launch_Control (S : State; C : Settings; M : Modes.State) return Boolean is
     (not C.Fixed_Wing and then not S.Sticks_Arm and then Modes.Is_Active (M, Modes.Launch_Control)
      and then (not C.Motor_Stop or else M.Airmode_Enabled) and then not C.Three_D
      and then (for all F in Flight_Mode => not S.Flight_Modes (F)));

   Beacon_Guard_Delay_Us      : constant := 1_200_000;
   Runaway_Sum_Threshold      : constant Float := 600.0;
   Runaway_Activate_Delay_Us  : constant := 75_000;
   Runaway_Stick_Percent      : constant Float := 15.0;
   Runaway_Sum_Limit          : constant Float := 100.0;
   Runaway_Gyro_Limit_RP      : constant := 15;
   Runaway_Gyro_Limit_Yaw     : constant := 50;
   Runaway_High_Throttle      : constant := 75;

   function Sticks_Active (Deflection_Abs : Axis_Deflections; Limit : Float) return Boolean is
     (for some A in Axes.Axis => Deflection_Abs (A) * 100.0 >= Limit);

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
   ) is
      Cal_Starts : Boolean := False;
   begin
      --  The first arming calibration starts once; the status check sees it
      --  running.
      if C.Gyro_Cal_On_First_Arm then
         Bump (Out_Step.First_Arm_Gyro_Cal);
         if not S.First_Arm_Cal_Started then
            S.First_Arm_Cal_Started := True;
            Cal_Starts := True;
         end if;
      end if;
      Update_Status (S, C, M, Conds, Ready, Channels, Now_Us, Out_Step, Gyro_Cal_Starts => Cal_Starts);
      if not Arming_Disabled (S) then
         if S.Armed then
            return;
         end if;
         --  A DShot beacon command in the last 1.2 s holds the arming back,
         --  and the attempt is kept for the next pass.
         if Now_Us - Ready.Last_Beacon_Us < Beacon_Guard_Delay_Us then
            if S.Trying = Not_Trying then
               S.Trying := (if Can_Use_Launch_Control (S, C, M) then Trying_Launch_Control else Trying_Normal);
            end if;
            return;
         end if;
         if C.DShot then
            if not C.ESC_Sensor and then Ready.DShot_Telemetry then
               Bump (Out_Step.Telemetry_Cleans);
               if C.DShot_EDT then
                  Log (Out_Step.DShot_Commands, Extended_Telemetry_Enable);
               end if;
            end if;
            S.Crash_Flip_Active := Modes.Is_Active (M, Modes.Crash_Flip);
            Set_Spin_Direction
              (C, (if S.Crash_Flip_Active then Spin_Direction_Reversed else Spin_Direction_Normal), Out_Step);
         end if;
         if not S.Crash_Flip_Active
           and then (Can_Use_Launch_Control (S, C, M) or else S.Trying = Trying_Launch_Control)
           and then S.Launch = Launch_Disabled
         then
            S.Launch := Launch_Active;
         end if;
         Out_Step.OSD_Stats := Allow_Stats;
         Bump (Out_Step.RPM_Limiter_Resets);
         if C.Launch_Wing then
            Wing_Launch.Arm
              (S.Wing, Switch_On => Modes.Is_Active (M, Modes.Launch), Fixed_Wing => C.Fixed_Wing,
               Acc_Present => C.Sensors.Acc, Inp => Ready.Launch_Sensed);
            Bump (Out_Step.TPA_Speed_Resets);
         end if;
         S.Armed := True;
         Bump (Out_Step.RC_Stats_Arms);
         S.Trying := Not_Trying;
         S.Runaway_Deactivate_Us := 0;
         S.Runaway_Accumulated_Us := 0;
         S.Runaway_Trigger_Us := 0;
         if Modes.Condition_Present (Conds, Modes.Prearm) then
            S.Armed_With_Prearm := True;
         end if;
         Bump (Out_Step.Headfree_Offsets);
         S.Disarm_At := Now_Us + Time_Us (C.Auto_Disarm_Delay) * 1_000_000;
         S.Last_Disabled_Reason := 0;
         if C.GPS_Feature then
            Bump (Out_Step.GPS_Home_Resets);
            Out_Step.GPS_Heading_Blocked := True;
            Request
              (Out_Step.Beeper,
               (if Ready.GPS_Fix and then Ready.GPS_Sats >= C.Rescue_Min_Sats then GPS_Fix_Arm_Tone
                else GPS_No_Fix_Arm_Tone));
         else
            Request (Out_Step.Beeper, Arm_Tone);
         end if;
         Bump (Out_Step.Stats_Arms);
      else
         S.Trying := Not_Trying;
         if not (First_Arm_Gyro_Cal_Running or else Cal_Starts) then
            declare
               Reason : constant Reason_Index := First_Reason (S.Disabled);
            begin
               if S.Last_Disabled_Reason /= Reason then
                  S.Last_Disabled_Reason := Reason;
                  Request (Out_Step.Beeper, Warning_Tones, Reason);
               end if;
            end;
         end if;
      end if;
   end Try_Arm;

   ----------------
   -- Process_Rx --
   ----------------

   --  Adds an open stable spell's time to the accumulated time and closes it.
   procedure End_Stable_Spell (S : in out State; Now_Us : Time_Us)
     with Global => null,
          Post => S.Armed = S.Armed'Old and then S.Launch = S.Launch'Old and then S.Disabled = S.Disabled'Old
   is
   begin
      if S.Runaway_Deactivate_Us /= 0 then
         S.Runaway_Accumulated_Us := S.Runaway_Accumulated_Us + (Now_Us - S.Runaway_Deactivate_Us);
      end if;
      S.Runaway_Deactivate_Us := 0;
   end End_Stable_Spell;

   --  Stable flight ends the runaway check: the throttle above the
   --  deactivation level with the sticks active, or above twice it, with every
   --  sum under its limit for the delay, halved at high throttle, summed over
   --  the stable spells.
   procedure Deactivate_Runaway_Check
     (S : in out State; C : Settings; M : Modes.State; PID_Sums : Axis_Sums; Deflection_Abs : Axis_Deflections;
      Percent : Natural; Throttle_Active : Boolean; Now_Us : Time_Us)
     with Pre  => Percent <= 100,
          Post => S.Armed = S.Armed'Old and then S.Launch = S.Launch'Old and then S.Disabled = S.Disabled'Old
   is
      In_Stable_Flight : Boolean := False;
   begin
      if not C.Motor_Stop or else M.Airmode_Enabled or else Throttle_Active then
         declare
            Low : constant Natural := C.Runaway_Deactivate_Throttle;
            Mid : constant Natural := Integer'Min (Low * 2, Runaway_High_Throttle);
         begin
            if ((Percent >= Low and then Sticks_Active (Deflection_Abs, Runaway_Stick_Percent)) or else Percent >= Mid)
              and then abs PID_Sums (Axes.Pitch) < Runaway_Sum_Limit
              and then abs PID_Sums (Axes.Roll) < Runaway_Sum_Limit
              and then abs PID_Sums (Axes.Yaw) < Runaway_Sum_Limit
            then
               In_Stable_Flight := True;
               if S.Runaway_Deactivate_Us = 0 then
                  S.Runaway_Deactivate_Us := Now_Us;
               end if;
            end if;
         end;
      end if;
      if In_Stable_Flight then
         if S.Runaway_Deactivate_Us = 0 then
            S.Runaway_Deactivate_Us := Now_Us;
         end if;
         declare
            Delay_Ms : constant Natural := (if Percent >= Runaway_High_Throttle then C.Runaway_Deactivate_Delay / 2
                                            else C.Runaway_Deactivate_Delay);
            Stable_Us : constant Interfaces.Integer_64 :=
              Interfaces.Integer_64 (Clock.Elapsed (Now_Us, S.Runaway_Deactivate_Us))
              + Interfaces.Integer_64 (S.Runaway_Accumulated_Us);
         begin
            if Stable_Us > Interfaces.Integer_64 (Delay_Ms) * 1_000 then
               S.Runaway_Check_Disabled := True;
            end if;
         end;
      else
         End_Stable_Spell (S, Now_Us);
      end if;
   end Deactivate_Runaway_Check;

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
   ) is
      Three_D_Switch  : constant Boolean := Modes.Is_Active (M, Modes.Three_D);
      Throttle_Active : constant Boolean := Throttle_Status (C, Channels, Three_D_Switch) /= Throttle_Low;
      Percent         : constant Natural := abs Throttle_Percent (C, Channels, Three_D_Switch);
      In_Launch       : constant Boolean := S.Launch = Launch_Active;
   begin
      if C.Three_D and then not Modes.Is_Active (M, Modes.Arm) then
         Disarm (S, C, M, Switch, Now_Us, Out_Step);
      end if;
      if Now_Us > Failsafe_Power_On_Delay_Us and then not Failsafe_Monitoring then
         Out_Step.Start_Failsafe_Monitoring := True;
      end if;
      if S.Armed then
         if Percent >= C.Airmode_Threshold then
            S.Throttle_Raised := True;
         end if;
         if M.Airmode_Enabled and then not In_Launch then
            S.Airmode_Active := S.Throttle_Raised;
         end if;
      else
         S.Throttle_Raised := False;
         S.Airmode_Active := False;
      end if;
      if S.Armed and then (S.Airmode_Active or else Throttle_Active or else In_Launch or else C.Fixed_Wing) then
         Out_Step.Iterm_Reset := C.Launch_Wing and then Wing_Launch.Holds_Iterm (S.Wing);
         Out_Step.Stabilisation_On := True;
      else
         Out_Step.Iterm_Reset := True;
         Out_Step.Stabilisation_On := C.PID_At_Min_Throttle;
      end if;
      if S.Runaway_Paused then
         End_Stable_Spell (S, Now_Us);
      end if;
      if S.Armed and then C.Runaway_Prevention and then not S.Runaway_Check_Disabled and then not S.Runaway_Paused
        and then not S.Crash_Flip_Active and then not C.Fixed_Wing
      then
         Deactivate_Runaway_Check (S, C, M, PID_Sums, Deflection_Abs, Percent, Throttle_Active, Now_Us);
         S.Runaway_Taps.Deactivating := S.Runaway_Deactivate_Us /= 0;
         S.Runaway_Taps.Deactivate_Ms :=
           (if S.Runaway_Deactivate_Us = 0 then S.Runaway_Accumulated_Us / 1_000
            else (Interfaces.Unsigned_32'Mod (Clock.Elapsed (Now_Us, S.Runaway_Deactivate_Us))
                  + S.Runaway_Accumulated_Us) / 1_000);
      else
         S.Runaway_Taps.Deactivating := False;
         S.Runaway_Taps.Deactivate_Ms := 0;
      end if;
      if S.Armed then
         if In_Launch and then Percent > C.Launch_Trigger_Throttle then
            S.Launch := Launch_Triggered;
            Bump (Out_Step.Iterm_Resets);
         end if;
      elsif S.Launch = Launch_Triggered then
         if C.Launch_Trigger_Reset and then not Modes.Is_Active (M, Modes.Launch_Control) then
            S.Launch := Launch_Disabled;
         end if;
      else
         S.Launch := Launch_Disabled;
      end if;
   end Process_Rx;

   ----------------------
   -- Process_PID_Loop --
   ----------------------

   procedure Process_PID_Loop (
      S            : in out State;
      C            : Settings;
      M            : Modes.State;
      PID_Sums     : Axis_Sums;
      Gyro_Abs_Dps : Axis_Rates_Dps;
      Channels     : RC_Command.Channel_Values;
      Now_Us       : Time_Us;
      Out_Step     : in out Outputs
   ) is
   begin
      if S.Armed and then not C.Fixed_Wing and then C.Runaway_Prevention and then not S.Runaway_Check_Disabled
        and then not S.Runaway_Paused and then not S.Crash_Flip_Active and then not S.Flight_Modes (GPS_Rescue_Mode)
        and then (not C.Motor_Stop or else M.Airmode_Enabled
                  or else Throttle_Status (C, Channels, Modes.Is_Active (M, Modes.Three_D)) /= Throttle_Low)
      then
         if (abs PID_Sums (Axes.Pitch) >= Runaway_Sum_Threshold
             or else abs PID_Sums (Axes.Roll) >= Runaway_Sum_Threshold
             or else abs PID_Sums (Axes.Yaw) >= Runaway_Sum_Threshold)
           and then (Gyro_Abs_Dps (Axes.Pitch) > Runaway_Gyro_Limit_RP
                     or else Gyro_Abs_Dps (Axes.Roll) > Runaway_Gyro_Limit_RP
                     or else Gyro_Abs_Dps (Axes.Yaw) > Runaway_Gyro_Limit_Yaw)
         then
            if S.Runaway_Trigger_Us = 0 then
               S.Runaway_Trigger_Us := Now_Us + Runaway_Activate_Delay_Us;
            elsif Clock.Elapsed (Now_Us, S.Runaway_Trigger_Us) > 0 then
               S.Disabled (Runaway_Disarm) := True;
               Disarm (S, C, M, Runaway_Takeoff, Now_Us, Out_Step);
            end if;
         else
            S.Runaway_Trigger_Us := 0;
         end if;
         S.Runaway_Taps.Enabled := True;
         S.Runaway_Taps.Activating := S.Runaway_Trigger_Us /= 0;
      else
         S.Runaway_Trigger_Us := 0;
         S.Runaway_Taps.Enabled := False;
         S.Runaway_Taps.Activating := False;
      end if;
   end Process_PID_Loop;

   ---------------------
   -- Stick_Positions --
   ---------------------

   --  The stick combinations: arming and disarming, the calibrations, the
   --  profiles, the trims, and the dashboard, once per hold.
   procedure Process_Sticks (
      S        : in out State;
      C        : Settings;
      M        : Modes.State;
      Conds    : Modes.Conditions;
      Sensed   : Inputs;
      Ready    : Readiness;
      Channels : RC_Command.Channel_Values;
      Now_Us   : Time_Us;
      Delta_Us : Natural;
      Out_Step : in out Outputs
   ) with Pre => S.Armed or else Ready.Sensed
   is
      Min_Check : constant Float := Normalized (Float (C.Min_Check));
      Max_Check : constant Float := Normalized (Float (C.Max_Check));
      Held_Ms   : constant Natural := Delta_Us / 1_000;
      Current   : Stick_Positions;
   begin
      for Ch in RC_Command.Channel loop
         declare
            Value : constant Float := Normalized (Channels (Ch));
            Above : constant Boolean := Value > Min_Check;
            Below : constant Boolean := Value < Max_Check;
         begin
            Current (Ch) :=
              (if Above and then Below then Center elsif Above then High elsif Below then Low else Unplaced);
         end;
      end loop;
      if Current = S.Sticks then
         if S.Hold_Ms <= Hold_Time'Last - Held_Ms then
            S.Hold_Ms := S.Hold_Ms + Held_Ms;
         end if;
      else
         S.Hold_Ms := 0;
         S.Do_Not_Repeat := False;
      end if;
      S.Sticks := Current;

      if not S.Sticks_Arm then
         if Modes.Is_Active (M, Modes.Arm) then
            S.Disarm_Ticks := 0;
            Try_Arm
              (S, C, M, Conds, Sensed.First_Arm_Gyro_Cal_Running, Ready, Channels, Now_Us, Out_Step);
         else
            S.Trying := Not_Trying;
            S.Disarm_Requested := True;
            S.Last_Disabled_Reason := 0;
            --  After a link loss the switch disarms only on validated frames,
            --  or on the failsafe switch, and only after three repeats.
            if S.Armed and then (Sensed.Failsafe_Receiving or else Modes.Is_Active (M, Modes.Failsafe)) then
               S.Disarm_Ticks := (S.Disarm_Ticks + 1) mod 256;
               if S.Disarm_Ticks > 3 then
                  Disarm (S, C, M, Switch, Now_Us, Out_Step);
               end if;
            end if;
         end if;
      elsif Current = Combo (Center, Center, Low, Low) then
         if S.Hold_Ms >= Arm_Delay_Ms and then not S.Do_Not_Repeat then
            S.Do_Not_Repeat := True;
            S.Disarm_Requested := True;
            S.Trying := Not_Trying;
            if S.Armed then
               Disarm (S, C, M, Sticks, Now_Us, Out_Step);
            else
               Request (Out_Step.Beeper, Disarm_Repeat_Tone);
               S.Hold_Ms := S.Hold_Ms - Stick_Autorepeat_Ms;
               S.Do_Not_Repeat := False;
               S.Disabled (Runaway_Disarm) := False;
               S.Disabled (Crash_Disarm) := False;
            end if;
         end if;
         return;
      elsif Current = Combo (Center, Center, High, Low)
        and then not Modes.Is_Active (M, Modes.Stick_Command_Disable)
      then
         if S.Hold_Ms >= Arm_Delay_Ms and then not S.Do_Not_Repeat then
            S.Do_Not_Repeat := True;
            if not S.Armed then
               Try_Arm
                 (S, C, M, Conds, Sensed.First_Arm_Gyro_Cal_Running, Ready, Channels, Now_Us, Out_Step);
               if Trying_To_Arm (S) or else (S.Disabled = Only_Calibrating and then C.Gyro_Cal_On_First_Arm) then
                  S.Do_Not_Repeat := False;
               end if;
            else
               S.Last_Disabled_Reason := 0;
            end if;
         end if;
         return;
      else
         S.Trying := Not_Trying;
      end if;

      if S.Armed or else S.Do_Not_Repeat or else S.Hold_Ms <= Stick_Delay_Ms
        or else S.Disabled (Runaway_Disarm) or else S.Disabled (Crash_Disarm)
      then
         return;
      end if;
      S.Do_Not_Repeat := True;
      if Sensed.Joystick_Active or else Modes.Is_Active (M, Modes.Stick_Command_Disable) then
         return;
      end if;
      if Current = Combo (Center, Low, Low, Low) then
         Out_Step.Commands (Gyro_Calibration) := True;
         if C.GPS_Feature then
            Bump (Out_Step.GPS_Home_Resets);
         end if;
         if C.Sensors.Baro then
            Out_Step.Commands (Baro_Ground_Level) := True;
         end if;
         return;
      end if;
      if C.Inflight_Acc_Cal and then Current = Combo (High, High, Low, Low) then
         if S.Inflight.Measurement_Done then
            S.Inflight.Measurement_Done := False;
            S.Inflight.Save_Pending := True;
         else
            S.Inflight.Armed := not S.Inflight.Armed;
            Request (Out_Step.Beeper, (if S.Inflight.Armed then Acc_Calibration_Tone else Acc_Calibration_Fail_Tone));
         end if;
         return;
      end if;
      if Current = Combo (Low, Center, Low, Low) then
         Out_Step.Commands (PID_Profile_1) := True;
         return;
      elsif Current = Combo (Center, High, Low, Low) then
         Out_Step.Commands (PID_Profile_2) := True;
         return;
      elsif Current = Combo (High, Center, Low, Low) then
         Out_Step.Commands (PID_Profile_3) := True;
         return;
      end if;
      if Current = Combo (High, Low, Low, Low) then
         Bump (Out_Step.Saves);
      end if;
      if Current = Combo (Center, Low, Low, High) then
         Out_Step.Commands (Acc_Calibration) := True;
         return;
      end if;
      if Current = Combo (Center, Low, High, High) then
         Out_Step.Commands (Mag_Calibration) := True;
         return;
      end if;
      if S.Flight_Modes (Angle_Mode) or else S.Flight_Modes (Horizon_Mode) then
         --  Level modes: the sticks trim the accelerometer, and the trims are
         --  saved once the throttle leaves the top.
         if S.Pending_Trim_Save and then Current (RC_Command.Throttle_Channel) /= High then
            Bump (Out_Step.Saves);
            S.Pending_Trim_Save := False;
            return;
         end if;
         declare
            Roll_Delta  : Trim_Delta := 0;
            Pitch_Delta : Trim_Delta := 0;
            Apply       : Boolean := False;
         begin
            if Current = Combo (Center, High, Center, High) then
               Pitch_Delta := 1;
               Apply := True;
            elsif Current = Combo (Center, Low, Center, High) then
               Pitch_Delta := -1;
               Apply := True;
            elsif Current = Combo (High, Center, Center, High) then
               Roll_Delta := 1;
               Apply := True;
            elsif Current = Combo (Low, Center, Center, High) then
               Roll_Delta := -1;
               Apply := True;
            end if;
            if Apply then
               Out_Step.Trim_Roll := Roll_Delta;
               Out_Step.Trim_Pitch := Pitch_Delta;
               S.Pending_Trim_Save := True;
               Request (Out_Step.Beeper, Confirmation_Tones, 1);
               S.Hold_Ms := S.Hold_Ms - Stick_Autorepeat_Ms;
               S.Do_Not_Repeat := False;
               return;
            end if;
         end;
      else
         if Current = Combo (Center, High, Center, High) then
            Out_Step.Commands (Rate_Profile_1) := True;
            return;
         elsif Current = Combo (Center, Low, Center, High) then
            Out_Step.Commands (Rate_Profile_2) := True;
            return;
         elsif Current = Combo (High, Center, Center, High) then
            Out_Step.Commands (Rate_Profile_3) := True;
            return;
         elsif Current = Combo (Low, Center, Center, High) then
            Out_Step.Commands (Rate_Profile_4) := True;
            return;
         end if;
      end if;
      if Current = Combo (Low, High, Center, Low) then
         Out_Step.Commands (Dashboard_Cycling_Off) := True;
      end if;
      if Current = Combo (High, High, Center, Low) then
         Out_Step.Commands (Dashboard_Cycling_On) := True;
      end if;
      if Current = Combo (High, Center, Low, High) then
         Out_Step.Commands (VTX_Band_Up) := True;
      end if;
      if Current = Combo (Low, Center, Low, High) then
         Out_Step.Commands (VTX_Band_Down) := True;
      end if;
      if Current = Combo (High, Center, High, High) then
         Out_Step.Commands (VTX_Channel_Up) := True;
      end if;
      if Current = Combo (Low, Center, High, High) then
         Out_Step.Commands (VTX_Channel_Down) := True;
      end if;
      if C.Camera_Control then
         if Current = Combo (Center, Center, High, Center) then
            Out_Step.Commands (Camera_Enter) := True;
         elsif Current = Combo (Low, Center, Center, Center) then
            Out_Step.Commands (Camera_Left) := True;
         elsif Current = Combo (Center, High, Center, Center) then
            Out_Step.Commands (Camera_Up) := True;
         elsif Current = Combo (High, Center, Center, Center) then
            Out_Step.Commands (Camera_Right) := True;
         elsif Current = Combo (Center, Low, Center, Center) then
            Out_Step.Commands (Camera_Down) := True;
         elsif Current = Combo (Center, High, Center, Low) then
            Out_Step.Commands (Camera_Up_Hold) := True;
         end if;
         if Out_Step.Commands (Camera_Enter) or else Out_Step.Commands (Camera_Left)
           or else Out_Step.Commands (Camera_Up) or else Out_Step.Commands (Camera_Right)
           or else Out_Step.Commands (Camera_Down)
         then
            S.Hold_Ms := S.Hold_Ms - 3 * Stick_Delay_Ms;
            S.Do_Not_Repeat := False;
         end if;
      end if;
   end Process_Sticks;

   -------------------------
   -- Select_Flight_Modes --
   -------------------------

   procedure Set_Mode (S : in out State; Mode : Flight_Mode; On : Boolean; Out_Step : in out Outputs) is
   begin
      if S.Flight_Modes (Mode) /= On then
         S.Flight_Modes (Mode) := On;
         Request (Out_Step.Beeper, Confirmation_Tones, 1);
      end if;
   end Set_Mode;

   --  The launch mode while armed with the launch latched, its switch on, an
   --  accelerometer, no failsafe and the launch not over; leaving it switches
   --  the launch off, and leaving it with the switch before the throw disarms
   --  and, without stick arming, blocks arming until the switch cycles.
   procedure Select_Launch_Mode (
      S        : in out State;
      C        : Settings;
      M        : Modes.State;
      Sensed   : Inputs;
      Now_Us   : Time_Us;
      Out_Step : in out Outputs
   ) is
      Switch_On : constant Boolean := Modes.Is_Active (M, Modes.Launch);
   begin
      if S.Armed and then S.Wing.Latched and then Switch_On and then C.Sensors.Acc
        and then not Sensed.Failsafe_Active and then not Wing_Launch.Is_Terminal (S.Wing)
      then
         Set_Mode (S, Launch_Mode, True, Out_Step);
      elsif S.Flight_Modes (Launch_Mode) then
         declare
            Cancelled : constant Boolean := not Switch_On and then Wing_Launch.Is_Pre_Launch (S.Wing) and then S.Armed;
         begin
            Set_Mode (S, Launch_Mode, False, Out_Step);
            Wing_Launch.Switch_Off (S.Wing);
            if Cancelled then
               if not S.Sticks_Arm then
                  S.Disabled (Arm_Switch) := True;
               end if;
               Disarm (S, C, M, Launch_Abort, Now_Us, Out_Step);
            end if;
         end;
      end if;
   end Select_Launch_Mode;

   --  The flight plan's part of the mode selection: the waypoint capture's
   --  switch, the rescue switch flown as a staged rescue plan, with a descent
   --  where no plan stages or the plan aborts, and the autopilot mode with
   --  the executor's engagement, update and disengagement.
   procedure Select_Autopilot
     (S : in out State; C : Settings; M : Modes.State; Sensed : Inputs; Out_Step : in out Outputs)
     with Global => null
   is
      Switch_Request : Boolean := False;
      Descent        : Boolean := False;
      Aborted        : Boolean := Sensed.Plan_Aborted;
      Requested      : Boolean;
   begin
      Out_Step.Capture_Switch := Modes.Is_Active (M, Modes.WP_Capture);
      Out_Step.Capture_Channels_Valid := Sensed.Channels_Valid;
      if Rescue_Plan_Built (C) then
         if S.Armed and then Modes.Is_Active (M, Modes.GPS_Rescue) and then not Sensed.Failsafe_Active then
            if not S.Rescue_Switch_Staged then
               Bump (Out_Step.Plan_Stage_Calls);
               S.Rescue_Switch_Staged := Sensed.Rescue_Plan_Stages;
               Aborted := Sensed.Staged_Plan_Aborted;
            end if;
            if S.Rescue_Switch_Staged and then Aborted then
               S.Rescue_Switch_Descending := True;
            end if;
            if S.Rescue_Switch_Descending or else not S.Rescue_Switch_Staged then
               Descent := True;
            else
               Switch_Request := True;
            end if;
         else
            S.Rescue_Switch_Staged := False;
            S.Rescue_Switch_Descending := False;
         end if;
      end if;
      Out_Step.Rescue_Descent_Request := Descent;
      if Sensed.Failsafe_Active then
         Requested := Sensed.Failsafe_Autopilot;
      elsif Sensed.Channels_Valid then
         Requested := Modes.Is_Active (M, Modes.Autopilot) or else Switch_Request;
      else
         Requested := S.Flight_Modes (Autopilot_Mode);
      end if;
      if S.Armed and then not S.Flight_Modes (GPS_Rescue_Mode) and then Requested and then C.Sensors.Acc
        and then Sensed.GPS_Sensor and then Sensed.GPS_Fix and then Sensed.Altitude_Available
        and then S.Throttle_Raised
      then
         if not S.Flight_Modes (Autopilot_Mode) then
            Set_Mode (S, Autopilot_Mode, True, Out_Step);
            Bump (Out_Step.Plan_Engages);
         end if;
         Bump (Out_Step.Plan_Updates);
      elsif S.Flight_Modes (Autopilot_Mode) then
         Set_Mode (S, Autopilot_Mode, False, Out_Step);
         Bump (Out_Step.Plan_Disengages);
      end if;
   end Select_Autopilot;

   procedure Select_Flight_Modes (
      S        : in out State;
      C        : Settings;
      M        : Modes.State;
      Conds    : Modes.Conditions;
      Sensed   : Inputs;
      Now_Us   : Time_Us;
      Out_Step : in out Outputs
   ) is
      Horizon_Allowed : Boolean := True;
   begin
      if (Modes.Is_Active (M, Modes.Angle) or else Sensed.Failsafe_Active or else S.Flight_Modes (Alt_Hold_Mode)
          or else S.Flight_Modes (Pos_Hold_Mode) or else (C.Launch_Wing and then S.Flight_Modes (Launch_Mode)))
        and then C.Sensors.Acc
      then
         Horizon_Allowed := False;
         Set_Mode (S, Angle_Mode, True, Out_Step);
      else
         Set_Mode (S, Angle_Mode, False, Out_Step);
      end if;
      if not Rescue_Plan_Built (C) then
         Set_Mode
           (S, GPS_Rescue_Mode,
            S.Armed and then Rescue_Configured (C, Modes.Condition_Present (Conds, Modes.GPS_Rescue))
            and then (Modes.Is_Active (M, Modes.GPS_Rescue)
                      or else (Sensed.Failsafe_Active and then C.Failsafe_GPS_Rescue)),
            Out_Step);
      end if;
      if Plan_Built (C) then
         Select_Autopilot (S, C, M, Sensed, Out_Step);
      end if;
      if C.Launch_Wing then
         Select_Launch_Mode (S, C, M, Sensed, Now_Us, Out_Step);
      end if;
      Set_Mode
        (S, Alt_Hold_Mode,
         S.Armed and then not S.Flight_Modes (GPS_Rescue_Mode) and then not S.Flight_Modes (Launch_Mode)
         and then (Modes.Is_Active (M, Modes.Alt_Hold) or else Sensed.Failsafe_Active
                   or else S.Flight_Modes (Autopilot_Mode)
                   or else (Rescue_Plan_Built (C) and then Out_Step.Rescue_Descent_Request))
         and then C.Sensors.Acc and then C.Altitude_Control and then Sensed.Altitude_Available
         and then S.Throttle_Raised,
         Out_Step);
      Set_Mode
        (S, Pos_Hold_Mode,
         S.Armed and then not S.Flight_Modes (GPS_Rescue_Mode) and then not S.Flight_Modes (Launch_Mode)
         and then (Modes.Is_Active (M, Modes.Pos_Hold) or else Sensed.Failsafe_Active
                   or else S.Flight_Modes (Autopilot_Mode))
         and then C.Sensors.Acc and then C.Position_Control and then S.Throttle_Raised,
         Out_Step);
      if Modes.Is_Active (M, Modes.Horizon) and then Horizon_Allowed and then C.Sensors.Acc then
         Set_Mode (S, Angle_Mode, False, Out_Step);
         Set_Mode (S, Horizon_Mode, True, Out_Step);
      else
         Set_Mode (S, Horizon_Mode, False, Out_Step);
      end if;
      Set_Mode
        (S, Chirp_Mode,
         Modes.Is_Active (M, Modes.Chirp) and then not S.Flight_Modes (Failsafe_Mode)
         and then not S.Flight_Modes (GPS_Rescue_Mode),
         Out_Step);
      Out_Step.Attitude_Fast :=
        S.Flight_Modes (Angle_Mode) or else S.Flight_Modes (Alt_Hold_Mode) or else S.Flight_Modes (Pos_Hold_Mode)
        or else S.Flight_Modes (Horizon_Mode);
      if not Modes.Is_Active (M, Modes.Prearm) and then S.Armed_With_Prearm then
         S.Armed_With_Prearm := False;
      end if;
      Set_Mode
        (S, Mag_Mode, C.Sensors.Mag and then C.Heading_Control and then Modes.Is_Active (M, Modes.Mag), Out_Step);
      if C.Sensors.Acc or else C.Sensors.Mag then
         Set_Mode (S, Headfree_Mode,
                   Modes.Is_Active (M, Modes.Headfree) and then not S.Flight_Modes (GPS_Rescue_Mode), Out_Step);
         if Modes.Is_Active (M, Modes.Head_Adj) and then not S.Flight_Modes (GPS_Rescue_Mode) then
            Bump (Out_Step.Headfree_Offsets);
            if Sensed.Headfree_Offset_Set then
               Request (Out_Step.Beeper, Rx_Set_Tone);
            end if;
         end if;
      end if;
      Set_Mode (S, Passthru_Mode, Modes.Is_Active (M, Modes.Passthru), Out_Step);
      if C.Plane_Mixer then
         Set_Mode (S, Headfree_Mode, False, Out_Step);
      end if;
      --  Telemetry shares its serial ports armed, or with its switch where the
      --  switch is configured.
      if C.Telemetry_Feature then
         declare
            Switched : constant Boolean := Modes.Condition_Present (Conds, Modes.Telemetry);
            Enable   : constant Boolean :=
              (not Switched and then S.Armed) or else (Switched and then Modes.Is_Active (M, Modes.Telemetry));
         begin
            if Enable and then not S.Shared_Port_Telemetry then
               Out_Step.Telemetry_Ports := Release_Shared_Ports;
               S.Shared_Port_Telemetry := True;
            elsif not Enable and then S.Shared_Port_Telemetry then
               Out_Step.Telemetry_Ports := Allocate_Ports;
               S.Shared_Port_Telemetry := False;
            end if;
         end;
      end if;
      Bump (Out_Step.VTX_Channel_Updates);
      if Sensed.VTX_Can_Update then
         Bump (Out_Step.VTX_Button_Checks);
      end if;
      Out_Step.Anti_Gravity := Modes.Is_Active (M, Modes.Anti_Gravity) or else C.Anti_Gravity_Feature;
   end Select_Flight_Modes;

   ----------------------
   -- Process_Rx_Modes --
   ----------------------

   --  The in-flight accelerometer calibration's progress: armed for it and
   --  flying with the throttle above the minimum check and the arm switch off,
   --  the measurement starts; the calibration switch starts it once and keeps
   --  it active; disarmed after a measurement, it is saved.
   procedure Update_Inflight_Calibration
     (S : in out State; C : Settings; M : Modes.State; Channels : RC_Command.Channel_Values)
   is
   begin
      if S.Inflight.Armed and then S.Armed
        and then Normalized (Channels (RC_Command.Throttle_Channel)) > Normalized (Float (C.Min_Check))
        and then not Modes.Is_Active (M, Modes.Arm)
      then
         S.Inflight.Remaining := Acc_Inflight.Measurement_Samples;
         S.Inflight.Armed := False;
      end if;
      if Modes.Is_Active (M, Modes.Calib) then
         if not S.Inflight.Active and then not S.Inflight.Measurement_Done then
            S.Inflight.Remaining := Acc_Inflight.Measurement_Samples;
         end if;
         S.Inflight.Active := True;
      elsif S.Inflight.Measurement_Done and then not S.Armed then
         S.Inflight.Measurement_Done := False;
         S.Inflight.Save_Pending := True;
      end if;
   end Update_Inflight_Calibration;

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
   ) is
      Status        : constant Throttle_Level := Throttle_Status (C, Channels, Modes.Is_Active (M, Modes.Three_D));
      Auto_Delay_Us : constant Time_Us := Time_Us (C.Auto_Disarm_Delay) * 1_000_000;
   begin
      --  Armed with the motors stopped: beep, and disarm after the delay.
      if S.Armed and then C.Motor_Stop and then not C.Fixed_Wing and then not C.Three_D
        and then not M.Airmode_Enabled and then not S.Flight_Modes (GPS_Rescue_Mode)
        and then not (Rescue_Plan_Built (C)
                      and then (Sensed.Rescue_Plan_Active or else Sensed.Rescue_Descent_Active))
      then
         if S.Sticks_Arm then
            if Status = Throttle_Low then
               if Auto_Delay_Us > 0 and then Clock.Elapsed (Now_Us, S.Disarm_At) > 0 then
                  Disarm (S, C, M, Throttle_Timeout, Now_Us, Out_Step);
                  S.Armed_Beeper_On := False;
               else
                  Request (Out_Step.Beeper, Armed_Tone);
                  S.Armed_Beeper_On := True;
               end if;
            else
               S.Disarm_At := Now_Us + Auto_Delay_Us;
               if S.Armed_Beeper_On then
                  Request (Out_Step.Beeper, Silence);
                  S.Armed_Beeper_On := False;
               end if;
            end if;
         elsif Status = Throttle_Low then
            Request (Out_Step.Beeper, Armed_Tone);
            S.Armed_Beeper_On := True;
         elsif S.Armed_Beeper_On then
            Request (Out_Step.Beeper, Silence);
            S.Armed_Beeper_On := False;
         end if;
      else
         S.Disarm_At := Now_Us + Auto_Delay_Us;
      end if;

      if not (Modes.Is_Active (M, Modes.Paralyze) and then not S.Armed) and then not Sensed.CMS_In_Menu then
         Process_Sticks (S, C, M, Conds, Sensed, Ready, Channels, Now_Us, Delta_Us, Out_Step);
      end if;

      if C.Inflight_Acc_Cal then
         Update_Inflight_Calibration (S, C, M, Channels);
      end if;

      Modes.Update (M, Conds, Aux, Now_Us, C.Airmode_Feature, S.Mode_Overrides);
      if S.Crash_Flip_Active then
         Request (Out_Step.Beeper, Crash_Flip_Tone);
      end if;
      Out_Step.Run_Adjustments :=
        not Sensed.CLI_Mode and then not (Modes.Is_Active (M, Modes.Paralyze) and then not S.Armed);

      Select_Flight_Modes (S, C, M, Conds, Sensed, Now_Us, Out_Step);
   end Process_Rx_Modes;

end Adaflight.Arming;
