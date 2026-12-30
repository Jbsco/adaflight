--  The bus device of the drivers over the board's I2C and SPI buses. A
--  started read or write on SPI runs at once and its bytes wait for the
--  fetch. One on I2C can go on after the call, and the bus reports busy until
--  it ends.
--
--  The detection scans the drivers the board names, the BMP085, the MS5611, the DPS310,
--  the BMP388, the BMP280, the QMP6988 and the LPS22DF so far, and the chip
--  it finds takes the task's calls and gives the samples. The MS5611 takes
--  commands, which go out as they are. The BMP388 and the BMP085 run
--  without an end of conversion pin, and the BMP085's clear pin is a plain
--  output.
with Adaflight.Sensor_Debug;
with Adaflight.STM32.Debug_Values;
with Interfaces;
with Adaflight.Barometer;
with Adaflight.Baro_Detect;
with Adaflight.Baro_Detect.Scan;
with Adaflight.STM32.MCU;
with Adaflight.BMP085;
with Adaflight.BMP280;
with Adaflight.BMP388;
with Adaflight.Board;
with Adaflight.DPS310;
with Adaflight.LPS22DF;
with Adaflight.MS5611;
with Adaflight.QMP6988;
with Adaflight.Build_Features;
with Adaflight.Bytes; use Adaflight.Bytes;
with Adaflight.Pins; use Adaflight.Pins;
with Adaflight.STM32.GPIO;
with Adaflight.STM32.I2C;
with Adaflight.STM32.SPI;
with Adaflight.STM32.Time;
package body Adaflight.STM32.Baro is
   subtype Unsigned_8 is Interfaces.Unsigned_8;
   subtype Unsigned_32 is Interfaces.Unsigned_32;
   subtype Integer_32 is Interfaces.Integer_32;
   use type Adaflight.Baro_Detect.Driver;
   use type Interfaces.Unsigned_8;
   use type Interfaces.Unsigned_16;
   use type Interfaces.Unsigned_32;
   use type Interfaces.Integer_32;
   package GPIO renames Adaflight.STM32.GPIO;
   package I2C renames Adaflight.STM32.I2C;
   package SPI renames Adaflight.STM32.SPI;

   Buffer_Size : constant := 32;
   type Device is limited record
      Use_I2C : Boolean := False;
      I2C_Bus : I2C.Bus := I2C.I2C1;
      Address : Byte := 0;
      SPI_Bus : SPI.Bus := SPI.SPI1;
      CS      : Pin := (Port_A, 0);
      Has_CS  : Boolean := False;
      Buffer  : Byte_Array (0 .. Buffer_Size - 1) := (others => 0);
      Failed  : Boolean := False;
      --  A transfer failed since the last sample.
      Missed  : Boolean := False;
      --  A started I2C transfer's result is still to be taken, and it is a read.
      Pending : Boolean := False;
      Reading : Boolean := False;
   end record;

   function Is_I2C (D : Device) return Boolean is (D.Use_I2C);
   function Is_SPI (D : Device) return Boolean is (not D.Use_I2C and then D.Has_CS);
   function I2C_Address (D : Device) return Byte is (D.Address);
   procedure Set_I2C_Address (D : in out Device; Address : Byte) is
   begin
      D.Address := Address;
   end Set_I2C_Address;
   procedure Prepare_SPI (D : in out Device; Max_Clock_Hz : Unsigned_32) is
   begin
      SPI.Set_Divisor (D.SPI_Bus, SPI.Divider (Max_Clock_Hz));
      GPIO.Set_Low (D.CS);
   end Prepare_SPI;
   procedure Release_SPI (D : in out Device) is
   begin
      GPIO.Set_High (D.CS);
   end Release_SPI;
   procedure Read_Registers (D : in out Device; Register : Byte; Data : in out Byte_Array; OK : out Boolean) is
   begin
      if D.Use_I2C then
         I2C.Read (D.I2C_Bus, D.Address, Register, Data, OK);
      elsif D.Has_CS then
         declare
            Tx : Byte_Array (0 .. Data'Length) := (others => 0);
            Rx : Byte_Array (0 .. Data'Length) := (others => 0);
         begin
            Tx (0) := Register or 16#80#;
            GPIO.Set_Low (D.CS);
            SPI.Transfer (D.SPI_Bus, Tx, Rx);
            GPIO.Set_High (D.CS);
            Data := Rx (1 .. Data'Length);
            OK := True;
         end;
      else
         OK := False;
      end if;
      D.Missed := D.Missed or else not OK;
   end Read_Registers;
   procedure Write_Register (D : in out Device; Register : Byte; Value : Byte; OK : out Boolean) is
   begin
      if D.Use_I2C then
         I2C.Write (D.I2C_Bus, D.Address, Register, Value, OK);
      elsif D.Has_CS then
         declare
            Rx : Byte_Array (0 .. 1) := (others => 0);
         begin
            GPIO.Set_Low (D.CS);
            SPI.Transfer (D.SPI_Bus, (Register and 16#7F#, Value), Rx);
            GPIO.Set_High (D.CS);
            OK := True;
         end;
      else
         OK := False;
      end if;
      D.Missed := D.Missed or else not OK;
   end Write_Register;
   --  A transfer on an I2C bus is started and goes on without a wait. Its
   --  result is taken once the bus is free, and a failed read leaves zeros.
   procedure Start_On_Bus
     (D : in out Device; Reading : Boolean; Register : Byte; Value : Byte; Length : Positive; Started : out Boolean) is
   begin
      if Reading then
         I2C.Start_Read (D.I2C_Bus, I2C.Barometer, D.Address, Register, D.Buffer'Address, Length, Started);
      else
         I2C.Start_Write (D.I2C_Bus, I2C.Barometer, D.Address, Register, Value, Started);
      end if;
      if Started then
         D.Pending := True;
         D.Reading := Reading;
      end if;
   end Start_On_Bus;
   procedure Start_Read (D : in out Device; Register : Byte; Length : Positive; Started : out Boolean) is
      OK : Boolean;
   begin
      if Length > Buffer_Size then
         Started := False;
      elsif D.Use_I2C then
         Start_On_Bus (D, True, Register, 0, Length, Started);
      else
         Read_Registers (D, Register, D.Buffer (0 .. Length - 1), OK);
         D.Failed := not OK;
         Started := True;
      end if;
   end Start_Read;
   procedure Start_Write (D : in out Device; Register : Byte; Value : Byte; Started : out Boolean) is
      OK : Boolean;
   begin
      if D.Use_I2C then
         Start_On_Bus (D, False, Register, Value, 1, Started);
      else
         Write_Register (D, Register, Value, OK);
         D.Failed := not OK;
         Started := True;
      end if;
   end Start_Write;
   procedure Check_Busy (D : in out Device; Busy : out Boolean; Error : out Boolean) is
      Bad : Boolean;
   begin
      Busy := False;
      if D.Use_I2C then
         I2C.Check (D.I2C_Bus, I2C.Barometer, Busy, Bad);
         if D.Pending and then not Busy then
            D.Pending := False;
            D.Failed := Bad;
            D.Missed := D.Missed or else Bad;
            if Bad and then D.Reading then
               D.Buffer := (others => 0);
            end if;
         end if;
      end if;
      Error := D.Failed;
   end Check_Busy;
   procedure Fetch (D : in out Device; Data : out Byte_Array) is
   begin
      Data := (others => 0);
      if Data'Length <= Buffer_Size then
         Data := D.Buffer (0 .. Data'Length - 1);
      end if;
   end Fetch;
   --  A command sent as it is: an SPI read without the read bit and a write
   --  without the mask.
   procedure Raw_Read (D : in out Device; Command : Byte; Data : in out Byte_Array; OK : out Boolean) is
   begin
      if D.Use_I2C then
         I2C.Read (D.I2C_Bus, D.Address, Command, Data, OK);
      elsif D.Has_CS then
         declare
            Tx : Byte_Array (0 .. Data'Length) := (others => 0);
            Rx : Byte_Array (0 .. Data'Length) := (others => 0);
         begin
            Tx (0) := Command;
            GPIO.Set_Low (D.CS);
            SPI.Transfer (D.SPI_Bus, Tx, Rx);
            GPIO.Set_High (D.CS);
            Data := Rx (1 .. Data'Length);
            OK := True;
         end;
      else
         OK := False;
      end if;
      D.Missed := D.Missed or else not OK;
   end Raw_Read;
   procedure Raw_Write (D : in out Device; Command : Byte; Value : Byte; OK : out Boolean) is
   begin
      if D.Use_I2C then
         --  An MS5611 command on I2C is one byte.
         I2C.Write (D.I2C_Bus, D.Address, I2C.No_Register, Command, OK);
      elsif D.Has_CS then
         declare
            Rx : Byte_Array (0 .. 1) := (others => 0);
         begin
            GPIO.Set_Low (D.CS);
            SPI.Transfer (D.SPI_Bus, (Command, Value), Rx);
            GPIO.Set_High (D.CS);
            OK := True;
         end;
      else
         OK := False;
      end if;
      D.Missed := D.Missed or else not OK;
   end Raw_Write;
   procedure Raw_Start_Read (D : in out Device; Command : Byte; Length : Positive; Started : out Boolean) is
      OK : Boolean;
   begin
      if Length > Buffer_Size then
         Started := False;
      elsif D.Use_I2C then
         Start_On_Bus (D, True, Command, 0, Length, Started);
      else
         Raw_Read (D, Command, D.Buffer (0 .. Length - 1), OK);
         D.Failed := not OK;
         Started := True;
      end if;
   end Raw_Start_Read;
   procedure Raw_Start_Write (D : in out Device; Command : Byte; Value : Byte; Started : out Boolean) is
      OK : Boolean;
   begin
      if D.Use_I2C then
         Start_On_Bus (D, False, I2C.No_Register, Command, 1, Started);
      else
         Raw_Write (D, Command, Value, OK);
         D.Failed := not OK;
         Started := True;
      end if;
   end Raw_Start_Write;
   procedure Register_Device (D : in out Device) is null;
   procedure Delay_Ms (D : in out Device; Ms : Natural) is
      pragma Unreferenced (D);
   begin
      Adaflight.STM32.Time.Delay_Ms (Ms);
   end Delay_Ms;

   package BMP280 is new Adaflight.BMP280
     (Bus_Device => Device, Is_I2C => Is_I2C, Is_SPI => Is_SPI, I2C_Address => I2C_Address,
      Set_I2C_Address => Set_I2C_Address, Prepare_SPI => Prepare_SPI, Release_SPI => Release_SPI,
      Read_Registers => Read_Registers, Write_Register => Write_Register, Start_Read => Start_Read,
      Start_Write => Start_Write, Check_Busy => Check_Busy, Fetch => Fetch, Register_Device => Register_Device,
      Delay_Ms => Delay_Ms);

   package DPS310 is new Adaflight.DPS310
     (Bus_Device => Device, Is_I2C => Is_I2C, Is_SPI => Is_SPI, I2C_Address => I2C_Address,
      Set_I2C_Address => Set_I2C_Address, Prepare_SPI => Prepare_SPI, Release_SPI => Release_SPI,
      Read_Registers => Read_Registers, Write_Register => Write_Register, Start_Read => Start_Read,
      Check_Busy => Check_Busy, Fetch => Fetch, Register_Device => Register_Device, Delay_Ms => Delay_Ms);

   --  The identity of an SPL07-003, which the DPS310 driver also finds, and
   --  the variant the detection names an SPA06-003 from.
   SPL07_Id      : constant Byte := 16#11#;
   SPL07_Variant : constant Byte := 1;
   procedure Delay_Us (D : in out Device; Us : Natural) is
      pragma Unreferenced (D);
   begin
      Adaflight.STM32.Time.Delay_Us (Us);
   end Delay_Us;

   package MS5611 is new Adaflight.MS5611
     (Bus_Device => Device, Is_I2C => Is_I2C, Is_SPI => Is_SPI, I2C_Address => I2C_Address,
      Set_I2C_Address => Set_I2C_Address, Prepare_SPI => Prepare_SPI, Release_SPI => Release_SPI,
      Raw_Read => Raw_Read, Raw_Write => Raw_Write, Raw_Start_Read => Raw_Start_Read,
      Raw_Start_Write => Raw_Start_Write, Check_Busy => Check_Busy, Fetch => Fetch,
      Register_Device => Register_Device, Delay_Ms => Delay_Ms, Delay_Us => Delay_Us);

   procedure No_EOC_Interrupt (D : in out Device) is null;

   package BMP388 is new Adaflight.BMP388
     (Bus_Device => Device, Is_I2C => Is_I2C, Is_SPI => Is_SPI, I2C_Address => I2C_Address,
      Set_I2C_Address => Set_I2C_Address, Prepare_SPI => Prepare_SPI, Release_SPI => Release_SPI,
      Enable_EOC_Interrupt => No_EOC_Interrupt, Release_EOC_Interrupt => No_EOC_Interrupt,
      Read_Registers => Read_Registers, Write_Register => Write_Register, Start_Read => Start_Read,
      Start_Write => Start_Write, Check_Busy => Check_Busy, Fetch => Fetch, Register_Device => Register_Device,
      Delay_Ms => Delay_Ms);

   procedure Millis (D : in out Device; Now : out Unsigned_32) is
      pragma Unreferenced (D);
   begin
      Now := Adaflight.STM32.Time.Millis;
   end Millis;

   package LPS22DF is new Adaflight.LPS22DF
     (Bus_Device => Device, Is_I2C => Is_I2C, Is_SPI => Is_SPI, I2C_Address => I2C_Address,
      Set_I2C_Address => Set_I2C_Address, Prepare_SPI => Prepare_SPI, Release_SPI => Release_SPI,
      Read_Registers => Read_Registers, Write_Register => Write_Register, Start_Read => Start_Read,
      Check_Busy => Check_Busy, Fetch => Fetch, Register_Device => Register_Device, Delay_Ms => Delay_Ms,
      Millis => Millis);

   package QMP6988 is new Adaflight.QMP6988
     (Bus_Device => Device, Is_I2C => Is_I2C, Is_SPI => Is_SPI, I2C_Address => I2C_Address,
      Set_I2C_Address => Set_I2C_Address, Prepare_SPI => Prepare_SPI, Return_CS => Release_SPI,
      Read_Registers => Read_Registers, Write_Register => Write_Register, Start_Read => Start_Read,
      Start_Write => Start_Write, Check_Busy => Check_Busy, Fetch => Fetch, Register_Device => Register_Device,
      Delay_Ms => Delay_Ms);

   --  The BMP085's pins: the clear pin as an output, and no end of
   --  conversion pin, which reads low and has no interrupt.
   procedure Pin_Init (D : in out Device; Tag : Byte; Owner : Byte) is null;
   procedure Pin_Output (D : in out Device; Tag : Byte) is
      pragma Unreferenced (D);
   begin
      if Tag /= 0 then
         GPIO.Enable_Port (Pin_Of (Natural (Tag)).Port);
         GPIO.Set_Output (Pin_Of (Natural (Tag)));
      end if;
   end Pin_Output;
   procedure Pin_High (D : in out Device; Tag : Byte) is
      pragma Unreferenced (D);
   begin
      if Tag /= 0 then
         GPIO.Set_High (Pin_Of (Natural (Tag)));
      end if;
   end Pin_High;
   procedure Pin_Low (D : in out Device; Tag : Byte) is
      pragma Unreferenced (D);
   begin
      if Tag /= 0 then
         GPIO.Set_Low (Pin_Of (Natural (Tag)));
      end if;
   end Pin_Low;
   procedure Pin_Read (D : in out Device; Tag : Byte; High : out Boolean) is
      pragma Unreferenced (D, Tag);
   begin
      High := False;
   end Pin_Read;
   procedure Pin_Release (D : in out Device; Tag : Byte) is null;
   procedure No_Interrupt (D : in out Device) is null;
   procedure No_Pin_Interrupt (D : in out Device; Tag : Byte) is null;

   package BMP085 is new Adaflight.BMP085
     (Bus_Device => Device, Is_I2C => Is_I2C, I2C_Address => I2C_Address, Set_I2C_Address => Set_I2C_Address,
      Read_Registers => Read_Registers, Start_Write => Start_Write, Start_Read => Start_Read,
      Check_Busy => Check_Busy, Fetch => Fetch, Register_Device => Register_Device, Delay_Ms => Delay_Ms,
      Delay_Us => Delay_Us, Init_Pin => Pin_Init, Config_Pin => Pin_Output, Pin_High => Pin_High,
      Pin_Low => Pin_Low, Read_Pin => Pin_Read, Release_Pin => Pin_Release, Interrupt_Init => No_Interrupt,
      Interrupt_Config => No_Pin_Interrupt, Interrupt_Enable => No_Pin_Interrupt,
      Interrupt_Release => No_Pin_Interrupt);

   type Chip_Kind is
     (No_Chip, BMP280_Chip, DPS310_Chip, MS5611_Chip, BMP388_Chip, LPS22DF_Chip, QMP6988_Chip, BMP085_Chip);
   Dev         : Device;
   Kind        : Chip_Kind := No_Chip;
   Chip        : BMP280.State;
   DPS         : DPS310.State;
   MS          : MS5611.State;
   B388        : BMP388.State;
   LPS         : LPS22DF.State;
   QMP         : QMP6988.State;
   B085        : BMP085.State;
   Task_Device : Adaflight.Barometer_Task.Device;
   Task_State  : Adaflight.Barometer_Task.State;
   Baro_State  : Adaflight.Barometer.State;
   Settings    : Adaflight.Barometer.Settings;
   Found       : Boolean := False;
   Virtual     : Boolean := False;
   Hardware_Id : Byte := Adaflight.Baro_Detect.Hardware_None;

   --  The scan's bus selection over the board's buses, and the chip probe
   --  of each driver the board names.
   procedure Set_I2C_Instance (D : in out Device; Instance : Byte; OK : out Boolean) is
   begin
      OK := Instance in 1 .. 4 and then I2C.Started (I2C.Bus'Val (Instance - 1));
      if OK then
         D.I2C_Bus := I2C.Bus'Val (Instance - 1);
         D.Use_I2C := True;
      end if;
   end Set_I2C_Instance;
   procedure Set_SPI_Instance (D : in out Device; Instance : Byte; OK : out Boolean) is
   begin
      OK := Instance in 1 .. 6 and then SPI.Started (SPI.Bus'Val (Instance - 1));
      if OK then
         D.SPI_Bus := SPI.Bus'Val (Instance - 1);
         SPI.Register (D.SPI_Bus);
         D.Use_I2C := False;
      end if;
   end Set_SPI_Instance;
   procedure Set_CS_Pin (D : in out Device; Tag : Byte) is
   begin
      D.Has_CS := Tag /= 0;
      if D.Has_CS then
         D.CS := Pin_Of (Natural (Tag));
         GPIO.Enable_Port (D.CS.Port);
         GPIO.Set_Output (D.CS);
         GPIO.Set_High (D.CS);
      end if;
   end Set_CS_Pin;
   procedure Detect_Chip
     (D : in out Device; Which : Adaflight.Baro_Detect.Driver; EOC_Tag, XCLR_Tag : Byte; Found : out Boolean;
      Variant : out Byte)
   is
      pragma Unreferenced (EOC_Tag);
   begin
      Variant := 0;
      Found := False;
      if Which = Adaflight.Baro_Detect.BMP085 and then Adaflight.Board.Baro_BMP085 then
         BMP085.Detect (D, (XCLR_Tag => XCLR_Tag, EOC_Tag => 0), B085, Found, Task_Device);
         if Found then
            Kind := BMP085_Chip;
         end if;
      elsif Which = Adaflight.Baro_Detect.BMP280 and then Adaflight.Board.Baro_BMP280 then
         BMP280.Detect (D, Chip, Found, Task_Device);
         if Found then
            Kind := BMP280_Chip;
         end if;
      elsif Which = Adaflight.Baro_Detect.DPS310 and then Adaflight.Board.Baro_DPS310 then
         DPS310.Detect (D, DPS, Found, Task_Device);
         if Found then
            Kind := DPS310_Chip;
            Variant := (if DPS.Chip_Id = SPL07_Id then SPL07_Variant else 0);
         end if;
      elsif Which = Adaflight.Baro_Detect.MS5611 and then Adaflight.Board.Baro_MS5611 then
         MS5611.Detect (D, MS, Found, Task_Device);
         if Found then
            Kind := MS5611_Chip;
         end if;
      elsif Which = Adaflight.Baro_Detect.BMP388 and then Adaflight.Board.Baro_BMP388 then
         BMP388.Detect (D, B388, False, Found, Task_Device);
         if Found then
            Kind := BMP388_Chip;
         end if;
      elsif Which = Adaflight.Baro_Detect.LPS22DF and then Adaflight.Board.Baro_LPS22DF then
         LPS22DF.Detect (D, LPS, Found, Task_Device);
         if Found then
            Kind := LPS22DF_Chip;
         end if;
      elsif Which = Adaflight.Baro_Detect.QMP6988 and then Adaflight.Board.Baro_QMP6988 then
         QMP6988.Detect (D, QMP, Found, Task_Device);
         if Found then
            Kind := QMP6988_Chip;
         end if;
      end if;
   end Detect_Chip;

   package Scan is new Adaflight.Baro_Detect.Scan
     (Bus_Device => Device, Set_I2C_Instance => Set_I2C_Instance, Set_I2C_Address => Set_I2C_Address,
      Set_SPI_Instance => Set_SPI_Instance, Set_CS_Pin => Set_CS_Pin, Detect_Chip => Detect_Chip);

   procedure Init (C : Adaflight.Config_Groups.Configuration) is
      B : constant Adaflight.Baro_Detect.Build :=
        (Drivers => (Adaflight.Baro_Detect.BMP280 => Adaflight.Board.Baro_BMP280,
                     Adaflight.Baro_Detect.DPS310 => Adaflight.Board.Baro_DPS310,
                     Adaflight.Baro_Detect.MS5611 => Adaflight.Board.Baro_MS5611,
                     Adaflight.Baro_Detect.BMP388 => Adaflight.Board.Baro_BMP388,
                     Adaflight.Baro_Detect.LPS22DF => Adaflight.Board.Baro_LPS22DF,
                     Adaflight.Baro_Detect.QMP6988 => Adaflight.Board.Baro_QMP6988,
                     Adaflight.Baro_Detect.BMP085 => Adaflight.Board.Baro_BMP085,
                     others                       => False),
         SPA06 => Adaflight.Board.Baro_SPA06, I2C => True, SPI => True);
      Bus : constant Adaflight.Baro_Detect.Bus_Config :=
        (Bus_Type    => C.Barometer_Config.Baro_Bus_Type,
         I2C_Device  => C.Barometer_Config.Baro_I2c_Device,
         I2C_Address => C.Barometer_Config.Baro_I2c_Address,
         SPI_Device  => C.Barometer_Config.Baro_Spi_Device,
         SPI_CS      => C.Barometer_Config.Baro_Spi_Csn,
         EOC_Tag     => C.Barometer_Config.Baro_Eoc_Tag,
         XCLR_Tag    => C.Barometer_Config.Baro_Xclr_Tag);
      Drift : constant Integer := Integer (C.Barometer_Config.Baro_Temp_Drift_Cm_Per10_C);
   begin
      Found := False;
      Kind := No_Chip;
      Hardware_Id := Adaflight.Baro_Detect.Hardware_None;
      if not Adaflight.Build_Features.Barometer then
         return;
      end if;
      Adaflight.Barometer.Init (Baro_State);
      Settings := (Temperature_Drift_Cm_Per_10C => Integer'Max (-500, Integer'Min (500, Drift)),
                   Virtual_Device => False);
      if Adaflight.STM32.MCU.Simulated then
         Found := True;
         Virtual := True;
         Settings.Virtual_Device := True;
         Hardware_Id := Adaflight.Baro_Detect.Named (Adaflight.Baro_Detect.Virtual, 0, False);
         Task_Device := (Combined_Read => True, Temperature_Delay_Us => 10_000, Pressure_Delay_Us => 10_000);
         return;
      end if;
      if Adaflight.Board.Baro_I2C_Device = 0 and then Adaflight.Board.Baro_SPI_Device = 0 then
         return;
      end if;
      Scan.Detect (Dev, B, Bus, C.Barometer_Config.Baro_Hardware, Hardware_Id, Found);
      if not Found then
         Hardware_Id := Adaflight.Baro_Detect.Hardware_None;
      end if;
      Dev.Missed := False;
   end Init;

   function Live return Boolean is (Adaflight.Build_Features.Barometer and then Found);

   function Detected return Boolean is (Live);
   function Hardware return Unsigned_8 is (Hardware_Id);
   function Bus_Type return Unsigned_8 is
     (if not Live or else Virtual then 0 elsif Dev.Use_I2C then Adaflight.Baro_Detect.Bus_I2C else Adaflight.Baro_Detect.Bus_SPI);
   function Bus_Number return Natural is
     (if not Live or else Virtual then 0 elsif Dev.Use_I2C then I2C.Bus'Pos (Dev.I2C_Bus) + 1 else SPI.Bus'Pos (Dev.SPI_Bus) + 1);
   function Bus_Address return Unsigned_8 is (if Live and then Dev.Use_I2C then Dev.Address else 0);

   procedure Update
     (Now_Us : Adaflight.Scheduler.Time_Us; Report : out Adaflight.Barometer_Task.Report;
      Next_State_Us : out Integer_32)
   is
      Done        : Boolean := False;
      Pressure    : Integer_32 := 0;
      Temperature : Adaflight.Barometer.Temperature_Centi := Baro_State.Temperature;
      Bus_Busy    : Boolean := False;
      Ignore      : Boolean;
      Restarts    : constant Unsigned_16 := I2C.Restarts;
   begin
      Report := (Sleep_Us => 0, others => <>);
      Next_State_Us := -1;
      if not Live then
         return;
      end if;
      if not Virtual then
         Check_Busy (Dev, Bus_Busy, Ignore);
      end if;
      if Bus_Busy then
         null;
      elsif Virtual then
         Done := True;
         if Adaflight.Barometer_Task.Takes_Sample (Task_State, Done) then
            Adaflight.STM32.MCU.Simulator_Pressure (Pressure);
            Temperature := 2_500;
         end if;
      else
         case Kind is
            when DPS310_Chip =>
               if Adaflight.Board.Baro_DPS310 then
                  DPS310.Device_Call (Dev, DPS, Adaflight.Barometer_Task.Call (Task_State), Done);
               end if;
            when MS5611_Chip =>
               if Adaflight.Board.Baro_MS5611 then
                  MS5611.Device_Call (Dev, MS, Adaflight.Barometer_Task.Call (Task_State), Done);
               end if;
            when BMP388_Chip =>
               if Adaflight.Board.Baro_BMP388 then
                  BMP388.Device_Call (Dev, B388, Adaflight.Barometer_Task.Call (Task_State), Done);
               end if;
            when LPS22DF_Chip =>
               if Adaflight.Board.Baro_LPS22DF then
                  LPS22DF.Device_Call (Dev, LPS, Adaflight.Barometer_Task.Call (Task_State), Done);
               end if;
            when QMP6988_Chip =>
               if Adaflight.Board.Baro_QMP6988 then
                  QMP6988.Device_Call (Dev, QMP, Adaflight.Barometer_Task.Call (Task_State), Done);
               end if;
            when BMP085_Chip =>
               if Adaflight.Board.Baro_BMP085 then
                  BMP085.Device_Call (Dev, B085, Adaflight.Barometer_Task.Call (Task_State), Done);
               end if;
            when BMP280_Chip | No_Chip =>
               if Adaflight.Board.Baro_BMP280 then
                  BMP280.Device_Call (Dev, Chip, Adaflight.Barometer_Task.Call (Task_State), Done);
               end if;
         end case;
         if Adaflight.Barometer_Task.Takes_Sample (Task_State, Done) then
            if Dev.Missed then
               Pressure := 0;
               Dev.Missed := False;
            elsif Kind = DPS310_Chip and then Adaflight.Board.Baro_DPS310 then
               DPS310.Calculate (DPS, Pressure, Temperature);
            elsif Kind = MS5611_Chip and then Adaflight.Board.Baro_MS5611 then
               MS5611.Calculate (MS, Pressure, Temperature);
            elsif Kind = BMP388_Chip and then Adaflight.Board.Baro_BMP388 then
               BMP388.Calculate (B388, Pressure, Temperature);
            elsif Kind = LPS22DF_Chip and then Adaflight.Board.Baro_LPS22DF then
               LPS22DF.Calculate (LPS, Pressure, Temperature);
            elsif Kind = QMP6988_Chip and then Adaflight.Board.Baro_QMP6988 then
               QMP6988.Calculate (QMP, Pressure, Temperature);
            elsif Kind = BMP085_Chip and then Adaflight.Board.Baro_BMP085 then
               BMP085.Calculate (B085, Pressure, Temperature);
            elsif Adaflight.Board.Baro_BMP280 then
               BMP280.Calculate (Chip, Pressure, Temperature);
            end if;
            Temperature := Adaflight.Barometer.Temperature_Centi'Max
              (Adaflight.Barometer.Temperature_Centi'First,
               Adaflight.Barometer.Temperature_Centi'Min (Adaflight.Barometer.Temperature_Centi'Last, Temperature));
         end if;
      end if;
      Adaflight.Barometer_Task.Step
        (Task_State, Baro_State, Settings, Task_Device, Now_Us, Bus_Busy => Bus_Busy, Done => Done,
         Pressure => Pressure, Temperature => Temperature, R => Report);
      Adaflight.Sensor_Debug.Record_Baro (Adaflight.STM32.Debug_Values.State, Task_State, Baro_State);
      if not Bus_Busy then
         --  A run that restarted a bus does not count toward its phase's longest one.
         Adaflight.Barometer_Task.Finish
           (Task_State, Report.Ran, (if I2C.Restarts = Restarts then Adaflight.STM32.Time.Micros - Now_Us else 0),
            Next_State_Us);
      end if;
   end Update;

   procedure Start_Calibration is
   begin
      if Live then
         Adaflight.Barometer.Start_Calibration (Baro_State, Settings);
      end if;
   end Start_Calibration;
   procedure Set_Ground_Level is
   begin
      if Live then
         Adaflight.Barometer.Set_Ground_Level (Baro_State);
      end if;
   end Set_Ground_Level;
   function Calibrated return Boolean is (Live and then Baro_State.Calibrated);
   function Altitude_Cm return Float is
     (Float'Max (-4.0e7, Float'Min (4.0e7, Baro_State.Altitude)));
   function Temperature_Centi return Integer_32 is (Baro_State.Temperature);
   function Pressure return Integer_32 is (Baro_State.Pressure);
   function Sample_Time_Us return Unsigned_32 is (Unsigned_32 (Baro_State.Last_Data_Time_Us));
   function Interval_Us return Integer_32 is (Baro_State.Data_Interval_Us);
end Adaflight.STM32.Baro;
