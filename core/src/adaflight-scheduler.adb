with Adaflight.Clock;
with Adaflight.Maths;

package body Adaflight.Scheduler with SPARK_Mode is
   use type Interfaces.Integer_64;
   subtype Integer_64 is Interfaces.Integer_64;

   Moving_Sum_Count    : constant := 8;
   Exec_Time_Shift     : constant := 7;
   Defer_Mask          : constant Unsigned_32 := 7;
   Start_Loop_Min_Us   : constant := 1;
   Start_Loop_Max_Us   : constant := 12;
   Start_Loop_Down     : constant := 50;
   Start_Loop_Up       : constant := 1;
   Guard_Min_Us        : constant := 3;
   Guard_Max_Us        : constant := 6;
   Guard_Down          : constant := 50;
   Guard_Up            : constant := 1;
   Check_Guard_Us      : constant := 2;
   Age_Expedite_Count  : constant := 1;
   Age_Expedite_Scale  : constant Float := 0.9;
   Gyro_Rate_Count     : constant := 25_000;
   Gyro_Lock_Count     : constant := 50;
   Failsafe_Period_Ms  : constant := 10;

   --  The reference's two-way casts between the signed and the unsigned
   --  32-bit counts, which keep the bit pattern.
   function To_Signed (U : Unsigned_32) return Integer_32 is (Clock.Elapsed (U, 0));

   function To_Unsigned (I : Integer_32) return Unsigned_32 is
     (if I < 0 then Unsigned_32 (Interfaces.Integer_64 (I) + 2 ** 32) else Unsigned_32 (I));

   --  Cycles in tenths and hundredths of a microsecond: the product wraps at
   --  32 bits and the signed quotient truncates.
   function Tenths_Us (C : Settings; Count : Integer_32) return Integer_32 is
     (To_Signed (To_Unsigned (Count) * 10) / Integer_32 (C.Cycles_Per_Us));

   function Hundredths_Us (C : Settings; Count : Integer_32) return Integer_32 is
     (To_Signed (To_Unsigned (Count) * 100) / Integer_32 (C.Cycles_Per_Us));

   --  A wrapped square of a gyro cycle deviation as a float.
   function Square_Of (Deviation : Unsigned_32) return Float
     with Global => null,
          Post   => Square_Of'Result in -2.2E9 .. 2.2E9
   is
      Product : constant Integer_32 := To_Signed (Deviation * Deviation);
   begin
      return Float'Max (-2.2E9, Float'Min (2.2E9, Float (Product)));
   end Square_Of;

   --  A debug value in its 16-bit slot when the debug mode is the one named.
   procedure Set_Debug
     (S : in out State; C : Settings; Mode : Interfaces.Unsigned_8; Index : Debug_Index; Value : Interfaces.Integer_64)
     with Global => null,
          Pre    => Value in -2 ** 40 .. 2 ** 40
   is
      use type Interfaces.Unsigned_8;
   begin
      if C.Debug_Mode = Mode then
         S.Debug (Index) := Interfaces.Integer_16 ((Value + 2 ** 15) mod 2 ** 16 - 2 ** 15);
      end if;
   end Set_Debug;

   function Static (Id : Task_Id) return Static_Priority is (Defaults (Id).Priority);

   --  How a queued task becomes due: by the time since its last run, or by its
   --  check function. Realtime tasks use neither.
   type Turn_Source is (By_Time, By_Check, No_Turn);
   type Turn_Sources is array (Task_Id) of Turn_Source;
   Turns : constant Turn_Sources :=
     (Rx | Alt_Hold | Pos_Hold | OSD => By_Check, Gyro | Filter | PID => No_Turn, others => By_Time);
   pragma Assert
     (for all Id in Task_Id =>
        Turns (Id) = (if Defaults (Id).Priority = Realtime then No_Turn
                      elsif Defaults (Id).Has_Check then By_Check else By_Time));

   function Contains (S : State; Id : Task_Id) return Boolean is
     (for some Q in 0 .. S.Queue_Size - 1 => S.Queue (Q) = Id);

   --  A task joins the queue ahead of the first task of a lower static
   --  priority, so equal priorities keep their order of arrival.
   procedure Queue_Add (S : in out State; Id : Task_Id)
     with Post => S.Queue_Size >= S.Queue_Size'Old
   is
   begin
      if S.Queue_Size = Task_Count or else Contains (S, Id) then
         return;
      end if;
      for Q in 0 .. S.Queue_Size loop
         if Q = S.Queue_Size or else Static (S.Queue (Q)) < Static (Id) then
            for J in reverse Q + 1 .. S.Queue_Size loop
               S.Queue (J) := S.Queue (J - 1);
            end loop;
            S.Queue (Q) := Id;
            S.Queue_Size := S.Queue_Size + 1;
            return;
         end if;
      end loop;
   end Queue_Add;

   procedure Queue_Remove (S : in out State; Id : Task_Id) is
   begin
      for Q in 0 .. S.Queue_Size - 1 loop
         if S.Queue (Q) = Id then
            for J in Q .. S.Queue_Size - 2 loop
               S.Queue (J) := S.Queue (J + 1);
            end loop;
            S.Queue_Size := S.Queue_Size - 1;
            return;
         end if;
      end loop;
   end Queue_Remove;

   function Gyro_Period_Cycles (S : State; C : Settings) return Integer_32 is
     (To_Signed (Micros_To_Cycles (C, To_Unsigned (S.Tasks (Gyro).Period))));

   ----------
   -- Init --
   ----------

   procedure Init (S : out State; C : Settings; Now_Cycles : Cycles) is
      One_Us : constant Unsigned_32 := Micros_To_Cycles (C, 1);
   begin
      S := (Tasks => (others => <>), Queue => (others => System), Queue_Size => 0,
            Checks => <>, Pass => <>, others => <>);
      for T in Task_Id loop
         S.Tasks (T).Period := (if T in Gyro | Filter | PID then C.Gyro_Period_Us else Defaults (T).Period);
      end loop;
      Queue_Add (S, System);
      S.Loop_Start_Min := To_Signed (Micros_To_Cycles (C, Start_Loop_Min_Us));
      S.Loop_Start_Max := To_Signed (Micros_To_Cycles (C, Start_Loop_Max_Us));
      S.Loop_Start_Cycles := S.Loop_Start_Min;
      S.Loop_Start_Down := One_Us / Start_Loop_Down;
      S.Loop_Start_Up := One_Us / Start_Loop_Up;
      S.Guard_Min := To_Signed (Micros_To_Cycles (C, Guard_Min_Us));
      S.Guard_Max := To_Signed (Micros_To_Cycles (C, Guard_Max_Us));
      S.Guard_Cycles := S.Guard_Min;
      S.Guard_Down := One_Us / Guard_Down;
      S.Guard_Up := One_Us / Guard_Up;
      S.Desired_Period_Cycles := Gyro_Period_Cycles (S, C);
      S.Last_Target_Cycles := Now_Cycles;
      S.Next_Timing_Cycles := Now_Cycles;
      S.Window_Cycles := Micros_To_Cycles (C, 1_000_000);
   end Init;

   -----------------
   -- Enable_Gyro --
   -----------------

   procedure Enable_Gyro (S : in out State) is
   begin
      S.Gyro_Enabled := True;
   end Enable_Gyro;

   ----------------------
   -- Set_Task_Enabled --
   ----------------------

   procedure Set_Task_Enabled (S : in out State; Id : Task_Id; Enabled : Boolean) is
   begin
      if Enabled then
         Queue_Add (S, Id);
      else
         Queue_Remove (S, Id);
      end if;
   end Set_Task_Enabled;

   -------------
   -- Enabled --
   -------------

   function Enabled (S : State; Id : Task_Id) return Boolean is (Contains (S, Id));

   ----------
   -- Info --
   ----------

   procedure Set_Built (S : in out State; Built : Task_Set) is
   begin
      S.Built := Built;
   end Set_Built;

   function Build_Number (S : State; Id : Task_Id) return Natural is
      N : Natural := 0;
   begin
      for T in Task_Id'First .. Id loop
         pragma Loop_Invariant (N <= Task_Id'Pos (T));
         exit when T = Id;
         if S.Built (T) then
            N := N + 1;
         end if;
      end loop;
      return N;
   end Build_Number;

   function Info (S : State; Id : Task_Id) return Task_Info is
      T             : Task_State renames S.Tasks (Id);
      Average_Delta : constant Unsigned_32 := T.Moving_Sum_Delta / Moving_Sum_Count;
   begin
      return
        (Enabled            => Contains (S, Id),
         Period             => T.Period,
         Priority           => Defaults (Id).Priority,
         Latest_Delta_Us    => T.Latest_Delta_Us,
         Max_Exec_Us        => T.Max_Exec_Us,
         Total_Exec_Us      => T.Total_Exec_Us,
         Average_Exec_10th  => T.Moving_Sum_Exec / Moving_Sum_Count,
         Average_Delta_10th => Average_Delta,
         Average_Load_10th  =>
           (if T.Moving_Sum_Delta = 0 then 0 else T.Moving_Sum_States_Exec * 1000 / T.Moving_Sum_Delta),
         Max_Load_10th      => (if Average_Delta = 0 then 0 else T.Max_States_Exec_Us * 10_000 / Average_Delta),
         Run_Count          => T.Run_Count,
         Late_Count         => T.Late_Count,
         Exec_Time_Us       => T.Exec_Time_Us);
   end Info;

   ---------------------
   -- Check_Functions --
   ---------------------

   function Check_Functions (S : State) return Check_Info is
     (Max_Exec_Us      => S.Checks.Max_Exec_Us,
      Total_Exec_Us    => S.Checks.Total_Exec_Us,
      Average_Exec_Us  => S.Checks.Moving_Sum_Exec_Us / Moving_Sum_Count,
      Average_Delta_Us => S.Checks.Moving_Sum_Delta_Us / Moving_Sum_Count);

   ----------
   -- Name --
   ----------

   --  The task names in one text, each at its start for its length. The text ends with room for a
   --  longest one, so every slice stays within it by its types.
   Task_Name_Pool_Length : constant := 342;
   Task_Name_Text : constant String (1 .. Task_Name_Pool_Length + 18) :=
     "SYSTEMGYROFILTERPIDACCATTITUDERXSERIALDISPATCHBATTERY_VOLTAGEBATTERY_CURRENTBATTERY_ALERTSBEEPERGPSGPS_R"
     & "ESCUEALTHOLDPOSHOLDMAGHOLDCOMPASSBARORANGEFINDEROPTICALFLOWPITOTPOSITIONDASHBOARDTELEMETRYLEDSTRIPTRANSP"
     & "ONDERSTACKCHECKOSDBST_MASTER_PROCESSESC_SENSORCMSVTXCTRLCAMCTRLRCDEVICEADCINTERNALPINIOBOXSPEED_NEGOT'NR"
     & "C_STATSGIMBALOSD_CTEXTDRONECAN                  ";
   type Task_Name_Start is range 0 .. Task_Name_Pool_Length;
   type Task_Name_Length is range 2 .. 18;
   Task_Name_Starts : constant array (Task_Id) of Task_Name_Start :=
     (System | Main => 0, Gyro => 6, Filter => 10, PID => 16, Accel => 19, Attitude => 22, Rx => 30, Serial => 32,
      Dispatch => 38, Battery_Voltage => 46, Battery_Current => 61, Battery_Alerts => 76, Beeper => 90, GPS => 96,
      GPS_Rescue => 99, Alt_Hold => 109, Pos_Hold => 116, Mag_Hold => 123, Compass => 130, Baro => 137,
      Rangefinder => 141, Optical_Flow => 152, Pitot => 163, Position => 168, Dashboard => 176, Telemetry => 185,
      LED_Strip => 194, Transponder => 202, Stack_Check => 213, OSD => 223, BST_Master => 226, ESC_Sensor => 244,
      CMS => 254, VTX_Control => 257, Camera_Control => 264, RC_Device => 271, ADC_Internal => 279,
      PINIO_Box => 290, Speed_Negotiation => 298, RC_Stats => 311, Gimbal => 319, OSD_Custom_Text => 325,
      DroneCAN => 334);
   Task_Name_Lengths : constant array (Task_Id) of Task_Name_Length :=
     (System | Main => 6, Gyro => 4, Filter => 6, PID => 3, Accel => 3, Attitude => 8, Rx => 2, Serial => 6,
      Dispatch => 8, Battery_Voltage => 15, Battery_Current => 15, Battery_Alerts => 14, Beeper => 6, GPS => 3,
      GPS_Rescue => 10, Alt_Hold => 7, Pos_Hold => 7, Mag_Hold => 7, Compass => 7, Baro => 4, Rangefinder => 11,
      Optical_Flow => 11, Pitot => 5, Position => 8, Dashboard => 9, Telemetry => 9, LED_Strip => 8,
      Transponder => 11, Stack_Check => 10, OSD => 3, BST_Master => 18, ESC_Sensor => 10, CMS => 3,
      VTX_Control => 7, Camera_Control => 7, RC_Device => 8, ADC_Internal => 11, PINIO_Box => 8,
      Speed_Negotiation => 13, RC_Stats => 8, Gimbal => 6, OSD_Custom_Text => 9, DroneCAN => 8);

   function Name (Id : Task_Id) return String is
     (Task_Name_Text (Natural (Task_Name_Starts (Id)) + 1
                      .. Natural (Task_Name_Starts (Id)) + Natural (Task_Name_Lengths (Id))));

   ----------------
   -- Reschedule --
   ----------------

   procedure Reschedule (S : in out State; C : Settings; Id : Task_Id; New_Period_Us : Time_Delta) is
   begin
      S.Tasks (Id).Period := Time_Delta'Max (C.Delay_Limit_Us, New_Period_Us);
      if Id = Gyro then
         S.Desired_Period_Cycles := Gyro_Period_Cycles (S, C);
      end if;
   end Reschedule;

   ------------------
   -- Current_Task --
   ------------------

   function Current_Task (S : State) return Task_Id is (S.Current);

   ----------------------------
   -- Ignore_Task_State_Time --
   ----------------------------

   procedure Ignore_Task_State_Time (S : in out State) is
   begin
      S.Ignore_Exec_Rate := True;
      S.Ignore_Exec_Time := True;
   end Ignore_Task_State_Time;

   procedure Ignore_Task_Exec_Rate (S : in out State) is
   begin
      S.Ignore_Exec_Rate := True;
   end Ignore_Task_Exec_Rate;

   procedure Ignore_Task_Exec_Time (S : in out State) is
   begin
      S.Ignore_Exec_Time := True;
   end Ignore_Task_Exec_Time;

   ---------------------------
   -- Reset_Task_Statistics --
   ---------------------------

   procedure Reset_Task_Statistics (S : in out State; Id : Task_Id) is
   begin
      S.Tasks (Id).Anticipated := 0;
      S.Tasks (Id).Moving_Sum_Delta := 0;
      S.Tasks (Id).Total_Exec_Us := 0;
      S.Tasks (Id).Max_Exec_Us := 0;
      S.Tasks (Id).Max_States_Exec_Us := 0;
   end Reset_Task_Statistics;

   procedure Reset_Task_Max_Execution_Time (S : in out State; Id : Task_Id) is
   begin
      S.Tasks (Id).Max_Exec_Us := 0;
      S.Tasks (Id).Max_States_Exec_Us := 0;
      S.Tasks (Id).Late_Count := 0;
      S.Tasks (Id).Run_Count := 0;
   end Reset_Task_Max_Execution_Time;

   procedure Reset_Check_Max_Execution_Time (S : in out State) is
   begin
      S.Checks.Max_Exec_Us := 0;
   end Reset_Check_Max_Execution_Time;

   -------------------------
   -- Set_Next_State_Time --
   -------------------------

   procedure Set_Next_State_Time (S : in out State; Next_Us : Time_Delta) is
   begin
      S.Next_State_Time := Next_Us;
   end Set_Next_State_Time;

   function Next_State_Time (S : State) return Time_Delta is
     (Time_Delta (Interfaces.Shift_Right (S.Tasks (S.Current).Anticipated, Exec_Time_Shift)));

   -----------------
   -- System_Load --
   -----------------

   procedure System_Load (S : in out State; Now_Us : Time_Us) is
      Delta_Us : constant Time_Delta := Clock.Elapsed (Now_Us, S.Load_Last_Us);
   begin
      if Delta_Us /= 0 then
         S.Average_Load_Percent :=
           Natural ((100 * S.Total_Exec_Us / To_Unsigned (Delta_Us)) mod 65_536);
         S.Total_Exec_Us := 0;
         S.Load_Last_Us := Now_Us;
      else
         Ignore_Task_Exec_Time (S);
      end if;
   end System_Load;

   ---------------------------
   -- Cycle_Time_Multiplier --
   ---------------------------

   function Cycle_Time_Multiplier (S : State; C : Settings) return Float is
      Configured : constant Float range 0.0 .. 4.3e9 :=
        Float (Micros_To_Cycles (C, To_Unsigned (S.Tasks (Gyro).Period)));
      Period     : constant Integer_32 range 1 .. Integer_32'Last := S.Desired_Period_Cycles;
      Measured   : constant Float := Float (Period);
   begin
      pragma Assert (Measured >= 1.0);
      pragma Assert (Measured <= 2.2e9);
      return Configured / Measured;
   end Cycle_Time_Multiplier;

   ----------------
   -- Begin_Pass --
   ----------------

   procedure Begin_Pass (S : in out State; Now_Cycles : Cycles; Poll : out Boolean) is
   begin
      S.Pass := (others => <>);
      Poll := False;
      if S.Gyro_Enabled then
         S.Pass.Now_Cycles := Now_Cycles;
         S.Pass.Next_Target := S.Last_Target_Cycles + To_Unsigned (S.Desired_Period_Cycles);
         S.Pass.Remaining := Clock.Elapsed (S.Pass.Next_Target, Now_Cycles);
         if S.Desired_Period_Cycles > 0 and then S.Pass.Remaining < -S.Desired_Period_Cycles then
            declare
               Period  : constant Interfaces.Integer_64 := Interfaces.Integer_64 (S.Desired_Period_Cycles);
               Skipped : constant Interfaces.Integer_64 :=
                 Period * (1 + Interfaces.Integer_64 (S.Pass.Remaining) / (-Period));
            begin
               S.Pass.Next_Target := S.Pass.Next_Target + Unsigned_32 (Skipped mod 2 ** 32);
            end;
            S.Pass.Remaining := Clock.Elapsed (S.Pass.Next_Target, Now_Cycles);
         end if;
         if S.Pass.Remaining < S.Loop_Start_Min and then S.Loop_Start_Cycles < S.Loop_Start_Max then
            S.Loop_Start_Cycles := To_Signed (To_Unsigned (S.Loop_Start_Cycles) + S.Loop_Start_Up);
         end if;
         if S.Pass.Remaining < S.Loop_Start_Cycles then
            if S.Loop_Start_Cycles > S.Loop_Start_Min then
               S.Loop_Start_Cycles := To_Signed (To_Unsigned (S.Loop_Start_Cycles) - S.Loop_Start_Down);
            end if;
            Poll := True;
         end if;
      end if;
   end Begin_Pass;

   -------------------
   -- Execute_Begin --
   -------------------

   procedure Execute_Begin (S : in out State; Id : Task_Id; Now_Us : Time_Us) is
   begin
      S.Has_Current := True;
      S.Current := Id;
      S.Ignore_Exec_Rate := False;
      S.Ignore_Exec_Time := False;
      S.Next_State_Time := -1;
      S.Tasks (Id).Last_Executed_Us := Now_Us;
      S.Tasks (Id).Last_Desired_Us := S.Tasks (Id).Last_Desired_Us + To_Unsigned (S.Tasks (Id).Period);
      S.Tasks (Id).Dynamic := 0;
      S.Pass.Current_Time_Us := Now_Us;
   end Execute_Begin;

   -----------------
   -- Execute_End --
   -----------------

   procedure Execute_End (S : in out State; C : Settings; Before_Us : Time_Us; After_Us : Time_Us) is
      use type Interfaces.Unsigned_8;
      Id       : constant Task_Id := S.Current;
      Now      : constant Time_Us := S.Pass.Current_Time_Us;
      Duration : constant Unsigned_32 := After_Us - Before_Us;
   begin
      S.Total_Exec_Us := S.Total_Exec_Us + Duration;
      S.Pass.Task_Exec_Us := S.Pass.Task_Exec_Us + Duration;
      if not S.Ignore_Exec_Time then
         S.Tasks (Id).Exec_Since_States := S.Tasks (Id).Exec_Since_States + Duration;
      end if;
      S.Tasks (Id).Moving_Sum_Exec :=
        S.Tasks (Id).Moving_Sum_Exec + (Duration * 10 - S.Tasks (Id).Moving_Sum_Exec / Moving_Sum_Count);
      if not S.Ignore_Exec_Rate then
         declare
            Delta_State : constant Unsigned_32 := Now - S.Tasks (Id).Last_Stats_Us;
         begin
            S.Tasks (Id).Latest_Delta_Us := To_Signed (Delta_State);
            S.Tasks (Id).Moving_Sum_Delta :=
              S.Tasks (Id).Moving_Sum_Delta
              + (To_Unsigned (S.Tasks (Id).Latest_Delta_Us) * 10 - S.Tasks (Id).Moving_Sum_Delta / Moving_Sum_Count);
            S.Tasks (Id).Last_Stats_Us := Now;
            S.Tasks (Id).Moving_Sum_States_Exec :=
              S.Tasks (Id).Moving_Sum_States_Exec
              + (S.Tasks (Id).Exec_Since_States * 10 - S.Tasks (Id).Moving_Sum_States_Exec / Moving_Sum_Count);
            S.Tasks (Id).Max_States_Exec_Us :=
              Unsigned_32'Max (S.Tasks (Id).Max_States_Exec_Us, S.Tasks (Id).Exec_Since_States);
            S.Tasks (Id).Exec_Since_States := 0;
         end;
      end if;
      if S.Next_State_Time /= -1 then
         S.Tasks (Id).Anticipated := Interfaces.Shift_Left (To_Unsigned (S.Next_State_Time), Exec_Time_Shift);
      elsif not S.Ignore_Exec_Time then
         if Duration > Interfaces.Shift_Right (S.Tasks (Id).Anticipated, Exec_Time_Shift) then
            S.Tasks (Id).Anticipated := Interfaces.Shift_Left (Duration, Exec_Time_Shift);
         elsif S.Tasks (Id).Anticipated > 1 then
            S.Tasks (Id).Anticipated := S.Tasks (Id).Anticipated - 1;
         end if;
      end if;
      if not S.Ignore_Exec_Time then
         S.Tasks (Id).Max_Exec_Us := Unsigned_32'Max (S.Tasks (Id).Max_Exec_Us, Duration);
      end if;
      S.Tasks (Id).Total_Exec_Us := S.Tasks (Id).Total_Exec_Us + Duration;
      S.Tasks (Id).Run_Count := S.Tasks (Id).Run_Count + 1;
      if C.Debug_Mode = Task_Debug and then Build_Number (S, Id) = Natural (C.Debug_Task) then
         declare
            Average_Delta : constant Unsigned_32 := S.Tasks (Id).Moving_Sum_Delta / Moving_Sum_Count;
            Estimated     : constant Unsigned_32 := S.Tasks (Id).Exec_Time_Us;
            Frequency     : Interfaces.Integer_64 := 0;
         begin
            if Average_Delta /= 0 then
               pragma Assert (Float (Average_Delta) >= 1.0);
               Frequency := Interfaces.Integer_64 (Maths.Round_Half_Even (1.0E7 / Float (Average_Delta)));
            end if;
            Set_Debug (S, C, Task_Debug, 0, Interfaces.Integer_64 (C.Debug_Task));
            Set_Debug (S, C, Task_Debug, 1, Frequency);
            Set_Debug (S, C, Task_Debug, 2, Interfaces.Integer_64 (S.Tasks (Id).Max_Exec_Us));
            Set_Debug (S, C, Task_Debug, 3, Integer_64 (S.Tasks (Id).Moving_Sum_Exec / Moving_Sum_Count / 10));
            Set_Debug (S, C, Task_Debug, 4, Interfaces.Integer_64 (Estimated));
            Set_Debug (S, C, Task_Debug, 5, Interfaces.Integer_64 (Duration));
            Set_Debug (S, C, Task_Debug, 6, Interfaces.Integer_64 (Estimated - Duration));
            Set_Debug (S, C, Task_Debug, 7, Interfaces.Integer_64 (S.Tasks (Id).Late_Count));
         end;
      end if;
   end Execute_End;

   ------------------
   -- Failsafe_Due --
   ------------------

   function Failsafe_Due (S : State; Now_Ms : Time_Ms) return Boolean is
     (Clock.Elapsed (Now_Ms, S.Last_Failsafe_Ms) > Failsafe_Period_Ms);

   procedure Failsafe_Checked (S : in out State; Now_Ms : Time_Ms) is
   begin
      S.Last_Failsafe_Ms := Now_Ms;
   end Failsafe_Checked;

   ------------------
   -- End_Realtime --
   ------------------

   --  Whether a debug mode shows how the gyro loop's period varies. Its
   --  statistics are kept only then.
   function Shows_Period (C : Settings) return Boolean is
     (C.Debug_Mode in Timing_Accuracy_Debug | Determinism_Debug);

   --  Adds one loop's time to the window's total and squared deviations.
   procedure Add_Loop_Time (S : in out State; C : Settings; Now_Cycles : Cycles) with Global => null is
      use type Interfaces.Unsigned_64;
      Gyro_Cycles : constant Integer_32 := Clock.Elapsed (Now_Cycles, S.Last_Target_Cycles);
      Deviation   : constant Unsigned_32 := To_Unsigned (Gyro_Cycles) - S.Gyro_Cycles_Mean;
   begin
      S.Gyro_Cycles_Total := S.Gyro_Cycles_Total + Interfaces.Unsigned_64'Mod (Gyro_Cycles);
      S.Gyro_Cycles_Count := S.Gyro_Cycles_Count + 1;
      Set_Debug (S, C, Determinism_Debug, 0, Interfaces.Integer_64 (Tenths_Us (C, Gyro_Cycles)));
      if S.Deviation_Squared in -1.0E30 .. 1.0E30 then
         S.Deviation_Squared := S.Deviation_Squared + Square_Of (Deviation);
      end if;
      Set_Debug (S, C, Timing_Accuracy_Debug, 0, Interfaces.Integer_64 (S.Average_Load_Percent));
   end Add_Loop_Time;

   --  Shows how loop times deviated in this window and stores their mean for
   --  the next one.
   procedure Close_Loop_Times (S : in out State; C : Settings) with Global => null is
      use type Interfaces.Unsigned_64;
      Mean_Square  : constant Float :=
        (if S.Gyro_Cycles_Count = 0 then 0.0 else S.Deviation_Squared / Float (S.Gyro_Cycles_Count));
      Root         : constant Float :=
        (if Mean_Square > 0.0 then Float'Min (Maths.Sqrt_Non_Negative (Mean_Square), 2.0 ** 30) else 0.0);
      Deviation_Us : constant Integer_32 := Hundredths_Us (C, Integer_32 (Float'Truncation (Root)));
   begin
      Set_Debug (S, C, Timing_Accuracy_Debug, 7, Interfaces.Integer_64 (Deviation_Us));
      Set_Debug (S, C, Determinism_Debug, 7, Interfaces.Integer_64 (Deviation_Us));
      if S.Gyro_Cycles_Count /= 0 then
         S.Gyro_Cycles_Mean :=
           Unsigned_32 ((S.Gyro_Cycles_Total / Interfaces.Unsigned_64 (S.Gyro_Cycles_Count)) mod 2 ** 32);
      end if;
      S.Deviation_Squared := 0.0;
      S.Gyro_Cycles_Total := 0;
      S.Gyro_Cycles_Count := 0;
   end Close_Loop_Times;

   --  The shortest and longest period between gyro interrupts.
   procedure Track_Sync_Period (S : in out State; G : Gyro_Status) with Global => null is
      Period : Integer_32 := Clock.Elapsed (G.Sync_Cycles, S.Last_Gyro_Sync);
   begin
      if Period /= 0 then
         S.Last_Gyro_Sync := G.Sync_Cycles;
         if G.Short_Period then
            Period := Period / 8;
         end if;
         if Period < S.Min_Gyro_Period then
            S.Min_Gyro_Period := Period;
         end if;
         if Period > S.Max_Gyro_Period
           and then Period < To_Signed (To_Unsigned (S.Min_Gyro_Period) + To_Unsigned (S.Min_Gyro_Period / 2))
         then
            S.Max_Gyro_Period := Period;
         end if;
      end if;
   end Track_Sync_Period;

   procedure End_Realtime (S : in out State; C : Settings; Now_Cycles : Cycles; G : Gyro_Status) is
      use type Interfaces.Unsigned_8;
   begin
      S.Pass.First_Opportunity := True;
      if Shows_Period (C) then
         Add_Loop_Time (S, C, Now_Cycles);
      end if;
      if Clock.Elapsed (S.Next_Timing_Cycles, Now_Cycles) < 0 then
         S.Next_Timing_Cycles := S.Next_Timing_Cycles + S.Window_Cycles;
         Set_Debug (S, C, Timing_Accuracy_Debug, 1, Interfaces.Integer_64 (S.Late_Task_Count));
         Set_Debug (S, C, Timing_Accuracy_Debug, 2, Integer_64 (Tenths_Us (C, To_Signed (S.Late_Task_Total))));
         Set_Debug (S, C, Timing_Accuracy_Debug, 3, Interfaces.Integer_64 (S.Window_Task_Count));
         S.Late_Task_Percentage :=
           (if S.Window_Task_Count = 0 then 0 else 1000 * S.Late_Task_Count / S.Window_Task_Count);
         Set_Debug (S, C, Timing_Accuracy_Debug, 4, Interfaces.Integer_64 (S.Late_Task_Percentage));
         if Shows_Period (C) then
            Close_Loop_Times (S, C);
         end if;
         S.Late_Task_Count := 0;
         S.Late_Task_Total := 0;
         S.Window_Task_Count := 0;
      end if;
      S.Pass.Now_Cycles := Now_Cycles;
      S.Last_Target_Cycles := S.Pass.Next_Target;
      if G.Interrupts then
         if S.Rate_Count_End = 0 then
            S.Rate_Count_End := G.Detected + Gyro_Rate_Count;
            S.Rate_Start_Cycles := To_Signed (Now_Cycles);
         end if;
         if G.Detected >= S.Rate_Count_End then
            S.Desired_Period_Cycles :=
              To_Signed ((Now_Cycles - To_Unsigned (S.Rate_Start_Cycles)) / Gyro_Rate_Count);
            S.Rate_Start_Cycles := To_Signed (Now_Cycles);
            S.Rate_Count_End := S.Rate_Count_End + Gyro_Rate_Count;
         end if;
         if S.Desired_Period_Cycles /= 0 then
            declare
               Skew : Integer_32 := Clock.Elapsed (S.Pass.Next_Target, G.Sync_Cycles) rem S.Desired_Period_Cycles;
            begin
               if Skew > S.Desired_Period_Cycles / 2 then
                  Skew := To_Signed (To_Unsigned (Skew) - To_Unsigned (S.Desired_Period_Cycles));
               end if;
               S.Skew_Sum := To_Signed (To_Unsigned (S.Skew_Sum) + To_Unsigned (Skew));
            end;
         end if;
         if C.Debug_Mode = Determinism_Debug then
            Track_Sync_Period (S, G);
         end if;
         if S.Lock_Count_End = 0 then
            S.Lock_Count_End := G.Detected + Gyro_Lock_Count;
         end if;
         if G.Detected >= S.Lock_Count_End then
            S.Lock_Count_End := S.Lock_Count_End + Gyro_Lock_Count;
            S.Last_Target_Cycles := S.Last_Target_Cycles - To_Unsigned (S.Skew_Sum / Gyro_Lock_Count);
            Set_Debug (S, C, Determinism_Debug, 3, Interfaces.Integer_64 (Tenths_Us (C, S.Skew_Sum / Gyro_Lock_Count)));
            Set_Debug (S, C, Determinism_Debug, 4, Interfaces.Integer_64 (Hundredths_Us (C, S.Min_Gyro_Period)));
            Set_Debug (S, C, Determinism_Debug, 5, Interfaces.Integer_64 (Hundredths_Us (C, S.Max_Gyro_Period)));
            declare
               Spread : constant Integer_32 :=
                 To_Signed (To_Unsigned (S.Max_Gyro_Period) - To_Unsigned (S.Min_Gyro_Period));
            begin
               Set_Debug (S, C, Determinism_Debug, 6, Integer_64 (Hundredths_Us (C, Spread)));
            end;
            S.Min_Gyro_Period := Integer_32'Last;
            S.Max_Gyro_Period := Integer_32'First;
            S.Skew_Sum := 0;
         end if;
      end if;
   end End_Realtime;

   ---------------------
   -- Begin_Selection --
   ---------------------

   procedure Begin_Selection (
      S          : in out State;
      C          : Settings;
      Now_Cycles : Cycles;
      Now_Us     : Time_Us;
      Proceed    : out Boolean
   ) is
   begin
      S.Pass.Now_Cycles := Now_Cycles;
      S.Pass.Remaining := Clock.Elapsed (S.Pass.Next_Target, Now_Cycles);
      Proceed := not S.Gyro_Enabled
        or else S.Pass.Remaining > To_Signed (Micros_To_Cycles (C, Check_Guard_Us));
      S.Pass.Current_Time_Us := Now_Us;
   end Begin_Selection;

   ------------
   -- Queued --
   ------------

   function Queued (S : State; Q : Queue_Index) return Task_Id is (S.Queue (Q));

   function Needs_Check (S : State; Q : Queue_Index) return Boolean is
     (Turns (S.Queue (Q)) = By_Check and then S.Tasks (S.Queue (Q)).Dynamic = 0);

   function Check_Delta (S : State; Q : Queue_Index) return Time_Delta is
     (Clock.Elapsed (S.Pass.Current_Time_Us, S.Tasks (S.Queue (Q)).Last_Executed_Us));

   --------------
   -- Consider --
   --------------

   procedure Consider_Task (
      S            : in out State;
      C            : Settings;
      Q            : Queue_Index;
      Check_Result : Boolean;
      Check_End_Us : Time_Us
   )
     with Inline_Always,
          Pre  => Q < S.Queue_Size,
          Post => S.Queue_Size = S.Queue_Size'Old and then S.Queue = S.Queue'Old;

   procedure Consider_Task (
      S            : in out State;
      C            : Settings;
      Q            : Queue_Index;
      Check_Result : Boolean;
      Check_End_Us : Time_Us
   ) is
      Id  : constant Task_Id := S.Queue (Q);
      A   : constant Attributes := Defaults (Id);
      Now : constant Time_Us := S.Pass.Current_Time_Us;
   begin
      if A.Priority = Realtime then
         return;
      end if;
      if A.Has_Check then
         if S.Tasks (Id).Dynamic > 0 then
            S.Tasks (Id).Age_Periods :=
              Natural
                ((1 + Interfaces.Integer_64 (Clock.Elapsed (Now, S.Tasks (Id).Last_Signaled_Us) / S.Tasks (Id).Period))
                 mod 65_536);
            S.Tasks (Id).Dynamic := (1 + A.Priority * S.Tasks (Id).Age_Periods) mod 65_536;
         elsif Check_Result then
            declare
               Check_Us : constant Unsigned_32 := Check_End_Us - Now;
            begin
               S.Checks.Moving_Sum_Exec_Us :=
                 S.Checks.Moving_Sum_Exec_Us + (Check_Us - S.Checks.Moving_Sum_Exec_Us / Moving_Sum_Count);
               S.Checks.Moving_Sum_Delta_Us :=
                 S.Checks.Moving_Sum_Delta_Us
                 + (To_Unsigned (S.Tasks (Id).Latest_Delta_Us) - S.Checks.Moving_Sum_Delta_Us / Moving_Sum_Count);
               S.Checks.Total_Exec_Us := S.Checks.Total_Exec_Us + Check_Us;
               S.Checks.Max_Exec_Us := Unsigned_32'Max (S.Checks.Max_Exec_Us, Check_Us);
            end;
            S.Tasks (Id).Last_Signaled_Us := Now;
            S.Tasks (Id).Age_Periods := 1;
            S.Tasks (Id).Dynamic := 1 + A.Priority;
         else
            S.Tasks (Id).Age_Periods := 0;
         end if;
      else
         S.Tasks (Id).Age_Periods :=
           Natural ((Clock.Elapsed (Now, S.Tasks (Id).Last_Executed_Us) / S.Tasks (Id).Period) mod 65_536);
         if S.Tasks (Id).Age_Periods > 0 then
            S.Tasks (Id).Dynamic := (1 + A.Priority * S.Tasks (Id).Age_Periods) mod 65_536;
         end if;
      end if;
      if S.Tasks (Id).Dynamic > S.Pass.Selected_Dynamic then
         declare
            Required_Us : constant Unsigned_32 := Interfaces.Shift_Right (S.Tasks (Id).Anticipated, Exec_Time_Shift);
            Required    : constant Integer_32 :=
              To_Signed (Micros_To_Cycles (C, Required_Us) + S.Check_Cycles + To_Unsigned (S.Guard_Cycles));
         begin
            if Required < S.Pass.Remaining
              or else (S.Schedule_Count and Defer_Mask) = 0
              or else Id = Serial
            then
               S.Pass.Selected_Dynamic := S.Tasks (Id).Dynamic;
               S.Pass.Selected := True;
               S.Pass.Selected_Task := Id;
            end if;
         end;
      end if;
   end Consider_Task;

   procedure Consider (
      S            : in out State;
      C            : Settings;
      Q            : Queue_Index;
      Check_Result : Boolean;
      Check_End_Us : Time_Us
   ) is
   begin
      Consider_Task (S, C, Q, Check_Result, Check_End_Us);
   end Consider;

   ------------------------
   -- Consider_Unchecked --
   ------------------------

   procedure Consider_Unchecked (S : in out State; C : Settings; Q : in out Queue_Count) is
      Now : constant Time_Us := S.Pass.Current_Time_Us;
   begin
      while Q < S.Queue_Size loop
         pragma Loop_Invariant (S.Queue_Size = S.Queue_Size'Loop_Entry and then Q >= Q'Loop_Entry);
         pragma Loop_Variant (Increases => Q);
         declare
            Id : constant Task_Id := S.Queue (Q);
         begin
            --  A timed task that is not waiting to run and ran less than one
            --  period ago has age 0.
            if Turns (Id) = By_Time and then S.Tasks (Id).Dynamic = 0
              and then Now - S.Tasks (Id).Last_Executed_Us < Unsigned_32 (S.Tasks (Id).Period)
            then
               pragma Assert (Clock.Elapsed (Now, S.Tasks (Id).Last_Executed_Us) / S.Tasks (Id).Period = 0);
               S.Tasks (Id).Age_Periods := 0;
            elsif Turns (Id) /= No_Turn then
               exit when Needs_Check (S, Q);
               Consider_Task (S, C, Q, False, 0);
            end if;
         end;
         Q := Q + 1;
      end loop;
   end Consider_Unchecked;

   -------------------
   -- End_Selection --
   -------------------

   procedure End_Selection (S : in out State; Now_Cycles : Cycles; Selected : out Boolean) is
   begin
      S.Check_Cycles := Now_Cycles - S.Pass.Now_Cycles;
      Selected := S.Pass.Selected;
   end End_Selection;

   -------------
   -- Confirm --
   -------------

   procedure Confirm (S : in out State; C : Settings; Now_Cycles : Cycles; Run : out Boolean) is
      Id          : constant Task_Id := S.Pass.Selected_Task;
      Required_Us : constant Unsigned_32 := Interfaces.Shift_Right (S.Tasks (Id).Anticipated, Exec_Time_Shift);
      Required    : Integer_32 := To_Signed (Micros_To_Cycles (C, Required_Us));
   begin
      S.Tasks (Id).Exec_Time_Us := Required_Us;
      S.Pass.Now_Cycles := Now_Cycles;
      S.Pass.Remaining := Clock.Elapsed (S.Pass.Next_Target, Now_Cycles);
      Required := To_Signed (To_Unsigned (Required) + To_Unsigned (S.Guard_Cycles));
      if not S.Gyro_Enabled or else S.Pass.First_Opportunity or else Required < S.Pass.Remaining then
         S.Pass.Anticipated_End := Now_Cycles + To_Unsigned (Required);
         Run := True;
      else
         Run := False;
         declare
            Expedite : Boolean := S.Tasks (Id).Age_Periods > Age_Expedite_Count;
         begin
            if not Expedite and then Id = OSD and then C.OSD_Relax /= 0 then
               S.Skipped_OSD := (S.Skipped_OSD + 1) mod 256;
               Expedite := S.Skipped_OSD > C.OSD_Relax;
            end if;
            if not Expedite and then Id = Rx and then C.Rx_Relax /= 0 then
               S.Skipped_Rx := (S.Skipped_Rx + 1) mod 256;
               Expedite := S.Skipped_Rx > C.Rx_Relax;
            end if;
            if Expedite then
               declare
                  Scaled : constant Float range 0.0 .. 3.9e9 := Float (S.Tasks (Id).Anticipated) * Age_Expedite_Scale;
               begin
                  S.Tasks (Id).Anticipated := Unsigned_32 (Float'Truncation (Scaled));
               end;
            end if;
         end;
      end if;
   end Confirm;

   ------------------------
   -- Run_Selected_Begin --
   ------------------------

   procedure Run_Selected_Begin (S : in out State) is
   begin
      Execute_Begin (S, S.Pass.Selected_Task, S.Pass.Current_Time_Us);
   end Run_Selected_Begin;

   ---------------
   -- After_Run --
   ---------------

   procedure After_Run (S : in out State; C : Settings; Now_Cycles : Cycles) is
      Overdue : constant Integer_32 := Clock.Elapsed (Now_Cycles, S.Pass.Anticipated_End);
   begin
      if Overdue > 0 and then S.Current /= Serial then
         Set_Debug (S, C, Determinism_Debug, 1, Interfaces.Integer_64 (Build_Number (S, S.Current)));
         Set_Debug (S, C, Determinism_Debug, 2, Interfaces.Integer_64 (Tenths_Us (C, Overdue)));
         S.Tasks (S.Current).Late_Count := S.Tasks (S.Current).Late_Count + 1;
         S.Late_Task_Count := S.Late_Task_Count + 1;
         S.Late_Task_Total := S.Late_Task_Total + To_Unsigned (Overdue);
      end if;
      if S.Current = Rx then
         S.Skipped_Rx := 0;
      elsif S.Current = OSD then
         S.Skipped_OSD := 0;
      end if;
      if Overdue > 0 or else -Interfaces.Integer_64 (Overdue) < Interfaces.Integer_64 (S.Guard_Min) then
         if S.Guard_Cycles < S.Guard_Max then
            S.Guard_Cycles := To_Signed (To_Unsigned (S.Guard_Cycles) + S.Guard_Up);
         end if;
      elsif S.Guard_Cycles > S.Guard_Min then
         S.Guard_Cycles := To_Signed (To_Unsigned (S.Guard_Cycles) - S.Guard_Down);
      end if;
      S.Window_Task_Count := S.Window_Task_Count + 1;
   end After_Run;

   --------------
   -- End_Pass --
   --------------

   procedure End_Pass (S : in out State; C : Settings; Start_Us : Time_Us; Now_Us : Time_Us) is
   begin
      Set_Debug (S, C, Scheduler_Debug, 2, Interfaces.Integer_64 (Now_Us - Start_Us - S.Pass.Task_Exec_Us));
      S.Schedule_Count := S.Schedule_Count + 1;
   end End_Pass;

end Adaflight.Scheduler;
