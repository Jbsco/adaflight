--  The MSP out messages of the OSD: the configuration with the display
--  device, alarms, element positions, statistics, timers, warnings,
--  profiles, stick overlay and camera frame, and the warnings line with its
--  severity and blink. A configuration reply to the MSP display port's own
--  serial port keeps the layout of the first 80 elements without the RSSI
--  dBm alarm. The reply reads the stored settings where they are. The caller
--  gathers the display device's type and readiness and the rendered warnings
--  line into a snapshot.
with Interfaces;
with Adaflight.Bytes; use Adaflight.Bytes;
with Adaflight.Config_Groups;
with Adaflight.Stream_Buffers;
with Adaflight.OSD_Element_List;
with Adaflight.OSD_Elements;
with Adaflight.OSD_Stats;
with Adaflight.OSD_Task;
with Adaflight.OSD_Warnings;

package Adaflight.MSP_OSD_Out with SPARK_Mode is
   use type Interfaces.Unsigned_16;

   subtype Unsigned_8 is Interfaces.Unsigned_8;
   subtype Unsigned_16 is Interfaces.Unsigned_16;
   subtype Integer_16 is Interfaces.Integer_16;
   subtype Stream is Adaflight.Stream_Buffers.Stream;

   OSD_Config_Command   : constant := 84;
   OSD_Warnings_Command : constant := 16#3005#;

   Item_Count        : constant := Adaflight.OSD_Elements.Item_Count;
   Legacy_Item_Count : constant := 80;
   Stat_Count        : constant := Adaflight.OSD_Stats.Stat'Pos (Adaflight.OSD_Stats.Stat'Last) + 1;
   Warning_Count     : constant :=
     Adaflight.OSD_Warnings.Warning_Kind'Pos (Adaflight.OSD_Warnings.Warning_Kind'Last) + 1;
   Timer_Count       : constant := 2;
   Max_Reply_Length  : constant := 32 + 2 * Item_Count + Stat_Count;

   --  What the board reports to these replies: the OSD options built in, the
   --  request's port, the display device and its readiness, and the warning
   --  line shown.
   type Snapshot is record
      OSD                 : Boolean := True;
      --  The build's options: the analog video system setting, the OSD
      --  profiles, the stick overlay, the MSP display port's font and the
      --  frame buffer OSD.
      Video_System_Option : Boolean := True;
      Profiles            : Boolean := True;
      Stick_Overlay       : Boolean := True;
      Display_Port_Font   : Boolean := True;
      Frame_Buffer_OSD    : Boolean := True;
      --  The request came from the MSP display port's serial port.
      VTX_Port            : Boolean := False;
      Device              : Adaflight.OSD_Task.Device_Kind := Adaflight.OSD_Task.None;
      Device_Ready        : Boolean := False;
      Warning_Line        : Adaflight.OSD_Warnings.Text;
      Warning_Blinking    : Boolean := False;
      Warning_Severity    : Adaflight.OSD_Warnings.Severity := Adaflight.OSD_Warnings.Normal;
      --  The elements the build lists.
      Elements            : Adaflight.OSD_Element_List.List;
   end record;

   --  Both messages need the OSD built.
   function Handles (Command : Unsigned_16; V : Snapshot) return Boolean is
     (Command in OSD_Config_Command | OSD_Warnings_Command and then V.OSD);

   --  The reply to one of these out messages; a command not handled writes
   --  nothing. O, Places and Video_System are stored settings.
   procedure Reply
     (B      : in out Byte_Array; S : in out Stream; Command : Unsigned_16; V : Snapshot;
      O      : Adaflight.Config_Groups.Osd_Config_Record;
      Places : Adaflight.Config_Groups.Osd_Element_Config_Record; Video_System : Unsigned_8)
     with Pre  => Adaflight.Stream_Buffers.Fits (S, B)
                  and then Adaflight.Stream_Buffers.Remaining (S) >= Max_Reply_Length,
          Post => Adaflight.Stream_Buffers.Fits (S, B) and then S.Last = S.Last'Old
                  and then S.Next - S.Next'Old in 0 .. Max_Reply_Length
                  and then (if not Handles (Command, V) then S.Next = S.Next'Old);

end Adaflight.MSP_OSD_Out;
