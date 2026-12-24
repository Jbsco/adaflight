with Adaflight.Bytes; use Adaflight.Bytes;
with Adaflight.Config_Fix;
with Adaflight.Config_Runtime;
with Adaflight.Debug;
with Adaflight.Display_Port_MSP;
with Adaflight.MAX7456;
with Adaflight.MAX7456.Display_Port;
with Adaflight.MSP_Port;
with Adaflight.OSD_Canvas;
with Adaflight.OSD_Draw;
with Adaflight.OSD_Elements;
with Adaflight.OSD_Format;
with Adaflight.Nav_Trail;
with Adaflight.OSD_Nav_Map;
with Adaflight.OSD_Page;
with Adaflight.Position_Estimator;
with Adaflight.OSD_Stats;
with Adaflight.Pins; use Adaflight.Pins;
with Adaflight.Serial_Feature_Map;
with Adaflight.STM32.Debug_Values;
with Adaflight.STM32.GPIO;
with Adaflight.STM32.SPI;
with Adaflight.STM32.Status_LED;
with Adaflight.STM32.Time;
package body Adaflight.STM32.OSD is
   use type Interfaces.Unsigned_8;
   use type Interfaces.Integer_8;
   use type Adaflight.OSD_Task.Device_Kind;
   subtype Unsigned_16 is Interfaces.Unsigned_16;
   subtype Unsigned_32 is Interfaces.Unsigned_32;

   --  The chip's SPI device: its bus, its select pin and the divisor its
   --  transfers take.
   type Chip_Bus is limited record
      Bus     : SPI.Bus := SPI.SPI3;
      CS      : Pin := (Port_A, 0);
      Has_CS  : Boolean := False;
      Divisor : Unsigned_16 := 256;
   end record;

   function Tagged_Pin (Tag : Byte) return Boolean is (Tag / 16 in 1 .. Port_Name'Pos (Port_Name'Last) + 1);

   function Pin_Of (Tag : Byte) return Pin is
     ((Port => Port_Name'Val (Natural (Tag / 16) - 1), Number => Pin_Number (Tag mod 16)))
     with Pre => Tagged_Pin (Tag);

   --  One selection of the chip: the select pin low, the bytes out at the
   --  chip's divisor, the select pin high.
   procedure Frame (D : in out Chip_Bus; Tx : Byte_Array; Rx : out Byte_Array)
     with Pre => Rx'Length >= Tx'Length
   is
   begin
      GPIO.Set_Low (D.CS);
      SPI.Set_Divisor (D.Bus, D.Divisor);
      SPI.Transfer (D.Bus, Tx, Rx);
      GPIO.Set_High (D.CS);
   end Frame;

   procedure Preinit_CS (D : in out Chip_Bus; Tag : Byte; Push_Pull : Boolean) is
   begin
      if not Tagged_Pin (Tag) then
         return;
      end if;
      D.CS := Pin_Of (Tag);
      D.Has_CS := True;
      GPIO.Enable_Port (D.CS.Port);
      if Push_Pull then
         GPIO.Set_Output (D.CS);
         GPIO.Set_High (D.CS);
      else
         GPIO.Set_Input (D.CS, GPIO.Up);
      end if;
   end Preinit_CS;

   procedure Attach_Bus (D : in out Chip_Bus; Instance : Byte; OK : out Boolean) is
   begin
      OK := Instance in 1 .. 6 and then SPI.Started (SPI.Bus'Val (Instance - 1));
      if OK then
         D.Bus := SPI.Bus'Val (Instance - 1);
         SPI.Register (D.Bus);
      end if;
   end Attach_Bus;

   procedure Check_CS_Free (D : in out Chip_Bus; Free : out Boolean) is
   begin
      Free := D.Has_CS;
   end Check_CS_Free;

   procedure Prepare_CS (D : in out Chip_Bus) is
   begin
      GPIO.Enable_Port (D.CS.Port);
      GPIO.Set_Output (D.CS);
      GPIO.Set_High (D.CS);
   end Prepare_CS;

   procedure Release_CS (D : in out Chip_Bus) is
   begin
      GPIO.Set_Input (D.CS, GPIO.Up);
   end Release_CS;

   procedure Claim_CS (D : in out Chip_Bus) is
      pragma Unreferenced (D);
   begin
      null;
   end Claim_CS;

   procedure Divider (D : in out Chip_Bus; Hz : Unsigned_32; Divisor : out Unsigned_16) is
      pragma Unreferenced (D);
   begin
      Divisor := SPI.Divider (Hz);
   end Divider;

   function Clock_Of (D : Chip_Bus; Divisor : Unsigned_16) return Unsigned_32 is
      pragma Unreferenced (D);
   begin
      return SPI.Clock_Of (Divisor);
   end Clock_Of;

   procedure Set_Divisor (D : in out Chip_Bus; Divisor : Unsigned_16) is
   begin
      D.Divisor := Divisor;
   end Set_Divisor;

   procedure Write_Byte (D : in out Chip_Bus; Value : Byte) is
      Rx : Byte_Array (0 .. 0);
   begin
      Frame (D, (0 => Value), Rx);
   end Write_Byte;

   procedure Write_Register (D : in out Chip_Bus; Register : Byte; Value : Byte) is
      Rx : Byte_Array (0 .. 1);
   begin
      Frame (D, (Register, Value), Rx);
   end Write_Register;

   procedure Read_Register (D : in out Chip_Bus; Register : Byte; Value : out Byte) is
      Rx : Byte_Array (0 .. 1);
   begin
      Frame (D, (Register or 16#80#, 16#FF#), Rx);
      Value := Rx (1);
   end Read_Register;

   procedure Write_Buffer (D : in out Chip_Bus; Data : Byte_Array) is
      Rx : Byte_Array (0 .. Data'Length - 1);
   begin
      if Data'Length > 0 then
         Frame (D, Data, Rx);
      end if;
   end Write_Buffer;

   procedure Check_Busy (D : in out Chip_Bus; Busy : out Boolean) is
      pragma Unreferenced (D);
   begin
      Busy := False;
   end Check_Busy;

   function Uses_DMA (D : Chip_Bus) return Boolean is
      pragma Unreferenced (D);
   begin
      return False;
   end Uses_DMA;

   function Transfer_Pending (D : Chip_Bus) return Boolean is
      pragma Unreferenced (D);
   begin
      return False;
   end Transfer_Pending;

   procedure Wait (D : in out Chip_Bus) is
      pragma Unreferenced (D);
   begin
      null;
   end Wait;

   procedure Millis (D : in out Chip_Bus; Now : out Unsigned_32) is
      pragma Unreferenced (D);
   begin
      Now := Time.Millis;
   end Millis;

   procedure Micros (D : in out Chip_Bus; Now : out Unsigned_32) is
      pragma Unreferenced (D);
   begin
      Now := Time.Micros;
   end Micros;

   procedure Delay_Ms (D : in out Chip_Bus; Ms : Natural) is
      pragma Unreferenced (D);
   begin
      Time.Delay_Ms (Ms);
   end Delay_Ms;

   procedure Delay_Us (D : in out Chip_Bus; Us : Natural) is
      pragma Unreferenced (D);
   begin
      Time.Delay_Us (Us);
   end Delay_Us;

   procedure Toggle_LED (D : in out Chip_Bus) is
      pragma Unreferenced (D);
   begin
      Adaflight.STM32.Status_LED.Toggle (0);
   end Toggle_LED;

   package Chip is new Adaflight.MAX7456
     (SPI_Device       => Chip_Bus,
      Preinit_CS       => Preinit_CS,
      Attach_Bus       => Attach_Bus,
      Check_CS_Free    => Check_CS_Free,
      Prepare_CS       => Prepare_CS,
      Release_CS       => Release_CS,
      Claim_CS         => Claim_CS,
      Divider          => Divider,
      Clock_Of         => Clock_Of,
      Set_Divisor      => Set_Divisor,
      Write_Byte       => Write_Byte,
      Write_Register   => Write_Register,
      Read_Register    => Read_Register,
      Write_Buffer     => Write_Buffer,
      Start_Transfer   => Write_Buffer,
      Check_Busy       => Check_Busy,
      Uses_DMA         => Uses_DMA,
      Transfer_Pending => Transfer_Pending,
      Wait             => Wait,
      Millis           => Millis,
      Micros           => Micros,
      Delay_Ms         => Delay_Ms,
      Delay_Us         => Delay_Us,
      Toggle_LED       => Toggle_LED);

   package Chip_Port is new Chip.Display_Port;

   Dev        : Chip_Bus;
   Chip_State : Chip.State;
   Drawn      : Boolean := True;
   Port       : Chip_Port.Port;
   Kind       : Adaflight.OSD_Task.Device_Kind := Adaflight.OSD_Task.None;
   Present    : Boolean := False;

   package DPM renames Adaflight.Display_Port_MSP;
   package SFM renames Adaflight.Serial_Feature_Map;
   use type Interfaces.Unsigned_32;

   --  The MSP display port: its canvas and grab count, the profile it was
   --  started with, and the serial port its frames go to as MSP replies,
   --  which reach a goggle system on that UART.
   MSP_Display    : DPM.Port;
   MSP_Profile    : DPM.Profile;
   Display_Serial : SFM.Port_Id := SFM.No_Port;
   --  The UARTs a device streams MSP on: the display's, or one with an MSP
   --  video transmitter or a lidar.
   Device_UARTs   : array (USART.Number) of Boolean := (others => False);
   --  The display's UART, when the display port names one of the board's.
   Display_On_UART : Boolean := False;
   Display_Line    : Boolean := True;
   Display_UART    : USART.Port := (Which => USART.UART1);
   Board_UARTs    : constant array (USART.Number) of SFM.Port_Id :=
     (USART.UART1 => 51, USART.UART2 => 52, USART.UART3 => 53, USART.UART4 => 54, USART.UART5 => 55, USART.UART6 => 56,
      USART.Soft1 => 30, USART.Soft2 => 31);

   function Device_Pos (D : Adaflight.OSD_Task.Device_Kind) return Byte is
     (Byte (Adaflight.OSD_Task.Device_Kind'Pos (D)));

   --  A display port payload as an MSP reply on the display's UART, dropped
   --  when the transmit buffer has no room for the frame; Sent counts the
   --  bytes queued.
   procedure Push (Data : DPM.Payload; Length : Natural; Sent : out Interfaces.Unsigned_32) is
      Frame        : Adaflight.MSP_Port.Frame_Buffer;
      Frame_Length : Positive;
   begin
      Sent := 0;
      if not Display_On_UART or else not Display_Line or else Length = 0 then
         return;
      end if;
      Adaflight.MSP_Port.Encode
        (Adaflight.MSP_Port.V1, DPM.Command, 0, False, Data (0 .. Length - 1), Frame, Frame_Length);
      if Adaflight.MSP_Port.May_Send
           (Frame_Length, USART.Transmit_Empty (Display_UART.Which), USART.Free (Display_UART.Which))
      then
         USART.Put (Display_UART, Frame (0 .. Frame_Length - 1));
         Sent := Interfaces.Unsigned_32 (Frame_Length);
      end if;
   end Push;

   procedure Push (Data : DPM.Payload; Length : Natural) is
      Unused_Sent : Interfaces.Unsigned_32;
   begin
      Push (Data, Length, Unused_Sent);
   end Push;

   --  The heartbeat, release, clear and draw payloads.
   procedure Send_Heartbeat is
      D : DPM.Payload;
      L : Natural;
   begin
      DPM.Heartbeat (D, L);
      Push (D, L);
   end Send_Heartbeat;

   procedure Send_Release is
      D : DPM.Payload;
      L : Natural;
   begin
      DPM.Release_Payload (D, L);
      Push (D, L);
   end Send_Release;

   procedure Send_Clear is
      D : DPM.Payload;
      L : Natural;
   begin
      DPM.Clear_Screen_Payload (D, L);
      Push (D, L);
   end Send_Clear;

   procedure Send_Draw is
      D : DPM.Payload;
      L : Natural;
   begin
      DPM.Draw_Screen_Payload (D, L);
      Push (D, L);
   end Send_Draw;

   --  The serial port the MSP display port draws over: the OSD's port when
   --  the display device setting is MSP and names one, else the first UART
   --  with an MSP video transmitter.
   function Display_Serial_Of (C : Adaflight.Config_Groups.Configuration; Assigned : SFM.Assignments)
      return SFM.Port_Id is
   begin
      if C.Osd_Config.Display_Port_Device = Device_Pos (Adaflight.OSD_Task.MSP)
        and then Integer (C.Osd_Config.Osd_Uart) /= SFM.No_Port
      then
         return SFM.Port_Id (C.Osd_Config.Osd_Uart);
      end if;
      for N of USART.Present_Set loop
         if (SFM.Function_Mask (Adaflight.Config_Fix.Serial_Options, Assigned, Board_UARTs (N))
             and SFM.Function_VTX_MSP) /= 0
         then
            return Board_UARTs (N);
         end if;
      end loop;
      return SFM.No_Port;
   end Display_Serial_Of;

   function Chip_Config (C : Adaflight.Config_Groups.Configuration) return Chip.Config is
     ((Clock_Config => C.Max7456_Config.Clock_Config, CS_Tag => C.Max7456_Config.Cs_Tag,
       SPI_Instance => C.Max7456_Config.Spi_Device, Pre_Init_OPU => C.Max7456_Config.Pre_Init_Opu));

   function Video (C : Adaflight.Config_Groups.Configuration) return Chip.Video_Profile is
     ((Video_System => C.Vcd_Profile.Video_System, H_Offset => C.Vcd_Profile.H_Offset,
       V_Offset => C.Vcd_Profile.V_Offset));

   function Display (C : Adaflight.Config_Groups.Configuration) return Chip_Port.Display_Profile is
     ((Col_Adjust       => C.Display_Port_Profile_Max7456.Col_Adjust,
       Row_Adjust       => C.Display_Port_Profile_Max7456.Row_Adjust,
       Invert           => C.Display_Port_Profile_Max7456.Invert,
       Black_Brightness => C.Display_Port_Profile_Max7456.Black_Brightness,
       White_Brightness => C.Display_Port_Profile_Max7456.White_Brightness));

   function Overclock (C : Adaflight.Config_Groups.Configuration) return Boolean is
     (C.System_Config.Cpu_Overclock /= 0);

   --  The driver's settings as the last start or configuration gave them.
   Chip_Settings    : Chip.Config;
   Video_Settings   : Chip.Video_Profile;
   Display_Settings : Chip_Port.Display_Profile;
   Overclocked      : Boolean := False;

   procedure Keep_Settings (C : Adaflight.Config_Groups.Configuration) is
   begin
      Chip_Settings := Chip_Config (C);
      Video_Settings := Video (C);
      Display_Settings := Display (C);
      Overclocked := Overclock (C);
      declare
         Assigned : constant SFM.Assignments := Adaflight.Config_Fix.Serial_Assignments (C);
      begin
         Display_Serial := Display_Serial_Of (C, Assigned);
         Display_On_UART := False;
         for N of USART.Present_Set loop
            if Board_UARTs (N) = Display_Serial then
               Display_On_UART := True;
               Display_UART.Which := N;
            end if;
            Device_UARTs (N) :=
              Board_UARTs (N) = Display_Serial
              or else (SFM.Function_Mask (Adaflight.Config_Fix.Serial_Options, Assigned, Board_UARTs (N))
                       and (SFM.Function_VTX_MSP or SFM.Function_Lidar)) /= 0;
         end loop;
      end;
   end Keep_Settings;

   --  The MSP display port on the stored profile, video system and canvas.
   procedure Start_MSP_Display (C : Adaflight.Config_Groups.Configuration) is
      P : Adaflight.Config_Groups.Display_Port_Profile_Record renames C.Display_Port_Profile_Msp;
   begin
      MSP_Profile :=
        (Font             => (P.Font_Selection (0), P.Font_Selection (1), P.Font_Selection (2), P.Font_Selection (3)),
         Use_Device_Blink => P.Use_Device_Blink /= 0,
         Row_Adjust       => P.Row_Adjust,
         Col_Adjust       => P.Col_Adjust);
      DPM.Init
        (MSP_Display,
         (if Natural (C.Vcd_Profile.Video_System) <= DPM.Video_System'Pos (DPM.Video_System'Last)
          then DPM.Video_System'Val (C.Vcd_Profile.Video_System) else DPM.Auto),
         MSP_Profile, C.Osd_Config.Canvas_Rows, C.Osd_Config.Canvas_Cols);
   end Start_MSP_Display;

   procedure Preinit (C : Adaflight.Config_Groups.Configuration) is
   begin
      Chip.Preinit (Dev, Chip_Config (C));
   end Preinit;

   --  Gives the chip the selected debug mode and shows the values it records under its own modes.
   procedure Link_Debug is
      Values : Adaflight.Debug.State renames Adaflight.STM32.Debug_Values.State;
   begin
      Chip_State.Debug_Mode := Byte (Values.Selected);
      if Adaflight.Debug.Selected (Values, Adaflight.Debug.MAX7456_Signal)
        or else Adaflight.Debug.Selected (Values, Adaflight.Debug.MAX7456_SPI_Clock)
      then
         Values.Data := Adaflight.Debug.Values (Chip_State.Debug);
      end if;
   end Link_Debug;

   procedure Init
     (C : in out Adaflight.Config_Groups.Configuration; Feature_OSD : Boolean; Disable_Feature : out Boolean)
   is
      HD_Video  : constant Byte := Byte (DPM.Video_System'Pos (DPM.HD));
      Setting   : constant Byte :=
        (if C.Vcd_Profile.Video_System = HD_Video then Device_Pos (Adaflight.OSD_Task.MSP)
         else C.Osd_Config.Display_Port_Device);
      Available : Boolean;
      Ready     : Boolean;
   begin
      Disable_Feature := False;
      Keep_Settings (C);
      if not Feature_OSD then
         return;
      end if;
      if Setting = Device_Pos (Adaflight.OSD_Task.Auto) or else Setting = Device_Pos (Adaflight.OSD_Task.MAX7456) then
         Link_Debug;
         Chip_Port.Init (Dev, Chip_State, Port, Chip_Config (C), Video (C), Display (C), Overclock (C), Available,
                         Ready);
         Link_Debug;
         if Available or else Setting = Device_Pos (Adaflight.OSD_Task.MAX7456) then
            Kind := Adaflight.OSD_Task.MAX7456;
            Present := Available;
         end if;
      end if;
      if Kind = Adaflight.OSD_Task.None
        and then (Setting = Device_Pos (Adaflight.OSD_Task.Auto) or else Setting = Device_Pos (Adaflight.OSD_Task.MSP))
      then
         Start_MSP_Display (C);
         Kind := Adaflight.OSD_Task.MSP;
         Present := True;
      end if;
      if Present and then Kind = Adaflight.OSD_Task.MSP then
         if MSP_Display.Rows > 0 and then MSP_Display.Cols > 0 then
            Adaflight.OSD_Canvas.Fit (C.Osd_Config, C.Osd_Element_Config, MSP_Display.Rows, MSP_Display.Cols);
         end if;
      elsif Present then
         Adaflight.OSD_Canvas.Fit (C.Osd_Config, C.Osd_Element_Config, Port.Rows, Port.Cols);
      end if;
      Disable_Feature := Kind = Adaflight.OSD_Task.None;
   end Init;

   function Device return Adaflight.OSD_Task.Device_Kind is (Kind);

   function Port_Present return Boolean is (Present);

   procedure Dimensions (Columns, Rows : out Interfaces.Unsigned_8) is
   begin
      if Present and then Kind = Adaflight.OSD_Task.MSP then
         Columns := MSP_Display.Cols;
         Rows := MSP_Display.Rows;
      else
         Columns := (if Present then Port.Cols else 0);
         Rows := (if Present then Port.Rows else 0);
      end if;
   end Dimensions;

   procedure Check_Ready (C : Adaflight.Config_Groups.Configuration; Armed : Boolean; Ready : out Boolean) is
   begin
      if not Present then
         Ready := False;
         return;
      end if;
      if Kind = Adaflight.OSD_Task.MSP then
         Ready := DPM.Is_Ready;
         return;
      end if;
      Link_Debug;
      Chip_Port.Check_Ready (Dev, Chip_State, Port, Chip_Config (C), Video (C), Display (C), Overclock (C), Armed,
                             Rescan => True, Ready => Ready);
      Link_Debug;
   end Check_Ready;

   function On_MSP return Boolean is (Present and then Kind = Adaflight.OSD_Task.MSP);

   procedure Menu_Grab is
   begin
      if On_MSP then
         if MSP_Display.Grab_Count < Interfaces.Integer_8'Last then
            Send_Heartbeat;
            Send_Clear;
            DPM.Grab (MSP_Display);
         end if;
      elsif Present and then Port.Grab_Count < Interfaces.Integer_8'Last then
         Chip_Port.Grab (Dev, Chip_State, Port, Display_Settings);
      end if;
   end Menu_Grab;

   procedure Menu_Release is
   begin
      if On_MSP then
         if MSP_Display.Grab_Count > Interfaces.Integer_8'First then
            Send_Release;
            DPM.Release (MSP_Display);
         end if;
      elsif Port.Grab_Count > Interfaces.Integer_8'First then
         Chip_Port.Release (Port);
      end if;
   end Menu_Release;

   function Grabbed return Boolean is
     (if On_MSP then DPM.Is_Grabbed (MSP_Display) else Port.Grab_Count > 0);

   function Screen_Synced return Boolean is (Drawn and then not Chip.DMA_In_Progress (Dev));

   procedure Menu_Clear is
   begin
      if On_MSP then
         Send_Clear;
         DPM.Clear (MSP_Display);
      elsif Present then
         Chip_Port.Clear_Screen (Dev, Chip_State, Port, Display_Settings);
      end if;
   end Menu_Clear;

   --  The MSP display port has no layers and no background.
   procedure Menu_Layer_Select (Layer : Natural) is
      Unused : Boolean;
   begin
      if not On_MSP then
         Chip.Layer_Select (Chip_State, Layer, Unused);
      end if;
   end Menu_Layer_Select;

   procedure Menu_Background (Kind : Natural) is
   begin
      if Present and then not On_MSP then
         Chip.Set_Background (Dev, Chip_State, Kind);
      end if;
   end Menu_Background;

   procedure Menu_Redraw (Armed : Boolean) is
   begin
      if On_MSP then
         Send_Draw;
      elsif Present then
         Link_Debug;
         Chip_Port.Redraw (Dev, Chip_State, Armed);
         Drawn := Drawn or else not Armed;
         Link_Debug;
      end if;
   end Menu_Redraw;

   procedure Menu_Heartbeat is
      Unused : Boolean;
   begin
      if On_MSP then
         Send_Heartbeat;
      elsif Present then
         Link_Debug;
         Chip_Port.Heartbeat (Dev, Chip_State, Unused);
         Link_Debug;
      end if;
   end Menu_Heartbeat;

   procedure Menu_Write (X, Y : Interfaces.Unsigned_8; Text : String; Cost : out Interfaces.Unsigned_32) is
      Data : Byte_Array (0 .. Text'Length - 1);
   begin
      Cost := 0;
      if On_MSP then
         declare
            D : DPM.Payload;
            L : Natural;
         begin
            DPM.Write_String (MSP_Profile.Font, X, Y, 0, Text, D, L);
            Push (D, L, Cost);
         end;
         return;
      end if;
      for I in Data'Range loop
         Data (I) := Byte (Character'Pos (Text (Text'First + I)));
      end loop;
      Chip_Port.Write_String (Chip_State, X, Y, Data);
   end Menu_Write;

   function Menu_Room return Interfaces.Unsigned_32 is
     (if On_MSP then Interfaces.Unsigned_32 (USART.Free (Display_UART.Which)) else Interfaces.Unsigned_32'Last);

   function Peripheral (N : USART.Number) return Boolean is (Device_UARTs (N));

   procedure Display_Port (On_UART : out Boolean; N : out USART.Number) is
   begin
      On_UART := Display_On_UART;
      N := Display_UART.Which;
   end Display_Port;

   procedure Set_Display_Line (Present : Boolean) is
   begin
      Display_Line := Present;
   end Set_Display_Line;

   function Font_Write_Taken return Boolean is
     (Present and then Kind = Adaflight.OSD_Task.MAX7456 and then Chip_State.Detected);

   procedure Write_Font (Address : Interfaces.Unsigned_16; Data : Adaflight.MSP_Font_In.Character_Data) is
      Bytes          : Chip_Port.Character_Data;
      Unused_Written : Boolean;
   begin
      for I in Data'Range loop
         Bytes (Bytes'First + I) := Data (I);
      end loop;
      Chip_Port.Write_Font_Character (Dev, Chip_State, Address, Bytes, Unused_Written);
   end Write_Font;

   use type Adaflight.OSD_Task.Task_State;
   use type Interfaces.Unsigned_16;

   Task_Data : Adaflight.OSD_Task.OSD;
   Visual_Beeper_On : Boolean := False;
   --  The waypoint capture's gesture and message.
   Capture          : Adaflight.Flight_Plan_Capture.Capture;
   --  The flown trail the map draws.
   Trail            : Adaflight.Nav_Trail.Trail;
   Context   : Adaflight.OSD_Task.Context;

   procedure Resume_Refresh is
   begin
      Task_Data.Page.Resume_Refresh_At := 0;
   end Resume_Refresh;

   procedure Take_Profiles (C : Adaflight.Config_Groups.Configuration) is
      Rate     : constant Natural := Natural'Min (3, Natural (C.System_Config.Active_Rate_Profile));
      PID      : constant Natural := Natural'Min (3, Natural (C.System_Config.Pid_Profile_Index));
      Bat      : constant Natural := Natural'Min (2, Natural (C.System_Config.Active_Battery_Profile));
      Min_Cell : constant Unsigned_16 := C.Battery_Profiles (Bat).Vbatmincellvoltage;
      Max_Cell : constant Unsigned_16 := C.Battery_Profiles (Bat).Vbatmaxcellvoltage;
   begin
      Context.Draw.Inputs.Min_Cell := Min_Cell;
      Context.Draw.Inputs.Max_Cell := (if Max_Cell = Min_Cell then Min_Cell + 1 else Max_Cell);
      Context.Spec_Settings := Adaflight.Config_Runtime.OSD_Spec_Settings_Of
        (C.Mixer_Config, C.Motor_Config, C.Control_Rate_Profiles (Rate), C.Pid_Profiles (PID),
         C.Battery_Profiles (Bat));
      if Context.Spec_Settings.Min_Cell = Context.Spec_Settings.Max_Cell then
         Context.Spec_Settings.Max_Cell := Context.Spec_Settings.Min_Cell + 1;
      end if;
   end Take_Profiles;

   procedure Configure (C : Adaflight.Config_Groups.Configuration; Version : String) is
      O : Adaflight.Config_Groups.Osd_Config_Record renames C.Osd_Config;
   begin
      Keep_Settings (C);
      Context.Device := Kind;
      Context.Background_Layer := False;
      Context.Device_Blink := Kind = Adaflight.OSD_Task.MSP and then MSP_Profile.Use_Device_Blink;
      Context.Rate_Hz := Adaflight.OSD_Task.Frame_Rate (Unsigned_16'Max (1, Unsigned_16'Min (60, O.Framerate_Hz)));
      Context.Show_Spec := O.Osd_Show_Spec_Prearm /= 0;
      Context.Version (1 .. Version'Length) := Version;
      Context.Version_Length := Version'Length;
      Context.Page_Settings :=
        Adaflight.Config_Runtime.OSD_Page_Settings_Of (O, C.Osd_Element_Config, False, Task_Data.Profile);
      Context.Profile_Index := O.Osd_Profile_Index;
      Context.Alarm_Settings := Adaflight.Config_Runtime.OSD_Alarm_Settings_Of (O, C.Gps_Rescue_Config);
      for I in Adaflight.OSD_Elements.Item loop
         Context.Positions (I) := C.Osd_Element_Config.Item_Pos (Adaflight.OSD_Elements.Item'Pos (I));
      end loop;
      Context.Draw.Settings :=
        Adaflight.Config_Runtime.OSD_Render_Settings_Of (O, C.Vtx_Settings_Config, C.Osd_Nav_Map_Config);
      Context.Draw.Warn_Settings := Adaflight.Config_Runtime.OSD_Warnings_Settings_Of (O);
      Context.Draw.Craft_Name_Messages := O.Osd_Craftname_Msgs /= 0;
      Context.Draw.Inputs.Rescue_Min_Sats := C.Gps_Rescue_Config.Min_Sats;
      Take_Profiles (C);
      Context.RTC_Variant := Adaflight.OSD_Elements.Variant (Context.Positions (Adaflight.OSD_Elements.RTC_Date_Time));
   end Configure;

   procedure Analyze_Again is
   begin
      Task_Data.Analysis_Due := True;
   end Analyze_Again;

   procedure Change_Profile (Index : Interfaces.Unsigned_8) is
   begin
      Adaflight.OSD_Task.Change_Profile (Task_Data, Context, Index);
   end Change_Profile;

   function Needs_Accelerometer return Boolean is
     (Context.Page_Settings.Enabled (Adaflight.OSD_Stats.Max_G_Force)
      or else Adaflight.OSD_Elements.Need_Accelerometer (Task_Data.Active));

   procedure Set_Visual_Beeper is
   begin
      Visual_Beeper_On := True;
   end Set_Visual_Beeper;

   procedure Suppress_Stats (Value : Boolean) is
   begin
      Task_Data.Page.Suppress_Stats := Value;
   end Suppress_Stats;

   procedure Set_Plan (Plan : Adaflight.Flight_Plan.Plan) is
      Nav : Adaflight.OSD_Nav_Map.Inputs renames Context.Draw.Inputs.Plan.Nav;
   begin
      Nav.Waypoint_Count := Interfaces.Unsigned_8 (Plan.Count);
      for I in Nav.Waypoints'Range loop
         Nav.Waypoints (I) :=
           (Kind => Plan.Waypoints (I).Kind, Latitude => Plan.Waypoints (I).Latitude,
            Longitude => Plan.Waypoints (I).Longitude, Altitude => Plan.Waypoints (I).Altitude);
      end loop;
   end Set_Plan;

   procedure Step_Trail (Now_Us : Interfaces.Unsigned_32; Armed : Boolean; GPS : Adaflight.STM32.GPS.Readings) is
      Bound : constant := 1.0e9;
      East  : Float;
      North : Float;
   begin
      Adaflight.Position_Estimator.Distance_2d
        (From => (Lat => GPS.Home.Lat, Lon => GPS.Home.Lon, Alt_Cm => GPS.Home.Alt_Cm),
         To => (Lat => GPS.Latitude, Lon => GPS.Longitude, Alt_Cm => GPS.Altitude_Cm), Cos_Lat => GPS.Cos_Lat,
         East => East, North => North);
      Adaflight.Nav_Trail.Update
        (Trail, Now_Us, Armed, GPS.Fix, GPS.Fix_Home, Float'Max (-Bound, Float'Min (Bound, East)),
         Float'Max (-Bound, Float'Min (Bound, North)));
      Context.Draw.Inputs.Plan.Nav.Trail_Count := Trail.Length;
      Context.Draw.Inputs.Plan.Nav.Trail := Trail.Points;
   end Step_Trail;

   procedure Step_Capture
     (Plan : in out Adaflight.Flight_Plan.Plan; Now_Us : Interfaces.Unsigned_32;
      Switch_Active, Channels_Valid, Plan_Active : Boolean; Where : Adaflight.Flight_Plan_Capture.Position) is
   begin
      Adaflight.Flight_Plan_Capture.Update (Capture, Plan, Now_Us, Switch_Active, Channels_Valid, Plan_Active, Where);
   end Step_Capture;

   function Task_Due (Now_Us : Unsigned_32) return Boolean is
      Due : Boolean;
   begin
      Adaflight.OSD_Task.Update_Check (Task_Data, Context, Now_Us, False, Due);
      return Due;
   end Task_Due;

   function Bytes_Of (T : Adaflight.OSD_Format.Text) return Byte_Array is
      B : Byte_Array (0 .. T.Length - 1);
   begin
      for I in B'Range loop
         B (I) := Byte (Character'Pos (T.Data (I + 1)));
      end loop;
      return B;
   end Bytes_Of;

   --  The task's display operations as MSP display port payloads. The port
   --  has no layers, background, logo or transactions, and a redraw draws
   --  the screen.
   procedure Execute_MSP (Result : Adaflight.OSD_Task.Ops) is
      use all type Adaflight.OSD_Task.Op_Kind;
      D : DPM.Payload;
      L : Natural;
   begin
      for K in 1 .. Result.Count loop
         declare
            Op : Adaflight.OSD_Task.Op renames Result.List (K);
         begin
            case Op.Kind is
               when Clear =>
                  Send_Clear;
                  DPM.Clear (MSP_Display);
               when Write =>
                  DPM.Write_String (MSP_Profile.Font, Op.X, Op.Y, Op.Attr, Op.Line.Data (1 .. Op.Line.Length), D, L);
                  Push (D, L);
               when Write_Logo_Characters =>
                  for Row in Adaflight.OSD_Page.Logo_Row loop
                     for Column in Adaflight.OSD_Page.Logo_Column loop
                        DPM.Write_Char
                          (MSP_Profile.Font, Op.X + Interfaces.Unsigned_8 (Column),
                           Op.Y + Interfaces.Unsigned_8 (Row), Op.Attr,
                           Adaflight.OSD_Page.Logo_Character (Row, Column), D, L);
                        Push (D, L);
                     end loop;
                  end loop;
               when Write_Sys =>
                  DPM.Write_Sys (Op.X, Op.Y, Op.Attr, D, L);
                  Push (D, L);
               when Heartbeat =>
                  Send_Heartbeat;
               when Redraw | Draw_Screen =>
                  Send_Draw;
               when Write_Logo | Select_Layer | Layer_Copy | Redraw_Background | Begin_Transaction
                  | Commit_Transaction =>
                  null;
            end case;
         end;
      end loop;
   end Execute_MSP;

   --  The task's display operations on the MAX7456. The chip has no system
   --  elements, background redraw or transactions, and the heartbeat and
   --  the draw ran before the state for its answers.
   procedure Execute (Result : Adaflight.OSD_Task.Ops; Armed : Boolean) is
      use all type Adaflight.OSD_Task.Op_Kind;
      Unused : Boolean;
   begin
      for K in 1 .. Result.Count loop
         declare
            Op : Adaflight.OSD_Task.Op renames Result.List (K);
         begin
            case Op.Kind is
               when Clear =>
                  Chip_Port.Clear_Screen (Dev, Chip_State, Port, Display_Settings);
               when Write =>
                  Chip_Port.Write_String (Chip_State, Op.X, Op.Y, Bytes_Of (Op.Line));
               when Write_Logo_Characters =>
                  for Row in Adaflight.OSD_Page.Logo_Row loop
                     for Column in Adaflight.OSD_Page.Logo_Column loop
                        Chip.Write_Char
                          (Chip_State, Op.X + Interfaces.Unsigned_8 (Column), Op.Y + Interfaces.Unsigned_8 (Row),
                           Byte (Character'Pos (Adaflight.OSD_Page.Logo_Character (Row, Column))));
                     end loop;
                  end loop;
               when Select_Layer =>
                  Chip.Layer_Select (Chip_State, Natural (Op.Attr), Unused);
               when Layer_Copy =>
                  Chip_Port.Port_Layer_Copy (Chip_State, 0, 1, Unused);
               when Redraw =>
                  Chip_Port.Redraw (Dev, Chip_State, Armed);
                  Drawn := Drawn or else not Armed;
               when Write_Logo | Write_Sys | Redraw_Background | Begin_Transaction | Commit_Transaction | Heartbeat
                  | Draw_Screen =>
                  null;
            end case;
         end;
      end loop;
   end Execute;

   function Visual_Beeper return Boolean is (Visual_Beeper_On);
   function Waypoint_Capture return Adaflight.Flight_Plan_Capture.Capture is (Capture);

   function Flight_Time_Us return Unsigned_32 is (Task_Data.Stats.Armed_Time_Us);

   function Counts_Flight_Time return Boolean is
      use type Adaflight.OSD_Task.Task_State;
   begin
      return Task_Data.State /= Adaflight.OSD_Task.Init;
   end Counts_Flight_Time;

   --  Follow-up of a rendered warnings line. A visual beeper mark shows once.
   --  Reading the capture message clears it once expired.
   procedure Take_Reports (R : Adaflight.OSD_Warnings.Reports) is
      Valid : Boolean;
   begin
      if R.Beeper_Shown then
         Visual_Beeper_On := False;
      end if;
      if R.Capture_Read then
         Adaflight.Flight_Plan_Capture.Read_Message (Capture, Context.Draw.Warn_Inputs.Now_Us, Valid);
      end if;
   end Take_Reports;

   package body Frames is
      --  Reads the records of a state and, for a draw, the groups of the
      --  element on turn. Menu grab and screen size come from this package.
      procedure Read_Step (State : Adaflight.OSD_Task.Task_State; Now_Us : Unsigned_32; Armed : Boolean) is
         use type Adaflight.OSD_Task.Input_Record;
         use type Adaflight.OSD_Render.Input_Group;
         use type Adaflight.OSD_Elements.Item;
      begin
         for R of Adaflight.OSD_Task.Records_Of (State) loop
            if R /= Adaflight.OSD_Task.None then
               Read_Record (R, Now_Us, Context);
            end if;
         end loop;
         Context.Page_Inputs.Armed := Armed;
         if State = Adaflight.OSD_Task.Draw_Element
           and then Adaflight.OSD_Draw.Has_Next (Task_Data.Cycle, Task_Data.Active)
         then
            declare
               Next : constant Adaflight.OSD_Elements.Item :=
                 Adaflight.OSD_Draw.Next_Item (Task_Data.Cycle, Task_Data.Active);
            begin
               for G of Adaflight.OSD_Render.Groups_Of (Next) loop
                  if G /= Adaflight.OSD_Render.None then
                     Read_Group (G, Context.Draw.Inputs);
                  end if;
               end loop;
               if Next = Adaflight.OSD_Elements.Warnings then
                  Read_Warnings (Context.Draw.Warn_Inputs);
               end if;
            end;
            Context.Draw.Inputs.Screen_Rows := Port.Rows;
            Context.Draw.Inputs.Screen_Cols := Port.Cols;
         end if;
      end Read_Step;

      procedure Run
        (Now_Us : Unsigned_32; Armed : Boolean; Craft_Name : in out Adaflight.Config_Groups.Bytes_17;
         Sched : in out Adaflight.Scheduler.State)
      is
         State     : constant Adaflight.OSD_Task.Task_State := Task_Data.State;
         Element   : constant Natural := Task_Data.Cycle.Active_Number;
         Start     : constant Unsigned_32 := Time.Micros;
         Answers   : Adaflight.OSD_Task.Display_Answers;
         Result    : Adaflight.OSD_Task.Ops with Suppress_Initialization;
         Draw_List : Adaflight.OSD_Draw.Ops with Suppress_Initialization;
         Timed     : Boolean;
         Ended     : Unsigned_32;
      begin
         Read_Step (State, Now_Us, Armed);
         --  The states that draw a background or an element show the name.
         if State in Adaflight.OSD_Task.Init | Adaflight.OSD_Task.Update_Canvas | Adaflight.OSD_Task.Draw_Element then
            for K in Task_Data.Craft'Range loop
               Task_Data.Craft (K) := Character'Val (Craft_Name (Craft_Name'First + K - Task_Data.Craft'First));
            end loop;
         end if;
         Answers.Grabbed := Grabbed;
         --  The MSP display port is always ready, never mid-transfer, and its
         --  heartbeat and draw go out as the task's operations.
         if not On_MSP then
            Link_Debug;
            case State is
               when Adaflight.OSD_Task.Init =>
                  Chip_Port.Check_Ready (Dev, Chip_State, Port, Chip_Settings, Video_Settings, Display_Settings,
                                         Overclocked, Armed, Rescan => False, Ready => Answers.Ready);
               when Adaflight.OSD_Task.Update_Heartbeat =>
                  Chip_Port.Heartbeat (Dev, Chip_State, Answers.Heartbeat_Taken);
               when Adaflight.OSD_Task.Transfer =>
                  Chip.Draw_Screen (Dev, Chip_State, Answers.More_To_Draw);
                  Drawn := not Answers.More_To_Draw;
               when others =>
                  null;
            end case;
         end if;
         Adaflight.OSD_Task.Update
           (Task_Data, Context, Now_Us, Time.Micros, Answers, Sched, Draw_List, Result, Timed);
         Take_Reports (Result.Reported);
         if State = Adaflight.OSD_Task.Draw_Element and then Context.Draw.Craft_Name_Messages then
            for K in Craft_Name'Range loop
               Craft_Name (K) := Character'Pos (Task_Data.Craft (Task_Data.Craft'First + K - Craft_Name'First));
            end loop;
         end if;
         if On_MSP then
            Execute_MSP (Result);
         else
            Link_Debug;
            Execute (Result, Armed);
            Link_Debug;
         end if;
         if Timed then
            Ended := Time.Micros;
            Adaflight.OSD_Task.Record_Times
              (Task_Data, State, Element, Draw_Us => Ended - Start, Step_Us => Ended - Now_Us, Sched => Sched);
         end if;
      end Run;

      procedure Warning
        (Line     : out Adaflight.OSD_Warnings.Text; Blinking : out Boolean;
         Severity : out Adaflight.OSD_Warnings.Severity)
      is
         Reported : Adaflight.OSD_Warnings.Reports;
      begin
         Read_Warnings (Context.Draw.Warn_Inputs);
         Adaflight.OSD_Warnings.Render
           (Task_Data.Warnings, Context.Draw.Warn_Settings, Context.Draw.Warn_Inputs, Line, Blinking, Severity,
            Reported);
         Take_Reports (Reported);
      end Warning;
   end Frames;
end Adaflight.STM32.OSD;
