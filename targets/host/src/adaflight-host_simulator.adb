with Ada.Environment_Variables;
with Ada.Strings.Fixed;
with Ada.Real_Time;
with Ada.Streams;
with Ada.Unchecked_Conversion;
with GNAT.Sockets;
with Adaflight.Host_Clock;
with Adaflight.Bytes;
package body Adaflight.Host_Simulator is
   use type Ada.Real_Time.Time;
   use type Ada.Real_Time.Time_Span;
   use type Ada.Streams.Stream_Element_Offset;
   use type Interfaces.Integer_64;
   use type Interfaces.Unsigned_32;
   use type Interfaces.Unsigned_16;

   State_Port   : constant := 9003;
   PWM_Port     : constant := 9002;
   PWM_Raw_Port : constant := 9001;
   Motor_Count  : constant := 4;

   Setting : constant String := Ada.Environment_Variables.Value ("ADAFLIGHT_SIMULATOR", "");
   Comma   : constant Natural :=
     (if Setting'Length = 0 then 0 else Ada.Strings.Fixed.Index (Setting, ","));
   Bridge_Name : constant String := (if Comma = 0 then Setting else Setting (Setting'First .. Comma - 1));
   Address     : constant String := (if Comma = 0 then "127.0.0.1" else Setting (Comma + 1 .. Setting'Last));
   On      : constant Boolean := Bridge_Name = "gazebo" or else Bridge_Name = "legacy";
   Direct  : constant Boolean := Ada.Environment_Variables.Value ("ADAFLIGHT_SIMULATOR_ATTITUDE", "") = "direct";
   Legacy  : constant Boolean := Bridge_Name = "legacy";
   Bridge  : constant Adaflight.Sim_FDM.Bridge :=
     (if Legacy then Adaflight.Sim_FDM.Legacy else Adaflight.Sim_FDM.Gazebo);

   Opened       : Boolean := False;
   State_Socket : GNAT.Sockets.Socket_Type;
   PWM_Socket   : GNAT.Sockets.Socket_Type;
   PWM_To       : GNAT.Sockets.Sock_Addr_Type;
   PWM_Raw_To   : GNAT.Sockets.Sock_Addr_Type;
   RC_Port      : constant := 9004;
   RC_Socket    : GNAT.Sockets.Socket_Type;
   Latest_RC    : Adaflight.STM32.MCU.RC_Pulses := (others => 0);
   Fresh_RC     : Boolean := False;
   --  The motor outputs: each speed numerator (the pulse less the idle
   --  pulse, whole), the raw pulses, the driven count, the speed scale of
   --  the last write, and whether a packet since the last pair allows one.
   Speed_Num    : array (0 .. 3) of Float := (others => 0.0);
   Raw_Pulses   : array (0 .. 15) of Float := (others => 0.0);
   Driven       : Natural range 0 .. 16 := Motor_Count;
   Speed_Scale  : Float := 1000.0;
   Send_Due     : Boolean := True;
   FDM          : Adaflight.Sim_FDM.State;
   Feed_Gyro    : Adaflight.Sim_FDM.Axes := (others => 0);
   Feed_Acc     : Adaflight.Sim_FDM.Axes := (others => 0);
   Feed_Mag     : Adaflight.Sim_FDM.Axes := (others => 0);
   Fresh_Acc    : Boolean := False;
   Latest       : Adaflight.Attitude.Quaternion;
   Fresh_Q      : Boolean := False;
   Latest_GPS   : Adaflight.Sim_FDM.GPS_Fix;
   Fresh_GPS    : Boolean := False;
   Pressure_Pa  : Interfaces.Integer_32 := 101_325;
   Epoch        : constant Ada.Real_Time.Time := Ada.Real_Time.Clock;

   function Enabled return Boolean is (On);
   function Legacy_Bridge return Boolean is (Legacy);
   function Direct_Attitude return Boolean is (Direct);
   function Gyro return Adaflight.Sim_FDM.Axes is (Feed_Gyro);
   function Acc return Adaflight.Sim_FDM.Axes is (Feed_Acc);
   function Mag return Adaflight.Sim_FDM.Axes is (Feed_Mag);

   function Micros_At (T : Ada.Real_Time.Time) return Interfaces.Unsigned_64 is
     (Interfaces.Unsigned_64 (Ada.Real_Time.To_Duration (T - Epoch) * 1_000_000));

   --  A monotonic time as seconds and nanoseconds.
   function Spec_At (T : Ada.Real_Time.Time) return Adaflight.Sim_FDM.Time_Spec is
      Seconds : Ada.Real_Time.Seconds_Count;
      Rest    : Ada.Real_Time.Time_Span;
   begin
      Ada.Real_Time.Split (T, Seconds, Rest);
      return (Sec  => Interfaces.Integer_64 (Seconds) mod 2 ** 40,
              Nsec => Interfaces.Integer_64'Min (999_999_999,
                        Interfaces.Integer_64 (Ada.Real_Time.To_Duration (Rest) * 1_000_000_000)));
   end Spec_At;

   --  The arrival of the last packet a poll took, once one has arrived.
   Last_Arrival : Ada.Real_Time.Time := Ada.Real_Time.Clock;
   Arrived      : Boolean := False;

   procedure Open is
      use GNAT.Sockets;
      Non_Blocking : Request_Type := (Non_Blocking_IO, True);
   begin
      Create_Socket (State_Socket, Family_Inet, Socket_Datagram);
      Set_Socket_Option (State_Socket, Socket_Level, (Reuse_Address, True));
      Bind_Socket (State_Socket, (Family_Inet, Any_Inet_Addr, State_Port));
      Control_Socket (State_Socket, Non_Blocking);
      Create_Socket (PWM_Socket, Family_Inet, Socket_Datagram);
      PWM_To := (Family_Inet, Inet_Addr (Address), PWM_Port);
      PWM_Raw_To := (Family_Inet, Inet_Addr (Address), PWM_Raw_Port);
      Create_Socket (RC_Socket, Family_Inet, Socket_Datagram);
      Set_Socket_Option (RC_Socket, Socket_Level, (Reuse_Address, True));
      Bind_Socket (RC_Socket, (Family_Inet, Any_Inet_Addr, RC_Port));
      Control_Socket (RC_Socket, Non_Blocking);
      Opened := True;
   end Open;

   function Bits is new Ada.Unchecked_Conversion (Float, Interfaces.Unsigned_32);

   procedure Put_Float (Buffer : in out Ada.Streams.Stream_Element_Array; First : Ada.Streams.Stream_Element_Offset;
                        Value : Float) is
      B : constant Interfaces.Unsigned_32 := Bits (Value);
   begin
      for K in 0 .. 3 loop
         Buffer (First + Ada.Streams.Stream_Element_Offset (K)) :=
           Ada.Streams.Stream_Element (Interfaces.Shift_Right (B, 8 * K) and 16#FF#);
      end loop;
   end Put_Float;

   --  The motor packets: four speeds as 32-bit floats, each numerator over
   --  the scale, and the raw packet with the driven count, two bytes of
   --  padding and sixteen pulses.
   procedure Send_Motor_Packets is
      use GNAT.Sockets;
      Speeds : Ada.Streams.Stream_Element_Array (1 .. 4 * Motor_Count) := (others => 0);
      Raw    : Ada.Streams.Stream_Element_Array (1 .. 4 + 4 * 16) := (others => 0);
      Sent   : Ada.Streams.Stream_Element_Offset;
   begin
      for I in Speed_Num'Range loop
         Put_Float (Speeds, Ada.Streams.Stream_Element_Offset (1 + 4 * I), Speed_Num (I) / Speed_Scale);
      end loop;
      Raw (1) := Ada.Streams.Stream_Element (Driven mod 256);
      Raw (2) := Ada.Streams.Stream_Element (Driven / 256);
      for I in Raw_Pulses'Range loop
         Put_Float (Raw, Ada.Streams.Stream_Element_Offset (5 + 4 * I), Raw_Pulses (I));
      end loop;
      Send_Socket (PWM_Socket, Speeds, Sent, PWM_To);
      if Sent >= 0 then
         Send_Socket (PWM_Socket, Raw, Sent, PWM_Raw_To);
      end if;
   exception
      when Socket_Error =>
         null;
   end Send_Motor_Packets;

   procedure Poll is
      use GNAT.Sockets;
      Item  : Ada.Streams.Stream_Element_Array (1 .. Adaflight.Sim_FDM.Packet_Size);
      Bytes : Adaflight.Bytes.Byte_Array (0 .. Adaflight.Sim_FDM.Packet_Size - 1);
      Last  : Ada.Streams.Stream_Element_Offset;
      From  : Sock_Addr_Type;
      P     : Adaflight.Sim_FDM.Packet;
      Valid : Boolean;
      F     : Adaflight.Sim_FDM.Feed;
   begin
      if not On then
         return;
      end if;
      if not Opened then
         Open;
      end if;
      --  The packets waiting are read first. A pass that follows a pause of
      --  the image finds several, and stamped at their reading they would
      --  look like a simulator far faster than real time: the clock would
      --  leap. Each takes an arrival time spread evenly from the last
      --  packet's to now.
      declare
         Max_Batch : constant := 64;
         Batch     : array (1 .. Max_Batch) of Adaflight.Sim_FDM.Packet;
         Count     : Natural := 0;
         Now       : Ada.Real_Time.Time;
      begin
         while Count < Max_Batch loop
            begin
               Receive_Socket (State_Socket, Item, Last, From);
            exception
               when Socket_Error =>
                  exit;
            end;
            exit when Last < Item'Last;
            for I in Item'Range loop
               Bytes (Natural (I - Item'First)) := Adaflight.Bytes.Byte (Item (I));
            end loop;
            Adaflight.Sim_FDM.Decode (Bytes, P, Valid);
            if Valid then
               Count := Count + 1;
               Batch (Count) := P;
            end if;
         end loop;
         Now := Ada.Real_Time.Clock;
         for K in 1 .. Count loop
            declare
               Arrival : constant Ada.Real_Time.Time :=
                 (if Arrived then Last_Arrival + (Now - Last_Arrival) * K / Count else Now);
               Stamp   : constant Interfaces.Unsigned_64 := Micros_At (Arrival);
               Step_S  : constant Long_Float := Batch (K).Timestamp - FDM.Last_Timestamp;
            begin
               Adaflight.Sim_FDM.Step (FDM, Batch (K), Bridge, Stamp, Stamp, Spec_At (Arrival), F);
               case F.Kind is
                  when Adaflight.Sim_FDM.Timeout =>
                     Send_Motor_Packets;
                  when Adaflight.Sim_FDM.Update =>
                     if Step_S > 0.0 and then Step_S < 0.02 then
                        Adaflight.Host_Clock.Set_Rate (FDM.Sim_Rate, Interfaces.Unsigned_64 (Step_S * 1.0e9));
                     end if;
                     Feed_Gyro := F.Gyro;
                     Feed_Acc := F.Acc;
                     Feed_Mag := F.Mag;
                     Fresh_Acc := True;
                     Latest :=(W => F.Attitude (1), X => F.Attitude (2), Y => F.Attitude (3), Z => F.Attitude (4));
                     Fresh_Q := True;
                     Pressure_Pa := F.Pressure;
                     Send_Due := True;
                     if F.GPS_Set then
                        Latest_GPS := F.GPS;
                        Fresh_GPS := True;
                     end if;
                  when Adaflight.Sim_FDM.Stale =>
                     null;
               end case;
            end;
         end loop;
         if Count > 0 then
            Last_Arrival := Now;
            Arrived := True;
         end if;
      end;
      loop
         declare
            RC_Item : Ada.Streams.Stream_Element_Array (1 .. 40);
            RC_Last : Ada.Streams.Stream_Element_Offset;
         begin
            Receive_Socket (RC_Socket, RC_Item, RC_Last, From);
            exit when RC_Last < RC_Item'Last;
            for I in Latest_RC'Range loop
               declare
                  Low : constant Ada.Streams.Stream_Element_Offset :=
                    RC_Item'First + 8 + Ada.Streams.Stream_Element_Offset (2 * I);
               begin
                  Latest_RC (I) := Interfaces.Unsigned_16 (RC_Item (Low))
                    + 256 * Interfaces.Unsigned_16 (RC_Item (Low + 1));
               end;
            end loop;
            Fresh_RC := True;
         exception
            when Socket_Error =>
               exit;
         end;
      end loop;
   end Poll;

   procedure Take_Acc (Fresh : out Boolean; Counts : out Adaflight.Sim_FDM.Axes) is
   begin
      Fresh := Fresh_Acc;
      Counts := Feed_Acc;
      Fresh_Acc := False;
   end Take_Acc;

   procedure Take_RC (Fresh : out Boolean; Pulses : out Adaflight.STM32.MCU.RC_Pulses) is
   begin
      Fresh := Fresh_RC;
      Pulses := Latest_RC;
      Fresh_RC := False;
   end Take_RC;

   procedure Set_Motor_Count (N : Natural) is
   begin
      Driven := Natural'Min (N, 16);
   end Set_Motor_Count;

   procedure Set_Motor (Index : Natural; Pulse, Idle : Float) is
   begin
      if Index in Speed_Num'Range then
         Speed_Num (Index) := Float'Max (-32_768.0, Float'Min (32_767.0, Float'Truncation (Pulse - Idle)));
      end if;
      if Index < Driven then
         Raw_Pulses (Index) := Pulse;
      end if;
   end Set_Motor;

   procedure Set_Servo (Index : Natural; Pulse : Float) is
   begin
      if Index < Raw_Pulses'Length - Driven then
         Raw_Pulses (Driven + Index) := Pulse;
      end if;
   end Set_Servo;

   procedure Complete_Motors (Three_D : Boolean) is
   begin
      Speed_Scale := (if Three_D then 500.0 else 1000.0);
      if On and then Opened and then Send_Due then
         Send_Due := False;
         Send_Motor_Packets;
      end if;
   end Complete_Motors;

   procedure Take_GPS (Fresh : out Boolean; Fix : out Adaflight.Sim_FDM.GPS_Fix) is
   begin
      Fresh := Fresh_GPS;
      Fix := Latest_GPS;
      Fresh_GPS := False;
   end Take_GPS;

   function Pressure return Interfaces.Integer_32 is (Pressure_Pa);

   procedure Take_Attitude (Fresh : out Boolean; Q : out Adaflight.Attitude.Quaternion) is
   begin
      Fresh := Fresh_Q;
      Q := Latest;
      Fresh_Q := False;
   end Take_Attitude;
end Adaflight.Host_Simulator;
