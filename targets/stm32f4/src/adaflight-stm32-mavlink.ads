--  The MAVLink telemetry on a UART: the stream messages of the core's MAVLink
--  telemetry unit and the ground station's messages through the core's
--  command unit, on the telemetry port of the first provider with the
--  MAVLink protocol, at the provider's rate or 57600 baud.
with Interfaces;
with Adaflight.Arming;
with Adaflight.Config_Groups;
with Adaflight.MAVLink;
with Adaflight.MAVLink_Commands;
with Adaflight.MAVLink_Frames;
with Adaflight.MAVLink_Telemetry;
with Adaflight.STM32.USART;
package Adaflight.STM32.MAVLink is
   --  The provider's port and its sharing, with the telemetry feature on, the
   --  stream settings, and the board's identity for the autopilot version.
   procedure Init
     (Config : Adaflight.Config_Groups.Configuration; Runtime_Features : Interfaces.Unsigned_32;
      UID    : Adaflight.MAVLink_Commands.UID_Words);
   --  The port opened or released as its sharing state asks now; the stream
   --  intervals start again from the settings when it opens.
   procedure Check_State (Armed, Box_Present, Box_Active : Boolean; Now_Ms : Interfaces.Unsigned_32);
   function Holds (N : Adaflight.STM32.USART.Number) return Boolean;
   --  Whether the telemetry runs on a port now.
   function Running return Boolean;
   --  Starts a telemetry run: the port's received bytes join those waiting
   --  from earlier runs. Any is True when received bytes or messages in the
   --  receiver link's queue wait to be processed. A run without any needs
   --  neither Run nor a drain.
   procedure Take_Input (Any : out Boolean);
   --  The ground station's part of a run, after Take_Input: up to 64 waiting
   --  bytes of its messages answered or executed, and the requests they made.
   --  The stream pass follows with Send_Streams.
   procedure Run (Cmd : Adaflight.MAVLink_Commands.Inputs; R : out Adaflight.MAVLink_Commands.Requests);
   --  A run in parts, for a build with the mission protocol behind the
   --  command dispatch. The drain starts after Take_Input and goes in
   --  steps, each with its replies written; a step that ends at a
   --  message for the mission protocol hands it back, and the caller takes
   --  the next step after handling it. The drain's end gives the reboot it
   --  accepted, and the stream messages due follow.
   procedure Begin_Drain;
   procedure Drain_Step
     (Cmd   : Adaflight.MAVLink_Commands.Inputs;
      R     : out Adaflight.MAVLink_Commands.Requests;
      Other : out Boolean;
      Msg   : out Adaflight.MAVLink.Message);
   procedure End_Drain (R : out Adaflight.MAVLink_Commands.Requests);
   --  The step of a stream pass that ends a run, one message at most. A
   --  step that sends a stream message first calls Read_Inputs for that
   --  message's readings. Other steps read the disable reasons alone, and a
   --  watch with no pass due reads nothing and builds no output. Each call
   --  first moves unsent bytes into this port's ring, and a step waits while
   --  any are left.
   generic
      with procedure Read_Inputs
        (M : Adaflight.MAVLink_Telemetry.Output_Message; Inp : in out Adaflight.MAVLink_Telemetry.Inputs);
   procedure Send_Streams (Now_Us, Now_Ms : Interfaces.Unsigned_32; Disable_Flags : Adaflight.Arming.Disable_Set);
   --  What the next call does.
   function Next_Step return Adaflight.MAVLink_Telemetry.Step;
   --  The link's transmit sequence for the frames the mission protocol
   --  builds, and those frames written with the sequence after them.
   function Sequence return Interfaces.Unsigned_8;
   procedure Send (Data : Adaflight.MAVLink_Frames.Byte_Buffer; Sequence_After : Interfaces.Unsigned_8);
   --  Whether the telemetry started on its port since the last call.
   procedure Take_Started (Started : out Boolean);
   --  Waits until every written byte has left this port, for up to 300 ms
   --  after its ring last took one.
   procedure Finish_Transmit;
end Adaflight.STM32.MAVLink;
