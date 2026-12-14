with Adaflight.DShot_Bitbang;
with Adaflight.DShot_Debug;
with Adaflight.STM32.Debug_Values;
with Adaflight.STM32.Limits;
with Adaflight.DShot_Command.Blocking_Run;
with Adaflight.Maths;
with Adaflight.MSP_Motor_In;
with Adaflight.STM32.Motors;
with Adaflight.STM32.Time;
package body Adaflight.STM32.DShot_Output is
   use Adaflight.DShot_Command;
   use type Interfaces.Unsigned_8;
   use type Interfaces.Unsigned_16;

   Queue     : Adaflight.DShot_Command.Queue;
   Is_DShot  : Boolean := False;
   Enable_Ms : Interfaces.Unsigned_32 := 0;
   --  Each motor's last value, the stop when it idles, and its telemetry
   --  request for the next frame.
   Last      : array (Motor_Index) of Interfaces.Unsigned_16 := (others => 0);
   Requests  : array (Motor_Index) of Boolean := (others => False);
   --  The motors' telemetry, its read counts and their reply quality, and
   --  for the bit-banged driver the ports' samples with their aborted waits
   --  and the sample decoder's memory.
   Telemetry_State : Adaflight.DShot.Telemetry;
   Read_Counts     : Adaflight.DShot.Read_Counts;
   Quality         : Adaflight.DShot.Qualities;
   Port_Inputs     : Adaflight.DShot_Bitbang.Port_Inputs;
   Decoder         : Adaflight.DShot.Edge_Decoder;

   procedure Init (C : Adaflight.Config_Groups.Configuration) is
   begin
      Is_DShot := C.Motor_Config.Dev.Motor_Protocol in 5 .. 8;
   end Init;

   function Protocol_Is_DShot return Boolean is (Is_DShot);

   function Driven return Motor_Count is (Natural'Min (Adaflight.STM32.Motors.Count, Max_Motors));

   function Facts return Motor_Facts is
      F : Motor_Facts;
   begin
      F.DShot := Is_DShot;
      F.Enabled := Adaflight.STM32.Motors.Enabled;
      F.Enable_Time_Ms := Enable_Ms;
      F.Now_Ms := Adaflight.STM32.Time.Millis;
      F.Count := Driven;
      for I in Motor_Index loop
         F.Idle (I) := Last (I) = 0;
      end loop;
      return F;
   end Facts;

   procedure Enable is
   begin
      Adaflight.STM32.Motors.Enable;
      if Adaflight.STM32.Motors.Enabled then
         Enable_Ms := Adaflight.STM32.Time.Millis;
      end if;
   end Enable;

   procedure Disable is
   begin
      Adaflight.STM32.Motors.Disable;
      Enable_Ms := 0;
   end Disable;

   procedure Set_Loop_Time (Us : Adaflight.DShot_Command.Loop_Time_Us) is
   begin
      Adaflight.DShot_Command.Set_Loop_Time (Queue, Us);
   end Set_Loop_Time;

   procedure Streaming_Enabled (Enabled : out Boolean) is
   begin
      Adaflight.DShot_Command.Streaming_Enabled (Queue, Facts, Enabled);
   end Streaming_Enabled;

   --  A motor's value as the timer layer writes it: the current command in
   --  its place while one is processing, with a telemetry request when it is
   --  not the stop, then the value kept as the motor's idle state and the
   --  request taken by the frame.
   procedure Write_Int (Q : Adaflight.DShot_Command.Queue; Index : Motor_Index; Value : Interfaces.Unsigned_16) is
      V : Interfaces.Unsigned_16 := Value;
      R : Boolean := Requests (Index);
   begin
      if not Adaflight.STM32.Motors.Motor_Enabled (Index) then
         return;
      end if;
      Command_Value (Q, Index, V, R);
      Last (Index) := V;
      Requests (Index) := False;
      Adaflight.STM32.Motors.Send_Frame (Index, V, R);
   end Write_Int;

   --  The end of a motor update: with commands queued, the queue's output
   --  gate decides whether the transfers start.
   procedure Complete (Q : in out Adaflight.DShot_Command.Queue) is
      Open : Boolean := True;
   begin
      if not Queue_Empty (Q) then
         Output_Is_Enabled (Q, Facts, Open);
         if not Open then
            return;
         end if;
      end if;
      Adaflight.STM32.Motors.Start_Transfers;
   end Complete;

   procedure Init_Telemetry (C : Adaflight.Config_Groups.Configuration; Looptime_Us : Positive) is
   begin
      Adaflight.DShot.Init
        (Telemetry_State, Count => Driven,
         Poles => Adaflight.DShot.Pole_Count (Interfaces.Unsigned_8'Max (1, C.Motor_Config.Motor_Pole_Count)),
         Extended_Forced => C.Motor_Config.Dev.Use_Dshot_Edt = 2,
         Cutoff_Hz => Adaflight.DShot.Cutoff_Setting (C.Rpm_Filter_Config.Rpm_Filter_Lpf_Hz),
         Looptime => Adaflight.DShot.Looptime_Us (Natural'Min (Looptime_Us, 2 ** 20)));
   end Init_Telemetry;

   --  The bit-banged read of the replies the ports sampled after the last
   --  frames.
   procedure Read_Ports is
      Commands   : Adaflight.DShot.Command_List;
      Used       : Adaflight.DShot_Bitbang.Port_Total;
      Pins       : Adaflight.DShot_Bitbang.Motor_Pins;
      Configured : Adaflight.DShot.Motor_Total;
      Now_Ms     : constant Interfaces.Unsigned_32 := Adaflight.STM32.Time.Millis;
   begin
      Adaflight.STM32.Motors.Port_Samples (Port_Inputs, Used, Pins, Configured);
      for M in Motor_Index loop
         Commands (M) := Get_Current (Queue, M);
      end loop;
      Adaflight.DShot_Bitbang.Read_Replies
        (Telemetry_State, Read_Counts, Quality, Decoder, Port_Inputs, Used, Pins, Configured,
         Adaflight.STM32.Motors.Telemetry_On, Commands, Adaflight.STM32.Time.Micros, Now_Ms);
      Adaflight.DShot_Debug.Record_Decode (Adaflight.STM32.Debug_Values.State, Decoder);
      Adaflight.DShot_Debug.Record_Read (Adaflight.STM32.Debug_Values.State, Read_Counts);
   end Read_Ports;

   procedure Read_Captures (Done : out Boolean) is
      C         : Adaflight.DShot.Captures;
      Stamp     : Interfaces.Unsigned_32;
      Commands  : Adaflight.DShot.Command_List;
      Processed : Adaflight.DShot.Motor_Total;
      Now_Ms    : constant Interfaces.Unsigned_32 := Adaflight.STM32.Time.Millis;
   begin
      Adaflight.STM32.Motors.Captures (C, Stamp);
      for M in Motor_Index loop
         Commands (M) := Get_Current (Queue, M);
      end loop;
      Adaflight.DShot.Read_Replies
        (Telemetry_State, Read_Counts, Quality, C, Driven, Adaflight.STM32.Motors.Telemetry_On, Commands,
         Adaflight.STM32.Time.Micros, Now_Ms, Stamp, Processed, Done);
      Adaflight.STM32.Motors.Leave_Input (Processed, Done);
   end Read_Captures;

   procedure Read_Telemetry (Done : out Boolean) is
   begin
      Done := True;
      if Adaflight.STM32.Motors.Bitbang_On then
         Read_Ports;
      elsif Adaflight.STM32.Motors.Telemetry_On then
         Read_Captures (Done);
      end if;
   end Read_Telemetry;

   procedure Update_Telemetry is
   begin
      if Adaflight.STM32.Motors.Telemetry_On then
         Adaflight.DShot.Update (Telemetry_State);
         Adaflight.DShot_Debug.Record_Update (Adaflight.STM32.Debug_Values.State, Telemetry_State);
      end if;
   end Update_Telemetry;

   function Telemetry return Adaflight.DShot.Telemetry is (Telemetry_State);
   function Counts return Adaflight.DShot.Read_Counts is (Read_Counts);
   function Qualities return Adaflight.DShot.Qualities is (Quality);
   function Frequencies return Adaflight.DShot.Frequencies is (Telemetry_State.Frequency);
   function Min_Frequency return Float is (Telemetry_State.Min_Frequency);
   function Rpm_Average return Adaflight.DShot.Rpm_Value is (Telemetry_State.Rpm_Average);
   function Erpm (M : Adaflight.DShot.Motor_Index) return Interfaces.Unsigned_16 is
     (Telemetry_State.Motors (M).Values (Adaflight.DShot.Erpm));
   function Telemetry_Active return Boolean is (Adaflight.DShot.Active (Telemetry_State));

   procedure Clean_Telemetry is
   begin
      Adaflight.DShot.Clean (Telemetry_State);
      Read_Counts := (others => <>);
   end Clean_Telemetry;

   type Table is null record;

   procedure Table_Delay (T : in out Table; Us : Interfaces.Unsigned_32) is
      pragma Unreferenced (T);
   begin
      Adaflight.STM32.Time.Delay_Us (Natural (Us));
   end Table_Delay;

   procedure Table_Decode (T : in out Table) is
      pragma Unreferenced (T);
      Done : Boolean;
   begin
      Read_Telemetry (Done);
   end Table_Decode;

   procedure Table_Init (T : in out Table) is
      pragma Unreferenced (T);
   begin
      Adaflight.STM32.Motors.Update_Init;
   end Table_Init;

   procedure Table_Wait (T : in out Table) is
      pragma Unreferenced (T);
   begin
      Adaflight.STM32.Motors.Telemetry_Wait (Port_Inputs);
   end Table_Wait;

   procedure Table_Request (T : in out Table; Index : Motor_Index) is
      pragma Unreferenced (T);
   begin
      Requests (Index) := True;
   end Table_Request;

   procedure Table_Write
     (T : in out Table; Q : Adaflight.DShot_Command.Queue; Index : Motor_Index; Value : Interfaces.Unsigned_16)
   is
      pragma Unreferenced (T);
   begin
      Write_Int (Q, Index, Value);
   end Table_Write;

   procedure Table_Complete (T : in out Table; Q : in out Adaflight.DShot_Command.Queue) is
      pragma Unreferenced (T);
   begin
      Complete (Q);
   end Table_Complete;

   package Blocking_Commands is new Adaflight.DShot_Command.Blocking_Run
     (Motor_Table       => Table,
      Delay_Us          => Table_Delay,
      Decode_Telemetry  => Table_Decode,
      Update_Init       => Table_Init,
      Request_Telemetry => Table_Request,
      Write_Int         => Table_Write,
      Telemetry_Wait    => Table_Wait,
      Update_Complete   => Table_Complete);

   procedure Write_Command
     (Index   : Interfaces.Unsigned_8;
      Motors  : Natural;
      Command : Interfaces.Unsigned_8;
      Kind    : Adaflight.DShot_Command.Command_Type)
   is
      Plan : Blocking_Plan;
      T    : Table;
   begin
      Write (Queue, Facts, Index, Natural'Min (Motors, Max_Motors), Command, Kind, Plan);
      Blocking_Commands.Run (Queue, T, Plan, Bitbang => Adaflight.STM32.Motors.Bitbang_On);
   end Write_Command;

   procedure Request_Telemetry (Index : Natural) is
   begin
      if Index <= Motor_Index'Last then
         Requests (Index) := True;
      end if;
   end Request_Telemetry;

   procedure Write_Blocking (Index : Natural; Motors : Natural; Command : Interfaces.Unsigned_8) is
   begin
      Write_Command (Interfaces.Unsigned_8 (Natural'Min (Index, 255)), Motors, Command, Blocking);
   end Write_Blocking;

   procedure Write_All (Values : Adaflight.Mixer.Motor_Outputs) is
      Done : Boolean;
   begin
      if not Adaflight.STM32.Motors.Enabled then
         return;
      end if;
      if Adaflight.MSP_Motor_In."=" (Adaflight.STM32.Motors.Device, Adaflight.MSP_Motor_In.PWM) then
         for M in 0 .. Driven - 1 loop
            Adaflight.STM32.Motors.Write_Pulse (M, Float (Values (M)));
         end loop;
         Adaflight.STM32.Motors.Complete_Pulses;
         return;
      end if;
      if Adaflight.STM32.Motors.Bitbang_On then
         Adaflight.STM32.Motors.Update_Init;
      else
         Read_Telemetry (Done);
      end if;
      for M in 0 .. Driven - 1 loop
         declare
            Clamped : constant Float := Adaflight.STM32.Limits.Within (Float (Values (M)), 0.0, 2_047.0);
         begin
            Write_Int (Queue, M, Interfaces.Unsigned_16 (Adaflight.Maths.Round_Half_Even (Clamped)));
         end;
      end loop;
      if Adaflight.STM32.Motors.Bitbang_On then
         Adaflight.STM32.Motors.Telemetry_Wait (Port_Inputs);
         Complete (Queue);
         Read_Ports;
      else
         Complete (Queue);
      end if;
   end Write_All;
end Adaflight.STM32.DShot_Output;
