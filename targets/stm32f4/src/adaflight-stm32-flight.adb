with Interfaces; use Interfaces;
with Adaflight.Acc_Inflight;
with Adaflight.Accelerometer;
with Adaflight.Adjustments;
with Adaflight.Altitude_Control;
with Adaflight.Altitude_Hold;
with Adaflight.Arming;
with Adaflight.Arming_Beeps;
with Adaflight.Attitude;
with Adaflight.Axes;
with Adaflight.Barometer_Task;
with Adaflight.Battery;
with Adaflight.Beeper;
with Adaflight.Blackbox;
with Adaflight.Blackbox_Header;
with Adaflight.Blackbox_Info;
with Adaflight.Board;
with Adaflight.Compass_Detect;
with Adaflight.Baro_Detect;
with Adaflight.RX_Bind;
with Adaflight.STM32.Build_Stamp;
with Adaflight.STM32.HoTT;
with Adaflight.STM32.Limits;
with Adaflight.STM32.Status_LED;
with Adaflight.STM32.Timers;
with Adaflight.Timer_Tables;
with Adaflight.Build_Features;
with Adaflight.Build_Options;
with Adaflight.Board_Info;
with Adaflight.Bytes;
with Adaflight.Clock;
with Adaflight.CLI_Resources;
with Adaflight.Config_Codec;
with Adaflight.Config_Fix;
with Adaflight.MSP_Allocation;
with Adaflight.DShot;
with Adaflight.DShot_Bitbang;
with Adaflight.DShot_Command;
with Adaflight.Dyn_Notch;
with Adaflight.LED_Strip;
with Adaflight.LTM_Telemetry;
with Adaflight.Dashboard;
with Adaflight.STM32.Dashboard;
with Adaflight.MAVLink;
with Adaflight.MAVLink_Commands;
with Adaflight.MAVLink_Mission;
with Adaflight.MAVLink_Telemetry;
with Adaflight.Maths;
with Adaflight.Plan_Build;
with Adaflight.Position_Control;
with Adaflight.Position_Estimator;
with Adaflight.Position_Hold;
with Adaflight.Position_Nav;
with Adaflight.ESC_Sensor;
with Adaflight.Config_Groups;
with Adaflight.Config_Reset;
with Adaflight.Config_Runtime;
with Adaflight.Config_Store;
with Adaflight.Core_Loop;
with Adaflight.CRSF_Display_Port;
with Adaflight.CRSF_Telemetry;
with Adaflight.Failsafe;
with Adaflight.FrSky_Hub_Telemetry;
with Adaflight.GHST_Telemetry;
with Adaflight.IBus_Telemetry;
with Adaflight.Jeti_Telemetry;
with Adaflight.FAT;
with Adaflight.Flash_Device;
with Adaflight.Dispatch;
with Adaflight.Dispatch_Targets;
with Adaflight.Flight_Plan;
with Adaflight.Flight_Plan_Nav;
with Adaflight.Flight_Stats;
with Adaflight.Gimbal_Control;
with Adaflight.Gyro_Filters;
with Adaflight.Gyro_Selection;
with Adaflight.Internal_ADC;
with Adaflight.Mixer;
with Adaflight.Mixer_Init;
with Adaflight.MSP_Common_Out;
with Adaflight.MSP_Control_In;
with Adaflight.MSP_Runtime_In;
with Adaflight.MSP_Text_Out;
with Adaflight.MSP_Tuning_Out;
with Adaflight.MSP_Views;
with Adaflight.MSP_Box;
with Adaflight.MSP_Hardware_Out;
with Adaflight.MSP_Motor_In;
with Adaflight.Modes;
with Adaflight.RC_Stats;
with Adaflight.Camera_Control;
with Adaflight.Compass;
with Adaflight.MSP_Out;
with Adaflight.MSP_Port;
with Adaflight.VTX_MSP;
with Adaflight.Wing_Launch;
with Adaflight.MSP_Processor;
with Adaflight.PID_Config;
with Adaflight.PID_Debug;
with Adaflight.PID_Profile;
with Adaflight.Rates;
with Adaflight.Pins;
with Adaflight.RTC;
with Adaflight.PID_Controller;
with Adaflight.RC_Command;
with Adaflight.Receiver;
with Adaflight.RPM_Filter;
with Adaflight.RunCam_Device;
with Adaflight.RX_Task;
with Adaflight.USB_Joystick;
with Adaflight.Scheduler;
with Adaflight.Serial_Feature_Map;
with Adaflight.Servo_Mixer;
with Adaflight.Step_Times;
with Adaflight.STM32.ADC;
with Adaflight.STM32.Baro;
with Adaflight.STM32.Camera_Control;
with Adaflight.STM32.Clocks;
with Adaflight.STM32.Pitot;
with Adaflight.STM32.Compass;
with Adaflight.STM32.MT;
with Adaflight.STM32.Optical_Flow;
with Adaflight.STM32.I2C;
with Adaflight.STM32.Blackbox;
with Adaflight.STM32.Console;
with Adaflight.STM32.Control;
with Adaflight.STM32.DShot_Output;
with Adaflight.STM32.ESC_Sensor;
with Adaflight.STM32.ESC_Serial;
with Adaflight.STM32.Failure_Flashes;
with Adaflight.STM32.Flash;
with Adaflight.STM32.Flash_Chip;
with Adaflight.STM32.GPIO;
with Adaflight.STM32.FrSky_Hub;
with Adaflight.STM32.IBus;
with Adaflight.STM32.LED_Strip;
with Adaflight.STM32.LTM;
with Adaflight.STM32.SmartPort;
with Adaflight.STM32.MAVLink;
with Adaflight.STM32.Gimbal;
with Adaflight.STM32.GPS;
with Adaflight.GPS_Frames;
with Adaflight.GPS_Lap_Timer;
with Adaflight.GPS_Link;
with Adaflight.GPS_Rescue;
with Adaflight.STM32.Mass_Storage_Mode;
with Adaflight.STM32.MCU;
with Adaflight.STM32.Memory;
with Adaflight.STM32.Motors;
with Adaflight.STM32.Gyro;
with Adaflight.STM32.Gyro_Clock;
with Adaflight.STM32.Pilot;
with Adaflight.STM32.Four_Way;
with Adaflight.STM32.Passthrough;
with Adaflight.STM32.PINIO;
with Adaflight.STM32.Radio;
with Adaflight.STM32.Rangefinder;
with Adaflight.STM32.RunCam;
with Adaflight.STM32.RTC;
with Adaflight.STM32.RX_SPI;
with Adaflight.STM32.SD;
with Adaflight.SD_Card_Types;
with Adaflight.SmartAudio;
with Adaflight.SmartPort_Telemetry;
with Adaflight.Debug;
with Adaflight.Loop_Debug;
with Adaflight.Power_Debug;
with Adaflight.IMU_Debug;
with Adaflight.Gyro_Calibration_End;
with Adaflight.Gyro_Debug;
with Adaflight.Position_Debug;
with Adaflight.Sensor_Debug;
with Adaflight.Autopilot_Debug;
with Adaflight.HoTT_Telemetry;
with Adaflight.MSP_Flash_Read;
with Adaflight.STM32.Debug_Values;
with Adaflight.Receiver_Debug;
with Adaflight.SRXL_Telemetry;
with Adaflight.STM32.Sound;
with Adaflight.STM32.Serial;
with Adaflight.STM32.Platform;
with Adaflight.STM32.SPI;
with Adaflight.STM32.SPI.Streams;
with Adaflight.STM32.USB;
with Adaflight.STM32.VTX;
with Adaflight.MSP_OSD_Out;
with Adaflight.OSD_Element_List;
with Adaflight.OSD_Elements;
with Adaflight.OSD_Format;
with Adaflight.OSD_Page;
with Adaflight.OSD_Stats;
with Adaflight.OSD_Task;
with Adaflight.OSD_Render;
with Adaflight.OSD_Warnings;
with Adaflight.STM32.Menu;
with Adaflight.STM32.OSD;
with Adaflight.STM32.OSD_Custom_Text;
with Adaflight.STM32.Soft_Serial;
with Adaflight.STM32.Time;
with Adaflight.STM32.Transponder;
with Adaflight.STM32.USART;
with Adaflight.Stream_Buffers;
with Adaflight.Task_Functions;
with Adaflight.Task_Init;
with Adaflight.STM32.Stack_Check;
with Adaflight.Vectors;
with Adaflight.Warning_LED;
package body Adaflight.STM32.Flight is
   package CLI renames Adaflight.STM32.Console.CLI;
   package Terminal renames Adaflight.STM32.Console.Terminal;
   package MSP renames Adaflight.MSP_Processor;
   package Common renames Adaflight.MSP_Common_Out;
   package Scheduler renames Adaflight.Scheduler;
   use type MSP.Result;
   use type MSP.Passthrough_Kind;
   use type Adaflight.MSP_Port.Event;
   use type Scheduler.Task_Id;
   use type Adaflight.STM32.Gyro.Read_Mode;

   Baud       : constant := 115_200;
   --  The pitot hardware values of the detected sensor reply: none found, or
   --  the MS4525, the one pitot the board reads.
   Pitot_None   : constant := 1;
   Pitot_MS4525 : constant := 2;
   UART1_Id   : constant Adaflight.Serial_Feature_Map.Port_Id := 51;
   VCP_Id     : constant Adaflight.Serial_Feature_Map.Port_Id := 20;

   --  The identity the configurator reads: the firmware variant, the version
   --  as a year, month and patch with its text.
   Variant       : constant Common.Four_Letters := "ADFL";
   Version_Year  : constant := 2026;
   Version_Month : constant := 10;
   Version_Patch : constant := 0;
   Version_Text  : constant String := "0.1.0";

   UID : constant Adaflight.STM32.MCU.Identifier := Adaflight.STM32.MCU.UID;

   --  The failure codes the LED flashes: a missing gyro, a configuration
   --  store that could not be written, and a gyro whose initialization read
   --  failed.
   Failure_Missing_Acc          : constant := Adaflight.STM32.Failure_Flashes.Missing_Acc;
   Failure_Config_Store_Failure : constant := Adaflight.STM32.Failure_Flashes.Config_Store_Failure;
   Failure_Gyro_Init_Failed     : constant := Adaflight.STM32.Failure_Flashes.Gyro_Init_Failed;

   --  The board identifier a stored configuration must name.
   Board_Identifier : constant String := Adaflight.STM32.Memory.Board_Identifier;

   --  The scheduler starts after the data ready interrupts of the gyro's
   --  start have passed the layer's detection count.
   First_Read_Delay_Ms : constant := 250;

   --  The platform's floor on a rescheduled period.
   Delay_Limit_Us : constant Scheduler.Delay_Limit := 10;

   --  The warning LED the arming status drives.
   Warning  : Adaflight.Warning_LED.State;
   --  The defaults of the board's hardware, which every reset of the
   --  configuration takes.
   --  The board's timer pin map as the configuration's timer entries: the
   --  pin's tag, its timer occurrence and its DMA option at the map's index.
   function Timer_Defaults return Adaflight.Config_Groups.Timer_Io_Config_Record_List_21 is
      List : Adaflight.Config_Groups.Timer_Io_Config_Record_List_21 := (others => (0, 0, 0));
   begin
      for E of Adaflight.Board.Timer_Map loop
         if E.Index in List'Range then
            List (E.Index) := (Io_Tag => Unsigned_8 (Adaflight.Pins.Tag_Of (E.P)), Index => Unsigned_8 (E.Timer_Option),
                               Dmaopt => Integer_8 (E.DMA_Option));
         end if;
      end loop;
      return List;
   end Timer_Defaults;

   Board_Hardware : constant Adaflight.Board_Info.Hardware_Defaults :=
     (Vbat             =>
        (Adaflight.Board.ADC_VBAT_Tag /= 0, Adaflight.Board.ADC_VBAT_Tag, Adaflight.Board.ADC_VBAT_Device),
      Current          =>
        (Adaflight.Board.ADC_CURR_Tag /= 0, Adaflight.Board.ADC_CURR_Tag, Adaflight.Board.ADC_CURR_Device),
      RSSI             =>
        (Adaflight.Board.ADC_RSSI_Tag /= 0, Adaflight.Board.ADC_RSSI_Tag, Adaflight.Board.ADC_RSSI_Device),
      External1        =>
        (Adaflight.Board.ADC_External1_Tag /= 0, Adaflight.Board.ADC_External1_Tag,
         Adaflight.Board.ADC_External1_Device),
      Beeper_Tag       => Adaflight.Board.Beeper_Tag,
      Beeper_Inverted  => Adaflight.Board.Beeper_Inverted,
      Beeper_Frequency => Adaflight.Board.Beeper_PWM_Hz,
      Voltage_Source   => Adaflight.Board.Default_Voltage_Meter_Source,
      Current_Source   => Adaflight.Board.Default_Current_Meter_Source,
      Voltage_Scale    => Adaflight.Board.Default_Voltage_Meter_Scale,
      Current_Scale    => Adaflight.Board.Default_Current_Meter_Scale,
      OSD_CS_Tag       => Adaflight.Board.MAX7456_CS_Tag,
      OSD_SPI_Device   => Adaflight.Board.MAX7456_SPI_Device,
      SD_SPI_Device    => Adaflight.Board.SDCARD_SPI_Device,
      SD_Mode          => Adaflight.Board.SDCARD_Mode,
      SD_CS_Tag        => Adaflight.Board.SDCARD_CS_Tag,
      SD_Detect_Tag    => Adaflight.Board.SDCARD_Detect_Tag,
      SD_Detect_Low    => Adaflight.Board.SDCARD_Detect_Low,
      Flash_SPI_Device => Adaflight.Board.FLASH_SPI_Device,
      Flash_CS_Tag     => Adaflight.Board.FLASH_CS_Tag,
      Gyros            =>
        (0      =>
           (SPI_Device   => (if Adaflight.Board.Gyro_SPI then Adaflight.Board.Gyro_1_SPI_Device else 0),
            CS_Tag       => Adaflight.Board.Gyro_1_CS_Tag,
            EXTI_Tag     => Adaflight.Board.Gyro_1_EXTI_Tag,
            Clkin_Tag    => Adaflight.Board.Gyro_Clkin_Tag,
            Align        => Adaflight.Board.Gyro_1_Align,
            Custom_Align =>
              (Adaflight.Board.Gyro_1_Align_Roll, Adaflight.Board.Gyro_1_Align_Pitch,
               Adaflight.Board.Gyro_1_Align_Yaw)),
         1      =>
           (SPI_Device   => (if Adaflight.Board.Gyro_SPI then Adaflight.Board.Gyro_2_SPI_Device else 0),
            CS_Tag       => Adaflight.Board.Gyro_2_CS_Tag,
            EXTI_Tag     => Adaflight.Board.Gyro_2_EXTI_Tag,
            Clkin_Tag    => Adaflight.Board.Gyro_2_Clkin_Tag,
            Align        => Adaflight.Board.Gyro_2_Align,
            Custom_Align =>
              (Adaflight.Board.Gyro_2_Align_Roll, Adaflight.Board.Gyro_2_Align_Pitch,
               Adaflight.Board.Gyro_2_Align_Yaw))),
      Gyros_Enabled    => Adaflight.Board.Default_Gyros_Enabled,
      VTX_CS_Tag       => Adaflight.Board.VTX_CS_Tag,
      VTX_Power_Tag    => Adaflight.Board.VTX_Power_Tag,
      VTX_Clock_Tag    => Adaflight.Board.VTX_Clock_Tag,
      VTX_Data_Tag     => Adaflight.Board.VTX_Data_Tag,
      VTX_SPI_Device   => Adaflight.Board.VTX_SPI_Device,
      Baro_Bus_Type    => (if Adaflight.Board.Baro_SPI_Device /= 0 then 2
                           elsif Adaflight.Board.Baro_I2C_Device /= 0 then 1 else 0),
      Baro_I2C_Device  => (if Adaflight.Board.Baro_SPI_Device /= 0 then 0 else Adaflight.Board.Baro_I2C_Device),
      Baro_I2C_Address => 0,
      Baro_SPI_Device  => Adaflight.Board.Baro_SPI_Device,
      Baro_CS_Tag      => (if Adaflight.Board.Baro_SPI_Device /= 0 then Adaflight.Board.Baro_CS_Tag else 0),
      Baro_EOC_Tag     => Adaflight.Board.Baro_EOC_Tag,
      Baro_XCLR_Tag    => Adaflight.Board.Baro_XCLR_Tag,
      Baro_Hardware    => (if Adaflight.Board.Baro_SPI_Device /= 0 or else Adaflight.Board.Baro_I2C_Device /= 0
                           then 0 else 1),
      Mag_Bus_Type     => (if Adaflight.Board.Mag_SPI_Device /= 0 then 2 else 1),
      Mag_I2C_Device   => Adaflight.Board.Mag_I2C_Device,
      Mag_I2C_Address  => 0,
      Mag_SPI_Device   => Adaflight.Board.Mag_SPI_Device,
      Mag_CS_Tag       => Adaflight.Board.Mag_CS_Tag,
      Mag_EXTI_Tag     => Adaflight.Board.Mag_EXTI_Tag,
      Mag_Align        => Adaflight.Board.Mag_Align,
      Blackbox_Device  => Adaflight.Board.Default_Blackbox_Device,
      PINIO_Tags       => (Adaflight.Board.PINIO1_Tag, Adaflight.Board.PINIO2_Tag, Adaflight.Board.PINIO3_Tag,
                           Adaflight.Board.PINIO4_Tag),
      PINIO_Configs    => (Adaflight.Board.PINIO1_Config, Adaflight.Board.PINIO2_Config,
                           Adaflight.Board.PINIO3_Config, Adaflight.Board.PINIO4_Config),
      PINIO_Boxes      => (Adaflight.Board.PINIO1_Box, Adaflight.Board.PINIO2_Box, Adaflight.Board.PINIO3_Box,
                           Adaflight.Board.PINIO4_Box),
      Motor_Tags       => (Adaflight.Board.MOTOR1_Tag, Adaflight.Board.MOTOR2_Tag, Adaflight.Board.MOTOR3_Tag,
                           Adaflight.Board.MOTOR4_Tag, Adaflight.Board.MOTOR5_Tag, Adaflight.Board.MOTOR6_Tag,
                           Adaflight.Board.MOTOR7_Tag, Adaflight.Board.MOTOR8_Tag),
      LED_Strip_Tag    => Adaflight.Board.LED_Strip_Tag,
      PPM_Tag          => Adaflight.Board.PPM_Tag,
      PWM_Tags         => (Adaflight.Board.PWM1_Tag, Adaflight.Board.PWM2_Tag, Adaflight.Board.PWM3_Tag,
                           Adaflight.Board.PWM4_Tag),
      MSP_First_Port        => Adaflight.MSP_Allocation.USB_VCP_Port,
      MSP_UART              => Adaflight.Board.MSP_UART,
      MSP_Other_UART        => Adaflight.Board.Use_MSP_UART,
      MSP_Display_Port_UART => Adaflight.Board.MSP_Display_Port_UART,
      RX_UART               => Adaflight.Board.Serial_RX_UART,
      RX_Provider           => Adaflight.Board.Serial_RX_Provider,
      GPS_UART              => Adaflight.Board.GPS_UART,
      ESC_Sensor_UART       => Adaflight.Board.ESC_Sensor_UART,
      VTX_UART              => Adaflight.Board.VTX_UART,
      VTX_Type              => Adaflight.Board.VTX_Type,
      Features              =>
        Adaflight.Config_Fix.Feature_Airmode or Adaflight.Config_Fix.Feature_Anti_Gravity
        or Adaflight.Board.Default_RX_Feature or Adaflight.Board.Default_Features,
      Timer_Map             => Timer_Defaults,
      Camera_Control_Tag    => Adaflight.Board.Camera_Control_Tag,
      RX_SPI_Protocol       => Adaflight.Board.RX_SPI_Default_Protocol,
      RX_SPI_Bus            => Adaflight.Board.RX_SPI_Device,
      RX_SPI_CS_Tag         => Adaflight.Board.RX_SPI_CS_Tag,
      RX_SPI_EXTI_Tag       => Adaflight.Board.RX_SPI_EXTI_Tag,
      RX_SPI_Bind_Tag       => Adaflight.Board.RX_SPI_Bind_Tag,
      RX_SPI_LED_Tag        => Adaflight.Board.RX_SPI_LED_Tag,
      RX_SPI_LED_Inverted   => Adaflight.Board.RX_SPI_LED_Inverted,
      ELRS_Reset_Tag        => Adaflight.Board.ELRS_Reset_Tag,
      ELRS_Busy_Tag         => Adaflight.Board.ELRS_Busy_Tag,
      CC2500_Chip_Detect    => Adaflight.Board.CC2500_Chip_Detection,
      CC2500_TX_En_Tag      => Adaflight.Board.CC2500_TX_En_Tag,
      CC2500_LNA_En_Tag     => Adaflight.Board.CC2500_LNA_En_Tag,
      CC2500_Ant_Sel_Tag    => Adaflight.Board.CC2500_Ant_Sel_Tag,
      ADC_Device            => Adaflight.Board.ADC_Device,
      ADC_DMA_Options       => (Adaflight.Board.ADC1_DMA_Option, Adaflight.Board.ADC2_DMA_Option,
                                Adaflight.Board.ADC3_DMA_Option),
      Voltage_Divider       => Adaflight.Board.Default_Voltage_Meter_Divider,
      Voltage_Multiplier    => Adaflight.Board.Default_Voltage_Meter_Multiplier,
      Current_Offset        => Adaflight.Board.Default_Current_Meter_Offset,
      I2C_Pins              =>
        ((Adaflight.Board.I2C1_SCL_Tag, Adaflight.Board.I2C1_SDA_Tag),
         (Adaflight.Board.I2C2_SCL_Tag, Adaflight.Board.I2C2_SDA_Tag),
         (Adaflight.Board.I2C3_SCL_Tag, Adaflight.Board.I2C3_SDA_Tag)),
      Serial_Pins           =>
        (Io_Tag_Tx       =>
           (Adaflight.Board.UART1_TX_Tag, Adaflight.Board.UART2_TX_Tag, Adaflight.Board.UART3_TX_Tag,
            Adaflight.Board.UART4_TX_Tag, Adaflight.Board.UART5_TX_Tag, Adaflight.Board.UART6_TX_Tag, others => 0),
         Io_Tag_Rx       =>
           (Adaflight.Board.UART1_RX_Tag, Adaflight.Board.UART2_RX_Tag, Adaflight.Board.UART3_RX_Tag,
            Adaflight.Board.UART4_RX_Tag, Adaflight.Board.UART5_RX_Tag, Adaflight.Board.UART6_RX_Tag, others => 0),
         Io_Tag_Inverter =>
           (Adaflight.Board.Inverter_UART1_Tag, Adaflight.Board.Inverter_UART2_Tag,
            Adaflight.Board.Inverter_UART3_Tag, Adaflight.Board.Inverter_UART4_Tag,
            Adaflight.Board.Inverter_UART5_Tag, Adaflight.Board.Inverter_UART6_Tag)),
      SPI_Pins              =>
        ((Adaflight.Board.SPI1_SCK_Tag, Adaflight.Board.SPI1_SDI_Tag, Adaflight.Board.SPI1_SDO_Tag,
          Adaflight.Board.SPI1_TX_DMA_Option, Adaflight.Board.SPI1_RX_DMA_Option),
         (Adaflight.Board.SPI2_SCK_Tag, Adaflight.Board.SPI2_SDI_Tag, Adaflight.Board.SPI2_SDO_Tag,
          Adaflight.Board.SPI2_TX_DMA_Option, Adaflight.Board.SPI2_RX_DMA_Option),
         (Adaflight.Board.SPI3_SCK_Tag, Adaflight.Board.SPI3_SDI_Tag, Adaflight.Board.SPI3_SDO_Tag,
          Adaflight.Board.SPI3_TX_DMA_Option, Adaflight.Board.SPI3_RX_DMA_Option)),
      ESC_Serial_Tag        => Adaflight.Board.ESC_Serial_Tag,
      LED0_Tag              => Adaflight.Board.LED0_Tag,
      LED1_Tag              => Adaflight.Board.LED1_Tag,
      LED2_Tag              => Adaflight.Board.LED2_Tag,
      LED_Inversion         => Adaflight.Board.LED_Inversion,
      Align_Roll            => Adaflight.Board.Default_Align_Roll,
      Align_Pitch           => Adaflight.Board.Default_Align_Pitch,
      Align_Yaw             => Adaflight.Board.Default_Align_Yaw,
      Mixer                 => Adaflight.Board.Default_Mixer,
      Yaw_Motors_Reversed   => Adaflight.Board.Yaw_Motors_Reversed,
      Motor_Protocol        => Adaflight.Board.Default_Motor_Protocol,
      DShot_Burst           => Adaflight.Board.Default_DShot_Burst,
      DShot_Telemetry       => Adaflight.Board.Default_DShot_Telemetry,
      DShot_Bitbang         => Adaflight.Board.Default_DShot_Bitbang,
      PID_Denom             =>
        Unsigned_8'Max (Adaflight.Board.Default_PID_Process_Denom, Adaflight.STM32.Clocks.PID_Denom_Floor));

   --  The gyros the board reads.
   Gyro_Count : constant Positive := Adaflight.Board.Gyro_Count;

   --  The features the image supports, by the parts it has.
   Board_Features : constant Unsigned_32 :=
     Adaflight.Config_Fix.Features_Of
       ((Servos       => Adaflight.Build_Features.Servos,
         Soft_Serial  => Adaflight.Build_Features.Soft_Serial,
         GPS          => Adaflight.Build_Features.GPS,
         Optical_Flow => Adaflight.Build_Features.Optical_Flow,
         Rangefinder  => Adaflight.Build_Features.Rangefinder,
         LED_Strip    => Adaflight.Build_Features.LED_Strip,
         Dashboard    => Adaflight.Build_Features.Dashboard,
         Transponder  => Adaflight.Build_Features.Transponder,
         SPI_Receiver => Adaflight.Build_Features.SPI_Receiver,
         UDP_Receiver => Adaflight.STM32.MCU.UDP_Receiver_Available));

   Board    : CLI.Board_State := (Hardware => Board_Hardware, others => <>);
   Config   : Adaflight.Config_Groups.Configuration :=
     Adaflight.Config_Reset.Reset (Board, Adaflight.Build_Features.Wing, Gyro_Count);
   --  A simulator's accelerometer counts as calibrated.
   function Acc_Has_Been_Calibrated return Boolean is
     (Adaflight.STM32.MCU.Simulated or else Config.Accelerometer_Config.Acc_Zero (3) /= 0);
   --  The accelerometer's zero offsets the configuration stores.
   function Stored_Acc_Zero return Adaflight.Accelerometer.Zero_Offsets is
     ((Adaflight.Vectors.X => Integer (Config.Accelerometer_Config.Acc_Zero (0)),
       Adaflight.Vectors.Y => Integer (Config.Accelerometer_Config.Acc_Zero (1)),
       Adaflight.Vectors.Z => Integer (Config.Accelerometer_Config.Acc_Zero (2))));
   --  The scheduler's state lives in the core coupled memory too. Its init
   --  sets all of it.
   Sched    : Scheduler.State;
   pragma Linker_Section (Sched, ".bss.ccm");
   Session  : Terminal.Session;
   Into     : CLI.Output;
   Changes  : CLI.Effects;
   --  The board's serial ports by identifier: the USB virtual serial port,
   --  then the UARTs the board has in order and the two software serial
   --  ports of a build with them, which need their feature and a pin to
   --  be available.
   function Board_Ports return CLI.Port_List is
      Set   : constant Adaflight.STM32.USART.Number_List := Adaflight.STM32.USART.UART_Set;
      Soft  : constant Natural :=
        (if Adaflight.Build_Features.Soft_Serial then Adaflight.STM32.Soft_Serial.Port_Count else 0);
      Ports : CLI.Port_List (1 .. Set'Length + 1 + Soft) := (others => VCP_Id);
   begin
      for I in Set'Range loop
         Ports (I + 1) := Adaflight.STM32.USART.Identifier (Set (I));
      end loop;
      for N in 1 .. Soft loop
         Ports (Set'Length + 1 + N) := Adaflight.Serial_Feature_Map.Soft_Serial_1 + N - 1;
      end loop;
      return Ports;
   end Board_Ports;
   Ports    : constant CLI.Port_List := Board_Ports;
   Input    : Adaflight.Bytes.Byte_Array (0 .. 63);
   Count    : Natural;
   Now_Ms   : Unsigned_32;
   Links    : Adaflight.MSP_Control_In.Link_State;
   --  The ports that serve the MSP and the command line, as the MSP
   --  allocation opens them after the other serial functions, each with its
   --  serial line, its rate and duplex, its MSP framing, its bytes waiting and
   --  its reply port. The command line runs on the one it was entered from.
   subtype MSP_Line is Positive range 1 .. Adaflight.MSP_Allocation.Max_Ports;
   Line_Count  : Natural range 0 .. Adaflight.MSP_Allocation.Max_Ports := 0;
   Line_Serial : array (MSP_Line) of Adaflight.STM32.Serial.Line := (others => Adaflight.STM32.Serial.VCP);
   Line_Rate   : array (MSP_Line) of Positive := (others => Baud);
   Line_Half   : array (MSP_Line) of Boolean := (others => False);
   --  The numbers the reference gives its MSP links: one more at each opening
   --  of a line, and the telemetry link's after the lines at start-up while
   --  the telemetry feature is on.
   Line_Descriptor      : array (MSP_Line) of Interfaces.Integer_8 := (others => -1);
   Next_Descriptor      : Interfaces.Integer_8 := 0;
   Telemetry_Descriptor : Interfaces.Integer_8 := -1;
   type Line_State is record
      Port    : Adaflight.MSP_Port.Port;
      Pending : Adaflight.Bytes.Byte_Array (0 .. 255) := (others => 0);
      Waiting : Natural := 0;
   end record;
   Lines    : array (MSP_Line) of Line_State;
   Replies  : array (MSP_Line) of Adaflight.STM32.Serial.Port;
   CLI_Line : MSP_Line := 1;
   use type Adaflight.STM32.Serial.Line;

   --  A serial line's port identifier.
   function Line_Id (S : Adaflight.STM32.Serial.Line) return Adaflight.Serial_Feature_Map.Port_Id is
     (if S = Adaflight.STM32.Serial.VCP then VCP_Id else 50 + Adaflight.STM32.Serial.Line'Pos (S));

   --  The serial line of one of the board's port identifiers.
   function Line_Of (Id : Adaflight.Serial_Feature_Map.Port_Id) return Adaflight.STM32.Serial.Line is
     (if Id in 51 .. 56 then Adaflight.STM32.Serial.Line'Val (Id - 50) else Adaflight.STM32.Serial.VCP);

   --  A serial line's UART, UART1 for the USB port, which has none.
   function UART_Of (S : Adaflight.STM32.Serial.Line) return Adaflight.STM32.USART.Number is
     (if S = Adaflight.STM32.Serial.VCP then Adaflight.STM32.USART.UART1
      else Adaflight.STM32.USART.Number'Val (Adaflight.STM32.Serial.Line'Pos (S) - 1));

   --  Whether one of the board's ports can open: a UART and a software serial port need a pin.
   function Port_There (Id : Adaflight.Serial_Feature_Map.Port_Id) return Boolean is
     (if Id in 51 .. 56 then Adaflight.STM32.USART.Present (Adaflight.STM32.USART.Number'Val (Id - 51))
      elsif Id in Adaflight.Serial_Feature_Map.Soft_Serial_1
                  .. Adaflight.Serial_Feature_Map.Soft_Serial_1 + Adaflight.STM32.Soft_Serial.Port_Count - 1
      then Adaflight.STM32.Soft_Serial.Present (Id - Adaflight.Serial_Feature_Map.Soft_Serial_1 + 1)
      else True);
   Consumed : Natural;
   Event    : Adaflight.MSP_Port.Event;
   --  A reply's room: a flash read's whole reply on builds with long MSP replies, as on the USB port.
   Reply_Room : constant := (if Adaflight.Build_Features.Long_MSP_Replies then Adaflight.MSP_Port.Max_Reply_Payload
                             else MSP.Max_Reply_Length);
   --  A reply's frame, and its payload area past the room for a header.
   Frame    : Adaflight.Bytes.Byte_Array
     (0 .. Adaflight.MSP_Port.Max_Header + Reply_Room + Adaflight.MSP_Port.Max_Trailer - 1) := (others => 0);
   Reply    : Adaflight.Bytes.Byte_Array (0 .. Reply_Room + Adaflight.MSP_Port.Max_Trailer - 1)
     with Import, Address => Frame (Adaflight.MSP_Port.Max_Header)'Address;
   Stream   : Adaflight.Stream_Buffers.Stream;
   Result   : MSP.Result;
   Effects  : MSP.Effects;
   --  Whether a command other than a state command, a tuning read, an OSD
   --  read, a common read or a craft name read ran since the effects were last
   --  cleared.
   Effects_Set : Boolean := True;
   VTX_Table_Stale : Boolean := False;
   MSP_Reboot_Required : Boolean := False;
   Frame_Length : Positive := 1;
   Frame_First  : Natural := 0;
   --  The first enabled gyro's report, and that gyro's position.
   Gyro_Report  : Adaflight.STM32.Gyro.Report;
   Active_Gyro  : Natural range 0 .. Gyro_Count - 1 := 0;
   Selection    : Adaflight.Gyro_Selection.Result;
   --  The running feature mask, from the stored features at the load, and
   --  the hash of each group's stored bytes.
   Runtime_Features : Unsigned_32 := 0;
   --  The mode boxes the image offers, set at each load of the
   --  configuration and once the sensors and the mixer are known.
   Offered          : Adaflight.Modes.Mask := (others => False);
   RX_State         : Adaflight.RX_Task.State;
   Bat              : Adaflight.Battery.State;
   Beep             : Adaflight.Beeper.State;
   Bat_Settings     : Adaflight.Battery.Settings;
   --  Whether a stored drawn capacity waits to be restored: battery
   --  continue on, a craft never armed, a healthy battery below full, and a
   --  capacity stored.
   function Has_Used_MAh return Boolean is
     (Config.Battery_Config.Is_Battery_Continue_Enabled
      and then not (Adaflight.STM32.Pilot.Armed or else Adaflight.STM32.Pilot.Was_Ever_Armed)
      and then Adaflight.Battery."=" (Bat.Overall, Adaflight.Battery.OK)
      and then Bat.Cells > 0
      and then Natural'Min (20_000, Bat.Voltage.Display_Filtered) / Bat.Cells < Bat_Settings.Full_Cell_Voltage
      and then Config.Stats_Config.Stats_Mah_Used > 0);
   Internal         : Adaflight.Internal_ADC.Sampler;
   Internal_Cal     : Adaflight.Internal_ADC.Calibration;
   Pilot_Facts      : Adaflight.STM32.Pilot.Facts;
   Adj_State        : Adaflight.Adjustments.State;
   Stats_Tracker    : Adaflight.Flight_Stats.Tracker;
   RC_Stats_State   : Adaflight.RC_Stats.Stats;
   --  The delayed calls: the statistics' save, and a settings write or a
   --  reboot an MSP request over the telemetry link asked for, with the
   --  reboot's mode.
   Delayed          : Adaflight.Dispatch.Queue;
   Delayed_Reboot   : Adaflight.Bytes.Byte := 0;
   MSP_Delay_Us     : constant := 1_000_000;
   --  The adjustment ranges of the configuration as the lists were built
   --  from them.
   Adj_Config       : Adaflight.Config_Groups.Adjustment_Range_Record_List_30;
   Adj_Config_Read  : Boolean := False;
   --  Whether the ranges were compared since the last load, MSP command or command line input.
   Adj_Config_Checked : Boolean := False;
   --  Whether the hold and rescue settings were taken since the last load, MSP command, command line input or
   --  menu pass.
   Hold_Settings_Taken : Boolean := False;
   --  The attitude task's periods with the level modes on and off.
   Attitude_Period_Slow_Us : constant Scheduler.Time_Delta := 10_000;
   Attitude_Period_Fast_Us : Scheduler.Time_Delta := 2_000;

   procedure Apply (Step : Adaflight.Arming.Outputs);
   --  The modes pass of a build with the flight plan, with the executor's
   --  answers before it and its requests after it.
   procedure Run_Plan_Modes
     (Channels : Adaflight.RC_Command.Channel_Values; Aux : Adaflight.Modes.Aux_Values; Now_Us : Unsigned_32;
      Delta_Us : Natural; Asked : in out Adaflight.Arming.Outputs) with No_Inline;
   --  The position hold's update of a build with the flight plan, which
   --  hands a reached leg to the executor.
   procedure Run_Plan_Position_Hold (Inp : Adaflight.Position_Control.Inputs; Enable_XY : out Boolean);
   procedure Sync_Reasons;
   procedure Report_Battery;
   procedure Reload_Loop_Settings (Changed : Adaflight.STM32.Control.Loop_Parts) with No_Inline;
   procedure Take_Hold_Settings with No_Inline;
   procedure Change_Battery_Profile;
   function Flight_Channels return Adaflight.RC_Command.Channel_Values;
   function Pos_Hold_Failure return Boolean;
   function Pos_Hold_Ready return Boolean;
   procedure Run_Rescue;
   --  What the OSD shows, read for each step of its task: one group of the
   --  renderers' inputs, one record of the task's context, and what the
   --  warnings line reads.
   procedure Read_OSD_Group (G : Adaflight.OSD_Render.Flight_Group; D : in out Adaflight.OSD_Render.Inputs)
     with No_Inline;
   procedure Read_OSD_Record
     (R : Adaflight.OSD_Task.Flight_Record; Now_Us : Unsigned_32; C : in out Adaflight.OSD_Task.Context)
     with No_Inline;
   procedure Read_OSD_Warnings (W : out Adaflight.OSD_Warnings.Inputs)
     with No_Inline;
   package OSD_Frames is new Adaflight.STM32.OSD.Frames (Read_OSD_Group, Read_OSD_Record, Read_OSD_Warnings);
   --  The GPS rescue runs when its failsafe procedure or its mode box is
   --  configured.
   function Rescue_Configured return Boolean is
     (Adaflight.STM32.Pilot.Box_Configured (Adaflight.Modes.GPS_Rescue)
      or else Natural (Config.Failsafe_Config.Failsafe_Procedure)
              = Adaflight.Failsafe.Procedure_Kind'Pos (Adaflight.Failsafe.GPS_Rescue));
   Hashes           : Adaflight.Config_Store.Hash_List (1 .. Adaflight.Config_Codec.Group_Count) := (others => 0);
   --  The loop units: the scheduler's settings, the core loop's cadence and
   --  ratio, the gyro filters, the accelerometer with its in-flight
   --  calibration, and the attitude estimate.
   Sched_Settings : Scheduler.Settings;
   Cadence        : Adaflight.Core_Loop.Cadence;
   Loop_Ratio     : Adaflight.Core_Loop.Loop_Ratio := 1;
   Sample_Us      : Scheduler.Period_Us := 125;
   Gyro_Settings  : Adaflight.Gyro_Filters.Settings;
   --  The gyro filters' state lives in the core coupled memory, which the
   --  main RAM has no room for.
   Gyro_State     : Adaflight.Gyro_Filters.State;
   pragma Linker_Section (Gyro_State, ".bss.ccm");
   --  The throttle in percent at the last receiver pass, for the dynamic
   --  notch's peak.
   Notch_Throttle : Natural range 0 .. 100 := 0;
   Acc_Settings   : Adaflight.Accelerometer.Settings;
   Acc_State      : Adaflight.Accelerometer.State;
   Acc_Cal        : Adaflight.Acc_Inflight.State;
   --  Whether the loop units started, so that a configuration's activation
   --  reaches them.
   Loop_Units_Started : Boolean := False;
   Att_Config     : Adaflight.Attitude.Config;
   Att_State      : Adaflight.Attitude.State;
   --  Whether the craft is upright: no accelerometer, or an established
   --  attitude tilted less than the small angle.
   function Upright return Boolean is
     (not Gyro_Report.Acc_Found
      or else (Att_State.Established and then Adaflight.Attitude.Cos_Tilt (Att_State) > Att_Config.Small_Angle_Cos));
   Pos_Settings   : Adaflight.Position_Estimator.Settings;
   Pos_State      : Adaflight.Position_Estimator.State;

   Alt_Hold_Settings : Adaflight.Altitude_Hold.Settings;
   Alt_Hold_State    : Adaflight.Altitude_Hold.State;
   Control_Settings  : Adaflight.Position_Control.Settings;
   Pos_Hold_Settings : Adaflight.Position_Hold.Settings;
   Pos_Hold_State    : Adaflight.Position_Hold.State;
   Navigator         : Adaflight.Position_Nav.Navigator;
   --  The flight plan executor of a multirotor build with the flight plan
   --  and the GPS, and the emergency descent it asks of the altitude hold.
   --  Plan_Built is a function, so that a build without the flight plan
   --  folds its uses and leaves the executor out.
   function Plan_Built return Boolean is
     (Adaflight.Plan_Build.Enabled and then Adaflight.Build_Features.GPS and then not Adaflight.Build_Features.Wing);
   Plan_Nav          : Adaflight.Flight_Plan_Nav.State;
   --  The MAVLink mission protocol's state, and whether a session of it
   --  has started, from when on it takes the waypoints the executor reaches.
   Mission_State     : Adaflight.MAVLink_Mission.State;
   Mission_Listening : Boolean := False;
   Plan_Descent      : Boolean := False;
   Plan_Descent_Rate : Adaflight.Altitude_Hold.Climb_Rate_Cms := 0.0;
   Rescue_Settings   : Adaflight.GPS_Rescue.Settings;
   Rescue_State      : Adaflight.GPS_Rescue.State;
   --  The GPS lap timer, the stamp of the last solution it took, and the
   --  solution time it measures laps on: the module's own, or the clock at
   --  the solution for an NMEA module, whose solutions carry no time.
   Lap               : Adaflight.GPS_Lap_Timer.Timer;
   Lap_Stamp         : Unsigned_16 := 0;
   --  The LED strip and its layout, evaluated again when a command or a
   --  message changes the LEDs, the readings that an update started with, and
   --  its start.
   Strip             : Adaflight.LED_Strip.Strip;
   Strip_Layout      : Adaflight.LED_Strip.Layout;
   Strip_Inputs      : Adaflight.LED_Strip.Inputs;
   Strip_Start_Us    : Unsigned_32 := 0;
   function Lap_Clock_Ms (G : Adaflight.STM32.GPS.Readings) return Unsigned_32 is
     (if Config.Gps_Config.Provider = Adaflight.GPS_Link.Provider'Pos (Adaflight.GPS_Link.NMEA) then G.Solution_Ms
      else G.Time_Ms);

   --  The displayed altitude to the nearest centimetre, and the climb rate
   --  in centimetres per second with its 10 cm/s deadband.
   function Estimated_Altitude_Cm return Integer_32 is
     (Integer_32 (Integer'Max (-600_000_000, Integer'Min
        (600_000_000, Adaflight.Position_Estimator.Estimated_Altitude_Cm (Pos_State)))));

   --  What the wing launch reads: the time, the failsafe, the throttle, the
   --  stick deflections, the attitude, the accelerometer, the rates, the
   --  tilt, the altitude and the GPS fix; the launch mode comes in its pass.
   function Launch_Inputs (Channels : Adaflight.RC_Command.Channel_Values) return Adaflight.Wing_Launch.Inputs is
      function Bound (V, Limit : Float) return Float is (Float'Max (-Limit, Float'Min (Limit, V)));
      G : constant Adaflight.STM32.GPS.Readings := Adaflight.STM32.GPS.Current;
   begin
      return (Now_Us              => Adaflight.STM32.Time.Micros,
              Launch_Mode         => Adaflight.STM32.Pilot.Flight_Modes (Adaflight.Arming.Launch_Mode),
              Failsafe_Active     => Adaflight.STM32.Radio.Failsafe_Active,
              Throttle_Low        => Adaflight.STM32.Pilot.Throttle_Low (Channels),
              Roll_Deflection     => Adaflight.STM32.Pilot.Deflection_Abs (Adaflight.Axes.Roll),
              Pitch_Deflection    => Adaflight.STM32.Pilot.Deflection_Abs (Adaflight.Axes.Pitch),
              Attitude_Roll       => Integer_16 (Att_State.Euler.Roll),
              Attitude_Pitch      => Integer_16 (Att_State.Euler.Pitch),
              Acc_X               => Bound (Acc_State.Acc.X, 1.0e6),
              Acc_Y               => Bound (Acc_State.Acc.Y, 1.0e6),
              Acc_1G_Rec          => Acc_State.One_G_Reciprocal,
              Acc_Magnitude       => Bound (Acc_State.Magnitude, 1.0e6),
              Gyro_Roll           => Bound (Gyro_State.Filtered (Adaflight.Axes.Roll), 1.0e6),
              Gyro_Pitch          => Bound (Gyro_State.Filtered (Adaflight.Axes.Pitch), 1.0e6),
              Gyro_Yaw            => Bound (Gyro_State.Filtered (Adaflight.Axes.Yaw), 1.0e6),
              Cos_Tilt            => Bound (Adaflight.Attitude.Cos_Tilt (Att_State), 1.0),
              Altitude_Available  => Pos_State.Valid_Z,
              Altitude_Cm         => Bound (Float (Estimated_Altitude_Cm), 1.0e7),
              Altitude_Derivative => Bound (Pos_State.Filtered_Derivative, 1.0e6),
              GPS_Fix             => G.Fix,
              Num_Sat             => G.Satellites,
              Ground_Speed_Cms    => G.Ground_Speed);
   end Launch_Inputs;

   function Estimated_Vario return Integer_16 is
      Rate : constant Float := Float'Max (-1.0e6, Float'Min (1.0e6, Pos_State.Filtered_Derivative));
      V    : constant Integer_32 :=
        Adaflight.Maths.Apply_Deadband (Integer_32 (Adaflight.Maths.Round_Half_Even (Rate)), 10);
   begin
      return Integer_16 (Integer_32'Max (-32_768, Integer_32'Min (32_767, V)));
   end Estimated_Vario;

   --  The serial function of the telemetry stream that holds a UART, none
   --  without one.
   function Telemetry_Function (N : Adaflight.STM32.USART.Number) return Unsigned_32 is
     (if Adaflight.STM32.FrSky_Hub.Holds (N) then Adaflight.Serial_Feature_Map.Function_FrSky_Hub
      elsif Adaflight.STM32.SmartPort.Holds (N) then Adaflight.Serial_Feature_Map.Function_SmartPort
      elsif Adaflight.Build_Features.HoTT_Telemetry and then Adaflight.STM32.HoTT.Holds (N)
      then Adaflight.Serial_Feature_Map.Function_HoTT
      elsif Adaflight.Build_Features.LTM_Telemetry and then Adaflight.STM32.LTM.Holds (N)
      then Adaflight.Serial_Feature_Map.Function_LTM
      elsif Adaflight.Build_Features.MAVLink_Telemetry and then Adaflight.STM32.MAVLink.Holds (N)
      then Adaflight.Serial_Feature_Map.Function_MAVLink
      elsif Adaflight.Build_Features.IBus_Telemetry and then Adaflight.STM32.IBus.Holds (N)
      then Adaflight.Serial_Feature_Map.Function_IBus
      else 0);
   function Telemetry_Holds (N : Adaflight.STM32.USART.Number) return Boolean is (Telemetry_Function (N) /= 0);

   --  The serial function that opened a UART before the MSP, none without
   --  one.
   function Function_Before_MSP (N : Adaflight.STM32.USART.Number) return Unsigned_32 is
     (if Adaflight.STM32.Rangefinder.Holds (N) then Adaflight.Serial_Feature_Map.Function_Lidar
      elsif Adaflight.STM32.Radio.Holds (N) then Adaflight.Serial_Feature_Map.Function_RX_Serial
      elsif Adaflight.STM32.GPS.Holds (N) then Adaflight.Serial_Feature_Map.Function_GPS
      elsif Adaflight.STM32.OSD_Custom_Text.Holds (N) then Adaflight.Serial_Feature_Map.Function_OSD_Custom_Text
      elsif Adaflight.STM32.ESC_Sensor.Holds (N) then Adaflight.Serial_Feature_Map.Function_ESC_Sensor
      elsif Adaflight.STM32.Blackbox.Holds (N) then Adaflight.Serial_Feature_Map.Function_Blackbox
      elsif Adaflight.STM32.VTX.Holds (N) then Adaflight.STM32.VTX.Port_Function
      elsif Adaflight.Build_Features.Gimbal and then Adaflight.STM32.Gimbal.Holds (N)
      then Adaflight.Serial_Feature_Map.Function_Gimbal
      elsif Adaflight.STM32.RunCam.Holds (N) then Adaflight.Serial_Feature_Map.Function_RCDevice
      else 0);
   function Held_Before_MSP (N : Adaflight.STM32.USART.Number) return Boolean is (Function_Before_MSP (N) /= 0);

   --  The serial function that one of the board's ports is open for: that of
   --  the unit that holds it, the MSP where one of its lines serves it, none
   --  for a closed port.
   function Open_Function (Id : Adaflight.Serial_Feature_Map.Port_Id) return Unsigned_32 is
      package Map renames Adaflight.Serial_Feature_Map;
      Holder : Unsigned_32 := 0;
   begin
      if Id in 51 .. 56 | Map.Soft_Serial_1 .. Map.Soft_Serial_1 + 1 then
         declare
            N : constant Adaflight.STM32.USART.Number :=
              Adaflight.STM32.USART.Number'Val
                (if Id in 51 .. 56 then Id - 51
                 else Adaflight.STM32.USART.Number'Pos (Adaflight.STM32.USART.Soft1) + Id - Map.Soft_Serial_1);
         begin
            Holder := Function_Before_MSP (N);
            if Holder = 0 and then Adaflight.STM32.Blackbox.Logs_To (N) then
               Holder := Map.Function_Blackbox;
            end if;
            if Holder = 0 then
               Holder := Telemetry_Function (N);
            end if;
         end;
      end if;
      if Holder = 0 and then (for some L in 1 .. Line_Count => Line_Id (Line_Serial (L)) = Id) then
         Holder := Map.Function_MSP;
      end if;
      return Holder;
   end Open_Function;

   function Text (S : String) return Common.Text is
      T : Common.Text;
   begin
      T.Length := Natural'Min (S'Length, Common.Max_Text);
      T.Data (1 .. T.Length) := S (S'First .. S'First + T.Length - 1);
      return T;
   end Text;

   package Build renames Adaflight.Build_Options;

   --  The build options the image reports: the receivers, the telemetry,
   --  the features and the motor protocols the board drives, those of the
   --  features the build leaves out off.
   Image_Options : constant Build.List := Build.In_Order
     ((Build.Serial_RX_CRSF | Build.Serial_RX_FPORT | Build.Serial_RX_GHST | Build.Serial_RX_IBus
       | Build.Serial_RX_SBUS | Build.Serial_RX_Spektrum | Build.Serial_RX_SRXL2 | Build.Serial_RX_XBus => True,
       Build.Serial_RX_Jeti_EX_Bus => Adaflight.Build_Features.Jeti_EX_Bus,
       Build.Serial_RX_SUMD => Adaflight.Build_Features.SUMD,
       Build.Serial_RX_SUMH => Adaflight.Build_Features.SUMH,
       Build.Serial_RX_MAVLink => Adaflight.Build_Features.MAVLink_Receiver,
       Build.Wing => Adaflight.Build_Features.Wing,
       Build.Telemetry_FrSky_Hub | Build.Telemetry_SmartPort => True,
       Build.Telemetry_IBus_Extended => Adaflight.Build_Features.IBus_Telemetry,
       Build.Telemetry_HoTT => Adaflight.Build_Features.HoTT_Telemetry,
       Build.Telemetry_LTM => Adaflight.Build_Features.LTM_Telemetry,
       Build.Telemetry_MAVLink => Adaflight.Build_Features.MAVLink_Telemetry,
       Build.Chirp | Build.OSD_SD | Build.OSD_HD | Build.PINIO | Build.VTX => True,
       Build.Altitude_Hold | Build.GPS | Build.Position_Hold => Adaflight.Build_Features.GPS,
       Build.Servos => Adaflight.Build_Features.Servos,
       Build.Rangefinder => Adaflight.Build_Features.Rangefinder,
       Build.Dashboard => Adaflight.Build_Features.Dashboard,
       Build.Mag => Adaflight.Build_Features.Compass,
       Build.Optical_Flow => Adaflight.Build_Features.Optical_Flow,
       Build.LED_Strip => Adaflight.Build_Features.LED_Strip,
       Build.Flight_Plan => Adaflight.Plan_Build.Enabled,
       Build.Brushed | Build.DShot | Build.MultiShot | Build.OneShot | Build.PWM_Output => True,
       others => False));

   --  What the common replies read beside the configuration: the firmware
   --  identity, the board, no meter readings yet, the beeper and the OSD chip
   --  built in.
   function Common_Snapshot return Common.Snapshot is
      V : Common.Snapshot;
   begin
      V.Firmware.Variant := Variant;
      V.Firmware.Year := Version_Year;
      V.Firmware.Month := Version_Month;
      V.Firmware.Patch := Version_Patch;
      V.Firmware.Version := Text (Version_Text);
      V.Firmware.MCU_Name := Text (Adaflight.Board.MCU_Name);
      V.Firmware.Build_Date := Adaflight.STM32.Build_Stamp.Build_Date;
      V.Firmware.Build_Time := Adaflight.STM32.Build_Stamp.Build_Time;
      V.Firmware.Revision := "0000000";
      V.Firmware.UID := (UID (1), UID (2), UID (3));
      V.Firmware.Options := Common.Build_Options (Image_Options.Numbers);
      V.Firmware.Option_Count := Image_Options.Length;
      V.Board.MAX7456 := True;
      V.Board.Target_Name := Text (Adaflight.Board.MCU_Name);
      V.Board.Board_Info := True;
      V.Board.Board_Name := Text (Adaflight.Board.Board_Name);
      V.Board.Manufacturer := Text (Adaflight.Board.Manufacturer_ID);
      V.Board.VCP := True;
      V.Board.Soft_Serial := Adaflight.Build_Features.Soft_Serial;
      V.Beeper := True;
      V.Meters.Virtual := True;
      V.OSD := True;
      return V;
   end Common_Snapshot;

   Ctx : MSP.Context;

   --  The PID loop's time from Init_Loop_Units on.
   Loop_Time_Us : Adaflight.Blackbox.Loop_Time_Us := 125;

   function Log_Text (S : String) return Adaflight.Blackbox_Header.Text is
      T : Adaflight.Blackbox_Header.Text;
   begin
      T.Length := Natural'Min (S'Length, Adaflight.Blackbox_Header.Text_Max);
      T.Data (1 .. T.Length) := S (S'First .. S'First + T.Length - 1);
      return T;
   end Log_Text;

   --  A 32-bit word as the log prints it.
   function Log_Word (X : Unsigned_32) return Integer_32 is
     (if X >= 2 ** 31 then Integer_32 (Integer_64 (X) - 2 ** 32) else Integer_32 (X));

   --  The header's facts outside the stored configuration: the recorder's
   --  intervals and battery reference come from the recorder itself.
   function Log_Facts return Adaflight.Blackbox_Info.Facts is
      F : Adaflight.Blackbox_Info.Facts;
   begin
      F.Motor_Output_Low := Integer_32 (Float'Rounding (Adaflight.STM32.Control.Output_Low));
      F.Motor_Output_High := Integer_32 (Float'Rounding (Adaflight.STM32.Control.Output_High));
      F.Acc_1G := Integer_32 (Gyro_Report.One_G);
      F.Loop_Time := Integer_32 (Sample_Us);
      F.PID_Process_Denom := Integer_32 (Loop_Ratio);
      F.DShot_Telemetry := Adaflight.STM32.Motors.Telemetry_On;
      F.RC_Setpoint_Cutoff := Integer_32 (Config.Rx_Config.Rc_Smoothing_Setpoint_Cutoff);
      F.RC_Throttle_Cutoff := Integer_32 (Config.Rx_Config.Rc_Smoothing_Throttle_Cutoff);
      F.RC_Debug_Axis := Integer_32 (Config.Rx_Config.Rc_Smoothing_Debug_Axis);
      F.RC_Setpoint_Cutoff_Hz := Integer_32 (Adaflight.STM32.Pilot.Setpoint_Cutoff_Hz);
      F.RC_Throttle_Cutoff_Hz := Integer_32 (Adaflight.STM32.Pilot.Throttle_Cutoff_Hz);
      F.RX_Rate_Hz := Integer_32 (Float'Rounding (Adaflight.STM32.Pilot.RX_Rate_Hz));
      F.Debug_Mode := Integer_32 (Config.System_Config.Debug_Mode);
      F.Device_UID_0 := Log_Word (UID (1));
      F.Device_UID_1 := Log_Word (UID (2));
      F.Device_UID_2 := Log_Word (UID (3));
      F.Firmware_Type := Log_Text ("Adaflight");
      F.Firmware_Name := Log_Text ("Adaflight");
      F.Firmware_Version := Log_Text (Version_Text);
      F.Git_Revision := Log_Text ("0000000");
      F.Target_Name := Log_Text (Adaflight.Board.MCU_Name);
      F.Build_Date := Log_Text (Adaflight.STM32.Build_Stamp.Build_Date);
      F.Build_Time := Log_Text (Adaflight.STM32.Build_Stamp.Build_Time);
      F.Manufacturer_Id := Log_Text (Adaflight.Board.Manufacturer_ID);
      F.Board_Name := Log_Text (Adaflight.Board.Board_Name);
      F.Start_Date_Time := Log_Text (Adaflight.STM32.RTC.Start_Text);
      return F;
   end Log_Facts;

   Env : CLI.Environment :=
     (Navigation      => <>,
      Firmware        => CLI.To_Identity ("Adaflight"),
      Target          => CLI.To_Identity (Adaflight.Board.Board_Name),
      Version         => CLI.To_Identity (Version_Text),
      Build_Date      => CLI.To_Identity (Adaflight.STM32.Build_Stamp.Build_Date),
      Build_Time      => CLI.To_Identity (Adaflight.STM32.Build_Stamp.Build_Time),
      Revision        => CLI.To_Identity ("0000000"),
      MCU_Id          => (UID (1), UID (2), UID (3)),
      Now_Us          => 0,
      Debug_Mode      => 0,
      VTX_Present     => False,
      VTX_Power       => <>,
      Smoothing       => <>,
      Motors          => 0,
      Motor_Device    => Adaflight.MSP_Motor_In.No_Device,
      Three_D         => False,
      Receiver_Source => Adaflight.Receiver.None,
      Serial_Protocol => 0,
      DShot_Telemetry => <>,
      SD_Card         => <>,
      Flash           => <>,
      MSC_Ready       => False,
      DShot_Protocol  => False,
      ESC_Sensor      => False,
      Build_Options   => CLI.Build_Option_List (Image_Options.Numbers),
      Wing            => Adaflight.Build_Features.Wing,
      Option_Count    => Image_Options.Length,
      Supported_Features => Board_Features,
      Soft_Serial     => False,
      Serial_Ports    => <>,
      Timer_Owners    => <>,
      CLI_Port        => 20,
      Gyro_Positions  => Gyro_Count,
      Pins            =>
        (Adaflight.STM32.Memory.Port_A_Pins, Adaflight.STM32.Memory.Port_B_Pins, Adaflight.STM32.Memory.Port_C_Pins,
         Adaflight.STM32.Memory.Port_D_Pins, Adaflight.STM32.Memory.Port_E_Pins, Adaflight.STM32.Memory.Port_F_Pins,
         Adaflight.STM32.Memory.Port_G_Pins, Adaflight.STM32.Memory.Port_H_Pins, Adaflight.STM32.Memory.Port_I_Pins),
      Gyros_Enabled   => 0,
      Gyros           => <>,
      Acc             => <>,
      Baro            => <>,
      Mag             => <>,
      Raw_Gyro_ICM456 => False,
      DMA_Owners      => <>,
      Pacers          => <>,
      Rangefinder     => <>,
      Optical_Flow    => <>,
      Pitot           => <>,
      Acc_Revision    => 0,
      GPS_Enabled     => False,
      GPS             => <>,
      Status          => (MCU_Name      => CLI.To_Identity (Adaflight.Board.MCU_Name),
                          Core_Clock_Hz => Adaflight.STM32.Time.Core_Clock_Hz,
                          Clock_Sources => Adaflight.STM32.Clocks.Selects_Source,
                          System_Source => 2,
                          PLL_Source    => 1,
                          Internal_ADC  => True,
                          Vref_Mv       => 3300,
                          Core_Temp_C   => 0,
                          Stack_Check   => Adaflight.Build_Features.Stack_Check,
                          Stack_Total   => Adaflight.STM32.Stack_Check.Total,
                          Stack_High    => Adaflight.STM32.Stack_Check.High,
                          Storage_Size  => Adaflight.STM32.Memory.Config_Size,
                          others        => <>));

   procedure Reset renames Adaflight.STM32.MCU.Reset;

   procedure Indicate_Failure (Code : Natural; Repeats : Natural)
     renames Adaflight.STM32.Failure_Flashes.Indicate;

   --  The software serial ports' pins, with the ports on while the build
   --  has them and the feature runs.
   procedure Configure_Soft_Serial is
      On : constant Boolean :=
        Adaflight.Build_Features.Soft_Serial
        and then (Runtime_Features and Adaflight.Config_Fix.Feature_Soft_Serial) /= 0;
   begin
      Adaflight.STM32.Soft_Serial.Configure (Config, On);
      Env.Soft_Serial := On;
   end Configure_Soft_Serial;

   --  The configuration's checks over the hardware the board knows: the
   --  gyro's sample rate once it runs, the motors that the loop units started
   --  with, and the timers behind the pins by the configured map.
   procedure Fix_Configuration is
      Hardware : constant Adaflight.Config_Fix.Hardware :=
        (Gyro_Sample_Rate_Hz => Ctx.Gyro_Sample_Rate_Hz,
         Limits_DShot_Telemetry => Adaflight.STM32.Clocks.Limits_DShot_Telemetry,
         Motors => (if Loop_Units_Started then Gyro_Settings.Motors else 0),
         Timers => Adaflight.Config_Fix.Timers_Of (Config.Timer_Io_Config),
         Build_Features => Board_Features,
         Default_RX_Feature => Adaflight.Board.Default_RX_Feature);
      Results  : Adaflight.Config_Fix.Results;
   begin
      Adaflight.Config_Fix.Fix (Config, Hardware, Ports, Runtime_Features, Results);
   end Fix_Configuration;

   --  Whether the stored configuration names this board: the identifier's
   --  characters, ASCII letters compared in upper case, and the zero after
   --  them.
   function Board_Matches return Boolean is
      Stored : String (1 .. Board_Identifier'Length);
   begin
      for I in Stored'Range loop
         Stored (I) := Character'Val (Config.System_Config.Board_Identifier (I - 1));
         if Stored (I) in 'a' .. 'z' then
            Stored (I) := Character'Val (Character'Pos (Stored (I)) - 32);
         end if;
      end loop;
      return Stored = Board_Identifier and then Config.System_Config.Board_Identifier (Board_Identifier'Length) = 0;
   end Board_Matches;

   --  The stored configuration's size, as the status report gives it.
   procedure Note_Config_Size is
      Valid : Boolean;
      Size  : Natural;
   begin
      Adaflight.Config_Store.Check_Structure (Adaflight.STM32.Flash.Config, Valid, Size);
      Env.Status.Config_Size := (if Valid then Unsigned_16 (Natural'Min (Size, 65_535)) else 0);
   end Note_Config_Size;

   --  The configuration written to the store after its checks, with the
   --  receiver signal suspended: the image of every group when any changed,
   --  programmed and checked back, in up to three attempts; a store that
   --  still fails ends in the failure mode with its code.
   procedure Write_Configuration is
      package Codec renames Adaflight.Config_Codec;
      package Store renames Adaflight.Config_Store;
      pragma Compile_Time_Error
        (Codec.Image_Size > Adaflight.STM32.Flash.Config_Size, "the configuration's image passes its flash region");
      Image  : Codec.Image_Bytes;
      OK     : Boolean;
      Valid  : Boolean;
      Size   : Natural;
      Stored : Boolean;
   begin
      Adj_State.Config_Dirty := False;
      Fix_Configuration;
      Codec.Encode (Config, Codec.Data (Image (Codec.Image_Data)));
      Adaflight.STM32.Radio.Suspend_Signal;
      Stored := not Store.Dirty (Adaflight.STM32.Flash.Config, Codec.Registry, Image (Codec.Image_Data), Hashes);
      if not Stored then
         Store.Build (Codec.Registry, Image);
         for Attempt in 1 .. 3 loop
            Adaflight.STM32.Flash.Write (Image, OK);
            Store.Check_Structure (Adaflight.STM32.Flash.Config, Valid, Size);
            Stored := OK and then Valid and then Store.Version_Valid (Adaflight.STM32.Flash.Config);
            exit when Stored;
         end loop;
         Note_Config_Size;
      end if;
      if not Stored then
         Adaflight.STM32.Failure_Flashes.Mode (Failure_Config_Store_Failure);
      end if;
      Adaflight.STM32.Radio.Resume_Signal;
   end Write_Configuration;

   --  The mode boxes the image offers: those always offered, those of the
   --  features running, of the accelerometer, of a detected compass, of the
   --  GPS feature, of the mixer and of a DShot motor protocol, the user boxes
   --  a PINIO output watches, and the MSP override when it names channels. The
   --  build holds the acro trainer, the camera control, the video transmitter
   --  control, PID audio, launch control, the lap timer and the chirp, and the
   --  flight plan's boxes when it has the flight plan.
   function Available_Boxes return Adaflight.Modes.Mask is
      use type Adaflight.Mixer_Init.Mixer_Mode;
      No_Box     : constant Unsigned_8 := 255;
      M          : Adaflight.Modes.Mask := (others => False);
      Mixer      : Adaflight.Mixer_Init.Mixer_Mode := Adaflight.Mixer_Init.Quad_X;
      Found      : Boolean;
      Watched    : Adaflight.Modes.Box;
      function On (Feature : Unsigned_32) return Boolean is ((Runtime_Features and Feature) /= 0);
   begin
      if Config.Mixer_Config.Mixer_Mode in
           1 .. Adaflight.Mixer_Init.Mixer_Mode'Pos (Adaflight.Mixer_Init.Mixer_Mode'Last) + 1
      then
         Mixer := Adaflight.Mixer_Init.Mixer_Mode'Val (Config.Mixer_Config.Mixer_Mode - 1);
      end if;
      M (Adaflight.Modes.Arm) := True;
      M (Adaflight.Modes.Prearm) := True;
      M (Adaflight.Modes.Airmode) := not On (Adaflight.Config_Fix.Feature_Airmode);
      M (Adaflight.Modes.Anti_Gravity) :=
        (for some P of Config.Pid_Profiles => P.Anti_Gravity_Gain /= 0)
        and then not On (Adaflight.Config_Fix.Feature_Anti_Gravity);
      if Gyro_Report.Acc_Found then
         M (Adaflight.Modes.Angle) := True;
         M (Adaflight.Modes.Horizon) := True;
         M (Adaflight.Modes.Alt_Hold) := Adaflight.Build_Features.GPS and then not Adaflight.Build_Features.Wing;
         M (Adaflight.Modes.Pos_Hold) := Adaflight.Build_Features.GPS and then not Adaflight.Build_Features.Wing;
         M (Adaflight.Modes.Launch) := Adaflight.Build_Features.Wing;
         M (Adaflight.Modes.Headfree) := True;
         M (Adaflight.Modes.Head_Adj) := True;
         M (Adaflight.Modes.FPV_Angle_Mix) := True;
         M (Adaflight.Modes.Calib) := On (Adaflight.Config_Fix.Feature_Inflight_Acc_Cal);
         M (Adaflight.Modes.Acro_Trainer) := True;
      end if;
      M (Adaflight.Modes.Mag) := Adaflight.STM32.Compass.Detected and then not Adaflight.Build_Features.Wing;
      if Adaflight.Build_Features.GPS and then On (Adaflight.Config_Fix.Feature_GPS) then
         M (Adaflight.Modes.GPS_Rescue) :=
           not On (Adaflight.Config_Fix.Feature_3D)
           and then not Adaflight.Mixer_Init.Is_Fixed_Wing (Adaflight.STM32.Pilot.Mixer_Mode);
         M (Adaflight.Modes.Beep_GPS_Count) := True;
      end if;
      M (Adaflight.Modes.Autopilot) := Adaflight.Build_Features.GPS and then Adaflight.Plan_Build.Enabled;
      M (Adaflight.Modes.WP_Capture) :=
        Adaflight.Build_Features.GPS and then Adaflight.Plan_Build.Enabled and then not Adaflight.Build_Features.Wing;
      M (Adaflight.Modes.Failsafe) := True;
      M (Adaflight.Modes.Passthru) := Adaflight.Mixer_Init.Is_Fixed_Wing (Mixer);
      M (Adaflight.Modes.Beeper_On) := True;
      M (Adaflight.Modes.Beeper_Mute) := True;
      M (Adaflight.Modes.LED_Low) := On (Adaflight.Config_Fix.Feature_LED_Strip);
      M (Adaflight.Modes.Blackbox) := Adaflight.Build_Features.Blackbox;
      M (Adaflight.Modes.Blackbox_Erase) :=
        Adaflight.Build_Features.Blackbox and then Adaflight.Build_Features.Flash_Chip;
      M (Adaflight.Modes.Three_D) := On (Adaflight.Config_Fix.Feature_3D);
      M (Adaflight.Modes.Crash_Flip) := Config.Motor_Config.Dev.Motor_Protocol in 5 .. 8;
      M (Adaflight.Modes.Cam_Stab) := On (Adaflight.Config_Fix.Feature_Servo_Tilt);
      M (Adaflight.Modes.OSD) := True;
      M (Adaflight.Modes.Telemetry) := On (Adaflight.Config_Fix.Feature_Telemetry);
      if Adaflight.Build_Features.Servos and then Mixer = Adaflight.Mixer_Init.Custom_Airplane then
         M (Adaflight.Modes.Servo_1) := True;
         M (Adaflight.Modes.Servo_2) := True;
         M (Adaflight.Modes.Servo_3) := True;
      end if;
      M (Adaflight.Modes.Camera_1) := True;
      M (Adaflight.Modes.Camera_2) := True;
      M (Adaflight.Modes.Camera_3) := True;
      M (Adaflight.Modes.VTX_Pit_Mode) := True;
      M (Adaflight.Modes.VTX_Control_Disable) := True;
      M (Adaflight.Modes.Paralyze) := True;
      for Id of Config.Pinio_Box_Config.Permanent_Id loop
         if Id /= No_Box then
            Adaflight.MSP_Box.Find_By_Permanent_Id (Id, Found, Watched);
            if Found and then Watched in Adaflight.Modes.User_1 .. Adaflight.Modes.User_4 then
               M (Watched) := True;
            end if;
         end if;
      end loop;
      M (Adaflight.Modes.PID_Audio) := True;
      M (Adaflight.Modes.Launch_Control) := not Adaflight.Build_Features.Wing;
      M (Adaflight.Modes.MSP_Override) := Config.Rx_Config.Msp_Override_Channels_Mask /= 0;
      M (Adaflight.Modes.Stick_Command_Disable) := True;
      M (Adaflight.Modes.Ready) := True;
      M (Adaflight.Modes.Lap_Timer_Reset) := True;
      M (Adaflight.Modes.Chirp) := True;
      return M;
   end Available_Boxes;

   --  The stored configuration loaded with the receiver signal suspended:
   --  every group from its defaults and its stored bytes, the running
   --  features, the checks, the board's information taken in, the failsafe
   --  reset, the settings of accelerometer, attitude and control loop once
   --  the loop units run, and the mode boxes offered. Success says that every
   --  group was in the image, at its version or a superseded one.
   procedure Load_Configuration (Success : out Boolean) is
      Data : Adaflight.Config_Codec.Data;
   begin
      Adaflight.STM32.Radio.Suspend_Signal;
      Adaflight.Config_Reset.Reset (Board, Adaflight.Build_Features.Wing, Gyro_Count, Config);
      Adaflight.Config_Codec.Encode (Config, Data);
      Adaflight.Config_Store.Load
        (Adaflight.STM32.Flash.Config, Adaflight.Config_Codec.Registry, Data, Hashes, Success,
         Adaflight.Config_Codec.Superseded);
      Adaflight.Config_Codec.Decode (Data, Config);
      Runtime_Features := Config.Feature_Config.Enabled_Features;
      Fix_Configuration;
      Configure_Soft_Serial;
      Adaflight.STM32.ESC_Serial.Configure (Config);
      Adaflight.Board_Info.Init (Board, Config);
      Adaflight.STM32.Radio.Reset_Failsafe (Config);
      if Loop_Units_Started then
         Acc_Settings.Lowpass_Hz := Adaflight.Config_Runtime.Accelerometer_Settings_Of
           (A => Config.Accelerometer_Config, Device => Config.Gyro_Device_Config (Active_Gyro),
            Board => Config.Board_Alignment, Sample_Rate_Hz => Acc_Settings.Sample_Rate_Hz,
            One_G => Acc_Settings.One_G, Features => Config.Feature_Config.Enabled_Features).Lowpass_Hz;
         Adaflight.Accelerometer.Activate (Acc_State, Acc_Settings, Stored_Acc_Zero);
         Att_Config := Adaflight.Attitude.Configure
           (Adaflight.Config_Runtime.Attitude_Settings_Of (Config.Imu_Config, Config.Throttle_Correction_Config));
         Reload_Loop_Settings ((RC_Commands => True, others => False));
      end if;
      Offered := Available_Boxes;
      Adaflight.STM32.Radio.Resume_Signal;
      Adj_Config_Checked := False;
      Hold_Settings_Taken := False;
   end Load_Configuration;

   --  The configuration reset to its defaults, written and read back.
   procedure Reset_Configuration is
      Unused_Success : Boolean;
   begin
      Adaflight.Config_Reset.Reset (Board, Adaflight.Build_Features.Wing, Gyro_Count, Config);
      for I in Board_Identifier'Range loop
         Config.System_Config.Board_Identifier (I - 1) := Character'Pos (Board_Identifier (I));
      end loop;
      Write_Configuration;
      Load_Configuration (Unused_Success);
   end Reset_Configuration;

   --  The configuration at boot: a region without a valid structure, a
   --  load without success, a stored version other than the core's, or
   --  another board's identifier reset the store.
   procedure Init_Configuration is
      Valid   : Boolean;
      Size    : Natural;
      Success : Boolean;
   begin
      Adaflight.Config_Store.Check_Structure (Adaflight.STM32.Flash.Config, Valid, Size);
      if not Valid then
         Reset_Configuration;
      end if;
      Load_Configuration (Success);
      if not Success or else not Adaflight.Config_Store.Version_Valid (Adaflight.STM32.Flash.Config)
        or else not Board_Matches
      then
         Reset_Configuration;
      end if;
      Note_Config_Size;
   end Init_Configuration;

   --  The pin tags of an I2C bus, clock line first: the configuration's for the first three, the board's for I2C4.
   type I2C_Tags is record
      SCL, SDA : Unsigned_8;
   end record;
   function Tags_Of (B : Adaflight.STM32.I2C.Bus) return I2C_Tags is
     (if Adaflight.STM32.I2C.Bus'Pos (B) in Config.I2c_Config'Range
      then (Config.I2c_Config (Adaflight.STM32.I2C.Bus'Pos (B)).Io_Tag_Scl,
            Config.I2c_Config (Adaflight.STM32.I2C.Bus'Pos (B)).Io_Tag_Sda)
      elsif Adaflight.Board.Has_I2C4
      then (Unsigned_8 (Adaflight.Pins.Tag_Of (Adaflight.Board.I2C4_SCL_Pin)),
            Unsigned_8 (Adaflight.Pins.Tag_Of (Adaflight.Board.I2C4_SDA_Pin)))
      else (0, 0));

   --  Whether a started I2C bus uses a pin.
   function On_Started_Bus (Tag : Unsigned_8) return Boolean is
     (for some B in Adaflight.STM32.I2C.Bus =>
        Adaflight.STM32.I2C.Started (B) and then (Tag = Tags_Of (B).SCL or else Tag = Tags_Of (B).SDA));

   --  Whether no started I2C bus and no enabled function uses a pin. An LED
   --  strip with LEDs, a PPM or PWM receiver, motors, servos and serial
   --  ports take their pins later. Each other pin setting keeps its pin, but
   --  for card detection, the ESC serial line and pull resistors.
   function Pin_Free (Tag : Unsigned_8) return Boolean is
      package Owners renames Adaflight.CLI_Resources;
      package Map renames Adaflight.Serial_Feature_Map;
      Assigned : constant Map.Assignments := Adaflight.Config_Fix.Serial_Assignments (Config);
      function Feature (Mask : Unsigned_32) return Boolean is ((Runtime_Features and Mask) /= 0);
      --  The serial functions that open no port with their feature off.
      Closed : constant Unsigned_32 :=
        (if Feature (Adaflight.Config_Fix.Feature_GPS) then 0 else Map.Function_GPS)
        or (if Feature (Adaflight.Config_Fix.Feature_RX_Serial) then 0 else Map.Function_RX_Serial)
        or (if Feature (Adaflight.Config_Fix.Feature_ESC_Sensor) then 0 else Map.Function_ESC_Sensor)
        or (if Feature (Adaflight.Config_Fix.Feature_Telemetry) then 0
            else Map.Function_FrSky_Hub or Map.Function_HoTT or Map.Function_LTM or Map.Function_SmartPort
              or Map.Function_MAVLink or Map.Function_IBus);
      function Used (Port : Map.Port_Id) return Boolean is
        ((Map.Function_Mask (Adaflight.Config_Fix.Serial_Options, Assigned, Port) and not Closed) /= 0);
      Dev : Adaflight.Config_Groups.Motor_Dev_Config_Record renames Config.Motor_Config.Dev;

      function Set_For (O : Owners.Owner) return Boolean is
        (case O is
            when Owners.Motor | Owners.Servo | Owners.PPM | Owners.PWM | Owners.LED_Strip | Owners.Serial_TX
               | Owners.Serial_RX | Owners.Softserial_TX | Owners.Softserial_RX | Owners.I2C_SCL | Owners.I2C_SDA
               | Owners.SD_Card_Detect | Owners.ESC_Serial | Owners.Pullup | Owners.Pulldown => False,
            when others => (for some I in 0 .. Owners.Count (O) - 1 => Owners.Tag (Config, O, I) = Tag));
   begin
      if On_Started_Bus (Tag)
        or else (for some T of Adaflight.Board.Device_Tags => T = Tag)
        or else (for some O in Owners.Owner => Set_For (O))
      then
         return False;
      end if;
      if Adaflight.STM32.Motors.Uses_Pins (Config) then
         for M in 0 .. Adaflight.Config_Runtime.Motors_Of
                         (Config.Mixer_Config, Config.Custom_Motor_Mixer, (others => <>)) - 1
         loop
            if Dev.Io_Tags (Natural (Dev.Motor_Output_Reordering (M)) mod 8) = Tag then
               return False;
            end if;
         end loop;
      end if;
      if Adaflight.Build_Features.Servos and then (for some T of Config.Servo_Config.Dev.Io_Tags => T = Tag) then
         return False;
      end if;
      if Feature (Adaflight.Config_Fix.Feature_RX_Parallel_PWM)
        and then (for some T of Config.Pwm_Config.Io_Tags => T = Tag)
      then
         return False;
      end if;
      if Feature (Adaflight.Config_Fix.Feature_LED_Strip)
        and then Config.Led_Strip_Status_Mode_Config.Led_Configs (0) /= 0
        and then Config.Led_Strip_Config.Io_Tag = Tag
      then
         return False;
      end if;
      if Feature (Adaflight.Config_Fix.Feature_RX_PPM) and then Config.Ppm_Config.Io_Tag = Tag then
         return False;
      end if;
      for N of Adaflight.STM32.USART.UART_Set loop
         if Used (Adaflight.STM32.USART.Identifier (N))
           and then (Tag = Adaflight.STM32.USART.TX_Tag (N) or else Tag = Adaflight.STM32.USART.RX_Tag (N))
         then
            return False;
         end if;
      end loop;
      if Adaflight.Build_Features.Soft_Serial then
         for N in Adaflight.STM32.Soft_Serial.Port_Number loop
            if Adaflight.STM32.Soft_Serial.Present (N)
              and then Used (Map.Soft_Serial_1 + N - 1)
              and then (Tag = Adaflight.STM32.Soft_Serial.TX_Tag (N)
                        or else Tag = Adaflight.STM32.Soft_Serial.RX_Tag (N))
            then
               return False;
            end if;
         end loop;
      end if;
      return True;
   end Pin_Free;

   --  An I2C bus started on its pins, unless another function uses one. The first three have a speed setting, limited
   --  to the driver's range.
   procedure Start_I2C (B : Adaflight.STM32.I2C.Bus) is
      use Adaflight.STM32.I2C;
      Index : constant Natural := Bus'Pos (B);
      Tags  : constant I2C_Tags := Tags_Of (B);
      Speed : constant Speed_KHz :=
        (if Index in Config.I2c_Config'Range
         then Integer'Max
                (Speed_KHz'First, Integer'Min (Speed_KHz'Last, Integer (Config.I2c_Config (Index).Clock_Speed)))
         else Speed_KHz'Last);
   begin
      if On_Bus (B, Tags.SCL, Tags.SDA)
        and then Pin_Free (Tags.SCL)
        and then Pin_Free (Tags.SDA)
      then
         Init (B, Adaflight.Pins.Pin_Of (Natural (Tags.SCL)), Adaflight.Pins.Pin_Of (Natural (Tags.SDA)), Speed);
      end if;
   end Start_I2C;

   --  The gyro's start: the bus, the detection and initialization, the
   --  selection over the one position, the configuration's gyro checks, and
   --  what the MSP replies and the status report say about the sensors. A
   --  missing gyro flashes its code on a configured board and holds arming;
   --  a failed initialization flashes its code and resets.
   --  The SPI buses with their devices' select pins held first: the OSD
   --  chip's as the configuration names it.
   procedure Start_Buses is
   begin
      Adaflight.STM32.OSD.Preinit (Config);
      Adaflight.STM32.SD.Preinit (Config);
      Adaflight.STM32.Flash_Chip.Preinit (Config);
      Adaflight.STM32.RX_SPI.Preinit (Config);
      for B in Adaflight.STM32.I2C.Bus loop
         Start_I2C (B);
      end loop;
      if Adaflight.Board.Has_SPI1 then
         Adaflight.STM32.SPI.Init (Adaflight.STM32.SPI.SPI1, Adaflight.Board.SPI1_SCK_Pin, Adaflight.Board.SPI1_SDI_Pin,
                                   Adaflight.Board.SPI1_SDO_Pin);
      end if;
      if Adaflight.Board.Has_SPI2 then
         Adaflight.STM32.SPI.Init (Adaflight.STM32.SPI.SPI2, Adaflight.Board.SPI2_SCK_Pin, Adaflight.Board.SPI2_SDI_Pin,
                                   Adaflight.Board.SPI2_SDO_Pin);
      end if;
      if Adaflight.Board.Has_SPI3 then
         Adaflight.STM32.SPI.Init (Adaflight.STM32.SPI.SPI3, Adaflight.Board.SPI3_SCK_Pin, Adaflight.Board.SPI3_SDI_Pin,
                                   Adaflight.Board.SPI3_SDO_Pin);
      end if;
      if Adaflight.Board.Has_SPI4 then
         Adaflight.STM32.SPI.Init (Adaflight.STM32.SPI.SPI4, Adaflight.Board.SPI4_SCK_Pin, Adaflight.Board.SPI4_SDI_Pin,
                                   Adaflight.Board.SPI4_SDO_Pin);
      end if;
      if Adaflight.Board.Has_SPI5 then
         Adaflight.STM32.SPI.Init (Adaflight.STM32.SPI.SPI5, Adaflight.Board.SPI5_SCK_Pin, Adaflight.Board.SPI5_SDI_Pin,
                                   Adaflight.Board.SPI5_SDO_Pin);
      end if;
      if Adaflight.Board.Has_SPI6 then
         Adaflight.STM32.SPI.Init (Adaflight.STM32.SPI.SPI6, Adaflight.Board.SPI6_SCK_Pin, Adaflight.Board.SPI6_SDI_Pin,
                                   Adaflight.Board.SPI6_SDO_Pin);
      end if;
      Adaflight.STM32.Flash_Chip.Init (Config);
      Adaflight.STM32.SD.Init (Config);
   end Start_Buses;

   --  The OSD display with the OSD feature on; no display started turns the
   --  feature off until the next start.
   procedure Start_OSD is
      Disable : Boolean;
   begin
      Adaflight.STM32.OSD.Init (Config, (Runtime_Features and Adaflight.Config_Fix.Feature_OSD) /= 0, Disable);
      if Disable then
         Runtime_Features := Runtime_Features and not Adaflight.Config_Fix.Feature_OSD;
      end if;
      Adaflight.STM32.OSD.Configure (Config, Version_Text);
      if Adaflight.Build_Features.Menus then
         declare
            Columns, Rows : Unsigned_8;
         begin
            Adaflight.STM32.OSD.Dimensions (Columns, Rows);
            Adaflight.STM32.Menu.Init
              (Version_Text, Adaflight.Board.MCU_Name, Adaflight.Board.Board_Name, Adaflight.Board.Manufacturer_ID,
               Adaflight.STM32.OSD.Port_Present, Columns, Rows);
         end;
      end if;
   end Start_OSD;

   --  The devices found on the buses, as the status report and the board
   --  information count them: the gyro, the barometer on its bus, a flash
   --  chip, an OSD chip and a configured card slot.
   procedure Count_Bus_Devices is
      SPI : Natural := (if Ctx.Out_Views.State.Status.Sensors (Adaflight.MSP_Out.Gyro) then 1 else 0);
      I2C : Natural := 0;
   begin
      if Adaflight.STM32.Baro.Detected then
         case Adaflight.STM32.Baro.Bus_Type is
            when 1 => I2C := I2C + 1;
            when 2 => SPI := SPI + 1;
            when others => null;
         end case;
      end if;
      if Adaflight.STM32.Flash_Chip.Supported then
         SPI := SPI + 1;
      end if;
      if Adaflight.OSD_Task."=" (Adaflight.STM32.OSD.Device, Adaflight.OSD_Task.MAX7456) then
         SPI := SPI + 1;
      end if;
      if Adaflight.STM32.SD.Configured then
         SPI := SPI + 1;
      end if;
      Env.Status.SPI_Devices := Unsigned_8 (SPI);
      Env.Status.I2C_Devices := Unsigned_8 (I2C);
      Ctx.Out_Views.Common.Board.SPI_Devices := Env.Status.SPI_Devices;
      Ctx.Out_Views.Common.Board.I2C_Devices := Env.Status.I2C_Devices;
   end Count_Bus_Devices;

   --  The gyros' start, in the reference's order: each gyro the selection
   --  scans is looked for, the detected ones the setting enables are started,
   --  and the selection then keeps those whose rate and scale agree. The
   --  first enabled gyro gives the accelerometer and the readings' scale.
   procedure Start_Gyro is
      Inputs  : Adaflight.Gyro_Selection.Inputs;
      Rate    : Adaflight.Config_Fix.Gyro_Rate;
      Reports : array (0 .. Gyro_Count - 1) of Adaflight.STM32.Gyro.Report;
      Scan    : Adaflight.Gyro_Selection.Mask;
   begin
      if Adaflight.Board.Gyro_Clkin then
         Adaflight.STM32.Gyro_Clock.Set_Pin (Config.Gyro_Device_Config (0).Clk_In);
      end if;
      Inputs.Count := Gyro_Count;
      Inputs.Stored_Detected := Config.Gyro_Config.Gyros_Detected;
      Inputs.Enabled_Setting := Config.Gyro_Config.Gyro_Enabled_Bitmask;
      for G in Reports'Range loop
         Inputs.Configured (G) := G = 0 or else Config.Gyro_Device_Config (G).Bus_Type /= 0;
      end loop;
      Scan := Adaflight.Gyro_Selection.Scanned (Inputs);
      for G in Reports'Range loop
         if (Scan and 2 ** G) /= 0 then
            Adaflight.STM32.Gyro.Detect
              (G, Config.Gyro_Config.Gyro_Hardware_Lpf, Config.Gyro_Config.Gyro_High_Fsr /= 0, Reports (G));
         end if;
         Inputs.Present (G) := Reports (G).Found;
      end loop;
      Adaflight.Gyro_Selection.Choose (Inputs, Selection);
      for G in Reports'Range loop
         if (Selection.Enabled and 2 ** G) /= 0 then
            Adaflight.STM32.Gyro.Init
              (G, Config.Gyro_Config.Gyro_Hardware_Lpf, Config.Gyro_Config.Gyro_High_Fsr /= 0,
               Config.Accelerometer_Config.Acc_Hardware, Reports (G));
            if Reports (G).Init_Failed then
               Adaflight.STM32.Failure_Flashes.Mode (Failure_Gyro_Init_Failed);
            end if;
            Inputs.Reports (G) := (Sample_Rate_Hz     => Reports (G).Sample_Rate_Hz,
                                   Scale              => Reports (G).Scale,
                                   Overflow_Protected => Reports (G).Overflow_Protected);
         end if;
      end loop;
      Adaflight.Gyro_Selection.Choose (Inputs, Selection);
      if Selection.First in Reports'Range then
         Active_Gyro := Selection.First;
      end if;
      Gyro_Report := Reports (Active_Gyro);
      Adaflight.STM32.Gyro.Set_Active (Active_Gyro);
      if not Selection.Found then
         if Config.System_Config.Configuration_State /= 0 then
            Indicate_Failure (Failure_Missing_Acc, 2);
         end if;
         Env.Status.Arming_Disabled (Adaflight.Arming.No_Gyro) := True;
         Ctx.Out_Views.State.Status.Arming_Disabled (Adaflight.Arming.No_Gyro) := True;
         return;
      end if;
      Config.Gyro_Config.Gyros_Detected := Selection.Stored_Detected;
      Config.Gyro_Config.Gyro_Enabled_Bitmask := Selection.Enabled_Setting;
      Rate := Adaflight.Config_Fix.Gyro_Rate (Natural'Min (Selection.Sample_Rate_Hz, 32_000));
      Adaflight.Config_Fix.Fix_Gyro (Config, Rate, Adaflight.STM32.Clocks.Limits_DShot_Telemetry);
      Ctx.Gyro_Sample_Rate_Hz := Rate;
      Ctx.Out_Views.Common.Board.Gyro_Rate_Hz := Unsigned_32 (Rate);
      Ctx.Out_Views.State.Status.Sensors (Adaflight.MSP_Out.Gyro) := True;
      Ctx.Out_Views.State.Status.Sensors (Adaflight.MSP_Out.Acc) := Gyro_Report.Acc_Found;
      Ctx.Out_Views.Detected_Flags := Selection.Detected;
      Ctx.Out_Views.Enabled_Gyros := Selection.Enabled;
      Ctx.Out_Views.Hardware.Detected (Adaflight.MSP_Hardware_Out.Gyro) := Gyro_Report.Hardware;
      Ctx.Out_Views.Hardware.Detected (Adaflight.MSP_Hardware_Out.Acc) := Gyro_Report.Acc_Hardware;
      Ctx.Out_Views.Hardware.Gyro_Count := Gyro_Count;
      for G in Reports'Range loop
         Ctx.Out_Views.Hardware.Detected_Gyros (G + 1) := Reports (G).Hardware;
         Env.Gyros (G).Hardware := Natural (Reports (G).Hardware);
      end loop;
      Env.Gyros_Enabled := Selection.Enabled;
      Env.Acc.Detected := Gyro_Report.Acc_Found;
      Env.Acc.Hardware := Gyro_Report.Acc_Hardware;
      Env.Raw_Gyro_ICM456 := Gyro_Report.ICM456xx;
   end Start_Gyro;

   --  The loop units' settings from the configuration once the gyro is
   --  known: the sample period from its rate, the loop ratio from the PID
   --  loop setting, and the PID loop's time from both. Also the gyro filters
   --  with the gyro's scale, the accelerometer at its sample rate and count
   --  for one g, and the attitude estimate.
   procedure Init_Loop_Units is
      Acc_Hz : Adaflight.Accelerometer.Sample_Rate := 1_000;
   begin
      if Selection.Sample_Rate_Hz > 0 then
         Sample_Us := Scheduler.Period_Us (Adaflight.Core_Loop.Loop_Time_Us (Selection.Sample_Rate_Hz, 1));
      end if;
      Loop_Ratio := Adaflight.Core_Loop.Loop_Ratio'Max (1,
                      Adaflight.Core_Loop.Loop_Ratio (Natural'Max (1, Natural (Config.Pid_Config.Pid_Process_Denom))));
      Loop_Time_Us :=
        Positive'Max (100, Positive'Min
          (Adaflight.Blackbox.Loop_Time_Us'Last,
           (if Selection.Sample_Rate_Hz > 0
            then Adaflight.Core_Loop.Loop_Time_Us (Selection.Sample_Rate_Hz, Loop_Ratio)
            else Positive (Sample_Us) * Loop_Ratio)));
      Gyro_Settings := Adaflight.Config_Runtime.Gyro_Settings_Of
        (G => Config.Gyro_Config, N => Config.Dyn_Notch_Config, R => Config.Rpm_Filter_Config,
         Device => Config.Gyro_Device_Config (0), Board => Config.Board_Alignment, Motor => Config.Motor_Config,
         Sample_Time_Us => Adaflight.PID_Config.Loop_Time_Us (Sample_Us), Loop_Time_Us => Loop_Time_Us,
         Scale => Selection.Scale, Mix => Config.Mixer_Config, Custom => Config.Custom_Motor_Mixer,
         Overflow_Protected => Selection.Overflow_Protected);
      --  Each of the board's gyros at its own placement, and the enabled ones
      --  in the readings; the first stays in them when no gyro was found.
      for G in 0 .. Gyro_Count - 1 loop
         Gyro_Settings.Sensors (G) := Adaflight.Config_Runtime.Gyro_Placement_Of (Config.Gyro_Device_Config (G));
         Gyro_Settings.Enabled (G) :=
           (Selection.Enabled and 2 ** G) /= 0 or else (G = 0 and then Selection.Enabled = 0);
      end loop;
      Gyro_Settings.Motor_Telemetry := Adaflight.STM32.Motors.Telemetry_Configured (Config);
      --  A wing build has no yaw spin recovery.
      if Adaflight.Build_Features.Wing then
         Gyro_Settings.Yaw_Spin := Adaflight.Gyro_Filters.Off;
      end if;
      Adaflight.Gyro_Filters.Init (Gyro_State, Gyro_Settings);
      Adaflight.Debug.Select_Mode (Adaflight.STM32.Debug_Values.State, Config.System_Config.Debug_Mode);
      Adaflight.STM32.Control.Next.Recording :=
        Adaflight.PID_Debug.Shows_Controller (Adaflight.Debug.Selected_Mode (Adaflight.STM32.Debug_Values.State));
      Adaflight.STM32.Debug_Values.Axis := Gyro_Settings.Debug_Axis;
      if Gyro_Report.Acc_Sample_Rate_Hz in 1 .. 10_000 then
         Acc_Hz := Gyro_Report.Acc_Sample_Rate_Hz;
      end if;
      Acc_Settings := Adaflight.Config_Runtime.Accelerometer_Settings_Of
        (A => Config.Accelerometer_Config, Device => Config.Gyro_Device_Config (Active_Gyro),
         Board => Config.Board_Alignment, Sample_Rate_Hz => Acc_Hz, One_G => Gyro_Report.One_G,
         Features => Config.Feature_Config.Enabled_Features);
      Adaflight.Accelerometer.Init (Acc_State, Acc_Settings);
      Adaflight.Accelerometer.Activate (Acc_State, Acc_Settings, Stored_Acc_Zero);
      Attitude_Period_Fast_Us :=
        Scheduler.Time_Delta'Max
          (100, Scheduler.Time_Delta
                  (1_000_000 * Natural'Max (1, Natural (Config.Imu_Config.Imu_Process_Denom)) / Acc_Hz));
      Att_Config := Adaflight.Attitude.Configure
        (Adaflight.Config_Runtime.Attitude_Settings_Of (Config.Imu_Config, Config.Throttle_Correction_Config));
      Adaflight.Attitude.Init (Att_State);
      Adaflight.Gyro_Filters.Start_Calibration (Gyro_State, Gyro_Settings, First_Arm => False);
      Loop_Units_Started := True;
   end Init_Loop_Units;

   --  The gyro's lowpass, notch, dynamic notch and RPM filter settings read
   --  again from the configuration at the running sample and loop times, and
   --  the filters set up again; the calibration stays.
   procedure Reload_Gyro_Filters is
      Fresh : Adaflight.Gyro_Filters.Settings;
      Next  : Adaflight.Gyro_Filters.Settings := Gyro_Settings;
   begin
      Fresh := Adaflight.Config_Runtime.Gyro_Settings_Of
        (G => Config.Gyro_Config, N => Config.Dyn_Notch_Config, R => Config.Rpm_Filter_Config,
         Device => Config.Gyro_Device_Config (0), Board => Config.Board_Alignment, Motor => Config.Motor_Config,
         Sample_Time_Us => Adaflight.PID_Config.Loop_Time_Us (Sample_Us), Loop_Time_Us => Loop_Time_Us,
         Scale => Selection.Scale, Mix => Config.Mixer_Config, Custom => Config.Custom_Motor_Mixer,
         Overflow_Protected => Selection.Overflow_Protected);
      Next.LPF1_Type := Fresh.LPF1_Type;
      Next.LPF1_Static_Hz := Fresh.LPF1_Static_Hz;
      Next.LPF1_Dyn_Min_Hz := 0;
      Next.LPF1_Dyn_Max_Hz := Fresh.LPF1_Dyn_Max_Hz;
      Next.LPF1_Dyn_Min_Hz := Fresh.LPF1_Dyn_Min_Hz;
      Next.LPF1_Dyn_Expo := Fresh.LPF1_Dyn_Expo;
      Next.LPF2_Type := Fresh.LPF2_Type;
      Next.LPF2_Static_Hz := Fresh.LPF2_Static_Hz;
      Next.Notch1_Hz := Fresh.Notch1_Hz;
      Next.Notch1_Cutoff := Fresh.Notch1_Cutoff;
      Next.Notch2_Hz := Fresh.Notch2_Hz;
      Next.Notch2_Cutoff := Fresh.Notch2_Cutoff;
      Next.Dynamic_Notch := Fresh.Dynamic_Notch;
      Next.RPM := Fresh.RPM;
      Gyro_Settings := Next;
      Adaflight.Gyro_Filters.Init_Filters (Gyro_State, Gyro_Settings);
   end Reload_Gyro_Filters;

   --  The RC commands, the controller and the mixer take their settings from
   --  the configuration. Disarmed, every part starts over with them. Armed,
   --  only the parts that a change names do. The OSD takes the values that it
   --  shows of the selected profiles.
   procedure Reload_Loop_Settings (Changed : Adaflight.STM32.Control.Loop_Parts) is
      Again : constant Adaflight.STM32.Control.Loop_Parts :=
        (if Adaflight.STM32.Pilot.Armed then Changed else Adaflight.STM32.Control.Every_Part);
   begin
      Adaflight.STM32.Pilot.Configure (Config, Runtime_Features, Pilot_Facts);
      if Again.RC_Commands then
         Adaflight.STM32.Pilot.Reload_RC_Commands;
      end if;
      Adaflight.Gyro_Filters.Init_Yaw_Spin_Recovery
        (Gyro_State, Gyro_Settings,
         Natural (Float'Truncation
           (Adaflight.STM32.Limits.Within (Adaflight.STM32.Pilot.Max_Rate (Adaflight.Axes.Yaw), 0.0, 10_000.0))));
      Adaflight.STM32.Control.Reload (Config, Runtime_Features, Again, Unsigned_16 (Bat.Voltage.Display_Filtered));
      Adaflight.STM32.OSD.Take_Profiles (Config);
   end Reload_Loop_Settings;

   --  Builds position estimator, hold, rescue, arming and GPS status settings
   --  from the configuration.
   procedure Take_Hold_Settings is
   begin
      Pos_Settings :=
        Adaflight.Config_Runtime.Position_Estimator_Settings_Of (Config.Position_Config, Config.Pos_Hold_Config);
      --  A wing build's position hold group has no position source, so both
      --  sources stay allowed.
      if Adaflight.Build_Features.Wing then
         Pos_Settings.Horizontal := Adaflight.Position_Estimator.Auto;
      end if;
      Alt_Hold_Settings := Adaflight.Config_Runtime.Altitude_Hold_Settings_Of
        (Config.Autopilot_Config, Config.Alt_Hold_Config, Config.Rx_Config);
      Control_Settings := Adaflight.Config_Runtime.Position_Control_Settings_Of
        (Config.Autopilot_Config, Config.Rc_Controls_Config, Rescue_Plan => Plan_Built);
      Rescue_Settings := Adaflight.Config_Runtime.GPS_Rescue_Settings_Of
        (Config.Gps_Rescue_Config, Config.Autopilot_Config, Config.Gps_Config);
      Adaflight.STM32.Pilot.Take_Hold_Settings (Config.Gps_Rescue_Config, Config.Autopilot_Config);
      Adaflight.STM32.GPS.Take_Home_Settings
        (Config.Gps_Rescue_Config.Min_Sats, Set_Home_Once => Config.Gps_Config.Gps_Set_Home_Point_Once);
      Adaflight.STM32.Radio.Take_Loss_Policy (Config);
      Hold_Settings_Taken := True;
   end Take_Hold_Settings;

   --  The pilot takes its mode ranges from the configuration, and the tasks
   --  that wait for a range start or stop with it. A heading hold that stops
   --  gives its yaw back.
   procedure Reload_Modes is
      Held : constant Boolean := Scheduler.Enabled (Sched, Scheduler.Mag_Hold);
   begin
      Adaflight.STM32.Pilot.Reload_Modes (Config);
      Scheduler.Set_Task_Enabled (Sched, Scheduler.PINIO_Box, Adaflight.STM32.PINIO.Task_Enabled);
      Adaflight.Task_Init.Update_Mode_Gated_Enables
        (Sched, (Mag => Adaflight.Build_Features.Compass, others => False), Adaflight.STM32.Compass.Detected,
         Adaflight.STM32.Pilot.Heading_Hold_Configured);
      if Held and then not Scheduler.Enabled (Sched, Scheduler.Mag_Hold) then
         Adaflight.Position_Control.Disable_Yaw_Control (Pos_Hold_State.Control);
         Adaflight.STM32.Pilot.Set_Autopilot_Yaw (False, 0.0);
      end if;
   end Reload_Modes;

   --  The scheduler with the tasks the image serves: the system load, the
   --  main and serial tasks, the realtime gyro, filter and PID tasks, the
   --  accelerometer and attitude tasks, and the receiver task whose check
   --  finds no frames yet.
   procedure Init_Scheduler is
      Options : constant Adaflight.Task_Init.Options :=
        (Accel => True, Beeper => True, Sag_Compensation => True, OSD => True, CMS => Adaflight.Build_Features.Menus,
         GPS => Adaflight.Build_Features.GPS, GPS_Rescue => Adaflight.Build_Features.GPS, Alt_Hold => Adaflight.Build_Features.GPS, Pos_Hold => Adaflight.Build_Features.GPS, Telemetry => True,
         VTX_Control => True, VTX_Driver => True, PINIO_Box => True, ESC_Sensor => True, RC_Device => True,
         Rangefinder => Adaflight.Build_Features.Rangefinder, OSD_Custom_Text => True,
         Gimbal => Adaflight.Build_Features.Gimbal, ADC_Internal => True,
         LED_Strip => Adaflight.Build_Features.LED_Strip, Transponder => Adaflight.Build_Features.Transponder,
         Baro => Adaflight.STM32.Baro.Detected, Mag => Adaflight.Build_Features.Compass,
         Pitot => Adaflight.Build_Features.Pitot, Optical_Flow => Adaflight.Build_Features.Optical_Flow,
         Dashboard => Adaflight.Build_Features.Dashboard,
         Camera_Control => Adaflight.Board.Camera_Control_Tag /= 0,
         Stack_Check => Adaflight.Build_Features.Stack_Check, others => False);
      --  The options the build has, as the reference's defines give them for
      --  this board, which number the tasks.
      Holds : constant Boolean :=
        Adaflight.Build_Features.Flash_KB >= 1024
        or else (Adaflight.Build_Features.GPS
                 and then (Adaflight.Build_Features.Flight_Plan or else not Adaflight.Build_Features.Wing));
      Build   : constant Adaflight.Task_Init.Options :=
        (GPS | GPS_Rescue => Adaflight.Build_Features.GPS, Alt_Hold | Pos_Hold => Holds,
         Mag => Adaflight.Build_Features.Compass, Baro => Adaflight.Build_Features.Barometer,
         Rangefinder => Adaflight.Build_Features.Rangefinder, Optical_Flow => Adaflight.Build_Features.Optical_Flow,
         Pitot => Adaflight.Build_Features.Pitot, Dashboard => Adaflight.Build_Features.Dashboard,
         LED_Strip => Adaflight.Build_Features.LED_Strip, Transponder => Adaflight.Build_Features.Transponder,
         Stack_Check => Adaflight.Build_Features.Stack_Check, CMS => Adaflight.Build_Features.Menus,
         Camera_Control => Adaflight.Board.Camera_Control_Tag /= 0,
         RC_Stats => Adaflight.Build_Features.Flash_KB >= 1024,
         Gimbal => Adaflight.Build_Features.Gimbal, BST | DroneCAN => False, others => True);
      Inputs  : Adaflight.Task_Init.Inputs;
   begin
      Sched_Settings := Adaflight.Config_Runtime.Scheduler_Settings_Of
        (Config.Scheduler_Config, Cycles_Per_Us => Adaflight.STM32.Time.Cycles_Per_Us,
         Delay_Limit_Us => Delay_Limit_Us, Gyro_Period_Us => Sample_Us, Debug_Mode => Config.System_Config.Debug_Mode);
      Inputs.Serial_Update_Rate_Hz :=
        Adaflight.Task_Init.Rate_Hz (Natural'Max (1, Natural (Config.Serial_Config.Serial_Update_Rate_Hz)));
      Inputs.Voltage_Meter := Adaflight.Battery."/=" (Bat_Settings.Voltage_Meter, Adaflight.Battery.None);
      Inputs.Current_Meter := Adaflight.Battery."/=" (Bat_Settings.Current_Meter, Adaflight.Battery.None);
      Inputs.Voltage_Alerts := Bat_Settings.Voltage_Alerts;
      Inputs.Consumption_Alerts := Bat_Settings.Consumption_Alerts;
      Inputs.Sag_Compensation := Bat_Settings.Sag_Compensation;
      Inputs.Gyro_Detected := Selection.Found;
      Inputs.Gyro_Sample_Looptime_Us := Sample_Us;
      Inputs.Gyro_Target_Looptime_Us := Scheduler.Time_Delta (Loop_Time_Us);
      Inputs.Acc_Detected := Gyro_Report.Acc_Found;
      Inputs.Acc_Sample_Rate_Hz := Gyro_Report.Acc_Sample_Rate_Hz;
      Inputs.Feature_OSD := (Runtime_Features and Adaflight.Config_Fix.Feature_OSD) /= 0;
      Inputs.Feature_GPS := (Runtime_Features and Adaflight.Config_Fix.Feature_GPS) /= 0;
      Inputs.Feature_ESC_Sensor := (Runtime_Features and Adaflight.Config_Fix.Feature_ESC_Sensor) /= 0;
      Inputs.Feature_Telemetry := (Runtime_Features and Adaflight.Config_Fix.Feature_Telemetry) /= 0;
      Inputs.Feature_Dashboard := (Runtime_Features and Adaflight.Config_Fix.Feature_Dashboard) /= 0;
      Inputs.Feature_Transponder := (Runtime_Features and Adaflight.Config_Fix.Feature_Transponder) /= 0;
      Inputs.Receiver :=
        (case Config.Rx_Config.Serialrx_Provider is
            when 8      => Adaflight.Task_Init.Jeti_ExBus,
            when 9      => Adaflight.Task_Init.CRSF,
            when others => Adaflight.Task_Init.Other_Receiver);
      Inputs.PINIO_Box_Enabled := Adaflight.STM32.PINIO.Task_Enabled;
      Adaflight.Dispatch.Enable (Delayed);
      Inputs.Dispatch_Enabled := Delayed.Enabled;
      Inputs.RC_Device_Enabled := Adaflight.STM32.RunCam.Enabled;
      Inputs.Rangefinder_Detected := Adaflight.STM32.Rangefinder.Detected;
      Inputs.Baro_Detected := Adaflight.STM32.Baro.Detected;
      Inputs.Pitot_Configured := Adaflight.STM32.Pitot.Configured;
      Inputs.Optical_Flow_Detected := Adaflight.STM32.Optical_Flow.Detected;
      Inputs.Feature_Optical_Flow := (Runtime_Features and Adaflight.Config_Fix.Feature_Optical_Flow) /= 0;
      Inputs.Mag_Detected := Adaflight.STM32.Compass.Detected;
      Inputs.Mag_Mode_Present := Adaflight.STM32.Pilot.Heading_Hold_Configured;
      Inputs.Feature_Rangefinder := (Runtime_Features and Adaflight.Config_Fix.Feature_Rangefinder) /= 0;
      Inputs.Feature_LED_Strip := (Runtime_Features and Adaflight.Config_Fix.Feature_LED_Strip) /= 0;
      Inputs.OSD_Framerate_Hz :=
        Adaflight.Task_Init.Rate_Hz (Natural'Max (1, Natural (Config.Osd_Config.Framerate_Hz)));
      Inputs.OSD_Display_Port := Adaflight.STM32.OSD.Port_Present;
      Adaflight.Task_Init.Init (Sched, Sched_Settings, Adaflight.STM32.Time.Cycle_Count, Options, Inputs, Build);
      if Adaflight.STM32.Rangefinder.Detected then
         Scheduler.Reschedule
           (Sched, Sched_Settings, Scheduler.Rangefinder,
            Scheduler.Time_Delta (1_000 * Natural'Min (1_000, Adaflight.STM32.Rangefinder.Period_Ms)));
      end if;
      if Adaflight.STM32.Optical_Flow.Detected and then Adaflight.STM32.Optical_Flow.Period_Us > 0 then
         Scheduler.Reschedule
           (Sched, Sched_Settings, Scheduler.Optical_Flow,
            Scheduler.Time_Delta (Natural'Min (1_000_000, Adaflight.STM32.Optical_Flow.Period_Us)));
      end if;
   end Init_Scheduler;

   --  The command line takes the port: an interactive session from the hash
   --  mark, a configurator session from the start of text.
   procedure Enter_Command_Line (Interactive : Boolean) is
   begin
      Terminal.Enter (Session, Into, Interactive, Now_Ms);
   end Enter_Command_Line;

   --  An MSP message's DShot commands to a motor or to all of them, each
   --  queued or sent at once by its type, with the motors disabled around
   --  blocking ones; another type sends nothing.
   procedure Send_DShot_Commands (E : Adaflight.MSP_Control_In.Effects) is
   begin
      if E.Motors_Off then
         Adaflight.STM32.DShot_Output.Disable;
      end if;
      for I in 0 .. E.DShot_Commands - 1 loop
         if E.DShot_Type <= 1 then
            Adaflight.STM32.DShot_Output.Write_Command
              (E.DShot_Motor, Adaflight.STM32.Control.Motor_Count, E.DShot_Values (I),
               (if E.DShot_Type = 1 then Adaflight.DShot_Command.Blocking else Adaflight.DShot_Command.Inline));
         end if;
      end loop;
      if E.Motors_Off then
         Adaflight.STM32.DShot_Output.Enable;
      end if;
   end Send_DShot_Commands;

   --  The MSP reboot modes the board serves: the firmware, the ROM
   --  bootloader, and mass storage mode with file dates in local time or
   --  in UTC; the others leave the board running.
   Firmware_Reboot         : constant := 0;
   ROM_Bootloader_Reboot   : constant := 1;
   Mass_Storage_Reboot     : constant := 2;
   Mass_Storage_UTC_Reboot : constant := 3;

   --  A reset into mass storage mode. The clock's time, moved by an offset
   --  in minutes, goes with it for that mode's file dates, zero without a
   --  clock.
   procedure Reset_To_Mass_Storage (Offset_Minutes : Integer_16)
     with No_Return;

   procedure Reset_To_Mass_Storage (Offset_Minutes : Integer_16) is
      Time_Ms : Integer_64 := 0;
   begin
      if Adaflight.STM32.RTC.Has_Time then
         Time_Ms := Adaflight.STM32.RTC.Now_Ms + Integer_64 (Offset_Minutes) * 60_000;
      end if;
      Adaflight.STM32.MCU.Reset_To_Mass_Storage ((if Time_Ms > 0 then Unsigned_64 (Time_Ms) else 0));
   end Reset_To_Mass_Storage;

   --  One command through the processor with its request, the effects it
   --  asks for, and a requested write of the configuration with its read
   --  back; the reply stays in the stream.
   --  A camera key from the sticks or MSP; the OSD's refresh pause ends so
   --  the camera's menu has the screen.
   procedure Press_Camera_Key (Code : Unsigned_8; Hold_Ms : Adaflight.Camera_Control.Hold_Time) is
      OSD_Reset : Boolean;
   begin
      Adaflight.STM32.Camera_Control.Key_Press (Code, Hold_Ms, OSD_Reset);
      if OSD_Reset then
         Adaflight.STM32.OSD.Resume_Refresh;
      end if;
   end Press_Camera_Key;

   --  The settings written and read back as an MSP save does, with a stale
   --  VTX table loaded again.
   procedure Save_Settings is
      Unused_Success : Boolean;
   begin
      Write_Configuration;
      Load_Configuration (Unused_Success);
      if VTX_Table_Stale then
         VTX_Table_Stale := False;
         Adaflight.STM32.VTX.Reload_Table (Config);
      end if;
   end Save_Settings;

   --  The arming disable reasons, the selected profiles and the reboot
   --  requirement into the status replies.
   procedure Report_Status is
      Status : Adaflight.MSP_Out.Status_Values renames Ctx.Out_Views.State.Status;
   begin
      Status.Arming_Disabled := Adaflight.STM32.Pilot.Disabled;
      Env.Status.Arming_Disabled := Adaflight.STM32.Pilot.Disabled;
      Status.PID_Profile := Natural'Min (Adaflight.MSP_Out.PID_Profile_Count - 1,
                                         Natural (Config.System_Config.Pid_Profile_Index));
      Status.Rate_Profile := Natural'Min (Adaflight.MSP_Out.Control_Rate_Profile_Count - 1,
                                          Natural (Config.System_Config.Active_Rate_Profile));
      Status.Battery_Profile := Natural'Min (Adaflight.MSP_Out.Battery_Profile_Count - 1,
                                             Natural (Config.System_Config.Active_Battery_Profile));
      Status.Reboot_Required :=
        MSP_Reboot_Required or else (Adaflight.Build_Features.Menus and then Adaflight.STM32.Menu.Reboot_Required);
   end Report_Status;

   --  Takes the OSD's settings again after a change over MSP or in the menu.
   --  The scheduler ignores the time that this takes.
   procedure Reload_OSD is
   begin
      Adaflight.STM32.OSD.Configure (Config, Version_Text);
      Scheduler.Ignore_Task_Exec_Time (Sched);
   end Reload_OSD;

   --  The flash read's reply, built in the reply buffer from reads of the
   --  flash chip.
   procedure Answer_Flash_Read (Request : Adaflight.Bytes.Byte_Array; Room : Positive) with No_Inline is
      package FR renames Adaflight.MSP_Flash_Read;
      S      : FR.State;
      Length : Natural;
   begin
      FR.Start (S, FR.Parse (Request), Room, Adaflight.STM32.Flash_Chip.Summary.Size, Reply);
      while FR.Next_Count (S) > 0 loop
         declare
            Data  : Adaflight.Bytes.Byte_Array (0 .. FR.Next_Count (S) - 1);
            Count : Natural;
         begin
            Adaflight.STM32.Flash_Chip.Read (FR.Next_Address (S), Data, Count);
            if Count = 0 then
               FR.Stop (S);
            else
               FR.Feed (S, Data (0 .. Count - 1), Reply);
            end if;
         end;
      end loop;
      FR.Finish (S, Reply, Length);
      Adaflight.Stream_Buffers.Advance (Stream, Length);
      Result := MSP.Ack;
      MSP.Clear (Effects);
   end Answer_Flash_Read;

   procedure Refresh_Views;
   procedure Refresh_State (Part : Adaflight.MSP_Out.Part) with No_Inline;
   --  The confirmation of a PID profile change: as many beeps as its number.
   procedure Confirm_PID_Profile;

   --  Whether a request reads the OSD configuration, alone or as one of
   --  several replies.
   function Reads_OSD_Config (Command : Unsigned_16; Request : Adaflight.Bytes.Byte_Array) return Boolean is
     (Command = Adaflight.MSP_OSD_Out.OSD_Config_Command
      or else (Command = MSP.Multiple_Command
               and then (for some Code of Request => Unsigned_16 (Code) = Adaflight.MSP_OSD_Out.OSD_Config_Command)));

   --  The OSD state that an OSD configuration or warnings read reports, for a
   --  request from the MSP display port's serial port or another link.
   procedure Refresh_OSD
     (Command : Unsigned_16; Request : Adaflight.Bytes.Byte_Array; From_Display_Port : Boolean) is
   begin
      Ctx.Out_Views.OSD.Device := Adaflight.STM32.OSD.Device;
      Ctx.Out_Views.OSD.Elements := Adaflight.OSD_Element_List.Of_Build
        (GPS => Adaflight.Build_Features.GPS, Flight_Plan => Adaflight.Plan_Build.Enabled,
         Wing => Adaflight.Build_Features.Wing, Position_Hold => Adaflight.Build_Features.GPS,
         Pitot => Adaflight.Build_Features.Pitot);
      if Reads_OSD_Config (Command, Request) then
         Adaflight.STM32.OSD.Check_Ready (Config, Adaflight.STM32.Pilot.Armed, Ctx.Out_Views.OSD.Device_Ready);
      end if;
      if Command = Adaflight.MSP_OSD_Out.OSD_Warnings_Command then
         OSD_Frames.Warning
           (Ctx.Out_Views.OSD.Warning_Line, Ctx.Out_Views.OSD.Warning_Blinking, Ctx.Out_Views.OSD.Warning_Severity);
      end if;
      Ctx.Out_Views.OSD.VTX_Port := From_Display_Port;
   end Refresh_OSD;

   --  The board values that a common read reports, for a request from the MSP
   --  display port's serial port or another link. A meter read takes fresh
   --  battery readings.
   procedure Refresh_Common (Command : Unsigned_16; From_Display_Port : Boolean) is
   begin
      if Command in Adaflight.MSP_Common_Out.Voltage_Meters_Command | Adaflight.MSP_Common_Out.Current_Meters_Command
      then
         Refresh_State (Adaflight.MSP_Out.Battery_Part);
      end if;
      Ctx.Out_Views.Common.VTX_Port := From_Display_Port;
      Ctx.Out_Views.Common.Board.Acc_Needs_Calibration := not Acc_Has_Been_Calibrated;
      Ctx.Out_Views.Common.Board.Configuration_State := Config.System_Config.Configuration_State;
      for K in Ctx.Out_Views.Common.Board.Identifier'Range loop
         Ctx.Out_Views.Common.Board.Identifier (K) := Character'Val (Config.System_Config.Board_Identifier (K - 1));
      end loop;
      Ctx.Out_Views.Common.Board.Motor_Protocol_Disabled := not Adaflight.STM32.Motors.Uses_Pins (Config);
      Ctx.Out_Views.Common.Board.RX_Bind :=
        Adaflight.RX_Bind.Bind_For
          (Adaflight.STM32.Radio.Source, Adaflight.STM32.Radio.Serial_Protocol,
           Natural (Config.Rx_Spi_Config.Rx_Spi_Protocol)) not in Adaflight.RX_Bind.No_Bind;
   end Refresh_Common;

   --  Refreshes the views, then reads recorder, OSD, motor and video
   --  transmitter state and the request's link. A command that only brings
   --  runtime data needs none of it, and neither does a tuning read or a
   --  craft name read. A state command needs one state part. An OSD read
   --  needs OSD state alone. A common read needs the values that
   --  Refresh_Common sets.
   procedure Take_Context
     (Command : Unsigned_16; Request : Adaflight.Bytes.Byte_Array; Source : Adaflight.MSP_Control_In.Link;
      From_Display_Port : Boolean; From_Telemetry : Boolean) with No_Inline
   is
   begin
      Refresh_Views;
      Ctx.OSD_Port := Adaflight.STM32.OSD.Port_Present;
      Ctx.Font_Write_Taken := Adaflight.STM32.OSD.Font_Write_Taken;
      Ctx.Log := Adaflight.STM32.Blackbox.Recorder;
      Ctx.Out_Views.Hardware.Rate_Denom := Adaflight.Blackbox.Rate_Denominator (Ctx.Log);
      Ctx.Out_Views.Hardware.P_Ratio := Adaflight.Blackbox.P_Ratio (Ctx.Log);
      Ctx.Loop_Time := Loop_Time_Us;
      Refresh_OSD (Command, Request, From_Display_Port);
      Ctx.Motors := Adaflight.STM32.Control.Motor_Count;
      Ctx.Motor_Outputs := Adaflight.STM32.Four_Way.ESC_Count;
      Ctx.Passthrough_Open := False;
      if Command = MSP.Set_Passthrough_Command and then Request'Length >= 1
        and then Request (Request'First) = MSP.Passthrough_Serial_Id
      then
         declare
            Unused_Baud     : Unsigned_32;
            Unused_Mode     : Unsigned_8;
            Unused_Options  : Unsigned_32;
            Unused_Callback : Boolean;
         begin
            Adaflight.STM32.Passthrough.Port_State
              ((if Request'Length >= 2 then Interfaces.Integer_32 (Request (Request'First + 1)) else 0),
               Ctx.Passthrough_Open, Unused_Baud, Unused_Mode, Unused_Options, Unused_Callback);
         end;
      end if;
      Ctx.Motor_Device := Adaflight.STM32.Motors.Device;
      Ctx.VTX_Device := Adaflight.STM32.VTX.Device;
      Ctx.VTX_Table := Adaflight.STM32.VTX.Table;
      Ctx.Out_Views.VTX_Status := Adaflight.STM32.VTX.Status;
      Adaflight.STM32.VTX.Peripheral
        (Ctx.Out_Views.Peripheral.VTX_Device, Ctx.Out_Views.Peripheral.VTX_Pit_Mode,
         Ctx.Out_Views.Peripheral.VTX_Ready, Ctx.Out_Views.Peripheral.VTX_Type);
      Refresh_Common (Command, From_Display_Port);
      Ctx.Control.From_Telemetry := From_Telemetry;
      Ctx.Control.RX_SPI_Active := (Runtime_Features and Adaflight.Config_Fix.Feature_RX_SPI) /= 0;
      Ctx.Control.Source := Source;
      Ctx.Control.MSC_Ready := Adaflight.STM32.Mass_Storage_Mode.Ready (Config);
      Ctx.Three_D := (Runtime_Features and Adaflight.Config_Fix.Feature_3D) /= 0;
   end Take_Context;

   --  One command through the processor, with the link it came in on. A
   --  request that came in on the MSP display port's serial port gets the
   --  replies its device expects, and one from the telemetry link's MSP
   --  tunnel is marked as such.
   procedure Process_Command
     (Command : Unsigned_16; Request : Adaflight.Bytes.Byte_Array; Source : Adaflight.MSP_Control_In.Link;
      From_Display_Port : Boolean; From_Telemetry : Boolean; Room : Positive)
   is
      Unused_Success : Boolean;
      Asked          : Adaflight.Arming.Outputs;
   begin
      Adaflight.Stream_Buffers.Init (Stream, 0, Room);
      if Adaflight.MSP_Out.Handles (Command) or else Adaflight.MSP_Tuning_Out.Handles (Command)
        or else Adaflight.MSP_Common_Out.Handles (Command)
        or else Command in Adaflight.MSP_OSD_Out.OSD_Config_Command | Adaflight.MSP_OSD_Out.OSD_Warnings_Command
                         | Adaflight.MSP_Text_Out.Name_Command
      then
         if Effects_Set then
            MSP.Clear (Effects);
            Effects_Set := False;
         end if;
         if Adaflight.MSP_Out.Handles (Command) then
            Refresh_State (Adaflight.MSP_Out.Part_Of (Command));
            MSP.State_Reply (Ctx.Out_Views.State, Command, Reply, Stream, Result);
         elsif Command in Adaflight.MSP_OSD_Out.OSD_Config_Command | Adaflight.MSP_OSD_Out.OSD_Warnings_Command then
            Refresh_OSD (Command, Request, From_Display_Port);
            MSP.OSD_Reply (Config, Ctx.Out_Views.OSD, Command, Reply, Stream, Result);
         elsif Adaflight.MSP_Common_Out.Handles (Command) then
            Refresh_Common (Command, From_Display_Port);
            MSP.Common_Reply (Config, Ctx.Out_Views.Common, Command, Reply, Stream, Result);
         elsif Command = Adaflight.MSP_Text_Out.Name_Command then
            MSP.Name_Reply (Config, Reply, Stream);
            Result := MSP.Ack;
         else
            MSP.Tuning_Reply
              (Config, Ctx.Out_Views.Build, Ctx.Out_Views.Detected_Flags, Ctx.Out_Views.Enabled_Gyros, Ctx.Gyros,
               Command, Reply, Stream);
            Result := MSP.Ack;
         end if;
         Adj_Config_Checked := False;
         Hold_Settings_Taken := False;
      else
         Effects_Set := True;
         if not Adaflight.MSP_Runtime_In.Handles (Command) then
            Take_Context (Command, Request, Source, From_Display_Port, From_Telemetry);
         end if;
         if Command = MSP.Dataflash_Read_Command and then Adaflight.STM32.Flash_Chip.Summary.Built then
            Answer_Flash_Read (Request, Room);
         else
            MSP.Process (Ctx, Config, Board, Links, Command, Request, Ports, Reply, Stream, Result, Effects);
            Adj_Config_Checked := False;
            Hold_Settings_Taken := False;
         end if;
      end if;
      if Effects.Runtime.Clock then
         Adaflight.STM32.RTC.Set_Ms (Effects.Runtime.Clock_Ms);
      end if;
      if Effects.Runtime.RC_Frame then
         Adaflight.STM32.Radio.MSP_Frame (Effects.Runtime.Frame, Effects.Runtime.Count, Adaflight.STM32.Time.Millis);
      end if;
      if Effects.Runtime.RSSI then
         Adaflight.STM32.Radio.Set_MSP_RSSI (Effects.Runtime.RSSI_Value, Adaflight.STM32.Time.Micros);
      end if;
      if Adaflight.Build_Features.GPS and then Effects.Runtime.GPS then
         Adaflight.STM32.GPS.Offer (Effects.Runtime.Solution, Effects.Runtime.GPS_Sensor);
      end if;
      if Effects.Runtime.MT_Range then
         Adaflight.STM32.MT.Receive_Range (Effects.Runtime.MT_Distance_Mm, Adaflight.STM32.Time.Micros);
      end if;
      if Effects.Runtime.MT_Flow then
         Adaflight.STM32.MT.Receive_Flow
           (Effects.Runtime.MT_Quality, Effects.Runtime.MT_Motion_X, Effects.Runtime.MT_Motion_Y,
            Adaflight.STM32.Time.Micros);
      end if;
      if Effects.VTX.Pit_Mode_Set then
         Adaflight.STM32.VTX.Set_Pit_Mode (Effects.VTX.Pit_Mode_Value);
      end if;
      Adaflight.STM32.Radio.Bind (Effects.Bind);
      if Effects.Font.Write then
         Adaflight.STM32.OSD.Write_Font (Effects.Font.Address, Effects.Font.Data);
      end if;
      if Effects.OSD_Settings then
         Reload_OSD;
      end if;
      if Effects.Receiver.Modes_Init then
         Reload_Modes;
      end if;
      if Effects.Tuning.PID_Init or else Effects.Tuning.RC_Init or else Effects.Tuning.PID_Filters
        or else Effects.Tuning.ESC_Endpoints or else Effects.Tuning.Mixer_Profile or else Effects.Peripheral.PID_Init
      then
         Reload_Loop_Settings
           ((RC_Commands  => Effects.Tuning.RC_Init or else Effects.Tuning.Mixer_Profile,
             Chirp_Series => Effects.Tuning.PID_Init or else Effects.Peripheral.PID_Init,
             Filters      => Effects.Tuning.PID_Filters,
             RPM_Limiter  => Effects.Tuning.Mixer_Profile));
      end if;
      if Effects.Profile.PID_Profile then
         Confirm_PID_Profile;
      end if;
      if Effects.Tuning.Gyro_Filters then
         Reload_Gyro_Filters;
      end if;
      if Effects.Profile.Battery_Profile then
         Change_Battery_Profile;
      end if;
      if Effects.Control.Erase_Flash then
         Adaflight.STM32.Blackbox.Erase_All (Config, Loop_Time_Us);
      end if;
      if Effects.Control.Acc_Calibration then
         Adaflight.Accelerometer.Start_Calibration (Acc_State);
      end if;
      if Effects.Control.Mag_Calibration then
         Adaflight.STM32.Compass.Start_Calibration;
      end if;
      if Effects.Control.Camera_Press then
         Press_Camera_Key (Effects.Control.Camera_Key, 0);
      end if;
      if Effects.Motor.Set then
         Adaflight.STM32.Control.Set_Disarmed (Effects.Motor.Values);
      end if;
      if Adaflight.Build_Features.Servos and then Effects.Servo.Mixer_Load then
         Adaflight.STM32.Control.Load_Servo_Rules (Config.Custom_Servo_Mixers);
      end if;
      if Effects.LED.Layout then
         Adaflight.LED_Strip.Evaluate (Strip, Strip_Layout, Config.Led_Strip_Status_Mode_Config);
      end if;
      if Effects.Control.DShot then
         Send_DShot_Commands (Effects.Control);
      end if;
      if Effects.Control.Disarm then
         Adaflight.STM32.Pilot.Disarm (Adaflight.Arming.Serial_Command, Adaflight.STM32.Time.Micros, Asked);
         Apply (Asked);
      end if;
      case Effects.Control.MSP_Arming is
         when Adaflight.MSP_Control_In.Disable => Adaflight.STM32.Pilot.Set_Reason (Adaflight.Arming.MSP_Open, True);
         when Adaflight.MSP_Control_In.Enable => Adaflight.STM32.Pilot.Set_Reason (Adaflight.Arming.MSP_Open, False);
         when Adaflight.MSP_Control_In.Unchanged => null;
      end case;
      if Effects.Control.Runaway_Set then
         Adaflight.STM32.Pilot.Pause_Runaway_Check (Effects.Control.Runaway_Value /= 0);
      end if;
      if Effects.Peripheral.Table_Init then
         VTX_Table_Stale := True;
      end if;
      if Effects.Peripheral.Transponder_Data and then Adaflight.Build_Features.Transponder
        and then (Runtime_Features and Adaflight.Config_Fix.Feature_Transponder) /= 0
      then
         Adaflight.STM32.Transponder.Update_Data (Config);
      end if;
      if Effects.Receiver.Reboot_Required then
         MSP_Reboot_Required := True;
         Adaflight.STM32.Pilot.Set_Reason (Adaflight.Arming.Reboot_Required, True);
      end if;
      if Effects.Save then
         Scheduler.Ignore_Task_State_Time (Sched);
         Save_Settings;
      end if;
      if Effects.Control.Deferred_Save then
         Scheduler.Ignore_Task_State_Time (Sched);
         Adaflight.Dispatch.Add
           (Delayed, Adaflight.Dispatch_Targets.Target_Of (Adaflight.Dispatch_Targets.Write_Read_EEPROM),
            Adaflight.STM32.Time.Micros, MSP_Delay_Us);
      end if;
      if Effects.Control.Deferred_Reboot then
         Delayed_Reboot := Effects.Control.Reboot_Mode;
         Adaflight.Dispatch.Add
           (Delayed, Adaflight.Dispatch_Targets.Target_Of (Adaflight.Dispatch_Targets.MSP_Reboot),
            Adaflight.STM32.Time.Micros, MSP_Delay_Us);
      end if;
   end Process_Command;

   --  A reboot in its mode, the motors stopped first.
   procedure Reboot_In (Mode : Adaflight.Bytes.Byte) is
   begin
      case Mode is
         when Firmware_Reboot =>
            Adaflight.STM32.Motors.Shutdown;
            Reset;
         when ROM_Bootloader_Reboot =>
            Adaflight.STM32.Motors.Shutdown;
            Adaflight.STM32.MCU.Reset_To_Bootloader;
         when Mass_Storage_Reboot =>
            Adaflight.STM32.Motors.Shutdown;
            Reset_To_Mass_Storage (Config.Time_Config.Tz_Offset_Minutes);
         when Mass_Storage_UTC_Reboot =>
            Adaflight.STM32.Motors.Shutdown;
            Reset_To_Mass_Storage (0);
         when others =>
            null;
      end case;
   end Reboot_In;

   --  The reboot the processed command asked for, in its mode.
   procedure Reboot_If_Asked is
   begin
      if Effects.Reboot then
         Reboot_In (Effects.Control.Reboot_Mode);
      end if;
   end Reboot_If_Asked;

   procedure Silence_Beeper;
   procedure Request_Beep (M : Adaflight.Beeper.Mode);

   --  One command frame through the processor, then its reply framed and
   --  sent back through the port it came in on, the forwarding a serial
   --  passthrough request starts or the 4-way interface until its exit, and
   --  a reboot in its mode.
   procedure Answer (L : MSP_Line) is
      Port            : Adaflight.MSP_Port.Port renames Lines (L).Port;
      Display_On_UART : Boolean;
      Display_UART    : Adaflight.STM32.USART.Number;
   begin
      Adaflight.STM32.OSD.Display_Port (Display_On_UART, Display_UART);
      Process_Command
        (Unsigned_16 (Port.Command_Id), Port.Data (0 .. Port.Data_Size - 1),
         Source            => L - 1,
         From_Display_Port =>
           Display_On_UART and then Line_Serial (L) /= Adaflight.STM32.Serial.VCP
           and then Adaflight.STM32.USART."=" (UART_Of (Line_Serial (L)), Display_UART),
         From_Telemetry    => False,
         Room              => (if Line_Serial (L) = Adaflight.STM32.Serial.VCP then Reply_Room
                               else MSP.Max_Reply_Length));
      if Effects.Peripheral.VTX_Ready and then Adaflight.STM32.VTX.MSP_Running
        and then Line_Serial (L) /= Adaflight.STM32.Serial.VCP
        and then Adaflight.STM32.USART."=" (UART_Of (Line_Serial (L)), Adaflight.STM32.VTX.MSP_Port)
      then
         Adaflight.STM32.VTX.MSP_Link_Ready;
      end if;
      Adaflight.MSP_Port.Encode_Around (Port.Version, Port.Command_Id, Port.Flags, Result = MSP.Error,
                                        Frame, Stream.Next, Frame_First, Frame_Length);
      Adaflight.STM32.Serial.Put (Replies (L), Frame (Frame_First .. Frame_First + Frame_Length - 1));
      if Effects.Passthrough = MSP.Serial_Forward then
         Adaflight.STM32.Passthrough.Port_Forward
           (Left  => Interfaces.Integer_32 (Effects.Passthrough_Argument),
            Right => Interfaces.Integer_32 (Line_Id (Line_Serial (L))));
      elsif Effects.Passthrough = MSP.Four_Way then
         Adaflight.STM32.Four_Way.Run (Line_Serial (L), Silence_Beeper'Access);
      elsif Effects.Passthrough = MSP.ESC_Serial then
         declare
            Unused_Started : Boolean;
         begin
            Adaflight.STM32.ESC_Serial.Run
              (Line_Serial (L), Effects.Passthrough_Mode, Natural (Effects.Passthrough_Argument), Unused_Started);
         end;
      end if;
      if Effects.Reboot then
         Adaflight.STM32.Serial.Finish (Line_Serial (L));
      end if;
      Reboot_If_Asked;
   end Answer;

   --  A line's UART at its rate and duplex, with its MSP framing from the
   --  start.
   procedure Open_Line (L : MSP_Line) is
      Half : constant Adaflight.STM32.USART.Half_Duplex := (On => True, others => <>);
   begin
      if Line_Serial (L) /= Adaflight.STM32.Serial.VCP then
         Adaflight.STM32.USART.Init
           (UART_Of (Line_Serial (L)), Line_Rate (L),
            Line => (if Line_Half (L) then Half else Adaflight.STM32.USART.Full_Duplex));
      end if;
      Adaflight.MSP_Port.Init (Lines (L).Port);
      Replies (L).Which := Line_Serial (L);
      Line_Descriptor (L) := Next_Descriptor;
      if Next_Descriptor < Interfaces.Integer_8'Last then
         Next_Descriptor := Next_Descriptor + 1;
      end if;
   end Open_Line;

   --  The descriptor of the MSP line on the transmitter's UART, negative
   --  when none serves it or a telemetry stream holds it.
   function VTX_Line_Descriptor return Interfaces.Integer_16 is
   begin
      if Adaflight.STM32.VTX.MSP_Running then
         for L in 1 .. Line_Count loop
            if Line_Serial (L) /= Adaflight.STM32.Serial.VCP
              and then Adaflight.STM32.USART."=" (UART_Of (Line_Serial (L)), Adaflight.STM32.VTX.MSP_Port)
              and then not Telemetry_Holds (UART_Of (Line_Serial (L)))
            then
               return Interfaces.Integer_16 (Line_Descriptor (L));
            end if;
         end loop;
      end if;
      return -1;
   end VTX_Line_Descriptor;

   --  A port's bytes received since the last take, after the bytes waiting.
   procedure Take_Line (L : MSP_Line) is
      S : Line_State renames Lines (L);
   begin
      Adaflight.STM32.Serial.Take (Line_Serial (L), Input, Count);
      if Count > 0 then
         declare
            Room : constant Natural := S.Pending'Length - S.Waiting;
            Take : constant Natural := Natural'Min (Count, Room);
         begin
            S.Pending (S.Waiting .. S.Waiting + Take - 1) := Input (0 .. Take - 1);
            S.Waiting := S.Waiting + Take;
         end;
      end if;
   end Take_Line;

   --  The bytes that a step consumed, taken off those waiting on a port.
   procedure Drop_Consumed (S : in out Line_State) is
   begin
      S.Pending (0 .. S.Waiting - Consumed - 1) := S.Pending (Consumed .. S.Waiting - 1);
      S.Waiting := S.Waiting - Consumed;
   end Drop_Consumed;

   --  Whether a device streams MSP on the line: a UART the OSD names as a
   --  device's UART.
   function Peripheral_Line (L : MSP_Line) return Boolean is
     (Line_Serial (L) /= Adaflight.STM32.Serial.VCP
      and then Adaflight.STM32.OSD.Peripheral (UART_Of (Line_Serial (L))));

   procedure Report_Pilot;
   procedure Report_Channels;

   --  A port's bytes through its MSP framing, which evaluates the other data
   --  while disarmed; the command line entered there takes the port.
   procedure Serve_MSP (L : MSP_Line; Evaluate_Other_Data : Boolean) is
      S : Line_State renames Lines (L);
   begin
      loop
         Adaflight.MSP_Port.Process
           (S.Port, S.Pending (0 .. S.Waiting - 1), Consumed, Now_Ms,
            (Evaluate_Non_MSP => Evaluate_Other_Data, Peripheral => Peripheral_Line (L),
             Reboot_Character => Config.Serial_Config.Reboot_Character, CLI_Running => False),
            Event);
         Drop_Consumed (S);
         case Event is
            when Adaflight.MSP_Port.Command_Frame =>
               Answer (L);
            when Adaflight.MSP_Port.CLI_Opened | Adaflight.MSP_Port.CLI_Command_Entered =>
               Refresh_Views;
               CLI_Line := L;
               Into.Target.Which := Line_Serial (L);
               Env.CLI_Port := Interfaces.Integer_32 (Line_Id (Line_Serial (L)));
               Adaflight.STM32.Passthrough.Set_Command_Line_Port (Line_Serial (L));
               Enter_Command_Line (Interactive => Event = Adaflight.MSP_Port.CLI_Opened);
            when Adaflight.MSP_Port.Reset_Requested =>
               Reset;
            when Adaflight.MSP_Port.Reply_Frame | Adaflight.MSP_Port.Nothing =>
               null;
         end case;
         exit when Session.Open or else Consumed = 0 or else S.Waiting = 0;
      end loop;
   end Serve_MSP;

   --  The flash chip as the command line reports it.
   function Flash_Status return CLI.Flash_Status is
      G : constant Adaflight.Flash_Device.Geometry := Adaflight.STM32.Flash_Chip.Geometry;
      S : CLI.Flash_Status;
      Found : Boolean;
      Kind  : Natural;
      First, Last : Unsigned_16;
   begin
      S.Sectors := G.Sectors;
      S.Sector_Size := G.Sector_Size;
      S.Pages_Per_Sector := G.Pages_Per_Sector;
      S.Page_Size := G.Page_Size;
      S.Total_Size := G.Total_Size;
      S.JEDEC_Id := G.JEDEC_Id;
      S.Count := Natural'Min (CLI.Max_Flash_Partitions, Adaflight.STM32.Flash_Chip.Partition_Count);
      for I in 0 .. S.Count - 1 loop
         Adaflight.STM32.Flash_Chip.Partition (I, Found, Kind, First, Last);
         if Found then
            S.Partitions (I) := (Kind => Natural'Min (5, Kind), First_Sector => First, Last_Sector => Last);
         end if;
      end loop;
      S.Used := Adaflight.STM32.Flash_Chip.Offset;
      return S;
   end Flash_Status;

   --  The SD card as the command line reports it.
   function SD_Status return CLI.SD_Card_Status is
      Meta : constant Adaflight.SD_Card_Types.Metadata := Adaflight.STM32.SD.Card_Info;
      Name : String (1 .. 5);
   begin
      for K in Name'Range loop
         Name (K) := Character'Val (Meta.Product_Name (K - 1));
      end loop;
      return
        (Inserted     => Adaflight.STM32.SD.Inserted,
         Functional   => Adaflight.STM32.SD.Summary.Functional,
         Initialized  => Adaflight.STM32.SD.Summary.Initialized,
         Manufacturer => Meta.Manufacturer,
         Blocks       => Meta.Num_Blocks,
         Month        => Meta.Production_Month,
         Year         => Meta.Production_Year,
         Major        => Meta.Revision_Major,
         Minor        => Meta.Revision_Minor,
         Name         => Name,
         State        =>
           (case Adaflight.STM32.SD.File_System_State is
               when Adaflight.FAT.Unknown        => CLI.Unknown,
               when Adaflight.FAT.Fatal          => CLI.Fatal,
               when Adaflight.FAT.Initialization => CLI.Initializing,
               when Adaflight.FAT.Ready          => CLI.Ready),
         Last_Error   =>
           (case Adaflight.STM32.SD.Last_Error is
               when Adaflight.FAT.None                  => CLI.No_Error,
               when Adaflight.FAT.Generic_Error         => CLI.Generic_Error,
               when Adaflight.FAT.Bad_MBR               => CLI.Bad_MBR,
               when Adaflight.FAT.Bad_Filesystem_Header => CLI.Bad_Header));
   end SD_Status;

   --  What the command line's waypoint status reports of the executor.
   function Plan_Status return CLI.Navigation_Status;

   --  A filtered rate as the raw readings reply's counts.
   function Counts (Rate : Float) return Integer_16 is
      Scaled : constant Float := Rate / Gyro_Settings.Scale;
   begin
      return Integer_16 (Adaflight.Maths.Round_Half_Even (Float'Max (-32_768.0, Float'Min (32_767.0, Scaled))));
   end Counts;

   --  One part of what the state replies read, taken fresh. The attitude,
   --  GPS and pitot tasks update their own parts. The accelerometer and
   --  compass tasks update their readings.
   procedure Refresh_State (Part : Adaflight.MSP_Out.Part) is
   begin
      case Part is
         when Adaflight.MSP_Out.Status_Part =>
            Ctx.Out_Views.State.Status.PID_Delta_Us := Scheduler.Task_Delta_Time (Sched, Scheduler.PID);
            Ctx.Out_Views.State.Status.Load_Percent := Unsigned_16 (Sched.Average_Load_Percent);
            Ctx.Out_Views.State.Status.I2C_Errors := Adaflight.STM32.I2C.Errors;
            Report_Pilot;
         when Adaflight.MSP_Out.IMU_Part =>
            for I in Adaflight.MSP_Out.Axis loop
               Ctx.Out_Views.State.IMU.Gyro_Dps (I) := Counts (Gyro_State.Filtered (Adaflight.Axes.Axis'Val (I)));
            end loop;
         when Adaflight.MSP_Out.Motors_Part =>
            Ctx.Out_Views.State.Motors.Enabled := Adaflight.STM32.Motors.Enabled;
            for M in Adaflight.MSP_Out.Motor_Index loop
               Ctx.Out_Views.State.Motors.Motor_Enabled (M) := Adaflight.STM32.Motors.Motor_Enabled (M);
               Ctx.Out_Views.State.Motors.External (M) :=
                 (if Adaflight.MSP_Motor_In."=" (Adaflight.STM32.Motors.Device, Adaflight.MSP_Motor_In.DShot)
                  then Unsigned_16 (Adaflight.DShot.To_External
                                      (Adaflight.STM32.Control.Motors (M),
                                       (Runtime_Features and Adaflight.Config_Fix.Feature_3D) /= 0))
                  else Unsigned_16
                         (Float'Truncation
                            (Float'Max (0.0, Float'Min (65_535.0, Adaflight.STM32.Control.Motors (M))))));
            end loop;
         when Adaflight.MSP_Out.RC_Part =>
            Report_Channels;
         when Adaflight.MSP_Out.Altitude_Part =>
            Ctx.Out_Views.State.Altitude :=
              (Estimate_Cm    => Estimated_Altitude_Cm, Vario => Estimated_Vario,
               Rangefinder_Cm => Adaflight.STM32.Rangefinder.Altitude_Cm);
         when Adaflight.MSP_Out.Battery_Part =>
            Report_Battery;
         when Adaflight.MSP_Out.Debug_Part =>
            Ctx.Out_Views.State.Debug := Adaflight.MSP_Out.Debug_Values (Adaflight.STM32.Debug_Values.State.Data);
         when Adaflight.MSP_Out.ESC_Part =>
            Ctx.Out_Views.State.ESC := Adaflight.STM32.ESC_Sensor.Values (Adaflight.STM32.Control.Motor_Count);
            declare
               T : constant Adaflight.DShot.Telemetry := Adaflight.STM32.DShot_Output.Telemetry;
               Q : constant Adaflight.DShot.Qualities := Adaflight.STM32.DShot_Output.Qualities;
               V : Adaflight.MSP_Out.ESC_Values renames Ctx.Out_Views.State.ESC;
            begin
               V.DShot_Telemetry := Adaflight.STM32.Motors.Telemetry_On;
               for M in 0 .. V.Count - 1 loop
                  V.Motors (M).DShot_Rpm := T.Rpm (M);
                  V.Motors (M).DShot_Active := Adaflight.DShot.Motor_Active (T, M);
                  V.Motors (M).Invalid_Percent := Adaflight.DShot.Invalid_Percent (Q (M), True);
                  V.Motors (M).Kinds := T.Motors (M).Received;
                  V.Motors (M).Temperature := T.Motors (M).Values (Adaflight.DShot.Temperature);
                  V.Motors (M).Voltage := T.Motors (M).Values (Adaflight.DShot.Voltage);
                  V.Motors (M).Current := T.Motors (M).Values (Adaflight.DShot.Current);
               end loop;
            end;
         when Adaflight.MSP_Out.Clock_Part =>
            Ctx.Out_Views.State.RSSI_Source := Adaflight.STM32.Radio.RSSI_Source;
            Adaflight.STM32.RTC.Set_Zone (Config.Time_Config.Tz_Offset_Minutes);
            Ctx.Out_Views.State.Clock := Adaflight.STM32.RTC.Clock_Values;
         when Adaflight.MSP_Out.Attitude_Part | Adaflight.MSP_Out.GPS_Part | Adaflight.MSP_Out.Pitot_Part =>
            null;
      end case;
   end Refresh_State;

   --  What the MSP replies read, taken fresh: every state part, storage,
   --  motor count and receiver channel count. The command line reads clock,
   --  battery and arming reasons.
   procedure Refresh_Views is
   begin
      Now_Ms := Adaflight.STM32.Time.Millis;
      for Part in Adaflight.MSP_Out.Part loop
         Refresh_State (Part);
      end loop;
      Ctx.Out_Views.Hardware.Use_DShot_Telemetry := Adaflight.STM32.Motors.Telemetry_On;
      Ctx.Out_Views.Receiver.Channel_Count :=
        Natural'Min (Adaflight.STM32.Radio.Channel_Count, Adaflight.Receiver.Channel_Count);
      Ctx.Out_Views.Hardware.SD_Card := Adaflight.STM32.SD.Summary;
      Ctx.Out_Views.Hardware.Flash := Adaflight.STM32.Flash_Chip.Summary;
      Ctx.Out_Views.Hardware.Motor_Count := Unsigned_8 (Adaflight.STM32.Control.Motor_Count);
   end Refresh_Views;

   --  The MSP transmitter's configuration frame, pushed as an MSP version 2
   --  reply on the MSP line of its port when the line's buffer has room.
   procedure Push_VTX_MSP is
      Data       : Adaflight.VTX_MSP.Config_Frame;
      Pending    : Boolean;
      Out_Frame  : Adaflight.MSP_Port.Frame_Buffer;
      Out_Length : Positive;
   begin
      Adaflight.STM32.VTX.Take_MSP_Frame (Data, Pending);
      if not Pending then
         return;
      end if;
      if Adaflight.STM32.VTX.MSP_On_CRSF then
         declare
            Wrapped : Adaflight.VTX_MSP.CRSF_Frame;
            Length  : Natural;
         begin
            Adaflight.VTX_MSP.CRSF_Push (Adaflight.VTX_MSP.Config_Command, Data, Wrapped, Length);
            Adaflight.STM32.Radio.Push_CRSF_Frame (Wrapped (0 .. Length - 1));
         end;
         return;
      end if;
      for L in 1 .. Line_Count loop
         if Line_Serial (L) /= Adaflight.STM32.Serial.VCP
           and then Adaflight.STM32.USART."=" (UART_Of (Line_Serial (L)), Adaflight.STM32.VTX.MSP_Port)
         then
            Adaflight.MSP_Port.Encode
              (Adaflight.MSP_Port.V2_Native, Adaflight.VTX_MSP.Config_Command, 0, False, Data, Out_Frame, Out_Length);
            if Adaflight.MSP_Port.May_Send
                 (Out_Length, Adaflight.STM32.USART.Transmit_Empty (UART_Of (Line_Serial (L))),
                  Adaflight.STM32.USART.Free (UART_Of (Line_Serial (L))))
            then
               Adaflight.STM32.Serial.Put (Replies (L), Out_Frame (0 .. Out_Length - 1));
            end if;
            exit;
         end if;
      end loop;
   end Push_VTX_MSP;

   --  A request from the receiver link's MSP tunnel, processed as a serial
   --  one, with the reboot it asks for before its reply goes out.
   procedure Telemetry_Request (Command : Unsigned_16; Request : Adaflight.Bytes.Byte_Array;
                                Answer_Bytes : out Adaflight.Bytes.Byte_Array; Length : out Natural;
                                Failed : out Boolean) is
   begin
      Process_Command
        (Command, Request, Source => Adaflight.MSP_Allocation.Max_Ports, From_Display_Port => False,
         From_Telemetry => True, Room => MSP.Max_Reply_Length);
      if Effects.Peripheral.VTX_Ready then
         Adaflight.STM32.VTX.MSP_Link_Ready;
      end if;
      Reboot_If_Asked;
      Length := Natural'Min (Stream.Next, Answer_Bytes'Length);
      Answer_Bytes (Answer_Bytes'First .. Answer_Bytes'First + Length - 1) := Reply (0 .. Length - 1);
      Failed := Result = MSP.Error;
   end Telemetry_Request;

   function Telemetry_Timed return Adaflight.CRSF_Telemetry.Timed_Inputs;
   function Telemetry_Sources return Adaflight.CRSF_Telemetry.Sources;
   procedure Telemetry_Step is new Adaflight.STM32.Radio.Telemetry_Step
     (Telemetry_Request, Telemetry_Timed, Telemetry_Sources);
   function SmartPort_Inputs return Adaflight.SmartPort_Telemetry.Inputs;
   procedure Receiver_Step is new Adaflight.STM32.Radio.Process (Telemetry_Request, SmartPort_Inputs);
   procedure SmartPort_Run is new Adaflight.STM32.SmartPort.Run (Telemetry_Request, SmartPort_Inputs);

   --  The receiver's frame rate and the RC smoothing's running cutoffs, with
   --  whether a setting fixed each, for rc_smoothing_info and status.
   procedure Report_Smoothing is
   begin
      Env.Smoothing :=
        (Rate_Valid         => Adaflight.STM32.Pilot.RX_Rate_Valid,
         Rate_Hz            => Adaflight.STM32.Pilot.Current_RX_Rate_Hz,
         Setpoint_Cutoff_Hz => Unsigned_16 (Adaflight.STM32.Pilot.Setpoint_Cutoff_Hz),
         Setpoint_Manual    => Config.Rx_Config.Rc_Smoothing_Setpoint_Cutoff /= 0,
         Throttle_Cutoff_Hz => Unsigned_16 (Adaflight.STM32.Pilot.Throttle_Cutoff_Hz),
         Throttle_Manual    => Config.Rx_Config.Rc_Smoothing_Throttle_Cutoff /= 0);
   end Report_Smoothing;

   --  What the command line alone reads of the board, taken before each of
   --  its passes.
   procedure Report_Environment is
      Changed : CLI.DShot_Status renames Env.DShot_Telemetry;
   begin
      Env.Now_Us := Adaflight.STM32.Time.Micros;
      Env.Status.Uptime_Ms := Now_Ms;
      Env.SD_Card := SD_Status;
      Env.Timer_Owners := Adaflight.STM32.Timers.Owners;
      Env.VTX_Present := Adaflight.STM32.VTX.Device.Present;
      if Plan_Built then
         Env.Navigation := Plan_Status;
      end if;
      Env.Motors := Adaflight.STM32.Control.Motor_Count;
      Env.Motor_Device := Adaflight.STM32.Motors.Device;
      Env.DShot_Protocol := Adaflight.STM32.DShot_Output.Protocol_Is_DShot;
      Env.DShot_Telemetry.Enabled := Adaflight.STM32.Motors.Telemetry_On;
      Env.DShot_Telemetry.Reads := Adaflight.STM32.DShot_Output.Counts.Reads;
      Env.DShot_Telemetry.Invalid_Replies := Adaflight.STM32.DShot_Output.Counts.Invalids;
      Env.DShot_Telemetry.Telemetry := Adaflight.STM32.DShot_Output.Telemetry;
      Env.DShot_Telemetry.Quality := CLI.Motor_Qualities (Adaflight.STM32.DShot_Output.Qualities);
      Env.DShot_Telemetry.Edges := CLI.Edge_Times (Adaflight.STM32.DShot_Output.Counts.Saved);
      Env.ESC_Sensor := Adaflight.STM32.ESC_Sensor.Feature_On;
      declare
         Count          : Natural;
         Levels, Powers : Adaflight.SmartAudio.Level_Values;
      begin
         Adaflight.STM32.VTX.Power_Levels (Count, Levels, Powers);
         Env.VTX_Power.Count := Natural'Min (CLI.Max_Power_Levels, Count);
         for I in 1 .. Env.VTX_Power.Count loop
            Env.VTX_Power.Levels (I) := Levels (I - 1);
            Env.VTX_Power.Powers (I) := Powers (I - 1);
         end loop;
      end;
      Env.Flash := Flash_Status;
      Env.MSC_Ready := Adaflight.STM32.Mass_Storage_Mode.Ready (Config);
      Env.Status.OSD_Device := Adaflight.OSD_Task.Device_Kind'Pos (Adaflight.STM32.OSD.Device);
      Env.Status.OSD_Port := Adaflight.STM32.OSD.Port_Present;
      Adaflight.STM32.OSD.Dimensions (Env.Status.OSD_Columns, Env.Status.OSD_Rows);
      Env.Debug_Mode := Unsigned_8 (Adaflight.STM32.Debug_Values.State.Selected);
      Env.Three_D := (Runtime_Features and Adaflight.Config_Fix.Feature_3D) /= 0;
      Report_Smoothing;
      Env.Status.Clock := Adaflight.STM32.RTC.Running;
      Env.Status.I2C_Errors := Adaflight.STM32.I2C.Errors;
      Adaflight.STM32.Motors.Direction_Change (Changed.Interrupt_Cycle, Changed.Direction_Cycle);
      Changed.Clock_Rate := Adaflight.STM32.Time.Cycles_Per_Us;
      for G in 0 .. Gyro_Count - 1 loop
         declare
            Link : constant Adaflight.STM32.Gyro.Link := Adaflight.STM32.Gyro.Link_Of (G);
         begin
            Env.Gyros (G).Bus :=
              (Kind => (if Link.Bus = 0 then CLI.No_Bus else CLI.SPI_Bus), Number => Link.Bus, Address => 0);
            Env.Gyros (G).Mode :=
              (case Link.Mode is
                  when Adaflight.STM32.Gyro.Interrupt_Init => CLI.Interrupt_Init,
                  when Adaflight.STM32.Gyro.Interrupt_DMA  => CLI.Interrupt_DMA,
                  when Adaflight.STM32.Gyro.Interrupt      => CLI.Interrupt,
                  when Adaflight.STM32.Gyro.No_Interrupt   => CLI.No_Interrupt);
            Env.Gyros (G).Bus_Devices := Unsigned_8 (Link.Devices);
         end;
      end loop;
      Env.Acc.Bus := Env.Gyros (Active_Gyro).Bus;
      for I in Ports'Range loop
         Env.Serial_Ports (I).Open_Function := Open_Function (Ports (I));
      end loop;
   end Report_Environment;

   --  Before a restart that the command line asks for: its last text sent,
   --  then the motors stopped.
   procedure Finish_Line (L : MSP_Line) is
   begin
      Adaflight.STM32.Serial.Finish (Line_Serial (L));
      Adaflight.STM32.Motors.Shutdown;
   end Finish_Line;

   --  A command line's effects on the running board, then the end of its
   --  answer, its restart last. A restart's line or a prompt comes behind the
   --  configuration's write, so it confirms that write.
   procedure Apply_Command is
   begin
      Adj_Config_Checked := False;
      Hold_Settings_Taken := False;
      if Changes.LEDs then
         Adaflight.LED_Strip.Evaluate (Strip, Strip_Layout, Config.Led_Strip_Status_Mode_Config);
      end if;
      if Changes.Modes then
         Reload_Modes;
      end if;
      if Changes.PID_Profile or else Changes.Rate_Profile then
         Reload_Loop_Settings ((RC_Commands => True, others => Changes.PID_Profile));
      end if;
      if Changes.PID_Profile then
         Confirm_PID_Profile;
      end if;
      if Changes.Battery_Profile then
         Change_Battery_Profile;
      end if;
      if Changes.Motor then
         if Changes.Every_Motor then
            Adaflight.STM32.Control.Set_Disarmed_All (Changes.Motor_Value);
         else
            Adaflight.STM32.Control.Set_Disarmed_Motor (Changes.Motor_Index, Changes.Motor_Value);
         end if;
      end if;
      if not Session.Open then
         Adaflight.STM32.Control.Reset_Disarmed;
      end if;
      Adaflight.STM32.Radio.Bind (Changes.Bind);
      if Changes.Sound then
         Silence_Beeper;
         Request_Beep (Changes.Sound_Mode);
      end if;
      if Changes.Erase_Sound then
         Request_Beep (Adaflight.Beeper.Blackbox_Erase);
      end if;
      if Changes.Save then
         Write_Configuration;
      end if;
      CLI.Put_Line_End (Into, Changes);
      case Changes.Restart is
         when CLI.ROM_Bootloader =>
            Finish_Line (CLI_Line);
            Adaflight.STM32.MCU.Reset_To_Bootloader;
         when CLI.Mass_Storage =>
            Finish_Line (CLI_Line);
            Reset_To_Mass_Storage (Changes.Timezone_Offset);
         when CLI.No_Restart =>
            if Changes.Reboot then
               Finish_Line (CLI_Line);
               Reset;
            end if;
      end case;
   end Apply_Command;

   --  The serial task: while the command line is open its port's bytes go to
   --  it line by line, otherwise each port's bytes go to its MSP framing,
   --  UART1's while no other device holds it. The status reply reads the loop
   --  timing first.
   procedure MSP_Serial (Evaluate_Other_Data : Boolean) is
   begin
      Now_Ms := Adaflight.STM32.Time.Millis;
      Adaflight.STM32.RTC.Set_Zone (Config.Time_Config.Tz_Offset_Minutes);
      if Session.Open then
         Take_Line (CLI_Line);
         declare
            S : Line_State renames Lines (CLI_Line);
         begin
            while Session.Open and then S.Waiting > 0 loop
               Refresh_Views;
               Report_Environment;
               Terminal.Process (Session, Into, S.Pending (0 .. S.Waiting - 1), Consumed, Now_Ms, Config, Ports, Env,
                                 Board, Sched, Changes);
               Drop_Consumed (S);
               Apply_Command;
            end loop;
         end;
      else
         for L in 1 .. Line_Count loop
            if Line_Serial (L) = Adaflight.STM32.Serial.VCP
              or else not (Held_Before_MSP (UART_Of (Line_Serial (L)))
                           or else Telemetry_Holds (UART_Of (Line_Serial (L))))
            then
               Take_Line (L);
               Serve_MSP (L, Evaluate_Other_Data);
            end if;
            exit when Session.Open;
         end loop;
      end if;
   end MSP_Serial;

   --  The accelerometer task: one reading through the accelerometer unit,
   --  and its counts over the one g divisor into the raw readings reply.
   --  The beeper settings from the stored beeper group, read at every use.
   function Beep_Settings return Adaflight.Beeper.Settings is
     (Adaflight.Config_Runtime.Beeper_Settings_Of (Config.Beeper_Config));

   --  The USB cable's detect pin, an input pulled down where the board has
   --  one.
   USB_Detect : constant Boolean := Adaflight.Board.USB_Detect_Tag /= 0;
   USB_Detect_Pin : constant Adaflight.Pins.Pin :=
     (Port   => Adaflight.Pins.Port_Name'Val (Natural'Max (1, Adaflight.Board.USB_Detect_Tag / 16) - 1),
      Number => Adaflight.Pins.Pin_Number (Adaflight.Board.USB_Detect_Tag mod 16));

   --  Whether the USB cable is active: its detect pin high, or a host that
   --  configured the port.
   function USB_Active return Boolean is
     ((USB_Detect and then Adaflight.STM32.GPIO.Is_High (USB_Detect_Pin)) or else Adaflight.STM32.USB.Configured);

   --  The composite USB device as the stored configuration asks for it, and
   --  whether the board may be in use as a joystick: that device with a host
   --  on it, and no battery present or no voltage meter.
   Composite_Type : constant := 1;

   function Joystick_In_Use return Boolean is
     (Config.Usb_Dev_Config.Type_Value = Composite_Type
      and then Adaflight.USB_Joystick.May_Be_Active
        (Composite        => True,
         Connected        => Adaflight.STM32.USB.Configured,
         Battery_Absent   => Adaflight.Battery."=" (Bat.Overall, Adaflight.Battery.Not_Present),
         No_Voltage_Meter => Config.Battery_Config.Voltage_Meter_Source = 0));

   --  Whether a configurator talks MSP: a byte on the USB port's or UART1's
   --  MSP within the activity timeout.
   function Configurator_Active return Boolean is
     (for some L in 1 .. Line_Count =>
        Adaflight.MSP_Port.Configurator_Active
          (Lines (L).Port, Adaflight.STM32.Time.Millis, Peripheral => Peripheral_Line (L)));

   --  What the beeper reads: the battery's presence, the USB cable, a
   --  configurator on MSP, the beeper boxes, the GPS, the motors running while
   --  armed, the failsafe's link, the last disarm and a waiting arming.
   function Beep_Conditions return Adaflight.Beeper.Conditions is
     (Battery_Present     => Adaflight.Battery."/=" (Bat.Overall, Adaflight.Battery.Not_Present),
      USB_Active          => USB_Active,
      Configurator_Active => Configurator_Active,
      Mute_Switch         => Adaflight.STM32.Pilot.Box_Active (Adaflight.Modes.Beeper_Mute),
      Beep_Switch         => Adaflight.STM32.Pilot.Box_Active (Adaflight.Modes.Beeper_On),
      Satellite_Switch    => Adaflight.STM32.Pilot.Box_Active (Adaflight.Modes.Beep_GPS_Count),
      GPS_Feature         => Adaflight.STM32.GPS.Enabled,
      GPS_Fix             => Adaflight.STM32.GPS.Current.Fix,
      Satellites          => Natural (Adaflight.STM32.GPS.Current.Satellites),
      Motors_Running      => Adaflight.STM32.Control.Motors_Running,
      Failsafe_Monitoring => Adaflight.STM32.Radio.Failsafe_Monitoring,
      Failsafe_Receiving  => Adaflight.STM32.Radio.Failsafe_Receiving,
      Last_Disarm_Us      => Adaflight.STM32.Pilot.Last_Disarm_Us,
      Trying_To_Arm       => Adaflight.STM32.Pilot.Trying_To_Arm);

   --  The first status LED after a beeper call that refreshed the warning
   --  LED: on or off as the beeper left it, its next refresh half a second on.
   Beeper_Refreshes : Interfaces.Unsigned_8 := 0;

   procedure Follow_Beeper_LED is
      use type Interfaces.Unsigned_8;
      Call : Adaflight.Warning_LED.LED_Call;
   begin
      if Beep.Warning_Refreshes /= Beeper_Refreshes then
         Beeper_Refreshes := Beep.Warning_Refreshes;
         if Beep.Warning_Led then
            Adaflight.Warning_LED.Enable (Warning);
         else
            Adaflight.Warning_LED.Disable (Warning);
         end if;
         Adaflight.Warning_LED.Refresh (Warning, Adaflight.STM32.Time.Micros, Call);
         Adaflight.STM32.Status_LED.Warn (Call);
      end if;
   end Follow_Beeper_LED;

   procedure Request_Beep (M : Adaflight.Beeper.Mode) is
   begin
      Adaflight.Beeper.Request (Beep, Beep_Settings, Beep_Conditions, M);
      Follow_Beeper_LED;
   end Request_Beep;

   --  After a pitot init or task run: no count toward the task's rate while
   --  a read is under way. The sensor flag and the status entry follow the
   --  source delivering samples.
   procedure Pitot_Aftermath is
   begin
      if not Adaflight.STM32.Pitot.Read_Ended then
         Scheduler.Ignore_Task_Exec_Rate (Sched);
      end if;
      Ctx.Out_Views.State.Status.Sensors (Adaflight.MSP_Out.Pitot) := Adaflight.STM32.Pitot.Detected;
      Ctx.Out_Views.Hardware.Detected (Adaflight.MSP_Hardware_Out.Pitot) :=
        (if Adaflight.STM32.Pitot.Detected then Pitot_MS4525 else Pitot_None);
      Ctx.Out_Views.State.Pitot :=
        (Airspeed      => Float'Max (-2.0E9, Float'Min (2.0E9, Adaflight.STM32.Pitot.Airspeed_Cm_S)),
         Diff_Pressure => Float'Max (-2.0E9, Float'Min (2.0E9, Adaflight.STM32.Pitot.Diff_Pressure_Pa)));
      Env.Pitot :=
        (Detected => Adaflight.STM32.Pitot.Detected, Hardware => Config.Pitot_Config.Pitot_Hardware,
         Bus      => (Kind    => (if Adaflight.STM32.Pitot.Configured then CLI.I2C_Bus else CLI.No_Bus),
                      Number  => Natural'Min (15, Natural (Config.Pitot_Config.Pitot_I2c_Device)),
                      Address => (if Config.Pitot_Config.Pitot_I2c_Address = 0 then 16#28#
                                  else Config.Pitot_Config.Pitot_I2c_Address)));
   end Pitot_Aftermath;

   --  The configuration written and read back with the current task's run
   --  time ignored, then confirmed with one beep.
   procedure Save_And_Notify;

   --  After a compass task run: no count toward the task's rate without a
   --  completed read, the field into the IMU reply, the beep the read asked
   --  for, and the zero saved when a calibration ended.
   procedure Compass_Aftermath is
      Field : constant Adaflight.Vectors.Vector3 := Adaflight.STM32.Compass.Field;
      B     : Adaflight.Compass.Beep;
      Save  : Boolean;
      Zero  : Adaflight.Compass.Zero_Offsets;
   begin
      if not Adaflight.STM32.Compass.Read_Completed then
         Scheduler.Ignore_Task_Exec_Rate (Sched);
      end if;
      Ctx.Out_Views.State.IMU.Mag := (Field.X, Field.Y, Field.Z);
      Adaflight.STM32.Compass.Take_Beep (B);
      case B is
         when Adaflight.Compass.Silence =>
            null;
         when Adaflight.Compass.Calibration_Start =>
            Request_Beep (Adaflight.Beeper.Acc_Calibration);
         when Adaflight.Compass.Movement_Start =>
            Request_Beep (Adaflight.Beeper.Ready);
         when Adaflight.Compass.Calibrated =>
            Request_Beep (Adaflight.Beeper.Gyro_Calibrated);
         when Adaflight.Compass.Calibration_Failed =>
            Request_Beep (Adaflight.Beeper.Acc_Calibration_Fail);
      end case;
      Adaflight.STM32.Compass.Take_Save (Save, Zero);
      if Save then
         for C in Adaflight.Vectors.Coordinate loop
            Config.Compass_Config.Mag_Zero (Adaflight.Vectors.Coordinate'Pos (C)) := Interfaces.Integer_16 (Zero (C));
         end loop;
         Save_And_Notify;
      end if;
   end Compass_Aftermath;

   procedure Confirmation_Beeps (Count : Adaflight.Beeper.Beep_Count) is
   begin
      Adaflight.Beeper.Confirmation_Beeps (Beep, Beep_Settings, Beep_Conditions, Count);
      Follow_Beeper_LED;
   end Confirmation_Beeps;

   procedure Confirm_PID_Profile is
   begin
      Confirmation_Beeps (Natural'Min (3, Natural (Config.System_Config.Pid_Profile_Index)) + 1);
   end Confirm_PID_Profile;

   procedure Save_And_Notify is
      Unused_Success : Boolean;
   begin
      Scheduler.Ignore_Task_Exec_Time (Sched);
      Write_Configuration;
      Load_Configuration (Unused_Success);
      Confirmation_Beeps (1);
   end Save_And_Notify;

   procedure Silence_Beeper is
   begin
      Adaflight.Beeper.Silence_Beeper (Beep);
      Follow_Beeper_LED;
      Adaflight.STM32.Sound.Set (False);
   end Silence_Beeper;

   --  The beeper task: requests the beep of a flight log erase, then runs
   --  the update with its DShot beacon. The output is on with the update or
   --  during a crash recovery that beeps. The scheduler is told when the
   --  update was short.
   procedure Run_Beeper (Before : Unsigned_32) is
      Result : Adaflight.Beeper.Update_Outputs;
      Erase  : Boolean;
   begin
      Adaflight.STM32.Blackbox.Take_Erase_Beep (Erase);
      if Erase then
         Request_Beep (Adaflight.Beeper.Blackbox_Erase);
      end if;
      Adaflight.Beeper.Update (Beep, Beep_Settings, Beep_Conditions, Before, Result);
      Follow_Beeper_LED;
      if Result.Visual_Beep then
         Adaflight.STM32.OSD.Set_Visual_Beeper;
      end if;
      if Result.Beacon_Command then
         Adaflight.STM32.DShot_Output.Write_Command
           (Adaflight.DShot_Command.All_Motors, Adaflight.STM32.Control.Motor_Count,
            Unsigned_8 (Beep_Settings.Beacon_Tone),
            Adaflight.DShot_Command.Inline);
      end if;
      Adaflight.STM32.Sound.Set (Adaflight.Beeper.Is_On (Beep) or else Adaflight.STM32.Control.Crash_Beep);
      if Result.Ignore_Exec_Time then
         Scheduler.Ignore_Task_Exec_Time (Sched);
      end if;
   end Run_Beeper;

   --  The battery's alarm while its voltage alerts are on.
   procedure Battery_Alarms is
   begin
      case Adaflight.Battery.Alarm (Bat, Bat_Settings) is
         when Adaflight.Battery.Low =>
            Request_Beep (Adaflight.Beeper.Battery_Low);
         when Adaflight.Battery.Critical_Low =>
            Request_Beep (Adaflight.Beeper.Battery_Critical_Low);
         when Adaflight.Battery.Silence =>
            null;
      end case;
   end Battery_Alarms;

   --  A finished accelerometer calibration stored: its offsets, the
   --  calibration marked complete and the level trims reset, then written,
   --  read back and confirmed with a beep.
   procedure Store_Acc_Calibration is
   begin
      Config.Accelerometer_Config.Acc_Zero (0) := Integer_16 (Acc_State.Zero (Adaflight.Vectors.X));
      Config.Accelerometer_Config.Acc_Zero (1) := Integer_16 (Acc_State.Zero (Adaflight.Vectors.Y));
      Config.Accelerometer_Config.Acc_Zero (2) := Integer_16 (Acc_State.Zero (Adaflight.Vectors.Z));
      Config.Accelerometer_Config.Acc_Zero (3) := 1;
      Config.Accelerometer_Config.Accelerometer_Trims := (others => 0);
      Save_And_Notify;
   end Store_Acc_Calibration;

   procedure Acc_Update (Now_Us : Scheduler.Time_Us) is
      pragma Unreferenced (Now_Us);
      Raw         : Adaflight.STM32.Gyro.Axis_Values;
      OK          : Boolean;
      Calibrating : Adaflight.Accelerometer.Cycle_Count;
   begin
      Adaflight.STM32.Gyro.Read_Acc (Raw, OK);
      if not OK then
         return;
      end if;
      Calibrating := Acc_State.Calibrating;
      Adaflight.Accelerometer.Update
        (Acc_State, Acc_Settings, (Integer (Raw (0)), Integer (Raw (1)), Integer (Raw (2))), Acc_Cal);
      Adaflight.IMU_Debug.Record_Acc
        (Adaflight.STM32.Debug_Values.State, Acc_State,
         Adaflight.Vectors.Coordinate'Val (Adaflight.Axes.Axis'Pos (Adaflight.STM32.Debug_Values.Axis)));
      if Acc_State.Inflight_Ended then
         Request_Beep (Adaflight.Beeper.Acc_Calibration);
      end if;
      if (Calibrating = 1 and then Acc_State.Calibrating = 0) or else Acc_State.Inflight_Saved then
         Store_Acc_Calibration;
      end if;
      Ctx.Out_Views.State.IMU.Acc :=
        (0 => Float'Max (-1.0e6, Float'Min (1.0e6, Acc_State.Acc.X)),
         1 => Float'Max (-1.0e6, Float'Min (1.0e6, Acc_State.Acc.Y)),
         2 => Float'Max (-1.0e6, Float'Min (1.0e6, Acc_State.Acc.Z)));
   end Acc_Update;

   --  The battery settings from the stored battery, sensor and selected
   --  profile groups, read again at every battery task as the stored values
   --  may change.
   function Battery_Settings return Adaflight.Battery.Settings is
     (Adaflight.Config_Runtime.Battery_Settings_Of
        (Config.Battery_Config,
         Config.Battery_Profiles (Natural'Min (2, Natural (Config.System_Config.Active_Battery_Profile))),
         Config.Voltage_Sensor_Adc_Config (0), Config.Current_Sensor_Adc_Config,
         Config.Current_Sensor_Virtual_Config, Config.Esc_Sensor_Config,
         Adaflight.Config_Runtime.Sag_Compensation_Of (Config.Pid_Profiles, Config.Mixer_Config)));

   --  A selected battery profile takes effect on a connected battery, and on
   --  the sag compensation and the OSD.
   procedure Change_Battery_Profile is
   begin
      Bat_Settings := Battery_Settings;
      Adaflight.Battery.Change_Profile (Bat, Bat_Settings);
      Reload_Loop_Settings ((others => False));
   end Change_Battery_Profile;

   --  The pin of a tag as the configuration stores it: the port from one in
   --  the high nibble and the pin number in the low one.
   function Tagged_Pin (Tag : Unsigned_8) return Boolean is
     (Tag / 16 in 1 .. Adaflight.Pins.Port_Name'Pos (Adaflight.Pins.Port_Name'Last) + 1);

   function Pin_Of (Tag : Unsigned_8) return Adaflight.Pins.Pin is
     ((Port => Adaflight.Pins.Port_Name'Val (Natural (Tag / 16) - 1),
       Number => Adaflight.Pins.Pin_Number (Tag mod 16)))
     with Pre => Tagged_Pin (Tag);

   --  The converter's inputs in the reference's order, and each one's slot in
   --  the scan, minus one for an input off or without a channel.
   type Analog_Source is (Battery_Input, Current_Input, External_Input, RSSI_Input);
   ADC_Slots  : array (Analog_Source) of Integer range -1 .. 3 := (others => -1);
   ADC_Device : Natural := 0;

   --  An analog input's sample, zero when the input is off.
   function Analog (Source : Analog_Source) return Natural is
     (if ADC_Slots (Source) >= 0 then Natural (Adaflight.STM32.ADC.Scanned (ADC_Slots (Source))) else 0);

   --  The DMA streams of the SPI buses that devices took: a bus's transmit stream, then its receive stream, by its
   --  option or, at -1, by each option in turn past streams already owned. On an STM32F4 with bit-banged DShot a DMA2
   --  stream ends the search with none. STM32F405 and STM32F446 boards alone take streams, and a bus with both can
   --  read its gyro by DMA.
   procedure Allocate_SPI_Streams is
      No_DMA2 : constant Boolean :=
        Adaflight.STM32.Platform.F4 and then Adaflight.STM32.Motors.Bitbang_Active (Config);

      procedure Take
        (Which : Adaflight.Timer_Tables.Peripheral; Device : Natural; Option : Integer; Taken : out Boolean;
         S     : out Adaflight.Timer_Tables.DMA_Stream)
      is
         First : constant Integer := (if Option = -1 then 0 else Option);
         Last  : constant Integer :=
           (if Option = -1 then Adaflight.Timer_Tables.Max_Peripheral_Options - 1 else Option);
         Found : Boolean;
      begin
         Taken := False;
         for Opt in First .. Last loop
            Adaflight.Timer_Tables.Peripheral_Option (Which, Device, Opt, Found, S);
            if Found then
               exit when No_DMA2 and then S.Controller = 2;
               declare
                  K : constant Positive := (S.Controller - 1) * 8 + S.Stream + 1;
               begin
                  if CLI."=" (Env.DMA_Owners (K).Kind, CLI.Free) then
                     Env.DMA_Owners (K) :=
                       (Kind  => (if Adaflight.Timer_Tables."=" (Which, Adaflight.Timer_Tables.SPI_SDO)
                                  then CLI.SPI_SDO else CLI.SPI_SDI),
                        Index => Device + 1);
                     Taken := True;
                     exit;
                  end if;
               end;
            end if;
         end loop;
      end Take;
   begin
      if not Adaflight.Board.SPI_Streams then
         return;
      end if;
      for B in Adaflight.STM32.SPI.Bus loop
         if Adaflight.STM32.SPI.Started (B) and then Adaflight.STM32.SPI.Registered (B) then
            declare
               Device            : constant Natural := Adaflight.STM32.SPI.Bus'Pos (B);
               Listed            : constant Boolean := Device <= Config.Spi_Pin_Config'Last;
               Transmit, Receive : Adaflight.Timer_Tables.DMA_Stream;
               Sends, Receives   : Boolean;
            begin
               Take (Adaflight.Timer_Tables.SPI_SDO, Device,
                     (if Listed then Integer (Config.Spi_Pin_Config (Device).Tx_Dmaopt) else -1), Sends, Transmit);
               Take (Adaflight.Timer_Tables.SPI_SDI, Device,
                     (if Listed then Integer (Config.Spi_Pin_Config (Device).Rx_Dmaopt) else -1), Receives, Receive);
               if Sends and then Receives then
                  Adaflight.STM32.SPI.Streams.Assign (B, Transmit, Receive);
               end if;
            end;
         end if;
      end loop;
   end Allocate_SPI_Streams;

   --  The converter's scan as the reference starts it after the motors: the
   --  configured converter or an AT32F435's first, each input on with a pin
   --  the converter reaches in order, and the stream of the converter's DMA
   --  option unless a motor took it.
   procedure Start_ADC_Scan is
      A       : Adaflight.Config_Groups.Adc_Config_Record renames Config.Adc_Config;
      Sources : constant array (Analog_Source) of Adaflight.Config_Groups.Adc_Channel_Config_T_Record :=
        (A.Vbat, A.Current, A.External1, A.Rssi);
      Device  : constant Integer := (if Adaflight.Board.Scans_On_ADC1 then 0 else Integer (A.Device) - 1);
      Pins    : Adaflight.STM32.ADC.Input_Pins := (others => (Port => Adaflight.Pins.Port_A, Number => 0));
      Count   : Adaflight.STM32.ADC.Input_Count := 0;
      Taken   : Adaflight.STM32.ADC.Stream_Flags := (others => False);
      Found   : Boolean;
      Stream  : Adaflight.Timer_Tables.DMA_Stream;
   begin
      ADC_Slots := (others => -1);
      if Device not in 0 .. 2 then
         return;
      end if;
      ADC_Device := Device;
      for S in Analog_Source loop
         if Sources (S).Enabled and then Tagged_Pin (Sources (S).Io_Tag)
           and then Adaflight.STM32.ADC.Has_Channel (Pin_Of (Sources (S).Io_Tag), Device)
         then
            Pins (Count) := Pin_Of (Sources (S).Io_Tag);
            ADC_Slots (S) := Count;
            Count := Count + 1;
         end if;
      end loop;
      for M in 0 .. Natural'Min (8, Adaflight.STM32.Motors.Count) - 1 loop
         if Adaflight.STM32.Motors.Stream_Of (M) > 0 then
            Taken (Adaflight.STM32.Motors.Stream_Of (M)) := True;
         end if;
      end loop;
      Adaflight.Timer_Tables.Peripheral_Option
        (Adaflight.Timer_Tables.ADC, Device, Integer (A.Dmaopt (Device)), Found, Stream);
      Adaflight.STM32.ADC.Start_Scan
        (Device, Pins, Count, (Controller => Stream.Controller, Stream => Stream.Stream, Channel => Stream.Channel),
         Found, Taken);
   end Start_ADC_Scan;

   --  The internal ADC task: once the started conversion ends, both readings
   --  into the averages, the supply and core temperature to the status
   --  replies, then the next conversion.
   procedure Run_ADC_Internal is
      Busy : Boolean;
   begin
      Adaflight.STM32.ADC.Check_Internal (Busy);
      if Busy then
         return;
      end if;
      Adaflight.Internal_ADC.Process
        (Internal, Internal_Cal, Adaflight.STM32.ADC.Reference_Sample, Adaflight.STM32.ADC.Temperature_Sample);
      Adaflight.Power_Debug.Record_Internal_ADC (Adaflight.STM32.Debug_Values.State, Internal);
      Env.Status.Vref_Mv := Internal.Vref_Mv;
      Env.Status.Core_Temp_C := Internal.Core_Temperature;
      Ctx.Out_Views.State.Status.Core_Temperature := Internal.Core_Temperature;
      Adaflight.STM32.ADC.Start_Internal;
   end Run_ADC_Internal;

   --  The internal channels with the stored calibration overrides, where the
   --  chip takes them, or the chip's words, then nine passes of the task to fill the averages, each
   --  after at most a millisecond's wait for its conversion. The slope takes the processor's zero quotient for equal sensor readings
   --  and holds to the internal ADC unit's bound.
   procedure Init_Internal_ADC is
      A    : Adaflight.Config_Groups.Adc_Config_Record renames Config.Adc_Config;
      Takes : constant Boolean := Adaflight.STM32.ADC.Takes_Stored_Calibration;
      function Word (Stored, Chip : Unsigned_16) return Integer_32 is
        (Integer_32 (if Takes and then Stored /= 0 then Stored else Chip));
      Cal1  : constant Integer_32 := Word (A.Temp_Sensor_Calibration1, Adaflight.STM32.ADC.Sensor_Calibration_Base);
      Cal2  : constant Integer_32 := Word (A.Temp_Sensor_Calibration2, Adaflight.STM32.ADC.Sensor_Calibration_High);
      Slope : constant Integer_32 := (if Cal2 = Cal1 then 0 else 80 * 1_000 / (Cal2 - Cal1));
      Busy  : Boolean;
   begin
      Adaflight.STM32.ADC.Init_Internal;
      Internal_Cal :=
        (Vrefint_Cal => Word (A.Vref_Int_Calibration, Adaflight.STM32.ADC.Reference_Calibration),
         Ts_Cal1     => Integer_32'Min (4_095, Cal1),
         Ts_Slope_K  => Integer_32'Max (-10_000, Integer_32'Min (10_000, Slope)),
         Base_Temperature => Adaflight.STM32.ADC.Sensor_Base_Temperature);
      Adaflight.Internal_ADC.Init (Internal);
      for Pass in 1 .. 9 loop
         declare
            Start : constant Unsigned_32 := Adaflight.STM32.Time.Micros;
         begin
            loop
               Adaflight.STM32.ADC.Check_Internal (Busy);
               exit when not Busy or else Adaflight.STM32.Time.Micros - Start >= 1_000;
            end loop;
         end;
         Run_ADC_Internal;
      end loop;
   end Init_Internal_ADC;

   --  What the battery's other meters read: the ESC sensor's reading over
   --  every motor, the arming, the throttle status with the motor stop
   --  feature and the mixer's throttle for the virtual meter, and the
   --  measured supply for the analog meters.
   function Meters return Adaflight.Battery.Meter_Inputs is
      M : Adaflight.Battery.Meter_Inputs :=
        (ESC_Sensor   => Adaflight.STM32.ESC_Sensor.Feature_On,
         ESC          => <>,
         Armed        => Adaflight.STM32.Pilot.Armed,
         Throttle_Low => Adaflight.STM32.Pilot.Throttle_Low (Flight_Channels),
         Motor_Stop   => (Runtime_Features and Adaflight.Config_Fix.Feature_Motor_Stop) /= 0,
         Throttle     => Float'Max (0.0, Float'Min (1.0, Adaflight.STM32.Control.Throttle)),
         Now_Ms       => Adaflight.STM32.Time.Millis,
         Supply_Mv    => Unsigned_16'Min (16_000, Internal.Vref_Mv));
   begin
      if M.ESC_Sensor then
         declare
            C     : Adaflight.ESC_Sensor.Reading;
            Bound : constant := 2 ** 23;
         begin
            Adaflight.STM32.ESC_Sensor.Combined (Adaflight.STM32.Control.Motor_Count, C);
            M.ESC :=
              (Data_Age    => Natural (C.Data_Age),
               Voltage     => Natural (C.Voltage),
               Current     => Integer_32'Max (-Bound, Integer_32'Min (Bound, C.Current)),
               Consumption => Integer_32'Max (-Bound, Integer_32'Min (Bound, C.Consumption)));
         end;
      end if;
      return M;
   end Meters;

   procedure Run_Battery_Voltage is
   begin
      Bat_Settings := Battery_Settings;
      Adaflight.Battery.Update_Voltage
        (Bat, Bat_Settings, Analog (Battery_Input),
         Adaflight.STM32.Time.Millis, Meters);
      Adaflight.Power_Debug.Record_Battery (Adaflight.STM32.Debug_Values.State, Bat, Bat_Settings);
   end Run_Battery_Voltage;

   procedure Run_Battery_Current (Before : Unsigned_32) is
   begin
      Bat_Settings := Battery_Settings;
      Adaflight.Battery.Update_Current
        (Bat, Bat_Settings, Analog (Current_Input), Before, Meters);
      Adaflight.Power_Debug.Record_Current (Adaflight.STM32.Debug_Values.State, Bat);
   end Run_Battery_Current;

   --  A battery's connection: the PID profile for the detected cells while
   --  disarmed, then the RPM limiter's reset.
   procedure Battery_Presence is
      Events  : Adaflight.Battery.Presence_Events;
      Current : constant Adaflight.Config_Runtime.Profile_Index :=
        Natural'Min (3, Natural (Config.System_Config.Pid_Profile_Index));
      Chosen  : Adaflight.Config_Runtime.Profile_Index;
   begin
      Bat_Settings := Battery_Settings;
      Adaflight.Battery.Update_Presence (Bat, Bat_Settings, Events);
      if not Events.Connected then
         return;
      end if;
      if Events.Detected_Cells > 0 and then not Adaflight.STM32.Pilot.Armed then
         Chosen := Adaflight.Config_Runtime.Profile_For_Cells (Config.Pid_Profiles, Current, Events.Detected_Cells);
         if Chosen /= Current then
            Config.System_Config.Pid_Profile_Index := Unsigned_8 (Chosen);
            Reload_Loop_Settings (Adaflight.STM32.Control.Every_Part);
            Confirm_PID_Profile;
         end if;
      end if;
      Adaflight.STM32.Control.Reset_RPM_Limiter (Unsigned_16 (Bat.Voltage.Display_Filtered));
   end Battery_Presence;

   procedure Battery_States (Now_Us : Scheduler.Time_Us) is
   begin
      Adaflight.Battery.Update_States (Bat, Bat_Settings, Now_Us, Adaflight.STM32.Time.Millis);
   end Battery_States;

   --  The battery's readings into the replies and the status report: the
   --  analog and battery replies, the battery meter at its id with the
   --  current meter of the configured source, and the status's battery line.
   procedure Report_Battery is
      use type Adaflight.Battery.Voltage_Source;
      use type Adaflight.Battery.Current_Source;
      B : Adaflight.MSP_Out.Battery_Values renames Ctx.Out_Views.State.Battery;
      M : Adaflight.MSP_Common_Out.Meter_Values renames Ctx.Out_Views.Common.Meters;
      Volts    : constant Natural := Bat.Voltage.Display_Filtered;
      Source   : constant Adaflight.Battery.Current_Source := Bat_Settings.Current_Meter;
      Profile  : Adaflight.Config_Groups.Battery_Profile_Record renames
        Config.Battery_Profiles (Natural'Min (2, Natural (Config.System_Config.Active_Battery_Profile)));
      function Reading (Id : Unsigned_8; Of_Source : Adaflight.Battery.Current_Source)
                        return Adaflight.MSP_Common_Out.Current_Reading is
        (if Source = Of_Source
         then (Id => Id, mAh_Drawn => Bat.Current.mAh_Drawn, Amperage => Bat.Current.Amperage)
         else (Id => Id, mAh_Drawn => 0, Amperage => 0));
   begin
      B.Legacy_Voltage := Unsigned_16 ((Volts + 5) / 10);
      B.MAh_Drawn := Adaflight.Battery.mAh_Drawn (Bat);
      B.RSSI := Adaflight.STM32.Radio.RSSI;
      B.Amperage := Bat.Current.Amperage;
      B.Voltage := Unsigned_16 (Volts);
      B.Cell_Count := Unsigned_8 (Bat.Cells);
      B.Capacity_MAh := Profile.Battery_Capacity;
      B.State := Bat.Overall;
      M.Voltage_Count := 1;
      M.Voltages (1) :=
        (Id               => 10,
         Display_Filtered =>
           (if Bat_Settings.Voltage_Meter = Adaflight.Battery.Analog then Unsigned_16 (Volts) else 0));
      M.Current_Count := 3;
      M.Currents (1) := Reading (10, Adaflight.Battery.Analog);
      M.Currents (2) := Reading (80, Adaflight.Battery.Virtual);
      M.Currents (3) := Reading (90, Adaflight.Battery.MSP);
      Env.Status.Battery_Voltage := Unsigned_16 (Volts);
      Env.Status.Battery_Cells := Unsigned_8 (Bat.Cells);
      Env.Status.Battery_State := Bat.Overall;
   end Report_Battery;

   procedure Run_Telemetry (Now_Us : Scheduler.Time_Us);

   procedure No_Step is null;
   procedure No_Step_Period (Now_Us : Scheduler.Time_Us; Next_Period_Us : out Scheduler.Time_Delta) is
      pragma Unreferenced (Now_Us);
   begin
      Next_Period_Us := 0;
   end No_Step_Period;

   --  What the barometer's last call gives the scheduler: whether it counts
   --  towards the task's rate and execution time, and its next phase's time.
   Baro_Report        : Adaflight.Barometer_Task.Report;
   Baro_Next_State_Us : Integer_32 := -1;

   procedure Run_Baro (Now_Us : Scheduler.Time_Us; Next_Period_Us : out Scheduler.Time_Delta) is
   begin
      Adaflight.STM32.Baro.Update (Now_Us, Baro_Report, Baro_Next_State_Us);
      Next_Period_Us := Scheduler.Time_Delta (Unsigned_32'Min (Baro_Report.Sleep_Us, 2 ** 30));
   end Run_Baro;

   procedure Baro_Aftermath
     with No_Inline
   is
   begin
      if Baro_Report.Ignore_State_Time then
         Scheduler.Ignore_Task_State_Time (Sched);
      end if;
      if Baro_Report.Ignore_Exec_Time then
         Scheduler.Ignore_Task_Exec_Time (Sched);
      end if;
      if Baro_Report.Ignore_Exec_Rate then
         Scheduler.Ignore_Task_Exec_Rate (Sched);
      end if;
      Scheduler.Set_Next_State_Time (Sched, Baro_Next_State_Us);
   end Baro_Aftermath;

   package Tasks is new Adaflight.Task_Functions
     (SD_Card_Poll           => Adaflight.STM32.SD.Poll,
      Flash_Erase            => Adaflight.STM32.Flash_Chip.Erase_Step,
      MSP_Serial             => MSP_Serial,
      Battery_Presence       => Battery_Presence,
      Battery_States         => Battery_States,
      Battery_Alarms         => Battery_Alarms,
      Acc_Update             => Acc_Update,
      GPS_Rescue_Update      => Run_Rescue,
      Baro_Update            => Run_Baro,
      Pitot_Update           => Adaflight.STM32.Pitot.Update,
      Compass_Update         => Adaflight.STM32.Compass.Update,
      Position_Update        => No_Step,
      Rangefinder_Update     => Adaflight.STM32.Rangefinder.Update,
      Rangefinder_Process    => Adaflight.STM32.Rangefinder.Process,
      Optical_Flow_Update    => Adaflight.STM32.Optical_Flow.Update,
      Optical_Flow_Process   => Adaflight.STM32.Optical_Flow.Process,
      Telemetry_Poll_Sensors => Adaflight.STM32.Gyro.Poll_Temperature,
      Telemetry_Process      => Run_Telemetry,
      Camera_Control_Process => Adaflight.STM32.Camera_Control.Process);

   --  A gyro calibration's end: the gyro task's run time total and peaks
   --  are reset, and the beep sounds by the arming rule.
   procedure Finish_Gyro_Calibration with No_Inline is
   begin
      Scheduler.Reset_Task_Statistics (Sched, Scheduler.Gyro);
      if Adaflight.Gyro_Calibration_End.Beeps (Gyro_State.First_Arm_Started, Adaflight.STM32.Pilot.Disabled) then
         Request_Beep (Adaflight.Beeper.Gyro_Calibrated);
      end if;
   end Finish_Gyro_Calibration;

   --  The gyro task: one reading of each enabled gyro into the gyro
   --  filters' accumulation, and the core loop's cadence.
   procedure Run_Gyro is
      Raw      : Adaflight.STM32.Gyro.Axis_Values;
      --  A sample is read only where its flag is set.
      Raws     : Adaflight.Gyro_Filters.Raw_Samples;
      Read     : Adaflight.Gyro_Filters.Gyro_Flags := (others => False);
      Finished : Boolean;
   begin
      for G in 0 .. Gyro_Count - 1 loop
         if Gyro_Settings.Enabled (G) then
            Adaflight.STM32.Gyro.Read_Gyro (G, Raw, Read (G));
            Raws (G) := (Integer (Raw (0)), Integer (Raw (1)), Integer (Raw (2)));
         end if;
      end loop;
      Adaflight.Gyro_Filters.Accumulate (Gyro_State, Gyro_Settings, Raws, Read, Finished);
      if Adaflight.STM32.Debug_Values.Recording then
         Adaflight.Gyro_Debug.Record_Calibration (Adaflight.STM32.Debug_Values.State, Gyro_State);
      end if;
      if Finished then
         Finish_Gyro_Calibration;
      end if;
      Adaflight.Core_Loop.Gyro_Sampled (Cadence, Loop_Ratio);
   end Run_Gyro;

   --  The dynamic notch's deferred step between two readings of the clock,
   --  with its debug values.
   procedure Time_Notch_Step with No_Inline is
      Start : constant Unsigned_32 := Adaflight.STM32.Time.Micros;
   begin
      Adaflight.Gyro_Filters.Run_Notch_Step (Gyro_State, Throttle_Percent => Notch_Throttle);
      Adaflight.Gyro_Debug.Record_Notch_Step
        (Adaflight.STM32.Debug_Values.State, Gyro_State, Adaflight.STM32.Time.Micros - Start);
   end Time_Notch_Step;

   --  The filter task: the DShot telemetry's replies decoded, then the
   --  loop's filtering with the motors' frequencies and the throttle of the
   --  last receiver pass. While the notch's step time debug mode is selected,
   --  the notch's step runs after the filtering, timed.
   procedure Run_Filter (Now_Us : Scheduler.Time_Us) is
      Time_Step  : constant Boolean :=
        Adaflight.Debug.Selected (Adaflight.STM32.Debug_Values.State, Adaflight.Debug.FFT_Time);
      Multiplier : constant Float := Scheduler.Cycle_Time_Multiplier (Sched, Sched_Settings);
      Scale      : constant Adaflight.RPM_Filter.Cycle_Multiplier := Float'Max (0.25, Float'Min (4.0, Multiplier));
   begin
      Adaflight.STM32.DShot_Output.Update_Telemetry;
      Adaflight.Gyro_Filters.Filter (Gyro_State, Gyro_Settings, Now_Us, Throttle_Percent => Notch_Throttle,
                                     Motor_Hz => Adaflight.STM32.DShot_Output.Frequencies, Dt_Scale => Scale,
                                     Defer_Notch_Step => Time_Step);
      if Time_Step then
         Time_Notch_Step;
      end if;
      if Adaflight.STM32.Debug_Values.Recording then
         Adaflight.Gyro_Debug.Record_Filter
           (Adaflight.STM32.Debug_Values.State, Gyro_State, Gyro_Settings.Debug_Axis,
            Natural'Min (100, Sched.Average_Load_Percent));
         Adaflight.Gyro_Debug.Record_Multi (Adaflight.STM32.Debug_Values.State, Gyro_State, Gyro_Settings);
      end if;
   end Run_Filter;

   --  The attitude task: the estimate from the attitude lowpass of the gyro,
   --  the accelerometer and a calibrated compass, over the arming, the angle
   --  or horizon mode that turns the throttle correction on, the headfree
   --  mode, and the GPS course with the filtered yaw rate, then the angles
   --  and the quaternion into the attitude replies. A host image set to the
   --  simulator's direct attitude takes each packet's quaternion instead.
   procedure Run_Attitude (Now_Us : Scheduler.Time_Us) is
      Rates : constant Adaflight.Vectors.Vector3 :=
        (X => Gyro_State.Downsampled (Adaflight.Axes.Roll),
         Y => Gyro_State.Downsampled (Adaflight.Axes.Pitch),
         Z => Gyro_State.Downsampled (Adaflight.Axes.Yaw));
      Magnitude : constant Float := Float'Max (0.0, Float'Min (1.0e3, Acc_State.Magnitude));
      M : constant Adaflight.Arming.Mode_Set := Adaflight.STM32.Pilot.Flight_Modes;
      G : constant Adaflight.STM32.GPS.Readings := Adaflight.STM32.GPS.Current;
      Rate_Bound : constant := Adaflight.Attitude.Rate_Bound;
   begin
      Adaflight.STM32.Compass.Set_Gyro (Rates);
      if Adaflight.STM32.MCU.Simulated and then Adaflight.STM32.MCU.Simulator_Attitude_Direct then
         declare
            Fresh  : Boolean;
            Q      : Adaflight.Attitude.Quaternion;
            Legacy : Boolean;
         begin
            Adaflight.STM32.MCU.Simulator_Attitude (Fresh, Q, Legacy);
            if Fresh then
               Adaflight.Attitude.Set_From_Simulator (Att_State, Q, Legacy, M (Adaflight.Arming.Headfree_Mode));
            end if;
            Adaflight.Attitude.Update_Simulated
              (Att_State, Att_Config, Adaflight.STM32.Pilot.Armed,
               M (Adaflight.Arming.Angle_Mode) or else M (Adaflight.Arming.Horizon_Mode));
         end;
      else
         Adaflight.Attitude.Update
           (Att_State, Att_Config, Now_Us, Rates, Acc_State.Acc, Magnitude, Adaflight.STM32.Compass.Field,
            Use_Mag       => Adaflight.STM32.Compass.Enabled_And_Calibrated,
            Armed         => Adaflight.STM32.Pilot.Armed,
            Angle_Mode    => M (Adaflight.Arming.Angle_Mode) or else M (Adaflight.Arming.Horizon_Mode),
            Headfree_Mode => M (Adaflight.Arming.Headfree_Mode),
            Course        =>
              (Usable       =>
                 G.Present and then G.Fix and then Natural (G.Satellites) > Adaflight.Attitude.Min_Satellites,
               Ground_Speed => Natural (G.Ground_Speed),
               Course       => Natural'Min (3_599, Natural (G.Ground_Course)),
               Yaw_Rate     =>
                 Float'Max (-Rate_Bound, Float'Min (Rate_Bound, Gyro_State.Filtered (Adaflight.Axes.Yaw))),
               Fixed_Wing   => Adaflight.Mixer_Init.Is_Fixed_Wing (Adaflight.STM32.Pilot.Mixer_Mode)));
         Adaflight.Sensor_Debug.Record_Attitude (Adaflight.STM32.Debug_Values.State, Att_State);
      end if;
      Ctx.Out_Views.State.Attitude :=
        (Roll  => Integer_16 (Att_State.Euler.Roll),
         Pitch => Integer_16 (Att_State.Euler.Pitch),
         Yaw   => Integer_16 (Att_State.Euler.Yaw),
         W     => Adaflight.MSP_Out.Component (Att_State.Reported.W),
         X     => Adaflight.MSP_Out.Component (Att_State.Reported.X),
         Y     => Adaflight.MSP_Out.Component (Att_State.Reported.Y),
         Z     => Adaflight.MSP_Out.Component (Att_State.Reported.Z));
   end Run_Attitude;

   --  The check function of a task with one: the receiver task's over the
   --  link, the display's frame time, and the altitude and position holds'
   --  update events from the position estimate, or twice their period since
   --  their last run.
   procedure Check (Id : Scheduler.Task_Id; Delta_Us : Scheduler.Time_Delta; Due : out Boolean) is
   begin
      case Id is
         when Scheduler.Rx =>
            Due := Adaflight.STM32.Radio.Update_Check (Adaflight.RX_Task.In_Progress (RX_State));
         when Scheduler.OSD =>
            Due := Adaflight.STM32.OSD.Task_Due (Adaflight.STM32.Time.Micros);
         when Scheduler.Alt_Hold =>
            Due := False;
            if Adaflight.Build_Features.GPS then
               Adaflight.Position_Estimator.Take_Update (Pos_State, Adaflight.Position_Estimator.Altitude_Hold, Due);
               Due := Due or else Delta_Us >= 2 * Adaflight.Altitude_Hold.Nominal_Interval_Us;
            end if;
         when Scheduler.Pos_Hold =>
            Due := False;
            if Adaflight.Build_Features.GPS then
               Adaflight.Position_Estimator.Take_Update (Pos_State, Adaflight.Position_Estimator.Position_Hold, Due);
               Due := Due or else Delta_Us >= 2 * Adaflight.Position_Control.Nominal_Interval_Us;
            end if;
         when others =>
            Due := False;
      end case;
   end Check;

   --  Board inputs of each modes pass: failsafe, first arming gyro
   --  calibration, headfree offset, altitude estimate, menu, command line and
   --  joystick.
   function Sense return Adaflight.Arming.Inputs is
     (Failsafe_Receiving         => Adaflight.STM32.Radio.Failsafe_Receiving,
      Failsafe_Active            => Adaflight.STM32.Radio.Failsafe_Active,
      First_Arm_Gyro_Cal_Running => Adaflight.Gyro_Filters.First_Arm_Calibration_Running (Gyro_State),
      Headfree_Offset_Set        => Adaflight.Attitude.Headfree_Offset_Allowed (Att_State),
      Altitude_Available         => Pos_State.Valid_Z,
      CMS_In_Menu                => Adaflight.STM32.Menu.Open,
      CLI_Mode                   => Session.Open,
      Joystick_Active            => Joystick_In_Use,
      others                     => <>);

   --  Readiness inputs of a disarmed craft. Its attitude counts as upright
   --  within the small angle once established, or with no accelerometer. DShot
   --  streaming commands are read only where the boot grace check needs them.
   function Sense_Readiness (Channels : Adaflight.RC_Command.Channel_Values) return Adaflight.Arming.Readiness is
      Ready : Adaflight.Arming.Readiness (Sensed => True);
   begin
      Ready.Rx_Signal := Adaflight.STM32.Radio.Receiving;
      Ready.Upright := Upright;
      Ready.Gyro_Calibrated := Adaflight.Gyro_Filters.Calibration_Complete (Gyro_State);
      Ready.GPS_Fix := Adaflight.STM32.GPS.Has_Fix;
      Ready.GPS_Sats := Natural (Adaflight.STM32.GPS.Satellites);
      Ready.Acc_Calibrated := Adaflight.Accelerometer.Calibration_Complete (Acc_State);
      Ready.Acc_Has_Calibration := Acc_Has_Been_Calibrated;
      Ready.Baro_Calibrated := Adaflight.STM32.Baro.Calibrated;
      Ready.Mag_Calibrated := Adaflight.STM32.Compass.Calibration_Complete;
      Ready.Last_Beacon_Us := Beep.Last_Beacon_Us;
      Ready.OSD_Needs_Acc := Adaflight.STM32.OSD.Needs_Accelerometer;
      if Adaflight.Build_Features.Wing then
         Ready.Launch_Sensed := Launch_Inputs (Channels);
      end if;
      Ready.Motor_Protocol_Enabled := Adaflight.STM32.Motors.Count > 0;
      Ready.DShot_Telemetry := Adaflight.STM32.Motors.Telemetry_On;
      Ready.DShot_Telemetry_Active := Adaflight.STM32.DShot_Output.Telemetry_Active;
      Ready.Bitbang_Active := Adaflight.STM32.Motors.Bitbang_Active (Config);
      Ready.Bitbang_OK := Adaflight.STM32.Motors.Bitbang_OK;
      Ready.Late_Permille := Scheduler.CPU_Percentage_Late (Sched);
      if Adaflight.STM32.Pilot.Reason_Active (Adaflight.Arming.Boot_Grace)
        and then Adaflight.STM32.Time.Millis >= Unsigned_32 (Config.System_Config.Power_On_Arming_Grace_Time) * 1_000
        and then Adaflight.STM32.DShot_Output.Protocol_Is_DShot
      then
         Adaflight.STM32.DShot_Output.Streaming_Enabled (Ready.DShot_Streaming);
      end if;
      return Ready;
   end Sense_Readiness;

   --  One modes pass over board inputs, with readiness inputs where it may
   --  arm.
   procedure Run_Modes_Pass
     (Sensed : Adaflight.Arming.Inputs; Channels : Adaflight.RC_Command.Channel_Values;
      Aux : Adaflight.Modes.Aux_Values; Now_Us : Unsigned_32; Delta_Us : Natural;
      Asked : in out Adaflight.Arming.Outputs) is
   begin
      if Adaflight.STM32.Pilot.May_Arm then
         Adaflight.STM32.Pilot.Modes_Pass
           (Sensed, Sense_Readiness (Channels), Channels, Aux, Now_Us, Delta_Us, Asked);
      else
         Adaflight.STM32.Pilot.Modes_Pass (Sensed, (Sensed => False), Channels, Aux, Now_Us, Delta_Us, Asked);
      end if;
   end Run_Modes_Pass;

   --  The statistics at a disarm: the totals in the configuration move on
   --  past the minimum armed time, and a save waits half a second, unless
   --  one waits already.
   procedure Stats_On_Disarm is
      Stored   : Adaflight.Config_Groups.Stats_Config_Record renames Config.Stats_Config;
      T        : Adaflight.Flight_Stats.Totals :=
        (Flights => Stored.Stats_Total_Flights, Time_S => Stored.Stats_Total_Time_S,
         Dist_M  => Stored.Stats_Total_Dist_M, Mah_Used => Stored.Stats_Mah_Used);
      Schedule : Boolean;
   begin
      Adaflight.Flight_Stats.On_Disarm
        (Stats_Tracker, Adaflight.Config_Runtime.Flight_Stats_Settings_Of (Stored), T, Adaflight.STM32.Time.Millis,
         Adaflight.STM32.GPS.Current.Distance_Flown_Cm,
         Adaflight.Battery.mAh_Drawn (Bat), Schedule);
      Stored.Stats_Total_Flights := T.Flights;
      Stored.Stats_Total_Time_S := T.Time_S;
      Stored.Stats_Total_Dist_M := T.Dist_M;
      Stored.Stats_Mah_Used := T.Mah_Used;
      if Schedule then
         Adaflight.Dispatch.Add
           (Delayed, Adaflight.Dispatch_Targets.Target_Of (Adaflight.Dispatch_Targets.Write_Stats),
            Adaflight.STM32.Time.Micros, Adaflight.Flight_Stats.Save_Delay_Us);
      end if;
   end Stats_On_Disarm;

   --  The statistics' save when its delayed call comes due: written with the
   --  disarm beep while disarmed, still and with no other change unsaved,
   --  asked again after half a second while the craft moves.
   procedure Save_Stats is
      Action : Adaflight.Flight_Stats.Save_Action;
      function Rate (A : Adaflight.Axes.Axis) return Adaflight.Flight_Stats.Rate is
        (Float'Max (-1.0e6, Float'Min (1.0e6, Gyro_State.Filtered (A))));
   begin
      Adaflight.Flight_Stats.Write
        (Stats_Tracker, Adaflight.Config_Runtime.Flight_Stats_Settings_Of (Config.Stats_Config),
         Adaflight.STM32.Pilot.Armed, Adj_State.Config_Dirty, Rate (Adaflight.Axes.Roll), Rate (Adaflight.Axes.Pitch),
         Rate (Adaflight.Axes.Yaw), Action);
      case Action is
         when Adaflight.Flight_Stats.Save =>
            Write_Configuration;
            Request_Beep (Adaflight.Beeper.Disarming);
         when Adaflight.Flight_Stats.Retry =>
            Adaflight.Dispatch.Add
              (Delayed, Adaflight.Dispatch_Targets.Target_Of (Adaflight.Dispatch_Targets.Write_Stats),
               Adaflight.STM32.Time.Micros, Adaflight.Flight_Stats.Save_Delay_Us);
         when Adaflight.Flight_Stats.Nothing =>
            null;
      end case;
   end Save_Stats;

   --  The delayed calls that have come due, in the queue's order: the
   --  statistics' save, and while disarmed a reboot or a settings write an
   --  MSP request over the telemetry link asked for.
   procedure Run_Delayed is
      use Adaflight.Dispatch_Targets;
      use type Adaflight.Dispatch.Target;
      Now : constant Unsigned_32 := Adaflight.STM32.Time.Micros;
      T   : Adaflight.Dispatch.Target;
      Due : Boolean;
   begin
      loop
         Adaflight.Dispatch.Take_Due (Delayed, Now, T, Due);
         exit when not Due;
         Adaflight.STM32.Control.Inputs_Changed := True;
         if T = Target_Of (Write_Stats) then
            Save_Stats;
         elsif T = Target_Of (MSP_Reboot) then
            if not Adaflight.STM32.Pilot.Armed then
               Reboot_In (Delayed_Reboot);
            end if;
         elsif T = Target_Of (Write_Read_EEPROM) then
            if not Adaflight.STM32.Pilot.Armed then
               Config.System_Config.Configuration_State := 1;
               Save_Settings;
            end if;
         end if;
      end loop;
   end Run_Delayed;

   --  The telemetry ports opened or released as their sharing asks, and UART1
   --  back at the MSP rate with a fresh MSP framing when a stream gives it up.
   procedure Check_Telemetry is
      Was         : array (MSP_Line) of Boolean := (others => False);
      Armed       : constant Boolean := Adaflight.STM32.Pilot.Armed;
      Box_Present : constant Boolean := Adaflight.STM32.Pilot.Box_Configured (Adaflight.Modes.Telemetry);
      Box_Active  : constant Boolean := Adaflight.STM32.Pilot.Box_Active (Adaflight.Modes.Telemetry);
   begin
      for L in 1 .. Line_Count loop
         Was (L) := Line_Serial (L) /= Adaflight.STM32.Serial.VCP
                    and then Telemetry_Holds (UART_Of (Line_Serial (L)));
      end loop;
      Adaflight.STM32.FrSky_Hub.Check_State (Armed, Box_Present, Box_Active);
      if Adaflight.Build_Features.HoTT_Telemetry then
         Adaflight.STM32.HoTT.Check_State (Armed, Box_Present, Box_Active);
      end if;
      Adaflight.STM32.SmartPort.Check_State (Armed, Box_Present, Box_Active);
      if Adaflight.Build_Features.LTM_Telemetry then
         Adaflight.STM32.LTM.Check_State (Armed, Box_Present, Box_Active);
      end if;
      if Adaflight.Build_Features.MAVLink_Telemetry then
         Adaflight.STM32.MAVLink.Check_State (Armed, Box_Present, Box_Active, Adaflight.STM32.Time.Millis);
      end if;
      if Adaflight.Build_Features.IBus_Telemetry then
         Adaflight.STM32.IBus.Check_State (Armed, Box_Present, Box_Active);
      end if;
      for L in 1 .. Line_Count loop
         if Was (L) and then not Telemetry_Holds (UART_Of (Line_Serial (L))) then
            Open_Line (L);
         end if;
      end loop;
   end Check_Telemetry;

   --  Stick commands that this board can serve.
   procedure Run_Commands (Commands : Adaflight.Arming.Command_Set) is
   begin
      if Commands (Adaflight.Arming.Gyro_Calibration) then
         Adaflight.Gyro_Filters.Start_Calibration (Gyro_State, Gyro_Settings, First_Arm => False);
      end if;
      if Commands (Adaflight.Arming.Baro_Ground_Level) then
         Adaflight.STM32.Baro.Set_Ground_Level;
      end if;
      if Commands (Adaflight.Arming.Acc_Calibration) then
         Adaflight.Accelerometer.Start_Calibration (Acc_State);
      end if;
      if Commands (Adaflight.Arming.Mag_Calibration) then
         Adaflight.STM32.Compass.Start_Calibration;
      end if;
      if Commands (Adaflight.Arming.Camera_Enter) then
         Press_Camera_Key (0, 0);
      elsif Commands (Adaflight.Arming.Camera_Left) then
         Press_Camera_Key (1, 0);
      elsif Commands (Adaflight.Arming.Camera_Up) then
         Press_Camera_Key (2, 0);
      elsif Commands (Adaflight.Arming.Camera_Right) then
         Press_Camera_Key (3, 0);
      elsif Commands (Adaflight.Arming.Camera_Down) then
         Press_Camera_Key (4, 0);
      elsif Commands (Adaflight.Arming.Camera_Up_Hold) then
         Press_Camera_Key (2, 2_000);
      end if;
      for Profile in Adaflight.Arming.PID_Profile_1 .. Adaflight.Arming.PID_Profile_3 loop
         if Commands (Profile) then
            Config.System_Config.Pid_Profile_Index :=
              Unsigned_8 (Adaflight.Arming.Stick_Command'Pos (Profile)
                          - Adaflight.Arming.Stick_Command'Pos (Adaflight.Arming.PID_Profile_1));
            Reload_Loop_Settings (Adaflight.STM32.Control.Every_Part);
            Confirm_PID_Profile;
         end if;
      end loop;
      for Profile in Adaflight.Arming.Rate_Profile_1 .. Adaflight.Arming.Rate_Profile_4 loop
         if Commands (Profile) then
            Config.System_Config.Active_Rate_Profile :=
              Unsigned_8 (Adaflight.Arming.Stick_Command'Pos (Profile)
                          - Adaflight.Arming.Stick_Command'Pos (Adaflight.Arming.Rate_Profile_1));
            Reload_Loop_Settings (Adaflight.STM32.Control.Every_Part);
         end if;
      end loop;
      if Commands (Adaflight.Arming.Dashboard_Cycling_Off) then
         Adaflight.STM32.Dashboard.Disable_Cycling;
      end if;
      if Commands (Adaflight.Arming.Dashboard_Cycling_On) then
         Adaflight.STM32.Dashboard.Enable_Cycling;
      end if;
      for Command in Adaflight.Arming.VTX_Command loop
         if Commands (Command) then
            Adaflight.STM32.VTX.Step (Config, Command, Adaflight.STM32.Pilot.Armed);
         end if;
      end loop;
   end Run_Commands;

   --  What the arming logic asked of the board after a step: the GPS home
   --  resets, the trust in the GPS course, the resets of the RPM limiter, the
   --  I terms and the modelled airspeed, the OSD's statistics page, the flight
   --  statistics at arming and disarming, the stick commands the board can
   --  serve, the saves, the trims, the beeper, the first arming calibration,
   --  the headfree offset, the failsafe's monitoring, the attitude task's
   --  rate, the telemetry ports' state and the DShot commands queued for the
   --  motors.
   procedure Apply (Step : Adaflight.Arming.Outputs) is
      use type Adaflight.Arming.Command_Set;
      Trims : Adaflight.Config_Groups.Integer_16_List_2 renames Config.Accelerometer_Config.Accelerometer_Trims;
      Set   : Boolean;
   begin
      for I in 1 .. Step.GPS_Home_Resets loop
         Adaflight.STM32.GPS.Reset_Home;
      end loop;
      if Step.GPS_Heading_Blocked then
         Att_State.GPS_Heading := False;
      end if;
      if Step.RPM_Limiter_Resets > 0 then
         Adaflight.STM32.Control.Reset_RPM_Limiter (Unsigned_16 (Bat.Voltage.Display_Filtered));
      end if;
      if Step.Iterm_Resets > 0 then
         Adaflight.STM32.Control.Reset_Iterm;
      end if;
      if Adaflight.Build_Features.Wing and then Step.TPA_Speed_Resets > 0 then
         Adaflight.STM32.Control.Reset_TPA_Speed;
      end if;
      case Step.OSD_Stats is
         when Adaflight.Arming.Unchanged => null;
         when Adaflight.Arming.Allow_Stats => Adaflight.STM32.OSD.Suppress_Stats (False);
         when Adaflight.Arming.Suppress_Stats => Adaflight.STM32.OSD.Suppress_Stats (True);
      end case;
      for I in 1 .. Step.Stats_Arms loop
         Adaflight.Flight_Stats.On_Arm
           (Stats_Tracker, Adaflight.STM32.Time.Millis, Adaflight.STM32.GPS.Current.Distance_Flown_Cm);
      end loop;
      for I in 1 .. Step.Stats_Disarms loop
         Stats_On_Disarm;
      end loop;
      for I in 1 .. Step.RC_Stats_Arms loop
         Adaflight.RC_Stats.Notify_Arming (RC_Stats_State);
         Adaflight.Dyn_Notch.Reset_Max_Center (Gyro_State.Dyn);
         Adaflight.STM32.Control.Acro_Trainer_Init;
      end loop;
      if Step.Commands /= Adaflight.Arming.No_Commands then
         Run_Commands (Step.Commands);
      end if;
      if Step.Trim_Roll /= 0 or else Step.Trim_Pitch /= 0 then
         Trims (0) := Integer_16 (Integer'Max (-300, Integer'Min (300, Integer (Trims (0)) + Step.Trim_Roll)));
         Trims (1) := Integer_16 (Integer'Max (-300, Integer'Min (300, Integer (Trims (1)) + Step.Trim_Pitch)));
      end if;
      if Step.Saves > 0 then
         Save_And_Notify;
      end if;
      if Step.Beeper.Calls > 0 then
         Adaflight.Arming_Beeps.Play (Beep, Beep_Settings, Beep_Conditions, Step.Beeper);
         Follow_Beeper_LED;
         if Step.Beeper.Silenced then
            Adaflight.STM32.Sound.Set (False);
         end if;
      end if;
      if Step.First_Arm_Gyro_Cal > 0 then
         Adaflight.Gyro_Filters.Start_Calibration (Gyro_State, Gyro_Settings, First_Arm => True);
      end if;
      if Step.Disarm_Calls > 0 then
         Adaflight.STM32.Blackbox.Disarmed
           (Adaflight.STM32.Pilot.Last_Disarm_Reason, Adaflight.STM32.Time.Micros, Adaflight.STM32.Time.Millis);
      end if;
      if Step.Headfree_Offsets > 0 then
         Adaflight.Attitude.Set_Headfree_Offset (Att_State, Set);
      end if;
      if Step.Start_Failsafe_Monitoring then
         Adaflight.STM32.Radio.Start_Failsafe_Monitoring;
      end if;
      if Adaflight.Arming."/=" (Step.Telemetry_Ports, Adaflight.Arming.No_Port_Change) then
         Check_Telemetry;
      end if;
      if Step.Telemetry_Cleans > 0 then
         Adaflight.STM32.DShot_Output.Clean_Telemetry;
      end if;
      for I in 1 .. Natural'Min (Step.DShot_Commands.Count, Adaflight.Arming.Command_Slot'Last) loop
         Adaflight.STM32.DShot_Output.Write_Command
           (Adaflight.DShot_Command.All_Motors, Adaflight.STM32.Control.Motor_Count,
            Unsigned_8 (Adaflight.Arming.Command_Code (Step.DShot_Commands.Items (I))), Adaflight.DShot_Command.Inline);
      end loop;
   end Apply;

   --  The arming and mode state into the replies: the disable reasons, the
   --  flight mode flags, the active boxes and the armed flag.
   procedure Report_Pilot is
      Status : Adaflight.MSP_Out.Status_Values renames Ctx.Out_Views.State.Status;
   begin
      Report_Status;
      Adaflight.MSP_Box.Pack_Flight_Mode_Flags
        (Active => Offered, Armed => Adaflight.STM32.Pilot.Armed, Flight => Adaflight.STM32.Pilot.Flight_Modes,
         Switches => Adaflight.STM32.Pilot.Active_Boxes, Wing => Adaflight.Build_Features.Wing,
         Packed => Status.Mode_Flags,
         Count => Status.Mode_Flag_Count);
      Ctx.Out_Views.Active := Offered;
      Ctx.Control.Armed := Adaflight.STM32.Pilot.Armed;
   end Report_Pilot;

   --  The receiver's channels into the replies.
   procedure Report_Channels is
   begin
      Ctx.Out_Views.State.RC.Count :=
        Natural'Min (Adaflight.STM32.Radio.Channel_Count, Adaflight.MSP_Out.Channel_Count);
      for I in 0 .. Ctx.Out_Views.State.RC.Count - 1 loop
         Ctx.Out_Views.State.RC.Channels (I) :=
           Float'Max (0.0, Float'Min (65_535.0, Adaflight.STM32.Radio.Channel (I)));
      end loop;
   end Report_Channels;

   --  The flight channels of the receiver, as the arming logic and the core
   --  loop read them.
   function Flight_Channels return Adaflight.RC_Command.Channel_Values is
      Channels : Adaflight.RC_Command.Channel_Values := (others => 1_500.0);
   begin
      for Ch in Adaflight.RC_Command.Channel loop
         Channels (Ch) := Adaflight.STM32.Limits.Within (Adaflight.STM32.Radio.Channel (Ch), 750.0, 2_250.0);
      end loop;
      return Channels;
   end Flight_Channels;

   --  The PID loop task: the pass over the control loop with what the board
   --  senses, what the runaway check asked, the gyro's dynamic lowpass at a
   --  new throttle step, and the motor outputs into the motor reply, which
   --  reads them disabled until the motors have a driver.
   --  The first thirty-two boxes active as the log's flight mode word.
   function Box_Word return Unsigned_32 is
      Active : constant Adaflight.Modes.Mask := Adaflight.STM32.Pilot.Active_Boxes;
      Word   : Unsigned_32 := 0;
   begin
      for B in Adaflight.Modes.Box'First .. Adaflight.Modes.Box'Val (31) loop
         Word := Word or Shift_Left (Unsigned_32 (Boolean'Pos (Active (B))), Adaflight.Modes.Box'Pos (B));
      end loop;
      return Word;
   end Box_Word;

   --  The GPS date and time as seconds since 1970, zero without a valid one
   --  from 1980 on.
   function GPS_Epoch return Unsigned_32 is
      T : constant Adaflight.GPS_Frames.Date_Time := Adaflight.STM32.GPS.Time;
      D : Adaflight.RTC.Date_Time;
      Seconds : Integer_64;
   begin
      if not T.Valid or else T.Year < 1980 or else T.Month not in 1 .. 12 or else T.Day not in 1 .. 31
        or else T.Hour > 23 or else T.Minute > 59 or else T.Second > 60
      then
         return 0;
      end if;
      D := (Year => Unsigned_16 (T.Year), Month => Unsigned_8 (T.Month), Day => Unsigned_8 (T.Day),
            Hours => Unsigned_8 (T.Hour), Minutes => Unsigned_8 (T.Minute), Seconds => Unsigned_8 (T.Second),
            Millis => 0);
      Seconds := Adaflight.RTC.Seconds_Of (Adaflight.RTC.Date_To_Time (D));
      return (if Seconds in 0 .. Integer_64 (Unsigned_32'Last) then Unsigned_32 (Seconds) else 0);
   end GPS_Epoch;

   --  What the log reads from the flight before the pass, filled in place.
   Facts_Now : Adaflight.STM32.Blackbox.Facts;

   procedure Update_Log_Facts is
      F : Adaflight.STM32.Blackbox.Facts renames Facts_Now;
      Profile : Adaflight.PID_Profile.Profile renames Adaflight.STM32.Pilot.Profile.all;

      procedure Frame_Facts is
         G   : constant Adaflight.STM32.GPS.Readings := Adaflight.STM32.GPS.Current;
         Mag : constant Adaflight.Vectors.Vector3 := Adaflight.STM32.Compass.Field;
      begin
         F.VBat_Latest := Unsigned_16 (Natural'Min (65_535, Bat.Voltage.Unfiltered));
         F.Amperage :=
           Integer_32'Max (-2 ** 31, Integer_32'Min (2 ** 31 - 1, Integer_32 (Bat.Current.Amperage_Latest)));
         F.RSSI := Adaflight.STM32.Radio.RSSI;
         for A in Adaflight.Axes.Axis loop
            F.Gyro_Filtered (Adaflight.Axes.Axis'Pos (A)) :=
              Float'Max (-1.0e6, Float'Min (1.0e6, Gyro_State.Filtered (A)));
            F.Gyro_Raw (Adaflight.Axes.Axis'Pos (A)) :=
              Float'Max (-1.0e6, Float'Min (1.0e6, Gyro_State.Downsampled (A)));
         end loop;
         F.Acc := (0 => Float'Max (-1.0e6, Float'Min (1.0e6, Acc_State.Acc.X)),
                   1 => Float'Max (-1.0e6, Float'Min (1.0e6, Acc_State.Acc.Y)),
                   2 => Float'Max (-1.0e6, Float'Min (1.0e6, Acc_State.Acc.Z)));
         F.Mag := (0 => Float'Max (-1.0e6, Float'Min (1.0e6, Mag.X)),
                   1 => Float'Max (-1.0e6, Float'Min (1.0e6, Mag.Y)),
                   2 => Float'Max (-1.0e6, Float'Min (1.0e6, Mag.Z)));
         F.Quaternion_W := Att_State.Reported.W;
         F.Quaternion_XYZ := (0 => Att_State.Reported.X, 1 => Att_State.Reported.Y, 2 => Att_State.Reported.Z);
         F.Slow :=
           (Flight_Mode_Flags        => Box_Word,
            State_Flags              => (if G.Fix_Home then 1 else 0) or (if G.Fix then 2 else 0)
                                        or (if G.Fix_Ever then 4 else 0),
            Failsafe_Phase           => Adaflight.STM32.Radio.Failsafe_Phase,
            RX_Signal_Received       => Adaflight.STM32.Radio.Receiving,
            RX_Flight_Channels_Valid => Adaflight.STM32.Radio.Flight_Channels_Valid);
         F.GPS :=
           (Home          => G.Home,
            Position      => (Lat => G.Latitude, Lon => G.Longitude, Alt_Cm => G.Altitude_Cm),
            Num_Sat       => G.Satellites,
            Speed_3D      => G.Speed_3D,
            Ground_Speed  => G.Ground_Speed,
            Ground_Course => G.Ground_Course,
            Vel_N         => G.Velocity.North,
            Vel_E         => G.Velocity.East,
            Vel_D         => G.Velocity.Down,
            Time_Ms       => G.Time_Ms,
            Epoch         => GPS_Epoch,
            Use_3D_Speed  => G.Use_3D_Speed);
         F.Surface_Raw := Adaflight.STM32.Rangefinder.Raw_Altitude_Cm;
         F.Baro_Alt := Integer_32 (Float'Max (-2.0e9, Float'Min (2.0e9, Adaflight.STM32.Baro.Altitude_Cm)));
         F.Airspeed := Float'Max (-1.0e6, Float'Min (1.0e6, Adaflight.STM32.Pitot.Airspeed_Cm_S));
         F.Diff_Pressure := Float'Max (-1.0e6, Float'Min (1.0e6, Adaflight.STM32.Pitot.Diff_Pressure_Pa));
         F.Debug := Adaflight.Blackbox.Debug_Values (Adaflight.STM32.Debug_Values.State.Data);
      end Frame_Facts;
   begin
      F.Now_Ms := Adaflight.STM32.Time.Millis;
      F.Arming_Beep_Us := Adaflight.Beeper.Arming_Beep_Time (Beep);
      F.Battery_Voltage := Unsigned_16 (Natural'Min (65_535, Bat.Voltage.Display_Filtered));
      F.GPS_Feature := Adaflight.STM32.GPS.Enabled;
      F.Conditions.Has_Servos := Adaflight.STM32.Control.Uses_Servos;
      F.Conditions.DShot_Telemetry := Adaflight.STM32.Motors.Telemetry_On;
      F.Conditions.Acc_Present := Gyro_Report.Acc_Found;
      F.Conditions.Mag_Present := Adaflight.STM32.Compass.Detected;
      F.Conditions.Baro_Present := Adaflight.STM32.Baro.Detected;
      F.Conditions.Rangefinder_Present := Adaflight.STM32.Rangefinder.Detected;
      F.Conditions.RSSI_Configured := Adaflight.STM32.Radio.RSSI_Configured;
      F.Conditions.Debug_Active := Config.System_Config.Debug_Mode /= 0;
      F.Conditions.Voltage_Meter := Bat_Settings.Voltage_Meter;
      F.Conditions.Current_Meter := Bat_Settings.Current_Meter;
      for A in Adaflight.Axes.Axis loop
         F.Conditions.PID_D (Adaflight.Axes.Axis'Pos (A)) := Integer_32 (Profile.Gains (A).D);
         if Adaflight.Build_Features.Wing then
            F.Conditions.PID_S (Adaflight.Axes.Axis'Pos (A)) := Integer_32 (Profile.Gains (A).S);
         end if;
      end loop;
      F.Slow.Flight_Mode_Flags := Box_Word;
      if Adaflight.STM32.Blackbox.Logging then
         Frame_Facts;
      end if;
   end Update_Log_Facts;

   --  The servo mixer's values in the MSP servo reply.
   procedure Show_Servos is
   begin
      for N in Adaflight.Servo_Mixer.Servo_Index loop
         Ctx.Out_Views.Peripheral.Outputs (N + 1) := Adaflight.STM32.Control.Servo (N);
      end loop;
   end Show_Servos;

   procedure Set_Log_Info with No_Inline is
   begin
      Adaflight.STM32.Blackbox.Set_Info
        (Adaflight.Blackbox_Info.Sysinfo_Of (Config, Log_Facts, Wing => Adaflight.Build_Features.Wing));
   end Set_Log_Info;

   --  What a control loop reads from other tasks: arming, receiver and modes,
   --  attitude and acceleration, autopilot, battery and settings.
   procedure Read_Task_Results with No_Inline is
      Channels : constant Adaflight.RC_Command.Channel_Values := Flight_Channels;
      Mode     : constant Adaflight.Mixer_Init.Mixer_Mode := Adaflight.STM32.Pilot.Mixer_Mode;
      I        : Adaflight.PID_Controller.Inputs renames Adaflight.STM32.Control.Next;
      M        : Adaflight.Mixer.Inputs renames Adaflight.STM32.Control.Next_Mix;
      Trims    : Adaflight.Config_Groups.Integer_16_List_2 renames Config.Accelerometer_Config.Accelerometer_Trims;
   begin
      I.Armed := Adaflight.STM32.Pilot.Armed;
      I.Acc_Present := Gyro_Report.Acc_Found;
      M.Failsafe := Adaflight.STM32.Radio.Failsafe_Active;
      M.Box_3D := Adaflight.STM32.Pilot.Box_Active (Adaflight.Modes.Three_D);
      I.Attitude := (Adaflight.Axes.Roll => Att_State.Euler.Roll, Adaflight.Axes.Pitch => Att_State.Euler.Pitch);
      I.Trims := (Adaflight.Axes.Roll  => Integer'Max (-300, Integer'Min (300, Integer (Trims (0)))),
                  Adaflight.Axes.Pitch => Integer'Max (-300, Integer'Min (300, Integer (Trims (1)))));
      I.Jerk_Magnitude := Adaflight.STM32.Limits.Within (Acc_State.Jerk_Magnitude, 0.0, 1.0e30);
      M.Cos_Tilt := Adaflight.STM32.Limits.Within (Adaflight.Attitude.Cos_Tilt (Att_State), -1.0, 1.0);
      M.Throttle_Angle_Correction := Integer'Max (-1_000, Integer'Min (1_000, Att_State.Throttle_Correction));
      M.RC_Data_Throttle := Channels (Adaflight.RC_Command.Throttle_Channel);
      if Adaflight.Build_Features.GPS and then not Adaflight.Build_Features.Wing then
         I.Autopilot_Angle := (Adaflight.Axes.Roll  => Pos_Hold_State.Control.Angle_Roll,
                               Adaflight.Axes.Pitch => Pos_Hold_State.Control.Angle_Pitch);
         I.Autopilot_In_Control := Adaflight.Position_Hold.In_Control (Pos_Hold_State);
         I.Below_Landing_Altitude :=
           Pos_State.Control_Altitude_Cm < 100.0 * Float (Config.Autopilot_Config.Landing_Altitude_M);
         M.Autopilot_Throttle_Valid := True;
         M.Autopilot_Throttle := Alt_Hold_State.Control.Throttle_Out;
      end if;
      I.Autopilot_Max_Angle := Control_Settings.Max_Angle;
      M.Battery_Voltage := Unsigned_16 (Bat.Voltage.Display_Filtered);
      M.Sag_Cell_Voltage := Adaflight.Battery.Sag_Cell_Voltage (Bat);
      M.Battery_Voltage_Latest := Bat.Voltage.Unfiltered;
      if Adaflight.STM32.Control.Uses_Servos then
         Adaflight.STM32.Control.Set_Servo_Config (Config);
      end if;
      Adaflight.STM32.Control.Set_Conditions
        (Channels,
         Resets_Yaw  => Adaflight.Core_Loop.Resets_Yaw
                          (Adaflight.STM32.Pilot.Sticks_Arm, Channels (Adaflight.RC_Command.Throttle_Channel),
                           Natural (Config.Rx_Config.Mincheck), Mode, Config.Servo_Config.Tri_Unarmed_Servo /= 0),
         Log_Device  => Adaflight.STM32.Blackbox.Device_Set,
         CLI_Open    => Session.Open,
         PID_Audio   => Adaflight.STM32.Pilot.PID_Audio_Present);
   end Read_Task_Results;

   procedure Run_Control (Before : Unsigned_32) is
      I : Adaflight.PID_Controller.Inputs renames Adaflight.STM32.Control.Next;
   begin
      if not Adaflight.STM32.Blackbox.Idle then
         Update_Log_Facts;
         Adaflight.STM32.Blackbox.Set_Facts (Facts_Now);
         if Adaflight.STM32.Blackbox.Needs_Info then
            Set_Log_Info;
         end if;
      end if;
      I.Now_Us := Before;
      for A in Adaflight.Axes.Axis loop
         I.Gyro (A) := Adaflight.STM32.Limits.Within
           (Gyro_State.Filtered (A), -Adaflight.PID_Controller.Rate_Bound, Adaflight.PID_Controller.Rate_Bound);
      end loop;
      I.Gyro_Overflow := Gyro_State.Overflow_Detected;
      I.Yaw_Spin_Detected := Gyro_State.Yaw_Spin_Detected;
      if Adaflight.STM32.Control.Inputs_Changed then
         Read_Task_Results;
      end if;
      if Adaflight.Build_Features.Wing then
         Adaflight.STM32.Control.Next_Launch := Launch_Inputs (Flight_Channels);
      end if;
      Adaflight.STM32.Control.Pass;
      if Adaflight.STM32.Control.Step_Written then
         Apply (Adaflight.STM32.Control.Step);
      end if;
      if Adaflight.STM32.Control.Uses_Servos then
         Show_Servos;
      end if;
      if Adaflight.STM32.Control.Throttle_Step_Changed then
         Adaflight.Gyro_Filters.Update_Dynamic_Lowpass
           (Gyro_State, Gyro_Settings, Adaflight.STM32.Control.Throttle_Step);
      end if;
   end Run_Control;

   --  The receiver task's state machine: the rate ignored on every step but
   --  the last, the check step through the link and the arming's receiver
   --  pass with the frame rate, the modes step through the arming's modes
   --  pass over the auxiliary channels, the update step through the RC
   --  commands and the arming status, then what the passes asked, the step's
   --  estimate for the scheduler and the channels into the RC reply.
   --  The arming disable reasons other units decide: the failsafe's lost link
   --  and active failsafe, and the command line's hold while its session is
   --  open.
   procedure Sync_Reasons is
   begin
      Adaflight.STM32.Pilot.Set_Reason (Adaflight.Arming.Rx_Loss, Adaflight.STM32.Radio.Failsafe_Rx_Loss);
      Adaflight.STM32.Pilot.Set_Reason
        (Adaflight.Arming.Failsafe_Active, Adaflight.STM32.Radio.Failsafe_Blocks_Arming);
      Adaflight.STM32.Pilot.Set_Reason (Adaflight.Arming.CLI_Open, Session.Arming_Held);
      Adaflight.STM32.Pilot.Set_Reason
        (Adaflight.Arming.CMS_Open, Adaflight.Build_Features.Menus and then Adaflight.STM32.Menu.Arming_Held);
      Adaflight.STM32.Pilot.Set_Reason
        (Adaflight.Arming.Reboot_Required,
         MSP_Reboot_Required or else (Adaflight.Build_Features.Menus and then Adaflight.STM32.Menu.Reboot_Required));
   end Sync_Reasons;

   --  The names the OSD shows for each adjustment.
   --  The adjustment labels in one text, each at its start for its length. The text ends with room for a
   --  longest one, so every slice stays within it by its types.
   Adjustment_Label_Pool_Length : constant := 282;
   Adjustment_Label_Text : constant String (1 .. Adjustment_Label_Pool_Length + 24) :=
     "RC RATERC EXPOTHROTTLE EXPOROLL RATEYAW RATEPITCH/ROLL PPITCH/ROLL IPITCH/ROLL DYAW PYAW IYAW DRATE PROF"
     & "ILEPITCH RATEPITCH PPITCH IPITCH DRC RATE YAWPITCH/ROLL FFF TRANSITIONHORIZON STRENGTHPID AUDIOPITCH FYA"
     & "W FOSD PROFILELED PROFILELED DIMMERSLIDER MASTER MULTIPLIERBATTERY PROFILE                        ";
   type Adjustment_Label_Start is range 0 .. Adjustment_Label_Pool_Length;
   type Adjustment_Label_Length is range 0 .. 24;
   Adjustment_Label_Starts : constant array (Adaflight.Adjustments.Function_Kind) of Adjustment_Label_Start :=
     (Adaflight.Adjustments.None => 0, Adaflight.Adjustments.RC_Rate => 0, Adaflight.Adjustments.RC_Expo => 7,
      Adaflight.Adjustments.Throttle_Expo => 14, Adaflight.Adjustments.Pitch_Roll_Rate => 27,
      Adaflight.Adjustments.Yaw_Rate => 36, Adaflight.Adjustments.Pitch_Roll_P => 44,
      Adaflight.Adjustments.Pitch_Roll_I => 56, Adaflight.Adjustments.Pitch_Roll_D => 68,
      Adaflight.Adjustments.Yaw_P => 80, Adaflight.Adjustments.Yaw_I => 85, Adaflight.Adjustments.Yaw_D => 90,
      Adaflight.Adjustments.Rate_Profile => 95, Adaflight.Adjustments.Pitch_Rate => 107,
      Adaflight.Adjustments.Roll_Rate => 27, Adaflight.Adjustments.Pitch_P => 117,
      Adaflight.Adjustments.Pitch_I => 124, Adaflight.Adjustments.Pitch_D => 131,
      Adaflight.Adjustments.Roll_P => 50, Adaflight.Adjustments.Roll_I => 62, Adaflight.Adjustments.Roll_D => 74,
      Adaflight.Adjustments.RC_Rate_Yaw => 138, Adaflight.Adjustments.Pitch_Roll_F => 149,
      Adaflight.Adjustments.Feedforward_Transition => 161, Adaflight.Adjustments.Horizon_Strength => 174,
      Adaflight.Adjustments.PID_Audio => 190, Adaflight.Adjustments.Pitch_F => 199,
      Adaflight.Adjustments.Roll_F => 155, Adaflight.Adjustments.Yaw_F => 206,
      Adaflight.Adjustments.OSD_Profile => 211, Adaflight.Adjustments.LED_Profile => 222,
      Adaflight.Adjustments.LED_Dimmer => 233, Adaflight.Adjustments.Master_Multiplier => 243,
      Adaflight.Adjustments.Battery_Profile => 267);
   Adjustment_Label_Lengths : constant array (Adaflight.Adjustments.Function_Kind) of Adjustment_Label_Length :=
     (Adaflight.Adjustments.None => 0, Adaflight.Adjustments.RC_Rate => 7, Adaflight.Adjustments.RC_Expo => 7,
      Adaflight.Adjustments.Throttle_Expo => 13, Adaflight.Adjustments.Pitch_Roll_Rate => 9,
      Adaflight.Adjustments.Yaw_Rate => 8, Adaflight.Adjustments.Pitch_Roll_P => 12,
      Adaflight.Adjustments.Pitch_Roll_I => 12, Adaflight.Adjustments.Pitch_Roll_D => 12,
      Adaflight.Adjustments.Yaw_P => 5, Adaflight.Adjustments.Yaw_I => 5, Adaflight.Adjustments.Yaw_D => 5,
      Adaflight.Adjustments.Rate_Profile => 12, Adaflight.Adjustments.Pitch_Rate => 10,
      Adaflight.Adjustments.Roll_Rate => 9, Adaflight.Adjustments.Pitch_P => 7, Adaflight.Adjustments.Pitch_I => 7,
      Adaflight.Adjustments.Pitch_D => 7, Adaflight.Adjustments.Roll_P => 6, Adaflight.Adjustments.Roll_I => 6,
      Adaflight.Adjustments.Roll_D => 6, Adaflight.Adjustments.RC_Rate_Yaw => 11,
      Adaflight.Adjustments.Pitch_Roll_F => 12, Adaflight.Adjustments.Feedforward_Transition => 13,
      Adaflight.Adjustments.Horizon_Strength => 16, Adaflight.Adjustments.PID_Audio => 9,
      Adaflight.Adjustments.Pitch_F => 7, Adaflight.Adjustments.Roll_F => 6, Adaflight.Adjustments.Yaw_F => 5,
      Adaflight.Adjustments.OSD_Profile => 11, Adaflight.Adjustments.LED_Profile => 11,
      Adaflight.Adjustments.LED_Dimmer => 10, Adaflight.Adjustments.Master_Multiplier => 24,
      Adaflight.Adjustments.Battery_Profile => 15);

   function Adjustment_Label (K : Adaflight.Adjustments.Function_Kind) return String is
     (Adjustment_Label_Text (Natural (Adjustment_Label_Starts (K)) + 1
                             .. Natural (Adjustment_Label_Starts (K)) + Natural (Adjustment_Label_Lengths (K))));

   --  The adjustment fields of a rate profile and a PID profile written back
   --  to the stored ones where the pass changed them, so the stored values the
   --  pass did not touch keep their own.
   procedure Store_Rates
     (Stored : in out Adaflight.Config_Groups.Control_Rate_Config_Record; Was, Now : Adaflight.Rates.Profile)
   is
      use type Adaflight.Rates.Profile;
      Axes : constant array (0 .. 2) of Adaflight.Axes.Axis :=
        (Adaflight.Axes.Roll, Adaflight.Axes.Pitch, Adaflight.Axes.Yaw);
   begin
      if Was = Now then
         return;
      end if;
      for I in Axes'Range loop
         if Now.RC_Rates (Axes (I)) /= Was.RC_Rates (Axes (I)) then
            Stored.Rc_Rates (I) := Unsigned_8 (Now.RC_Rates (Axes (I)));
         end if;
         if Now.RC_Expo (Axes (I)) /= Was.RC_Expo (Axes (I)) then
            Stored.Rc_Expo (I) := Unsigned_8 (Now.RC_Expo (Axes (I)));
         end if;
         if Now.Super_Rates (Axes (I)) /= Was.Super_Rates (Axes (I)) then
            Stored.Rates (I) := Unsigned_8 (Now.Super_Rates (Axes (I)));
         end if;
      end loop;
      if Now.Throttle_Expo /= Was.Throttle_Expo then
         Stored.Thr_Expo8 := Unsigned_8 (Now.Throttle_Expo);
      end if;
   end Store_Rates;

   procedure Store_PID
     (Stored : in out Adaflight.Config_Groups.Pid_Profile_Record; Was, Now : Adaflight.PID_Profile.Profile)
   is
      Axes : constant array (0 .. 2) of Adaflight.Axes.Axis :=
        (Adaflight.Axes.Roll, Adaflight.Axes.Pitch, Adaflight.Axes.Yaw);
   begin
      for I in Axes'Range loop
         declare
            G : Adaflight.PID_Profile.Axis_Gains renames Now.Gains (Axes (I));
            W : Adaflight.PID_Profile.Axis_Gains renames Was.Gains (Axes (I));
         begin
            if G.P /= W.P then
               Stored.Pid (I).P := Unsigned_8 (G.P);
            end if;
            if G.I /= W.I then
               Stored.Pid (I).I := Unsigned_8 (G.I);
            end if;
            if G.D /= W.D then
               Stored.Pid (I).D := Unsigned_8 (G.D);
            end if;
            if G.F /= W.F then
               Stored.Pid (I).F := Unsigned_16 (G.F);
            end if;
         end;
         if Now.D_Max (Axes (I)) /= Was.D_Max (Axes (I)) then
            Stored.D_Max (I) := Unsigned_8 (Now.D_Max (Axes (I)));
         end if;
      end loop;
      if Now.Level.D /= Was.Level.D then
         Stored.Pid (3).D := Unsigned_8 (Now.Level.D);
      end if;
      if Now.Feedforward_Transition /= Was.Feedforward_Transition then
         Stored.Feedforward_Transition := Unsigned_8 (Now.Feedforward_Transition);
      end if;
      if Now.Simplified_Master_Multiplier /= Was.Simplified_Master_Multiplier then
         Stored.Simplified_Master_Multiplier := Unsigned_8 (Now.Simplified_Master_Multiplier);
      end if;
   end Store_PID;

   --  An adjustment pass over stored rate and PID profiles: selections taken
   --  from configuration, changed values and selections written back, profile
   --  users configured again as that pass asks, and confirmation beeps.
   procedure Adjust_Profiles (Aux : Adaflight.Modes.Aux_Values) with No_Inline is
      P_Idx    : constant Natural := Natural'Min (3, Natural (Config.System_Config.Pid_Profile_Index));
      Sel      : Adaflight.Adjustments.Selections renames Adj_State.Selected;
      Set      : constant Adaflight.Adjustments.Settings :=
        Adaflight.Config_Runtime.Adjustment_Settings_Of (Config.Rx_Config, Config.System_Config);
      Inp      : constant Adaflight.Adjustments.Inputs :=
        (Now_Ms => Adaflight.STM32.Time.Millis, Rx_Signal => Adaflight.STM32.Radio.Receiving, Aux => Aux);
      Rate_Was : Natural;
      Ranges   : constant Adaflight.Adjustments.Ranges := Adaflight.MSP_Views.Adjustment_Ranges (Config);
      Rates    : Adaflight.Adjustments.Rate_Profiles;
      Was_R    : Adaflight.Adjustments.Rate_Profiles;
      P        : Adaflight.PID_Profile.Profile :=
        Adaflight.Config_Runtime.PID_Profile_Of (Config.Pid_Profiles (P_Idx));
      Was_P    : constant Adaflight.PID_Profile.Profile := P;
      Result   : Adaflight.Adjustments.Outputs;
   begin
      Sel.Rate_Profile := Natural'Min (3, Natural (Config.System_Config.Active_Rate_Profile));
      Sel.Battery_Profile := Natural'Min (2, Natural (Config.System_Config.Active_Battery_Profile));
      Sel.OSD_Profile := Natural (Config.Osd_Config.Osd_Profile_Index);
      Sel.LED_Profile := Natural'Min (2, Natural (Config.Led_Strip_Config.Ledstrip_Profile));
      Sel.LED_Brightness := Natural (Config.Led_Strip_Config.Ledstrip_Brightness);
      Rate_Was := Sel.Rate_Profile;
      for I in Rates'Range loop
         Rates (I) := Adaflight.Config_Runtime.Rate_Profile_Of (Config.Control_Rate_Profiles (I));
      end loop;
      Was_R := Rates;
      Adaflight.Adjustments.Process (Adj_State, Set, Ranges, Rates, P, Inp, Result);
      Adaflight.STM32.Blackbox.Adjusted (Result);
      for I in Rates'Range loop
         Store_Rates (Config.Control_Rate_Profiles (I), Was_R (I), Rates (I));
      end loop;
      Store_PID (Config.Pid_Profiles (P_Idx), Was_P, P);
      Config.System_Config.Active_Rate_Profile := Unsigned_8 (Sel.Rate_Profile);
      Config.System_Config.Active_Battery_Profile := Unsigned_8 (Sel.Battery_Profile);
      Config.Led_Strip_Config.Ledstrip_Profile := Unsigned_8 (Sel.LED_Profile);
      Config.Led_Strip_Config.Ledstrip_Brightness := Unsigned_8 (Sel.LED_Brightness);
      if Result.PID_Reinit or else Result.RC_Reinit or else Sel.Rate_Profile /= Rate_Was then
         Reload_Loop_Settings
           ((RC_Commands  => Result.RC_Reinit or else Sel.Rate_Profile /= Rate_Was,
             Chirp_Series => Result.PID_Reinit, others => False));
      end if;
      if Result.Battery_Reinit then
         Change_Battery_Profile;
      end if;
      if Result.OSD_Profile_Change then
         Config.Osd_Config.Osd_Profile_Index := Unsigned_8 (Sel.OSD_Profile);
         Adaflight.STM32.OSD.Change_Profile (Config.Osd_Config.Osd_Profile_Index);
      end if;
      if Result.Beep_Requests > 0 then
         Confirmation_Beeps (Result.Beeps);
      end if;
   end Adjust_Profiles;

   --  One adjustment pass: range lists are rebuilt when stored ranges changed,
   --  and profiles are adjusted where a range is set.
   procedure Run_Adjustments (Aux : Adaflight.Modes.Aux_Values) is
      use type Adaflight.Config_Groups.Adjustment_Range_Record_List_30;
   begin
      if not Adj_Config_Checked then
         if not Adj_Config_Read or else Config.Adjustment_Ranges /= Adj_Config then
            Adj_Config := Config.Adjustment_Ranges;
            Adj_Config_Read := True;
            Adaflight.Adjustments.Reset_List (Adj_State);
         end if;
         Adj_Config_Checked := True;
      end if;
      if Adaflight.Adjustments.Nothing_Listed (Adj_State) then
         Adaflight.Adjustments.Expire_Shown (Adj_State, Adaflight.STM32.Time.Millis);
      else
         Adjust_Profiles (Aux);
      end if;
   end Run_Adjustments;

   --  What a HoTT text mode request asked of the menu: opened on the HoTT
   --  display, while disarmed alone; left with a save; a button's key; and
   --  opened again, while disarmed alone.
   procedure Run_HoTT_Menu (Asks : Adaflight.STM32.HoTT.Menu_Asks) is
      package H renames Adaflight.HoTT_Telemetry;
      Disarmed : constant Boolean := not Adaflight.STM32.Pilot.Armed;
   begin
      if Asks.Open and then Disarmed then
         Adaflight.STM32.Menu.Open_On_HoTT (Config);
      end if;
      if Asks.Leave then
         Adaflight.STM32.Menu.Leave_Saving (Config);
      end if;
      if Asks.Key_Set then
         Adaflight.STM32.Menu.Set_Key
           (case Asks.Key is
               when H.None  => Adaflight.STM32.Menu.No_Key,
               when H.Up    => Adaflight.STM32.Menu.Up,
               when H.Down  => Adaflight.STM32.Menu.Down,
               when H.Left  => Adaflight.STM32.Menu.Left,
               when H.Right => Adaflight.STM32.Menu.Right);
      end if;
      if Asks.Reopen and then Disarmed then
         Adaflight.STM32.Menu.Open_Again (Config);
      end if;
   end Run_HoTT_Menu;

   --  The display port command the receiver took: the menu opened on the
   --  CRSF display at the size the command set, or left; then the menu's
   --  state the display's transfer waits on.
   procedure Run_Display_Command is
      Request : Adaflight.CRSF_Display_Port.Menu_Request;
      Opened  : Boolean;
   begin
      Adaflight.STM32.Radio.Display_Command
        (Adaflight.STM32.Time.Millis, Adaflight.STM32.Pilot.Armed, Adaflight.STM32.Menu.Open,
         Adaflight.STM32.Menu.CRSF_Registered, Request);
      case Request is
         when Adaflight.CRSF_Display_Port.Open =>
            Adaflight.STM32.Menu.Resize_CRSF
              (Adaflight.STM32.Radio.Display_Columns, Adaflight.STM32.Radio.Display_Rows);
            Adaflight.STM32.Menu.Open_On_CRSF (Config, Opened);
            if Opened then
               Adaflight.STM32.Radio.Display_Opened (Adaflight.STM32.Time.Millis);
            end if;
         when Adaflight.CRSF_Display_Port.Leave =>
            Adaflight.STM32.Menu.Leave;
         when Adaflight.CRSF_Display_Port.None =>
            null;
      end case;
      Adaflight.STM32.Radio.Set_Menu_State (Adaflight.STM32.Menu.Open, Adaflight.STM32.Menu.On_CRSF);
   end Run_Display_Command;

   procedure Run_Receiver (Before : Unsigned_32) is
      use type Adaflight.RX_Task.Step;
      Step        : constant Adaflight.RX_Task.Step := Adaflight.RX_Task.Current_Step (RX_State);
      Ready       : Boolean := True;
      Anticipated : constant Scheduler.Time_Delta := Scheduler.Next_State_Time (Sched);
      Next        : Integer_32;
      Channels    : Adaflight.RC_Command.Channel_Values := (others => 1_500.0);
      Aux         : Adaflight.Modes.Aux_Values := (others => 1_500.0);
      Asked       : Adaflight.Arming.Outputs;
      Delta_Us    : constant Natural := Natural (Integer_32'Max (0, Scheduler.Task_Delta_Time (Sched, Scheduler.Rx)));
   begin
      if Adaflight.RX_Task.Ignore_Rate (RX_State) then
         Scheduler.Ignore_Task_Exec_Rate (Sched);
      end if;
      Sync_Reasons;
      case Step is
         when Adaflight.RX_Task.Check =>
            Receiver_Step
              (Before, Adaflight.STM32.Time.Millis,
               (if Adaflight.STM32.Radio.RSSI_ADC
                then Analog (RSSI_Input) else 0),
               Ready);
            if Adaflight.Build_Features.Menus then
               Run_Display_Command;
            end if;
            if Ready then
               Channels := Flight_Channels;
               Adaflight.STM32.Pilot.Update_Refresh_Rate
                 (Before, Adaflight.STM32.Radio.Receiving, Adaflight.STM32.Radio.Last_Frame_Us);
               Adaflight.STM32.Pilot.Receiver_Pass
                 (Adaflight.STM32.Radio.Failsafe_Monitoring, Adaflight.STM32.Control.PID_Sums, Channels, Before, Asked);
               Adaflight.STM32.Control.Set_Stabilisation (Asked.Stabilisation_On, Asked.Iterm_Reset);
            end if;
         when Adaflight.RX_Task.Modes =>
            Channels := Flight_Channels;
            Aux := Adaflight.STM32.Radio.Aux_Channels;
            if Plan_Built then
               Run_Plan_Modes (Channels, Aux, Before, Delta_Us, Asked);
            else
               Run_Modes_Pass (Sense, Channels, Aux, Before, Delta_Us, Asked);
            end if;
            Adaflight.STM32.Radio.Set_MSP_Override (Adaflight.STM32.Pilot.Box_Active (Adaflight.Modes.MSP_Override));
            Adaflight.STM32.Radio.Set_Boxes
              (Failsafe => Adaflight.STM32.Pilot.Box_Active (Adaflight.Modes.Failsafe),
               Three_D  => Adaflight.STM32.Pilot.Box_Active (Adaflight.Modes.Three_D));
            if Asked.Attitude_Fast then
               Adaflight.STM32.Status_LED.Set (1, True);
               Scheduler.Reschedule (Sched, Sched_Settings, Scheduler.Attitude, Attitude_Period_Fast_Us);
            else
               Adaflight.STM32.Status_LED.Set (1, False);
               Scheduler.Reschedule (Sched, Sched_Settings, Scheduler.Attitude, Attitude_Period_Slow_Us);
            end if;
            if Asked.Run_Adjustments then
               Run_Adjustments (Aux);
            end if;
            Adaflight.STM32.Control.Set_Acro_Trainer
              (Adaflight.STM32.Pilot.Box_Active (Adaflight.Modes.Acro_Trainer) and then Gyro_Report.Acc_Found);
            Adaflight.STM32.Control.Set_Anti_Gravity (Asked.Anti_Gravity);
         when Adaflight.RX_Task.Update =>
            Channels := Flight_Channels;
            Adaflight.STM32.Pilot.Update_Commands
              (Channels,
               (Box_3D => Adaflight.STM32.Pilot.Box_Active (Adaflight.Modes.Three_D),
                LVC_Enabled => Bat.LVC_Percentage < 100, LVC_Percentage => Bat.LVC_Percentage,
                Failsafe_Active => Adaflight.STM32.Radio.Failsafe_Active),
               Att_State);
            if Adaflight.STM32.Pilot.Armed then
               Adaflight.STM32.Pilot.Update_Status ((Sensed => False), Channels, Before, Asked);
            else
               Adaflight.STM32.Pilot.Update_Status (Sense_Readiness (Channels), Channels, Before, Asked);
            end if;
            Notch_Throttle := abs Adaflight.STM32.Pilot.Throttle_Percent (Channels);
            --  The first LED with the arming status: on while armed, and
            --  otherwise flashing while a reason holds arming off.
            if Adaflight.STM32.Pilot.Armed then
               Adaflight.STM32.Status_LED.Set (0, True);
            else
               declare
                  Call : Adaflight.Warning_LED.LED_Call;
               begin
                  if Adaflight.STM32.Pilot.Arming_Disabled then
                     Adaflight.Warning_LED.Flash (Warning);
                  else
                     Adaflight.Warning_LED.Disable (Warning);
                  end if;
                  Adaflight.Warning_LED.Update (Warning, Adaflight.STM32.Time.Micros, Call);
                  Adaflight.STM32.Status_LED.Warn (Call);
               end;
            end if;
      end case;
      Apply (Asked);
      --  The transmitter's switch conditions have the last word over a stick
      --  command that stepped its band or channel.
      if Step = Adaflight.RX_Task.Modes then
         Adaflight.STM32.VTX.Switches (Config, Aux, Adaflight.STM32.Pilot.Armed);
      end if;
      --  A composite device's joystick report from the receiver's channels,
      --  after the arming status and while disarmed.
      if Config.Usb_Dev_Config.Type_Value = Composite_Type
        and then Adaflight.RX_Task.Sends_Joystick_Report (Step, Adaflight.STM32.Pilot.Armed)
      then
         declare
            Data : Adaflight.USB_Joystick.Channel_Data;
         begin
            for I in Data'Range loop
               Data (I) := Adaflight.STM32.Radio.Channel (I);
            end loop;
            Adaflight.STM32.USB.Send_Report (Adaflight.Bytes.Byte_Array (Adaflight.USB_Joystick.Report_Of (Data)));
         end;
      end if;
      declare
         Left_Step : constant Adaflight.RX_Task.Step := Adaflight.RX_Task.Current_Step (RX_State);
      begin
         Adaflight.RX_Task.Finish
           (RX_State, Rx_Ready => Ready, Ignore_Exec_Time => Scheduler.Ignoring_Task_Exec_Time (Sched),
            Anticipated_Us => Adaflight.RX_Task.Execution_Us
              (Integer_32'Max (0, Integer_32'Min (Adaflight.RX_Task.Max_Execution_Us, Anticipated))),
            Elapsed_Us => Adaflight.STM32.Time.Micros - Before + 1, Next_State_Us => Next);
         Adaflight.Receiver_Debug.Record_State_Time (Adaflight.STM32.Debug_Values.State, RX_State, Left_Step);
      end;
      Scheduler.Set_Next_State_Time (Sched, Next);
   end Run_Receiver;

   --  The RC statistics task: the throttle's share and the full throttle
   --  time while armed after the throttle was raised.
   procedure Run_RC_Stats (Now_Us : Unsigned_32) is
   begin
      Adaflight.RC_Stats.Update
        (RC_Stats_State, Now_Us, Adaflight.STM32.Pilot.Armed,
         Adaflight.STM32.Pilot.Box_Active (Adaflight.Modes.Crash_Flip),
         Adaflight.STM32.Pilot.Throttle_Percent (Flight_Channels));
      Adaflight.Receiver_Debug.Record_RC_Stats (Adaflight.STM32.Debug_Values.State, RC_Stats_State);
   end Run_RC_Stats;

   --  Figures that several OSD readers use: selected profiles, motor count,
   --  pack and cell voltage in hundredths of a volt, charge drawn, altitude,
   --  acceleration in g and link source. Shown_Erpm_Factor converts electrical
   --  to shaft speed. Combined_ESC is one reading for all ESCs.
   function Selected_PID_Profile return Natural is (Natural'Min (3, Natural (Config.System_Config.Pid_Profile_Index)));
   function Selected_Battery_Profile return Natural is
     (Natural'Min (2, Natural (Config.System_Config.Active_Battery_Profile)));
   function Shown_Motors return Adaflight.OSD_Render.Motor_Count is
     (Natural'Max (1, Natural'Min (8, Adaflight.STM32.Control.Motor_Count)));
   function Shown_Voltage return Unsigned_16 is
     (Unsigned_16 (Natural'Min (Adaflight.OSD_Render.Voltage_Bound, Bat.Voltage.Display_Filtered)));
   function Shown_Cell_Voltage return Unsigned_16 is
     (if Bat.Cells > 0 then Shown_Voltage / Unsigned_16 (Bat.Cells) else 0);
   function Shown_Charge return Integer_32 is
     (Integer_32'Max (0, Integer_32'Min (Adaflight.OSD_Render.MAh_Bound, Adaflight.Battery.mAh_Drawn (Bat))));
   function Shown_Altitude return Integer_32 is
     (Integer_32'Max (-40_000_000, Integer_32'Min (40_000_000, Estimated_Altitude_Cm)));
   function Shown_G_Force return Float is (Adaflight.STM32.Limits.Within (Acc_State.Magnitude, 0.0, 100.0));
   function Shown_Link_Source return Adaflight.OSD_Render.Link_Quality_Source is
     (Adaflight.OSD_Render.Link_Quality_Source'Val
        (Adaflight.Receiver.Link_Quality_Source'Pos (Adaflight.STM32.Radio.Link_Source)));
   function DShot_Telemetry_Configured return Boolean is (Config.Motor_Config.Dev.Use_Dshot_Telemetry /= 0);
   function Shown_Erpm_Factor return Float is
     (if Adaflight.STM32.ESC_Sensor.Feature_On or else DShot_Telemetry_Configured
      then Float'Min (1.0, Adaflight.STM32.ESC_Sensor.Erpm_Factor) else 0.0);
   function Combined_ESC return Adaflight.ESC_Sensor.Reading is
      R : Adaflight.ESC_Sensor.Reading;
   begin
      if Adaflight.STM32.ESC_Sensor.Feature_On then
         Adaflight.STM32.ESC_Sensor.Combined (Adaflight.STM32.Control.Motor_Count, R);
      end if;
      return R;
   end Combined_ESC;

   --  Each motor's temperature from its DShot telemetry.
   function DShot_Temperatures return Adaflight.OSD_Elements.Motor_Telemetry_Array is
      T : Adaflight.OSD_Elements.Motor_Telemetry_Array;
   begin
      for K in T'Range loop
         declare
            M : constant Adaflight.DShot.Motor_Telemetry := Adaflight.STM32.DShot_Output.Motor (K);
         begin
            T (K) := (Has_Temperature => (M.Received and 2) /= 0,
                      Temperature     => M.Values (Adaflight.DShot.Temperature));
         end;
      end loop;
      return T;
   end DShot_Temperatures;

   procedure Read_OSD_Group (G : Adaflight.OSD_Render.Flight_Group; D : in out Adaflight.OSD_Render.Inputs) is
      package Render renames Adaflight.OSD_Render;

      function Name_Of (B : Adaflight.Config_Groups.Bytes) return Render.Name is
         N : Render.Name;
      begin
         for I in B'Range loop
            exit when B (I) = 0 or else N.Length = Render.Max_Name;
            N.Length := N.Length + 1;
            N.Data (N.Length) := Character'Val (B (I));
         end loop;
         return N;
      end Name_Of;

      procedure Read_GPS (P : out Render.GPS_Inputs)
        with No_Inline;
      procedure Read_GPS (P : out Render.GPS_Inputs) is
         S : constant Adaflight.STM32.GPS.Readings := Adaflight.STM32.GPS.Current;
      begin
         P := (Altitude_Asl_Cm   =>
                 Float (Integer_32'Max (-Render.Altitude_Bound, Integer_32'Min (Render.Altitude_Bound, S.Altitude_Cm))),
               Present           => Adaflight.STM32.GPS.Enabled,
               Fix               => S.Fix,
               Fix_Home          => S.Fix_Home,
               Fix_Ever          => S.Fix_Ever,
               Latitude          => Integer_32'Max (Integer_32'First + 1, S.Latitude),
               Longitude         => Integer_32'Max (Integer_32'First + 1, S.Longitude),
               Satellites        => S.Satellites,
               PDOP              => S.PDOP,
               Speed_3D          => S.Speed_3D,
               Ground_Speed      => S.Ground_Speed,
               Home_Distance_M   => S.Distance_To_Home_M,
               Home_Direction    => Render.Yaw_Decidegrees (Integer (S.Direction_To_Home) mod 3_600),
               Flown_Cm          => S.Distance_Flown_Cm,
               Use_3D_Speed      => S.Use_3D_Speed,
               Healthy           => S.Healthy,
               Rescue_Configured => Rescue_Configured);
      end Read_GPS;

      procedure Read_Laps (P : out Render.Laps_Inputs)
        with No_Inline;
      procedure Read_Laps (P : out Render.Laps_Inputs) is
      begin
         P := (Clock_Ms       => Lap_Clock_Ms (Adaflight.STM32.GPS.Current),
               Running        => Lap.Timer_Running,
               Last_Ms        => Lap.Time_Of_Last_Lap,
               Previous_Ms    => Lap.Previous (0),
               Best3_Ms       => Lap.Best_Three,
               Direction_Cdeg => Lap.Direction_To_Gate mod 36_000,
               Distance_Cm    => Unsigned_32'Min (100_000_000, Lap.Distance_To_Gate_Cm));
      end Read_Laps;

      --  Waypoints and trail are not read here. Set_Plan and Step_Trail fill
      --  them.
      procedure Read_Plan (P : in out Render.Plan_Inputs)
        with No_Inline;
      procedure Read_Plan (P : in out Render.Plan_Inputs) is
         S      : constant Adaflight.STM32.GPS.Readings := Adaflight.STM32.GPS.Current;
         Status : constant CLI.Navigation_Status := Plan_Status;
      begin
         P.Nav.Fix_Home := S.Fix_Home;
         P.Nav.Fix := S.Fix;
         P.Nav.Home := (Latitude => S.Home.Lat, Longitude => S.Home.Lon);
         P.Nav.Craft := (Latitude => S.Latitude, Longitude => S.Longitude);
         P.Nav.Cos_Lat := S.Cos_Lat;
         P.Nav.Yaw_Deci := Integer_16 (Att_State.Euler.Yaw);
         P.Nav.Nav_Active := Status.Active;
         P.Nav.Nav_Index := Status.Current_Index;
         P.Distance_M := Float'Max (-1.0, Float'Min (1.0e9, Status.Distance_M));
         P.Bearing_Deci := Status.Bearing_Deci;
         P.ETA_S := Status.ETA_S;
      end Read_Plan;

      procedure Read_Motors (P : out Render.Motors_Inputs)
        with No_Inline;
      procedure Read_Motors (P : out Render.Motors_Inputs) is
         Low : constant Float := Adaflight.STM32.Control.Output_Low;

         function DShot_Speeds return Render.Motor_RPMs is
            Speeds : Render.Motor_RPMs;
         begin
            for K in Speeds'Range loop
               Speeds (K) := Float'Min (Render.RPM_Bound, Adaflight.STM32.DShot_Output.Rpm (K));
            end loop;
            return Speeds;
         end DShot_Speeds;

         function ESC_Speeds return Render.Motor_ERPMs is
            Speeds : Render.Motor_ERPMs := (others => 0);
         begin
            if Adaflight.STM32.ESC_Sensor.Feature_On then
               for K in Speeds'Range loop
                  Speeds (K) := Natural (Integer_16'Max (0, Adaflight.STM32.ESC_Sensor.Motor_Reading (K).Rpm));
               end loop;
            end if;
            return Speeds;
         end ESC_Speeds;

         function Outputs return Render.Motor_Outputs is
            Mixed : constant Adaflight.Mixer.Motor_Outputs := Adaflight.STM32.Control.Motors;
            Shown : Render.Motor_Outputs := (others => 0.0);
         begin
            for K in 0 .. Shown_Motors - 1 loop
               Shown (K) := Float'Min (Render.Output_Bound, Mixed (K));
            end loop;
            return Shown;
         end Outputs;
      begin
         P := (ESC_Sensor_Feature => Adaflight.STM32.ESC_Sensor.Feature_On,
               ESC_Temperature    => Combined_ESC.Temperature,
               Count              => Shown_Motors,
               DShot              => DShot_Temperatures,
               DShot_Telemetry    => Adaflight.STM32.Motors.Telemetry_On,
               DShot_RPM          => DShot_Speeds,
               ESC_RPM            => ESC_Speeds,
               ERPM_To_Hz         => Shown_Erpm_Factor,
               Running            => Adaflight.STM32.Control.Motors_Running,
               Output             => Outputs,
               Output_Low         => Low,
               Output_High        => (if Adaflight.STM32.Control.Output_High > Low + 1.0
                                      then Adaflight.STM32.Control.Output_High else Low + 2.0));
      end Read_Motors;

      procedure Read_Profiles (P : out Render.Profiles_Inputs)
        with No_Inline;
      procedure Read_Profiles (P : out Render.Profiles_Inputs) is
         Profile : Adaflight.Config_Groups.Pid_Profile_Record renames Config.Pid_Profiles (Selected_PID_Profile);

         function Gains return Render.PID_Axes is
            Axes : Render.PID_Axes;
         begin
            for A in Axes'Range loop
               Axes (A) := (P => Profile.Pid (A).P, I => Profile.Pid (A).I, D => Profile.Pid (A).D,
                            D_Max => Profile.D_Max (A), F => Profile.Pid (A).F);
            end loop;
            return Axes;
         end Gains;
      begin
         P := (PID_Index     => Config.System_Config.Pid_Profile_Index,
               Rate_Index    => Config.System_Config.Active_Rate_Profile,
               PIDs          => Gains,
               Rate_Name     => Name_Of
                 (Config.Control_Rate_Profiles
                    (Natural'Min (3, Natural (Config.System_Config.Active_Rate_Profile))).Profile_Name),
               PID_Name      => Name_Of (Profile.Profile_Name),
               Battery_Index => Unsigned_8 (Selected_Battery_Profile),
               Battery_Name  => Name_Of (Config.Battery_Profiles (Selected_Battery_Profile).Profile_Name));
      end Read_Profiles;

      procedure Read_VTX (P : out Render.VTX_Inputs)
        with No_Inline;
      procedure Read_VTX (P : out Render.VTX_Inputs) is
         Stored : Adaflight.Config_Groups.Vtx_Settings_Config_Record renames Config.Vtx_Settings_Config;
         Present, Status_OK, Power_OK : Boolean;
         Status, Power                : Unsigned_8;
      begin
         Adaflight.STM32.VTX.OSD_Readings (Present, Status_OK, Status, Power_OK, Power);
         P := (Table               => Adaflight.STM32.VTX.Table,
               Band                => Stored.Band,
               Channel             => Stored.Channel,
               Frequency           => Stored.Freq,
               Power               => Stored.Power,
               Low_Power_Disarm    => Stored.Low_Power_Disarm,
               Present             => Present,
               Status_OK           => Status_OK,
               Status              => Status,
               Power_OK            => Power_OK,
               Power_Index         => Power,
               Control_Disable_Box => Adaflight.STM32.Pilot.Box_Active (Adaflight.Modes.VTX_Control_Disable));
      end Read_VTX;

      function Flags return Render.Mode_Flags is
         M : constant Adaflight.Arming.Mode_Set := Adaflight.STM32.Pilot.Flight_Modes;
      begin
         return (Failsafe    => M (Adaflight.Arming.Failsafe_Mode),
                 GPS_Rescue  => M (Adaflight.Arming.GPS_Rescue_Mode),
                 Headfree    => M (Adaflight.Arming.Headfree_Mode),
                 Passthru    => M (Adaflight.Arming.Passthru_Mode),
                 Pos_Hold    => M (Adaflight.Arming.Pos_Hold_Mode),
                 Alt_Hold    => M (Adaflight.Arming.Alt_Hold_Mode),
                 Chirp       => M (Adaflight.Arming.Chirp_Mode),
                 Angle       => M (Adaflight.Arming.Angle_Mode),
                 Horizon     => M (Adaflight.Arming.Horizon_Mode),
                 Rescue_Plan => Plan_Built and then Adaflight.Flight_Plan_Nav.Is_Rescue_Plan_Active (Plan_Nav));
      end Flags;

      procedure Read_Adjustment (P : out Render.Adjustment_Inputs)
        with No_Inline;
      procedure Read_Adjustment (P : out Render.Adjustment_Inputs) is
      begin
         P := (Present => False, Label => (Data => (others => ' '), Length => 0), Value => 0);
         if Adaflight.Adjustments."/=" (Adj_State.Shown.Kind, Adaflight.Adjustments.None) then
            declare
               Label : constant String := Adjustment_Label (Adj_State.Shown.Kind);
               Shown : constant Natural := Natural'Min (Label'Length, Render.Max_Name);
            begin
               P.Present := True;
               P.Label.Length := Shown;
               P.Label.Data (1 .. Shown) := Label (Label'First .. Label'First + Shown - 1);
               P.Value := Integer_32 (Adj_State.Shown.Value);
            end;
         end if;
      end Read_Adjustment;
   begin
      case G is
         when Render.Attitude =>
            D.Attitude :=
              (Roll  => Integer_16 (Att_State.Euler.Roll),
               Pitch => Integer_16 (Att_State.Euler.Pitch),
               Yaw   => Render.Yaw_Decidegrees (Integer'Max (0, Integer'Min (3_599, Integer (Att_State.Euler.Yaw)))));
         when Render.Sensors =>
            D.Sensors :=
              (Altitude_Cm      => Shown_Altitude,
               Baro_Present     => Adaflight.STM32.Baro.Detected,
               Core_Temperature => Internal.Core_Temperature,
               G_Force          => Shown_G_Force,
               Vario_Cm_S       => Estimated_Vario,
               Throttle_Percent => Integer_8 (Adaflight.STM32.Pilot.Throttle_Percent (Flight_Channels)),
               Rangefinder_Cm   => Adaflight.STM32.Rangefinder.Altitude_Cm,
               Pitot_Present    => Adaflight.STM32.Pitot.Detected,
               Airspeed_Cm_S    =>
                 Adaflight.STM32.Limits.Within (Adaflight.STM32.Pitot.Airspeed_Cm_S, -200_000.0, 200_000.0));
         when Render.Power =>
            D.Power :=
              (Cell_Voltage     => Shown_Cell_Voltage,
               Battery          => Bat.Overall,
               Amperage         => Integer_32'Max (-Render.Amperage_Bound,
                                                   Integer_32'Min (Render.Amperage_Bound,
                                                                   Integer_32 (Bat.Current.Amperage))),
               MAh_Drawn        => Shown_Charge,
               Wh_Drawn         => Adaflight.STM32.Limits.Within (Bat.Watt_Hours, 0.0, Render.Wh_Bound),
               Profile_Capacity => Config.Battery_Profiles (Selected_Battery_Profile).Battery_Capacity,
               Battery_Percent  => Unsigned_8 (Adaflight.Battery.Percentage_Remaining (Bat, Bat_Settings)),
               Pack_Voltage     => Shown_Voltage);
         when Render.Signal =>
            D.Signal :=
              (RSSI_Percent         => Unsigned_8'Min (100, Adaflight.STM32.Radio.RSSI_Percent),
               RSSI_Dbm             => Adaflight.STM32.Radio.RSSI_Dbm,
               Antenna              => Adaflight.STM32.Radio.Active_Antenna,
               RSNR                 => Adaflight.STM32.Radio.RSNR,
               Link_Source          => Shown_Link_Source,
               Link_Quality         => Unsigned_16'Min (1_023, Adaflight.STM32.Radio.Link_Quality),
               RF_Mode              => Unsigned_8 (Natural'Min (255, Adaflight.STM32.Radio.RF_Mode)),
               Link_Quality_Percent => Unsigned_16'Min (300, Adaflight.STM32.Radio.Link_Quality_Percent),
               Uplink_Mw            => Adaflight.STM32.Radio.Uplink_Power_mW);
         when Render.GPS =>
            Read_GPS (D.GPS);
         when Render.Laps =>
            Read_Laps (D.Laps);
         when Render.Plan =>
            if Plan_Built then
               Read_Plan (D.Plan);
            end if;
         when Render.Modes =>
            D.Modes :=
              (Anti_Gravity     => Adaflight.STM32.Control.Anti_Gravity_Active,
               Ready_Box        => Adaflight.STM32.Pilot.Box_Active (Adaflight.Modes.Ready),
               Pos_Hold_Ready   => Pos_Hold_Ready,
               Crash_Flip       => Adaflight.STM32.Pilot.Crash_Flip_Active,
               Upright          => Upright,
               Small_Angle      => Config.Imu_Config.Small_Angle,
               Flags            => Flags,
               Acro_Trainer_Box => Adaflight.STM32.Pilot.Box_Active (Adaflight.Modes.Acro_Trainer),
               Airmode          => Adaflight.STM32.Pilot.Airmode_Enabled);
         when Render.Chirp =>
            D.Chirp :=
              (Total           => Unsigned_8 (Natural'Min (255, Adaflight.STM32.Control.Chirp_Repeat_Total)),
               Current         => Unsigned_8 (Natural'Min (255, Adaflight.STM32.Control.Chirp_Repeat_Current)),
               Finished        => Adaflight.STM32.Control.Chirp_Finished,
               Series_Finished => Adaflight.STM32.Control.Chirp_Series_Finished,
               Axis            => Natural'Min (2, Adaflight.STM32.Control.Chirp_Axis));
         when Render.Motors =>
            Read_Motors (D.Motors);
         when Render.Profiles =>
            Read_Profiles (D.Profiles);
         when Render.Pilot =>
            D.Pilot :=
              (Label         => Name_Of (Config.Pilot_Config.Pilot_Name),
               Total_Flights => Config.Stats_Config.Stats_Total_Flights);
         when Render.Messages =>
            for M in D.Messages'Range loop
               D.Messages (M) := Name_Of (Config.Pilot_Config.Message (M));
            end loop;
         when Render.Custom =>
            D.Custom := (Present => True, Text => Adaflight.STM32.OSD_Custom_Text.Text);
         when Render.Adjustment =>
            Read_Adjustment (D.Adjustment);
         when Render.Time =>
            Adaflight.STM32.RTC.Date_Now (D.Time.Has_Time, D.Time.Date);
            D.Time.Zone := (Zone => Adaflight.STM32.RTC.Zone);
         when Render.VTX =>
            Read_VTX (D.VTX);
         when Render.Log =>
            D.Log := (Box     => Adaflight.STM32.Pilot.Box_Active (Adaflight.Modes.Blackbox),
                      Working => False,
                      Full    => False,
                      Number  => -1);
            if D.Log.Box then
               Adaflight.STM32.Blackbox.Device_State (D.Log.Working, D.Log.Full, D.Log.Number);
            end if;
         when Render.Earth_Up =>
            for C in Adaflight.Vectors.Coordinate loop
               D.Earth_Up (Adaflight.Vectors.Coordinate'Pos (C)) :=
                 Adaflight.STM32.Limits.Within (Att_State.Rotation (Adaflight.Vectors.Z, C), -1.0, 1.0);
            end loop;
         when Render.Channels =>
            for I in D.Channels'Range loop
               D.Channels (I) :=
                 Adaflight.STM32.Limits.Within (Adaflight.STM32.Radio.Channel (I), Render.RC_Low, Render.RC_High);
            end loop;
         when Render.Debug =>
            D.Debug := Render.Debug_Values (Adaflight.STM32.Debug_Values.State.Data);
      end case;
   end Read_OSD_Group;

   procedure Read_OSD_Record
     (R : Adaflight.OSD_Task.Flight_Record; Now_Us : Unsigned_32; C : in out Adaflight.OSD_Task.Context)
   is
      procedure Read_Page_Inputs (P : out Adaflight.OSD_Page.Inputs)
        with No_Inline;
      procedure Read_Page_Inputs (P : out Adaflight.OSD_Page.Inputs) is
         Channels : constant Adaflight.RC_Command.Channel_Values := Flight_Channels;
         Disabled : constant Adaflight.Arming.Disable_Set := Adaflight.STM32.Pilot.Disabled;
         Aux      : constant Natural :=
           Natural (Config.Osd_Config.Aux_Channel) + Adaflight.Receiver.Flight_Channel_Count - 1;
      begin
         P := (Now_Us                   => Now_Us,
               Armed                    => Adaflight.STM32.Pilot.Armed,
               Was_Ever_Armed           => Adaflight.STM32.Pilot.Was_Ever_Armed,
               Has_Link_Quality_Source  =>
                 Adaflight.OSD_Render."/=" (Shown_Link_Source, Adaflight.OSD_Render.None),
               Failsafe_Active          => Adaflight.STM32.Radio.Failsafe_Active,
               Runaway_Or_Crash_Disable =>
                 Disabled (Adaflight.Arming.Runaway_Disarm) or else Disabled (Adaflight.Arming.Crash_Disarm),
               Display_Grabbed          => Adaflight.STM32.OSD.Grabbed,
               OSD_Switch               => Adaflight.STM32.Pilot.Box_Active (Adaflight.Modes.OSD),
               Launch_Control_Active    => Adaflight.STM32.Pilot.Launch_Control_Active,
               Aux_Rc                   =>
                 (if Aux <= Adaflight.Receiver.Channel'Last
                  then Adaflight.STM32.Limits.Within (Adaflight.STM32.Radio.Channel (Aux), 0.0, 5_000.0)
                  else 1_000.0),
               Throttle_High            => Channels (Adaflight.RC_Command.Throttle_Channel) > 1_750.0,
               Pitch_High               => Channels (1) > 1_750.0,
               Crash_Flip_Box           => Adaflight.STM32.Pilot.Box_Active (Adaflight.Modes.Crash_Flip),
               Crash_Flip_Active        => Adaflight.STM32.Pilot.Crash_Flip_Active,
               Acc_Present              => Gyro_Report.Acc_Found,
               Acc_Magnitude            => Shown_G_Force);
      end Read_Page_Inputs;

      procedure Read_Readings (P : out Adaflight.OSD_Stats.Readings)
        with No_Inline;
      procedure Read_Readings (P : out Adaflight.OSD_Stats.Readings) is
         S     : constant Adaflight.STM32.GPS.Readings := Adaflight.STM32.GPS.Current;
         Total : constant Adaflight.ESC_Sensor.Reading := Combined_ESC;

         function Highest_Temperatures return Adaflight.OSD_Stats.Temperatures is
            T : Adaflight.OSD_Stats.Temperatures;
         begin
            for K in T'Range loop
               T (K) := Adaflight.STM32.DShot_Output.Motor (K).Max_Temperature;
            end loop;
            return T;
         end Highest_Temperatures;
      begin
         P := (Speed_3D             => S.Speed_3D,
               Ground_Speed         => S.Ground_Speed,
               Use_3D_Speed         => S.Use_3D_Speed,
               Pack_Voltage         => Shown_Voltage,
               Cell_Voltage         => Shown_Cell_Voltage,
               Show_Cell_Value      => Config.Osd_Config.Stat_Show_Cell_Value /= 0,
               Amperage             => Integer_32'Max (-100_000, Integer_32'Min
                                                         (100_000, Integer_32 (Bat.Current.Amperage))),
               RSSI_Percent         => Unsigned_8'Min (100, Adaflight.STM32.Radio.RSSI_Percent),
               Altitude_Cm          => Shown_Altitude,
               Acceleration         => Shown_G_Force,
               Link_Quality_Percent => Unsigned_16'Min (300, Adaflight.STM32.Radio.Link_Quality_Percent),
               RSSI_Dbm             => Adaflight.STM32.Radio.RSSI_Dbm,
               RSNR                 => Adaflight.STM32.Radio.RSNR,
               GPS_Fix              => S.Fix,
               GPS_Fix_Home         => S.Fix_Home,
               Distance_To_Home     => S.Distance_To_Home_M,
               ESC_Sensor_Feature   => Adaflight.STM32.ESC_Sensor.Feature_On,
               ESC_Temperature      => Total.Temperature,
               ESC_Erpm             => Natural (Integer_16'Max (0, Total.Rpm)),
               Erpm_To_Hz           => Shown_Erpm_Factor,
               DShot_Telemetry      => Adaflight.STM32.Motors.Telemetry_On,
               Motors               => Shown_Motors,
               DShot_Max_Temp       => Highest_Temperatures,
               DShot_RPM_Average    => Float'Min (1.0e7, Adaflight.STM32.DShot_Output.Rpm_Average));
      end Read_Readings;

      --  The task gives the page its clocks and its date.
      procedure Read_Page (P : out Adaflight.OSD_Stats.Page)
        with No_Inline;
      procedure Read_Page (P : out Adaflight.OSD_Stats.Page) is
         package Stats renames Adaflight.OSD_Stats;
         package Formats renames Adaflight.OSD_Format;
         O             : Adaflight.Config_Groups.Osd_Config_Record renames Config.Osd_Config;
         Device        : constant Natural :=
           (if Config.Blackbox_Config.Device <= 3 then Natural (Config.Blackbox_Config.Device) else 0);
         Card          : constant Adaflight.MSP_Hardware_Out.SD_Card_Values :=
           (if Device = Stats.Device_SDCard then Adaflight.STM32.SD.Summary else (others => <>));
         Chip          : constant Adaflight.MSP_Hardware_Out.Flash_Values :=
           (if Device = Stats.Device_Flash then Adaflight.STM32.Flash_Chip.Summary else (others => <>));
         Working, Full : Boolean;
         Number        : Integer_32;
      begin
         Adaflight.STM32.Blackbox.Device_State (Working, Full, Number);
         P := (Units                 =>
                 (if O.Units <= Formats.Unit_System'Pos (Formats.Unit_System'Last)
                  then Formats.Unit_System'Val (O.Units) else Formats.Metric),
               Timer_1               => O.Timers (0),
               Timer_2               => O.Timers (1),
               Show_Cell_Value       => O.Stat_Show_Cell_Value /= 0,
               GPS_Feature           => Adaflight.STM32.GPS.Enabled,
               Current_Meter         => Config.Battery_Config.Current_Meter_Source /= 0,
               Pack_Voltage          => Shown_Voltage,
               Cell_Voltage          => Shown_Cell_Voltage,
               Flight_Distance_Cm    => Adaflight.STM32.GPS.Current.Distance_Flown_Cm,
               MAh_Drawn             => Shown_Charge,
               Wh_Drawn              => Adaflight.STM32.Limits.Within (Bat.Watt_Hours, 0.0, Stats.Watt_Hours'Last),
               Blackbox_Device       => Device,
               Blackbox_Working      => Working,
               SD_Blocks             => Card.Block_Count,
               SD_Free_Bytes         => Card.Free_Bytes,
               Flash_Sectors         => Unsigned_32 (Chip.End_Sector) - Unsigned_32 (Chip.Start_Sector) + 1,
               Flash_Sector_Size     => Adaflight.STM32.Flash_Chip.Geometry.Sector_Size,
               Flash_Offset          => Chip.Offset,
               Log_Number            => Number,
               Acc_Present           => Gyro_Report.Acc_Found,
               Dyn_Notch_Active      => Gyro_State.Dyn.Active,
               Max_FFT               => Integer_32 (Gyro_State.Dyn.Max_Center),
               Total_Flights         => Config.Stats_Config.Stats_Total_Flights,
               Total_Time_S          => Config.Stats_Config.Stats_Total_Time_S,
               Total_Dist_M          => Config.Stats_Config.Stats_Total_Dist_M,
               Best_3_Consec_Ms      => Lap.Best_Three,
               Best_Lap_Ms           => Lap.Best_Lap_Time,
               Full_Throttle_Time_Us => RC_Stats_State.Full_Throttle_Us,
               Full_Throttle_Count   => RC_Stats_State.Full_Throttles,
               Average_Throttle      => Adaflight.RC_Stats.Average_Throttle (RC_Stats_State),
               Clocks | RTC_Variant | Has_Time | Date | Zone => <>);
         --  A device that reports no storage is not working.
         P.Blackbox_Working := Stats.Storage_Total (P) > 0;
      end Read_Page;

      procedure Read_Alarm_Inputs (P : out Adaflight.OSD_Elements.Alarm_Inputs)
        with No_Inline;
      procedure Read_Alarm_Inputs (P : out Adaflight.OSD_Elements.Alarm_Inputs) is
         S : constant Adaflight.STM32.GPS.Readings := Adaflight.STM32.GPS.Current;
      begin
         P := (Altitude_Cm        => Shown_Altitude,
               RSSI_Percent       => Unsigned_8'Min (100, Adaflight.STM32.Radio.RSSI_Percent),
               RSSI_Dbm           => Adaflight.STM32.Radio.RSSI_Dbm,
               Link_Quality       => Unsigned_16'Min (300, Adaflight.STM32.Radio.Link_Quality_Percent),
               Battery            => Bat.Overall,
               GPS_Present        => Adaflight.STM32.GPS.Enabled,
               GPS_Fix            => S.Fix,
               GPS_Fix_Home       => S.Fix_Home,
               Satellites         => S.Satellites,
               Rescue_Configured  => Rescue_Configured,
               Clocks             => <>,
               Profile_Capacity   => Config.Battery_Profiles (Selected_Battery_Profile).Battery_Capacity,
               MAh_Drawn          => Shown_Charge,
               Home_Distance_M    => S.Distance_To_Home_M,
               ESC_Sensor_Feature => Adaflight.STM32.ESC_Sensor.Feature_On,
               ESC_Temperature    => Combined_ESC.Temperature,
               Motors             => Shown_Motors,
               DShot              => DShot_Temperatures);
      end Read_Alarm_Inputs;
   begin
      case R is
         when Adaflight.OSD_Task.Page_Inputs =>
            Read_Page_Inputs (C.Page_Inputs);
         when Adaflight.OSD_Task.Readings =>
            Read_Readings (C.Readings);
         when Adaflight.OSD_Task.Page =>
            Read_Page (C.Page);
         when Adaflight.OSD_Task.Alarm_Inputs =>
            Read_Alarm_Inputs (C.Alarm_Inputs);
         when Adaflight.OSD_Task.Element_Inputs =>
            C.Element_Inputs :=
              (Acc_Present        => Gyro_Report.Acc_Found,
               GPS_Present        => Adaflight.STM32.GPS.Enabled,
               ESC_Sensor_Feature => Adaflight.STM32.ESC_Sensor.Feature_On,
               DShot_Telemetry    => Adaflight.STM32.Motors.Telemetry_On);
         when Adaflight.OSD_Task.Spec_Inputs =>
            C.Spec_Inputs :=
              (Bidir_DShot  => Adaflight.STM32.Motors.Telemetry_On,
               Pack_Voltage => Shown_Voltage,
               Cell_Voltage => Shown_Cell_Voltage,
               Battery      => Bat.Overall);
         when Adaflight.OSD_Task.Date =>
            Adaflight.STM32.RTC.Date_Now (C.Has_Time, C.Date);
            C.Zone := (Zone => Adaflight.STM32.RTC.Zone);
         when Adaflight.OSD_Task.Pilot =>
            Read_OSD_Group (Adaflight.OSD_Render.Pilot, C.Draw.Inputs);
      end case;
   end Read_OSD_Record;

   procedure Read_OSD_Warnings (W : out Adaflight.OSD_Warnings.Inputs) is
      Modes : constant Adaflight.Arming.Mode_Set := Adaflight.STM32.Pilot.Flight_Modes;

      function ESC_Readings return Adaflight.OSD_Warnings.ESC_Array is
         Shown : Adaflight.OSD_Warnings.ESC_Array;
      begin
         if Adaflight.STM32.ESC_Sensor.Feature_On then
            for K in Shown'Range loop
               declare
                  E : constant Adaflight.ESC_Sensor.Reading := Adaflight.STM32.ESC_Sensor.Motor_Reading (K);
               begin
                  Shown (K) := (Present => K < Shown_Motors, RPM => E.Rpm, Current => E.Current,
                                Temperature => E.Temperature);
               end;
            end loop;
         end if;
         return Shown;
      end ESC_Readings;

      function DShot_Readings return Adaflight.OSD_Warnings.ESC_Array is
         Shown : Adaflight.OSD_Warnings.ESC_Array;
      begin
         for K in Shown'Range loop
            declare
               M        : constant Adaflight.DShot.Motor_Telemetry := Adaflight.STM32.DShot_Output.Motor (K);
               Extended : constant Boolean := (M.Received and 16#FE#) /= 0;
            begin
               Shown (K) :=
                 (Present     => (M.Received and 1) /= 0,
                  RPM         => Integer_16 (Unsigned_16'Min (32_767, M.Values (Adaflight.DShot.Erpm))),
                  Current     => (if Extended and then (M.Received and 8) /= 0
                                  then Integer_32 (M.Values (Adaflight.DShot.Current)) else 0),
                  Temperature => (if Extended and then (M.Received and 2) /= 0
                                  then Unsigned_8 (Unsigned_16'Min (255, M.Values (Adaflight.DShot.Temperature)))
                                  else 0));
            end;
         end loop;
         return Shown;
      end DShot_Readings;

      function Active_Motors return Adaflight.OSD_Warnings.Motor_Flags is
         Outputs : constant Adaflight.Mixer.Motor_Outputs := Adaflight.STM32.Control.Motors;
         Active  : Adaflight.OSD_Warnings.Motor_Flags := (others => False);
      begin
         for K in 0 .. Shown_Motors - 1 loop
            Active (K) := Outputs (K) > Adaflight.STM32.Control.Disarm_Output;
         end loop;
         return Active;
      end Active_Motors;
   begin
      W := (Now_Us                  => Adaflight.STM32.Time.Micros,
            Battery                 => Bat.Overall,
            Armed                   => Adaflight.STM32.Pilot.Armed,
            Was_Ever_Armed          => Adaflight.STM32.Pilot.Was_Ever_Armed,
            GPS_Rescue_Mode         => Modes (Adaflight.Arming.GPS_Rescue_Mode),
            GPS_Rescue_OK           => Rescue_State.Is_OK,
            Arm_Box                 => Adaflight.STM32.Pilot.Box_Active (Adaflight.Modes.Arm),
            Disable_Flags           => Adaflight.STM32.Pilot.Disabled,
            Trying_To_Arm           => Adaflight.STM32.Pilot.Trying_To_Arm,
            Last_Beacon_Time_Us     => Beep.Last_Beacon_Us,
            Failsafe_Active         => Adaflight.STM32.Radio.Failsafe_Active,
            ESC_Sensor_Feature      => Adaflight.STM32.ESC_Sensor.Feature_On,
            DShot_Telemetry         => DShot_Telemetry_Configured,
            Motors                  => Shown_Motors,
            Erpm_To_Hz              => Shown_Erpm_Factor,
            ESC_Sensor              => ESC_Readings,
            DShot_Sensor            => DShot_Readings,
            Motor_Active            => Active_Motors,
            Crash_Flip_Box          => Adaflight.STM32.Pilot.Box_Active (Adaflight.Modes.Crash_Flip),
            Crash_Flip_Active       => Adaflight.STM32.Pilot.Crash_Flip_Active,
            Launch_Control_Active   => Adaflight.STM32.Pilot.Launch_Control_Active,
            Acc_Present             => Gyro_Report.Acc_Found,
            Pitch_Decidegrees       => Integer_16 (Att_State.Euler.Pitch),
            Pitch_Trim              => Config.Accelerometer_Config.Accelerometer_Trims (1),
            Throttle_Percent        => Adaflight.STM32.Pilot.Throttle_Percent (Flight_Channels),
            Launch_Throttle_Percent =>
              Natural'Min (100, Natural (Config.Pid_Profiles (Selected_PID_Profile).Launch_Control_Throttle_Percent)),
            Wing_Launch_Active      =>
              Adaflight.Build_Features.Wing and then Adaflight.Wing_Launch.Is_Active (Adaflight.STM32.Pilot.Launch),
            Wing_Launch_State       => Adaflight.STM32.Pilot.Launch.Current,
            RSSI_Percent            => Natural'Min (100, Natural (Adaflight.STM32.Radio.RSSI_Percent)),
            RSSI_Dbm                => Adaflight.STM32.Radio.RSSI_Dbm,
            RSNR                    => Adaflight.STM32.Radio.RSNR,
            Link_Quality_Percent    => Natural'Min (300, Natural (Adaflight.STM32.Radio.Link_Quality_Percent)),
            Rescue_Configured       => Rescue_Configured,
            Rescue_Available        => Rescue_State.Is_Available,
            Rescue_Heading_OK       => Rescue_State.Sense.Heading_OK,
            Armed_Time_Us           =>
              Adaflight.OSD_Warnings.Armed_Time
                (Adaflight.STM32.Time.Millis - Stats_Tracker.Arm_Ms, Adaflight.STM32.OSD.Counts_Flight_Time,
                 Adaflight.STM32.OSD.Flight_Time_Us),
            Pos_Hold_Failure        => Pos_Hold_Failure,
            Headfree_Mode           => Modes (Adaflight.Arming.Headfree_Mode),
            Core_Temperature        => Internal.Core_Temperature,
            Battery_Capacity        => Natural (Config.Battery_Profiles (Selected_Battery_Profile).Battery_Capacity),
            MAh_Drawn               => Natural (Shown_Charge),
            Has_Used_MAh            => Has_Used_MAh,
            Average_Cell_Voltage    => Natural (Shown_Cell_Voltage),
            Full_Cell_Voltage       => Bat_Settings.Full_Cell_Voltage,
            Visual_Beeper           => Adaflight.STM32.OSD.Visual_Beeper,
            Chirp_Repeat_Total      => Natural'Min (255, Adaflight.STM32.Control.Chirp_Repeat_Total),
            Chirp_Repeat_Current    => Natural'Min (255, Adaflight.STM32.Control.Chirp_Repeat_Current),
            Chirp_Finished          => Adaflight.STM32.Control.Chirp_Finished,
            Chirp_Series_Finished   => Adaflight.STM32.Control.Chirp_Series_Finished,
            Chirp_Axis              => Natural'Min (2, Adaflight.STM32.Control.Chirp_Axis),
            Rescue_Descent_Active   =>
              Plan_Built and then Adaflight.Flight_Plan_Nav.Is_Rescue_Descent_Active (Plan_Nav),
            Autopilot_Mode          => Modes (Adaflight.Arming.Autopilot_Mode),
            Abort_Reason            => (if Plan_Built then Plan_Nav.Reason else Adaflight.Flight_Plan_Nav.None),
            Nav_State               => (if Plan_Built then Plan_Nav.Mode else Adaflight.Flight_Plan_Nav.Idle),
            Capture                 => Adaflight.STM32.OSD.Waypoint_Capture);
   end Read_OSD_Warnings;

   --  The OSD task: one state of it on the display.
   procedure Run_OSD (Before : Unsigned_32) is
   begin
      OSD_Frames.Run (Before, Adaflight.STM32.Pilot.Armed, Config.Pilot_Config.Craft_Name, Sched);
   end Run_OSD;

   --  Whether a flash erase from the menu has not ended yet.
   Menu_Erase_Runs : Boolean := False;

   --  The menu task: the flight's readings for the pass, one pass of the
   --  menu system, then its requests. Those are the calibrations, the LED
   --  strip turned on or off, and the flash chip's erase with a beep once it
   --  ends. Then come the OSD's elements, the profiles, the restored charge,
   --  the configuration written, and the reset into flight or mass storage
   --  mode.
   procedure Run_Menu (Before : Unsigned_32) is
      F : Adaflight.STM32.Menu.Facts;
      R : Adaflight.STM32.Menu.Requests;
   begin
      F.Channels := Flight_Channels;
      for A in 0 .. 3 loop
         F.Aux (A) := Float'Max (750.0, Float'Min (2_250.0, Adaflight.STM32.Radio.Channel
                                                                (A + Adaflight.Receiver.Flight_Channel_Count)));
      end loop;
      F.Armed := Adaflight.STM32.Pilot.Armed;
      F.Paralyzed := Adaflight.STM32.Pilot.Box_Active (Adaflight.Modes.Paralyze);
      F.Stick_Commands_Disabled := Adaflight.STM32.Pilot.Box_Active (Adaflight.Modes.Stick_Command_Disable);
      F.Joystick_Active := Joystick_In_Use;
      F.Acc_Present := Gyro_Report.Acc_Found;
      F.Acc_Calibration_Complete := Adaflight.Accelerometer.Calibration_Complete (Acc_State);
      F.Acc_Calibrated := Acc_Has_Been_Calibrated;
      F.Gyro_Present := Selection.Found;
      F.Gyro_Calibration_Complete := Adaflight.Gyro_Filters.Calibration_Complete (Gyro_State);
      F.Used_MAh := Has_Used_MAh;
      F.PID_Frequency := 1.0e6 / Float (Loop_Time_Us);
      F.Runtime_Features := Runtime_Features;
      F.Gate_Set_Readings := Lap.Set_Readings;
      F.Gate_Distance_Cm := Lap.Distance_To_Gate_Cm;
      F.Baro_Present := Adaflight.STM32.Baro.Detected;
      F.Baro_Calibrated := Adaflight.STM32.Baro.Calibrated;
      if Adaflight.STM32.Menu.Open then
         F.Blackbox_May_Edit := Adaflight.STM32.Blackbox.May_Edit;
         F.Flash := Adaflight.STM32.Flash_Chip.Summary;
         F.Flash_Sector_Size := Adaflight.STM32.Flash_Chip.Geometry.Sector_Size;
         F.SD_Card := Adaflight.STM32.SD.Summary;
         F.Storage_Ready := Adaflight.STM32.Mass_Storage_Mode.Ready (Config);
      end if;
      if Adaflight.STM32.Menu.Open then
         Hold_Settings_Taken := False;
      end if;
      Adaflight.STM32.Menu.Run (Config, F, Before, Adaflight.STM32.Time.Millis, R);
      Adaflight.STM32.Radio.Set_Menu_State (Adaflight.STM32.Menu.Open, Adaflight.STM32.Menu.On_CRSF);
      if R.Acc_Calibration then
         Adaflight.Accelerometer.Start_Calibration (Acc_State);
      end if;
      if R.Gyro_Calibration then
         Adaflight.Gyro_Filters.Start_Calibration (Gyro_State, Gyro_Settings, First_Arm => False);
      end if;
      if R.Baro_Calibration then
         Adaflight.STM32.Baro.Start_Calibration;
      end if;
      if Menu_Erase_Runs then
         declare
            Ready : Boolean;
         begin
            Adaflight.STM32.Flash_Chip.Is_Ready (Ready);
            if Ready then
               Menu_Erase_Runs := False;
               Request_Beep (Adaflight.Beeper.Blackbox_Erase);
            end if;
         end;
      end if;
      if R.Flash_Erase then
         Adaflight.STM32.Blackbox.Erase_All (Config, Loop_Time_Us, Any_Device => True);
         Menu_Erase_Runs := True;
      end if;
      if R.LED_Strip_On then
         Runtime_Features := Runtime_Features or Adaflight.Config_Fix.Feature_LED_Strip;
      elsif R.LED_Strip_Off then
         Runtime_Features := Runtime_Features and not Adaflight.Config_Fix.Feature_LED_Strip;
      end if;
      if R.Gate_Start then
         Adaflight.GPS_Lap_Timer.Start_Set_Gate (Lap);
      end if;
      if R.Gate_End then
         declare
            Lap_Settings : Adaflight.GPS_Lap_Timer.Settings :=
              Adaflight.Config_Runtime.Lap_Timer_Settings_Of (Config.Gps_Lap_Timer_Config);
         begin
            Adaflight.GPS_Lap_Timer.End_Set_Gate (Lap, Lap_Settings);
            Config.Gps_Lap_Timer_Config.Gate_Lat := Lap_Settings.Gate_Lat;
            Config.Gps_Lap_Timer_Config.Gate_Lon := Lap_Settings.Gate_Lon;
            Adaflight.STM32.Menu.Set_Gate (Lap_Settings.Gate_Lat, Lap_Settings.Gate_Lon);
         end;
      end if;
      if R.PID_Profile then
         Config.System_Config.Pid_Profile_Index := Unsigned_8'Min (3, R.PID_Profile_Idx);
      end if;
      if R.Rate_Profile then
         Config.System_Config.Active_Rate_Profile := Unsigned_8'Min (3, R.Rate_Profile_Idx);
      end if;
      if R.MAh_Restore then
         Adaflight.Battery.Set_mAh_Drawn (Bat, R.MAh_Restored);
      end if;
      if R.PID_Profile or else R.Rate_Profile or else R.PID_Init then
         Reload_Loop_Settings (Adaflight.STM32.Control.Every_Part);
      end if;
      if R.PID_Profile then
         Confirm_PID_Profile;
      end if;
      if R.Page_Change or else R.PID_Profile or else R.Rate_Profile then
         Reload_OSD;
      end if;
      if R.Save then
         Save_And_Notify;
      end if;
      if R.Reset then
         Reset;
      end if;
      if R.Mass_Storage then
         Adaflight.STM32.Motors.Shutdown;
         Reset_To_Mass_Storage (R.Offset_Minutes);
      end if;
   end Run_Menu;

   --  The GPS readings into the replies and the status.
   procedure Report_GPS is
      G : constant Adaflight.STM32.GPS.Readings := Adaflight.STM32.GPS.Current;
      T : constant Adaflight.GPS_Frames.Date_Time := Adaflight.STM32.GPS.Time;
      V : Adaflight.MSP_Out.GPS_Values renames Ctx.Out_Views.State.GPS;
   begin
      V.Fix := G.Fix;
      V.Satellite_Count := G.Satellites;
      V.Latitude := G.Latitude;
      V.Longitude := G.Longitude;
      V.Altitude_Cm := G.Altitude_Cm;
      V.Ground_Speed := G.Ground_Speed;
      V.Ground_Course := G.Ground_Course;
      V.PDOP := G.PDOP;
      V.HDOP := G.HDOP;
      V.VDOP := G.VDOP;
      V.In_View := G.In_View;
      V.Distance_To_Home := G.Distance_To_Home_M;
      V.Direction_To_Home := G.Direction_To_Home;
      V.Update := Boolean'Pos (G.Tick);
      V.Channels := Natural'Min (Adaflight.MSP_Out.Max_Satellites, Natural (G.In_View));
      for I in 0 .. V.Channels - 1 loop
         declare
            S : constant Adaflight.GPS_Frames.Satellite := Adaflight.STM32.GPS.Satellite (I);
         begin
            V.Satellites (I) := (S.Channel, S.Id, S.Quality, S.Cno);
         end;
      end loop;
      Env.GPS_Enabled := Adaflight.STM32.GPS.Enabled;
      Env.GPS.State := Adaflight.STM32.GPS.Link_State;
      Env.GPS.Platform := Adaflight.STM32.GPS.Platform;
      Env.GPS.Port_Baud := Adaflight.STM32.GPS.Port_Baud;
      Env.GPS.Satellites := G.Satellites;
      Env.GPS.HDOP := G.HDOP;
      Env.GPS.VDOP := G.VDOP;
      Env.GPS.Fix := G.Fix;
      Env.GPS.Latitude := G.Latitude;
      Env.GPS.Longitude := G.Longitude;
      Env.GPS.Altitude_Cm := G.Altitude_Cm;
      Env.GPS.Time_Valid := T.Valid;
      Env.GPS.Year := T.Year;
      Env.GPS.Month := T.Month;
      Env.GPS.Day := T.Day;
      Env.GPS.Hour := T.Hour;
      Env.GPS.Minute := T.Minute;
      Env.GPS.Second := T.Second;
      Env.GPS.Channels := Natural'Min (CLI.Max_GPS_Channels, Natural (G.In_View));
      for I in 1 .. Env.GPS.Channels loop
         Env.GPS.Signals (I) := Adaflight.STM32.GPS.Satellite (I - 1).Cno;
      end loop;
   end Report_GPS;

   --  The GPS task: one run of the link, its ready beep, its task rate, and
   --  its readings into the replies and the status.
   procedure Run_GPS (Before : Unsigned_32) is
      R : Adaflight.STM32.GPS.Report;
   begin
      if not Adaflight.Build_Features.GPS then
         return;
      end if;
      Adaflight.STM32.GPS.Run (Adaflight.STM32.Time.Millis, Before, Adaflight.STM32.Pilot.Armed, R);
      declare
         G : constant Adaflight.STM32.GPS.Readings := Adaflight.STM32.GPS.Current;
      begin
         Ctx.Out_Views.State.Status.Sensors (Adaflight.MSP_Out.GPS) := G.Present;
         if G.Stamp /= Lap_Stamp then
            Lap_Stamp := G.Stamp;
            Adaflight.GPS_Lap_Timer.New_GPS_Data
              (Lap, Adaflight.Config_Runtime.Lap_Timer_Settings_Of (Config.Gps_Lap_Timer_Config),
               (Lat => G.Latitude, Lon => G.Longitude, Alt_Cm => G.Altitude_Cm), Lap_Clock_Ms (G), G.Cos_Lat,
               Reset_Mode => Adaflight.STM32.Pilot.Box_Active (Adaflight.Modes.Lap_Timer_Reset));
         end if;
      end;
      if R.Ready_Beep then
         Request_Beep (Adaflight.Beeper.Ready);
      end if;
      case R.Rate is
         when Adaflight.GPS_Link.Fast =>
            Scheduler.Reschedule (Sched, Sched_Settings, Scheduler.GPS, 1_000);
         when Adaflight.GPS_Link.Normal =>
            Scheduler.Reschedule (Sched, Sched_Settings, Scheduler.GPS, 10_000);
         when Adaflight.GPS_Link.Unchanged =>
            null;
      end case;
      Report_GPS;
   end Run_GPS;

   --  The telemetry's configuration: the sensors the board has, the
   --  telemetry group's disabled kinds and inertial frames, the battery
   --  meters, the GPS and telemetry features and the negotiated rate option.
   function Telemetry_Config return Adaflight.CRSF_Telemetry.Config is
      use type Adaflight.Battery.Voltage_Source;
      use type Adaflight.Battery.Current_Source;
      Meters : constant Adaflight.Battery.Settings := Battery_Settings;
   begin
      return
        (Acc_Present         => Gyro_Report.Acc_Found,
         Baro_Present        => Adaflight.STM32.Baro.Detected,
         Mag_Present         => Adaflight.STM32.Compass.Detected,
         Gyro_Present        => Selection.Found,
         Disabled_Kinds      => Config.Telemetry_Config.Disabled_Sensors,
         Voltage_Configured  => Meters.Voltage_Meter /= Adaflight.Battery.None,
         Amperage_Configured => Meters.Current_Meter /= Adaflight.Battery.None,
         GPS_Feature         => (Runtime_Features and Adaflight.Config_Fix.Feature_GPS) /= 0,
         Telemetry_Feature   => (Runtime_Features and Adaflight.Config_Fix.Feature_Telemetry) /= 0,
         Inertial_Frames     => Config.Telemetry_Config.Crsf_Tlm_Accgyro /= 0,
         Event_Driven        => False,
         Use_Negotiated_Baud => Config.Rx_Config.Crsf_Use_Negotiated_Baud /= 0);
   end Telemetry_Config;

   --  The flight mode word of the telemetry's flight mode frame.
   function Telemetry_Mode_Flags return Unsigned_16 is
      use Adaflight.CRSF_Telemetry;
      M : constant Adaflight.Arming.Mode_Set := Adaflight.STM32.Pilot.Flight_Modes;
   begin
      return
        (if M (Adaflight.Arming.Angle_Mode) then Mode_Angle else 0)
        or (if M (Adaflight.Arming.Horizon_Mode) then Mode_Horizon else 0)
        or (if M (Adaflight.Arming.Alt_Hold_Mode) then Mode_Alt_Hold else 0)
        or (if M (Adaflight.Arming.Pos_Hold_Mode) then Mode_Pos_Hold else 0)
        or (if M (Adaflight.Arming.Chirp_Mode) then Mode_Chirp else 0)
        or (if M (Adaflight.Arming.Passthru_Mode) then Mode_Passthru else 0)
        or (if M (Adaflight.Arming.Failsafe_Mode) then Mode_Failsafe else 0)
        or (if M (Adaflight.Arming.GPS_Rescue_Mode) then Mode_GPS_Rescue else 0);
   end Telemetry_Mode_Flags;

   --  What the position estimate reads: the accelerometer through the
   --  attitude, the barometer, the GPS as its link reports it, the
   --  rangefinder, and the modes that ask for the horizontal estimate or
   --  hold an altitude target.
   function Position_Inputs (Now_Us : Unsigned_32) return Adaflight.Position_Estimator.Inputs is
      G     : constant Adaflight.STM32.GPS.Readings := Adaflight.STM32.GPS.Current;
      F     : constant Adaflight.STM32.Optical_Flow.Latest_Sample := Adaflight.STM32.Optical_Flow.Latest;
      M     : constant Adaflight.Arming.Mode_Set := Adaflight.STM32.Pilot.Flight_Modes;
      Bound : constant := Adaflight.Position_Estimator.Acc_Bound;
      function Held (V : Float) return Float is (Float'Max (-Bound, Float'Min (Bound, V)));
   begin
      return
        (Now_Us             => Now_Us,
         Armed              => Adaflight.STM32.Pilot.Armed,
         Acc                => (Held (Acc_State.Acc.X), Held (Acc_State.Acc.Y), Held (Acc_State.Acc.Z)),
         One_G_Reciprocal   => Float'Max (2.0 ** (-16), Float'Min (1.0, Acc_State.One_G_Reciprocal)),
         Rotation           => Att_State.Rotation,
         GPS_Present        => G.Present,
         GPS_Fix            => G.Fix,
         GPS_Stamp          => G.Stamp,
         GPS_Rate_Hz        => G.Rate_Hz,
         GPS_Location       => (Lat => G.Latitude, Lon => G.Longitude, Alt_Cm => G.Altitude_Cm),
         GPS_Velocity_North => G.Velocity.North,
         GPS_Velocity_East  => G.Velocity.East,
         GPS_Velocity_Down  => G.Velocity.Down,
         GPS_H_Acc          => G.Accuracy.Horizontal,
         GPS_S_Acc          => G.Accuracy.Speed,
         GPS_V_Acc          => G.Accuracy.Vertical,
         Cos_Lat            => G.Cos_Lat,
         Position_Hold_Mode => M (Adaflight.Arming.Pos_Hold_Mode),
         Rescue_Mode        => M (Adaflight.Arming.GPS_Rescue_Mode),
         Altitude_Hold_Mode => M (Adaflight.Arming.Alt_Hold_Mode),
         Autopilot_Mode     => M (Adaflight.Arming.Autopilot_Mode),
         RF_Present         => Adaflight.STM32.Rangefinder.Detected,
         RF_Healthy         => Adaflight.STM32.Rangefinder.Healthy,
         RF_Altitude_Cm     => Adaflight.STM32.Rangefinder.Altitude_Cm,
         RF_Sample_Time_Us  => Adaflight.STM32.Rangefinder.Sample_Time_Us,
         RF_Interval_Us     => Adaflight.STM32.Rangefinder.Sample_Interval_Us,
         Flow_Present       => Adaflight.STM32.Optical_Flow.Detected,
         Flow_Healthy       => Adaflight.STM32.Optical_Flow.Healthy,
         Flow_Quality       => F.Quality,
         Flow_Time_Stamp_Us => F.Time_Stamp_Us,
         Flow_Delay_Ms      => Natural'Min (65_535, Adaflight.STM32.Optical_Flow.Delay_Ms),
         Flow_Gyro_Delay_Us => Unsigned_32'Min (2 ** 31 - 1, F.Gyro_Delay_Us),
         Flow_Rate_X        => Float'Max (-4.0e6, Float'Min (4.0e6, F.Rate_X)),
         Flow_Rate_Y        => Float'Max (-4.0e6, Float'Min (4.0e6, F.Rate_Y)),
         Flow_Valid_X       => F.Valid_X,
         Flow_Valid_Y       => F.Valid_Y,
         Roll_Decidegrees   => Att_State.Euler.Roll,
         Pitch_Decidegrees  => Att_State.Euler.Pitch,
         Yaw_Decidegrees    => Att_State.Euler.Yaw,
         Baro_Present       => Adaflight.STM32.Baro.Detected,
         Baro_Altitude_Cm   => Adaflight.STM32.Baro.Altitude_Cm,
         Baro_Sample_Time_Us => Adaflight.STM32.Baro.Sample_Time_Us,
         Baro_Interval_Us   => Adaflight.STM32.Baro.Interval_Us);
   end Position_Inputs;

   --  The altitude hold task over the estimate's control values, at the
   --  interval the scheduler measured since its last run.
   procedure Run_Altitude_Hold is
      M : constant Adaflight.Arming.Mode_Set := Adaflight.STM32.Pilot.Flight_Modes;
      Alt_Bound : constant Float := Adaflight.Altitude_Hold.Altitude_Cm'Last;
      Vel_Bound : constant Float := Adaflight.Altitude_Control.Target_Velocity'Last;
      Rate_Cap  : constant Float := Adaflight.Altitude_Control.Climb_Rate_Cms'Last;
   begin
      if Adaflight.Build_Features.Wing then
         return;
      end if;
      Adaflight.Altitude_Hold.Update
        (Alt_Hold_State, Alt_Hold_Settings,
         (Hold_Mode             => M (Adaflight.Arming.Alt_Hold_Mode),
          Interval_Us           => Scheduler.Task_Delta_Time (Sched, Scheduler.Alt_Hold),
          Throttle_Command      => Float'Max (750.0, Float'Min (2_250.0, Adaflight.STM32.Pilot.Throttle_Command)),
          Throttle_Low          => Adaflight.STM32.Pilot.Throttle_Low (Flight_Channels),
          Failsafe_Active       => Adaflight.STM32.Radio.Failsafe_Active,
          Emergency_Descent     => Plan_Descent,
          Emergency_Rate_Cms    => Plan_Descent_Rate,
          Altitude_Cm           => Pos_State.Control_Altitude_Cm,
          Vertical_Velocity     => Pos_State.Control_Derivative,
          Vertical_Acceleration => Pos_State.Control_Acceleration,
          Cos_Tilt              => Float'Max (-1.0, Float'Min (1.0, Adaflight.Attitude.Cos_Tilt (Att_State))),
          Nav_Altitude          => Adaflight.Position_Nav.Has_Active_Target (Navigator)
                                   and then Navigator.Cmd.Include_Altitude,
          Nav_Target_Cm         => Float'Max (-Alt_Bound, Float'Min (Alt_Bound,
                                     Adaflight.Position_Nav.Target_Altitude_Cm (Navigator))),
          Nav_Velocity_Cms      => Float'Max (-Vel_Bound, Float'Min (Vel_Bound, Navigator.Target_Vel.Up)),
          Nav_Rate_Limit_Cms    => Float'Max (0.0, Float'Min (Rate_Cap,
                                     Adaflight.Position_Nav.Vertical_Rate_Limit_Cm_S (Navigator)))));
      Adaflight.Autopilot_Debug.Record_Altitude (Adaflight.STM32.Debug_Values.State, Alt_Hold_State.Control);
   end Run_Altitude_Hold;

   --  Whether the attitude's heading is good to fly by: a calibrated compass,
   --  or a GPS course the attitude has matched long enough.
   function Heading_Valid return Boolean is
     (Adaflight.Attitude.Heading_Valid
        (Att_State, Compass_Calibrated => Adaflight.STM32.Compass.Enabled_And_Calibrated));

   --  What a hold reads in the task that runs it: the arming, the failsafe
   --  and the modes, with position hold and rescue only where their tasks run,
   --  the interval the scheduler measured since the task's last run, the
   --  attitude's heading and the yaw stick. With a position estimate also its
   --  horizontal state, height and validity, whether its source needs a
   --  heading, and the other sticks.
   function Hold_Inputs (Id : Scheduler.Task_Id) return Adaflight.Position_Control.Inputs is
      M     : constant Adaflight.Arming.Mode_Set := Adaflight.STM32.Pilot.Flight_Modes;
      Bound : constant := Adaflight.Position_Control.Estimate_Bound;
      function Held (V : Float) return Float is (Float'Max (-Bound, Float'Min (Bound, V)));
      function Rate (A : Adaflight.Axes.Axis) return Float is
        (Float'Max (-3_000.0, Float'Min (3_000.0, Adaflight.STM32.Pilot.Setpoint_Rate (A))));
      function Max_Rate (A : Adaflight.Axes.Axis) return Float is
        (Float'Max (1.0, Float'Min (5_000.0, Adaflight.STM32.Pilot.Max_Rate (A))));
      function Stick (A : Adaflight.Axes.Axis) return Float is (Adaflight.STM32.Pilot.Deflection_Abs (A));
      Yaw   : constant Adaflight.RC_Command.Channel := Adaflight.Axes.Axis'Pos (Adaflight.Axes.Yaw);
      Inp   : Adaflight.Position_Control.Inputs :=
        (Armed           => Adaflight.STM32.Pilot.Armed,
         Failsafe_Active => Adaflight.STM32.Radio.Failsafe_Active,
         Pos_Hold_Mode   => M (Adaflight.Arming.Pos_Hold_Mode)
                            and then Scheduler.Enabled (Sched, Scheduler.Pos_Hold),
         Rescue_Mode     => M (Adaflight.Arming.GPS_Rescue_Mode)
                            and then Scheduler.Enabled (Sched, Scheduler.GPS_Rescue),
         Autopilot_Mode  => M (Adaflight.Arming.Autopilot_Mode),
         Mag_Mode        => M (Adaflight.Arming.Mag_Mode),
         Interval_Us     => Scheduler.Task_Delta_Time (Sched, Id),
         Yaw             => Att_State.Euler.Yaw,
         Heading_Valid   => Heading_Valid,
         Yaw_Command     => Float'Max (-500.0, Float'Min (500.0, Adaflight.STM32.Pilot.Command (Yaw))),
         others          => <>);
   begin
      if Adaflight.Build_Features.GPS then
         Inp.Position := (Held (Pos_State.Position_East), Held (Pos_State.Position_North));
         Inp.Velocity := (Held (Pos_State.Velocity_East), Held (Pos_State.Velocity_North));
         Inp.Acceleration := (Held (Pos_State.Acceleration_East), Held (Pos_State.Acceleration_North));
         Inp.Position_Up := Pos_State.Position_Up;
         Inp.Velocity_Up := Pos_State.Velocity_Up;
         Inp.Valid_XY := Pos_State.Valid_XY;
         Inp.Heading_Required :=
           Adaflight.Position_Estimator.Heading_Required
             (Pos_State, Pos_Settings, Position_Inputs (Adaflight.STM32.Time.Micros));
         Inp.Setpoint_Pitch := Rate (Adaflight.Axes.Pitch);
         Inp.Setpoint_Roll := Rate (Adaflight.Axes.Roll);
         Inp.Max_Rate_Pitch := Max_Rate (Adaflight.Axes.Pitch);
         Inp.Max_Rate_Roll := Max_Rate (Adaflight.Axes.Roll);
         Inp.Deflection_Pitch := Stick (Adaflight.Axes.Pitch);
         Inp.Deflection_Roll := Stick (Adaflight.Axes.Roll);
      end if;
      return Inp;
   end Hold_Inputs;

   --  The position hold task: the hold over an idle navigator, the
   --  estimator's horizontal axes started when the controller starts, and
   --  the autopilot's yaw handed to the pilot's RC processing.
   procedure Run_Position_Hold is
      Inp       : constant Adaflight.Position_Control.Inputs := Hold_Inputs (Scheduler.Pos_Hold);
      Enable_XY : Boolean;
   begin
      if Adaflight.Build_Features.Wing then
         return;
      end if;
      if Plan_Built then
         Run_Plan_Position_Hold (Inp, Enable_XY);
      else
         Adaflight.Position_Hold.Update (Pos_Hold_State, Control_Settings, Inp, Navigator, Enable_XY);
      end if;
      Adaflight.Autopilot_Debug.Record_Heading (Adaflight.STM32.Debug_Values.State, Pos_Hold_State.Control);
      Adaflight.Autopilot_Debug.Record_Position
        (Adaflight.STM32.Debug_Values.State, Pos_Hold_State.Control, Adaflight.STM32.Debug_Values.Axis);
      Adaflight.Autopilot_Debug.Record_Hold (Adaflight.STM32.Debug_Values.State, Pos_Hold_State);
      if Enable_XY then
         Adaflight.Position_Estimator.Enable_XY (Pos_State, Position_Inputs (Adaflight.STM32.Time.Micros), True);
      end if;
      Adaflight.STM32.Pilot.Set_Autopilot_Yaw
        (Pos_Hold_State.Control.Yaw_Active, Pos_Hold_State.Control.Yaw_Rate_Dps);
   end Run_Position_Hold;

   --  The heading hold task: the yaw controller the position hold and the
   --  rescue share, run for the MAG mode switch alone and handed to the
   --  pilot's RC processing.
   procedure Run_Heading_Hold with No_Inline;

   procedure Run_Heading_Hold is
   begin
      --  The position task is off on a craft with a compass alone.
      if not Hold_Settings_Taken then
         Take_Hold_Settings;
      end if;
      Adaflight.Position_Control.Update_Heading_Hold
        (Pos_Hold_State.Control, Control_Settings, Hold_Inputs (Scheduler.Mag_Hold), Navigator);
      Adaflight.Autopilot_Debug.Record_Heading (Adaflight.STM32.Debug_Values.State, Pos_Hold_State.Control);
      Adaflight.STM32.Pilot.Set_Autopilot_Yaw
        (Pos_Hold_State.Control.Yaw_Active, Pos_Hold_State.Control.Yaw_Rate_Dps);
   end Run_Heading_Hold;

   --  Whether the position hold is engaged and failing, and whether it could
   --  engage now.
   function Pos_Hold_Failure return Boolean is
     (Adaflight.Build_Features.GPS and then Adaflight.STM32.Pilot.Flight_Modes (Adaflight.Arming.Pos_Hold_Mode)
      and then (not Pos_Hold_State.Control_Ok or else not Pos_Hold_State.Sensors_Ok));

   --  The GPS rescue task over the autopilot's altitude and position
   --  controllers the holds share: a disarm it asks for is a failsafe
   --  disarm, with the arm switch's disable reason set when it asks for that.
   procedure Run_Rescue_Step is
      M     : constant Adaflight.Arming.Mode_Set := Adaflight.STM32.Pilot.Flight_Modes;
      G     : constant Adaflight.STM32.GPS.Readings := Adaflight.STM32.GPS.Current;
      P_Inp : constant Adaflight.Position_Control.Inputs := Hold_Inputs (Scheduler.GPS_Rescue);
      Bound : constant := Adaflight.GPS_Rescue.Estimate_Bound;
      function Held (V : Float) return Float is (Float'Max (-Bound, Float'Min (Bound, V)));
      Inp   : constant Adaflight.GPS_Rescue.Inputs :=
        (Now_Us                => Adaflight.STM32.Time.Micros,
         Rescue_Mode           => M (Adaflight.Arming.GPS_Rescue_Mode),
         Armed                 => Adaflight.STM32.Pilot.Armed,
         GPS_Stamp             => G.Stamp,
         Heading_Valid         => Heading_Valid,
         GPS_Healthy           => G.Healthy,
         Altitude_Control_Cm   =>
           (if Pos_State.Was_Armed = Adaflight.STM32.Pilot.Armed then Pos_State.Control_Altitude_Cm else 0.0),
         Altitude_Filtered_Cm  => Held (Pos_State.Filtered_Altitude_Cm),
         Altitude_Available    => Pos_State.Valid_Z,
         Valid_XY              => P_Inp.Valid_XY,
         Position              => P_Inp.Position,
         Velocity              => P_Inp.Velocity,
         Yaw                   => Att_State.Euler.Yaw,
         GPS_Fix               => G.Fix,
         GPS_Fix_Home          => G.Fix_Home,
         Num_Sat               => G.Satellites,
         Crash_Recovery_Active => Adaflight.STM32.Control.Crash_Recovery_Active,
         Rx_Receiving          => Adaflight.STM32.Radio.Receiving,
         Vertical_Velocity     => Pos_State.Control_Derivative,
         Vertical_Acceleration => Pos_State.Control_Acceleration,
         Cos_Tilt              => Float'Max (-1.0, Float'Min (1.0, Adaflight.Attitude.Cos_Tilt (Att_State))));
      Disarm          : Boolean;
      Arming_Disabled : Boolean;
      Asked           : Adaflight.Arming.Outputs;
   begin
      if Adaflight.Build_Features.Wing then
         return;
      end if;
      --  A build that flies its rescue as a plan keeps only the rescue's
      --  sensors, running maximum altitude and availability.
      if Adaflight.Plan_Build.Enabled then
         Adaflight.GPS_Rescue.Track (Rescue_State, Rescue_Settings, Inp);
         return;
      end if;
      Adaflight.GPS_Rescue.Update
        (Rescue_State, Rescue_Settings, Inp,
         Adaflight.Altitude_Hold.Control_Settings (Alt_Hold_Settings), Alt_Hold_State.Control,
         Control_Settings, P_Inp, Pos_Hold_State.Control, Disarm, Arming_Disabled);
      Adaflight.Autopilot_Debug.Record_Altitude (Adaflight.STM32.Debug_Values.State, Alt_Hold_State.Control);
      Adaflight.Autopilot_Debug.Record_Heading (Adaflight.STM32.Debug_Values.State, Pos_Hold_State.Control);
      Adaflight.Autopilot_Debug.Record_Position
        (Adaflight.STM32.Debug_Values.State, Pos_Hold_State.Control, Adaflight.STM32.Debug_Values.Axis);
      Adaflight.Autopilot_Debug.Record_Rescue (Adaflight.STM32.Debug_Values.State, Rescue_State);
      if Arming_Disabled then
         Adaflight.STM32.Pilot.Set_Reason (Adaflight.Arming.Arm_Switch, True);
      end if;
      if Disarm then
         Adaflight.STM32.Pilot.Disarm (Adaflight.Arming.Failsafe, Adaflight.STM32.Time.Micros, Asked);
         Apply (Asked);
      end if;
   end Run_Rescue_Step;

   procedure Run_Rescue is
   begin
      if Adaflight.Build_Features.GPS then
         Run_Rescue_Step;
      end if;
   end Run_Rescue;

   function Pos_Hold_Ready return Boolean is
     (Adaflight.Build_Features.GPS and then Pos_State.Valid_XY
      and then (not Adaflight.Position_Estimator.Heading_Required
                      (Pos_State, Pos_Settings, Position_Inputs (Adaflight.STM32.Time.Micros))
                or else Heading_Valid));

   --  The executor's settings from the configuration as it stands.
   function Plan_Settings return Adaflight.Flight_Plan_Nav.Settings is
     (Adaflight.Config_Runtime.Flight_Plan_Settings_Of
        (Config.Autopilot_Config, Config.Gps_Rescue_Config, Config.Alt_Hold_Config, Wing => False));

   --  What an executor cycle reads: the estimate with its origin and
   --  validity, the attitude's yaw and heading trust, the GPS solution and
   --  home, the position controller's error, and the rescue's highest
   --  altitude. The mission protocol takes reached waypoints once it runs.
   function Plan_Leg_Inputs (Now_Us : Unsigned_32) return Adaflight.Flight_Plan_Nav.Leg_Inputs is
      G         : constant Adaflight.STM32.GPS.Readings := Adaflight.STM32.GPS.Current;
      Error     : constant Adaflight.Position_Control.Vector2_Cm :=
        Adaflight.Position_Control.Position_Error (Pos_Hold_State.Control);
      Bound     : constant := Adaflight.Flight_Plan_Nav.Distance_Bound;
      Alt_Bound : constant := 2.0 ** 24;
      function Held (V : Float) return Float is (Float'Max (-Bound, Float'Min (Bound, V)));
      function Held_Alt (V : Float) return Float is (Float'Max (-Alt_Bound, Float'Min (Alt_Bound, V)));
   begin
      return
        (Est               =>
           (Position => (East => Pos_State.Position_East, North => Pos_State.Position_North,
                         Up => Pos_State.Position_Up),
            Velocity => (East => Pos_State.Velocity_East, North => Pos_State.Velocity_North,
                         Up => Pos_State.Velocity_Up)),
         Dt_S              => 0.0,
         Now_Us            => Now_Us,
         Yaw_Decidegrees   => Integer_32 (Att_State.Euler.Yaw),
         Ground_Course     => Unsigned_16'Min (3_600, G.Ground_Course),
         Ground_Speed      => G.Ground_Speed,
         Has_Origin        => Pos_State.Origin_Set,
         Origin            => Pos_State.Origin,
         Cos_Lat           => G.Cos_Lat,
         Heading_Valid     => Heading_Valid,
         Heading_Required  =>
           Adaflight.Position_Estimator.Heading_Required (Pos_State, Pos_Settings, Position_Inputs (Now_Us)),
         Below_Landing     =>
           Pos_State.Control_Altitude_Cm < 100.0 * Float (Config.Autopilot_Config.Landing_Altitude_M),
         Listener          => Mission_Listening,
         Position_Error    => (X => Held (Error.X), Y => Held (Error.Y)),
         Estimator_Valid   => Pos_State.Valid_XY,
         Home_Fix          => G.Fix_Home,
         Home_Distance_M   => G.Distance_To_Home_M,
         Home              => (Lat => G.Home.Lat, Lon => G.Home.Lon, Alt_Cm => G.Home.Alt_Cm),
         GPS_Fix           => G.Fix,
         GPS               => (Lat => G.Latitude, Lon => G.Longitude, Alt_Cm => G.Altitude_Cm),
         Estimator_Alt_Cm  => Held_Alt (Pos_State.Position_Up),
         Rescue_Max_Alt_Cm => Held_Alt (Rescue_State.Want.Max_Altitude_Cm));
   end Plan_Leg_Inputs;

   function Plan_Status return CLI.Navigation_Status is
      Est : constant Adaflight.Position_Nav.Estimate := Plan_Leg_Inputs (Adaflight.STM32.Time.Micros).Est;
   begin
      return
        (Active        => Plan_Nav.Active,
         State         => Adaflight.Flight_Plan_Nav.Nav_State'Pos (Plan_Nav.Mode),
         Current_Index => Plan_Nav.Current_Index,
         Distance_M    => Adaflight.Flight_Plan_Nav.Distance_To_Waypoint (Plan_Nav, Navigator, Est),
         Bearing_Deci  => Adaflight.Flight_Plan_Nav.Bearing_To_Waypoint (Plan_Nav, Navigator, Est),
         ETA_S         => Adaflight.Flight_Plan_Nav.Eta_Seconds (Plan_Nav, Navigator, Est),
         Abort_Reason  => Adaflight.Flight_Plan_Nav.Abort_Reason'Pos (Plan_Nav.Reason));
   end Plan_Status;

   --  The executor's calls out, in their order: the nose's heading, the
   --  heading recovery, the yaw rate limit and the level park to the position
   --  controller, the emergency descent to the altitude hold, and a disarm
   --  on touchdown.
   procedure Apply_Plan_Calls (O : Adaflight.Flight_Plan_Nav.Executor_Output; Now_Us : Unsigned_32) is
      package Nav renames Adaflight.Flight_Plan_Nav;
      package Control renames Adaflight.Position_Control;
      use type Nav.Call_Kind;
      function Held (V, Low, High : Float) return Float is (Float'Max (Low, Float'Min (High, V)));
      Asked : Adaflight.Arming.Outputs;
   begin
      for I in 1 .. O.Count loop
         declare
            C : Nav.Outgoing_Call renames O.Calls (I);
         begin
            case C.Kind is
               when Nav.Nose_Override =>
                  Control.Set_Nav_Heading_Override (Pos_Hold_State.Control, C.On, Held (C.Value, -720.0, 720.0));
               when Nav.Heading_Recovery =>
                  Control.Set_Heading_Recovery (Pos_Hold_State.Control, C.On, Held (C.Value, -90.0, 90.0));
               when Nav.Yaw_Rate_Limit =>
                  Control.Set_Yaw_Rate_Limit (Pos_Hold_State.Control, Held (C.Value, 0.0, 1_000.0));
               when Nav.Level_Park =>
                  Control.Set_Force_Level_Park (Pos_Hold_State.Control, C.On);
               when Nav.Disarm =>
                  Adaflight.STM32.Pilot.Disarm (Adaflight.Arming.Landing, Now_Us, Asked);
                  Apply (Asked);
               when Nav.Reached_Waypoint =>
                  Adaflight.MAVLink_Mission.Waypoint_Reached
                    (Mission_State, Interfaces.Unsigned_8 (Held (C.Value, 0.0, 255.0)));
               when Nav.Emergency_Descent =>
                  Plan_Descent := C.On;
                  Plan_Descent_Rate := Held (C.Value, 0.0, 4_000.0);
            end case;
         end;
      end loop;
   end Apply_Plan_Calls;

   --  The navigator's update between the position hold's two halves. A
   --  reached leg with a handler goes to the executor, and a leg the
   --  executor did not replace ends as one without a handler does.
   procedure Run_Plan_Position_Hold (Inp : Adaflight.Position_Control.Inputs; Enable_XY : out Boolean) is
      Now_Us  : constant Unsigned_32 := Adaflight.STM32.Time.Micros;
      Proceed : Boolean;
      Reached : Boolean;
      Leg     : Unsigned_32;
      Calls   : Adaflight.Flight_Plan_Nav.Executor_Output;
   begin
      Adaflight.Position_Hold.Begin_Update (Pos_Hold_State, Control_Settings, Inp, Navigator, Enable_XY, Proceed);
      if not Proceed then
         return;
      end if;
      Adaflight.Position_Nav.Update
        (Navigator, Adaflight.Position_Control.Interval (Inp.Interval_Us), Adaflight.Position_Control.Nav_Estimate (Inp),
         Reached);
      if Reached then
         Leg := Navigator.Cmd.Sequence;
         if Navigator.Cmd.Handler then
            Adaflight.Flight_Plan_Nav.Waypoint_Reached
              (Plan_Nav, Navigator, Adaflight.Config_Runtime.Flight_Plan_Of (Config.Flight_Plan_Config),
               Plan_Leg_Inputs (Now_Us), Plan_Settings, Calls);
            Apply_Plan_Calls (Calls, Now_Us);
         end if;
         if Navigator.Cmd.Sequence = Leg then
            Adaflight.Position_Nav.Finish_Leg (Navigator);
         end if;
      end if;
      Adaflight.Position_Hold.Finish_Update (Pos_Hold_State, Control_Settings, Inp, Navigator);
   end Run_Plan_Position_Hold;

   --  A rescue plan stages on a copy of the executor before the pass, since
   --  the pass decides after its own disarms and mode update whether it
   --  stages one. After the pass the waypoint capture takes its step, and a
   --  plan it edited goes back into the configuration. The copy becomes the
   --  executor when the pass staged. Then the rescue descent, and the
   --  engagement, update or disengagement the pass asked for.
   procedure Run_Plan_Modes
     (Channels : Adaflight.RC_Command.Channel_Values; Aux : Adaflight.Modes.Aux_Values; Now_Us : Unsigned_32;
      Delta_Us : Natural; Asked : in out Adaflight.Arming.Outputs)
   is
      package Nav renames Adaflight.Flight_Plan_Nav;
      use type Nav.Nav_State;
      use type Adaflight.Flight_Plan.Plan;
      Stored        : constant Adaflight.Flight_Plan.Plan :=
        Adaflight.Config_Runtime.Flight_Plan_Of (Config.Flight_Plan_Config);
      Plan          : Adaflight.Flight_Plan.Plan := Stored;
      GPS_Now       : constant Adaflight.STM32.GPS.Readings := Adaflight.STM32.GPS.Current;
      Set           : constant Nav.Settings := Plan_Settings;
      Legs          : constant Nav.Leg_Inputs := Plan_Leg_Inputs (Now_Us);
      Sensed        : Adaflight.Arming.Inputs := Sense;
      Staged_Nav    : Nav.State := Plan_Nav;
      Staged_Target : Adaflight.Position_Nav.Navigator := Navigator;
      Staged_Calls  : Nav.Executor_Output;
      Calls         : Nav.Executor_Output;
      Staged        : Boolean;
   begin
      Nav.Stage_Rescue_Plan (Staged_Nav, Staged_Target, Plan, Legs, Set, Staged_Calls, Staged);
      Sensed.GPS_Sensor := Adaflight.STM32.GPS.Current.Present;
      Sensed.GPS_Fix := Adaflight.STM32.GPS.Has_Fix;
      Sensed.Channels_Valid := Adaflight.STM32.Radio.Flight_Channels_Valid;
      Sensed.Failsafe_Autopilot := Adaflight.STM32.Radio.Failsafe_Phase in Adaflight.Failsafe.Autopilot;
      Sensed.Rescue_Plan_Stages := Staged;
      Sensed.Plan_Aborted := Plan_Nav.Mode = Nav.Aborted;
      Sensed.Staged_Plan_Aborted := Staged_Nav.Mode = Nav.Aborted;
      Sensed.Rescue_Plan_Active := Nav.Is_Rescue_Plan_Active (Plan_Nav);
      Sensed.Rescue_Descent_Active := Nav.Is_Rescue_Descent_Active (Plan_Nav);
      Run_Modes_Pass (Sensed, Channels, Aux, Now_Us, Delta_Us, Asked);
      Adaflight.STM32.OSD.Step_Capture
        (Plan, Now_Us, Switch_Active => Asked.Capture_Switch, Channels_Valid => Asked.Capture_Channels_Valid,
         Plan_Active => Plan_Nav.Active,
         Where => (Fix => GPS_Now.Fix, Latitude => GPS_Now.Latitude, Longitude => GPS_Now.Longitude,
                   Altitude_Cm => GPS_Now.Altitude_Cm));
      if Plan /= Stored then
         Config.Flight_Plan_Config := Adaflight.Config_Runtime.Flight_Plan_Group_Of (Plan);
      end if;
      if Asked.Plan_Stage_Calls > 0 then
         Plan_Nav := Staged_Nav;
         Navigator := Staged_Target;
         Calls := Staged_Calls;
      end if;
      Nav.Rescue_Descent (Plan_Nav, Navigator, Legs, Set, Calls, Request => Asked.Rescue_Descent_Request);
      if Asked.Plan_Engages > 0 then
         Nav.Engage (Plan_Nav, Navigator, Plan, Legs, Set, Calls);
      end if;
      if Asked.Plan_Updates > 0 then
         Adaflight.Autopilot_Debug.Record_Flight_Plan (Adaflight.STM32.Debug_Values.State, Plan_Nav);
         Nav.Update (Plan_Nav, Navigator, Plan, Legs, Set, Calls);
      end if;
      if Asked.Plan_Disengages > 0 then
         Nav.Disengage (Plan_Nav, Navigator, Calls);
      end if;
      Apply_Plan_Calls (Calls, Now_Us);
      Adaflight.STM32.OSD.Set_Plan (Plan);
      Adaflight.STM32.OSD.Step_Trail (Now_Us, Adaflight.STM32.Pilot.Armed, GPS_Now);
   end Run_Plan_Modes;

   --  The flight modes as the reference's flight mode word: angle, horizon,
   --  magnetometer and altitude hold in bits 0 to 3, then position hold,
   --  headfree, chirp and passthru from bit 5, then failsafe, rescue,
   --  autopilot and launch from bit 10.
   function Mode_Word (M : Adaflight.Arming.Mode_Set) return Unsigned_16 is
      use Adaflight.Arming;
      Bits : constant array (Flight_Mode) of Unsigned_16 :=
        (Angle_Mode => 2 ** 0, Horizon_Mode => 2 ** 1, Mag_Mode => 2 ** 2, Alt_Hold_Mode => 2 ** 3,
         Pos_Hold_Mode => 2 ** 5, Headfree_Mode => 2 ** 6, Chirp_Mode => 2 ** 7, Passthru_Mode => 2 ** 8,
         Failsafe_Mode => 2 ** 10, GPS_Rescue_Mode => 2 ** 11, Autopilot_Mode => 2 ** 12, Launch_Mode => 2 ** 13);
      W : Unsigned_16 := 0;
   begin
      for F in Flight_Mode loop
         if M (F) then
            W := W or Bits (F);
         end if;
      end loop;
      return W;
   end Mode_Word;

   --  Sets the readings of this stream message and leaves the others.
   procedure Read_MAVLink_Inputs
     (M : Adaflight.MAVLink_Telemetry.Output_Message; Inp : in out Adaflight.MAVLink_Telemetry.Inputs)
   is
      package MT renames Adaflight.MAVLink_Telemetry;
      Alt : constant Integer_32 := MT.Altitude_Bound;
      function Held (V : Integer_32) return Integer_32 is (Integer_32'Max (-Alt, Integer_32'Min (Alt, V)));
      procedure Read_GPS with No_Inline;
      procedure Read_GPS is
         G : constant Adaflight.STM32.GPS.Readings := Adaflight.STM32.GPS.Current;
      begin
         Inp.GPS_Fix := G.Fix;
         Inp.Latitude := G.Latitude;
         Inp.Longitude := G.Longitude;
         Inp.Altitude_Cm := Held (G.Altitude_Cm);
         Inp.HDOP := G.HDOP;
         Inp.VDOP := G.VDOP;
         Inp.Ground_Speed := G.Ground_Speed;
         Inp.Ground_Course := G.Ground_Course;
         Inp.Satellites := G.Satellites;
         Inp.H_Acc := G.Accuracy.Horizontal;
         Inp.V_Acc := G.Accuracy.Vertical;
         Inp.S_Acc := G.Accuracy.Speed;
         Inp.Vel_N := G.Velocity.North;
         Inp.Vel_E := G.Velocity.East;
         Inp.Vel_D := G.Velocity.Down;
      end Read_GPS;
   begin
      for Group in MT.Input_Group loop
         if MT.Reads (M) (Group) then
            case Group is
               when MT.Battery_Inputs =>
                  declare
                     Volts : constant Natural := Natural'Min (65_535, Bat.Voltage.Display_Filtered);
                  begin
                     Inp.Battery := Bat.Overall;
                     Inp.Voltage_Configured :=
                       Adaflight.Battery."/=" (Bat_Settings.Voltage_Meter, Adaflight.Battery.None);
                     Inp.Amperage_Configured :=
                       Adaflight.Battery."/=" (Bat_Settings.Current_Meter, Adaflight.Battery.None);
                     Inp.Pack_Voltage := Unsigned_16 (Volts);
                     Inp.Cell_Voltage := (if Bat.Cells > 0 then Unsigned_16 (Volts / Bat.Cells) else 0);
                     Inp.Amperage :=
                       Integer_32'Max (-2 ** 31, Integer_32'Min (2 ** 31 - 1, Integer_32 (Bat.Current.Amperage)));
                     Inp.MAh_Drawn := Adaflight.Battery.mAh_Drawn (Bat);
                     Inp.Battery_Percent := Unsigned_8 (Adaflight.Battery.Percentage_Remaining (Bat, Bat_Settings));
                     Inp.Cell_Count := Unsigned_8 (Natural'Min (255, Bat.Cells));
                  end;
               when MT.Receiver_Inputs =>
                  Inp.RSSI := Adaflight.STM32.Radio.RSSI;
                  Inp.Channel_Count := Natural'Min (18, Adaflight.STM32.Radio.Channel_Count);
                  for I in Inp.RC'Range loop
                     Inp.RC (I) := Float'Max (0.0, Float'Min (65_535.0, Adaflight.STM32.Radio.Channel (I)));
                  end loop;
               when MT.Attitude_Inputs =>
                  Inp.Roll := Integer_16 (Att_State.Euler.Roll);
                  Inp.Pitch := Integer_16 (Att_State.Euler.Pitch);
                  Inp.Yaw := Integer_16 (Att_State.Euler.Yaw);
               when MT.Sensor_Inputs =>
                  Inp.GPS_Present := Adaflight.STM32.GPS.Sensor_Present;
                  Inp.Mag_Present := Adaflight.STM32.Compass.Detected;
                  Inp.Baro_Present := Adaflight.STM32.Baro.Detected;
               when MT.GPS_Inputs =>
                  Read_GPS;
               when MT.Home_Inputs =>
                  declare
                     G : constant Adaflight.STM32.GPS.Readings := Adaflight.STM32.GPS.Current;
                  begin
                     Inp.GPS_Fix_Home := G.Fix_Home;
                     Inp.Home_Latitude := G.Home.Lat;
                     Inp.Home_Longitude := G.Home.Lon;
                     Inp.Home_Altitude_Cm := Held (G.Home.Alt_Cm);
                  end;
               when MT.Altitude_Inputs =>
                  Inp.Estimated_Alt_Cm := Held (Estimated_Altitude_Cm);
               when MT.Flight_Inputs =>
                  Inp.Mixer_Mode := Config.Mixer_Config.Mixer_Mode;
                  Inp.Armed := Adaflight.STM32.Pilot.Armed;
                  Inp.Failsafe_Active := Adaflight.STM32.Radio.Failsafe_Active;
                  Inp.Modes := Mode_Word (Adaflight.STM32.Pilot.Flight_Modes);
               when MT.Clock_Inputs =>
                  Inp.Has_Time := Adaflight.STM32.RTC.Has_Time;
                  Inp.RTC_Ms :=
                    (if Inp.Has_Time then Integer_64'Max (0, Integer_64'Min (2 ** 53, Adaflight.STM32.RTC.Now_Ms))
                     else 0);
            end case;
         end if;
      end loop;
   end Read_MAVLink_Inputs;

   --  The requests a ground station's messages made, in their order: a
   --  disarm, the mode overrides, the home position, and a reboot once the
   --  replies have left.
   procedure Serve_MAVLink_Requests (R : Adaflight.MAVLink_Commands.Requests) is
      Asked : Adaflight.Arming.Outputs;
   begin
      for I in 1 .. R.Count loop
         declare
            Q : Adaflight.MAVLink_Commands.Request renames R.List (I);
         begin
            case Q.Kind is
               when Adaflight.MAVLink_Commands.Disarm =>
                  Adaflight.STM32.Pilot.Disarm (Adaflight.Arming.Serial_Command, Adaflight.STM32.Time.Micros, Asked);
                  Apply (Asked);
               when Adaflight.MAVLink_Commands.Clear_Overrides =>
                  Adaflight.STM32.Pilot.Clear_Mode_Overrides;
               when Adaflight.MAVLink_Commands.Set_Override =>
                  Adaflight.STM32.Pilot.Set_Mode_Override (Q.Box, True);
               when Adaflight.MAVLink_Commands.Reset_Home =>
                  Adaflight.STM32.GPS.Reset_Home;
               when Adaflight.MAVLink_Commands.Set_Home =>
                  Adaflight.STM32.GPS.Set_Home (Q.Latitude, Q.Longitude, Q.Altitude_Cm);
            end case;
         end;
      end loop;
      if Adaflight.MAVLink_Commands."/=" (R.Reboot, Adaflight.MAVLink_Commands.None) then
         Adaflight.STM32.MAVLink.Finish_Transmit;
         Adaflight.STM32.Motors.Shutdown;
         if Adaflight.MAVLink_Commands."=" (R.Reboot, Adaflight.MAVLink_Commands.Bootloader) then
            Adaflight.STM32.MCU.Reset_To_Bootloader;
         end if;
         Reset;
      end if;
   end Serve_MAVLink_Requests;

   --  What the dashboard's pages read, and whether the menu holds the
   --  display.
   function Dashboard_Readings return Adaflight.Dashboard.Readings is
      package DB renames Adaflight.Dashboard;
      use type Adaflight.Battery.Voltage_Source;
      use type Adaflight.Battery.Current_Source;
      G       : constant Adaflight.STM32.GPS.Readings := Adaflight.STM32.GPS.Current;
      GPS_Log : constant Adaflight.STM32.GPS.Link_Record := Adaflight.STM32.GPS.Link_Trace;
      PID_Idx : constant Natural := Natural'Min (Config.Pid_Profiles'Last, Natural (Config.System_Config.Pid_Profile_Index));
      Rate_Idx : constant Natural :=
        Natural'Min (Config.Control_Rate_Profiles'Last, Natural (Config.System_Config.Active_Rate_Profile));
      Rates   : Adaflight.Config_Groups.Control_Rate_Config_Record renames Config.Control_Rate_Profiles (Rate_Idx);
      Field   : constant Adaflight.Vectors.Vector3 := Adaflight.STM32.Compass.Field;
      Working : Boolean;
      Full    : Boolean;
      Log     : Integer_32;
      R       : DB.Readings;

      function Text (S : String) return DB.Identity is
         I : DB.Identity;
      begin
         I.Length := Natural'Min (I.Data'Length, S'Length);
         I.Data (1 .. I.Length) := S (S'First .. S'First + I.Length - 1);
         return I;
      end Text;

      function Held (V : Float) return Float is (Float'Max (-1.0e6, Float'Min (1.0e6, V)));
   begin
      R.Grabbed := Adaflight.STM32.Menu.OLED_Grabbed;
      R.Armed := Adaflight.STM32.Pilot.Armed;
      R.Phase := Adaflight.STM32.Radio.Failsafe_Phase;
      R.Rx_Signal := Adaflight.STM32.Radio.Receiving;
      R.Rx_Valid := Adaflight.STM32.Radio.Flight_Channels_Valid;
      R.GPS_Enabled := (Runtime_Features and Adaflight.Config_Fix.Feature_GPS) /= 0;
      R.Acc_On := Gyro_Report.Acc_Found;
      R.Gyro_On := Selection.Found;
      R.Mag_On := Adaflight.STM32.Compass.Detected;
      R.Channel_Count := Natural'Min (DB.Max_Channels, Adaflight.STM32.Radio.Channel_Count);
      for I in 0 .. R.Channel_Count - 1 loop
         R.Channels (I) := Held (Adaflight.STM32.Radio.Channel (Adaflight.Receiver.Channel (I)));
      end loop;
      R.PID_Index := Unsigned_8 (PID_Idx);
      R.Rate_Index := Unsigned_8 (Rate_Idx);
      for A in 0 .. 2 loop
         R.P_Gains (A) := Config.Pid_Profiles (PID_Idx).Pid (A).P;
         R.I_Gains (A) := Config.Pid_Profiles (PID_Idx).Pid (A).I;
         R.D_Gains (A) := Config.Pid_Profiles (PID_Idx).Pid (A).D;
         R.RC_Rates (A) := Rates.Rc_Rates (A);
         R.Super_Rates (A) := Rates.Rates (A);
         R.Expos (A) := Rates.Rc_Expo (A);
      end loop;
      R.Satellites := G.Satellites;
      R.Fix := G.Fix;
      R.Latitude := G.Latitude;
      R.Longitude := G.Longitude;
      R.Ground_Speed := G.Ground_Speed;
      R.Ground_Course := G.Ground_Course;
      R.Packets := GPS_Log.Trace.Packets;
      R.Sat_Info_Count := GPS_Log.Trace.Sat_Reports;
      R.Errors := GPS_Log.Trace.Errors;
      R.Timeouts := GPS_Log.Timeouts;
      R.Nav_Interval_Ms := GPS_Log.Interval_Ms;
      for I in GPS_Log.Trace.Log'Range loop
         R.Log (I + 1) := Character'Val (GPS_Log.Trace.Log (I));
      end loop;
      for I in R.Signals'Range loop
         R.Signals (I) := Adaflight.STM32.GPS.Satellite (I).Cno;
      end loop;
      R.Voltage_Meter := Bat_Settings.Voltage_Meter /= Adaflight.Battery.None;
      R.Current_Meter := Bat_Settings.Current_Meter /= Adaflight.Battery.None;
      R.Voltage := Unsigned_16 (Natural'Min (65_535, Bat.Voltage.Display_Filtered));
      R.Cells := Unsigned_8 (Natural'Min (255, Bat.Cells));
      R.Percentage := Unsigned_8 (Adaflight.Battery.Percentage_Remaining (Bat, Bat_Settings));
      R.Amperage := Integer_32'Max (-2 ** 31, Integer_32'Min (2 ** 31 - 1, Integer_32 (Bat.Current.Amperage)));
      R.MAh_Drawn := Adaflight.Battery.mAh_Drawn (Bat);
      R.Acc := (Held (Acc_State.Acc.X), Held (Acc_State.Acc.Y), Held (Acc_State.Acc.Z));
      R.Gyro := (Held (Gyro_State.Filtered (Adaflight.Axes.Roll)), Held (Gyro_State.Filtered (Adaflight.Axes.Pitch)),
                 Held (Gyro_State.Filtered (Adaflight.Axes.Yaw)));
      R.Mag := (Held (Field.X), Held (Field.Y), Held (Field.Z));
      R.Roll := Integer_16 (Att_State.Euler.Roll);
      R.Pitch := Integer_16 (Att_State.Euler.Pitch);
      R.Yaw := Integer_16 (Att_State.Euler.Yaw);
      for Id in Scheduler.Task_Id loop
         declare
            Info : constant Scheduler.Task_Info := Scheduler.Info (Sched, Id);
         begin
            R.Tasks (Id) :=
              (Enabled => Info.Enabled, Number => Adaflight.Dashboard.Task_Number (Scheduler.Build_Number (Sched, Id)),
               Max_Exec_Us => Info.Max_Exec_Us, Average_Exec_10th => Info.Average_Exec_10th,
               Max_Load_10th => Info.Max_Load_10th, Average_Load_10th => Info.Average_Load_10th);
         end;
      end loop;
      Adaflight.STM32.Blackbox.Device_State (Working, Full, Log);
      R.Blackbox_Working := Working;
      R.Blackbox_Device := Config.Blackbox_Config.Device;
      R.Log_File := Integer_8 (Integer_32'Max (-128, Integer_32'Min (127, Log)));
      for I in R.Debug_Values_In'Range loop
         R.Debug_Values_In (I) := Adaflight.STM32.Debug_Values.State.Data (I);
      end loop;
      R.Firmware := Text ("Adaflight");
      R.Version := Text (Version_Text);
      R.Revision := Text ("0000000");
      R.Target := Text (Adaflight.Board.MCU_Name);
      return R;
   end Dashboard_Readings;

   --  A build with MAVLink telemetry and the flight plan runs the mission
   --  protocol behind the command dispatch. A function, so that a build
   --  without it folds its uses and leaves the protocol out.
   function Mission_Built return Boolean is (Adaflight.Build_Features.MAVLink_Telemetry and then Plan_Built);

   --  What the mission protocol reads now: the executor, the autopilot
   --  mode, the home, and the plan's hold radius and speed limit.
   function Mission_Inputs return Adaflight.MAVLink_Mission.Inputs is
      package Nav renames Adaflight.Flight_Plan_Nav;
      use type Nav.Nav_State;
      G   : constant Adaflight.STM32.GPS.Readings := Adaflight.STM32.GPS.Current;
      Set : constant Nav.Settings := Plan_Settings;
   begin
      return
        (Executor         =>
           (Active        => Plan_Nav.Active,
            Injected      => Nav.Is_Injected_Plan_Active (Plan_Nav),
            Current_Index => Plan_Nav.Current_Index,
            Complete      => Plan_Nav.Mode = Nav.Complete),
         Autopilot_Mode   => Adaflight.STM32.Pilot.Flight_Modes (Adaflight.Arming.Autopilot_Mode),
         Home_Fix         => G.Fix_Home,
         Home_Altitude_Cm => G.Home.Alt_Cm,
         Radius           => Set.Radius,
         Max_Speed        => Set.Max_Speed,
         Now_Ms           => Adaflight.STM32.Time.Millis);
   end Mission_Inputs;

   --  A message the command dispatch left to the mission protocol. A
   --  set-current request goes to the executor before its answer is
   --  built, a changed plan goes into the configuration, and an upload's
   --  end or a cleared plan is written, read back and confirmed with a beep
   --  before the acknowledgement leaves.
   procedure Mission_Message (Msg : Adaflight.MAVLink.Message) is
      package Nav renames Adaflight.Flight_Plan_Nav;
      use type Adaflight.Flight_Plan.Plan;
      Now_Us         : constant Unsigned_32 := Adaflight.STM32.Time.Micros;
      Stored         : constant Adaflight.Flight_Plan.Plan :=
        Adaflight.Config_Runtime.Flight_Plan_Of (Config.Flight_Plan_Config);
      Plan           : Adaflight.Flight_Plan.Plan := Stored;
      O              : Adaflight.MAVLink_Mission.Output;
      Seq            : Interfaces.Unsigned_8 := Adaflight.STM32.MAVLink.Sequence;
      Handled        : Boolean;
      Accepted       : Boolean;
      Calls          : Nav.Executor_Output;
   begin
      Adaflight.MAVLink_Mission.Handle (Mission_State, Plan, Msg, Mission_Inputs, Seq, O, Handled);
      if not Handled then
         return;
      end if;
      if O.Set_Current then
         Nav.Set_Current_Index
           (Plan_Nav, Navigator, Plan, Plan_Leg_Inputs (Now_Us), Plan_Settings, Calls, O.Set_Current_Index,
            Accepted);
         Apply_Plan_Calls (Calls, Now_Us);
         Adaflight.MAVLink_Mission.Complete_Set_Current (Mission_State, Plan, Accepted, Mission_Inputs, Seq, O);
      end if;
      if Plan /= Stored then
         Config.Flight_Plan_Config := Adaflight.Config_Runtime.Flight_Plan_Group_Of (Plan);
      end if;
      if O.Save_Config then
         Save_And_Notify;
      end if;
      Adaflight.STM32.MAVLink.Send (O.Data (1 .. O.Length), Seq);
   end Mission_Message;

   procedure Send_MAVLink_Streams is new Adaflight.STM32.MAVLink.Send_Streams (Read_MAVLink_Inputs);

   --  A telemetry pass with the mission protocol. A session of it starts
   --  when the telemetry starts on its port. The drain goes in steps: each
   --  step's requests are served before the message that ended it reaches
   --  the mission protocol, so that message reads a home set just before
   --  it. A reboot the drain accepted follows it, then the mission's
   --  timeouts and reports, then the streams.
   procedure Run_MAVLink_Mission is
      Started : Boolean;
      Any     : Boolean;
   begin
      Adaflight.STM32.MAVLink.Take_Started (Started);
      if Started then
         Adaflight.MAVLink_Mission.Start_Session (Mission_State);
         Mission_Listening := True;
      end if;
      if not Adaflight.STM32.MAVLink.Running then
         return;
      end if;
      Adaflight.STM32.MAVLink.Take_Input (Any);
      if Any then
         declare
            Requests : Adaflight.MAVLink_Commands.Requests;
            Other    : Boolean;
            Msg      : Adaflight.MAVLink.Message;
         begin
            Adaflight.STM32.MAVLink.Begin_Drain;
            loop
               Adaflight.STM32.MAVLink.Drain_Step
                 ((Armed  => Adaflight.STM32.Pilot.Armed, GPS_Fix => Adaflight.STM32.GPS.Current.Fix,
                   Now_Us => Adaflight.STM32.Time.Micros, Now_Ms => Adaflight.STM32.Time.Millis),
                  Requests, Other, Msg);
               Serve_MAVLink_Requests (Requests);
               exit when not Other;
               Mission_Message (Msg);
            end loop;
            Adaflight.STM32.MAVLink.End_Drain (Requests);
            Serve_MAVLink_Requests (Requests);
         end;
      end if;
      declare
         Stored : constant Adaflight.Flight_Plan.Plan :=
           Adaflight.Config_Runtime.Flight_Plan_Of (Config.Flight_Plan_Config);
         O      : Adaflight.MAVLink_Mission.Output;
         Seq    : Interfaces.Unsigned_8 := Adaflight.STM32.MAVLink.Sequence;
      begin
         Adaflight.MAVLink_Mission.Update (Mission_State, Stored, Mission_Inputs, Seq, O);
         Adaflight.STM32.MAVLink.Send (O.Data (1 .. O.Length), Seq);
      end;
      Send_MAVLink_Streams (Adaflight.STM32.Time.Micros, Adaflight.STM32.Time.Millis, Adaflight.STM32.Pilot.Disabled);
   end Run_MAVLink_Mission;

   --  A telemetry pass without the mission protocol: the ground station's
   --  messages when it sent any, the stream pass, then the requests those
   --  messages made.
   procedure Run_MAVLink is
      Any : Boolean;
   begin
      Adaflight.STM32.MAVLink.Take_Input (Any);
      if Any then
         declare
            Requests : Adaflight.MAVLink_Commands.Requests;
         begin
            Adaflight.STM32.MAVLink.Run
              ((Armed  => Adaflight.STM32.Pilot.Armed, GPS_Fix => Adaflight.STM32.GPS.Current.Fix,
                Now_Us => Adaflight.STM32.Time.Micros, Now_Ms => Adaflight.STM32.Time.Millis),
               Requests);
            Send_MAVLink_Streams
              (Adaflight.STM32.Time.Micros, Adaflight.STM32.Time.Millis, Adaflight.STM32.Pilot.Disabled);
            Serve_MAVLink_Requests (Requests);
         end;
      else
         Send_MAVLink_Streams
           (Adaflight.STM32.Time.Micros, Adaflight.STM32.Time.Millis, Adaflight.STM32.Pilot.Disabled);
      end if;
   end Run_MAVLink;

   --  What the LTM stream reads: the attitude, the flight modes, the arming
   --  and the failsafe, the battery, the signal, the GPS solution with its
   --  home, and the estimated altitude.
   --  What the FrSky hub telemetry reads: the clocks, the accelerometer, the
   --  combined ESC reading, the GPS, the battery, and the altitude estimate
   --  with its climb rate and the heading.
   function FrSky_Hub_Inputs return Adaflight.FrSky_Hub_Telemetry.Inputs is
      package FH renames Adaflight.FrSky_Hub_Telemetry;
      G     : constant Adaflight.STM32.GPS.Readings := Adaflight.STM32.GPS.Current;
      Volts : constant Natural := Natural'Min (65_535, Bat.Voltage.Display_Filtered);
      ESC   : Adaflight.ESC_Sensor.Reading;
      function Held (V : Float) return FH.Acceleration is (Float'Max (-1.0e6, Float'Min (1.0e6, V)));
      function Wide (V : Long_Integer) return Integer_32 is
        (Integer_32 (Long_Integer'Max (-2 ** 31, Long_Integer'Min (2 ** 31 - 1, V))));
   begin
      Adaflight.STM32.ESC_Sensor.Combined (Adaflight.STM32.Control.Motor_Count, ESC);
      return
        (Now_Us              => Adaflight.STM32.Time.Micros,
         Now_Ms              => Adaflight.STM32.Time.Millis,
         Acc_X               => Held (Acc_State.Acc.X),
         Acc_Y               => Held (Acc_State.Acc.Y),
         Acc_Z               => Held (Acc_State.Acc.Z),
         ESC_Valid           => Adaflight.STM32.ESC_Sensor.Feature_On,
         ESC_Rpm             => ESC.Rpm,
         ESC_Temperature     => ESC.Temperature,
         Fix                 => G.Fix,
         Lat                 => Integer_32'Max (-(2 ** 31 - 1), G.Latitude),
         Lon                 => Integer_32'Max (-(2 ** 31 - 1), G.Longitude),
         Alt_Cm              => G.Altitude_Cm,
         Ground_Speed        => G.Ground_Speed,
         Num_Sat             => G.Satellites,
         Pdop                => G.PDOP,
         Voltage_Configured  => Adaflight.Battery."/=" (Bat_Settings.Voltage_Meter, Adaflight.Battery.None),
         Amperage_Configured => Adaflight.Battery."/=" (Bat_Settings.Current_Meter, Adaflight.Battery.None),
         Cell_Count          => Unsigned_8 (Natural'Min (255, Bat.Cells)),
         Voltage_Cv          => Unsigned_16 (Volts),
         Amperage_Ca         => Wide (Long_Integer (Bat.Current.Amperage)),
         Capacity            => Unsigned_16 (Natural'Min (65_535, Bat_Settings.Capacity_mAh)),
         Percent             => Unsigned_8 (Adaflight.Battery.Percentage_Remaining (Bat, Bat_Settings)),
         Mah_Drawn           => Wide (Long_Integer (Adaflight.Battery.mAh_Drawn (Bat))),
         Vario_Cms           => Estimated_Vario,
         Altitude_Cm         => Estimated_Altitude_Cm,
         Yaw                 => Integer_16 (Att_State.Euler.Yaw));
   end FrSky_Hub_Inputs;

   --  What the EX Bus telemetry reads: the battery, the altitude estimate
   --  and its climb rate, the attitude, the GPS with its home, the
   --  accelerometer, the ESC sensor's readings of the mixer's motors, and
   --  the debug values.
   function Jeti_Inputs return Adaflight.Jeti_Telemetry.Inputs is
      package JT renames Adaflight.Jeti_Telemetry;
      G      : constant Adaflight.STM32.GPS.Readings := Adaflight.STM32.GPS.Current;
      Volts  : constant Natural := Natural'Min (65_535, Bat.Voltage.Display_Filtered);
      Motors : constant Natural := Natural'Min (JT.Max_Motors, Adaflight.STM32.Control.Motor_Count);
      Inp    : JT.Inputs;
      function Held (V : Float) return JT.Acc_Reading is (Float'Max (-1.0e6, Float'Min (1.0e6, V)));
      function Wide (V : Long_Integer) return Integer_32 is
        (Integer_32 (Long_Integer'Max (-2 ** 31, Long_Integer'Min (2 ** 31 - 1, V))));
   begin
      Inp.Legacy_Voltage := Unsigned_16 ((Volts + 5) / 10);
      Inp.Pack_Voltage := Unsigned_16 (Volts);
      Inp.Amperage := Wide (Long_Integer (Bat.Current.Amperage));
      Inp.Altitude_Cm := Estimated_Altitude_Cm;
      Inp.MAh_Drawn := Wide (Long_Integer (Adaflight.Battery.mAh_Drawn (Bat)));
      Inp.Vario := Estimated_Vario;
      Inp.Roll := Integer_16 (Att_State.Euler.Roll);
      Inp.Pitch := Integer_16 (Att_State.Euler.Pitch);
      Inp.Yaw := Integer_16 (Att_State.Euler.Yaw);
      Inp.Satellites := G.Satellites;
      Inp.Longitude := G.Longitude;
      Inp.Latitude := G.Latitude;
      Inp.Ground_Speed := G.Ground_Speed;
      Inp.Home_Distance := G.Distance_To_Home_M;
      Inp.Home_Direction := G.Direction_To_Home;
      Inp.Ground_Course := G.Ground_Course;
      Inp.GPS_Altitude_Cm := G.Altitude_Cm;
      Inp.GPS_Sensor := G.Present;
      Inp.Acc_ADC := (Held (Acc_State.Acc.X), Held (Acc_State.Acc.Y), Held (Acc_State.Acc.Z));
      Inp.One_G := Positive'Max (1, Natural'Min (65_535, Gyro_Report.One_G));
      Inp.Motor_Count := Motors;
      Inp.Debug := JT.Debug_Values (Adaflight.STM32.Debug_Values.State.Data);
      for M in 0 .. Motors - 1 loop
         declare
            R : constant Adaflight.ESC_Sensor.Reading := Adaflight.STM32.ESC_Sensor.Motor_Reading (M);
         begin
            Inp.Rpm (M) := Natural'Max (0, Integer (R.Rpm));
            Inp.Data_Age (M) := R.Data_Age;
         end;
      end loop;
      Inp.Erpm_To_Hz := Float'Max (0.0, Float'Min (100.0, Adaflight.STM32.ESC_Sensor.Erpm_Factor));
      return Inp;
   end Jeti_Inputs;

   --  The SRXL telemetry's readings: the pack and cell voltage, the core
   --  temperature, the combined ESC reading, the DShot average RPM, the
   --  battery's current and the GPS.
   function SRXL_Inputs return Adaflight.SRXL_Telemetry.Inputs is
      package ST renames Adaflight.SRXL_Telemetry;
      G     : constant Adaflight.STM32.GPS.Readings := Adaflight.STM32.GPS.Current;
      Volts : constant Natural := Natural'Min (65_535, Bat.Voltage.Display_Filtered);
      ESC   : Adaflight.ESC_Sensor.Reading;
      Inp   : ST.Inputs;
      function Wide (V : Long_Integer) return Integer_32 is
        (Integer_32 (Long_Integer'Max (-2 ** 31, Long_Integer'Min (2 ** 31 - 1, V))));
      function Held (V : Integer_32) return ST.Coordinate is (Integer_32'Max (-(2 ** 31 - 1), V));
   begin
      Adaflight.STM32.ESC_Sensor.Combined (Adaflight.STM32.Control.Motor_Count, ESC);
      Inp.Now_Us := Adaflight.STM32.Time.Micros;
      Inp.Menu_On_Display := Adaflight.Build_Features.Menus and then Adaflight.STM32.Menu.On_SRXL;
      Inp.Voltage_Cv := Unsigned_16 (Volts);
      Inp.Cell_Cv := (if Bat.Cells > 0 then Unsigned_16 (Volts / Bat.Cells) else 0);
      Inp.Core_Temperature := Internal.Core_Temperature;
      Inp.ESC_Valid := Adaflight.STM32.ESC_Sensor.Feature_On;
      Inp.ESC_Rpm := ESC.Rpm;
      Inp.Dshot_Telemetry := Adaflight.STM32.Motors.Telemetry_On;
      Inp.Dshot_Rpm := Float'Min (1.6e7, Float (Adaflight.STM32.DShot_Output.Rpm_Average));
      Inp.Amperage_Ca := Wide (Long_Integer (Bat.Current.Amperage));
      Inp.Mah_Drawn := Wide (Long_Integer (Adaflight.Battery.mAh_Drawn (Bat)));
      Inp.Fix := G.Fix;
      Inp.Num_Sat := G.Satellites;
      Inp.Lat := Held (G.Latitude);
      Inp.Lon := Held (G.Longitude);
      Inp.Alt_Cm := G.Altitude_Cm;
      Inp.Ground_Speed := G.Ground_Speed;
      Inp.Ground_Course := G.Ground_Course;
      Inp.Pdop := G.PDOP;
      return Inp;
   end SRXL_Inputs;

   --  What the Ghost telemetry reads: the battery, the arming, the GPS with
   --  its home, the altitude estimate and the attitude's heading.
   function GHST_Inputs return Adaflight.GHST_Telemetry.Inputs is
      G     : constant Adaflight.STM32.GPS.Readings := Adaflight.STM32.GPS.Current;
      Volts : constant Natural := Natural'Min (65_535, Bat.Voltage.Display_Filtered);
      function Wide (V : Long_Integer) return Integer_32 is
        (Integer_32 (Long_Integer'Max (-2 ** 31, Long_Integer'Min (2 ** 31 - 1, V))));
   begin
      return
        (Now_Us         => Adaflight.STM32.Time.Micros,
         Voltage_Cv     => Unsigned_16 (Volts),
         Cell_Cv        => (if Bat.Cells > 0 then Unsigned_16 (Volts / Bat.Cells) else 0),
         Amperage_Ca    => Wide (Long_Integer (Bat.Current.Amperage)),
         Mah_Drawn      => Wide (Long_Integer (Adaflight.Battery.mAh_Drawn (Bat))),
         Armed          => Adaflight.STM32.Pilot.Armed,
         Lat            => G.Latitude,
         Lon            => G.Longitude,
         Alt_Cm         => G.Altitude_Cm,
         Fix            => G.Fix,
         Fix_Home       => G.Fix_Home,
         Ground_Speed   => G.Ground_Speed,
         Ground_Course  => G.Ground_Course,
         Num_Sat        => G.Satellites,
         Distance_Home  => G.Distance_To_Home_M,
         Direction_Home => G.Direction_To_Home,
         Altitude_Cm    => Estimated_Altitude_Cm,
         Yaw            => Integer_16 (Att_State.Euler.Yaw));
   end GHST_Inputs;

   --  What the iBus telemetry reads: the battery, the arming, the throttle
   --  and the modes, the accelerometer, the attitude, the barometer, the
   --  climb rate, the GPS and the gyro's temperature.
   function IBus_Inputs return Adaflight.IBus_Telemetry.Inputs is
      package IB renames Adaflight.IBus_Telemetry;
      M     : constant Adaflight.Arming.Mode_Set := Adaflight.STM32.Pilot.Flight_Modes;
      G     : constant Adaflight.STM32.GPS.Readings := Adaflight.STM32.GPS.Current;
      Volts : constant Natural := Natural'Min (65_535, Bat.Voltage.Display_Filtered);
      function Held (V : Float) return IB.Acceleration is (Float'Max (-1.0e6, Float'Min (1.0e6, V)));
      function Wide (V : Long_Integer) return Integer_32 is
        (Integer_32 (Long_Integer'Max (-2 ** 31, Long_Integer'Min (2 ** 31 - 1, V))));
   begin
      return
        (Voltage_Cv       => Unsigned_16 (Volts),
         Cell_Cv          => (if Bat.Cells > 0 then Unsigned_16 (Volts / Bat.Cells) else 0),
         Amperage_Ca      => Wide (Long_Integer (Bat.Current.Amperage)),
         Capacity         => Unsigned_16 (Natural'Min (65_535, Bat_Settings.Capacity_mAh)),
         Percent          => Unsigned_8 (Adaflight.Battery.Percentage_Remaining (Bat, Bat_Settings)),
         Mah_Drawn        => Wide (Long_Integer (Adaflight.Battery.mAh_Drawn (Bat))),
         Armed            => Adaflight.STM32.Pilot.Armed,
         Throttle_Low     => Adaflight.STM32.Pilot.Throttle_Low (Flight_Channels),
         Motor_Stop       => (Runtime_Features and Adaflight.Config_Fix.Feature_Motor_Stop) /= 0,
         Throttle         => Float'Max (0.0, Float'Min (32_767.0, Adaflight.STM32.Pilot.Throttle_Command)),
         Angle_Like       =>
           M (Adaflight.Arming.Angle_Mode) or else M (Adaflight.Arming.Alt_Hold_Mode)
           or else M (Adaflight.Arming.Pos_Hold_Mode),
         Passthru         => M (Adaflight.Arming.Passthru_Mode),
         Headfree_Or_Mag  => M (Adaflight.Arming.Mag_Mode) or else M (Adaflight.Arming.Headfree_Mode),
         Horizon          => M (Adaflight.Arming.Horizon_Mode),
         Failsafe         => M (Adaflight.Arming.Failsafe_Mode),
         Acc_X            => Held (Acc_State.Acc.X),
         Acc_Y            => Held (Acc_State.Acc.Y),
         Acc_Z            => Held (Acc_State.Acc.Z),
         Roll             => Integer_16 (Att_State.Euler.Roll),
         Pitch            => Integer_16 (Att_State.Euler.Pitch),
         Yaw              => Integer_16 (Att_State.Euler.Yaw),
         Baro_Present     => Adaflight.STM32.Baro.Detected,
         Baro_Temperature => Adaflight.STM32.Baro.Temperature_Centi,
         Baro_Pressure    => Adaflight.STM32.Baro.Pressure,
         Baro_Altitude    => Float'Max (-1.0e7, Float'Min (1.0e7, Adaflight.STM32.Baro.Altitude_Cm)),
         Vario_Cms        => Estimated_Vario,
         GPS_Present      => G.Present,
         Fix              => G.Fix,
         Num_Sat          => G.Satellites,
         Ground_Speed     => G.Ground_Speed,
         Ground_Course    => G.Ground_Course,
         Lat              => G.Latitude,
         Lon              => G.Longitude,
         Alt_Cm           => G.Altitude_Cm,
         Distance_Home    => G.Distance_To_Home_M,
         Gyro_Temperature => Adaflight.STM32.Gyro.Temperature,
         others           => <>);
   end IBus_Inputs;

   --  The SmartPort value tables: the sensors the configuration leaves
   --  enabled, the battery meters configured, the accelerometer, the
   --  barometer and the GPS feature.
   function SmartPort_Build return Adaflight.SmartPort_Telemetry.Build_Inputs is
      package SP renames Adaflight.SmartPort_Telemetry;
      B        : SP.Build_Inputs;
      Disabled : constant Unsigned_32 := Config.Telemetry_Config.Disabled_Sensors;
   begin
      for Se in SP.Sensor loop
         B.Enabled (Se) := (Disabled / 2 ** SP.Sensor'Pos (Se)) mod 2 = 0;
      end loop;
      B.Voltage_Configured := Adaflight.Battery."/=" (Bat_Settings.Voltage_Meter, Adaflight.Battery.None);
      B.Amperage_Configured := Adaflight.Battery."/=" (Bat_Settings.Current_Meter, Adaflight.Battery.None);
      B.Acc_Present := Gyro_Report.Acc_Found;
      B.Baro_Present := Adaflight.STM32.Baro.Detected;
      B.GPS_Feature := (Runtime_Features and Adaflight.Config_Fix.Feature_GPS) /= 0;
      return B;
   end SmartPort_Build;

   --  What the SmartPort telemetry reads: the battery, the altitude and its
   --  climb rate, the attitude, the accelerometer with its scale, the arming
   --  and the modes, the GPS, the ESC readings with the motors' pole count,
   --  and the current profiles' gains and rates.
   function SmartPort_Inputs return Adaflight.SmartPort_Telemetry.Inputs is
      package SP renames Adaflight.SmartPort_Telemetry;
      M        : constant Adaflight.Arming.Mode_Set := Adaflight.STM32.Pilot.Flight_Modes;
      G        : constant Adaflight.STM32.GPS.Readings := Adaflight.STM32.GPS.Current;
      Disabled : constant Adaflight.Arming.Disable_Set := Adaflight.STM32.Pilot.Disabled;
      Volts    : constant Natural := Natural'Min (65_535, Bat.Voltage.Display_Filtered);
      Motors   : constant SP.Motor_Count := Natural'Min (SP.Max_Motors, Adaflight.STM32.Control.Motor_Count);
      ESC_On   : constant Boolean := Adaflight.STM32.ESC_Sensor.Feature_On;
      PID      : Adaflight.Config_Groups.Pidf_Record_List_5 renames
        Config.Pid_Profiles (Natural'Min (3, Natural (Config.System_Config.Pid_Profile_Index))).Pid;
      Rates    : Adaflight.Config_Groups.Bytes_3 renames
        Config.Control_Rate_Profiles
          (Natural'Min (Config.Control_Rate_Profiles'Last, Natural (Config.System_Config.Active_Rate_Profile))).Rates;
      Inp      : SP.Inputs;
      function Held (V : Float) return SP.Acceleration is (Float'Max (-1.0e6, Float'Min (1.0e6, V)));
      function Wide (V : Long_Integer) return Integer_32 is
        (Integer_32 (Long_Integer'Max (-2 ** 31, Long_Integer'Min (2 ** 31 - 1, V))));
   begin
      Inp.Report_Cell_Voltage := Config.Telemetry_Config.Report_Cell_Voltage /= 0;
      Inp.Pid_Values := Config.Telemetry_Config.Pid_Values_As_Telemetry /= 0;
      Inp.Voltage_Cv := Unsigned_16 (Volts);
      Inp.Cell_Voltage_Cv := (if Bat.Cells > 0 then Unsigned_16 (Volts / Bat.Cells) else 0);
      Inp.Amperage_Ca := Wide (Long_Integer (Bat.Current.Amperage));
      Inp.Capacity_Set := Bat_Settings.Capacity_mAh > 0;
      Inp.Percent_Remaining := Unsigned_8 (Adaflight.Battery.Percentage_Remaining (Bat, Bat_Settings));
      Inp.Mah_Drawn := Wide (Long_Integer (Adaflight.Battery.mAh_Drawn (Bat)));
      Inp.Altitude_Cm := Estimated_Altitude_Cm;
      Inp.Vario_Cms := Estimated_Vario;
      Inp.Yaw := Integer_16 (Att_State.Euler.Yaw);
      Inp.Pitch := Integer_16 (Att_State.Euler.Pitch);
      Inp.Roll := Integer_16 (Att_State.Euler.Roll);
      Inp.Acc_X := Held (Acc_State.Acc.X);
      Inp.Acc_Y := Held (Acc_State.Acc.Y);
      Inp.Acc_Z := Held (Acc_State.Acc.Z);
      Inp.Acc_1G_Rec := Float'Max (0.0, Float'Min (1.0, Acc_State.One_G_Reciprocal));
      Inp.Arming_Disabled := (for some R in Adaflight.Arming.Disable_Reason => Disabled (R));
      Inp.Armed := Adaflight.STM32.Pilot.Armed;
      Inp.Angle_Like :=
        M (Adaflight.Arming.Angle_Mode) or else M (Adaflight.Arming.Alt_Hold_Mode)
        or else M (Adaflight.Arming.Pos_Hold_Mode);
      Inp.Horizon := M (Adaflight.Arming.Horizon_Mode);
      Inp.Passthru := M (Adaflight.Arming.Passthru_Mode);
      Inp.Mag := M (Adaflight.Arming.Mag_Mode);
      Inp.Headfree := M (Adaflight.Arming.Headfree_Mode);
      Inp.GPS_Present := G.Present;
      Inp.GPS_Feature := Adaflight.STM32.GPS.Enabled;
      Inp.Fix := G.Fix;
      Inp.Fix_Home := G.Fix_Home;
      Inp.Pdop := G.PDOP;
      Inp.Num_Sat := G.Satellites;
      Inp.Ground_Speed := G.Ground_Speed;
      Inp.Lat := G.Latitude;
      Inp.Lon := G.Longitude;
      Inp.Home_Distance_M := G.Distance_To_Home_M;
      Inp.GPS_Altitude_Cm := G.Altitude_Cm;
      Inp.Core_Temperature := Internal.Core_Temperature;
      for K in 0 .. Motors - 1 loop
         declare
            R : constant Adaflight.ESC_Sensor.Reading := Adaflight.STM32.ESC_Sensor.Motor_Reading (K);
         begin
            Inp.ESC (K) :=
              (Present => ESC_On, Voltage => R.Voltage, Current => R.Current, Temperature => R.Temperature,
               Rpm => R.Rpm);
         end;
      end loop;
      declare
         R : Adaflight.ESC_Sensor.Reading;
      begin
         Adaflight.STM32.ESC_Sensor.Combined (Motors, R);
         Inp.ESC_Combined :=
           (Present => ESC_On, Voltage => R.Voltage, Current => R.Current, Temperature => R.Temperature,
            Rpm => R.Rpm);
      end;
      Inp.Motors := Motors;
      Inp.Pole_Count := Config.Motor_Config.Motor_Pole_Count;
      Inp.P := (Roll => PID (0).P, Pitch => PID (1).P, Yaw => PID (2).P);
      Inp.I := (Roll => PID (0).I, Pitch => PID (1).I, Yaw => PID (2).I);
      Inp.D := (Roll => PID (0).D, Pitch => PID (1).D, Yaw => PID (2).D);
      Inp.Rates := (Roll => Rates (0), Pitch => Rates (1), Yaw => Rates (2));
      return Inp;
   end SmartPort_Inputs;

   --  What the HoTT link's messages read: the battery with its voltage in
   --  tenths of a volt, the altitude and the GPS with its way home.
   function HoTT_Inputs return Adaflight.HoTT_Telemetry.Inputs is
      package H renames Adaflight.HoTT_Telemetry;
      G : constant Adaflight.STM32.GPS.Readings := Adaflight.STM32.GPS.Current;

      function State_Of (S : Adaflight.Battery.Battery_State) return H.Battery_State is
        (case S is
            when Adaflight.Battery.OK          => H.OK,
            when Adaflight.Battery.Warning     => H.Warning,
            when Adaflight.Battery.Critical    => H.Critical,
            when Adaflight.Battery.Not_Present => H.Not_Present,
            when Adaflight.Battery.Init        => H.Init_State);
   begin
      return
        (Now_Us            => Adaflight.STM32.Time.Micros,
         Task_Period_Us    => Integer_32 (Sched.Tasks (Scheduler.Telemetry).Period),
         In_Menu           => Adaflight.STM32.Menu.Open,
         Now_Ms            => Adaflight.STM32.Time.Millis,
         Voltage_Dv        => Unsigned_16 (Natural'Min (65_535, (Bat.Voltage.Display_Filtered + 5) / 10)),
         Voltage_State     => State_Of (Bat.Voltage_State),
         Consumption_State => State_Of (Bat.Consumption_State),
         Amperage_Ca       => Integer_32'Max (-2 ** 31, Integer_32'Min (2 ** 31 - 1, Integer_32 (Bat.Current.Amperage))),
         Mah_Drawn         => Adaflight.Battery.mAh_Drawn (Bat),
         Altitude_Cm       => Estimated_Altitude_Cm,
         Vario_Cms         => Estimated_Vario,
         Fix               => G.Fix,
         Num_Sat           => G.Satellites,
         Lat               => G.Latitude,
         Lon               => G.Longitude,
         Ground_Speed      => G.Ground_Speed,
         Distance_Home     => G.Distance_To_Home_M,
         Direction_Home    => G.Direction_To_Home);
   end HoTT_Inputs;

   function LTM_Inputs return Adaflight.LTM_Telemetry.Inputs is
      M : constant Adaflight.Arming.Mode_Set := Adaflight.STM32.Pilot.Flight_Modes;
      G : constant Adaflight.STM32.GPS.Readings := Adaflight.STM32.GPS.Current;
   begin
      return
        (Pitch         => Integer_16 (Att_State.Euler.Pitch),
         Roll          => Integer_16 (Att_State.Euler.Roll),
         Yaw           => Integer_16 (Att_State.Euler.Yaw),
         Passthru      => M (Adaflight.Arming.Passthru_Mode),
         Headfree      => M (Adaflight.Arming.Headfree_Mode),
         Angle         => M (Adaflight.Arming.Angle_Mode),
         Horizon       => M (Adaflight.Arming.Horizon_Mode),
         Rescue        => M (Adaflight.Arming.GPS_Rescue_Mode),
         Position_Hold => M (Adaflight.Arming.Pos_Hold_Mode),
         Altitude_Hold => M (Adaflight.Arming.Alt_Hold_Mode),
         Armed         => Adaflight.STM32.Pilot.Armed,
         Failsafe      => Adaflight.STM32.Radio.Failsafe_Active,
         Voltage_Cv    => Unsigned_16 (Natural'Min (65_535, Bat.Voltage.Display_Filtered)),
         Mah_Drawn     => Adaflight.Battery.mAh_Drawn (Bat),
         Rssi          => Adaflight.STM32.Radio.RSSI,
         GPS_Present   => G.Present,
         Fix           => G.Fix,
         Num_Sat       => G.Satellites,
         Lat           => G.Latitude,
         Lon           => G.Longitude,
         Ground_Speed  => G.Ground_Speed,
         Altitude_Cm   => Estimated_Altitude_Cm,
         Home_Lat      => G.Home.Lat,
         Home_Lon      => G.Home.Lon,
         Fix_Home      => G.Fix_Home);
   end LTM_Inputs;

   --  What a telemetry pass reads to choose its timed GPS frames.
   function Telemetry_Timed return Adaflight.CRSF_Telemetry.Timed_Inputs is
     ((Armed      => Adaflight.STM32.Pilot.Armed,
       Date_Valid => Adaflight.STM32.GPS.Time.Valid,
       Solution   => Adaflight.STM32.GPS.Solution_Ms));

   --  What the telemetry reads: the GPS solution with its accuracy and date,
   --  the barometer, the compass, the battery, the climb rate, the attitude,
   --  the flight state, the inertial sample and the craft name.
   function Telemetry_Sources return Adaflight.CRSF_Telemetry.Sources is
      Src      : Adaflight.CRSF_Telemetry.Sources;
      G        : constant Adaflight.STM32.GPS.Readings := Adaflight.STM32.GPS.Current;
      T        : constant Adaflight.GPS_Frames.Date_Time := Adaflight.STM32.GPS.Time;
      Volts    : constant Natural := Natural'Min (65_535, Bat.Voltage.Display_Filtered);
      Disabled : constant Adaflight.Arming.Disable_Set := Adaflight.STM32.Pilot.Disabled;
      Field    : constant Adaflight.Vectors.Vector3 := Adaflight.STM32.Compass.Field;
      function Held (V : Float) return Adaflight.CRSF_Telemetry.Mag_Field is
        (Float'Max (Adaflight.CRSF_Telemetry.Mag_Field'First, Float'Min (Adaflight.CRSF_Telemetry.Mag_Field'Last, V)));
   begin
      Src.GPS :=
        (Latitude            => G.Latitude,
         Longitude           => G.Longitude,
         Altitude_Cm         => G.Altitude_Cm,
         Ground_Speed        => G.Ground_Speed,
         Ground_Course       => G.Ground_Course,
         Satellites          => G.Satellites,
         Fix                 => G.Fix,
         Time                => G.Solution_Ms,
         Velocity_North      => G.Velocity.North,
         Velocity_East       => G.Velocity.East,
         Velocity_Down       => G.Velocity.Down,
         Horizontal_Accuracy => G.Accuracy.Horizontal,
         Vertical_Accuracy   => G.Accuracy.Vertical,
         Speed_Accuracy      => G.Accuracy.Speed,
         Heading_Accuracy    => G.Accuracy.Heading,
         HDOP                => G.HDOP,
         VDOP                => G.VDOP,
         Date_Valid          => T.Valid,
         Year                => T.Year,
         Month               => T.Month,
         Day                 => T.Day,
         Hour                => T.Hour,
         Minute              => T.Minute,
         Second              => T.Second,
         Millisecond         => T.Millis);
      Src.Baro :=
        (Pressure    => Adaflight.STM32.Baro.Pressure,
         Temperature => Adaflight.STM32.Baro.Temperature_Centi,
         Altitude_Cm =>
           Float'Max (Adaflight.CRSF_Telemetry.Baro_Altitude'First,
                      Float'Min (Adaflight.CRSF_Telemetry.Baro_Altitude'Last, Adaflight.STM32.Baro.Altitude_Cm)));
      Src.Mag := (X => Held (Field.X), Y => Held (Field.Y), Z => Held (Field.Z));
      Src.Battery :=
        (Legacy_Voltage      => Unsigned_16 ((Volts + 5) / 10),
         Cell_Voltage        => (if Bat.Cells > 0 then Unsigned_16 (Volts / Bat.Cells) else 0),
         Amperage            => Integer_32'Max (-2 ** 31, Integer_32'Min (2 ** 31 - 1, Integer_32 (Bat.Current.Amperage))),
         Drawn_Mah           => Integer_32'Max (0, Adaflight.Battery.mAh_Drawn (Bat)),
         Remaining_Percent   => Unsigned_8 (Adaflight.Battery.Percentage_Remaining (Bat, Bat_Settings)),
         Report_Cell_Voltage => Config.Telemetry_Config.Report_Cell_Voltage /= 0);
      Src.Vario := Estimated_Vario;
      Src.Attitude :=
        (Pitch => Integer_16 (Att_State.Euler.Pitch),
         Roll  => Integer_16 (Att_State.Euler.Roll),
         Yaw   => Integer_16 (Att_State.Euler.Yaw));
      Src.Flight :=
        (Mode_Flags            => Telemetry_Mode_Flags,
         Armed                 => Adaflight.STM32.Pilot.Armed,
         Failsafe_Switch       => Adaflight.STM32.Pilot.Box_Active (Adaflight.Modes.Failsafe),
         Rescue_Switch         => Adaflight.STM32.Pilot.Box_Active (Adaflight.Modes.GPS_Rescue),
         Rescue_Plan           => Plan_Built and then Adaflight.Flight_Plan_Nav.Is_Rescue_Plan_Active (Plan_Nav),
         Position_Hold_Failure => Pos_Hold_Failure,
         Airmode               => Adaflight.STM32.Pilot.Airmode_Enabled,
         Arming_Disabled       => (for some R in Adaflight.Arming.Disable_Reason => Disabled (R)),
         GPS_Feature           => Adaflight.STM32.GPS.Enabled,
         Rescue_Configured     => Adaflight.STM32.Pilot.Box_Configured (Adaflight.Modes.GPS_Rescue),
         Rescue_Min_Satellites => Config.Gps_Rescue_Config.Min_Sats);
      Src.IMU.Fresh := True;
      for A in Adaflight.Axes.Axis loop
         Src.IMU.Gyro (Adaflight.Axes.Axis'Pos (A)) := Float'Max (-1.0e6, Float'Min (1.0e6, Gyro_State.Filtered (A)));
      end loop;
      Src.IMU.Acc := (0 => Float'Max (-1.0e6, Float'Min (1.0e6, Acc_State.Acc.X)),
                      1 => Float'Max (-1.0e6, Float'Min (1.0e6, Acc_State.Acc.Y)),
                      2 => Float'Max (-1.0e6, Float'Min (1.0e6, Acc_State.Acc.Z)));
      Src.IMU.Acc_1G_Reciprocal := 1.0 / Float (Natural'Max (1, Gyro_Report.One_G));
      Src.IMU.Temperature := Adaflight.STM32.Gyro.Temperature;
      for I in Config.Pilot_Config.Craft_Name'Range loop
         exit when Config.Pilot_Config.Craft_Name (I) = 0 or else Src.Name_Last = Adaflight.CRSF_Telemetry.Name_Length_Max;
         Src.Name_Last := Src.Name_Last + 1;
         Src.Name (Src.Name_Last) := Character'Val (Config.Pilot_Config.Craft_Name (I));
      end loop;
      return Src;
   end Telemetry_Sources;

   --  The roll, pitch, yaw and throttle channels the gimbal mixes in.
   function Gimbal_Sticks return Adaflight.Gimbal_Control.Sticks is
      Channels : constant Adaflight.RC_Command.Channel_Values := Flight_Channels;
   begin
      return (Roll => Channels (0), Pitch => Channels (1), Yaw => Channels (2),
              Throttle => Channels (Adaflight.RC_Command.Throttle_Channel));
   end Gimbal_Sticks;

   --  The gimbal task, stopped for good when the gimbal has no port.
   procedure Run_Gimbal (Now_Us : Unsigned_32) is
      Stop : Boolean;
   begin
      Adaflight.STM32.Gimbal.Update (Config, Gimbal_Sticks, Now_Us, Stop);
      if Stop then
         Scheduler.Set_Task_Enabled (Sched, Scheduler.Gimbal, False);
      end if;
   end Run_Gimbal;

   --  The camera task over the sticks, the camera boxes, the arming, the
   --  menu and the attitude, with the beep a five key connection asks for.
   procedure Run_RunCam is
      Sticks   : constant Adaflight.RC_Command.Channel_Values := Flight_Channels;
      Disabled : constant Adaflight.Arming.Disable_Set := Adaflight.STM32.Pilot.Disabled;
      Sound    : Adaflight.RunCam_Device.Beep;
   begin
      Adaflight.STM32.RunCam.Run
        ((Now_Ms          => Adaflight.STM32.Time.Millis,
          Armed           => Adaflight.STM32.Pilot.Armed,
          Blocked         =>
            Disabled (Adaflight.Arming.Runaway_Disarm) or else Disabled (Adaflight.Arming.Crash_Disarm),
          Menu_Open       => Adaflight.Build_Features.Menus and then Adaflight.STM32.Menu.Open,
          Sticks_Disabled => Adaflight.STM32.Pilot.Box_Active (Adaflight.Modes.Stick_Command_Disable),
          Camera          =>
            (Adaflight.STM32.Pilot.Box_Active (Adaflight.Modes.Camera_1),
             Adaflight.STM32.Pilot.Box_Active (Adaflight.Modes.Camera_2),
             Adaflight.STM32.Pilot.Box_Active (Adaflight.Modes.Camera_3)),
          Throttle        => Sticks (Adaflight.RC_Command.Throttle_Channel),
          Roll            => Sticks (0),
          Pitch           => Sticks (1),
          Yaw             => Sticks (2),
          Att_Roll        => Integer_16 (Att_State.Euler.Roll),
          Att_Pitch       => Integer_16 (Att_State.Euler.Pitch),
          Att_Yaw         => Integer_16 (Att_State.Euler.Yaw)),
         Sound);
      case Sound is
         when Adaflight.RunCam_Device.Connection_Open =>
            Request_Beep (Adaflight.Beeper.Camera_Open);
         when Adaflight.RunCam_Device.Connection_Close =>
            Request_Beep (Adaflight.Beeper.Camera_Close);
         when Adaflight.RunCam_Device.No_Beep =>
            null;
      end case;
   end Run_RunCam;

   procedure Serve_ExpressLRS_MSP is new Adaflight.STM32.RX_SPI.Serve_ExpressLRS_MSP (Telemetry_Request);

   procedure Run_Telemetry (Now_Us : Scheduler.Time_Us) is
   begin
      if Adaflight.STM32.Radio.Is_CRSF then
         Telemetry_Step (Now_Us);
      end if;
      if Adaflight.Build_Features.SPI_Receiver then
         if Adaflight.STM32.RX_SPI.Takes_Telemetry_Sources then
            Adaflight.STM32.RX_SPI.Set_Telemetry_Sources (Telemetry_Sources);
         end if;
         Serve_ExpressLRS_MSP;
      end if;
   end Run_Telemetry;

   --  What race and beacon profiles read: clock, beeper switch, failsafe,
   --  beeper and video transmitter.
   procedure Read_Simple_Inputs (I : in out Adaflight.LED_Strip.Inputs) is
   begin
      I.Now_Ms := Adaflight.STM32.Time.Millis;
      I.Beeper_Box := Adaflight.STM32.Pilot.Box_Active (Adaflight.Modes.Beeper_On);
      I.Failsafe := Adaflight.STM32.Radio.Failsafe_Active;
      I.Beeper_On := Adaflight.Beeper.Is_On (Beep);
      I.VTX := Adaflight.STM32.VTX.Strip_Readings (Config);
   end Read_Simple_Inputs;

   --  What the status profile also reads: arming, crash flip, flight modes,
   --  battery and its meter, signal, GPS with the rescue's satellite minimum,
   --  altitude, roll and pitch commands, aux and throttle channels.
   procedure Read_Status_Inputs (I : in out Adaflight.LED_Strip.Inputs) is
      use type Adaflight.Battery.Voltage_Source;
      Modes : constant Adaflight.Arming.Mode_Set := Adaflight.STM32.Pilot.Flight_Modes;
      G     : constant Adaflight.STM32.GPS.Readings := Adaflight.STM32.GPS.Current;
      Aux   : constant Natural := Adaflight.LED_Strip.Aux_Channel_Of (Config.Led_Strip_Status_Mode_Config);
   begin
      Read_Simple_Inputs (I);
      I.Armed := Adaflight.STM32.Pilot.Armed;
      I.Arming_Disabled := Adaflight.STM32.Pilot.Arming_Disabled;
      I.Crash_Flip := Adaflight.STM32.Pilot.Crash_Flip_Active;
      I.Headfree := Modes (Adaflight.Arming.Headfree_Mode);
      I.Mag := Modes (Adaflight.Arming.Mag_Mode);
      I.Horizon := Modes (Adaflight.Arming.Horizon_Mode);
      I.Angle := Modes (Adaflight.Arming.Angle_Mode);
      I.Battery :=
        (case Bat.Overall is
            when Adaflight.Battery.OK          => Adaflight.LED_Strip.OK,
            when Adaflight.Battery.Warning     => Adaflight.LED_Strip.Warning,
            when Adaflight.Battery.Critical    => Adaflight.LED_Strip.Critical,
            when Adaflight.Battery.Not_Present => Adaflight.LED_Strip.Not_Present,
            when Adaflight.Battery.Init        => Adaflight.LED_Strip.Init_State);
      I.Voltage_Meter := Bat_Settings.Voltage_Meter /= Adaflight.Battery.None;
      I.Battery_Percent := Unsigned_8 (Adaflight.Battery.Percentage_Remaining (Bat, Bat_Settings));
      I.Rssi_Percent := Adaflight.STM32.Radio.RSSI_Percent;
      I.Rx_Signal := Adaflight.STM32.Radio.Receiving;
      I.GPS_Present := Ctx.Out_Views.State.Status.Sensors (Adaflight.MSP_Out.GPS);
      I.Fix := G.Fix;
      I.Num_Sat := G.Satellites;
      I.Min_Sats := Config.Gps_Rescue_Config.Min_Sats;
      I.Altitude_Cm := Integer_32'Max (-10_000_000, Integer_32'Min (10_000_000, Estimated_Altitude_Cm));
      I.Roll_Command := Float'Max (-2_000.0, Float'Min (2_000.0, Adaflight.STM32.Pilot.Command (0)));
      I.Pitch_Command := Float'Max (-2_000.0, Float'Min (2_000.0, Adaflight.STM32.Pilot.Command (1)));
      I.Aux := Float'Max (0.0, Float'Min (4_000.0, Adaflight.STM32.Radio.Channel (Aux)));
      I.Throttle := Float'Max (0.0, Float'Min (4_000.0, Adaflight.STM32.Radio.Channel (3)));
   end Read_Status_Inputs;

   --  A waiting strip's next update, if one is due, with the readings that
   --  all of its steps take.
   procedure Start_Strip_Update (Now_Us : Unsigned_32) with No_Inline is
      use type Adaflight.LED_Strip.Profile;
      use type Adaflight.LED_Strip.Stage_Id;
   begin
      if Adaflight.LED_Strip.Profile_Of (Config.Led_Strip_Config) = Adaflight.LED_Strip.Status then
         Adaflight.LED_Strip.Start_Status (Strip, Strip_Layout, Now_Us);
         if Strip.Stage /= Adaflight.LED_Strip.Waiting then
            Read_Status_Inputs (Strip_Inputs);
         end if;
      else
         Read_Simple_Inputs (Strip_Inputs);
         Adaflight.LED_Strip.Paint_Simple
           (Strip, Config.Led_Strip_Config, Config.Led_Strip_Status_Mode_Config, Strip_Layout, Strip_Inputs, Now_Us);
      end if;
   end Start_Strip_Update;

   --  An update's next step: an LED or a layer painted, an LED converted for
   --  the driver, or the colors sent.
   procedure Step_Strip with No_Inline is
      Led   : Adaflight.LED_Strip.Led_Index;
      Color : Adaflight.LED_Strip.RGB;
   begin
      case Strip.Stage is
         when Adaflight.LED_Strip.Waiting =>
            null;
         when Adaflight.LED_Strip.Fixed_Layers | Adaflight.LED_Strip.Timer_Layers =>
            Adaflight.LED_Strip.Paint_Status
              (Strip, Config.Led_Strip_Config, Config.Led_Strip_Status_Mode_Config, Strip_Layout, Strip_Inputs);
         when Adaflight.LED_Strip.Conversion =>
            if Adaflight.LED_Strip.Has_Unconverted (Strip, Strip_Layout) then
               Adaflight.LED_Strip.Convert (Strip, Config.Led_Strip_Config, Strip_Layout, Led, Color);
               Adaflight.STM32.LED_Strip.Put (Led, Color);
            else
               Adaflight.LED_Strip.End_Update (Strip);
               Adaflight.STM32.LED_Strip.Start_Transfer;
            end if;
      end case;
   end Step_Strip;

   --  Learned time of an LED strip run, for the scheduler.
   Strip_Time : Adaflight.Step_Times.Estimate := 0;

   --  The LED strip task. A run takes steps of an update until Run_Us have
   --  passed, and further runs follow until its colors are sent. Fast_Us keeps
   --  their age low, so they wait for tasks of higher priority. The next look
   --  for an update comes one period after its start.
   procedure Run_LED_Strip (Before : Unsigned_32) with No_Inline is
      use type Adaflight.LED_Strip.Stage_Id;
      Period_Us     : constant := 16_666;
      Run_Us        : constant := 10;
      Fast_Us       : constant := 100;
      Began_Waiting : constant Boolean := Strip.Stage = Adaflight.LED_Strip.Waiting;
   begin
      if not Adaflight.Build_Features.LED_Strip or else not Adaflight.STM32.LED_Strip.Ready then
         Scheduler.Ignore_Task_Exec_Time (Sched);
         return;
      end if;
      Adaflight.LED_Strip.Switch
        (Strip,
         Led_Low => Adaflight.STM32.Pilot.Box_Active (Adaflight.Modes.LED_Low)
           or else (Runtime_Features and Adaflight.Config_Fix.Feature_LED_Strip) = 0);
      if Strip.Enabled and then Strip.Stage = Adaflight.LED_Strip.Waiting then
         Start_Strip_Update (Before);
      end if;
      if Strip.Stage = Adaflight.LED_Strip.Waiting then
         Scheduler.Ignore_Task_Exec_Time (Sched);
         Scheduler.Reschedule (Sched, Sched_Settings, Scheduler.LED_Strip, Period_Us);
         return;
      end if;
      if Began_Waiting then
         Strip_Start_Us := Before;
      end if;
      loop
         Step_Strip;
         exit when Strip.Stage = Adaflight.LED_Strip.Waiting
           or else Adaflight.STM32.Time.Micros - Before >= Run_Us;
      end loop;
      if Strip.Stage = Adaflight.LED_Strip.Waiting then
         Scheduler.Reschedule
           (Sched, Sched_Settings, Scheduler.LED_Strip,
            Period_Us - Scheduler.Time_Delta ((Before - Strip_Start_Us) mod Period_Us));
      else
         Scheduler.Ignore_Task_Exec_Rate (Sched);
         Scheduler.Reschedule (Sched, Sched_Settings, Scheduler.LED_Strip, Fast_Us);
      end if;
      Adaflight.Step_Times.Learn (Strip_Time, Adaflight.STM32.Time.Micros - Before);
      Scheduler.Set_Next_State_Time (Sched, Adaflight.Step_Times.Next_Run_Us (Strip_Time) + 1);
   end Run_LED_Strip;

   --  The VTX task with its MSP frame and the save it asks for, kept out of
   --  the task body's frame, which the display task's deep path shares.
   procedure Run_VTX_Control (Now_Us : Unsigned_32) with No_Inline is
      Save : Boolean;
   begin
      Adaflight.STM32.VTX.Run
        (Config, Adaflight.STM32.Time.Millis, Now_Us, Session.Open,
         Serial_Descriptor    => VTX_Line_Descriptor,
         Telemetry_Descriptor => Interfaces.Integer_16 (Telemetry_Descriptor),
         Save                 => Save);
      Push_VTX_MSP;
      if Save then
         Save_And_Notify;
      end if;
   end Run_VTX_Control;

   --  The telemetry protocols on serial ports of their own.
   procedure Run_Port_Telemetry with No_Inline is
   begin
      if not Session.Open and then (Runtime_Features and Adaflight.Config_Fix.Feature_Telemetry) /= 0 then
         if Adaflight.STM32.FrSky_Hub.Due (Adaflight.STM32.Time.Micros) then
            Adaflight.STM32.FrSky_Hub.Run (FrSky_Hub_Inputs);
         end if;
         if Adaflight.Build_Features.HoTT_Telemetry and then Adaflight.STM32.HoTT.Enabled then
            declare
               Reschedule : Boolean;
               Period     : Integer_32;
               Asks       : Adaflight.STM32.HoTT.Menu_Asks;
            begin
               Adaflight.STM32.HoTT.Run
                 (HoTT_Inputs, Adaflight.STM32.GPS.Current.Present, Reschedule, Period, Asks);
               if Reschedule and then Period > 0 then
                  Scheduler.Reschedule
                    (Sched, Sched_Settings, Scheduler.Telemetry, Scheduler.Time_Delta (Period));
               end if;
               if Adaflight.Build_Features.Menus then
                  Run_HoTT_Menu (Asks);
               end if;
            end;
         end if;
         if Adaflight.STM32.SmartPort.Enabled then
            SmartPort_Run;
         end if;
         if Adaflight.Build_Features.LTM_Telemetry then
            declare
               Now_Ms : constant Unsigned_32 := Adaflight.STM32.Time.Millis;
            begin
               if Adaflight.STM32.LTM.Due (Now_Ms) then
                  Adaflight.STM32.LTM.Run (Now_Ms, LTM_Inputs);
               end if;
            end;
         end if;
         if Adaflight.Build_Features.Jeti_EX_Bus and then Adaflight.STM32.Radio.Jeti_Telemetry_On then
            Adaflight.STM32.Radio.Jeti_Telemetry_Step (Jeti_Inputs, Adaflight.STM32.Time.Micros);
         end if;
         if Adaflight.STM32.Radio.SRXL_Telemetry_On then
            Adaflight.STM32.Radio.SRXL_Telemetry_Step (SRXL_Inputs);
         end if;
         if Mission_Built then
            Run_MAVLink_Mission;
         elsif Adaflight.Build_Features.MAVLink_Telemetry and then Adaflight.STM32.MAVLink.Running then
            Run_MAVLink;
         end if;
      end if;
   end Run_Port_Telemetry;

   --  The telemetry protocols that run after a CRSF receiver's.
   procedure Run_Late_Telemetry with No_Inline is
   begin
      if not Session.Open and then (Runtime_Features and Adaflight.Config_Fix.Feature_Telemetry) /= 0 then
         if Adaflight.STM32.Radio.GHST_Telemetry_On then
            Adaflight.STM32.Radio.GHST_Telemetry_Step (GHST_Inputs);
         end if;
         if Adaflight.Build_Features.IBus_Telemetry and then Adaflight.STM32.IBus.Enabled then
            Adaflight.STM32.IBus.Run (IBus_Inputs);
         end if;
      end if;
   end Run_Late_Telemetry;

   --  A time for every step of a MAVLink stream pass, so that the scheduler
   --  knows how long the next telemetry run takes.
   type Stream_Step_Times is array (Adaflight.MAVLink_Telemetry.Step) of Adaflight.Step_Times.Estimate;
   Stream_Times : Stream_Step_Times := (others => 0);
   Stream_Step  : Adaflight.MAVLink_Telemetry.Step := Adaflight.MAVLink_Telemetry.Watch;

   procedure Learn_Stream_Step (Before : Unsigned_32) with No_Inline is
   begin
      if Adaflight.STM32.MAVLink.Running then
         if not Scheduler.Ignoring_Task_Exec_Time (Sched) then
            Adaflight.Step_Times.Learn (Stream_Times (Stream_Step), Adaflight.STM32.Time.Micros - Before);
         end if;
         Stream_Step := Adaflight.STM32.MAVLink.Next_Step;
         Scheduler.Set_Next_State_Time (Sched, Adaflight.Step_Times.Next_Run_Us (Stream_Times (Stream_Step)) + 1);
      end if;
   end Learn_Stream_Step;

   procedure Run_Dashboard (Now_Us : Unsigned_32) with No_Inline is
   begin
      Adaflight.STM32.Dashboard.Update (Now_Us, Dashboard_Readings);
   end Run_Dashboard;

   --  A task's body between the scheduler's execution prologue and
   --  epilogue, at the clock around its run.
   procedure Run_Body (Id : Scheduler.Task_Id) is
      Before : constant Unsigned_32 := Adaflight.STM32.Time.Micros;
      Inputs : constant Tasks.Inputs :=
        (Armed             => Adaflight.STM32.Pilot.Armed,
         CLI_Open          => Session.Open,
         Feature_Telemetry => (Runtime_Features and Adaflight.Config_Fix.Feature_Telemetry) /= 0,
         Rescue_Configured    => Rescue_Configured,
         Baro_Detected        => Adaflight.STM32.Baro.Detected,
         Mag_Detected         => Adaflight.STM32.Compass.Detected,
         Rangefinder_Detected => Adaflight.STM32.Rangefinder.Detected,
         Pitot_Configured     => Adaflight.STM32.Pitot.Configured,
         Optical_Flow_Detected => Adaflight.STM32.Optical_Flow.Detected,
         Cos_Tilt             => Adaflight.Attitude.Cos_Tilt (Att_State),
         others               => <>);
   begin
      case Id is
         when Scheduler.System =>
            Scheduler.System_Load (Sched, Before);
         when Scheduler.Main =>
            Tasks.Main;
         when Scheduler.Serial =>
            if Adaflight.Debug.Selected (Adaflight.STM32.Debug_Values.State, Adaflight.Debug.USB) then
               Adaflight.Debug.Set (Adaflight.STM32.Debug_Values.State, Adaflight.Debug.USB, 0,
                                    Boolean'Pos (USB_Active));
               Adaflight.Debug.Set (Adaflight.STM32.Debug_Values.State, Adaflight.Debug.USB, 1,
                                    Boolean'Pos (Adaflight.STM32.USB.Configured));
            end if;
            Tasks.Serial (Inputs);
         when Scheduler.Gyro =>
            Run_Gyro;
         when Scheduler.Filter =>
            Run_Filter (Before);
         when Scheduler.Accel =>
            Tasks.Accelerometer (Before);
         when Scheduler.Attitude =>
            Run_Attitude (Before);
         when Scheduler.Rx =>
            Run_Receiver (Before);
         when Scheduler.PID =>
            declare
               Gyro_Us : constant Unsigned_32 :=
                 (if Adaflight.Debug.Selected (Adaflight.STM32.Debug_Values.State, Adaflight.Debug.PID_Loop)
                  then Adaflight.STM32.Time.Micros - Before else 0);
            begin
               Run_Control (Before);
               if Adaflight.STM32.Debug_Values.Recording then
                  Adaflight.Loop_Debug.Record_PID_Loop
                    (Adaflight.STM32.Debug_Values.State, Gyro_Us, Adaflight.STM32.Control.Controller_Us,
                     Adaflight.STM32.Control.Motor_Us, Adaflight.STM32.Control.Subprocess_Us);
                  Adaflight.Loop_Debug.Record_Cycle
                    (Adaflight.STM32.Debug_Values.State, Scheduler.Task_Delta_Time (Sched, Scheduler.PID),
                     Sched.Average_Load_Percent, Adaflight.STM32.Control.Motor_Interval_Us,
                     Unsigned_32 (Loop_Time_Us));
               end if;
            end;
         when Scheduler.Battery_Voltage =>
            Run_Battery_Voltage;
         when Scheduler.Battery_Current =>
            Run_Battery_Current (Before);
         when Scheduler.Battery_Alerts =>
            Tasks.Battery_Alerts (Inputs, Before);
         when Scheduler.Beeper =>
            Run_Beeper (Before);
         when Scheduler.CMS =>
            if Adaflight.Build_Features.Menus then
               Run_Menu (Before);
            end if;
         when Scheduler.GPS =>
            Run_GPS (Before);
         when Scheduler.Position =>
            if Adaflight.Build_Features.GPS then
               if not Hold_Settings_Taken then
                  Take_Hold_Settings;
               end if;
               Adaflight.Position_Estimator.Update (Pos_State, Pos_Settings, Position_Inputs (Before));
               Adaflight.Position_Debug.Record_Update
                 (Adaflight.STM32.Debug_Values.State, Pos_State, Adaflight.STM32.Debug_Values.Axis);
            end if;
         when Scheduler.Alt_Hold =>
            if Adaflight.Build_Features.GPS then
               Run_Altitude_Hold;
            end if;
         when Scheduler.Pos_Hold =>
            if Adaflight.Build_Features.GPS then
               Run_Position_Hold;
            end if;
         when Scheduler.Mag_Hold =>
            if Adaflight.Build_Features.Compass and then not Adaflight.Build_Features.Wing then
               Run_Heading_Hold;
            end if;
         when Scheduler.GPS_Rescue =>
            if Adaflight.Build_Features.GPS then
               Tasks.GPS_Rescue (Inputs);
            end if;
         when Scheduler.RC_Device =>
            Run_RunCam;
         when Scheduler.Gimbal =>
            if Adaflight.Build_Features.Gimbal then
               Run_Gimbal (Before);
            end if;
         when Scheduler.OSD_Custom_Text =>
            Adaflight.STM32.OSD_Custom_Text.Update (Config.Osd_Custom_Text_Config.Terminator);
         when Scheduler.Compass =>
            if Adaflight.Build_Features.Compass then
               Tasks.Compass (Sched, Sched_Settings, Inputs, Before);
               Compass_Aftermath;
            end if;
         when Scheduler.Baro =>
            Tasks.Baro (Sched, Sched_Settings, Inputs, Before);
            if Inputs.Baro_Detected then
               Baro_Aftermath;
            end if;
         when Scheduler.Pitot =>
            Tasks.Pitot (Sched, Sched_Settings, Inputs, Before);
            Pitot_Aftermath;
         when Scheduler.Optical_Flow =>
            Adaflight.STM32.Optical_Flow.Set_Gyro
              (Gyro_State.Downsampled (Adaflight.Axes.Roll), -Gyro_State.Downsampled (Adaflight.Axes.Pitch));
            Tasks.Optical_Flow (Inputs);
         when Scheduler.Rangefinder =>
            Tasks.Rangefinder (Inputs, Before);
         when Scheduler.RC_Stats =>
            Run_RC_Stats (Before);
         when Scheduler.ESC_Sensor =>
            Adaflight.STM32.ESC_Sensor.Run (Before, Adaflight.STM32.Control.Motor_Count);
         when Scheduler.ADC_Internal =>
            Run_ADC_Internal;
         when Scheduler.Telemetry =>
            Run_Port_Telemetry;
            Tasks.Telemetry (Inputs, Before);
            Run_Late_Telemetry;
            if Adaflight.Build_Features.MAVLink_Telemetry then
               Learn_Stream_Step (Before);
            end if;
         when Scheduler.LED_Strip =>
            Run_LED_Strip (Before);
         when Scheduler.Transponder =>
            if Adaflight.Build_Features.Transponder then
               Adaflight.STM32.Transponder.Run (Config, Before);
            end if;
         when Scheduler.PINIO_Box =>
            Adaflight.STM32.PINIO.Update;
         when Scheduler.Dispatch =>
            Run_Delayed;
         when Scheduler.VTX_Control =>
            Run_VTX_Control (Before);
         when Scheduler.Stack_Check =>
            Env.Status.Stack_Used := Adaflight.STM32.Stack_Check.Used;
         when Scheduler.Dashboard =>
            Run_Dashboard (Before);
         when others =>
            null;
      end case;
      Scheduler.Execute_End (Sched, Sched_Settings, Before, Adaflight.STM32.Time.Micros);
   end Run_Body;

   procedure Run_Task (Id : Scheduler.Task_Id; Now_Us : Unsigned_32) is
   begin
      Scheduler.Execute_Begin (Sched, Id, Now_Us);
      Run_Body (Id);
   end Run_Task;

   --  The task a pass selected. The display task runs outside the other
   --  tasks' body: its path is the deepest on the main stack, and that body's
   --  frame would lie under it.
   procedure Run_Selected (Id : Scheduler.Task_Id) is
   begin
      if Id = Scheduler.OSD then
         declare
            Before : constant Unsigned_32 := Adaflight.STM32.Time.Micros;
         begin
            Run_OSD (Before);
            Scheduler.Execute_End (Sched, Sched_Settings, Before, Adaflight.STM32.Time.Micros);
         end;
      else
         Run_Body (Id);
         --  These tasks change nothing that a control loop reads. Run_Delayed
         --  sets the flag for each delayed call.
         if Id not in Scheduler.System | Scheduler.Main | Scheduler.Dispatch | Scheduler.LED_Strip then
            Adaflight.STM32.Control.Inputs_Changed := True;
         end if;
      end if;
   end Run_Selected;

   --  The boot signal after the sensors: the second LED on and the others
   --  off, then ten toggles of the first two, each with a 25 millisecond
   --  beep unless the system init sound is off or the USB sound is off with
   --  a USB cable in, and both off at the end.
   procedure Boot_Beeps is
      Beeps : constant Boolean :=
        not Beep_Settings.Off_Flags (Adaflight.Beeper.System_Init)
        and then not (Beep_Settings.Off_Flags (Adaflight.Beeper.USB) and then USB_Active);
   begin
      Adaflight.STM32.Status_LED.Set (1, True);
      Adaflight.STM32.Status_LED.Set (0, False);
      Adaflight.STM32.Status_LED.Set (2, False);
      for I in 1 .. 10 loop
         Adaflight.STM32.Status_LED.Toggle (1);
         Adaflight.STM32.Status_LED.Toggle (0);
         Adaflight.STM32.Time.Delay_Ms (25);
         if Beeps then
            Adaflight.STM32.Sound.Set (True);
         end if;
         Adaflight.STM32.Time.Delay_Ms (25);
         Adaflight.STM32.Sound.Set (False);
      end loop;
      Adaflight.STM32.Status_LED.Set (0, False);
      Adaflight.STM32.Status_LED.Set (1, False);
   end Boot_Beeps;

   --  The MSP ports as the reference opens them after the other serial
   --  functions: the MSP slots, then the ports the features that talk MSP
   --  imply, each at its rate and duplex on a port no function holds.
   procedure Open_MSP_Lines is
      Present : Adaflight.MSP_Allocation.Port_Flags := (others => False);
      Busy    : Adaflight.MSP_Allocation.Port_Flags := (others => False);
      Plan    : Adaflight.MSP_Allocation.Opened_Ports;
      Count   : Adaflight.MSP_Allocation.Port_Count;
   begin
      for S in Adaflight.STM32.Serial.Line loop
         Present (Line_Id (S)) := Port_There (Line_Id (S));
         Busy (Line_Id (S)) := S /= Adaflight.STM32.Serial.VCP and then Held_Before_MSP (UART_Of (S));
      end loop;
      Adaflight.MSP_Allocation.Allocate
        (Adaflight.Config_Fix.Serial_Options, Adaflight.Config_Fix.Serial_Assignments (Config),
         Config.Msp_Config.Half_Duplex /= 0, Present, Busy, Plan, Count);
      Line_Count := Count;
      for L in 1 .. Count loop
         Line_Serial (L) := Line_Of (Plan (L).Port);
         Line_Rate (L) := Positive (Plan (L).Rate);
         Line_Half (L) := Plan (L).Bidirectional;
         Open_Line (L);
      end loop;
   end Open_MSP_Lines;

   procedure Start_Dashboard with No_Inline is
   begin
      Adaflight.STM32.Dashboard.Init (Config, Adaflight.STM32.Time.Micros, Dashboard_Readings);
      if Adaflight.Build_Features.Menus and then Adaflight.STM32.Dashboard.Present then
         Adaflight.STM32.Menu.Register_OLED;
      end if;
      Adaflight.STM32.Dashboard.Reset_Cycling;
      Adaflight.STM32.Dashboard.Enable_Cycling;
   end Start_Dashboard;

   procedure Init is
   begin
      if Adaflight.Build_Features.Stack_Check then
         Adaflight.STM32.Stack_Check.Paint;
      end if;
      Adaflight.STM32.MCU.Init_Persistent;
      --  Inverters off ahead of a bootloader request: a floating inverter control makes its UART's receive
      --  pin toggle, which the ROM bootloader takes for a serial host.
      Adaflight.STM32.USART.Init_Inverters;
      Adaflight.STM32.MCU.Check_Bootloader_Request;
      Adaflight.STM32.MCU.Check_Bootloader_Exit;
      Adaflight.STM32.Time.Init;
      Init_Configuration;
      Adaflight.STM32.USART.Configure (Config.Serial_Pin_Config);
      --  Ahead of every function but UART inverters, so one that uses such a pin sets its own mode.
      Adaflight.STM32.PINIO.Init_Pulls (Config);
      Adaflight.STM32.Status_LED.Init (Config.Status_Led_Config);
      Adaflight.STM32.Status_LED.Set (2, True);
      Adaflight.STM32.Timers.Load
        (Config, Motors => Adaflight.Config_Runtime.Motors_Of
                             (Config.Mixer_Config, Config.Custom_Motor_Mixer, (others => <>)));
      Adaflight.STM32.PINIO.Init (Config);
      declare
         Bind_Saved : Boolean;
      begin
         Adaflight.STM32.Radio.Bind_At_Power_Up (Config, Bind_Saved);
         if Bind_Saved then
            Save_And_Notify;
         end if;
      end;
      Adaflight.STM32.RTC.Set_Zone (Config.Time_Config.Tz_Offset_Minutes);
      --  Mass storage mode in place of flight, after a reset that asked for
      --  it or with its button held: the buses and the flash chip start,
      --  and the mode runs until a reset.
      declare
         Asked   : Boolean;
         Time_Ms : Unsigned_64;
      begin
         Adaflight.STM32.MCU.Take_Mass_Storage_Request (Asked, Time_Ms);
         Adaflight.STM32.Mass_Storage_Mode.Init_Button (Config);
         if Asked or else Adaflight.STM32.Mass_Storage_Mode.Button_Pressed (Config) then
            Start_Buses;
            Adaflight.STM32.Mass_Storage_Mode.Run (Config, Time_Ms);
         end if;
      end;
      Adaflight.STM32.USB.Init
        ("Adaflight (" & Adaflight.Board.Board_Name & ")",
         Composite => Config.Usb_Dev_Config.Type_Value = Composite_Type);
      Ctx.Out_Views.Common := Common_Snapshot;
      Ctx.Out_Views.Common.Transponder.Built_In := Adaflight.Build_Features.Transponder;
      Ctx.Out_Views.Build := (others => True);
      Ctx.Out_Views.Hardware.Built :=
        (Adaflight.MSP_Hardware_Out.Gyro | Adaflight.MSP_Hardware_Out.Acc => True,
         Adaflight.MSP_Hardware_Out.Baro         => Adaflight.Build_Features.Barometer,
         Adaflight.MSP_Hardware_Out.Mag          => Adaflight.Build_Features.Compass,
         Adaflight.MSP_Hardware_Out.Rangefinder  => Adaflight.Build_Features.Rangefinder,
         Adaflight.MSP_Hardware_Out.Optical_Flow => Adaflight.Build_Features.Optical_Flow,
         Adaflight.MSP_Hardware_Out.Pitot        => Adaflight.Build_Features.Pitot);
      Ctx.Out_Views.Hardware.GPS := Adaflight.Build_Features.GPS;
      Ctx.Out_Views.Hardware.Rescue := Adaflight.Build_Features.GPS;
      Ctx.Out_Views.Hardware.Blackbox := Adaflight.Build_Features.Blackbox;
      Ctx.Out_Views.Peripheral.Servos := Adaflight.Build_Features.Servos;
      Ctx.Out_Views.Peripheral.LED_Strip := Adaflight.Build_Features.LED_Strip;
      Ctx.Out_Views.Peripheral.Status_Mode := Adaflight.Build_Features.LED_Strip;
      Ctx.Out_Views.Text.LED_Strip := Adaflight.Build_Features.LED_Strip;
      Ctx.Out_Views.Receiver.RX_SPI := Adaflight.Build_Features.SPI_Receiver;
      Ctx.Out_Views.Receiver.ExpressLRS := Adaflight.Build_Features.SX1280_Receiver;
      for I in Ports'Range loop
         Ctx.Out_Views.Serial_Ports (I) := (Port => Ports (I), Available => Port_There (Ports (I)));
         Env.Serial_Ports (I).Available := Port_There (Ports (I));
      end loop;
      Ctx.Out_Views.Serial_Count := Ports'Length;
      Adaflight.STM32.Sound.Init (Config);
      Adaflight.STM32.ADC.Init;
      Start_Buses;
      Start_Gyro;
      Init_Loop_Units;
      Adaflight.STM32.Baro.Init (Config);
      Env.Baro :=
        (Detected => Adaflight.STM32.Baro.Detected, Hardware => Adaflight.STM32.Baro.Hardware,
         Bus      => (Kind    => (case Adaflight.STM32.Baro.Bus_Type is
                                    when 1 => CLI.I2C_Bus, when 2 => CLI.SPI_Bus, when others => CLI.No_Bus),
                      Number  => Natural'Min (15, Adaflight.STM32.Baro.Bus_Number),
                      Address => Adaflight.STM32.Baro.Bus_Address));
      Ctx.Out_Views.State.Status.Sensors (Adaflight.MSP_Out.Baro) := Adaflight.STM32.Baro.Detected;
      Ctx.Out_Views.Hardware.Detected (Adaflight.MSP_Hardware_Out.Baro) :=
        (if Adaflight.STM32.Baro.Detected then Adaflight.STM32.Baro.Hardware else Adaflight.Baro_Detect.Hardware_None);
      Adaflight.STM32.Compass.Init (Config);
      Env.Mag :=
        (Detected => Adaflight.STM32.Compass.Detected, Hardware => Adaflight.STM32.Compass.Hardware,
         Bus      => (Kind    => (case Adaflight.STM32.Compass.Bus_Type is
                                    when 1 => CLI.I2C_Bus, when 2 => CLI.SPI_Bus, when others => CLI.No_Bus),
                      Number  => Natural'Min (15, Adaflight.STM32.Compass.Bus_Number),
                      Address => Adaflight.STM32.Compass.Bus_Address));
      Ctx.Out_Views.State.Status.Sensors (Adaflight.MSP_Out.Mag) := Adaflight.STM32.Compass.Detected;
      Ctx.Out_Views.Hardware.Detected (Adaflight.MSP_Hardware_Out.Mag) :=
        (if Adaflight.STM32.Compass.Detected then Adaflight.STM32.Compass.Hardware
         else Adaflight.Compass_Detect.Hardware_None);
      Adaflight.STM32.MT.Init (Config.Rangefinder_Config.Rangefinder_Hardware);
      Adaflight.STM32.Rangefinder.Init (Config);
      Adaflight.STM32.Optical_Flow.Init (Config, Adaflight.STM32.Time.Micros);
      Env.Optical_Flow :=
        (Detected => Adaflight.STM32.Optical_Flow.Detected, Hardware => Adaflight.STM32.Optical_Flow.Hardware,
         Bus      => (Kind => CLI.No_Bus, Number => 0, Address => 0));
      Ctx.Out_Views.State.Status.Sensors (Adaflight.MSP_Out.Optical_Flow) := Adaflight.STM32.Optical_Flow.Detected;
      Ctx.Out_Views.Hardware.Detected (Adaflight.MSP_Hardware_Out.Optical_Flow) :=
        (if Adaflight.STM32.Optical_Flow.Detected then Adaflight.STM32.Optical_Flow.Hardware else 0);
      Adaflight.STM32.Pitot.Init (Config);
      Pitot_Aftermath;
      Init_Internal_ADC;
      Boot_Beeps;
      Adaflight.STM32.Radio.Init (Config, Runtime_Features, Adaflight.STM32.Time.Millis, Telemetry_Config);
      Env.Receiver_Source := Adaflight.STM32.Radio.Source;
      Env.Serial_Protocol := Adaflight.STM32.Radio.Serial_Protocol;
      Ctx.Receiver_Source := Adaflight.STM32.Radio.Source;
      Ctx.Serial_Protocol := Adaflight.STM32.Radio.Serial_Protocol;
      Ctx.Wing := Adaflight.Build_Features.Wing;
      Ctx.Gyros := Gyro_Count;
      Ctx.Limits_DShot_Telemetry := Adaflight.STM32.Clocks.Limits_DShot_Telemetry;
      Adaflight.STM32.Radio.Init_FPort_Telemetry (SmartPort_Build);
      Adaflight.STM32.GPS.Init (Config, Runtime_Features, Adaflight.STM32.Time.Millis);
      if (Runtime_Features and Adaflight.Config_Fix.Feature_GPS) /= 0 then
         Adaflight.GPS_Lap_Timer.Init
           (Lap, Adaflight.Config_Runtime.Lap_Timer_Settings_Of (Config.Gps_Lap_Timer_Config));
      end if;
      Adaflight.STM32.OSD_Custom_Text.Init (Config);
      Adaflight.STM32.ESC_Sensor.Init (Config, Runtime_Features);
      if USB_Detect then
         Adaflight.STM32.GPIO.Enable_Port (USB_Detect_Pin.Port);
         Adaflight.STM32.GPIO.Set_Input (USB_Detect_Pin, Adaflight.STM32.GPIO.Down);
      end if;
      declare
         Save : Boolean;
      begin
         Adaflight.STM32.VTX.Init (Config, Save);
         if Save then
            Save_And_Notify;
         end if;
      end;
      if Adaflight.Build_Features.Gimbal then
         Adaflight.STM32.Gimbal.Init (Config, Gimbal_Sticks);
      end if;
      Adaflight.STM32.RunCam.Init (Config, Adaflight.STM32.Time.Millis);
      Ctx.Out_Views.State.Status.Sensors (Adaflight.MSP_Out.GPS) := Adaflight.STM32.GPS.Current.Present;
      Ctx.Out_Views.State.Status.Sensors (Adaflight.MSP_Out.Rangefinder) := Adaflight.STM32.Rangefinder.Detected;
      Env.Rangefinder :=
        (Detected => Adaflight.STM32.Rangefinder.Detected,
         Hardware => (if Adaflight.STM32.Rangefinder.Detected then Config.Rangefinder_Config.Rangefinder_Hardware
                      else 0),
         Bus      => (Kind => CLI.No_Bus, Number => 0, Address => 0));
      Ctx.Out_Views.Hardware.Detected (Adaflight.MSP_Hardware_Out.Rangefinder) := Env.Rangefinder.Hardware;
      Pilot_Facts := (Sensors        => (Gyro => Selection.Found, Acc => Gyro_Report.Acc_Found,
                                         Baro => Adaflight.STM32.Baro.Detected,
                                         Mag  => Adaflight.STM32.Compass.Detected),
                      Loop_Time_Us   => Loop_Time_Us,
                      CRSF           => Adaflight.STM32.Radio.Is_CRSF);
      Reload_Loop_Settings (Adaflight.STM32.Control.Every_Part);
      Adaflight.STM32.Pilot.Init;
      Adaflight.STM32.PINIO.Init_Boxes (Config);
      Adaflight.STM32.Pilot.Set_Reason (Adaflight.Arming.No_Gyro, not Selection.Found);
      Adaflight.STM32.Control.Reset_Disarmed;
      Adaflight.STM32.Motors.Init
        (Config, Adaflight.STM32.Control.Motor_Count, (Runtime_Features and Adaflight.Config_Fix.Feature_3D) /= 0);
      Adaflight.STM32.Radio.Start_Input (Config);
      Adaflight.STM32.Camera_Control.Init (Config);
      Start_ADC_Scan;
      Adaflight.STM32.DShot_Output.Init (Config);
      if Config.Motor_Config.Dev.Use_Dshot_Telemetry /= 0
        or else (Runtime_Features and Adaflight.Config_Fix.Feature_ESC_Sensor) /= 0
      then
         Adaflight.STM32.DShot_Output.Init_Telemetry (Config, Loop_Time_Us);
      end if;
      Adaflight.STM32.Control.Init_Servos
        (Config, Runtime_Features, Adaflight.STM32.Radio.Channel_Count, Loop_Time_Us);
      Show_Servos;
      if Adaflight.Build_Features.LED_Strip then
         Adaflight.LED_Strip.Evaluate (Strip, Strip_Layout, Config.Led_Strip_Status_Mode_Config);
         if (Runtime_Features and Adaflight.Config_Fix.Feature_LED_Strip) /= 0
           and then not On_Started_Bus (Config.Led_Strip_Config.Io_Tag)
         then
            Adaflight.STM32.LED_Strip.Init (Config);
            Adaflight.LED_Strip.Init (Strip);
         end if;
      end if;
      for M in 0 .. Natural'Min (8, Adaflight.STM32.Motors.Count) - 1 loop
         if Adaflight.STM32.Motors.Stream_Of (M) > 0 then
            Env.DMA_Owners (Adaflight.STM32.Motors.Stream_Of (M)) :=
              (if Adaflight.STM32.Motors.Burst_Timer (M) > 0
               then (Kind => CLI.Timer_Update, Index => Adaflight.STM32.Motors.Burst_Timer (M))
               else (Kind => CLI.Motor, Index => M + 1));
         end if;
      end loop;
      if Adaflight.STM32.LED_Strip.Stream_Number > 0 then
         Env.DMA_Owners (Adaflight.STM32.LED_Strip.Stream_Number) := (Kind => CLI.Strip, Index => 0);
      end if;
      if Adaflight.STM32.ADC.Stream_Number > 0 then
         Env.DMA_Owners (Adaflight.STM32.ADC.Stream_Number) := (Kind => CLI.Analog, Index => ADC_Device + 1);
      end if;
      if Adaflight.Build_Features.Transponder
        and then (Runtime_Features and Adaflight.Config_Fix.Feature_Transponder) /= 0
      then
         Adaflight.STM32.Transponder.Init (Config);
         if Adaflight.STM32.Transponder.Stream_Number > 0 then
            Env.DMA_Owners (Adaflight.STM32.Transponder.Stream_Number) := (Kind => CLI.Transponder, Index => 0);
         end if;
      end if;
      Bat_Settings := Battery_Settings;
      Adaflight.Battery.Init (Bat, Bat_Settings);
      Start_OSD;
      Allocate_SPI_Streams;
      declare
         Busy : Adaflight.DShot_Bitbang.Stream_Flags;
      begin
         for K in Busy'Range loop
            Busy (K) := not CLI."=" (Env.DMA_Owners (K).Kind, CLI.Free);
         end loop;
         Adaflight.STM32.Motors.Post_Init (Config, Busy);
      end;
      declare
         S : constant Adaflight.DShot_Bitbang.Setup := Adaflight.STM32.Motors.Bitbang_Setup;
      begin
         for D in S.Streams'Range loop
            if S.Streams (D) > 0 then
               Env.DMA_Owners (D) := (Kind => CLI.Bitbang, Index => Natural (S.Streams (D)));
            end if;
         end loop;
         for G in 0 .. S.Used_Ports - 1 loop
            if S.Ports (G).Allocated then
               Env.Pacers (G) :=
                 (Timer   => S.Ports (G).Pacer.Timer, Channel => S.Ports (G).Pacer.Channel,
                  Port    => Natural (S.Ports (G).Port));
            end if;
         end loop;
      end;
      Count_Bus_Devices;
      if Selection.Found then
         Adaflight.STM32.Time.Delay_Ms (First_Read_Delay_Ms);
      end if;
      Init_Scheduler;
      Adaflight.STM32.Blackbox.Init (Config, Loop_Time_Us);
      Adaflight.STM32.Baro.Start_Calibration;
      Open_MSP_Lines;
      if (Runtime_Features and Adaflight.Config_Fix.Feature_Telemetry) /= 0 then
         Telemetry_Descriptor := Next_Descriptor;
         Next_Descriptor := Next_Descriptor + 1;
      end if;
      --  The display port writes through an MSP line on its UART, as upstream
      --  pushes display frames through its MSP ports.
      declare
         On_UART : Boolean;
         N       : Adaflight.STM32.USART.Number;
         Line_On : Boolean := False;
      begin
         Adaflight.STM32.OSD.Display_Port (On_UART, N);
         for L in 1 .. Line_Count loop
            if On_UART and then Line_Serial (L) /= Adaflight.STM32.Serial.VCP
              and then Adaflight.STM32.USART."=" (UART_Of (Line_Serial (L)), N)
            then
               Line_On := True;
            end if;
         end loop;
         Adaflight.STM32.OSD.Set_Display_Line (Line_On);
      end;
      Take_Hold_Settings;
      Adaflight.Position_Estimator.Init (Pos_State, Pos_Settings, Armed => Adaflight.STM32.Pilot.Armed);
      Adaflight.Altitude_Hold.Init (Alt_Hold_State, Alt_Hold_Settings, Pos_State.Control_Altitude_Cm);
      Pos_Hold_Settings := Adaflight.Config_Runtime.Position_Hold_Settings_Of (Config.Pos_Hold_Config);
      Adaflight.Position_Hold.Init (Pos_Hold_State, Pos_Hold_Settings, Control_Settings);
      Adaflight.Position_Nav.Init (Navigator);
      if Plan_Built then
         declare
            Calls : Adaflight.Flight_Plan_Nav.Executor_Output;
         begin
            Adaflight.Flight_Plan_Nav.Init (Plan_Nav, Calls);
            Apply_Plan_Calls (Calls, Adaflight.STM32.Time.Micros);
         end;
      end if;
      Adaflight.GPS_Rescue.Init (Rescue_State, Rescue_Settings);
      if Adaflight.Build_Features.Dashboard
        and then (Runtime_Features and Adaflight.Config_Fix.Feature_Dashboard) /= 0
      then
         Start_Dashboard;
      end if;
      declare
         Hub_Settings : constant Adaflight.FrSky_Hub_Telemetry.Settings :=
           Adaflight.Config_Runtime.FrSky_Hub_Settings_Of
             (Config.Telemetry_Config, Config.Motor_Config,
              (Gyro => Selection.Found, Acc => Gyro_Report.Acc_Found,
               Baro => Adaflight.STM32.Baro.Detected, Mag => Adaflight.STM32.Compass.Detected),
              Altitude_Present => Adaflight.STM32.Baro.Detected or else Adaflight.STM32.Rangefinder.Detected,
              GPS_Present      => (Runtime_Features and Adaflight.Config_Fix.Feature_GPS) /= 0,
              Acc_1G_Rec       => Float'Max (0.0, Float'Min (1.0, Acc_State.One_G_Reciprocal)));
      begin
         --  An SPI receiver that took the hub stream at its start keeps it.
         if Adaflight.Build_Features.SPI_Receiver and then Adaflight.STM32.RX_SPI.Hub_Taken then
            Adaflight.STM32.RX_SPI.Set_Hub_Settings (Hub_Settings);
         else
            Adaflight.STM32.FrSky_Hub.Init (Config, Runtime_Features, Hub_Settings);
         end if;
      end;
      if Adaflight.Build_Features.SPI_Receiver then
         Adaflight.STM32.RX_SPI.Start_ExpressLRS_Telemetry
           ((Telemetry_Feature   => (Runtime_Features and Adaflight.Config_Fix.Feature_Telemetry) /= 0,
             GPS_Feature         => (Runtime_Features and Adaflight.Config_Fix.Feature_GPS) /= 0,
             Accelerometer       => Gyro_Report.Acc_Found,
             Voltage_Configured  => Adaflight.Battery."/=" (Battery_Settings.Voltage_Meter, Adaflight.Battery.None),
             Amperage_Configured => Adaflight.Battery."/=" (Battery_Settings.Current_Meter, Adaflight.Battery.None),
             Disabled_Sensors    => Config.Telemetry_Config.Disabled_Sensors));
      end if;
      if not Adaflight.STM32.Radio.Is_FPort then
         --  An SPI receiver that took the SmartPort stream at its start keeps it.
         if Adaflight.Build_Features.SPI_Receiver and then Adaflight.STM32.RX_SPI.SmartPort_Taken then
            Adaflight.STM32.RX_SPI.Set_SmartPort_Build (SmartPort_Build);
         else
            Adaflight.STM32.SmartPort.Init (Config, Runtime_Features, SmartPort_Build);
         end if;
      end if;
      if Adaflight.Build_Features.HoTT_Telemetry then
         Adaflight.STM32.HoTT.Init (Config, Runtime_Features);
         if Adaflight.Build_Features.Menus and then Adaflight.STM32.HoTT.Has_Port then
            Adaflight.STM32.Menu.Register_HoTT;
         end if;
      end if;
      if Adaflight.Build_Features.LTM_Telemetry then
         Adaflight.STM32.LTM.Init (Config, Runtime_Features);
      end if;
      if Adaflight.Build_Features.Jeti_EX_Bus then
         Adaflight.STM32.Radio.Init_Jeti_Telemetry
           (Adaflight.Config_Runtime.Jeti_Settings_Of
              (Config.Battery_Config, Config.System_Config, Runtime_Features,
               (Gyro => Selection.Found, Acc => Gyro_Report.Acc_Found,
                Baro => Adaflight.STM32.Baro.Detected, Mag => Adaflight.STM32.Compass.Detected)),
            Feature_On => (Runtime_Features and Adaflight.Config_Fix.Feature_Telemetry) /= 0);
      end if;
      Adaflight.STM32.Radio.Init_SRXL_Telemetry
        ((Report_Cell_Voltage => Config.Telemetry_Config.Report_Cell_Voltage /= 0,
          GPS_Feature         => Adaflight.STM32.GPS.Enabled));
      if Adaflight.Build_Features.MAVLink_Telemetry then
         Adaflight.STM32.MAVLink.Init (Config, Runtime_Features, (UID (1), UID (2), UID (3)));
      end if;
      Adaflight.STM32.Radio.Init_GHST_Telemetry
        (Adaflight.Config_Runtime.GHST_Settings_Of
           (Config.Telemetry_Config, Config.Battery_Config, Runtime_Features,
            (Gyro => Selection.Found, Acc => Gyro_Report.Acc_Found,
             Baro => Adaflight.STM32.Baro.Detected, Mag => Adaflight.STM32.Compass.Detected)),
         Feature_On => (Runtime_Features and Adaflight.Config_Fix.Feature_Telemetry) /= 0);
      if Adaflight.Build_Features.IBus_Telemetry then
         Adaflight.STM32.IBus.Init
           (Config, Runtime_Features,
            Adaflight.Config_Runtime.IBus_Settings_Of
              (Config.Telemetry_Config, Float'Max (0.0, Float'Min (1.0, Acc_State.One_G_Reciprocal))));
      end if;
      if Adaflight.Build_Features.Menus and then (Runtime_Features and Adaflight.Config_Fix.Feature_Telemetry) /= 0
        and then Adaflight.STM32.Radio.Is_CRSF
      then
         Adaflight.STM32.Menu.Register_CRSF (Adaflight.STM32.Radio.Display_Columns, Adaflight.STM32.Radio.Display_Rows);
      end if;
      if Adaflight.Build_Features.Menus and then Adaflight.STM32.Radio.SRXL_Telemetry_On then
         Adaflight.STM32.Menu.Register_SRXL;
      end if;
      Check_Telemetry;
      Offered := Available_Boxes;
      Adaflight.STM32.DShot_Output.Enable;
   end Init;

   --  The failsafe's check every ten milliseconds of the realtime block over
   --  the arming, the failsafe box, the throttle status, a configurator on
   --  MSP that silences the lost link tones, and the controller's crash
   --  recovery, with no autopilot on this image: its lost link tones, its
   --  landed stage's disarm, and its flight mode with the confirmation beep
   --  of a change.
   --  The failsafe's check in a build with the flight plan: the executor's
   --  state for it, and a rescue plan staged on a copy that becomes the
   --  executor when the failsafe staged one.
   procedure Check_Plan_Failsafe
     (In_Flight : in out Adaflight.Failsafe.Inputs; Beep : out Adaflight.Failsafe.Beep; Disarm : out Boolean)
   is
      package Nav renames Adaflight.Flight_Plan_Nav;
      use type Nav.Nav_State;
      Now_Us        : constant Unsigned_32 := Adaflight.STM32.Time.Micros;
      Staged_Nav    : Nav.State := Plan_Nav;
      Staged_Target : Adaflight.Position_Nav.Navigator := Navigator;
      Staged_Calls  : Nav.Executor_Output;
      Staged        : Boolean;
      Stage_Rescue  : Boolean;
   begin
      Nav.Stage_Rescue_Plan
        (Staged_Nav, Staged_Target, Adaflight.Config_Runtime.Flight_Plan_Of (Config.Flight_Plan_Config),
         Plan_Leg_Inputs (Now_Us), Plan_Settings, Staged_Calls, Staged);
      In_Flight.Autopilot_Mode := Adaflight.STM32.Pilot.Flight_Modes (Adaflight.Arming.Autopilot_Mode);
      In_Flight.Nav_Active := Plan_Nav.Active;
      In_Flight.Nav_Ended := Plan_Nav.Mode in Nav.Complete | Nav.Aborted;
      In_Flight.Rescue_Plan_Possible := Staged;
      In_Flight.Staged_Nav_Ended := Staged_Nav.Mode in Nav.Complete | Nav.Aborted;
      Adaflight.STM32.Radio.Failsafe_Check (Adaflight.STM32.Time.Millis, In_Flight, Beep, Disarm, Stage_Rescue);
      if Stage_Rescue then
         Plan_Nav := Staged_Nav;
         Navigator := Staged_Target;
         Apply_Plan_Calls (Staged_Calls, Now_Us);
      end if;
   end Check_Plan_Failsafe;

   procedure Check_Failsafe is
      Beep     : Adaflight.Failsafe.Beep;
      Disarm   : Boolean;
      Changed  : Boolean;
      Staged   : Boolean;
      Asked    : Adaflight.Arming.Outputs;
      Sticks    : constant Adaflight.Arming.Axis_Deflections := Adaflight.STM32.Pilot.Deflections;
      In_Flight : Adaflight.Failsafe.Inputs :=
        (Armed               => Adaflight.STM32.Pilot.Armed,
         Switch_On           => Adaflight.STM32.Pilot.Box_Active (Adaflight.Modes.Failsafe),
         Throttle_Low        => Adaflight.STM32.Pilot.Throttle_Low (Flight_Channels),
         Configurator_Active => Configurator_Active,
         Crash_Recovery      => Adaflight.STM32.Control.Crash_Recovery_Active,
         Sticks_Active       =>
           (for some A in Adaflight.Axes.Axis =>
              Sticks (A) * 100.0 >= Float (Config.Failsafe_Config.Failsafe_Stick_Threshold)),
         Rescue_Configured   =>
           Adaflight.Build_Features.GPS
           and then (Config.Failsafe_Config.Failsafe_Procedure = 2
                     or else Adaflight.STM32.Pilot.Box_Configured (Adaflight.Modes.GPS_Rescue)),
         others              => False);
   begin
      if Plan_Built then
         Check_Plan_Failsafe (In_Flight, Beep, Disarm);
      else
         Adaflight.STM32.Radio.Failsafe_Check (Adaflight.STM32.Time.Millis, In_Flight, Beep, Disarm, Staged);
      end if;
      Sync_Reasons;
      case Beep is
         when Adaflight.Failsafe.Rx_Lost => Request_Beep (Adaflight.Beeper.Rx_Lost);
         when Adaflight.Failsafe.Rx_Lost_Landing => Request_Beep (Adaflight.Beeper.Rx_Lost_Landing);
         when Adaflight.Failsafe.Silence => null;
      end case;
      if Disarm then
         Adaflight.STM32.Pilot.Disarm (Adaflight.Arming.Failsafe, Adaflight.STM32.Time.Micros, Asked);
         Apply (Asked);
      end if;
      Adaflight.STM32.Pilot.Set_Failsafe_Mode (Adaflight.STM32.Radio.Failsafe_Mode, Changed);
      if Changed then
         Confirmation_Beeps (1);
      end if;
   end Check_Failsafe;

   --  One pass of the scheduler in its phases: the realtime tasks at the
   --  gyro's target, the gyro lock, the selection over the queue with the
   --  checks, the held task's run, and the LED's blink.
   --  The SPI receiver's view of arming and, for a family with telemetry,
   --  its readings: kept out of the pass's frame, which every task's deepest
   --  path shares.
   procedure Feed_SPI_Receiver with No_Inline is
   begin
      Adaflight.STM32.RX_SPI.Set_Armed (Adaflight.STM32.Pilot.Armed);
      if Adaflight.STM32.RX_SPI.Takes_Readings then
         Adaflight.STM32.RX_SPI.Set_Readings
           ((Hub          =>
               (if Adaflight.STM32.RX_SPI.Hub_Taken then FrSky_Hub_Inputs
                else (others => <>)),
             ADC_External => Unsigned_16 (Natural'Min (65_535, Analog (External_Input))),
             ADC_RSSI     => Unsigned_16 (Natural'Min (65_535, Analog (RSSI_Input))),
             Centivolts   => Unsigned_16 (Bat.Voltage.Display_Filtered),
             Decivolts    => Unsigned_16 ((Bat.Voltage.Display_Filtered + 5) / 10)));
      end if;
   end Feed_SPI_Receiver;

   procedure Pass is
      Poll     : Boolean;
      Proceed  : Boolean;
      Selected : Boolean;
      Run_It   : Boolean;
      Due      : Boolean;
      Now      : Unsigned_32;
      Q        : Scheduler.Queue_Count := 0;
      Start_Us : constant Unsigned_32 := Adaflight.STM32.Time.Micros;
   begin
      Adaflight.STM32.MCU.Simulator_Poll;
      Now := (if Sched.Gyro_Enabled then Adaflight.STM32.Time.Cycle_Count else 0);
      Scheduler.Begin_Pass (Sched, Now, Poll);
      if Poll then
         while Adaflight.Clock.Elapsed (Sched.Pass.Next_Target, Now) > 0 loop
            Now := Adaflight.STM32.Time.Cycle_Count;
         end loop;
         declare
            Now_Us : constant Unsigned_32 := Adaflight.STM32.Time.Micros;
         begin
            Run_Task (Scheduler.Gyro, Now_Us);
            if Adaflight.Core_Loop.Filter_Ready (Cadence, Loop_Ratio) then
               Run_Task (Scheduler.Filter, Now_Us);
            end if;
            if Adaflight.Core_Loop.PID_Ready (Cadence, Loop_Ratio) then
               Run_Task (Scheduler.PID, Now_Us);
            end if;
         end;
         declare
            Now_Us         : constant Unsigned_32 := Adaflight.STM32.Time.Micros;
            Bound          : Boolean;
            Notify         : Boolean;
         begin
            if Adaflight.Build_Features.SPI_Receiver then
               Feed_SPI_Receiver;
            end if;
            Adaflight.STM32.Radio.Frame_Check
              (Now_Us, Adaflight.Clock.Elapsed (Now_Us, Sched.Tasks (Scheduler.Rx).Last_Executed_Us),
               Adaflight.RX_Task.In_Progress (RX_State));
            Adaflight.STM32.RX_SPI.Take_Save (Config, Bound, Notify);
            if Bound then
               if Notify then
                  Save_And_Notify;
               else
                  Write_Configuration;
               end if;
               Adaflight.STM32.Control.Inputs_Changed := True;
            end if;
         end;
         if Scheduler.Failsafe_Due (Sched, Adaflight.STM32.Time.Millis) then
            Check_Failsafe;
            Adaflight.STM32.Control.Inputs_Changed := True;
            Scheduler.Failsafe_Checked (Sched, Adaflight.STM32.Time.Millis);
         end if;
         Scheduler.End_Realtime
           (Sched, Sched_Settings, Now,
            (Interrupts   => Adaflight.STM32.Gyro.Mode /= Adaflight.STM32.Gyro.No_Interrupt,
             Detected     => Adaflight.STM32.Gyro.Interrupt_Count,
             Sync_Cycles  => Adaflight.STM32.Gyro.Sync_Cycles,
             Short_Period => Adaflight.STM32.Gyro.Short_Period));
      end if;
      Now := Adaflight.STM32.Time.Cycle_Count;
      Scheduler.Begin_Selection (Sched, Sched_Settings, Now, Adaflight.STM32.Time.Micros, Proceed);
      if Proceed then
         loop
            Scheduler.Consider_Unchecked (Sched, Sched_Settings, Q);
            exit when Q >= Sched.Queue_Size;
            Check (Scheduler.Queued (Sched, Q), Scheduler.Check_Delta (Sched, Q), Due);
            Scheduler.Consider
              (Sched, Sched_Settings, Q, Due, (if Due then Adaflight.STM32.Time.Micros else 0));
            Q := Q + 1;
         end loop;
         Scheduler.End_Selection (Sched, Adaflight.STM32.Time.Cycle_Count, Selected);
         if Selected then
            Scheduler.Confirm (Sched, Sched_Settings, Adaflight.STM32.Time.Cycle_Count, Run_It);
            if Run_It then
               Scheduler.Run_Selected_Begin (Sched);
               Run_Selected (Sched.Current);
               Scheduler.After_Run (Sched, Sched_Settings, Adaflight.STM32.Time.Cycle_Count);
            end if;
         end if;
      end if;
      Scheduler.End_Pass (Sched, Sched_Settings, Start_Us, Adaflight.STM32.Time.Micros);
      if Adaflight.STM32.Debug_Values.Recording then
         Adaflight.Loop_Debug.Record_Scheduler (Adaflight.STM32.Debug_Values.State, Sched);
      end if;
   end Pass;
end Adaflight.STM32.Flight;
