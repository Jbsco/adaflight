with Adaflight.Dashboard;
with Adaflight.HoTT_Telemetry;
with Adaflight.SRXL_Telemetry;
with Adaflight.Menu;
with Adaflight.Menu_Content;
with Adaflight.Menu_Nav;
with Adaflight.PID_Profile;
with Adaflight.STM32.Control;
with Adaflight.STM32.Dashboard;
with Adaflight.STM32.HoTT;
with Adaflight.STM32.Motors;
with Adaflight.STM32.OSD;
with Adaflight.STM32.Radio;
with Adaflight.STM32.Time;
with Adaflight.STM32.VTX;
with Adaflight.VTX;
with Adaflight.Build_Features;
package body Adaflight.STM32.Menu is
   use type Interfaces.Unsigned_16;
   use type Interfaces.Unsigned_8;
   use type Interfaces.Unsigned_32;
   subtype Unsigned_8 is Interfaces.Unsigned_8;
   subtype Unsigned_32 is Interfaces.Unsigned_32;

   Held        : Boolean := False;
   Reboot_Flag : Boolean := False;
   Save_Asked  : Boolean := False;
   Reset_Asked : Boolean := False;
   Armed_Now   : Boolean := False;
   --  The CRSF and SRXL transmitters' displays, the OLED dashboard's and
   --  the HoTT text mode's among the registered ones, when they are.
   CRSF_Display : Integer range -1 .. Adaflight.Menu.Max_Displays - 1 := -1;
   SRXL_Display : Integer range -1 .. Adaflight.Menu.Max_Displays - 1 := -1;
   OLED_Display : Integer range -1 .. Adaflight.Menu.Max_Displays - 1 := -1;
   HoTT_Display : Integer range -1 .. Adaflight.Menu.Max_Displays - 1 := -1;
   --  The grabs of the OLED display less its releases.
   OLED_Grabs   : Natural := 0;
   --  Whether the text mode ran while the menu showed on the HoTT display,
   --  and whether its heartbeat then found the text mode stopped.
   HoTT_Ran     : Boolean := False;
   HoTT_Ended   : Boolean := False;
   HoTT_Built   : constant Boolean := Adaflight.Build_Features.HoTT_Telemetry;

   --  The device a registered display is: the OSD's unless it is one of the
   --  four registered after it.
   type Device is (OSD, CRSF, SRXL, OLED, HoTT);
   function Device_Of (On : Adaflight.Menu.Display_Index) return Device is
     (if On = CRSF_Display then CRSF
      elsif On = SRXL_Display then SRXL
      elsif On = OLED_Display then OLED
      elsif HoTT_Built and then On = HoTT_Display then HoTT
      else OSD);

   --  Layers, background and redraw are the OSD's alone. A grab ends the
   --  OSD's refresh pause, whose end would clear the screen. The OLED display
   --  counts a grab and a release. The HoTT display's heartbeat notes the
   --  text mode's run and its end.
   procedure Act (On : Adaflight.Menu.Display_Index; A : Adaflight.Menu.Action; Arg : Integer) is
      To : constant Device := Device_Of (On);
   begin
      case A is
         when Adaflight.Menu.Grab =>
            case To is
               when CRSF => Adaflight.STM32.Radio.Display_Grab;
               when SRXL => Adaflight.STM32.Radio.SRXL_Display_Grab;
               when OLED => OLED_Grabs := OLED_Grabs + 1;
               when OSD  => Adaflight.STM32.OSD.Menu_Grab;
               when HoTT =>
                  if HoTT_Built then
                     Adaflight.STM32.HoTT.Menu_Grab;
                     HoTT_Ran := not Adaflight.STM32.HoTT.Text_Stopped;
                  end if;
            end case;
            Adaflight.STM32.OSD.Resume_Refresh;
         when Adaflight.Menu.Release =>
            case To is
               when CRSF => Adaflight.STM32.Radio.Display_Release (Adaflight.STM32.Time.Millis);
               when SRXL => Adaflight.STM32.Radio.SRXL_Display_Release;
               when OLED => OLED_Grabs := Natural'Max (1, OLED_Grabs) - 1;
               when OSD  => Adaflight.STM32.OSD.Menu_Release;
               when HoTT =>
                  if HoTT_Built then
                     Adaflight.STM32.HoTT.Menu_Release;
                  end if;
            end case;
         when Adaflight.Menu.Clear =>
            case To is
               when CRSF => Adaflight.STM32.Radio.Display_Clear (Adaflight.STM32.Time.Millis);
               when SRXL => Adaflight.STM32.Radio.SRXL_Display_Clear;
               when OLED => Adaflight.STM32.Dashboard.Menu_Clear;
               when OSD  => Adaflight.STM32.OSD.Menu_Clear;
               when HoTT =>
                  if HoTT_Built then
                     Adaflight.STM32.HoTT.Menu_Clear;
                  end if;
            end case;
         when Adaflight.Menu.Layer_Select =>
            if To = OSD then
               Adaflight.STM32.OSD.Menu_Layer_Select (Natural'Max (0, Arg));
            end if;
         when Adaflight.Menu.Background =>
            if To = OSD then
               Adaflight.STM32.OSD.Menu_Background (Natural'Max (0, Arg));
            end if;
         when Adaflight.Menu.Redraw =>
            if To = OSD then
               Adaflight.STM32.OSD.Menu_Redraw (Armed_Now);
            end if;
         when Adaflight.Menu.Save_Config =>
            Save_Asked := True;
         when Adaflight.Menu.Arming_Disabled =>
            Held := Arg /= 0;
         when Adaflight.Menu.Stop_Motors =>
            Adaflight.STM32.Control.Stop_Motors;
         when Adaflight.Menu.Motor_Shutdown =>
            Adaflight.STM32.Motors.Shutdown;
         when Adaflight.Menu.Delay_Ms =>
            Adaflight.STM32.Time.Delay_Ms (Natural'Max (0, Natural'Min (10_000, Arg)));
         when Adaflight.Menu.System_Reset =>
            Reset_Asked := True;
         when Adaflight.Menu.Set_Reboot_Required =>
            Reboot_Flag := True;
         when Adaflight.Menu.Heartbeat =>
            if To = OSD then
               Adaflight.STM32.OSD.Menu_Heartbeat;
            elsif HoTT_Built and then To = HoTT then
               if not Adaflight.STM32.HoTT.Text_Stopped then
                  HoTT_Ran := True;
               elsif HoTT_Ran then
                  HoTT_Ended := True;
               end if;
            end if;
         when Adaflight.Menu.Begin_Transaction | Adaflight.Menu.Commit_Transaction =>
            null;
      end case;
   end Act;

   --  A write costs the bytes it queues on the OSD's MSP display port and
   --  nothing elsewhere.
   procedure Write
     (On : Adaflight.Menu.Display_Index; X : Adaflight.Menu.Column; Y : Adaflight.Menu.Column;
      Attr : Interfaces.Unsigned_8; Text : String; Cost : out Interfaces.Unsigned_32)
   is
      pragma Unreferenced (Attr);
   begin
      Cost := 0;
      case Device_Of (On) is
         when CRSF => Adaflight.STM32.Radio.Display_Write (Unsigned_8 (X), Unsigned_8 (Y), Text);
         when SRXL => Adaflight.STM32.Radio.SRXL_Display_Write (Unsigned_8 (X), Unsigned_8 (Y), Text);
         when OLED => Adaflight.STM32.Dashboard.Menu_Write (Unsigned_8 (X), Unsigned_8 (Y), Text);
         when OSD  => Adaflight.STM32.OSD.Menu_Write (Unsigned_8 (X), Unsigned_8 (Y), Text, Cost);
         when HoTT =>
            if HoTT_Built then
               Adaflight.STM32.HoTT.Menu_Write (Unsigned_8 (X), Unsigned_8 (Y), Text);
            end if;
      end case;
   end Write;

   procedure Write_Char
     (On : Adaflight.Menu.Display_Index; X : Adaflight.Menu.Column; Y : Adaflight.Menu.Column;
      Attr : Interfaces.Unsigned_8; C : Character)
   is
      pragma Unreferenced (Attr);
      Unused_Cost : Unsigned_32;
   begin
      case Device_Of (On) is
         when CRSF =>
            Adaflight.STM32.Radio.Display_Write_Char (Unsigned_8 (X), Unsigned_8 (Y), Character'Pos (C));
         when SRXL =>
            Adaflight.STM32.Radio.SRXL_Display_Write_Char (Unsigned_8 (X), Unsigned_8 (Y), Character'Pos (C));
         when OLED =>
            Adaflight.STM32.Dashboard.Menu_Write_Char (Unsigned_8 (X), Unsigned_8 (Y), C);
         when OSD =>
            Adaflight.STM32.OSD.Menu_Write (Unsigned_8 (X), Unsigned_8 (Y), (1 => C), Unused_Cost);
         when HoTT =>
            if HoTT_Built then
               Adaflight.STM32.HoTT.Menu_Write_Char (Unsigned_8 (X), Unsigned_8 (Y), Character'Pos (C));
            end if;
      end case;
   end Write_Char;

   package Nav is new Adaflight.Menu_Nav
     (Target_State      => Adaflight.Menu_Content.Target,
      Hooks_Of          => Adaflight.Menu_Content.Hooks_Of,
      Load              => Adaflight.Menu_Content.Load,
      On_Enter          => Adaflight.Menu_Content.On_Enter,
      On_Leave          => Adaflight.Menu_Content.On_Leave,
      On_Display_Update => Adaflight.Menu_Content.On_Display_Update,
      Line_Call         => Adaflight.Menu_Content.Line_Call,
      Set_Value         => Adaflight.Menu_Content.Set_Value,
      Refresh           => Adaflight.Menu_Content.Refresh,
      Lookup            => Adaflight.Menu_Content.Lookup,
      Act               => Act,
      Write             => Write,
      Write_Char        => Write_Char);

   --  The navigation's state and the menus' target live in the core coupled
   --  memory, which the main RAM has no room for.
   State : Nav.State with Linker_Section => ".bss.ccm";
   T     : Adaflight.Menu_Content.Target with Linker_Section => ".bss.ccm";
   Asked : Adaflight.Menu_Content.Requests;

   --  The page at the last pass, or -1 without a menu.
   Last_Page : Integer range -1 .. Adaflight.Menu.Menu_Id'Last := -1;

   function Label (S : String) return Adaflight.Menu.Label_Text is
      L : Adaflight.Menu.Label_Text;
   begin
      L.Length := Natural'Min (S'Length, Adaflight.Menu.Max_Text);
      L.Data (1 .. L.Length) := S (S'First .. S'First + L.Length - 1);
      return L;
   end Label;

   procedure Init
     (Version, Target_Name, Board_Name, Manufacturer : String; Display_Present : Boolean;
      Columns, Rows : Interfaces.Unsigned_8) is
   begin
      T.Wing := Adaflight.Build_Features.Wing;
      T.Identity := (Identifier  => Label ("ADFL"),
                     Version     => Label (Version),
                     Revision    => Label ("0000000"),
                     Target_Name => Label (Target_Name));
      T.Live.Board_Name := Label (Board_Name);
      T.Live.Manufacturer_Id := Label (Manufacturer);
      if Display_Present then
         Nav.Register_Display
           (State,
            (Columns          => Adaflight.Menu.Screen_Columns (Natural'Max (1, Natural (Columns))),
             Rows             => Adaflight.Menu.Screen_Rows (Natural'Max (8, Natural (Rows))),
             Full_Screen      => False,
             Supports_Symbols => True,
             others           => <>));
      end if;
   end Init;

   function Open return Boolean is (State.In_Menu);

   function Arming_Held return Boolean is (Held);

   function Reboot_Required return Boolean is (Reboot_Flag);

   function Sliders (C : Adaflight.Config_Groups.Configuration) return Adaflight.Menu.Slider_Settings is
      P : Adaflight.Config_Groups.Pid_Profile_Record renames
        C.Pid_Profiles (Natural'Min (3, Natural (C.System_Config.Pid_Profile_Index)));
      Mode : constant Natural := Natural'Min (2, Natural (P.Simplified_Pids_Mode));
   begin
      return (Mode         => Adaflight.PID_Profile.Simplified_Mode'Val (Mode),
              Gyro_Filter  => C.Gyro_Config.Simplified_Gyro_Filter /= 0,
              DTerm_Filter => P.Simplified_Dterm_Filter /= 0);
   end Sliders;

   procedure Run
     (C : in out Adaflight.Config_Groups.Configuration; F : Facts; Now_Us, Now_Ms : Interfaces.Unsigned_32;
      R : out Requests)
   is
      Was_Open : constant Boolean := State.In_Menu;
      Keys     : Nav.Key_Settings;
      Sticks   : Nav.Stick_Inputs;
      Before   : constant Adaflight.Menu_Content.Requests := Asked;
      Page     : Integer range -1 .. Adaflight.Menu.Menu_Id'Last;
      Unused_Pit, Unused_Ready : Boolean;
   begin
      R := (others => <>);
      Armed_Now := F.Armed;
      Sticks := (Throttle                => F.Channels (Adaflight.RC_Command.Throttle_Channel),
                 Yaw                     => F.Channels (2),
                 Pitch                   => F.Channels (1),
                 Roll                    => F.Channels (0),
                 Armed                   => F.Armed,
                 Paralyzed               => F.Paralyzed,
                 Stick_Commands_Disabled => F.Stick_Commands_Disabled,
                 Device_In_Menu          => False,
                 Joystick_Active         => F.Joystick_Active);
      if State.In_Menu or else Nav.Opens (State, Sticks) then
         T.Config := C;
         Adaflight.STM32.VTX.Read_State (T.VTX, T.VTX_Table);
         Adaflight.STM32.VTX.Peripheral (T.Live.VTX_Present, Unused_Pit, Unused_Ready, T.Live.VTX_Type);
         case T.VTX.Kind is
            when Adaflight.VTX.MSP_Device =>
               Adaflight.Menu_Content.Update_MSP_Status (T);
            when Adaflight.VTX.Tramp_Device =>
               Adaflight.Menu_Content.Update_Tramp_Status (T);
            when Adaflight.VTX.No_Device | Adaflight.VTX.SmartAudio_Device | Adaflight.VTX.RTC6705_Device =>
               null;
         end case;
      end if;
      T.Live.Acc_Present := F.Acc_Present;
      T.Live.Acc_Calibration_Needed := F.Acc_Present and then not F.Acc_Calibrated;
      T.Live.Acc_Calibration_Complete := F.Acc_Calibration_Complete;
      T.Live.Acc_Calibrated := F.Acc_Calibrated;
      T.Live.Gyro_Present := F.Gyro_Present;
      T.Live.Gyro_Calibration_Complete := F.Gyro_Calibration_Complete;
      T.Live.Used_MAh := F.Used_MAh;
      T.Live.Reboot_Required := Reboot_Flag;
      T.Live.Runtime_Features := F.Runtime_Features;
      T.Live.PID_Frequency := F.PID_Frequency;
      T.Live.Gate_Set_Readings := F.Gate_Set_Readings;
      T.Live.Gate_Distance_Cm := F.Gate_Distance_Cm;
      T.Live.Baro_Present := F.Baro_Present;
      T.Live.Baro_Calibrated := F.Baro_Calibrated;
      T.Live.Blackbox_May_Edit := F.Blackbox_May_Edit;
      T.Live.Card_Inserted := F.SD_Card.Inserted;
      T.Live.Card_Functional := F.SD_Card.Functional;
      T.Live.Card_File_System :=
        (case F.SD_Card.State is
            when Adaflight.MSP_Hardware_Out.Unknown        => Adaflight.Menu_Content.Unknown,
            when Adaflight.MSP_Hardware_Out.Fatal          => Adaflight.Menu_Content.Fatal,
            when Adaflight.MSP_Hardware_Out.Initialization => Adaflight.Menu_Content.Initialization,
            when Adaflight.MSP_Hardware_Out.Ready          => Adaflight.Menu_Content.Ready);
      T.Live.Card_Free_Bytes := F.SD_Card.Free_Bytes;
      T.Live.Card_Blocks := F.SD_Card.Block_Count;
      T.Live.Flash_Supported := F.Flash.Supported;
      T.Live.Flash_Sectors :=
        (if F.Flash.Supported and then F.Flash.End_Sector >= F.Flash.Start_Sector
         then Natural (F.Flash.End_Sector) - Natural (F.Flash.Start_Sector) + 1
         else 0);
      T.Live.Flash_Sector_Size := F.Flash_Sector_Size;
      T.Live.Flash_Offset := F.Flash.Offset;
      T.Live.Storage_Ready := F.Storage_Ready;
      for I in 0 .. 3 loop
         T.Live.RC_Data (I) := F.Channels (I);
         T.Live.RC_Data (I + 4) := F.Aux (I);
      end loop;
      Keys := (Start            => Adaflight.Menu_Content.Start_Menu (T),
               Background       => Natural (C.Osd_Config.Cms_Background_Type),
               Save_Exit        => Adaflight.Menu_Content.Save_Exit,
               Save_Exit_Reboot => Adaflight.Menu_Content.Save_Exit_Reboot);
      Nav.Update
        (State, T, Keys, Sliders (C), Sticks, Reboot_Flag, Now_Us, Now_Ms,
         (if State.Port in Adaflight.Menu.Display_Index and then Device_Of (State.Port) /= OSD
          then Unsigned_32'Last
          else Adaflight.STM32.OSD.Menu_Room));
      if HoTT_Ended then
         HoTT_Ended := False;
         if State.In_Menu and then State.Has_Menu then
            Nav.Exit_Menu (State, T, Adaflight.Menu.Save);
         end if;
      end if;
      if Was_Open or else State.In_Menu then
         C := T.Config;
         Adaflight.STM32.VTX.Write_State (T.VTX);
      end if;
      Asked := T.Asked;
      R.Acc_Calibration := Asked.Acc_Calibrations /= Before.Acc_Calibrations;
      R.Gyro_Calibration := Asked.Gyro_Calibrations /= Before.Gyro_Calibrations;
      R.Baro_Calibration := Asked.Baro_Calibrations /= Before.Baro_Calibrations;
      R.Gate_Start := Asked.Gate_Starts /= Before.Gate_Starts;
      R.Gate_End := Asked.Gate_Ends /= Before.Gate_Ends;
      Page := (if State.In_Menu then State.Id else -1);
      R.Page_Change := Page /= Last_Page;
      Last_Page := Page;
      R.PID_Profile := Asked.PID_Changes /= Before.PID_Changes;
      R.PID_Profile_Idx := Asked.PID_Asked;
      R.Rate_Profile := Asked.Rate_Changes /= Before.Rate_Changes;
      R.Rate_Profile_Idx := Asked.Rate_Asked;
      R.PID_Init := Asked.PID_Config_Inits /= Before.PID_Config_Inits;
      R.MAh_Restore := Asked.MAh_Restores /= Before.MAh_Restores;
      R.MAh_Restored := Asked.MAh_Restored;
      R.Flash_Erase := Asked.Flash_Erases /= Before.Flash_Erases;
      R.Mass_Storage := Asked.MSC_Resets /= Before.MSC_Resets;
      R.Offset_Minutes := Asked.MSC_Reset_Offset;
      R.LED_Strip_On := Asked.LED_Strip_Enables /= Before.LED_Strip_Enables;
      R.LED_Strip_Off := Asked.LED_Strip_Disables /= Before.LED_Strip_Disables;
      R.Save := Save_Asked;
      R.Reset := Reset_Asked;
      Save_Asked := False;
      Reset_Asked := False;
   end Run;

   function Display_Of (Columns, Rows : Unsigned_8) return Adaflight.Menu.Display is
     (Columns          => Adaflight.Menu.Screen_Columns (Natural'Max (1, Natural (Columns))),
      Rows             => Adaflight.Menu.Screen_Rows (Natural'Max (8, Natural (Rows))),
      Full_Screen      => False,
      Supports_Symbols => False,
      others           => <>);

   procedure Register_CRSF (Columns, Rows : Interfaces.Unsigned_8) is
   begin
      if State.Port_Count < Adaflight.Menu.Max_Displays then
         Nav.Register_Display (State, Display_Of (Columns, Rows));
         CRSF_Display := State.Port_Count - 1;
      end if;
   end Register_CRSF;

   procedure Register_SRXL is
   begin
      if State.Port_Count < Adaflight.Menu.Max_Displays then
         Nav.Register_Display
           (State, Display_Of (Adaflight.SRXL_Telemetry.Input_Columns, Adaflight.SRXL_Telemetry.Rows));
         SRXL_Display := State.Port_Count - 1;
      end if;
   end Register_SRXL;

   function SRXL_Registered return Boolean is (SRXL_Display >= 0);

   procedure Register_OLED is
   begin
      if State.Port_Count < Adaflight.Menu.Max_Displays then
         Nav.Register_Display (State, Display_Of (Adaflight.Dashboard.Columns, Adaflight.Dashboard.Rows));
         OLED_Display := State.Port_Count - 1;
      end if;
   end Register_OLED;

   function OLED_Grabbed return Boolean is (OLED_Grabs > 0);

   procedure Register_HoTT is
   begin
      Adaflight.STM32.HoTT.Menu_Register;
      if State.Port_Count < Adaflight.Menu.Max_Displays then
         Nav.Register_Display
           (State,
            (Columns          => Adaflight.HoTT_Telemetry.Text_Cols,
             Rows             => Adaflight.HoTT_Telemetry.Text_Rows,
             Full_Screen      => True,
             Supports_Symbols => False,
             others           => <>));
         HoTT_Display := State.Port_Count - 1;
      end if;
   end Register_HoTT;

   procedure Open_On_HoTT (C : Adaflight.Config_Groups.Configuration) is
      Unused_Found : Boolean;
   begin
      if State.In_Menu then
         return;
      end if;
      if HoTT_Display >= 0 then
         Nav.Select_Display (State, HoTT_Display, Unused_Found);
      end if;
      T.Config := C;
      Nav.Open (State, T, Adaflight.Menu_Content.Start_Menu (T), Natural (C.Osd_Config.Cms_Background_Type));
   end Open_On_HoTT;

   procedure Leave_Saving (C : in out Adaflight.Config_Groups.Configuration) is
   begin
      if State.In_Menu and then State.Has_Menu then
         T.Config := C;
         Adaflight.STM32.VTX.Read_State (T.VTX, T.VTX_Table);
         Nav.Exit_Menu (State, T, Adaflight.Menu.Save);
         C := T.Config;
         Adaflight.STM32.VTX.Write_State (T.VTX);
      end if;
   end Leave_Saving;

   procedure Set_Key (K : Button_Key) is
   begin
      Nav.Set_Extern_Key
        (State,
         (case K is
             when No_Key => Nav.None,
             when Up     => Nav.Up,
             when Down   => Nav.Down,
             when Left   => Nav.Left,
             when Right  => Nav.Right));
   end Set_Key;

   procedure Open_Again (C : Adaflight.Config_Groups.Configuration) is
   begin
      if not State.In_Menu then
         T.Config := C;
      end if;
      Nav.Open (State, T, Adaflight.Menu_Content.Start_Menu (T), Natural (C.Osd_Config.Cms_Background_Type));
   end Open_Again;

   function On_SRXL return Boolean is (State.In_Menu and then SRXL_Display >= 0 and then State.Port = SRXL_Display);

   procedure Resize_CRSF (Columns, Rows : Interfaces.Unsigned_8) is
      D : constant Adaflight.Menu.Display := Display_Of (Columns, Rows);
   begin
      if CRSF_Display >= 0 and then not State.In_Menu then
         State.Ports (CRSF_Display).Columns := D.Columns;
         State.Ports (CRSF_Display).Rows := D.Rows;
      end if;
   end Resize_CRSF;

   function CRSF_Registered return Boolean is (CRSF_Display >= 0);

   function On_CRSF return Boolean is (State.In_Menu and then CRSF_Display >= 0 and then State.Port = CRSF_Display);

   procedure Open_On_CRSF (C : Adaflight.Config_Groups.Configuration; Opened : out Boolean) is
      Found : Boolean := False;
   begin
      Opened := False;
      if CRSF_Display >= 0 and then not State.In_Menu then
         Nav.Select_Display (State, CRSF_Display, Found);
         if Found then
            T.Config := C;
            Nav.Open (State, T, Adaflight.Menu_Content.Start_Menu (T), Natural (C.Osd_Config.Cms_Background_Type));
            Opened := True;
         end if;
      end if;
   end Open_On_CRSF;

   procedure Leave is
   begin
      if State.In_Menu and then State.Has_Menu then
         Nav.Exit_Menu (State, T, Adaflight.Menu.Plain);
      end if;
   end Leave;

   procedure Set_Gate (Lat, Lon : Interfaces.Integer_32) is
   begin
      T.Config.Gps_Lap_Timer_Config.Gate_Lat := Lat;
      T.Config.Gps_Lap_Timer_Config.Gate_Lon := Lon;
   end Set_Gate;
end Adaflight.STM32.Menu;
