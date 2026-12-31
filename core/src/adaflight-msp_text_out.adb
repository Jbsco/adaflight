package body Adaflight.MSP_Text_Out with SPARK_Mode is
   use Adaflight.Config_Groups;
   use Adaflight.Stream_Buffers;
   use type Interfaces.Unsigned_8;

   --  The characters of a stored name end before its first zero byte.
   function Name_Length (Name : Adaflight.Config_Groups.Bytes) return Text_Length
     with Pre  => Name'First = 0 and then Name'Last < Max_Text,
          Post => Name_Length'Result <= Name'Length
   is
   begin
      for K in Name'Range loop
         if Name (K) = 0 then
            return K;
         end if;
      end loop;
      return Name'Length;
   end Name_Length;

   procedure Write_Bytes
     (B : in out Byte_Array; S : in out Stream; Data : Adaflight.Config_Groups.Bytes; Length : Text_Length)
     with Pre  => Data'First = 0 and then Data'Last < Max_Text and then Length <= Data'Length
                  and then Fits (S, B) and then Remaining (S) >= Length,
          Post => S.Next = S.Next'Old + Length and then S.Last = S.Last'Old
   is
      Start : constant Position := S.Next with Ghost;
   begin
      for K in 0 .. Length - 1 loop
         pragma Loop_Invariant (S.Next = Start + K and then S.Last = S.Last'Loop_Entry);
         Write_U8 (B, S, Data (K));
      end loop;
   end Write_Bytes;

   --  A text reply: type, character count, characters.
   procedure Named_Text
     (B : in out Byte_Array; S : in out Stream; Kind : Unsigned_8; Name : Adaflight.Config_Groups.Bytes)
     with Pre  => Name'First = 0 and then Name'Last < Max_Text
                  and then Fits (S, B) and then Remaining (S) >= Max_Reply_Length,
          Post => S.Next - S.Next'Old in 0 .. Max_Reply_Length and then S.Last = S.Last'Old
   is
      Length : constant Text_Length := Name_Length (Name);
   begin
      Write_U8 (B, S, Kind);
      Write_U8 (B, S, Unsigned_8 (Length));
      Write_Bytes (B, S, Name, Length);
   end Named_Text;

   procedure Built_Text
     (B : in out Byte_Array; S : in out Stream; Kind : Unsigned_8; T : Optional_Text; Ok : out Boolean)
     with Pre  => Fits (S, B) and then Remaining (S) >= Max_Reply_Length,
          Post => S.Next - S.Next'Old in 0 .. Max_Reply_Length and then S.Last = S.Last'Old
                  and then (if not Ok then S.Next = S.Next'Old)
   is
   begin
      Ok := T.Present;
      if Ok then
         Write_U8 (B, S, Kind);
         Write_Prefixed_String (B, S, T.Value.Data (1 .. T.Value.Length));
      end if;
   end Built_Text;

   --  The request's first byte, or the default without one.
   function First_Byte (Request : Byte_Array; Default : Unsigned_8) return Unsigned_8 is
     (if Request'Length > 0 then Request (Request'First) else Default);

   procedure Band_Row (B : in out Byte_Array; S : in out Stream; Band : Positive; T : Vtx_Table_Config_Record)
     with Pre  => Band <= Band_Count and then Fits (S, B) and then Remaining (S) >= Max_Reply_Length,
          Post => S.Next = S.Next'Old + 5 + Band_Name_Length
                           + 2 * Natural'Min (Natural (T.Channels), Channel_Count)
                  and then S.Last = S.Last'Old
   is
      Channels : constant Natural := Natural'Min (Natural (T.Channels), Channel_Count);
      Start    : constant Position := S.Next with Ghost;
   begin
      Write_U8 (B, S, Unsigned_8 (Band));
      Write_U8 (B, S, Band_Name_Length);
      Write_Bytes (B, S, T.Band_Names (Band - 1), Band_Name_Length);
      Write_U8 (B, S, T.Band_Letters (Band - 1));
      Write_U8 (B, S, (if T.Is_Factory_Band (Band - 1) then 1 else 0));
      Write_U8 (B, S, Unsigned_8 (Channels));
      for I in 0 .. Channels - 1 loop
         pragma Loop_Invariant
           (S.Next = Start + 5 + Band_Name_Length + 2 * I and then S.Last = S.Last'Loop_Entry);
         Write_U16 (B, S, T.Frequency (Band - 1) (I));
      end loop;
   end Band_Row;

   ----------------
   -- Name_Reply --
   ----------------

   procedure Name_Reply (B : in out Byte_Array; S : in out Stream; C : Configuration) is
   begin
      Write_Bytes (B, S, C.Pilot_Config.Craft_Name, Name_Length (C.Pilot_Config.Craft_Name));
   end Name_Reply;

   -----------
   -- Reply --
   -----------

   procedure Reply
     (B : in out Byte_Array; S : in out Stream; Command : Unsigned_16; Request : Byte_Array; C : Configuration;
      V : Snapshot; Ok : out Boolean)
   is
   begin
      Ok := True;
      if not Handles (Command, V) then
         return;
      end if;
      case Command is
         when Name_Command =>
            Name_Reply (B, S, C);
         when Get_Text_Command =>
            declare
               Kind : constant Unsigned_8 := First_Byte (Request, 0);
            begin
               case Kind is
                  when Pilot_Name_Text =>
                     Named_Text (B, S, Kind, C.Pilot_Config.Pilot_Name);
                  when Craft_Name_Text =>
                     Named_Text (B, S, Kind, C.Pilot_Config.Craft_Name);
                  when PID_Profile_Name_Text =>
                     Named_Text (B, S, Kind, C.Pid_Profiles (Natural (C.System_Config.Pid_Profile_Index)).Profile_Name);
                  when Rate_Profile_Name_Text =>
                     Named_Text
                       (B, S, Kind,
                        C.Control_Rate_Profiles (Natural (C.System_Config.Active_Rate_Profile)).Profile_Name);
                  when Build_Key_Text =>
                     Built_Text (B, S, Kind, V.Build_Key, Ok);
                  when Release_Name_Text =>
                     Built_Text (B, S, Kind, V.Release_Name, Ok);
                  when Battery_Profile_Name_Text =>
                     Named_Text
                       (B, S, Kind,
                        C.Battery_Profiles (Natural (C.System_Config.Active_Battery_Profile)).Profile_Name);
                  when others =>
                     Ok := False;
               end case;
            end;
         when VTX_Table_Band_Command =>
            declare
               Band : constant Unsigned_8 := First_Byte (Request, 0);
            begin
               if Band in 1 .. Band_Count then
                  Band_Row (B, S, Positive (Band), C.Vtx_Table_Config);
               else
                  Ok := False;
               end if;
            end;
         when VTX_Table_Power_Command =>
            declare
               Level : constant Unsigned_8 := First_Byte (Request, 0);
            begin
               if Level in 1 .. Power_Count then
                  Write_U8 (B, S, Level);
                  Write_U16 (B, S, C.Vtx_Table_Config.Power_Values (Natural (Level) - 1));
                  Write_U8 (B, S, Power_Label_Length);
                  Write_Bytes (B, S, C.Vtx_Table_Config.Power_Labels (Natural (Level) - 1), Power_Label_Length);
               else
                  Ok := False;
               end if;
            end;
         when LED_Strip_Values_Command =>
            Write_U8 (B, S, C.Led_Strip_Config.Ledstrip_Brightness);
            Write_U16 (B, S, C.Led_Strip_Config.Ledstrip_Rainbow_Delta);
            Write_U16 (B, S, C.Led_Strip_Config.Ledstrip_Rainbow_Freq);
         when Battery_Profile_Command =>
            declare
               Index : constant Unsigned_8 := First_Byte (Request, C.System_Config.Active_Battery_Profile);
            begin
               if Index < Profile_Count then
                  declare
                     P : Battery_Profile_Record renames C.Battery_Profiles (Natural (Index));
                  begin
                     Write_U8 (B, S, Index);
                     Write_U16 (B, S, P.Vbatmincellvoltage);
                     Write_U16 (B, S, P.Vbatmaxcellvoltage);
                     Write_U16 (B, S, P.Vbatwarningcellvoltage);
                     Write_U16 (B, S, P.Vbatfullcellvoltage);
                     Write_U16 (B, S, P.Battery_Capacity);
                     Write_U8 (B, S, P.Force_Battery_Cell_Count);
                     Write_U8 (B, S, P.Consumption_Warning_Percentage);
                  end;
               else
                  Ok := False;
               end if;
            end;
         when others =>
            null;
      end case;
   end Reply;

end Adaflight.MSP_Text_Out;
