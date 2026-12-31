--  The MSP out messages that answer with text, a table row or a profile:
--  the craft name, a text by its type, a video transmitter band or power
--  level from the frequency table, the LED strip's brightness and rainbow,
--  and a battery profile. A request carries the text type, the band, the
--  level or the profile; an invalid one is an error with nothing written.
--  Replies read stored settings where they are. The caller gives the build's
--  strings and options in a snapshot.
with Interfaces;
with Adaflight.Bytes; use Adaflight.Bytes;
with Adaflight.Config_Groups;
with Adaflight.Stream_Buffers;

package Adaflight.MSP_Text_Out with SPARK_Mode is
   use type Interfaces.Unsigned_16;
   subtype Configuration is Adaflight.Config_Groups.Configuration;

   subtype Unsigned_8 is Interfaces.Unsigned_8;
   subtype Unsigned_16 is Interfaces.Unsigned_16;
   subtype Stream is Adaflight.Stream_Buffers.Stream;

   Name_Command             : constant := 10;
   VTX_Table_Band_Command   : constant := 137;
   VTX_Table_Power_Command  : constant := 138;
   Get_Text_Command         : constant := 16#3006#;
   LED_Strip_Values_Command : constant := 16#3008#;
   Battery_Profile_Command  : constant := 16#300E#;

   Pilot_Name_Text         : constant := 1;
   Craft_Name_Text         : constant := 2;
   PID_Profile_Name_Text   : constant := 3;
   Rate_Profile_Name_Text  : constant := 4;
   Build_Key_Text          : constant := 5;
   Release_Name_Text       : constant := 6;
   Battery_Profile_Name_Text : constant := 11;

   Max_Text           : constant := 64;
   Band_Count         : constant := 8;
   Channel_Count      : constant := 8;
   Power_Count        : constant := 8;
   Band_Name_Length   : constant := 8;
   Power_Label_Length : constant := 3;
   Profile_Count      : constant := 3;
   Max_Reply_Length   : constant := 2 + Max_Text;

   subtype Text_Length is Natural range 0 .. Max_Text;
   type Text is record
      Length : Text_Length := 0;
      Data   : String (1 .. Max_Text) := (others => ' ');
   end record;

   --  A text the build may leave out.
   type Optional_Text is record
      Present : Boolean := False;
      Value   : Text;
   end record;

   --  The build's key and release name, and the LED strip and VTX table built in.
   type Snapshot is record
      Build_Key    : Optional_Text;
      Release_Name : Optional_Text;
      LED_Strip    : Boolean := True;
      Table        : Boolean := True;
   end record;

   --  The profiles the configuration selects are among its profiles.
   function Profiles_Valid (C : Configuration) return Boolean is
     (Natural (C.System_Config.Pid_Profile_Index) < C.Pid_Profiles'Length
      and then Natural (C.System_Config.Active_Rate_Profile) < C.Control_Rate_Profiles'Length
      and then Natural (C.System_Config.Active_Battery_Profile) < C.Battery_Profiles'Length);

   --  Whether the build answers the command here: the table rows need the
   --  table and the strip values the strip.
   function Handles (Command : Unsigned_16; Table_Built, LED_Strip : Boolean) return Boolean is
     (Command in Name_Command | Get_Text_Command | Battery_Profile_Command
      or else (Command in VTX_Table_Band_Command | VTX_Table_Power_Command and then Table_Built)
      or else (Command = LED_Strip_Values_Command and then LED_Strip));

   function Handles (Command : Unsigned_16; V : Snapshot) return Boolean is
     (Handles (Command, V.Table, V.LED_Strip));

   --  The reply to one of these out messages with its request's payload. Ok
   --  is false for an invalid request, which writes nothing; a command not
   --  handled writes nothing either.
   procedure Reply
     (B : in out Byte_Array; S : in out Stream; Command : Unsigned_16; Request : Byte_Array; C : Configuration;
      V : Snapshot; Ok : out Boolean)
     with Pre  => Profiles_Valid (C) and then Adaflight.Stream_Buffers.Fits (S, B)
                  and then Adaflight.Stream_Buffers.Remaining (S) >= Max_Reply_Length,
          Post => Adaflight.Stream_Buffers.Fits (S, B) and then S.Last = S.Last'Old
                  and then S.Next - S.Next'Old in 0 .. Max_Reply_Length
                  and then (if not Ok or else not Handles (Command, V) then S.Next = S.Next'Old);

   --  The craft name's reply alone: its stored characters.
   procedure Name_Reply (B : in out Byte_Array; S : in out Stream; C : Configuration)
     with Pre  => Adaflight.Stream_Buffers.Fits (S, B)
                  and then Adaflight.Stream_Buffers.Remaining (S) >= Max_Reply_Length,
          Post => Adaflight.Stream_Buffers.Fits (S, B) and then S.Last = S.Last'Old
                  and then S.Next - S.Next'Old in 0 .. Max_Reply_Length;

end Adaflight.MSP_Text_Out;
