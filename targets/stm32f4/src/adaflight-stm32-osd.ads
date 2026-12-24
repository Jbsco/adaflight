--  The OSD display of the board: the MAX7456 chip's select pin held from the
--  start, the chip and its display port started over the chip's SPI bus when
--  the OSD feature is on and the display device setting allows it, or the
--  MSP display port that draws on a goggle system over the MSP UART the OSD
--  setting names, the stored canvas fitted to the display, the readiness
--  the OSD replies report and the font characters a configurator writes.
with Interfaces;
with Adaflight.Config_Groups;
with Adaflight.Flight_Plan;
with Adaflight.Flight_Plan_Capture;
with Adaflight.MSP_Font_In;
with Adaflight.OSD_Render;
with Adaflight.OSD_Task;
with Adaflight.OSD_Warnings;
with Adaflight.Scheduler;
with Adaflight.STM32.GPS;
with Adaflight.STM32.USART;
package Adaflight.STM32.OSD is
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

   --  The OSD's settings from the stored configuration and the firmware's
   --  version for its boot screen, again after the configuration changes.
   procedure Configure (C : Adaflight.Config_Groups.Configuration; Version : String)
     with Pre => Version'Length in 1 .. Adaflight.OSD_Task.Max_Version;

   --  What the battery symbol and the page of craft specifications show of
   --  the selected battery, rate and PID profiles, a part of Configure.
   procedure Take_Profiles (C : Adaflight.Config_Groups.Configuration);

   --  The element positions analyzed again at the next frame.
   procedure Analyze_Again;

   --  A profile change from MSP, the menu or a switch, before Configure.
   procedure Change_Profile (Index : Interfaces.Unsigned_8);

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

   --  Display state that the warnings line reads: a visual beeper mark that
   --  was not shown yet, and the waypoint capture.
   function Visual_Beeper return Boolean;
   function Waypoint_Capture return Adaflight.Flight_Plan_Capture.Capture;

   --  The flight time of the task's statistics, and whether the task counts
   --  it, which it does from its boot screen on.
   function Flight_Time_Us return Interfaces.Unsigned_32;
   function Counts_Flight_Time return Boolean;

   --  The OSD task's check: due once a frame is.
   function Task_Due (Now_Us : Interfaces.Unsigned_32) return Boolean;

   --  The task's steps on the flight's readings: one group of the renderers'
   --  inputs, one record of the task's context, and what the warnings line
   --  reads. Each step reads only what its state or its element shows.
   generic
      with procedure Read_Group (G : Adaflight.OSD_Render.Flight_Group; D : in out Adaflight.OSD_Render.Inputs);
      with procedure Read_Record
        (R : Adaflight.OSD_Task.Flight_Record; Now_Us : Interfaces.Unsigned_32;
         C : in out Adaflight.OSD_Task.Context);
      with procedure Read_Warnings (W : out Adaflight.OSD_Warnings.Inputs);
   package Frames is
      --  One state of the OSD task: the display's answers for the state taken
      --  first, then the state, then its operations done on the display. The
      --  warnings element writes the craft name with the craft name messages
      --  on.
      procedure Run
        (Now_Us : Interfaces.Unsigned_32; Armed : Boolean; Craft_Name : in out Adaflight.Config_Groups.Bytes_17;
         Sched : in out Adaflight.Scheduler.State)
        with No_Inline;

      --  The warning line as it reads now, with its blink and severity, for
      --  the MSP warnings reply.
      procedure Warning
        (Line     : out Adaflight.OSD_Warnings.Text; Blinking : out Boolean;
         Severity : out Adaflight.OSD_Warnings.Severity)
        with No_Inline;
   end Frames;
end Adaflight.STM32.OSD;
