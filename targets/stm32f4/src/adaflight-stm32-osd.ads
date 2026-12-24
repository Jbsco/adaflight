--  The OSD display of the board: the MAX7456 chip's select pin held from the
--  start, the chip and its display port started over the chip's SPI bus when
--  the OSD feature is on and the display device setting allows it, or the
--  MSP display port that draws on a goggle system over the MSP UART the OSD
--  setting names, the stored canvas fitted to the display, the readiness
--  the OSD replies report and the font characters a configurator writes.
with Interfaces;
with Adaflight.Arming;
with Adaflight.Battery;
with Adaflight.Config_Groups;
with Adaflight.ESC_Sensor;
with Adaflight.Flight_Plan;
with Adaflight.Flight_Plan_Capture;
with Adaflight.Flight_Plan_Nav;
with Adaflight.GPS_Lap_Timer;
with Adaflight.MSP_Font_In;
with Adaflight.OSD_Render;
with Adaflight.OSD_Task;
with Adaflight.OSD_Warnings;
with Adaflight.Scheduler;
with Adaflight.STM32.GPS;
with Adaflight.STM32.USART;
with Adaflight.VTX_Table;
with Adaflight.Wing_Launch;
package Adaflight.STM32.OSD is
   use type Interfaces.Integer_16;
   use type Interfaces.Integer_32;
   --  The select pin as the stored configuration names it, before the SPI
   --  buses start: driven high when the configuration asks for it, else an
   --  input with its pull up.
   procedure Preinit (C : Adaflight.Config_Groups.Configuration);

   --  The display device the configuration selects, started with the OSD
   --  feature on. Disable_Feature says no display started, which turns the
   --  feature off until the next start.
   procedure Init
     (C : in out Adaflight.Config_Groups.Configuration; Feature_OSD : Boolean; Disable_Feature : out Boolean);

   function Device return Adaflight.OSD_Task.Device_Kind;
   function Port_Present return Boolean;
   --  The MSP display port's UART, when it has one, and whether an MSP line
   --  runs there once the MSP ports open; frames go out only on such a line.
   procedure Display_Port (On_UART : out Boolean; N : out Adaflight.STM32.USART.Number);
   procedure Set_Display_Line (Present : Boolean);
   --  The display's columns and rows, zero before the chip answers.
   procedure Dimensions (Columns, Rows : out Interfaces.Unsigned_8);
   --  Whether the MAX7456's last screen draw sent all it found changed,
   --  with no transfer under way.
   function Screen_Synced return Boolean;

   --  The display's readiness for the OSD replies: a chip that did not
   --  answer is started again first, with a redraw while disarmed.
   procedure Check_Ready (C : Adaflight.Config_Groups.Configuration; Armed : Boolean; Ready : out Boolean);

   --  The display as the menu takes it: grabbed and released, cleared,
   --  its layer and background selected, redrawn while disarmed, its
   --  heartbeat run, and text written at a position; Grabbed while the
   --  menu holds it, which the OSD task waits out.
   --  The refresh pause ends: a camera key wants the screen.
   procedure Resume_Refresh;
   procedure Menu_Grab;
   procedure Menu_Release;
   function Grabbed return Boolean;
   procedure Menu_Clear;
   procedure Menu_Layer_Select (Layer : Natural);
   procedure Menu_Background (Kind : Natural);
   procedure Menu_Redraw (Armed : Boolean);
   procedure Menu_Heartbeat;
   procedure Menu_Write (X, Y : Interfaces.Unsigned_8; Text : String; Cost : out Interfaces.Unsigned_32);
   --  The bytes the menu may write in one pass: the MSP UARTs' free transmit
   --  room for the MSP display port, no limit for the chip.
   function Menu_Room return Interfaces.Unsigned_32;

   --  Whether a UART carries a device's MSP stream rather than a
   --  configurator: the MSP display port's UART, or one with an MSP video
   --  transmitter or a lidar.
   function Peripheral (N : Adaflight.STM32.USART.Number) return Boolean;

   --  Whether a font character write goes to the chip, which needs it found.
   function Font_Write_Taken return Boolean;
   procedure Write_Font (Address : Interfaces.Unsigned_16; Data : Adaflight.MSP_Font_In.Character_Data);

   --  What the OSD reads from the flight at a frame: the arming and its reasons, the failsafe, the boxes and
   --  flight modes, the attitude in decidegrees with whether the craft is upright, the small angle and the
   --  earth's up in the body frame, the acceleration in g, the throttle and the sticks, the RSSI, the link's
   --  quality and the active antenna, the battery in centivolts, centiamps, milliamp hours and watt hours,
   --  the motors with their outputs and range, which of them run above the disarm output, the ESC sensor's
   --  readings over every motor and for each one, the profiles with their names and the PID profile's gains,
   --  the estimated altitude and climb rate, the rangefinder's altitude, the custom text, the lap timer with
   --  its clock, the adjustment shown with its value, the flight log's box and device, the video transmitter's
   --  presence, status, power index and table with its control disable box, and the flight totals.
   type Motor_Flags is array (Adaflight.OSD_Render.Motor_Index) of Boolean;
   type Facts is record
      Armed             : Boolean := False;
      Was_Ever_Armed    : Boolean := False;
      Failsafe_Active   : Boolean := False;
      Trying_To_Arm     : Boolean := False;
      Last_Beacon_Us    : Interfaces.Unsigned_32 := 0;
      Arm_Box           : Boolean := False;
      OSD_Switch        : Boolean := False;
      Disabled          : Adaflight.Arming.Disable_Set := (others => False);
      Modes             : Adaflight.Arming.Mode_Set := (others => False);
      Airmode           : Boolean := False;
      Anti_Gravity      : Boolean := False;
      Crash_Flip_Box    : Boolean := False;
      Crash_Flip_Active : Boolean := False;
      Upright           : Boolean := True;
      Small_Angle       : Interfaces.Unsigned_8 := 25;
      Ready_Box         : Boolean := False;
      Acro_Trainer_Box  : Boolean := False;
      Antenna           : Interfaces.Integer_8 := 0;
      Earth_Up          : Adaflight.OSD_Render.Axis_Vector := (others => 0.0);
      VTX_Present       : Boolean := False;
      VTX_Status_OK     : Boolean := False;
      VTX_Status        : Interfaces.Unsigned_8 := 0;
      VTX_Power_OK      : Boolean := False;
      VTX_Power_Index   : Interfaces.Unsigned_8 := 0;
      VTX_Disable_Box   : Boolean := False;
      VTX_Table         : Adaflight.VTX_Table.Table;
      Launch_Control    : Boolean := False;
      --  A wing build's launch: whether it runs, and its stage.
      Wing_Launch       : Boolean := False;
      Wing_Launch_State : Adaflight.Wing_Launch.State := Adaflight.Wing_Launch.Idle;
      Acc_Present       : Boolean := False;
      Baro_Present      : Boolean := False;
      Pitch_Trim        : Interfaces.Integer_16 := 0;
      G_Force           : Float range 0.0 .. 100.0 := 0.0;
      Roll              : Interfaces.Integer_16 := 0;
      Pitch             : Interfaces.Integer_16 := 0;
      Yaw               : Adaflight.OSD_Render.Yaw_Decidegrees := 0;
      Throttle_Percent  : Integer range -100 .. 100 := 0;
      Full_Throttle_Us  : Interfaces.Unsigned_32 := 0;
      Full_Throttles    : Interfaces.Unsigned_32 := 0;
      Average_Throttle  : Interfaces.Integer_8 := 0;
      Throttle_High     : Boolean := False;
      Pitch_High        : Boolean := False;
      Aux_Rc            : Float range 0.0 .. 5_000.0 := 1_500.0;
      RSSI_Percent      : Interfaces.Unsigned_8 range 0 .. 100 := 0;
      RSSI_Dbm          : Interfaces.Integer_16 := -130;
      RSNR              : Interfaces.Integer_16 := -30;
      Link_Quality      : Interfaces.Unsigned_16 range 0 .. 1_023 := 0;
      Link_Percent      : Interfaces.Unsigned_16 range 0 .. 300 := 0;
      Link_Source       : Adaflight.OSD_Render.Link_Quality_Source := Adaflight.OSD_Render.None;
      RF_Mode           : Interfaces.Unsigned_8 := 0;
      Uplink_mW         : Interfaces.Unsigned_16 := 0;
      GPS_Feature       : Boolean := False;
      GPS               : Adaflight.STM32.GPS.Readings;
      Battery           : Adaflight.Battery.Battery_State := Adaflight.Battery.OK;
      Pack_Voltage      : Interfaces.Unsigned_16 range 0 .. 20_000 := 0;
      Cell_Voltage      : Interfaces.Unsigned_16 := 0;
      Full_Cell_Voltage : Interfaces.Unsigned_16 := 410;
      Amperage          : Interfaces.Integer_32 range -100_000 .. 100_000 := 0;
      MAh_Drawn         : Interfaces.Integer_32 range 0 .. 2 ** 24 := 0;
      Used_MAh          : Boolean := False;
      Wh_Drawn          : Float := 0.0;
      Blackbox_Box      : Boolean := False;
      Blackbox_Working  : Boolean := False;
      Blackbox_Full     : Boolean := False;
      Log_Number        : Interfaces.Integer_32 := -1;
      --  The dynamic notch: whether it runs, and its highest center frequency
      --  since arming.
      Notch_Active      : Boolean := False;
      Peak_Hz           : Natural range 0 .. 1_000 := 0;
      Battery_Percent   : Interfaces.Unsigned_8 := 0;
      Battery_Capacity  : Interfaces.Unsigned_16 := 0;
      Motors            : Adaflight.OSD_Render.Motor_Count := 4;
      Motor_Output      : Adaflight.OSD_Render.Motor_Outputs := (others => 0.0);
      Output_Low        : Float range 0.0 .. 3_000.0 := 1_000.0;
      Output_High       : Float range 0.0 .. 3_000.0 := 2_000.0;
      Motors_Running    : Boolean := False;
      Motor_Active      : Motor_Flags := (others => False);
      ESC_Feature       : Boolean := False;
      DShot_Configured  : Boolean := False;
      ESC_Erpm_To_Hz    : Float range 0.0 .. 1.0 := 0.0;
      ESC_Combined      : Adaflight.ESC_Sensor.Reading;
      ESC_Motors        : Adaflight.ESC_Sensor.Readings;
      PID_Index         : Interfaces.Unsigned_8 := 0;
      Rate_Index        : Interfaces.Unsigned_8 := 0;
      PIDs              : Adaflight.OSD_Render.PID_Axes;
      PID_Profile_Name  : Adaflight.Config_Groups.Bytes_9 := (others => 0);
      Rate_Profile_Name : Adaflight.Config_Groups.Bytes_9 := (others => 0);
      Battery_Index     : Interfaces.Unsigned_8 := 0;
      Battery_Profile_Name : Adaflight.Config_Groups.Bytes_9 := (others => 0);
      Craft_Name        : Adaflight.Config_Groups.Bytes_17 := (others => 0);
      Pilot_Name        : Adaflight.Config_Groups.Bytes_17 := (others => 0);
      Messages          : Adaflight.Config_Groups.Bytes_17_List_4 := (others => (others => 0));
      Altitude_Cm       : Interfaces.Integer_32 range -40_000_000 .. 40_000_000 := 0;
      Pitot_Present     : Boolean := False;
      Debug             : Adaflight.OSD_Render.Debug_Values := (others => 0);
      Airspeed_Cm_S     : Float range -200_000.0 .. 200_000.0 := 0.0;
      Rangefinder_Cm    : Interfaces.Integer_32 := 0;
      Custom_Text       : Adaflight.OSD_Render.Custom_Text;
      Lap               : Adaflight.GPS_Lap_Timer.Timer;
      Lap_Clock_Ms      : Interfaces.Unsigned_32 := 0;
      Adjustment_Present : Boolean := False;
      Adjustment_Name    : Adaflight.OSD_Render.Name;
      Adjustment_Value   : Interfaces.Integer_32 := 0;
      Total_Flights      : Interfaces.Unsigned_32 := 0;
      Core_Temperature   : Interfaces.Integer_16 := 0;
      Total_Time_S       : Interfaces.Unsigned_32 := 0;
      Total_Dist_M       : Interfaces.Unsigned_32 := 0;
      Vario             : Interfaces.Integer_16 := 0;
      Pos_Hold_Ready    : Boolean := False;
      Pos_Hold_Failure  : Boolean := False;
      --  The flight plan executor's state and abort reason, and whether its
      --  rescue descent flies, in a build with the flight plan.
      Plan_State        : Adaflight.Flight_Plan_Nav.Nav_State := Adaflight.Flight_Plan_Nav.Idle;
      Plan_Abort        : Adaflight.Flight_Plan_Nav.Abort_Reason := Adaflight.Flight_Plan_Nav.None;
      Rescue_Descent    : Boolean := False;
      --  For the map and the waypoint elements: whether the executor flies,
      --  its waypoint, the distance to it in metres, the bearing in tenths
      --  of a degree and the time in seconds, and whether it flies a rescue
      --  plan.
      Plan_Active       : Boolean := False;
      Plan_Index        : Interfaces.Unsigned_8 := 0;
      Plan_Distance_M   : Float range -1.0e9 .. 1.0e9 := -1.0;
      Plan_Bearing_Deci : Interfaces.Integer_32 range -1 .. 3599 := -1;
      Plan_ETA_S        : Interfaces.Unsigned_16 := 0;
      Rescue_Plan       : Boolean := False;
      Rescue_Configured : Boolean := False;
      Rescue_Available  : Boolean := False;
      Rescue_OK         : Boolean := True;
      Rescue_Heading_OK : Boolean := False;
   end record;

   --  The OSD's settings from the stored configuration and the firmware's
   --  version for its boot screen, again after the configuration changes.
   procedure Configure (C : Adaflight.Config_Groups.Configuration; Version : String)
     with Pre => Version'Length in 1 .. Adaflight.OSD_Task.Max_Version;

   --  What the battery symbol and the page of craft specifications show of
   --  the selected battery, rate and PID profiles, a part of Configure.
   procedure Take_Profiles (C : Adaflight.Config_Groups.Configuration);

   --  The element positions analyzed again at the next frame.
   procedure Analyze_Again;

   --  An active element or an enabled statistic reads the accelerometer.
   function Needs_Accelerometer return Boolean;

   --  A beep began: the warnings show the visual beeper's mark at their
   --  next rendering, once.
   procedure Set_Visual_Beeper;

   --  Whether the statistics page stays off after the next disarming.
   procedure Suppress_Stats (Value : Boolean);

   --  The flight plan the map and the waypoint elements show.
   procedure Set_Plan (Plan : Adaflight.Flight_Plan.Plan);

   --  One poll of the flown trail for the map, from the GPS solution, home
   --  and the arming state.
   procedure Step_Trail (Now_Us : Interfaces.Unsigned_32; Armed : Boolean; GPS : Adaflight.STM32.GPS.Readings);

   --  One step of the waypoint capture's gesture, which edits the plan.
   --  The warnings show its message and clear it once it has expired.
   procedure Step_Capture
     (Plan : in out Adaflight.Flight_Plan.Plan; Now_Us : Interfaces.Unsigned_32;
      Switch_Active, Channels_Valid, Plan_Active : Boolean; Where : Adaflight.Flight_Plan_Capture.Position);

   --  The OSD task's check: due once a frame is.
   function Task_Due (Now_Us : Interfaces.Unsigned_32) return Boolean;

   --  One state of the OSD task: the display's answers for the state taken
   --  first, then the state, then its operations done on the display.
   procedure Run (F : Facts; Now_Us : Interfaces.Unsigned_32; Sched : in out Adaflight.Scheduler.State);

   --  The warning line as it reads now from the last readings, with its blink
   --  and severity, for the MSP warnings reply.
   procedure Warning
     (Line     : out Adaflight.OSD_Warnings.Text; Blinking : out Boolean;
      Severity : out Adaflight.OSD_Warnings.Severity);

   --  The craft name as the last state left it, written by the warnings
   --  element with the craft name messages on.
   function Craft_Name return Adaflight.Config_Groups.Bytes_17;
end Adaflight.STM32.OSD;
