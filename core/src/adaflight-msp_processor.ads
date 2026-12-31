--  The MSP command processor: one command frame routed through the stages
--  of the reference's dispatch to the unit that answers it, in the
--  reference's order: the common out replies, the state and configuration
--  replies, the out replies that take an argument (the box names and ids,
--  the restart, several replies in one, the VTX table rows, the simplified
--  tuning, the configuration reset, the texts, the battery profile, the LED
--  strip values, the command line setting and its information), the
--  passthrough request, then the common in messages (the transponder, the
--  battery and its meters, the OSD and its canvas, a font character) and the
--  in messages. A command no unit answers is an error with an empty reply.
--  The out replies read the configuration through its views, with the
--  running part of each view taken from the caller. The flash read reply
--  waits for the flash layer (F269), the command line over MSP is not in the
--  reference's default build, and the simplified tuning write, which acts on
--  the running profile and gyro settings, answers an error until the stored
--  form lands. The reply's bytes go to the caller's stream, cut to its room.
--  The effects of every unit come back together with the runtime work the
--  reference does between the units: a PID profile change asks for the motor
--  output endpoints and the mixer profile again, a rate profile change for
--  the stick processing, the wing's tuning for the PID settings, an OSD
--  write for the elements, and a VTX configuration write or a VTX reply
--  marks the MSP transmitter ready. A passthrough request comes back as an
--  effect with its mode and argument; its reply counts the motors for the
--  ESC passthroughs and answers no port for the serial one.
with Interfaces;
with Adaflight.Blackbox;
with Adaflight.Board_Info;
with Adaflight.Bytes; use Adaflight.Bytes;
with Adaflight.Config_Fix;
with Adaflight.Config_Groups; use Adaflight.Config_Groups;
with Adaflight.Modes;
with Adaflight.MSP_Board_In;
with Adaflight.MSP_Common_Out;
with Adaflight.MSP_Control_In;
with Adaflight.MSP_Font_In;
with Adaflight.MSP_LED_In;
with Adaflight.MSP_Motor_In;
with Adaflight.MSP_OSD_In;
with Adaflight.MSP_OSD_Out;
with Adaflight.MSP_Out;
with Adaflight.MSP_Peripheral_In;
with Adaflight.MSP_Profile_In;
with Adaflight.MSP_Receiver_In;
with Adaflight.MSP_Runtime_In;
with Adaflight.MSP_Serial_Out;
with Adaflight.MSP_Servo_In;
with Adaflight.MSP_Text_In;
with Adaflight.MSP_Text_Out;
with Adaflight.MSP_Tuning_In;
with Adaflight.MSP_Tuning_Out;
with Adaflight.MSP_Views;
with Adaflight.MSP_VTX_In;
with Adaflight.MSP_VTX_Status_Out;
with Adaflight.MSP_Write_Plans;
with Adaflight.Receiver;
with Adaflight.RX_Bind;
with Adaflight.Serial_Feature_Map;
with Adaflight.Stream_Buffers;
with Adaflight.VTX_Table;

package Adaflight.MSP_Processor with SPARK_Mode is

   subtype Stream is Adaflight.Stream_Buffers.Stream;
   subtype Port_List is Serial_Feature_Map.Port_List;
   subtype Unsigned_8 is Interfaces.Unsigned_8;

   type Result is (Ack, Error);

   Max_Request : constant := MSP_Write_Plans.Max_Request;

   --  The room a reply needs at most, apart from the setting information,
   --  which is cut to the room left.
   Max_Reply_Length : constant := 512;

   Box_Names_Command       : constant := 116;
   Box_Ids_Command         : constant := 119;
   Multiple_Command        : constant := 230;
   Set_Passthrough_Command : constant := 245;
   Dataflash_Read_Command  : constant := 71;

   --  The passthrough modes: a serial port by identifier, the ESC 4-way
   --  interface, and an ESC's serial link by protocol.
   Passthrough_Serial_Id : constant := 16#FD#;
   Passthrough_ESC_4Way  : constant := 16#FF#;
   Passthrough_ESC_First : constant := 0;
   Passthrough_ESC_KISS  : constant := 2;
   Passthrough_ESC_Last  : constant := 4;
   All_Motors            : constant := 255;

   --  What the out replies read beside the configuration: the common
   --  replies' identity, board and meter readings (the stored part is
   --  filled here), the state replies' snapshot, the VTX device status,
   --  the active boxes, and the running part of each configuration view.
   type Views is record
      Common         : MSP_Common_Out.Snapshot;
      State          : MSP_Out.Snapshot;
      VTX_Status     : MSP_VTX_Status_Out.Snapshot;
      Active         : Modes.Mask := (others => False);
      Build          : MSP_Tuning_Out.Build_Options;
      Detected_Flags : Unsigned_8 := 0;
      --  The gyros the board runs, of which the first gives the alignment
      --  the sensor alignment reply reports.
      Enabled_Gyros  : Unsigned_8 := 0;
      Receiver       : MSP_Views.Receiver_Options;
      Hardware       : MSP_Views.Hardware_Runtime;
      Peripheral     : MSP_Views.Peripheral_Runtime;
      Serial_Ports   : MSP_Serial_Out.Port_Entries;
      Serial_Count   : Natural range 0 .. MSP_Serial_Out.Max_Ports := 0;
      Text           : MSP_Views.Text_Runtime;
      OSD            : MSP_Views.OSD_Runtime;
   end record;

   --  What the board reports to the messages: the control state (armed, the
   --  SPI receiver running, the request's link and whether it is the
   --  telemetry link, the mass storage readiness), the gyro's sample rate,
   --  the flight log and the PID loop time, the motors and their output
   --  device with the 3D feature, the OSD display port and whether it took
   --  the font character, the video transmitter and its running table, the
   --  receiver's provider with its serial protocol, the out views, the
   --  motor outputs with a pin, and whether the serial port a passthrough
   --  request names is open.
   type Context is record
      Control             : MSP_Control_In.Board;
      Gyro_Sample_Rate_Hz : Config_Fix.Gyro_Rate := 0;
      Log                 : Blackbox.Recorder;
      Loop_Time           : Blackbox.Loop_Time_Us := 125;
      Motors              : MSP_Motor_In.Motor_Count := 0;
      Motor_Device        : MSP_Motor_In.Device_Kind := MSP_Motor_In.No_Device;
      Three_D             : Boolean := False;
      OSD_Port            : Boolean := False;
      Font_Write_Taken    : Boolean := False;
      VTX_Device          : MSP_VTX_In.Device;
      VTX_Table           : Adaflight.VTX_Table.Table;
      Receiver_Source     : Receiver.Provider := Receiver.None;
      Serial_Protocol     : Natural := 0;
      Out_Views           : Views;
      --  A wing build, whose settings the setting messages take, and the
      --  board's gyro count, which some settings need above one.
      Wing                : Boolean := False;
      Gyros               : Positive := 1;
      --  Whether the processor limits bidirectional DShot, which the gyro's checks read.
      Limits_DShot_Telemetry : Boolean := True;
      Motor_Outputs       : MSP_Motor_In.Motor_Count := 0;
      Passthrough_Open    : Boolean := False;
   end record;

   --  What a passthrough request leaves to run after its reply: nothing, the
   --  bytes forwarded between the serial port it names and the request's
   --  port, the 4-way interface, or an ESC's serial link. A request while
   --  armed or from the telemetry link is answered 0 and leaves nothing.
   type Passthrough_Kind is (No_Passthrough, Serial_Forward, Four_Way, ESC_Serial);

   --  Handled says a unit answered. OSD_Settings is set after an accepted
   --  OSD, battery, hardware, text, profile or tuning message, and after a
   --  setting is written by its name. Save and Reboot gather the
   --  configuration write and the restart the board, control and OSD
   --  messages ask for. Passthrough has what a passthrough request leaves
   --  to run, with its mode and argument.
   type Effects is record
      Handled              : Boolean := False;
      Tuning               : MSP_Tuning_In.Effects;
      Receiver             : MSP_Receiver_In.Effects;
      Servo                : MSP_Servo_In.Effects;
      LED                  : MSP_LED_In.Effects;
      Text                 : MSP_Text_In.Effects;
      Peripheral           : MSP_Peripheral_In.Effects;
      Control              : MSP_Control_In.Effects;
      OSD                  : MSP_OSD_In.Effects;
      Profile              : MSP_Profile_In.Effects;
      VTX                  : MSP_VTX_In.Effects;
      Runtime              : MSP_Runtime_In.Effects;
      Board                : MSP_Board_In.Effects;
      Motor                : MSP_Motor_In.Effects;
      Font                 : MSP_Font_In.Effects;
      Bind                 : RX_Bind.Bind := RX_Bind.No_Bind;
      OSD_Settings         : Boolean := False;
      Save                 : Boolean := False;
      Reboot               : Boolean := False;
      Passthrough          : Passthrough_Kind := No_Passthrough;
      Passthrough_Mode     : Byte := 0;
      Passthrough_Argument : Byte := 0;
   end record;

   --  The profiles the configuration selects are among its profiles.
   function Profiles_Valid (C : Configuration) return Boolean is
     (Natural (C.System_Config.Pid_Profile_Index) < C.Pid_Profiles'Length
      and then Natural (C.System_Config.Active_Rate_Profile) < C.Control_Rate_Profiles'Length
      and then Natural (C.System_Config.Active_Battery_Profile) < C.Battery_Profiles'Length);

   --  Clears every effect.
   procedure Clear (E : out Effects) with No_Inline;

   --  A state command's reply alone. Process gives this reply and result for
   --  such a command, and no effect but Handled.
   procedure State_Reply
     (V : MSP_Out.Snapshot; Command : Interfaces.Unsigned_16; B : in out Byte_Array; S : in out Stream;
      R : out Result)
     with Pre  => MSP_Out.Handles (Command) and then Adaflight.Stream_Buffers.Fits (S, B)
                  and then Adaflight.Stream_Buffers.Remaining (S) >= MSP_Out.Max_Reply_Length,
          Post => Adaflight.Stream_Buffers.Fits (S, B) and then S.Last = S.Last'Old
                  and then S.Next - S.Next'Old in 0 .. MSP_Out.Max_Reply_Length
                  and then (R = Ack) = MSP_Out.Supported (Command, V)
                  and then (if R = Error then S.Next = S.Next'Old);

   --  An OSD configuration or warnings read's reply alone, from stored
   --  settings and OSD state. Process gives this reply and result for such a
   --  command, and no effect but Handled.
   procedure OSD_Reply
     (C : Configuration; V : MSP_Views.OSD_Runtime; Command : Interfaces.Unsigned_16; B : in out Byte_Array;
      S : in out Stream; R : out Result)
     with Pre  => Command in MSP_OSD_Out.OSD_Config_Command | MSP_OSD_Out.OSD_Warnings_Command
                  and then Adaflight.Stream_Buffers.Fits (S, B)
                  and then Adaflight.Stream_Buffers.Remaining (S) >= MSP_OSD_Out.Max_Reply_Length,
          Post => Adaflight.Stream_Buffers.Fits (S, B) and then S.Last = S.Last'Old
                  and then S.Next - S.Next'Old in 0 .. MSP_OSD_Out.Max_Reply_Length
                  and then (if R = Error then S.Next = S.Next'Old);

   --  A common read's reply alone, from stored settings and board values.
   --  Process gives this reply and result for such a command, and no effect
   --  but Handled. Common_View fills the settings fields of V.
   procedure Common_Reply
     (C : Configuration; V : in out MSP_Common_Out.Snapshot; Command : Interfaces.Unsigned_16;
      B : in out Byte_Array; S : in out Stream; R : out Result)
     with Pre  => MSP_Common_Out.Handles (Command) and then Profiles_Valid (C)
                  and then MSP_Common_Out.Consistent (V)
                  and then Adaflight.Stream_Buffers.Fits (S, B)
                  and then Adaflight.Stream_Buffers.Remaining (S) >= MSP_Common_Out.Max_Reply_Length,
          Post => Adaflight.Stream_Buffers.Fits (S, B) and then S.Last = S.Last'Old
                  and then S.Next - S.Next'Old in 0 .. MSP_Common_Out.Max_Reply_Length
                  and then (if R = Error then S.Next = S.Next'Old)
                  and then MSP_Common_Out.Consistent (V);

   --  A craft name read's reply alone, from the stored craft name. Process
   --  gives this reply for that command with an acknowledgement, and no
   --  effect but Handled.
   procedure Name_Reply (C : Configuration; B : in out Byte_Array; S : in out Stream)
     with Pre  => Profiles_Valid (C)
                  and then Adaflight.Stream_Buffers.Fits (S, B)
                  and then Adaflight.Stream_Buffers.Remaining (S) >= MSP_Text_Out.Max_Reply_Length,
          Post => Adaflight.Stream_Buffers.Fits (S, B) and then S.Last = S.Last'Old
                  and then S.Next - S.Next'Old in 0 .. MSP_Text_Out.Max_Reply_Length;

   --  A tuning command's reply alone, from stored settings, build options and
   --  gyros found at start. Process gives this reply for such a command with
   --  an acknowledgement, and no effect but Handled.
   procedure Tuning_Reply
     (C : Configuration; Build : MSP_Tuning_Out.Build_Options; Detected_Flags : Interfaces.Unsigned_8;
      Enabled_Gyros : Interfaces.Unsigned_8; Gyros : Positive; Command : Interfaces.Unsigned_16;
      B : in out Byte_Array; S : in out Stream)
     with Pre  => MSP_Tuning_Out.Handles (Command) and then Profiles_Valid (C)
                  and then Adaflight.Stream_Buffers.Fits (S, B)
                  and then Adaflight.Stream_Buffers.Remaining (S) >= MSP_Tuning_Out.Max_Reply_Length,
          Post => Adaflight.Stream_Buffers.Fits (S, B) and then S.Last = S.Last'Old
                  and then S.Next - S.Next'Old in 0 .. MSP_Tuning_Out.Max_Reply_Length;

   --  One command frame: its reply to the stream, its result and effects.
   procedure Process
     (Ctx     : Context;
      C       : in out Configuration;
      Board   : in out Board_Info.State;
      Links   : in out MSP_Control_In.Link_State;
      Command : Interfaces.Unsigned_16;
      Request : Byte_Array;
      Ports   : Port_List;
      B       : in out Byte_Array;
      S       : in out Stream;
      R       : out Result;
      E       : out Effects)
     with Pre  => Request'Length <= Max_Request and then Ports'Length <= Serial_Feature_Map.Max_Ports
                  and then Profiles_Valid (C) and then Adaflight.Stream_Buffers.Fits (S, B)
                  and then Adaflight.Stream_Buffers.Remaining (S) >= Max_Reply_Length
                  and then MSP_Common_Out.Consistent (Ctx.Out_Views.Common),
          Post => Adaflight.Stream_Buffers.Fits (S, B) and then S.Last = S.Last'Old and then S.Next >= S.Next'Old;

end Adaflight.MSP_Processor;
