--  The menu system on the board's OSD display: the menus over the target's
--  state, the sticks read as keys, the draws and actions on the OSD chip,
--  and the requests the menus make of the runtime, which the flight carries
--  out after each pass.
with Interfaces;
with Adaflight.Config_Groups;
with Adaflight.MSP_Hardware_Out;
with Adaflight.RC_Command;
package Adaflight.STM32.Menu is
   --  What the menu reads from the flight at a pass: the sticks, the arming
   --  and the modes that hold the menu off, the sensors with their
   --  calibrations, the loop rate, the running features, and the lap timer's
   --  gate readings and distance to the gate. Storage readings are taken
   --  while a menu is open: the flash chip's and the SD card's summaries,
   --  whether the recorder lets its settings change, and whether mass
   --  storage mode can start.
   type Facts is record
      Channels                  : Adaflight.RC_Command.Channel_Values := (others => 1_500.0);
      Aux                       : Adaflight.RC_Command.Channel_Values := (others => 1_500.0);
      Armed                     : Boolean := False;
      Paralyzed                 : Boolean := False;
      Stick_Commands_Disabled   : Boolean := False;
      Joystick_Active           : Boolean := False;
      Acc_Present               : Boolean := False;
      Acc_Calibration_Complete  : Boolean := True;
      Acc_Calibrated            : Boolean := False;
      Gyro_Present              : Boolean := False;
      Gyro_Calibration_Complete : Boolean := False;
      Used_MAh                  : Boolean := False;
      PID_Frequency             : Float range 0.0 .. 65_535.0 := 0.0;
      Runtime_Features          : Interfaces.Unsigned_32 := 0;
      Gate_Set_Readings         : Interfaces.Unsigned_16 := 0;
      Gate_Distance_Cm          : Interfaces.Unsigned_32 := 0;
      Baro_Present              : Boolean := False;
      Baro_Calibrated           : Boolean := False;
      Blackbox_May_Edit         : Boolean := True;
      Flash                     : Adaflight.MSP_Hardware_Out.Flash_Values;
      Flash_Sector_Size         : Interfaces.Unsigned_32 := 0;
      SD_Card                   : Adaflight.MSP_Hardware_Out.SD_Card_Values;
      Storage_Ready             : Boolean := False;
   end record;

   --  The requests a pass made: the calibrations, the lap timer's gate
   --  setting started and ended, and the PID and rate profiles changed to
   --  the ones asked for. Others set up the PID configuration again, restore
   --  the stored charge, erase the flash chip's logs, save the
   --  configuration, reset the board into flight or mass storage mode, and
   --  turn the LED strip on or off.
   --  Page_Change says that the menu opened, closed or went to another page
   --  since the last pass. A page stores its changes when it is left.
   type Requests is record
      Acc_Calibration  : Boolean := False;
      Gyro_Calibration : Boolean := False;
      Baro_Calibration : Boolean := False;
      Gate_Start       : Boolean := False;
      Gate_End         : Boolean := False;
      Page_Change      : Boolean := False;
      PID_Profile      : Boolean := False;
      PID_Profile_Idx  : Interfaces.Unsigned_8 := 0;
      Rate_Profile     : Boolean := False;
      Rate_Profile_Idx : Interfaces.Unsigned_8 := 0;
      PID_Init         : Boolean := False;
      MAh_Restore      : Boolean := False;
      MAh_Restored     : Interfaces.Unsigned_32 := 0;
      Flash_Erase      : Boolean := False;
      Save             : Boolean := False;
      Reset            : Boolean := False;
      Mass_Storage     : Boolean := False;
      Offset_Minutes   : Interfaces.Integer_16 := 0;
      LED_Strip_On     : Boolean := False;
      LED_Strip_Off    : Boolean := False;
   end record;

   --  The firmware's identity for the firmware menu, and the OSD display
   --  registered when the OSD has a port.
   procedure Init
     (Version, Target_Name, Board_Name, Manufacturer : String; Display_Present : Boolean;
      Columns, Rows : Interfaces.Unsigned_8);

   function Open return Boolean;
   --  Whether the menu holds arming, and whether it asked for a reboot.
   function Arming_Held return Boolean;
   function Reboot_Required return Boolean;

   --  One pass: the live configuration taken, the sticks read, the menu
   --  drawn, the menu's edits given to the live configuration while a menu
   --  is open, and the requests of the pass.
   procedure Run
     (C : in out Adaflight.Config_Groups.Configuration; F : Facts; Now_Us, Now_Ms : Interfaces.Unsigned_32;
      R : out Requests);

   --  The lap timer's gate the flight set, into the menu's configuration.
   procedure Set_Gate (Lat, Lon : Interfaces.Integer_32);

   --  The CRSF transmitter's display, registered after the OSD's when the
   --  CRSF telemetry runs, at the screen's size, which an open command sets
   --  again while the menu is closed; whether it is registered, and whether
   --  the menu shows on it.
   procedure Register_CRSF (Columns, Rows : Interfaces.Unsigned_8);
   procedure Resize_CRSF (Columns, Rows : Interfaces.Unsigned_8);
   function CRSF_Registered return Boolean;
   function On_CRSF return Boolean;
   --  The menu opened on the CRSF display from the start menu over the live
   --  configuration, when the display is registered and the menu closed, and
   --  the menu left without saving on the display it shows on.
   procedure Open_On_CRSF (C : Adaflight.Config_Groups.Configuration; Opened : out Boolean);
   procedure Leave;
   --  The SRXL transmitter's display, registered after the CRSF one when the
   --  SRXL telemetry runs, at the text generator's size; whether it is
   --  registered, and whether the menu shows on it.
   procedure Register_SRXL;
   function SRXL_Registered return Boolean;
   function On_SRXL return Boolean;
   --  The OLED dashboard's display, registered after the OSD's when the
   --  display answered its start, and whether the menu holds it.
   procedure Register_OLED;
   function OLED_Grabbed return Boolean;
   --  The HoTT text mode's display, registered after the OLED's when a
   --  telemetry provider names a HoTT port, full screen at the text mode's
   --  size. A menu that shows on it leaves with a save once the text mode
   --  stops after it ran with the menu there.
   procedure Register_HoTT;
   --  What a text mode request asks: the menu opened from the start menu on
   --  the HoTT display over the live configuration, when it is closed; the
   --  menu left with a save on the display it shows on, its edits given to
   --  the live configuration; a button's key, kept for the next pass; and
   --  the menu opened again, which moves an open menu to the next display.
   type Button_Key is (No_Key, Up, Down, Left, Right);
   procedure Open_On_HoTT (C : Adaflight.Config_Groups.Configuration);
   procedure Leave_Saving (C : in out Adaflight.Config_Groups.Configuration);
   procedure Set_Key (K : Button_Key);
   procedure Open_Again (C : Adaflight.Config_Groups.Configuration);
end Adaflight.STM32.Menu;
