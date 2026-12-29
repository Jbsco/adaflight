package body Adaflight.OSD_Task with SPARK_Mode is
   use type Interfaces.Integer_32;
   use type Interfaces.Integer_64;

   Exec_Time_Shift : constant := 5;
   Task_Margin     : constant := 1;
   Element_Margin  : constant := 4;
   Reset_Drawing   : constant := 2;

   function To_Int32 (U : Unsigned_32) return Interfaces.Integer_32 is
     (if U >= 2 ** 31 then Interfaces.Integer_32 (Interfaces.Integer_64 (U) - 2 ** 32) else Interfaces.Integer_32 (U));

   procedure Add (O : in out Ops; P : Op)
     with Global => null
   is
   begin
      if O.Count < Max_Ops then
         O.Count := O.Count + 1;
         O.List (O.Count) := P;
      end if;
   end Add;

   procedure Add_Page_Writes (O : in out Ops; W : Adaflight.OSD_Page.Writes)
     with Global => null
   is
      use Adaflight.OSD_Page;
   begin
      for K in 1 .. W.Count loop
         declare
            P : constant Adaflight.OSD_Page.Write := W.List (K);
         begin
            case P.Kind is
               when Clear =>
                  Add (O, (Kind => Clear, Attr => (if P.Wait then 1 else 0), others => <>));
               when Text_Write =>
                  if P.Text.Length > 0 then
                     Add (O, (Kind => Write, X => P.X, Y => P.Y, Attr => Unsigned_8 (P.Font_Sel), Line => P.Text));
                  end if;
               when Logo_Characters =>
                  Add (O, (Kind => Write_Logo_Characters, X => P.X, Y => P.Y, Attr => Unsigned_8 (P.Font_Sel),
                           others => <>));
               when Logo_Write =>
                  Add (O, (Kind => Write_Logo, others => <>));
            end case;
         end;
      end loop;
   end Add_Page_Writes;

   procedure Add_Draw_Ops (O : in out Ops; D : Adaflight.OSD_Draw.Ops)
     with Global => null
   is
      use Adaflight.OSD_Draw;
   begin
      for K in 1 .. D.Count loop
         declare
            P : constant Adaflight.OSD_Draw.Op := D.List (K);
         begin
            case P.Kind is
               when Adaflight.OSD_Draw.Write =>
                  Add (O, (Kind => Write, X => P.X, Y => P.Y, Attr => P.Attr, Line => P.Line));
               when Adaflight.OSD_Draw.Write_Sys =>
                  Add (O, (Kind => Write_Sys, X => P.X, Y => P.Y, Attr => Unsigned_8 (P.Sys), others => <>));
               when Adaflight.OSD_Draw.Select_Layer =>
                  Add (O, (Kind => Select_Layer, Attr => Layer'Pos (P.Target), others => <>));
               when Adaflight.OSD_Draw.Clear_Screen =>
                  Add (O, (Kind => Clear, Attr => P.Attr, others => <>));
               when Adaflight.OSD_Draw.Redraw_Background =>
                  Add (O, (Kind => Redraw_Background, others => <>));
            end case;
         end;
      end loop;
      O.Reported :=
        (Beeper_Shown => O.Reported.Beeper_Shown or else D.Reported.Beeper_Shown,
         Capture_Read => O.Reported.Capture_Read or else D.Reported.Capture_Read);
   end Add_Draw_Ops;

   function Clocks (O : OSD; C : Context; Clock_Us : Unsigned_32) return Adaflight.OSD_Format.Timer_Clocks is
     ((Now_Us         => Clock_Us,
       Fly_Time_Us    => O.Page.Fly_Time_Us,
       Armed_Time_Us  => O.Stats.Armed_Time_Us,
       Launch_Time_Us => O.Page.Launch_Time_Us,
       Armed          => C.Page_Inputs.Armed));

   procedure Set_Clocks (O : OSD; C : in out Context; Clock_Us : Unsigned_32)
     with Global => null,
          Post   => Context_Valid (C) = Context_Valid (C)'Old
                    and then C.Draw.Inputs.Motors.Count = C.Draw.Inputs.Motors.Count'Old
   is
   begin
      C.Draw.Inputs.Clocks := Clocks (O, C, Clock_Us);
      C.Draw.Inputs.Aux_Value := O.Page.Aux_Value;
   end Set_Clocks;

   procedure Analyze
     (O : in out OSD; C : in out Context; Clock_Us : Unsigned_32; Sched : in out Adaflight.Scheduler.State;
      Draw_List : in out Adaflight.OSD_Draw.Ops; Result : in out Ops)
     with Global => null,
          Pre    => Context_Valid (C),
          Post   => Context_Valid (C)
   is
   begin
      Adaflight.Scheduler.Ignore_Task_Exec_Time (Sched);
      Adaflight.OSD_Elements.Add_Active_Elements (O.Active, C.Positions, O.Profile, C.Element_Inputs);
      Set_Clocks (O, C, Clock_Us);
      Adaflight.OSD_Draw.Draw_Backgrounds
        (O.Cycle, O.Active, C.Positions, O.Blink, O.Render, C.Draw, O.Craft, Draw_List);
      Add_Draw_Ops (Result, Draw_List);
   end Analyze;

   procedure Change_Profile (O : in out OSD; C : in out Context; Index : Unsigned_8) is
      use Adaflight.OSD_Elements;
   begin
      if Index <= Profile_Count then
         O.Profile := Profile_Of (Natural (Index));
         O.Analysis_Due := True;
         C.Draw.Settings.OSD_Profile_Index := Positive'Max (1, Natural (Index));
      end if;
      C.Page_Settings.Aux_Visible := Visible (C.Positions (Aux_Value), O.Profile);
      C.Page_Settings.G_Force_Visible := Visible (C.Positions (G_Force), O.Profile);
      C.Page_Settings.Warnings_Visible := Visible (C.Positions (Warnings), O.Profile);
   end Change_Profile;

   procedure Add_Boot_Screen (C : Context; Result : in out Ops)
     with Global => null,
          Pre    => Context_Valid (C)
   is
      W : Adaflight.OSD_Page.Writes;
   begin
      Adaflight.OSD_Page.Boot_Screen
        (C.Page_Settings, C.Version (1 .. C.Version_Length), C.RTC_Variant, C.Has_Time, C.Date, C.Zone, W);
      Add_Page_Writes (Result, W);
   end Add_Boot_Screen;
   pragma No_Inline (Add_Boot_Screen);

   procedure Complete_Initialization
     (O : in out OSD; C : in out Context; Clock_Us : Unsigned_32; Sched : in out Adaflight.Scheduler.State;
      Draw_List : in out Adaflight.OSD_Draw.Ops; Result : in out Ops)
     with Global => null,
          Pre    => Context_Valid (C),
          Post   => Context_Valid (C)
   is
   begin
      O.Page.Arm_State := C.Page_Inputs.Armed;
      Adaflight.OSD_Elements.Reset_Alarms (O.Blink);
      O.Background_Layer := C.Background_Layer;
      Add (Result, (Kind => Select_Layer, Attr => 0, others => <>));
      Add (Result, (Kind => Begin_Transaction, Attr => Reset_Drawing, others => <>));
      Add_Boot_Screen (C, Result);
      O.Page.Resume_Refresh_At := Clock_Us + 4 * Adaflight.OSD_Page.Refresh_1S;
      Adaflight.OSD_Render.Init (O.Render, C.Draw.Settings);
      Adaflight.OSD_Draw.Init (O.Cycle, O.Background_Layer);
      O.Active := (others => <>);
      O.Analysis_Due := False;
      Analyze (O, C, Clock_Us, Sched, Draw_List, Result);
   end Complete_Initialization;
   pragma No_Inline (Complete_Initialization);

   procedure Update_Check
     (O : in out OSD; C : Context; Now_Us : Unsigned_32; Transfer_In_Progress : Boolean; Due : out Boolean)
   is
      Interval : constant Unsigned_32 := 1_000_000 / Unsigned_32 (C.Rate_Hz);
   begin
      if O.State = Idle and then To_Int32 (Now_Us - O.Due_Us) > 0 then
         O.State := Check;
         if O.Due_Us /= 0 then
            if To_Int32 (O.Due_Us - Now_Us) < 0 then
               declare
                  Behind : constant Unsigned_32 := Now_Us - O.Due_Us;
               begin
                  pragma Assert (Behind in 1 .. 2 ** 31);
                  O.Due_Us := O.Due_Us + ((Behind + Interval - 1) / Interval) * Interval;
               end;
            end if;
         else
            O.Due_Us := Now_Us + Interval;
         end if;
      end if;
      Due := not ((O.State = Check or else O.State = Transfer) and then Transfer_In_Progress) and then O.State /= Idle;
   end Update_Check;

   function After_Elements (C : Context) return Task_State is
     (if not C.Page_Inputs.Armed and then C.Show_Spec then Refresh_Prearm else Commit);

   procedure Update
     (O : in out OSD; C : in out Context; Now_Us, Clock_Us : Unsigned_32; Answers : Display_Answers;
      Sched : in out Adaflight.Scheduler.State; Draw_List : in out Adaflight.OSD_Draw.Ops; Result : in out Ops;
      Timed : out Boolean)
   is
      --  These states run in frames of their own.
      procedure Run_Stats_1;
      pragma No_Inline (Run_Stats_1);
      procedure Run_Refresh_Stats;
      pragma No_Inline (Run_Refresh_Stats);
      procedure Run_Draw_Element;
      pragma No_Inline (Run_Draw_Element);
      procedure Run_Display_Element;
      pragma No_Inline (Run_Display_Element);

      procedure Run_Stats_1 is
         R       : Adaflight.OSD_Stats.Readings := C.Readings;
         Armed   : Boolean;
         Cleared : Boolean;
         Refresh : Boolean;
         W       : Adaflight.OSD_Page.Writes;
      begin
         R.Acceleration := O.Page.G_Force;
         Adaflight.OSD_Page.Process_Stats_1 (O.Page, O.Stats, C.Page_Settings, C.Page_Inputs, R, Armed, Cleared,
                                             Refresh);
         if Armed then
            Adaflight.OSD_Page.Show_Armed (C.Page_Settings, C.Page_Inputs, W);
            Add_Page_Writes (Result, W);
         elsif Cleared then
            Add (Result, (Kind => Clear, Attr => 0, others => <>));
         end if;
         O.State := (if Refresh then Refresh_Stats else Process_Stats_2);
      end Run_Stats_1;

      procedure Run_Refresh_Stats is
         W         : Adaflight.OSD_Page.Writes;
         Completed : Boolean := True;
      begin
         C.Page.Clocks := Clocks (O, C, Clock_Us);
         C.Page.RTC_Variant := C.RTC_Variant;
         C.Page.Has_Time := C.Has_Time;
         C.Page.Date := C.Date;
         C.Page.Zone := C.Zone;
         if Adaflight.OSD_Page.Page_Ready (O.Stats, C.Page) then
            Adaflight.OSD_Page.Refresh_Stats (O.Page, C.Page_Settings, O.Stats, C.Page, W, Completed);
            Add_Page_Writes (Result, W);
         end if;
         if Completed then
            O.State := Process_Stats_2;
         end if;
      end Run_Refresh_Stats;

      procedure Run_Draw_Element is
      begin
         Set_Clocks (O, C, Clock_Us);
         Adaflight.OSD_Draw.Draw_Next
           (O.Cycle, O.Active, C.Positions, O.Blink, C.Device_Blink, O.Render, O.Warnings, C.Draw, O.Craft,
            O.More_Elements, Draw_List);
         Add_Draw_Ops (Result, Draw_List);
         if Adaflight.OSD_Draw.Render_Pending (O.Cycle) then
            O.State := Display_Element;
         elsif not O.More_Elements then
            O.State := After_Elements (C);
         end if;
      end Run_Draw_Element;

      procedure Run_Display_Element is
         Pending : Boolean;
      begin
         Adaflight.OSD_Draw.Display_Active (O.Cycle, O.Active, O.Blink, Pending, Draw_List);
         Add_Draw_Ops (Result, Draw_List);
         if not Pending then
            O.State := (if O.More_Elements then Draw_Element else After_Elements (C));
         end if;
      end Run_Display_Element;

      Covered : constant Boolean :=
        Answers.Grabbed and then O.State in Refresh_Stats | Draw_Element | Display_Element | Refresh_Prearm;

   begin
      Timed := True;
      Result.Count := 0;
      Result.Reported := (others => <>);
      if O.State /= Update_Canvas then
         Adaflight.Scheduler.Ignore_Task_Exec_Rate (Sched);
      end if;
      case O.State is
         when Init =>
            if not Answers.Ready then
               if C.Device = FrSky_OSD then
                  Add (Result, (Kind => Redraw, others => <>));
               else
                  Adaflight.Scheduler.Ignore_Task_Exec_Time (Sched);
               end if;
               Timed := False;
               return;
            end if;
            Complete_Initialization (O, C, Clock_Us, Sched, Draw_List, Result);
            Add (Result, (Kind => Redraw, others => <>));
            O.State := Commit;
         when Check =>
            if not Answers.Transfer_In_Progress then
               O.State := Update_Heartbeat;
            end if;
         when Update_Heartbeat =>
            Add (Result, (Kind => Heartbeat, others => <>));
            if Answers.Heartbeat_Taken then
               Timed := False;
               return;
            end if;
            O.State := Process_Stats_1;
         when Process_Stats_1 =>
            Run_Stats_1;
         when Refresh_Stats =>
            Run_Refresh_Stats;
         when Process_Stats_2 =>
            declare
               Skip    : Boolean;
               Cleared : Boolean;
            begin
               Add (Result, (Kind => Begin_Transaction, Attr => Reset_Drawing, others => <>));
               Adaflight.OSD_Page.Process_Stats_2 (O.Page, O.Stats, C.Page_Inputs, Skip, Cleared);
               pragma Unreferenced (Skip);
               if Cleared then
                  Add (Result, (Kind => Clear, Attr => 0, others => <>));
                  Adaflight.Scheduler.Ignore_Task_Exec_Time (Sched);
               end if;
               O.State := Process_Stats_3;
            end;
         when Process_Stats_3 =>
            Adaflight.OSD_Page.Process_Stats_3 (O.Page, C.Page_Settings, C.Page_Inputs);
            O.State := (if not Answers.Grabbed then Update_Alarms else Commit);
         when Update_Alarms =>
            declare
               Inp : Adaflight.OSD_Elements.Alarm_Inputs := C.Alarm_Inputs;
            begin
               Inp.Clocks := Clocks (O, C, Clock_Us);
               Adaflight.OSD_Elements.Update_Alarms (O.Blink, C.Alarm_Settings, Inp);
               O.State := Update_Canvas;
            end;
         when Update_Canvas =>
            if O.Page.Resume_Refresh_At /= 0 then
               O.State := Transfer;
            elsif Answers.Grabbed then
               O.State := Commit;
            elsif C.Page_Inputs.OSD_Switch then
               Add (Result, (Kind => Clear, Attr => 0, others => <>));
               O.State := Commit;
            else
               if O.Background_Layer then
                  Add (Result, (Kind => Layer_Copy, others => <>));
               else
                  Add (Result, (Kind => Clear, Attr => 0, others => <>));
               end if;
               if O.Analysis_Due or else O.Last_GPS /= C.Element_Inputs.GPS_Present then
                  O.Analysis_Due := False;
                  O.Last_GPS := C.Element_Inputs.GPS_Present;
                  Analyze (O, C, Clock_Us, Sched, Draw_List, Result);
               end if;
               Adaflight.OSD_Elements.Sync_Blink (O.Blink, Now_Us);
               O.State := Draw_Element;
            end if;
         when Draw_Element =>
            Run_Draw_Element;
         when Display_Element =>
            Run_Display_Element;
         when Refresh_Prearm =>
            declare
               X, Y     : Unsigned_8;
               Line     : Adaflight.OSD_Format.Text;
               Complete : Boolean;
            begin
               Adaflight.OSD_Spec.Draw
                 (O.Spec, C.Spec_Settings, C.Spec_Inputs, C.Page_Settings.Rows, C.Page_Settings.Cols,
                  C.Version (1 .. C.Version_Length), X, Y, Line, Complete);
               Add (Result, (Kind => Write, X => X, Y => Y, Attr => 0, Line => Line));
               if Complete then
                  O.State := Commit;
               end if;
            end;
         when Commit =>
            Add (Result, (Kind => Commit_Transaction, others => <>));
            O.State := (if O.Page.Resume_Refresh_At /= 0 then Idle else Transfer);
         when Transfer =>
            if not Answers.Transfer_In_Progress then
               Add (Result, (Kind => Draw_Screen, others => <>));
               if not Answers.More_To_Draw then
                  O.State := Idle;
               end if;
            end if;
         when Idle =>
            null;
      end case;
      if Covered then
         Result.Count := 0;
      end if;
   end Update;

   procedure Record_Times
     (O : in out OSD; From : Task_State; Element : Natural; Draw_Us, Step_Us : Unsigned_32;
      Sched : in out Adaflight.Scheduler.State)
   is
   begin
      if From = Draw_Element then
         if Draw_Us > Interfaces.Shift_Right (O.Element_Time (Element), Exec_Time_Shift) then
            O.Element_Time (Element) := Interfaces.Shift_Left (Draw_Us, Exec_Time_Shift);
         elsif O.Element_Time (Element) > 0 then
            O.Element_Time (Element) := O.Element_Time (Element) - 1;
         end if;
      end if;
      if not Adaflight.Scheduler.Ignoring_Task_Exec_Time (Sched) then
         if Step_Us > Unsigned_32 (Interfaces.Shift_Right (O.State_Time (From), Exec_Time_Shift)) then
            O.State_Time (From) := Unsigned_16 (Interfaces.Shift_Left (Step_Us, Exec_Time_Shift) and 16#FFFF#);
         elsif O.State_Time (From) > 0 then
            O.State_Time (From) := O.State_Time (From) - 1;
         end if;
      end if;
      Adaflight.Scheduler.Set_Next_State_Time
        (Sched,
         (case O.State is
            when Idle => Interfaces.Integer_32 (Interfaces.Shift_Right (O.State_Time (Check), Exec_Time_Shift)),
            when Draw_Element =>
              Interfaces.Integer_32 (Interfaces.Shift_Right (O.Element_Time (O.Cycle.Active_Number), Exec_Time_Shift))
              + Element_Margin,
            when others =>
              Interfaces.Integer_32 (Interfaces.Shift_Right (O.State_Time (O.State), Exec_Time_Shift)) + Task_Margin));
   end Record_Times;

end Adaflight.OSD_Task;
