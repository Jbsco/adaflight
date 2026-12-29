with Adaflight.MSP_Allocation;
with Adaflight.Sensor_Alignment;
with Adaflight.Serial_Feature_Map;

package body Adaflight.Board_Info with SPARK_Mode is
   use type Interfaces.Unsigned_8;

   --  A gyro's custom angles as its alignment gives them: a standard
   --  alignment's own, a custom alignment's as the board names them, none
   --  for the default alignment.
   function Gyro_Angles (Alignment : Interfaces.Unsigned_8; Custom : Integer_16_List_3) return Integer_16_List_3 is
      use Adaflight.Sensor_Alignment;
      A : Alignment_Angles;
   begin
      if Alignment in 1 .. 8 then
         From_Standard (A, Standard_Alignment'Val (Alignment));
         return (A.Roll, A.Pitch, A.Yaw);
      elsif Alignment = 9 then
         return Custom;
      end if;
      return (others => 0);
   end Gyro_Angles;

   function To_Identity (Text : String) return Identity_Text is
      T : Identity_Text;
   begin
      for K in 1 .. Text'Length loop
         T.Data (K) := Text (Text'First + (K - 1));
      end loop;
      T.Length := Text'Length;
      return T;
   end To_Identity;

   --  The stored bytes before the first zero.
   function Stored_Text (B : Bytes) return String
     with Pre => B'Length <= 32, Post => Stored_Text'Result'First = 1 and then Stored_Text'Result'Length <= B'Length
   is
      Text : String (1 .. B'Length) := (others => ' ');
      Last : Natural := 0;
   begin
      for K in B'Range loop
         pragma Loop_Invariant (Last = K - B'First and then Last < B'Length);
         exit when B (K) = 0;
         Last := Last + 1;
         Text (Last) := Character'Val (B (K));
      end loop;
      return Text (1 .. Last);
   end Stored_Text;

   procedure Init (Board : in out State; C : Configuration) is
   begin
      Board.Information_Set := C.Board_Config.Board_Information_Set /= 0;
      if Board.Information_Set then
         Board.Manufacturer :=
           To_Identity (Stored_Text (C.Board_Config.Manufacturer_Id (0 .. Manufacturer_Length - 1)));
         Board.Name := To_Identity (Stored_Text (C.Board_Config.Board_Name (0 .. Board_Name_Length - 1)));
      end if;
      Board.Signature_Set := C.Board_Config.Signature_Set /= 0;
      if Board.Signature_Set then
         for K in Board.Signature'Range loop
            Board.Signature (K) := C.Board_Config.Signature (K);
         end loop;
      end if;
   end Init;

   procedure Store_Information (C : in out Configuration; Board : State) is
   begin
      C.Board_Config.Manufacturer_Id := (others => 0);
      for K in 0 .. Natural'Min (Board.Manufacturer.Length, Manufacturer_Length) - 1 loop
         C.Board_Config.Manufacturer_Id (K) := Character'Pos (Board.Manufacturer.Data (K + 1));
      end loop;
      C.Board_Config.Board_Name := (others => 0);
      for K in 0 .. Natural'Min (Board.Name.Length, Board_Name_Length) - 1 loop
         C.Board_Config.Board_Name (K) := Character'Pos (Board.Name.Data (K + 1));
      end loop;
      C.Board_Config.Board_Information_Set := 1;
   end Store_Information;

   procedure Store_Signature (C : in out Configuration; Board : State) is
   begin
      for K in Board.Signature'Range loop
         C.Board_Config.Signature (K) := Board.Signature (K);
      end loop;
      C.Board_Config.Signature_Set := 1;
   end Store_Signature;

   --  The board's defaults by group. The contract on each keeps its proof apart from Reset_Config's.
   procedure Reset_ADC (G : in out Adc_Config_Record; H : Hardware_Defaults)
     with Global => null
   is
   begin
      G.Vbat := (H.Vbat.Enabled, H.Vbat.Io_Tag, H.Vbat.Device);
      G.External1 := (H.External1.Enabled, H.External1.Io_Tag, H.External1.Device);
      G.Current := (H.Current.Enabled, H.Current.Io_Tag, H.Current.Device);
      G.Rssi := (H.RSSI.Enabled, H.RSSI.Io_Tag, H.RSSI.Device);
      G.Device := H.ADC_Device;
      G.Dmaopt := H.ADC_DMA_Options;
   end Reset_ADC;

   procedure Reset_Beeper (G : out Beeper_Dev_Config_Record; H : Hardware_Defaults)
     with Global => null
   is
   begin
      G.Is_Open_Drain := (if H.Beeper_Inverted then 0 else 1);
      G.Is_Inverted := (if H.Beeper_Inverted then 1 else 0);
      G.Io_Tag := H.Beeper_Tag;
      G.Frequency := H.Beeper_Frequency;
   end Reset_Beeper;

   procedure Reset_Battery (G : in out Battery_Config_Record; H : Hardware_Defaults)
     with Global => null
   is
   begin
      G.Voltage_Meter_Source := H.Voltage_Source;
      G.Current_Meter_Source := H.Current_Source;
   end Reset_Battery;

   procedure Reset_MAX7456 (G : in out Max7456_Config_Record; H : Hardware_Defaults)
     with Global => null
   is
   begin
      G.Cs_Tag := H.OSD_CS_Tag;
      G.Spi_Device := H.OSD_SPI_Device;
   end Reset_MAX7456;

   procedure Reset_SD_Card (G : out Sdcard_Config_Record; H : Hardware_Defaults)
     with Global => null
   is
   begin
      G.Device := H.SD_SPI_Device;
      G.Chip_Select_Tag := H.SD_CS_Tag;
      G.Card_Detect_Tag := H.SD_Detect_Tag;
      G.Card_Detect_Inverted := (if H.SD_Detect_Low then 1 else 0);
      G.Mode := H.SD_Mode;
   end Reset_SD_Card;

   procedure Reset_Barometer (G : in out Barometer_Config_Record; H : Hardware_Defaults)
     with Global => null
   is
   begin
      G.Baro_Bus_Type := H.Baro_Bus_Type;
      G.Baro_I2c_Device := H.Baro_I2C_Device;
      G.Baro_I2c_Address := H.Baro_I2C_Address;
      G.Baro_Spi_Device := H.Baro_SPI_Device;
      G.Baro_Spi_Csn := H.Baro_CS_Tag;
      G.Baro_Eoc_Tag := H.Baro_EOC_Tag;
      G.Baro_Xclr_Tag := H.Baro_XCLR_Tag;
      G.Baro_Hardware := H.Baro_Hardware;
   end Reset_Barometer;

   procedure Reset_Compass (G : in out Compass_Config_Record; H : Hardware_Defaults)
     with Global => null
   is
   begin
      G.Mag_Bus_Type := H.Mag_Bus_Type;
      G.Mag_I2c_Device := H.Mag_I2C_Device;
      G.Mag_I2c_Address := H.Mag_I2C_Address;
      G.Mag_Spi_Device := H.Mag_SPI_Device;
      G.Mag_Spi_Csn := H.Mag_CS_Tag;
      G.Interrupt_Tag := H.Mag_EXTI_Tag;
      G.Mag_Alignment := H.Mag_Align;
   end Reset_Compass;

   procedure Reset_RX_SPI (G : in out Rx_Spi_Config_Record; H : Hardware_Defaults)
     with Global => null
   is
   begin
      G.Rx_Spi_Protocol := H.RX_SPI_Protocol;
      G.Csn_Tag := H.RX_SPI_CS_Tag;
      G.Spibus := H.RX_SPI_Bus;
      G.Exti_Io_Tag := H.RX_SPI_EXTI_Tag;
      G.Bind_Io_Tag := H.RX_SPI_Bind_Tag;
      G.Led_Io_Tag := H.RX_SPI_LED_Tag;
      G.Led_Inversion := (if H.RX_SPI_LED_Inverted then 1 else 0);
   end Reset_RX_SPI;

   procedure Reset_ELRS (G : in out Rx_Express_Lrs_Spi_Config_Record; H : Hardware_Defaults)
     with Global => null
   is
   begin
      G.Reset_Io_Tag := H.ELRS_Reset_Tag;
      G.Busy_Io_Tag := H.ELRS_Busy_Tag;
   end Reset_ELRS;

   procedure Reset_CC2500 (G : in out Rx_Cc2500_Spi_Config_Record; H : Hardware_Defaults)
     with Global => null
   is
   begin
      G.Chip_Detect_Enabled := (if H.CC2500_Chip_Detect then 1 else 0);
      G.Tx_En_Io_Tag := H.CC2500_TX_En_Tag;
      G.Lna_En_Io_Tag := H.CC2500_LNA_En_Tag;
      G.Ant_Sel_Io_Tag := H.CC2500_Ant_Sel_Tag;
   end Reset_CC2500;

   procedure Reset_Flash (G : in out Flash_Config_Record; H : Hardware_Defaults)
     with Global => null
   is
   begin
      G.Spi_Device := H.Flash_SPI_Device;
      G.Cs_Tag := H.Flash_CS_Tag;
   end Reset_Flash;

   procedure Reset_Serial_RX (G : in out Rx_Config_Record; H : Hardware_Defaults)
     with Global => null
   is
   begin
      G.Rx_Uart := Interfaces.Integer_8 (H.RX_UART);
      G.Serialrx_Provider := H.RX_Provider;
   end Reset_Serial_RX;

   procedure Reset_VTX (G : in out Vtx_Settings_Config_Record; H : Hardware_Defaults)
     with Global => null
   is
   begin
      G.Vtx_Uart := Interfaces.Integer_8 (H.VTX_UART);
      G.Vtx_Type := H.VTX_Type;
   end Reset_VTX;

   procedure Reset_Gyros (G : in out Gyro_Device_Config_Record_List_2; H : Hardware_Defaults; Gyros : Positive)
     with Global => null
   is
   begin
      for I in 0 .. Natural'Min (Gyros, Gyro_Defaults_List'Length) - 1 loop
         if H.Gyros (I).SPI_Device /= 0 then
            G (I) :=
              (Index            => Interfaces.Integer_8 (I),
               Bus_Type         => 2,
               Spi_Bus          => H.Gyros (I).SPI_Device,
               Csn_Tag          => H.Gyros (I).CS_Tag,
               I2c_Bus          => 0,
               I2c_Address      => 0,
               Exti_Tag         => H.Gyros (I).EXTI_Tag,
               Alignment        => H.Gyros (I).Align,
               Custom_Alignment => Gyro_Angles (H.Gyros (I).Align, H.Gyros (I).Custom_Align),
               Clk_In           => H.Gyros (I).Clkin_Tag);
         end if;
      end loop;
   end Reset_Gyros;

   procedure Reset_PINIO (G : out Pinio_Config_Record; Boxes : out Pinio_Box_Config_Record; H : Hardware_Defaults)
     with Global => null
   is
   begin
      for I in PINIO_Bytes'Range loop
         G.Io_Tag (I) := H.PINIO_Tags (I);
         G.Config (I) := H.PINIO_Configs (I);
         Boxes.Permanent_Id (I) := H.PINIO_Boxes (I);
      end loop;
   end Reset_PINIO;

   procedure Reset_Motors (G : in out Motor_Config_Record; H : Hardware_Defaults)
     with Global => null
   is
   begin
      for I in Motor_Bytes'Range loop
         G.Dev.Io_Tags (I) := H.Motor_Tags (I);
      end loop;
      G.Dev.Motor_Protocol := H.Motor_Protocol;
      G.Dev.Use_Burst_Dshot := H.DShot_Burst;
      G.Dev.Use_Dshot_Telemetry := H.DShot_Telemetry;
      G.Dev.Use_Dshot_Bitbang := H.DShot_Bitbang;
   end Reset_Motors;

   procedure Reset_PWM_Inputs (G : in out Pwm_Config_Record; H : Hardware_Defaults)
     with Global => null
   is
   begin
      for I in PWM_Input_Bytes'Range loop
         G.Io_Tags (I) := H.PWM_Tags (I);
      end loop;
   end Reset_PWM_Inputs;

   procedure Reset_MSP_Ports (G : in out Msp_Config_Record; H : Hardware_Defaults)
     with Global => null
   is
      Slots : constant Serial_Feature_Map.MSP_Ports :=
        MSP_Allocation.Default_Slots (H.MSP_First_Port, H.MSP_UART, H.MSP_Other_UART, H.MSP_Display_Port_UART);
   begin
      for S in Slots'Range loop
         G.Msp_Uart (Natural (S) - 1) := Interfaces.Integer_8 (Slots (S));
      end loop;
   end Reset_MSP_Ports;

   procedure Reset_Mixer (G : in out Mixer_Config_Record; H : Hardware_Defaults)
     with Global => null
   is
   begin
      G.Mixer_Mode := H.Mixer;
      G.Yaw_Motors_Reversed := H.Yaw_Motors_Reversed;
   end Reset_Mixer;

   procedure Reset_Config (C : in out Configuration; Board : State; Gyros : Positive := 1) is
      H : Hardware_Defaults renames Board.Hardware;
   begin
      if Board.Information_Set then
         Store_Information (C, Board);
      end if;
      if Board.Signature_Set then
         Store_Signature (C, Board);
      end if;
      Reset_ADC (C.Adc_Config, H);
      Reset_Beeper (C.Beeper_Dev_Config, H);
      Reset_Battery (C.Battery_Config, H);
      C.Voltage_Sensor_Adc_Config (0) := (H.Voltage_Scale, H.Voltage_Divider, H.Voltage_Multiplier);
      C.Current_Sensor_Adc_Config := (H.Current_Scale, H.Current_Offset);
      Reset_MAX7456 (C.Max7456_Config, H);
      Reset_SD_Card (C.Sdcard_Config, H);
      Reset_Barometer (C.Barometer_Config, H);
      Reset_Compass (C.Compass_Config, H);
      C.Timer_Io_Config := H.Timer_Map;
      C.Camera_Control_Config.Io_Tag := H.Camera_Control_Tag;
      C.Spi_Pin_Config := H.SPI_Pins;
      C.Serial_Pin_Config := H.Serial_Pins;
      for B in C.I2c_Config'Range loop
         C.I2c_Config (B).Io_Tag_Scl := H.I2C_Pins (B) (1);
         C.I2c_Config (B).Io_Tag_Sda := H.I2C_Pins (B) (2);
      end loop;
      C.Esc_Serial_Config.Io_Tag := H.ESC_Serial_Tag;
      C.Status_Led_Config := (Io_Tags => (H.LED0_Tag, H.LED1_Tag, H.LED2_Tag), Inversion => H.LED_Inversion);
      C.Vtx_Io_Config :=
        (Cs_Tag => H.VTX_CS_Tag, Power_Tag => H.VTX_Power_Tag, Data_Tag => H.VTX_Data_Tag,
         Clock_Tag => H.VTX_Clock_Tag, Spi_Device => H.VTX_SPI_Device);
      Reset_RX_SPI (C.Rx_Spi_Config, H);
      Reset_ELRS (C.Rx_Express_Lrs_Spi_Config, H);
      Reset_CC2500 (C.Rx_Cc2500_Spi_Config, H);
      Reset_Flash (C.Flash_Config, H);
      Reset_Gyros (C.Gyro_Device_Config, H, Gyros);
      C.Gyro_Config.Gyro_Enabled_Bitmask := H.Gyros_Enabled;
      C.Blackbox_Config.Device := H.Blackbox_Device;
      Reset_PINIO (C.Pinio_Config, C.Pinio_Box_Config, H);
      Reset_Motors (C.Motor_Config, H);
      C.Led_Strip_Config.Io_Tag := H.LED_Strip_Tag;
      C.Ppm_Config.Io_Tag := H.PPM_Tag;
      Reset_PWM_Inputs (C.Pwm_Config, H);
      Reset_MSP_Ports (C.Msp_Config, H);
      C.Osd_Config.Osd_Uart := Interfaces.Integer_8 (H.MSP_Display_Port_UART);
      Reset_Serial_RX (C.Rx_Config, H);
      C.Gps_Config.Gps_Uart := Interfaces.Integer_8 (H.GPS_UART);
      C.Esc_Sensor_Config.Esc_Sensor_Uart := Interfaces.Integer_8 (H.ESC_Sensor_UART);
      Reset_VTX (C.Vtx_Settings_Config, H);
      C.Feature_Config.Enabled_Features := H.Features;
      C.Board_Alignment := (H.Align_Roll, H.Align_Pitch, H.Align_Yaw);
      Reset_Mixer (C.Mixer_Config, H);
      C.Pid_Config.Pid_Process_Denom := H.PID_Denom;
   end Reset_Config;

   procedure Persist_Information (C : in out Configuration; Board : in out State) is
   begin
      Store_Information (C, Board);
      Init (Board, C);
   end Persist_Information;

   procedure Persist_Signature (C : in out Configuration; Board : in out State) is
   begin
      Store_Signature (C, Board);
      Init (Board, C);
   end Persist_Signature;

end Adaflight.Board_Info;
