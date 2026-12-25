--  The MSP message of the command line's settings by name. A request reads
--  as text up to its first zero byte. Without an equals sign the text names a
--  setting, without regard to case, and the reply is the setting's name,
--  " = " and its value as the command line prints it; no such setting, or a
--  value the command line cannot name, is an error. With an equals sign the
--  name before it takes the value after it, spaces cut around both, parsed
--  strictly: a number whole and within the setting's range, a lookup value
--  one of the setting's names, an array with exactly its elements, each
--  within its type. A value that does not parse is an error that writes
--  nothing. One that does is written, and the reply is the setting's text,
--  empty where the new value has none. The setting information message
--  names a setting up to a zero byte, with a 16-bit offset after it, and the
--  reply is the length of the setting's description, then the description
--  from the offset: its parameter group, its type with its range, values or
--  lengths, and its value after a reset on the board.
with Interfaces;
with Adaflight.Board_Info;
with Adaflight.Bytes; use Adaflight.Bytes;
with Adaflight.CLI_Text;
with Adaflight.Config_Groups; use Adaflight.Config_Groups;
with Adaflight.MSP_Write_Plans;
with Adaflight.Serial_Feature_Map;
with Adaflight.Stream_Buffers;

package Adaflight.MSP_CLI_Setting with SPARK_Mode is
   use type Interfaces.Unsigned_16;

   Setting_Command : constant := 16#3010#;
   Info_Command    : constant := 16#3011#;

   function Handles (Command : Interfaces.Unsigned_16) return Boolean is (Command = Setting_Command);

   function Handles_Info (Command : Interfaces.Unsigned_16) return Boolean is (Command = Info_Command);

   type Result is (Ack, Error);

   Max_Request : constant := MSP_Write_Plans.Max_Request;

   --  The reply's text; the longest setting's name, " = " and value fit.
   Max_Reply : constant := 256;
   subtype Reply_Length is Natural range 0 .. Max_Reply;

   type Reply_Text is record
      Length : Reply_Length := 0;
      Text   : String (1 .. Max_Reply) := (others => ' ');
   end record;

   subtype Port_List is CLI_Text.Port_List;

   --  The profiles the configuration selects are among its profiles.
   function Valid_Profiles (C : Configuration) return Boolean is
     (Natural (C.System_Config.Pid_Profile_Index) < Pid_Profile_Record_List_4'Length
      and then Natural (C.System_Config.Active_Rate_Profile) < Control_Rate_Config_Record_List_4'Length
      and then Natural (C.System_Config.Active_Battery_Profile) < Battery_Profile_Record_List_3'Length);

   procedure Process (C : in out Configuration; Request : Byte_Array; Ports : Port_List; Wing : Boolean;
                      Gyros : Positive; R : out Result; Reply : out Reply_Text)
     with Pre  => Request'Length <= Max_Request and then Ports'Length <= Serial_Feature_Map.Max_Ports
                  and then Valid_Profiles (C),
          Post => (if R = Error then Reply.Length = 0);

   --  Whether a request writes a setting: an equals sign comes before its
   --  first zero byte.
   function Writes (Request : Byte_Array) return Boolean
     with Global => null;

   --  The information reply, written at the answer's position: the
   --  description's length, then its bytes from the offset, as many as fit
   --  with the length in this bound and in the answer. The longest
   --  description, the debug mode's, fits.
   Max_Info : constant := 2048;

   --  An empty request or one of more than 128 bytes is an error without a
   --  reply, and one naming no setting an error whose reply is a zero length.
   procedure Setting_Info
     (C : Configuration; Board : Board_Info.State; Request : Byte_Array; Ports : Port_List; Wing : Boolean;
      Gyros : Positive; R : out Result; B : in out Byte_Array; Answer : in out Stream_Buffers.Stream)
     with Pre  => Request'Length <= Max_Request and then Ports'Length <= Serial_Feature_Map.Max_Ports
                  and then Valid_Profiles (C) and then Stream_Buffers.Fits (Answer, B)
                  and then Stream_Buffers.Remaining (Answer) >= 2,
          Post => Stream_Buffers.Fits (Answer, B) and then Answer.Last = Answer.Last'Old
                  and then Answer.Next - Answer.Next'Old in 0 .. Max_Info
                  and then (if R = Error then Answer.Next - Answer.Next'Old in 0 | 2);

end Adaflight.MSP_CLI_Setting;
