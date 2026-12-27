with Adaflight.Bytes; use Adaflight.Bytes;
with Adaflight.Config_Fix;
with Adaflight.Config_Runtime;
with Adaflight.Serial_Feature_Map;
with Adaflight.STM32.ESC_Sensor;
with Adaflight.STM32.GPIO;
with Adaflight.STM32.GPS;
with Adaflight.STM32.Pilot;
with Adaflight.STM32.Radio;
with Adaflight.STM32.RTC6705;
with Adaflight.Tramp;
with Adaflight.VTX_Debug;
with Adaflight.STM32.Debug_Values;
with Adaflight.VTX_Table_Store;
package body Adaflight.STM32.VTX is
   use type Interfaces.Integer_8;
   use type Interfaces.Unsigned_8;
   use type Interfaces.Unsigned_16;
   use type Adaflight.STM32.USART.Number;
   use type Adaflight.VTX.Device_Kind;
   use type Adaflight.VTX.Settings;
   package Core renames Adaflight.VTX;
   package USART renames Adaflight.STM32.USART;

   --  The serial port identifiers of the board's UARTs.
   Port_Ids : constant array (USART.Number) of Interfaces.Integer_8 :=
     (USART.UART1 => 51, USART.UART2 => 52, USART.UART3 => 53, USART.UART4 => 54, USART.UART5 => 55, USART.UART6 => 56,
      USART.Soft1 => 30, USART.Soft2 => 31);

   RTC6705_Code    : constant := 1;
   SmartAudio_Code : constant := 3;
   Tramp_Code      : constant := 4;
   MSP_Code        : constant := 5;
   --  The OSD display port device number of the MSP display port.
   MSP_Display     : constant := 3;
   Unknown_Code    : constant := 16#FF#;

   SmartAudio_Line : constant USART.Half_Duplex :=
     (On => True, Push_Pull => True, Resistor => Adaflight.STM32.GPIO.Down);
   Tramp_Line      : constant USART.Half_Duplex :=
     (On => True, Push_Pull => False, Resistor => Adaflight.STM32.GPIO.Up);

   V       : Core.State;
   --  The MSP transmitter's configuration frame waiting to be pushed.
   MSP_Out : Adaflight.VTX_MSP.Config_Frame := (others => 0);
   MSP_Due : Boolean := False;
   MSP_CRSF : Boolean := False;
   T       : Adaflight.VTX_Table.Table;
   Open    : Boolean := False;
   Which   : USART.Number := USART.UART1;
   Port    : USART.Port;
   Pending : Byte_Array (0 .. 255) := (others => 0);
   Waiting : Natural range 0 .. 256 := 0;

   --  The settings the control layer changed, written back to the stored
   --  ones.
   procedure Store (C : in out Adaflight.Config_Groups.Configuration; S : Core.Settings) is
   begin
      C.Vtx_Settings_Config.Band := S.Band;
      C.Vtx_Settings_Config.Channel := S.Channel;
      C.Vtx_Settings_Config.Power := S.Power;
      C.Vtx_Settings_Config.Freq := S.Freq;
      C.Vtx_Settings_Config.Pit_Mode_Freq := S.Pit_Mode_Freq;
   end Store;

   function Kind_Of (Code : Interfaces.Unsigned_8) return Core.Device_Kind is
     (case Code is
         when SmartAudio_Code => Core.SmartAudio_Device,
         when Tramp_Code      => Core.Tramp_Device,
         when MSP_Code        => Core.MSP_Device,
         when others          => Core.No_Device);

   procedure Reload_Table (C : Adaflight.Config_Groups.Configuration) is
   begin
      T := (if Adaflight.VTX_Table_Store.Counts_Valid (C.Vtx_Table_Config)
            then Adaflight.VTX_Table_Store.Running (C.Vtx_Table_Config) else Adaflight.VTX_Table.Default);
   end Reload_Table;

   --  The RTC6705's pins, the table, then SmartAudio's start and Tramp's on
   --  the configured port, each opening the port for its kind, then the
   --  common start with the device registered when its port opened. An
   --  RTC6705 is the device when its pins are there and no port opened.
   procedure Init (C : in out Adaflight.Config_Groups.Configuration; Save : out Boolean) is
      Kind : Core.Device_Kind := Kind_Of (C.Vtx_Settings_Config.Vtx_Type);
      S    : Core.Settings := Adaflight.Config_Runtime.VTX_Settings_Of (C.Vtx_Settings_Config);
      Pins : Boolean;
   begin
      Adaflight.STM32.RTC6705.Init (C, Pins);
      Reload_Table (C);
      Open := False;
      MSP_CRSF := False;
      if Kind = Core.MSP_Device then
         --  The transmitter's port, else the MSP display port's; the MSP
         --  line there owns the UART.
         for N of USART.Present_Set loop
            if Port_Ids (N) = C.Vtx_Settings_Config.Vtx_Uart
              or else (Integer (C.Vtx_Settings_Config.Vtx_Uart) < 0
                       and then C.Osd_Config.Display_Port_Device = MSP_Display
                       and then Integer (Port_Ids (N)) = Integer (C.Osd_Config.Osd_Uart))
            then
               Which := N;
               Open := True;
               exit;
            end if;
         end loop;
         --  A port with the serial receiver and the MSP transmitter on it,
         --  where the receiver is CRSF.
         if Open then
            declare
               use type Interfaces.Unsigned_32;
               package SFM renames Adaflight.Serial_Feature_Map;
               Mask : constant Interfaces.Unsigned_32 :=
                 SFM.Function_Mask
                   (Adaflight.Config_Fix.Serial_Options, Adaflight.Config_Fix.Serial_Assignments (C),
                    SFM.Port_Id (Port_Ids (Which)));
            begin
               MSP_CRSF := (Mask and SFM.Function_RX_Serial) /= 0 and then (Mask and SFM.Function_VTX_MSP) /= 0
                 and then C.Rx_Config.Serialrx_Provider = 9;
            end;
         end if;
      elsif Kind /= Core.No_Device then
         for N of USART.Present_Set loop
            if Port_Ids (N) = C.Vtx_Settings_Config.Vtx_Uart then
               if not Adaflight.STM32.Radio.Holds (N) and then not Adaflight.STM32.GPS.Holds (N)
                 and then not Adaflight.STM32.ESC_Sensor.Holds (N)
               then
                  Which := N;
                  Open := True;
               end if;
               exit;
            end if;
         end loop;
      end if;
      if Open then
         Port.Which := Which;
         case Kind is
            when Core.SmartAudio_Device =>
               USART.Init (Which, 4_800, Two_Stop_Bits => True, Line => SmartAudio_Line);
            when Core.Tramp_Device =>
               USART.Init
                 (Which, 9_600, Line => (if C.Vtx_Config.Half_Duplex /= 0 then Tramp_Line else USART.Full_Duplex));
            when others =>
               null;
         end case;
      else
         Kind := (if Pins then Core.RTC6705_Device else Core.No_Device);
      end if;
      Core.Init (V, S, T, Kind, Port_Opened => Open or else Kind = Core.RTC6705_Device, Softserial => False,
                 Save => Save);
      if Save then
         Store (C, S);
      end if;
   end Init;

   function Holds (N : USART.Number) return Boolean is
     (Open and then V.Kind /= Core.MSP_Device and then N = Which);

   function Port_Function return Interfaces.Unsigned_32 is
     (if V.Kind = Core.Tramp_Device then Adaflight.Serial_Feature_Map.Function_Tramp
      else Adaflight.Serial_Feature_Map.Function_SmartAudio);

   procedure Run
     (C                    : in out Adaflight.Config_Groups.Configuration;
      Now_Ms               : Interfaces.Unsigned_32;
      Now_Us               : Interfaces.Unsigned_32;
      Cli_Mode             : Boolean;
      Serial_Descriptor    : Interfaces.Integer_16;
      Telemetry_Descriptor : Interfaces.Integer_16;
      Save                 : out Boolean)
   is
      S      : Core.Settings := Adaflight.Config_Runtime.VTX_Settings_Of (C.Vtx_Settings_Config);
      Before : constant Core.Settings := S;
      Fresh  : Byte_Array (0 .. 255);
      Count  : Natural := 0;
      E      : Core.Events;
      Inp    : constant Core.Inputs :=
        (Now_Ms           => Now_Ms,
         Now_Us           => Now_Us,
         Armed            => Adaflight.STM32.Pilot.Armed,
         Was_Ever_Armed   => Adaflight.STM32.Pilot.Was_Ever_Armed,
         Failsafe         => Adaflight.STM32.Radio.Failsafe_Active,
         Cli_Mode         => Cli_Mode,
         Pit_Switch       => Adaflight.STM32.Pilot.Box_Active (Adaflight.Modes.VTX_Pit_Mode),
         Control_Disabled => Adaflight.STM32.Pilot.Box_Active (Adaflight.Modes.VTX_Control_Disable));
   begin
      if Open and then V.Kind /= Core.MSP_Device then
         USART.Take (Which, Fresh (0 .. Pending'Length - Waiting - 1), Count);
         Pending (Waiting .. Waiting + Count - 1) := Fresh (0 .. Count - 1);
         Waiting := Waiting + Count;
      end if;
      Core.Update (V, S, T, Inp, Pending (0 .. Waiting - 1), E);
      case V.Kind is
         when Core.SmartAudio_Device =>
            Adaflight.VTX_Debug.Record_SmartAudio (Adaflight.STM32.Debug_Values.State, V.SA);
         when Core.Tramp_Device =>
            Adaflight.VTX_Debug.Record_Tramp (Adaflight.STM32.Debug_Values.State, V.TR);
         when Core.MSP_Device =>
            if E.MSP_Processed then
               Adaflight.VTX_Debug.Record_MSP
                 (Adaflight.STM32.Debug_Values.State, V.MD,
                  Low_Power            =>
                    Adaflight.VTX_MSP.Low_Power_Disarmed (S, Inp.Armed, Inp.Was_Ever_Armed, Inp.Failsafe),
                  CRSF_Port            => MSP_CRSF,
                  Serial_Descriptor    => Serial_Descriptor,
                  Telemetry_Descriptor => Telemetry_Descriptor);
            end if;
         when others =>
            null;
      end case;
      if E.Consumed > 0 then
         Pending (0 .. Waiting - E.Consumed - 1) := Pending (E.Consumed .. Waiting - 1);
         Waiting := Waiting - E.Consumed;
      end if;
      if Open then
         case V.Kind is
            when Core.SmartAudio_Device =>
               if E.Device.Tx_Count > 0 then
                  USART.Put (Port, Byte_Array (E.Device.Tx (0 .. E.Device.Tx_Count - 1)));
               end if;
               if E.Device.Baud_Changed then
                  USART.Init (Which, Positive (Adaflight.SmartAudio.Rate_Of (E.Device.New_Baud)), Two_Stop_Bits => True,
                              Line => SmartAudio_Line);
               end if;
            when Core.Tramp_Device =>
               if E.Tramp_Tx.Tx_Count > 0 then
                  USART.Put (Port, Byte_Array (E.Tramp_Tx.Tx (0 .. E.Tramp_Tx.Tx_Count - 1)));
               end if;
            when others =>
               null;
         end case;
      end if;
      if V.Kind = Core.MSP_Device and then E.MSP_Send then
         MSP_Out := E.MSP_Frame;
         MSP_Due := True;
      end if;
      --  An RTC6705's operations, those a call outside this task left among
      --  them, go to its pins here.
      if V.Kind = Core.RTC6705_Device then
         Adaflight.STM32.RTC6705.Submit (E.RTC_Ops);
         Adaflight.STM32.RTC6705.Run (Now_Ms);
      end if;
      if S /= Before then
         Store (C, S);
      end if;
      Save := E.Save;
   end Run;

   procedure Switches
     (C : in out Adaflight.Config_Groups.Configuration; Aux : Adaflight.Modes.Aux_Values; Armed : Boolean)
   is
      function Condition_Of
        (R : Adaflight.Config_Groups.Vtx_Channel_Activation_Condition_Record) return Core.Condition is
        (Aux     => Natural'Min (Adaflight.Modes.Aux_Channel'Last, Natural (R.Aux_Channel_Index)),
         Band    => R.Band,
         Channel => R.Channel,
         Power   => R.Power,
         Span    => (Start_Step => Natural'Min (Adaflight.Modes.Max_Range_Step, Natural (R.Range_Value.Start_Step)),
                     End_Step   => Natural'Min (Adaflight.Modes.Max_Range_Step, Natural (R.Range_Value.End_Step))));
      S    : Core.Settings;
      Used : Boolean := False;
   begin
      Core.Lock_Channel (V, Armed);
      if not V.Device_Present then
         return;
      end if;
      for R of C.Vtx_Config.Vtx_Channel_Activation_Conditions loop
         --  An empty range is never active.
         if R.Range_Value.Start_Step < R.Range_Value.End_Step then
            if not Used then
               S := Adaflight.Config_Runtime.VTX_Settings_Of (C.Vtx_Settings_Config);
               Used := True;
            end if;
            Core.Apply_Condition (V, S, Condition_Of (R), Aux);
         end if;
      end loop;
      if Used then
         Store (C, S);
      end if;
   end Switches;

   procedure Step
     (C : in out Adaflight.Config_Groups.Configuration; Command : Adaflight.Arming.VTX_Command; Armed : Boolean)
   is
      S : Core.Settings := Adaflight.Config_Runtime.VTX_Settings_Of (C.Vtx_Settings_Config);
   begin
      case Command is
         when Adaflight.Arming.VTX_Band_Up => Core.Increment_Band (V, S, T, Armed);
         when Adaflight.Arming.VTX_Band_Down => Core.Decrement_Band (V, S, T, Armed);
         when Adaflight.Arming.VTX_Channel_Up => Core.Increment_Channel (V, S, T, Armed);
         when Adaflight.Arming.VTX_Channel_Down => Core.Decrement_Channel (V, S, T, Armed);
      end case;
      Store (C, S);
   end Step;

   procedure Set_Pit_Mode (Value : Interfaces.Unsigned_8) is
   begin
      Core.Common_Set_Pit_Mode (V, T, Value);
   end Set_Pit_Mode;

   procedure Offer_Spektrum_Control (Word : Interfaces.Unsigned_32) is
   begin
      Core.Offer_Spektrum_Control (V, Word);
   end Offer_Spektrum_Control;

   function MSP_Running return Boolean is (Open and then V.Kind = Core.MSP_Device);

   function MSP_On_CRSF return Boolean is (MSP_Running and then MSP_CRSF);

   function MSP_Port return USART.Number is (Which);

   procedure MSP_Link_Ready is
   begin
      if MSP_Running then
         Adaflight.VTX_MSP.Set_Ready (V.MD, T, On_Link => True);
      end if;
   end MSP_Link_Ready;

   procedure Take_MSP_Frame (Frame : out Adaflight.VTX_MSP.Config_Frame; Pending : out Boolean) is
   begin
      Frame := MSP_Out;
      Pending := MSP_Due;
      MSP_Due := False;
   end Take_MSP_Frame;

   function Device return Adaflight.MSP_VTX_In.Device is
      Pit   : Boolean;
      Known : Boolean;
   begin
      Core.Common_Get_Status (V, Pit, Known);
      return (Present => V.Device_Present, Known_Type => V.Device_Present and then V.Kind /= Core.No_Device,
              Pit_Mode => Known and then Pit);
   end Device;

   function Table return Adaflight.VTX_Table.Table is (T);

   procedure Read_State (State : out Adaflight.VTX.State; Running : out Adaflight.VTX_Table.Table) is
   begin
      State := V;
      Running := T;
   end Read_State;

   procedure Write_State (State : Adaflight.VTX.State) is
   begin
      V := State;
   end Write_State;

   procedure OSD_Readings
     (Present, Status_Known : out Boolean; Status : out Interfaces.Unsigned_8; Power_Known : out Boolean;
      Power_Index : out Interfaces.Unsigned_8)
   is
      Pit    : Boolean := False;
      Locked : Boolean := False;
   begin
      Present := V.Device_Present;
      Status_Known := False;
      Status := 0;
      Power_Known := False;
      Power_Index := 0;
      if Present then
         if V.Kind = Core.Tramp_Device then
            Adaflight.Tramp.Get_Status (V.TR, Pit, Locked, Status_Known);
         else
            Core.Common_Get_Status (V, Pit, Status_Known);
         end if;
         if Status_Known then
            Status := (if Pit then 1 else 0) + (if Locked then 2 else 0);
         end if;
         Core.Common_Get_Power_Index (V, T, Power_Index, Power_Known);
      end if;
   end OSD_Readings;

   function Strip_Readings (C : Adaflight.Config_Groups.Configuration) return Adaflight.LED_Strip.Transmitter is
      Stored   : Adaflight.Config_Groups.Vtx_Settings_Config_Record renames C.Vtx_Settings_Config;
      R        : Adaflight.LED_Strip.Transmitter;
      Reported : Boolean;
      pragma Unreferenced (Reported);
   begin
      if V.Device_Present then
         R.Present := True;
         Core.Common_Get_Band_Channel (V, T, R.Band, R.Channel, Reported);
         Core.Common_Get_Frequency (V, T, R.Frequency, Reported);
         Core.Common_Get_Power_Index (V, T, R.Power, R.Power_Known);
         Core.Common_Get_Status (V, R.Pit, R.Pit_Known);
         R.Selected :=
           (if Stored.Band /= 0 and then Stored.Channel /= 0
            then Adaflight.VTX_Table.Frequency_Of (T, Natural (Stored.Band), Natural (Stored.Channel))
            else Stored.Freq);
      end if;
      return R;
   end Strip_Readings;

   function Status return Adaflight.MSP_VTX_Status_Out.Snapshot is
     (VTX_Common => True,
      Kind       =>
        (if not V.Device_Present then Adaflight.MSP_VTX_Status_Out.No_Device
         else (case V.Kind is
                  when Core.SmartAudio_Device => Adaflight.MSP_VTX_Status_Out.SmartAudio_Device,
                  when Core.Tramp_Device      => Adaflight.MSP_VTX_Status_Out.Tramp_Device,
                  when Core.MSP_Device        => Adaflight.MSP_VTX_Status_Out.MSP_Device,
                  when Core.RTC6705_Device    => Adaflight.MSP_VTX_Status_Out.RTC6705_Device,
                  when Core.No_Device         => Adaflight.MSP_VTX_Status_Out.No_Device)),
      SA         => V.SA,
      TR         => V.TR,
      MD         => V.MD,
      RT         => V.RT,
      Table      => T);

   procedure Peripheral (Present, Pit_Mode, Ready : out Boolean; Type_Code : out Interfaces.Unsigned_8) is
      Known : Boolean;
   begin
      Present := V.Device_Present;
      Core.Common_Get_Status (V, Pit_Mode, Known);
      Pit_Mode := Present and then Known and then Pit_Mode;
      Ready := Present
        and then (case V.Kind is
                     when Core.SmartAudio_Device => Adaflight.SmartAudio.Ready (V.SA),
                     when Core.Tramp_Device      => Adaflight.Tramp.Ready (V.TR),
                     when Core.MSP_Device        => Adaflight.VTX_MSP.Is_Ready (V.MD),
                     when Core.RTC6705_Device    => True,
                     when Core.No_Device         => False);
      Type_Code :=
        (if not Present then Unknown_Code
         else (case V.Kind is
                  when Core.SmartAudio_Device => SmartAudio_Code,
                  when Core.Tramp_Device      => Tramp_Code,
                  when Core.MSP_Device        => MSP_Code,
                  when Core.RTC6705_Device    => RTC6705_Code,
                  when Core.No_Device         => Unknown_Code));
   end Peripheral;

   procedure Power_Levels (Count : out Natural; Levels, Powers : out Adaflight.SmartAudio.Level_Values) is
      N : Adaflight.SmartAudio.Level_Count := 0;
   begin
      Levels := (others => 0);
      Powers := (others => 0);
      if V.Device_Present and then V.Kind = Core.SmartAudio_Device then
         Adaflight.SmartAudio.Get_Power_Levels (V.SA, N, Levels, Powers);
      end if;
      Count := N;
   end Power_Levels;
end Adaflight.STM32.VTX;
