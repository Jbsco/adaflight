with Adaflight.OSD_Format;

package body Adaflight.MSP_OSD_Out with SPARK_Mode is
   use Adaflight.Stream_Buffers;
   use type Interfaces.Unsigned_8;
   use type Interfaces.Unsigned_32;
   use type Interfaces.Integer_16;

   --  The OSD flags: the feature, then the device's hardware bit and, when
   --  it is ready, the detected bit.
   function Flags (V : Snapshot) return Unsigned_8 is
      Feature_Bit      : constant Unsigned_8 := 16#01#;
      Frame_Buffer_Bit : constant Unsigned_8 := 16#04#;
      FrSky_Bit        : constant Unsigned_8 := 16#08#;
      MAX7456_Bit      : constant Unsigned_8 := 16#10#;
      Detected_Bit     : constant Unsigned_8 := (if V.Device_Ready then 16#20# else 0);
      MSP_Bit          : constant Unsigned_8 := 16#40#;
      Font_Bit         : constant Unsigned_8 := (if V.Display_Port_Font then 16#80# else 0);
   begin
      case V.Device is
         when Adaflight.OSD_Task.MAX7456 =>
            return Feature_Bit or MAX7456_Bit or Detected_Bit;
         when Adaflight.OSD_Task.FrSky_OSD =>
            return Feature_Bit or FrSky_Bit or Detected_Bit;
         when Adaflight.OSD_Task.MSP =>
            return Feature_Bit or MSP_Bit or Font_Bit or Detected_Bit;
         when Adaflight.OSD_Task.Framebuffer =>
            return (if V.Frame_Buffer_OSD then Feature_Bit or Frame_Buffer_Bit or Detected_Bit else Feature_Bit);
         when Adaflight.OSD_Task.None | Adaflight.OSD_Task.Auto =>
            return Feature_Bit;
      end case;
   end Flags;

   --  The enabled warnings, without bits past the last one.
   function Warning_Bits (Enabled : Interfaces.Unsigned_32) return Interfaces.Unsigned_32 is
     (Enabled and Interfaces.Shift_Left (1, Warning_Count) - 1);

   --  A stored unit system out of range is sent as metric.
   function Units_Code (Units : Unsigned_8) return Unsigned_8 is
     (if Units <= Adaflight.OSD_Format.Unit_System'Pos (Adaflight.OSD_Format.Unit_System'Last)
      then Units else Adaflight.OSD_Format.Unit_System'Pos (Adaflight.OSD_Format.Metric));

   --  A stored profile out of range is sent as the first.
   function Profile_Code (Index : Unsigned_8) return Unsigned_8 is
     (if Index in 1 .. Adaflight.OSD_Elements.Profile_Count then Index else 1);

   function Wrapped (V : Integer_16) return Unsigned_16 is
     (if V < 0 then Unsigned_16 (Integer (V) + 65_536) else Unsigned_16 (V));

   procedure Config
     (B      : in out Byte_Array; S : in out Stream; V : Snapshot;
      O      : Adaflight.Config_Groups.Osd_Config_Record;
      Places : Adaflight.Config_Groups.Osd_Element_Config_Record; Video_System : Unsigned_8)
     with Pre  => Fits (S, B) and then Remaining (S) >= Max_Reply_Length,
          Post => S.Next - S.Next'Old in 0 .. Max_Reply_Length and then S.Last = S.Last'Old
   is
      Count : constant Natural :=
        (if V.VTX_Port then Legacy_Item_Count else Adaflight.OSD_Element_List.Count (V.Elements));
      Start : constant Position := S.Next with Ghost;
      Bits  : constant Interfaces.Unsigned_32 := Warning_Bits (O.Enabled_Warnings);
   begin
      Write_U8 (B, S, Flags (V));
      Write_U8 (B, S, (if V.Video_System_Option then Video_System else 3));
      Write_U8 (B, S, Units_Code (O.Units));
      Write_U8 (B, S, O.Rssi_Alarm);
      Write_U16 (B, S, O.Cap_Alarm);
      Write_U8 (B, S, 0);
      Write_U8 (B, S, Unsigned_8 (Count));
      Write_U16 (B, S, O.Alt_Alarm);
      for I in 0 .. Count - 1 loop
         pragma Loop_Invariant (S.Next = Start + 10 + 2 * I and then S.Last = S.Last'Loop_Entry);
         Write_U16
           (B, S,
            Places.Item_Pos
              (Adaflight.OSD_Elements.Item'Pos (Adaflight.OSD_Element_List.Element (V.Elements, I))));
      end loop;
      Write_U8 (B, S, Stat_Count);
      for St in 0 .. Stat_Count - 1 loop
         pragma Loop_Invariant
           (S.Next = Start + 11 + 2 * Count + St and then S.Last = S.Last'Loop_Entry);
         Write_U8 (B, S, Unsigned_8 (Interfaces.Shift_Right (O.Enabled_Stats, St) and 1));
      end loop;
      Write_U8 (B, S, Timer_Count);
      Write_U16 (B, S, O.Timers (0));
      Write_U16 (B, S, O.Timers (1));
      Write_U16 (B, S, Unsigned_16 (Bits and 16#FFFF#));
      Write_U8 (B, S, Warning_Count);
      Write_U32 (B, S, Bits);
      if V.Profiles then
         Write_U8 (B, S, Adaflight.OSD_Elements.Profile_Count);
         Write_U8 (B, S, Profile_Code (O.Osd_Profile_Index));
      else
         Write_U8 (B, S, 1);
         Write_U8 (B, S, 1);
      end if;
      Write_U8 (B, S, (if V.Stick_Overlay then O.Overlay_Radio_Mode else 0));
      Write_U8 (B, S, O.Camera_Frame_Width);
      Write_U8 (B, S, O.Camera_Frame_Height);
      Write_U16 (B, S, O.Link_Quality_Alarm);
      if not V.VTX_Port then
         Write_U16 (B, S, Wrapped (O.Rssi_Dbm_Alarm));
      end if;
   end Config;

   -----------
   -- Reply --
   -----------

   procedure Reply
     (B      : in out Byte_Array; S : in out Stream; Command : Unsigned_16; V : Snapshot;
      O      : Adaflight.Config_Groups.Osd_Config_Record;
      Places : Adaflight.Config_Groups.Osd_Element_Config_Record; Video_System : Unsigned_8) is
   begin
      if not Handles (Command, V) then
         return;
      end if;
      case Command is
         when OSD_Config_Command =>
            Config (B, S, V, O, Places, Video_System);
         when OSD_Warnings_Command =>
            Write_U8
              (B, S,
               Adaflight.OSD_Warnings.Severity'Pos (V.Warning_Severity)
               + (if V.Warning_Blinking then 16#80# else 0));
            Write_Prefixed_String (B, S, V.Warning_Line.Data (1 .. V.Warning_Line.Length));
         when others =>
            null;
      end case;
   end Reply;

end Adaflight.MSP_OSD_Out;
