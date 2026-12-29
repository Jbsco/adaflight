--  The board's information as the board holds it: its name and
--  manufacturer and whether the stored configuration set them, whether a
--  command changed them, and the same for its signature. It is taken in from
--  the stored configuration as the board starts, stored back when a command
--  or a message sets it, and written back into a reset configuration with
--  the defaults of the board's hardware.
with Interfaces;
with Adaflight.Config_Groups; use Adaflight.Config_Groups;

package Adaflight.Board_Info with SPARK_Mode is

   --  A name the version line or the board's lines print: up to 32
   --  characters.
   Identity_Max : constant := 32;
   subtype Identity_Length is Natural range 0 .. Identity_Max;
   type Identity_Text is record
      Data   : String (1 .. Identity_Max) := (others => ' ');
      Length : Identity_Length := 0;
   end record;

   function To_Identity (Text : String) return Identity_Text
     with Pre  => Text'Length <= Identity_Max,
          Post => To_Identity'Result.Length = Text'Length;

   type Signature_Bytes is array (0 .. 31) of Interfaces.Unsigned_8;

   Board_Name_Length   : constant := 20;
   Manufacturer_Length : constant := 4;

   --  A gyro as the board has it: its SPI bus from 1, zero where the board
   --  names none or has no gyro driver on an SPI bus, its select, interrupt
   --  and clock pins, its alignment code and a custom alignment's angles in
   --  decidegrees. Without a bus the gyro's device entry keeps its defaults,
   --  the clock pin among them.
   type Gyro_Defaults is record
      SPI_Device   : Interfaces.Unsigned_8 := 0;
      CS_Tag       : Interfaces.Unsigned_8 := 0;
      EXTI_Tag     : Interfaces.Unsigned_8 := 0;
      Clkin_Tag    : Interfaces.Unsigned_8 := 0;
      Align        : Interfaces.Unsigned_8 := 0;
      Custom_Align : Adaflight.Config_Groups.Integer_16_List_3 := (others => 0);
   end record;
   type Gyro_Defaults_List is array (0 .. 1) of Gyro_Defaults;

   --  An analog input as the board has it: whether it is on, its pin's tag,
   --  zero for none, and its ADC converter, numbered from 1.
   type Analog_Input is record
      Enabled : Boolean := False;
      Io_Tag  : Interfaces.Unsigned_8 := 0;
      Device  : Interfaces.Integer_8 := 1;
   end record;

   --  The defaults of the groups that name the board's hardware: the battery
   --  voltage, current, RSSI and external analog inputs, the beeper's pin,
   --  inversion and PWM frequency, the battery's voltage and current meter
   --  sources, the analog meters' scales, the OSD chip's select pin and
   --  SPI bus, numbered from 1, the SD card's SPI bus, select and detect
   --  pins with the detect pin's sense, the flash chip's SPI bus and select
   --  pin, the flight log device, the PINIO outputs' pins, configuration
   --  bytes and boxes by permanent id, the motors' pins and the LED strip's
   --  pin. The values given here are the host build's, which has none of
   --  this hardware.
   type PINIO_Bytes is array (0 .. 3) of Interfaces.Unsigned_8;
   type Motor_Bytes is array (0 .. 7) of Interfaces.Unsigned_8;
   type PWM_Input_Bytes is array (0 .. 3) of Interfaces.Unsigned_8;
   type I2C_Pin_Pair is array (1 .. 2) of Interfaces.Unsigned_8;
   type I2C_Pin_List is array (0 .. 2) of I2C_Pin_Pair;

   --  A serial port identifier as the MSP slots take one, -1 for none.
   subtype Serial_Port is Integer range -1 .. 79;

   type Hardware_Defaults is record
      Vbat             : Analog_Input;
      Current          : Analog_Input;
      RSSI             : Analog_Input;
      External1        : Analog_Input;
      Beeper_Tag       : Interfaces.Unsigned_8 := 0;
      Beeper_Inverted  : Boolean := False;
      Beeper_Frequency : Interfaces.Unsigned_16 := 0;
      Voltage_Source   : Interfaces.Unsigned_8 := 0;
      Current_Source   : Interfaces.Unsigned_8 := 2;
      Voltage_Scale    : Interfaces.Unsigned_8 := 110;
      Current_Scale    : Interfaces.Integer_16 := 400;
      OSD_CS_Tag       : Interfaces.Unsigned_8 := 0;
      OSD_SPI_Device   : Interfaces.Unsigned_8 := 0;
      SD_SPI_Device    : Interfaces.Integer_8 := 0;
      SD_Mode          : Interfaces.Unsigned_8 := 0;
      SD_CS_Tag        : Interfaces.Unsigned_8 := 0;
      SD_Detect_Tag    : Interfaces.Unsigned_8 := 0;
      SD_Detect_Low    : Boolean := False;
      Flash_SPI_Device : Interfaces.Unsigned_8 := 0;
      Flash_CS_Tag     : Interfaces.Unsigned_8 := 0;
      --  The board's gyros, and the mask of those it enables by default.
      Gyros            : Gyro_Defaults_List;
      Gyros_Enabled    : Interfaces.Unsigned_8 := 1;
      Blackbox_Device  : Interfaces.Unsigned_8 := 0;
      PINIO_Tags       : PINIO_Bytes := (others => 0);
      PINIO_Configs    : PINIO_Bytes := (others => 1);
      PINIO_Boxes      : PINIO_Bytes := (others => 255);
      Motor_Tags       : Motor_Bytes := (others => 0);
      LED_Strip_Tag    : Interfaces.Unsigned_8 := 0;
      PPM_Tag          : Interfaces.Unsigned_8 := 0;
      PWM_Tags         : PWM_Input_Bytes := (others => 0);
      --  The barometer's bus: SPI when the board names one, else I2C when
      --  it names one, else none with the hardware set to none, with the
      --  bus's device, the chip select or the address, and the conversion
      --  end and reset pins; the reference build's values when unset.
      Baro_Bus_Type    : Interfaces.Unsigned_8 := 2;
      Baro_I2C_Device  : Interfaces.Unsigned_8 := 0;
      Baro_I2C_Address : Interfaces.Unsigned_8 := 0;
      Baro_SPI_Device  : Interfaces.Unsigned_8 := 0;
      Baro_CS_Tag      : Interfaces.Unsigned_8 := 0;
      Baro_EOC_Tag     : Interfaces.Unsigned_8 := 0;
      Baro_XCLR_Tag    : Interfaces.Unsigned_8 := 0;
      Baro_Hardware    : Interfaces.Unsigned_8 := 0;
      --  The compass's bus, device, address or select pin, interrupt pin and
      --  alignment; the reference build's values when the board names none.
      Mag_Bus_Type     : Interfaces.Unsigned_8 := 1;
      Mag_I2C_Device   : Interfaces.Unsigned_8 := 0;
      Mag_I2C_Address  : Interfaces.Unsigned_8 := 0;
      Mag_SPI_Device   : Interfaces.Unsigned_8 := 0;
      Mag_CS_Tag       : Interfaces.Unsigned_8 := 0;
      Mag_EXTI_Tag     : Interfaces.Unsigned_8 := 0;
      Mag_Align        : Interfaces.Unsigned_8 := 0;
      --  The timer pin map, the camera control pin, the board's ADC
      --  converter, numbered from 1, the ADC devices' DMA options, the voltage
      --  meter's divider and multiplier, the current meter's offset and the
      --  ESC serial pin of the board; the reference build's values when unset.
      Timer_Map          : Adaflight.Config_Groups.Timer_Io_Config_Record_List_21 :=
        Adaflight.Config_Groups.Defaults.Timer_Io_Config;
      Camera_Control_Tag : Interfaces.Unsigned_8 := 41;
      ADC_Device         : Interfaces.Integer_8 := 1;
      ADC_DMA_Options    : Adaflight.Config_Groups.Integer_8_List_3 :=
        (1, Interfaces.Integer_8 (-1), Interfaces.Integer_8 (-1));
      Voltage_Divider    : Interfaces.Unsigned_8 := 10;
      Voltage_Multiplier : Interfaces.Unsigned_8 := 1;
      Current_Offset     : Interfaces.Integer_16 := 0;
      --  The first three I2C buses' pins, clock line first.
      I2C_Pins           : I2C_Pin_List := (others => (others => 0));
      --  The UARTs' pins and inverter pins. Software serial ports have none.
      Serial_Pins        : Adaflight.Config_Groups.Serial_Pin_Config_Record :=
        Adaflight.Config_Groups.Defaults.Serial_Pin_Config;
      --  The first three SPI buses' pins and DMA options.
      SPI_Pins           : Adaflight.Config_Groups.Spi_Pin_Config_Record_List_3 :=
        Adaflight.Config_Groups.Defaults.Spi_Pin_Config;
      ESC_Serial_Tag     : Interfaces.Unsigned_8 := 0;
      --  The status LEDs' pins and their inversion bits.
      LED0_Tag           : Interfaces.Unsigned_8 := 0;
      LED1_Tag           : Interfaces.Unsigned_8 := 0;
      LED2_Tag           : Interfaces.Unsigned_8 := 0;
      LED_Inversion      : Interfaces.Unsigned_8 := 0;
      --  The RTC6705 video transmitter's select, power, clock and data pins
      --  and its SPI bus from 1, zero for none.
      VTX_CS_Tag         : Interfaces.Unsigned_8 := 0;
      VTX_Power_Tag      : Interfaces.Unsigned_8 := 0;
      VTX_Clock_Tag      : Interfaces.Unsigned_8 := 0;
      VTX_Data_Tag       : Interfaces.Unsigned_8 := 0;
      VTX_SPI_Device     : Interfaces.Unsigned_8 := 0;
      --  The SPI receiver's default protocol, bus, select, interrupt, bind
      --  and LED pins with the LED's inversion, the ExpressLRS radio's
      --  reset and busy pins, and the CC2500 radio's chip detection and
      --  amplifier pins; none when the board names no SPI receiver.
      RX_SPI_Protocol     : Interfaces.Unsigned_8 := 0;
      RX_SPI_Bus          : Interfaces.Unsigned_8 := 0;
      RX_SPI_CS_Tag       : Interfaces.Unsigned_8 := 0;
      RX_SPI_EXTI_Tag     : Interfaces.Unsigned_8 := 0;
      RX_SPI_Bind_Tag     : Interfaces.Unsigned_8 := 0;
      RX_SPI_LED_Tag      : Interfaces.Unsigned_8 := 0;
      RX_SPI_LED_Inverted : Boolean := False;
      ELRS_Reset_Tag      : Interfaces.Unsigned_8 := 0;
      ELRS_Busy_Tag       : Interfaces.Unsigned_8 := 0;
      CC2500_Chip_Detect  : Boolean := True;
      CC2500_TX_En_Tag    : Interfaces.Unsigned_8 := 0;
      CC2500_LNA_En_Tag   : Interfaces.Unsigned_8 := 0;
      CC2500_Ant_Sel_Tag  : Interfaces.Unsigned_8 := 0;
      --  The ports a fresh configuration's MSP slots name: the board's
      --  first port, the USB one, then the target's MSP UARTs, whose display
      --  one is the OSD's port too.
      MSP_First_Port        : Serial_Port := 20;
      MSP_UART              : Serial_Port := -1;
      MSP_Other_UART        : Serial_Port := -1;
      MSP_Display_Port_UART : Serial_Port := -1;
      --  The ports of the serial receiver, the GPS, the ESC sensor and the
      --  video transmitter, -1 for none, with the receiver's protocol and the
      --  transmitter's kind by the numbers their settings store.
      RX_UART               : Serial_Port := -1;
      RX_Provider           : Interfaces.Unsigned_8 := 9;
      GPS_UART              : Serial_Port := -1;
      ESC_Sensor_UART       : Serial_Port := -1;
      VTX_UART              : Serial_Port := -1;
      VTX_Type              : Interfaces.Unsigned_8 := 0;
      --  The features a fresh configuration enables.
      Features              : Interfaces.Unsigned_32 :=
        Adaflight.Config_Groups.Defaults.Feature_Config.Enabled_Features;
      --  The board's mounting angles in degrees, its mixer by the number its
      --  setting stores and whether its yaw motors are reversed.
      Align_Roll            : Interfaces.Integer_32 := 0;
      Align_Pitch           : Interfaces.Integer_32 := 0;
      Align_Yaw             : Interfaces.Integer_32 := 0;
      Mixer                 : Interfaces.Unsigned_8 := 3;
      Yaw_Motors_Reversed   : Boolean := False;
      --  The motor protocol, DShot burst output, bidirectional telemetry and
      --  bit-banged driver mode, by the numbers their settings store.
      Motor_Protocol        : Interfaces.Unsigned_8 := 7;
      DShot_Burst           : Interfaces.Unsigned_8 := 0;
      DShot_Telemetry       : Interfaces.Unsigned_8 := 0;
      DShot_Bitbang         : Interfaces.Unsigned_8 := 2;
      --  The PID loop's divider of the gyro rate.
      PID_Denom             : Interfaces.Unsigned_8 := 1;
   end record;

   type State is record
      Name                : Identity_Text;
      Manufacturer        : Identity_Text;
      Information_Set     : Boolean := False;
      Information_Updated : Boolean := False;
      Signature           : Signature_Bytes := (others => 0);
      Signature_Set       : Boolean := False;
      Signature_Updated   : Boolean := False;
      Hardware            : Hardware_Defaults;
   end record;

   --  The stored board information taken in as the board starts: the name
   --  and the manufacturer when they are set, the signature when it is set.
   procedure Init (Board : in out State; C : Configuration);

   --  The board's name and manufacturer as the board holds them, stored up
   --  to their lengths with the information marked set.
   procedure Store_Information (C : in out Configuration; Board : State);

   --  The board's signature as the board holds it, stored and marked set.
   procedure Store_Signature (C : in out Configuration; Board : State);

   --  The board configuration's reset: a reset configuration keeps the
   --  information and the signature the board has taken in, and takes the
   --  board's hardware defaults, with a gyro device entry for each of that
   --  many gyros.
   procedure Reset_Config (C : in out Configuration; Board : State; Gyros : Positive := 1);

   --  The board's information as a command set it, stored and taken in
   --  again.
   procedure Persist_Information (C : in out Configuration; Board : in out State);

   --  The board's signature as a command set it, stored and taken in again.
   procedure Persist_Signature (C : in out Configuration; Board : in out State);

end Adaflight.Board_Info;
