with Adaflight.Bytes; use Adaflight.Bytes;
with Adaflight.Config_Fix;
with Adaflight.Config_Runtime;
with Adaflight.MAVLink_Debug;
with Adaflight.Serial_Feature_Map;
with Adaflight.STM32.Debug_Values;
with Adaflight.STM32.MAVLink_Link;
with Adaflight.STM32.Telemetry_Port;
with Adaflight.STM32.Time;
with Adaflight.Unsent_Bytes;
package body Adaflight.STM32.MAVLink is
   package Telemetry renames Adaflight.MAVLink_Telemetry;
   package Commands renames Adaflight.MAVLink_Commands;
   package Port_Of is new Adaflight.STM32.Telemetry_Port
     (Protocol => 5, Function_Bit => Adaflight.Serial_Feature_Map.Function_MAVLink, Default_Baud => 4);

   Pending_Size : constant := 512;

   Tlm         : Telemetry.State;
   Tlm_Set     : Telemetry.Settings;
   Station     : Commands.State;
   Station_Set : Commands.Settings;
   Pending     : Adaflight.MAVLink_Frames.Byte_Buffer (1 .. Pending_Size) := (others => 0);
   Waiting     : Natural range 0 .. Pending_Size := 0;
   Input       : Byte_Array (0 .. 255);
   --  Whether the telemetry rides on a MAVLink receiver's port, whether it
   --  started there, and the free transmitter buffer it waits for.
   On_RX_Port  : Boolean := False;
   Shared_On   : Boolean := False;
   --  A drain in steps: the budget left, the pending bytes it took, and
   --  whether the telemetry started since the caller last asked.
   Budget      : Natural := 0;
   Taken       : Natural range 0 .. Pending_Size := 0;
   Started_Now : Boolean := False;
   Min_Free    : Adaflight.MAVLink.Byte := 0;
   --  Bytes queued for this port. Put adds to them without waiting for
   --  transmit room, and each write and each stream check moves as many as
   --  fit into this port's ring.
   Unsent      : Adaflight.Unsent_Bytes.Store;
   pragma Compile_Time_Error
     (Telemetry.Max_Output > Adaflight.Unsent_Bytes.Size, "a stream step needs more room than the store has");
   --  Readings kept between steps. Each step updates those its message uses.
   Stream_Inputs : Telemetry.Inputs;
   MAVLink_Provider : constant Interfaces.Unsigned_8 := 16;

   procedure Init
     (Config : Adaflight.Config_Groups.Configuration; Runtime_Features : Interfaces.Unsigned_32;
      UID    : Commands.UID_Words)
   is
   begin
      Tlm := (others => <>);
      Station := (others => <>);
      Tlm_Set := Adaflight.Config_Runtime.MAVLink_Settings_Of (Config.Telemetry_Config);
      Station_Set.UID := UID;
      Waiting := 0;
      Shared_On := False;
      Budget := 0;
      Taken := 0;
      Started_Now := False;
      Min_Free := Adaflight.MAVLink.Byte (Config.Telemetry_Config.Mavlink_Min_Txbuff);
      declare
         package SFM renames Adaflight.Serial_Feature_Map;
         use type Interfaces.Unsigned_8;
         use type Interfaces.Unsigned_32;
         Assigned : constant SFM.Assignments := Adaflight.Config_Fix.Serial_Assignments (Config);
         Tlm_Port : constant SFM.Port_Id :=
           SFM.Provider_Port (Adaflight.Config_Fix.Serial_Options, Assigned, SFM.MAVLink);
      begin
         On_RX_Port :=
           (Runtime_Features and Adaflight.Config_Fix.Feature_Telemetry) /= 0
           and then Config.Rx_Config.Serialrx_Provider = MAVLink_Provider
           and then (Tlm_Port = SFM.No_Port
                     or else SFM.Telemetry_Shares_RX_Port (Adaflight.Config_Fix.Serial_Options, Assigned, Tlm_Port));
      end;
      Port_Of.Init (Config, Runtime_Features);
   end Init;

   procedure Check_State (Armed, Box_Present, Box_Active : Boolean; Now_Ms : Interfaces.Unsigned_32) is
      Was : constant Boolean := Port_Of.Enabled;
   begin
      if On_RX_Port then
         if not Shared_On and then Adaflight.STM32.MAVLink_Link.Open then
            Shared_On := True;
            Started_Now := True;
            Unsent.Count := 0;
            Tlm.Last_Flags := (others => False);
            Telemetry.Configure_Intervals (Tlm, Tlm_Set, Now_Ms);
         end if;
         return;
      end if;
      Port_Of.Check_State (Armed, Box_Present, Box_Active);
      if Port_Of.Enabled and then not Was then
         Started_Now := True;
         Tlm.Last_Flags := (others => False);
         Station.Port := (others => <>);
         Waiting := 0;
         Unsent.Count := 0;
         Telemetry.Configure_Intervals (Tlm, Tlm_Set, Now_Ms);
      end if;
   end Check_State;

   function Holds (N : Adaflight.STM32.USART.Number) return Boolean is (Port_Of.Holds (N));

   function Running return Boolean is (Shared_On or else Port_Of.Enabled);

   function Current_Line return Adaflight.STM32.USART.Number is
     (if Shared_On then Adaflight.STM32.MAVLink_Link.Line else Port_Of.Line);

   --  Moves the oldest unsent bytes into this port's ring, as many as fit.
   procedure Send_Unsent is
      Moved : Natural;
   begin
      if Unsent.Count > 0 then
         Adaflight.STM32.USART.Queue (Current_Line, Unsent.Data (0 .. Unsent.Count - 1), Moved);
         Adaflight.Unsent_Bytes.Drop (Unsent, Natural'Min (Moved, Unsent.Count));
      end if;
   end Send_Unsent;

   procedure Put (Data : Adaflight.MAVLink_Frames.Byte_Buffer) is
      Moved : Natural := 0;
   begin
      if Unsent.Count = 0 and then Data'Length > 0 then
         Adaflight.STM32.USART.Queue (Current_Line, Byte_Array (Data), Moved);
      end if;
      for B of Data (Data'First + Moved .. Data'Last) loop
         if Unsent.Count = Adaflight.Unsent_Bytes.Size then
            Send_Unsent;
            exit when Unsent.Count = Adaflight.Unsent_Bytes.Size;
         end if;
         Adaflight.Unsent_Bytes.Put (Unsent, B);
      end loop;
      Send_Unsent;
   end Put;

   function On_Link return Boolean is (Adaflight.STM32.MAVLink_Link.Present and then Shared_On);

   procedure Take_Input (Any : out Boolean) is
      Count : Natural;
   begin
      Any := False;
      if not Running then
         return;
      end if;
      if On_Link then
         Any := Adaflight.STM32.MAVLink_Link.Slot (1).Tail /= Adaflight.STM32.MAVLink_Link.Slot (1).Head;
      else
         Adaflight.STM32.USART.Take (Port_Of.Line, Input, Count);
         for I in 0 .. Count - 1 loop
            exit when Waiting = Pending_Size;
            Waiting := Waiting + 1;
            Pending (Waiting) := Input (I);
         end loop;
         Any := Waiting > 0;
      end if;
   end Take_Input;

   procedure Run (Cmd : Commands.Inputs; R : out Commands.Requests) is
      Consumed  : Natural;
      Replies   : Commands.Output;
   begin
      R := (others => <>);
      if not Running then
         return;
      end if;
      if On_Link then
         Commands.Process_Queue
           (Station, Tlm, Tlm_Set, Station_Set, Cmd, Adaflight.STM32.MAVLink_Link.Slot (1), Replies, R);
      else
         Commands.Process_Port
           (Station, Tlm, Tlm_Set, Station_Set, Cmd, Pending (1 .. Waiting), Consumed, Replies, R);
         Pending (1 .. Waiting - Consumed) := Pending (Consumed + 1 .. Waiting);
         Waiting := Waiting - Consumed;
      end if;
      Put (Replies.Data (1 .. Replies.Length));
   end Run;

   procedure Begin_Drain is
   begin
      Taken := 0;
      Budget := (if not Running then 0 elsif On_Link then Commands.Queue_Budget else Commands.Port_Budget);
   end Begin_Drain;

   procedure Drain_Step
     (Cmd   : Commands.Inputs;
      R     : out Commands.Requests;
      Other : out Boolean;
      Msg   : out Adaflight.MAVLink.Message)
   is
      Replies  : Commands.Output;
      Consumed : Natural;
   begin
      R := (others => <>);
      Other := False;
      Msg := Station.Port.Received;
      if not Running then
         return;
      end if;
      if On_Link then
         Commands.Process_Queue_Step
           (Station, Tlm, Tlm_Set, Station_Set, Cmd, Adaflight.STM32.MAVLink_Link.Slot (1), Budget, Replies, R,
            Other, Msg);
      else
         Commands.Process_Port_Step
           (Station, Tlm, Tlm_Set, Station_Set, Cmd, Pending (Taken + 1 .. Waiting), Budget, Consumed, Replies, R,
            Other, Msg);
         Taken := Taken + Consumed;
         Budget := Budget - Consumed;
      end if;
      Put (Replies.Data (1 .. Replies.Length));
   end Drain_Step;

   procedure End_Drain (R : out Commands.Requests) is
   begin
      R := (others => <>);
      if not Running then
         return;
      end if;
      Pending (1 .. Waiting - Taken) := Pending (Taken + 1 .. Waiting);
      Waiting := Waiting - Taken;
      Taken := 0;
      Commands.End_Drain (Station, R);
   end End_Drain;

   function Sequence return Interfaces.Unsigned_8 is (Tlm.Tx_Seq);

   procedure Send (Data : Adaflight.MAVLink_Frames.Byte_Buffer; Sequence_After : Interfaces.Unsigned_8) is
   begin
      Tlm.Tx_Seq := Sequence_After;
      if Running then
         Put (Data);
      end if;
   end Send;

   procedure Take_Started (Started : out Boolean) is
   begin
      Started := Started_Now;
      Started_Now := False;
   end Take_Started;

   --  The receiver's last radio status, where one runs: whether it reports
   --  its buffer, and whether that report asks for a pass.
   procedure Read_Link_Report (Tx_Valid, Tx_Should : out Boolean) is
   begin
      Tx_Valid := Adaflight.STM32.MAVLink_Link.Present and then Adaflight.STM32.MAVLink_Link.Open
        and then Adaflight.STM32.MAVLink_Link.Slot (1).Tx_Buffer_Valid;
      Tx_Should := Tx_Valid
        and then Adaflight.MAVLink.Should_Send_Telemetry (Adaflight.STM32.MAVLink_Link.Slot (1), Min_Free);
   end Read_Link_Report;

   function Next_Step return Telemetry.Step is (Tlm.Next);

   --  A step of a pass, sent on the port.
   procedure Send_Step
     (Now_Us, Now_Ms : Interfaces.Unsigned_32; Tx_Valid, Tx_Should : Boolean)
     with No_Inline
   is
      Stream : Telemetry.Output;
   begin
      Telemetry.Handle
        (Tlm, Tlm_Set, Stream_Inputs, Now_Us, Now_Ms, Tx_Valid => Tx_Valid, Tx_Should_Send => Tx_Should, O => Stream);
      Adaflight.MAVLink_Debug.Record_Telemetry
        (Adaflight.STM32.Debug_Values.State, Tlm, Tx_Valid => Tx_Valid, Tx_Should_Send => Tx_Should);
      Put (Stream.Data (1 .. Stream.Length));
   end Send_Step;

   procedure Send_Streams (Now_Us, Now_Ms : Interfaces.Unsigned_32; Disable_Flags : Adaflight.Arming.Disable_Set) is
      Tx_Valid  : Boolean;
      Tx_Should : Boolean;
   begin
      if not Running then
         return;
      end if;
      Send_Unsent;
      Read_Link_Report (Tx_Valid, Tx_Should);
      --  A step waits until this port's ring has every earlier byte, so no
      --  stream message is cut.
      if Unsent.Count > 0
        or else (Tlm.Next = Telemetry.Watch
                 and then not Telemetry.Pass_Due (Tlm, Now_Us, Tx_Valid => Tx_Valid, Tx_Should_Send => Tx_Should))
      then
         Telemetry.Skip_Pass (Tlm);
         Adaflight.MAVLink_Debug.Record_Telemetry
           (Adaflight.STM32.Debug_Values.State, Tlm, Tx_Valid => Tx_Valid, Tx_Should_Send => Tx_Should);
      else
         Stream_Inputs.Disable_Flags := Disable_Flags;
         if Tlm.Next in Telemetry.Message_Step then
            Read_Inputs (Telemetry.Output_Message'Val (Tlm.Next - 1), Stream_Inputs);
         end if;
         Send_Step (Now_Us, Now_Ms, Tx_Valid, Tx_Should);
      end if;
   end Send_Streams;
   procedure Finish_Transmit is
      Quiet  : Natural := 0;
      Before : Natural;
   begin
      while Running and then Quiet < 3_000 loop
         Before := Unsent.Count;
         Send_Unsent;
         exit when Adaflight.STM32.USART.Transmit_Empty (Current_Line)
           and then (Unsent.Count = 0 or else Unsent.Count = Before);
         Quiet := (if Unsent.Count < Before then 0 else Quiet + 1);
         Adaflight.STM32.Time.Delay_Us (100);
      end loop;
   end Finish_Transmit;
end Adaflight.STM32.MAVLink;
