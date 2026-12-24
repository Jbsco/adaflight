--  The MSP in messages that write the OSD's configuration and canvas: the
--  general settings with the video system, units, alarms, warnings,
--  profile, stick overlay and camera frame; a timer; an element's position
--  or a statistic's switch; and the canvas size an HD transmitter reports.
--  A request reads zero past its end. A timer past the two, an element past
--  the build's list, or a field outside its setting's range is an error that
--  writes and changes nothing.
with Interfaces;
with Adaflight.Bytes; use Adaflight.Bytes;
with Adaflight.Config_Groups; use Adaflight.Config_Groups;
with Adaflight.MSP_Write_Plans;
with Adaflight.OSD_Element_List;

package Adaflight.MSP_OSD_In with SPARK_Mode is
   use type Interfaces.Unsigned_16;

   Set_OSD_Config_Command : constant := 85;
   Set_OSD_Canvas_Command : constant := 188;

   function Handles (Command : Interfaces.Unsigned_16) return Boolean is
     (Command in Set_OSD_Config_Command | Set_OSD_Canvas_Command);

   type Result is (Ack, Error);

   --  The runtime work a write asks for. After each configuration write that
   --  is accepted, the OSD takes its settings again. An element's position or
   --  a profile selection has its active elements analyzed again, and a
   --  profile selection has that profile taken up. A canvas that switches the
   --  board to HD has the configuration written with a restart.
   type Effects is record
      Settings_Change : Boolean := False;
      OSD_Elements    : Boolean := False;
      Profile_Change  : Boolean := False;
      Profile         : Byte := 0;
      Save            : Boolean := False;
      Reboot          : Boolean := False;
   end record;

   No_Effects : constant Effects :=
     (Settings_Change | OSD_Elements | Profile_Change | Save | Reboot => False, Profile => 0);

   Max_Request : constant := MSP_Write_Plans.Max_Request;

   procedure Process
     (C : in out Configuration; Command : Interfaces.Unsigned_16; Request : Byte_Array;
      Elements : OSD_Element_List.List; R : out Result; E : out Effects)
     with Pre  => Handles (Command) and then Request'Length <= Max_Request,
          Post => (if R = Error then C = C'Old and then E = No_Effects
                   else E.Settings_Change = (Command = Set_OSD_Config_Command));

end Adaflight.MSP_OSD_In;
