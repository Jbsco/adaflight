with System.Storage_Elements;
with Adaflight.Acc_Detect;
with Adaflight.Board;
with Adaflight.Bytes; use Adaflight.Bytes;
with Adaflight.Gyro_Detect;
with Adaflight.Gyro_Start;
with Adaflight.MPU_Gyro;
with Adaflight.MPU_Gyro.BMI270;
with Adaflight.MPU_Gyro.ICM20689;
with Adaflight.MPU_Gyro.ICM426xx;
with Adaflight.MPU_Gyro.ICM456xx;
with Adaflight.MPU_Gyro.LSM6DSO;
with Adaflight.MPU_Gyro.LSM6DSV16X;
with Adaflight.MPU_Gyro.MPU6000;
with Adaflight.MPU_Gyro.MPU6500;
with Adaflight.MPU_Gyro.MPU9250;
with Adaflight.Pins; use Adaflight.Pins;
with Adaflight.STM32.EXTI;
with Adaflight.STM32.EXTI_Dispatch;
with Adaflight.STM32.GPIO;
with Adaflight.STM32.Gyro_Clock;
with Adaflight.STM32.Platform;
with Adaflight.STM32.SPI;
with Adaflight.STM32.SPI.Streams;
with Adaflight.STM32.Time;
package body Adaflight.STM32.Gyro_Chip is
   --  A gyro's bus from the board's configuration, SPI1 when it names none.
   function Bus_Of (Device_Number : Natural) return SPI.Bus is
     (if Device_Number in 1 .. 6 then SPI.Bus'Val (Device_Number - 1) else SPI.SPI1);
   --  The board's gyros by position.
   subtype Gyro_Position is Natural range 0 .. Adaflight.Board.Gyro_Count - 1;
   use type Interfaces.Unsigned_8;
   use type Interfaces.Unsigned_32;
   use type Interfaces.Integer_32;
   use type SPI.Bus;
   Read_Bit : constant Byte := 16#80#;

   --  A gyro's SPI device: its position, its bus and whether it took that
   --  bus, its select pin, its data ready line and whether the board has that
   --  line, the bytes the last transfer brought in, the place in the layer's
   --  buffer its first byte goes to, and whether an initialization read
   --  failed. The first gyro's values stand until a second gyro's detection
   --  sets its own.
   type Device is limited record
      Index    : Natural := 0;
      Bus      : SPI.Bus := Bus_Of (Adaflight.Board.Gyro_1_SPI_Device);
      Attached : Boolean := False;
      Has_Line : Boolean := True;
      CS     : Pin := Adaflight.Board.Gyro_1_CS_Pin;
      Line   : Pin := Adaflight.Board.Gyro_1_EXTI_Pin;
      Rx     : Byte_Array (0 .. 15) := (others => 0);
      Filled : Natural range 0 .. 16 := 0;
      Offset : Natural range 0 .. 1 := 1;
      Failed : Boolean := False;
   end record;

   procedure Preinit_CS (D : in out Device; Tag : Byte);
   procedure Attach_Bus (D : in out Device; Instance : Byte; OK : out Boolean);
   procedure Prepare_CS (D : in out Device; Index : Byte);
   procedure Release_CS (D : in out Device);
   procedure Divider (D : in out Device; Hz : Unsigned_32; Divisor : out Unsigned_16);
   procedure Set_Divisor (D : in out Device; Divisor : Unsigned_16);
   procedure Probe_Chip (D : in out Device; Index : Positive; Sensor : out Byte);
   procedure Register_Device (D : in out Device);
   procedure Millis (D : in out Device; Now : out Unsigned_32);
   procedure Delay_Ms (D : in out Device; Ms : Natural);
   procedure Enable_Interrupt (D : in out Device);
   procedure Cycle_Count (D : in out Device; Now : out Unsigned_32);
   procedure Start_Sequence (D : in out Device; Data : Byte_Array; Completion : Boolean);
   procedure Wait (D : in out Device);
   procedure Fetch (D : in out Device; Data : out Byte_Array);
   function Uses_DMA (D : Device) return Boolean;
   procedure Read_Registers (D : in out Device; Register : Byte; Data : in out Byte_Array; OK : out Boolean);
   procedure Write_Register (D : in out Device; Register : Byte; Value : Byte);
   procedure Read_Register (D : in out Device; Register : Byte; Value : out Byte);
   procedure Delay_Us (D : in out Device; Us : Natural);
   procedure Failure (D : in out Device);
   procedure Clock_In (D : in out Device; Started : out Boolean);
   procedure Write_Buffer (D : in out Device; Register : Byte; Data : Byte_Array);
   procedure Set_CS (D : in out Device; High : Boolean);

   package Layer is new Adaflight.MPU_Gyro
     (SPI_Device       => Device,
      Chip_Count       => 10,
      Preinit_CS       => Preinit_CS,
      Attach_Bus       => Attach_Bus,
      Prepare_CS       => Prepare_CS,
      Release_CS       => Release_CS,
      Divider          => Divider,
      Set_Divisor      => Set_Divisor,
      Probe_Chip       => Probe_Chip,
      Register_Device  => Register_Device,
      Millis           => Millis,
      Delay_Ms         => Delay_Ms,
      Enable_Interrupt => Enable_Interrupt,
      Cycle_Count      => Cycle_Count,
      Start_Sequence   => Start_Sequence,
      Wait             => Wait,
      Fetch            => Fetch,
      Uses_DMA         => Uses_DMA,
      Read_Registers   => Read_Registers);
   package LSM6DSV is new Layer.LSM6DSV16X
     (Write_Register => Write_Register,
      Read_Register  => Read_Register,
      Delay_Us       => Delay_Us,
      Failure        => Failure);
   package ICM20689 is new Layer.ICM20689
     (Write_Register => Write_Register,
      Read_Register  => Read_Register,
      Delay_Us       => Delay_Us);
   package MPU6000 is new Layer.MPU6000
     (Write_Register   => Write_Register,
      Read_Register    => Read_Register,
      Delay_Us         => Delay_Us,
      Micros_To_Cycles => Time.Micros_To_Cycles,
      Failure          => Failure);
   package MPU6500 is new Layer.MPU6500
     (Write_Register     => Write_Register,
      Read_Register      => Read_Register,
      Bus_Write_Register => Write_Register,
      Delay_Us           => Delay_Us);
   package MPU9250 is new Layer.MPU9250
     (Write_Buffer  => Write_Register,
      Read_Buffer   => Read_Register,
      Read_Register => Read_Register,
      Delay_Us      => Delay_Us,
      Failure       => Failure);
   package LSM6DSO is new Layer.LSM6DSO
     (Write_Register => Write_Register,
      Delay_Us       => Delay_Us);
   package BMI270 is new Layer.BMI270
     (Align_As_ICM   => Adaflight.Board.BMI270_Align_As_ICM,
      Read_Masked    => Read_Registers,
      Write_Register => Write_Register,
      Write_Buffer   => Write_Buffer,
      Set_CS         => Set_CS);
   package ICM426xx is new Layer.ICM426xx
     (External_Clock => Adaflight.Board.Gyro_Clkin,
      Write_Register => Write_Register,
      Read_Register  => Read_Register,
      Start_Clock_In => Clock_In);
   package ICM456xx is new Layer.ICM456xx
     (Write_Register   => Write_Register,
      Read_Register    => Read_Register,
      Write_Buffer     => Write_Buffer,
      Read_Masked      => Read_Registers,
      Delay_Us         => Delay_Us,
      Micros_To_Cycles => Time.Micros_To_Cycles);

   --  Whether the board builds the LSM6DSV16X family's driver, and whether
   --  a sensor code is one of its chips.
   LSM_Built : constant Boolean :=
     Adaflight.Board.Gyro_LSM6DSV16X or else Adaflight.Board.Gyro_LSM6DSV32X
     or else Adaflight.Board.Gyro_LSM6DSK320X;
   function Is_LSM (Sensor : Byte) return Boolean is
     (Sensor in LSM6DSV.Sensor_LSM6DSV16X | LSM6DSV.Sensor_LSM6DSK320X | LSM6DSV.Sensor_LSM6DSV32X);

   use type Layer.Read_Mode;
   type Device_List is array (Gyro_Position) of Device;
   type State_List is array (Gyro_Position) of Layer.State;
   type Latch_List is array (Gyro_Position) of LSM6DSV.Sample_Latch;
   type Flag_List is array (Gyro_Position) of Boolean;
   Devices     : Device_List;
   States      : State_List;
   Latches     : Latch_List;
   Found_Gyros : Flag_List := (others => False);
   --  The gyros started for reads, the enabled ones.
   In_Use      : Flag_List := (others => False);
   --  The first enabled gyro, which gives the accelerometer's readings, the
   --  read mode, the interrupt counts and the temperature.
   Active      : Gyro_Position := 0;
   Polled_Temperature : Interfaces.Integer_16 := Interfaces.Integer_16'First;

   --  Reads by DMA, one per data ready interrupt: whether the interrupt may
   --  start one, and whether a started one awaits its collection by the gyro
   --  task with the select pin low. The bytes out and in are in memory that
   --  the streams reach, the received ones with a word past the layer's
   --  buffer for a full read placed from 1. The collected ones are that
   --  buffer.
   type Sent_Bytes is array (Layer.Buffer_Bytes'Range) of Byte with Volatile_Components, Alignment => 4;
   type Sent_List is array (Gyro_Position) of Sent_Bytes;
   type Received_Words is array (0 .. 4) of Unsigned_32 with Volatile_Components;
   type Received_List is array (Gyro_Position) of Received_Words;
   type Sample_Words is array (0 .. 3) of Unsigned_32;
   type Sample_List is array (Gyro_Position) of Sample_Words;
   type Volatile_Flag_List is array (Gyro_Position) of Boolean with Volatile_Components;
   Sent      : Sent_List with Linker_Section => Adaflight.STM32.Platform.DMA_Section;
   Received  : Received_List with Linker_Section => Adaflight.STM32.Platform.DMA_Section;
   Samples   : Sample_List := (others => (others => 0));
   Armed     : Volatile_Flag_List := (others => False);
   In_Flight : Volatile_Flag_List := (others => False);
   --  50 us, over twice a 16-byte read at 5.25 MHz, the slowest clock of
   --  these reads.
   Read_Limit : constant := 50 * Time.Cycles_Per_Us;
   --  Gyro task runs in a row that found no read begun, and how many of
   --  them leave a gyro to polled transfers: a data ready line gives each
   --  run a read.
   Idle_Limit : constant := 8;
   type Idle_Count is range 0 .. Idle_Limit;
   type Idle_List is array (Gyro_Position) of Idle_Count;
   Idle_Runs  : Idle_List := (others => 0);

   --  A data ready line's callback counts and times the sample in the
   --  layer: one for the first gyro and one for the last of the board's.
   procedure Data_Ready is
   begin
      if Adaflight.Board.Gyro_LSM6DSO and then States (0).Sensor = LSM6DSO.Sensor_LSM6DSO then
         LSM6DSO.Interrupt (States (0));
      else
         Layer.Interrupt (Devices (0), States (0));
      end if;
   end Data_Ready;

   procedure Data_Ready_Second is
   begin
      if Adaflight.Board.Gyro_LSM6DSO and then States (Gyro_Position'Last).Sensor = LSM6DSO.Sensor_LSM6DSO then
         LSM6DSO.Interrupt (States (Gyro_Position'Last));
      else
         Layer.Interrupt (Devices (Gyro_Position'Last), States (Gyro_Position'Last));
      end if;
   end Data_Ready_Second;

   --  A BMI270 asks for 2 us with its select pin high between accesses, and
   --  an MPU6000 missed reads after 1 us. A read by DMA can follow another at
   --  once, so a select on a board with those reads waits for the rest of
   --  2 us.
   Idle_Time : constant := 2 * Time.Cycles_Per_Us;
   type Cycle_List is array (Gyro_Position) of Unsigned_32 with Volatile_Components;
   Raised    : Cycle_List := (others => 0);

   procedure Select_Chip (D : Device) is
   begin
      if Adaflight.Board.SPI_Streams then
         loop
            exit when Time.Cycle_Count - Raised (D.Index) >= Idle_Time;
         end loop;
      end if;
      GPIO.Set_Low (D.CS);
   end Select_Chip;

   procedure Deselect_Chip (D : Device) is
   begin
      GPIO.Set_High (D.CS);
      if Adaflight.Board.SPI_Streams then
         Raised (D.Index) := Time.Cycle_Count;
      end if;
   end Deselect_Chip;

   procedure Preinit_CS (D : in out Device; Tag : Byte) is
   begin
      if Tag /= 0 then
         GPIO.Enable_Port (D.CS.Port);
         GPIO.Set_Input (D.CS, GPIO.Up);
         GPIO.Set_High (D.CS);
      end if;
   end Preinit_CS;

   procedure Attach_Bus (D : in out Device; Instance : Byte; OK : out Boolean) is
   begin
      OK := Instance = 1;
      if OK then
         SPI.Register (D.Bus);
         D.Attached := True;
      end if;
   end Attach_Bus;

   procedure Prepare_CS (D : in out Device; Index : Byte) is
      pragma Unreferenced (Index);
   begin
      GPIO.Set_Output (D.CS);
      GPIO.Set_High (D.CS);
   end Prepare_CS;

   procedure Release_CS (D : in out Device) is
   begin
      GPIO.Set_Input (D.CS, GPIO.Up);
      GPIO.Set_High (D.CS);
   end Release_CS;

   procedure Divider (D : in out Device; Hz : Unsigned_32; Divisor : out Unsigned_16) is
      pragma Unreferenced (D);
   begin
      Divisor := SPI.Divider (Hz);
   end Divider;

   procedure Set_Divisor (D : in out Device; Divisor : Unsigned_16) is
   begin
      SPI.Set_Divisor (D.Bus, Divisor);
   end Set_Divisor;

   procedure Probe_Chip (D : in out Device; Index : Positive; Sensor : out Byte) is
   begin
      Sensor := Layer.No_Sensor;
      case Index is
         when 1 =>
            if Adaflight.Board.Gyro_LSM6DSV16X or else Adaflight.Board.Gyro_LSM6DSV32X then
               LSM6DSV.Detect_LSM6DSV16X (D, Sensor);
            end if;
         when 2 =>
            if Adaflight.Board.Gyro_LSM6DSK320X then
               LSM6DSV.Detect_LSM6DSK320X (D, Sensor);
            end if;
         when 3 =>
            if Adaflight.Board.Gyro_ICM20689 then
               ICM20689.Detect (D, Sensor);
            end if;
         when 4 =>
            if Adaflight.Board.Gyro_MPU6000 then
               MPU6000.Detect (D, Sensor);
            end if;
         when 5 =>
            if Adaflight.Board.Gyro_MPU6500 then
               MPU6500.Detect (D, Sensor);
               if Adaflight.Board.Gyro_Clkin and then Adaflight.Board.Gyro_ICM426xx
                 and then Sensor = ICM426xx.Sensor_ICM42688P and then D.Index = 0
               then
                  ICM426xx.Enable_External_Clock (D);
               end if;
            end if;
         when 6 =>
            if Adaflight.Board.Gyro_MPU9250 then
               MPU9250.Detect (D, Sensor);
            end if;
         when 7 =>
            if Adaflight.Board.Gyro_LSM6DSO then
               LSM6DSO.Detect (D, Sensor);
            end if;
         when 8 =>
            if Adaflight.Board.Gyro_BMI270 then
               BMI270.Detect (D, Sensor);
            end if;
         when 9 =>
            if Adaflight.Board.Gyro_ICM426xx then
               ICM426xx.Detect (D, Sensor);
            end if;
         when 10 =>
            if Adaflight.Board.Gyro_ICM456xx then
               ICM456xx.Detect (D, Sensor);
            end if;
         when others =>
            null;
      end case;
   end Probe_Chip;

   procedure Register_Device (D : in out Device) is
      pragma Unreferenced (D);
   begin
      null;
   end Register_Device;

   procedure Millis (D : in out Device; Now : out Unsigned_32) is
      pragma Unreferenced (D);
   begin
      Now := Time.Millis;
   end Millis;

   procedure Delay_Ms (D : in out Device; Ms : Natural) is
      pragma Unreferenced (D);
   begin
      Time.Delay_Ms (Ms);
   end Delay_Ms;

   procedure Enable_Interrupt (D : in out Device) is
   begin
      if not D.Has_Line then
         return;
      end if;
      GPIO.Enable_Port (D.Line.Port);
      GPIO.Set_Input (D.Line);
      if D.Index = 0 then
         EXTI_Dispatch.Register (D.Line.Number, Data_Ready'Access, Direct => True);
      else
         EXTI_Dispatch.Register (D.Line.Number, Data_Ready_Second'Access, Direct => True);
      end if;
      EXTI.Enable_Rising (D.Line);
   end Enable_Interrupt;

   procedure Cycle_Count (D : in out Device; Now : out Unsigned_32) is
      pragma Unreferenced (D);
   begin
      Now := Time.Cycle_Count;
   end Cycle_Count;

   --  A read's start: the select pin goes low once the receive stream is
   --  set, and the transmit stream then starts the clock.
   procedure Begin_Read (D : Device; Count : Positive) is
   begin
      SPI.Streams.Prepare (D.Bus, Count);
      Select_Chip (D);
      SPI.Streams.Start (D.Bus, Count);
      In_Flight (D.Index) := True;
   end Begin_Read;

   --  The data ready interrupt's read by DMA, unless a gyro register access
   --  or collection is under way or the last read still runs. A complete one
   --  that the gyro task did not collect ends here.
   procedure Start_Read (D : Device; Count : Natural) is
   begin
      if not Armed (D.Index) or else Count = 0 then
         return;
      end if;
      if In_Flight (D.Index) then
         if not SPI.Streams.Complete (D.Bus) then
            return;
         end if;
         Deselect_Chip (D);
         SPI.Streams.Finish (D.Bus);
      end if;
      Begin_Read (D, Count);
   end Start_Read;

   procedure Start_Sequence (D : in out Device; Data : Byte_Array; Completion : Boolean) is
      Count : constant Natural := Data'Length;
   begin
      if Adaflight.Board.SPI_Streams and then Completion then
         Start_Read (D, Count);
         return;
      end if;
      Select_Chip (D);
      SPI.Transfer (D.Bus, Data, D.Rx (0 .. Count - 1));
      Deselect_Chip (D);
      if Count < D.Filled then
         D.Rx (Count .. D.Filled - 1) := (others => 0);
      end if;
      D.Filled := Count;
   end Start_Sequence;

   procedure Wait (D : in out Device) is
      pragma Unreferenced (D);
   begin
      null;
   end Wait;

   --  The received bytes as the layer reads its buffer: the byte clocked
   --  with the command at 1 and the data from 2, or for a BMI270 that byte
   --  at 0, its dummy byte at 1 and the data from 2. With reads by DMA they
   --  are the last collected ones.
   procedure Fetch (D : in out Device; Data : out Byte_Array) is
   begin
      if Adaflight.Board.SPI_Streams and then Data'Length = Layer.Buffer_Bytes'Length and then Armed (D.Index) then
         declare
            Sample : Layer.Buffer_Bytes with Import, Address => Samples (D.Index)'Address;
         begin
            Data := Sample;
         end;
         return;
      end if;
      if Data'Length = D.Rx'Length and then D.Offset = 1 then
         declare
            Received : constant Byte_Array (0 .. 14) := D.Rx (0 .. 14);
         begin
            Data (Data'First) := 0;
            Data (Data'First + 1 .. Data'Last) := Received;
         end;
         return;
      end if;
      Data := (others => 0);
      for I in D.Rx'Range loop
         exit when Data'First + I + D.Offset > Data'Last;
         Data (Data'First + I + D.Offset) := D.Rx (I);
      end loop;
   end Fetch;

   --  A gyro reads by DMA where its bus has both streams and no other
   --  device, since the other drivers' transfers are polled. A gyro position
   --  with no chip or with one that is not enabled leaves the bus to the
   --  other one.
   function Uses_DMA (D : Device) return Boolean is
      Positions : Natural := 0;
      Chips     : Natural := 0;
   begin
      for P in Gyro_Position loop
         if Devices (P).Attached and then Devices (P).Bus = D.Bus then
            Positions := Positions + 1;
            Chips := Chips + (if In_Use (P) then 1 else 0);
         end if;
      end loop;
      return Adaflight.Board.SPI_Streams and then SPI.Streams.Assigned (D.Bus) and then Chips = 1
        and then SPI.Devices (D.Bus) = Positions;
   end Uses_DMA;

   procedure Read_Registers (D : in out Device; Register : Byte; Data : in out Byte_Array; OK : out Boolean) is
      Tx : constant Byte_Array (0 .. Data'Length) := (0 => Register or Read_Bit, others => 16#FF#);
      Rx : Byte_Array (0 .. Data'Length);
   begin
      Select_Chip (D);
      SPI.Transfer (D.Bus, Tx, Rx);
      Deselect_Chip (D);
      Data := Rx (1 .. Data'Length);
      OK := True;
   end Read_Registers;

   procedure Write_Register (D : in out Device; Register : Byte; Value : Byte) is
      Rx : Byte_Array (0 .. 1);
   begin
      Select_Chip (D);
      SPI.Transfer (D.Bus, (Register, Value), Rx);
      Deselect_Chip (D);
   end Write_Register;

   procedure Read_Register (D : in out Device; Register : Byte; Value : out Byte) is
      Rx : Byte_Array (0 .. 1);
   begin
      Select_Chip (D);
      SPI.Transfer (D.Bus, (Register or Read_Bit, 16#FF#), Rx);
      Deselect_Chip (D);
      Value := Rx (1);
   end Read_Register;

   procedure Delay_Us (D : in out Device; Us : Natural) is
      pragma Unreferenced (D);
   begin
      Time.Delay_Us (Us);
   end Delay_Us;

   procedure Failure (D : in out Device) is
   begin
      D.Failed := True;
   end Failure;

   procedure Clock_In (D : in out Device; Started : out Boolean) is
      pragma Unreferenced (D);
   begin
      Adaflight.STM32.Gyro_Clock.Start (1, Started);
   end Clock_In;

   --  A register's address, then the data, in one selection.
   procedure Write_Buffer (D : in out Device; Register : Byte; Data : Byte_Array) is
      Tx : Byte_Array (0 .. Data'Length);
      Rx : Byte_Array (0 .. Data'Length);
   begin
      Tx (0) := Register;
      Tx (1 .. Data'Length) := Data;
      Select_Chip (D);
      SPI.Transfer (D.Bus, Tx, Rx);
      Deselect_Chip (D);
   end Write_Buffer;

   procedure Set_CS (D : in out Device; High : Boolean) is
   begin
      if High then
         Deselect_Chip (D);
      else
         Select_Chip (D);
      end if;
   end Set_CS;

   --  The drivers a board's configuration names.
   Build : constant Gyro_Detect.Driver_Set :=
     (Gyro_Detect.LSM6DSV16X  => Adaflight.Board.Gyro_LSM6DSV16X,
      Gyro_Detect.LSM6DSV32X  => Adaflight.Board.Gyro_LSM6DSV32X,
      Gyro_Detect.LSM6DSK320X => Adaflight.Board.Gyro_LSM6DSK320X,
      Gyro_Detect.ICM20689    => Adaflight.Board.Gyro_ICM20689,
      Gyro_Detect.MPU6000     => Adaflight.Board.Gyro_MPU6000,
      Gyro_Detect.MPU6500_SPI => Adaflight.Board.Gyro_MPU6500,
      Gyro_Detect.MPU9250     => Adaflight.Board.Gyro_MPU9250,
      Gyro_Detect.LSM6DSO     => Adaflight.Board.Gyro_LSM6DSO,
      Gyro_Detect.BMI270      => Adaflight.Board.Gyro_BMI270,
      Gyro_Detect.ICM426xx    => Adaflight.Board.Gyro_ICM426xx,
      Gyro_Detect.ICM456xx    => Adaflight.Board.Gyro_ICM456xx,
      others                  => False);
   Acc_Build : constant Acc_Detect.Driver_Set :=
     (Acc_Detect.LSM6DSV16X  => Adaflight.Board.Gyro_LSM6DSV16X,
      Acc_Detect.LSM6DSV32X  => Adaflight.Board.Gyro_LSM6DSV32X,
      Acc_Detect.LSM6DSK320X => Adaflight.Board.Gyro_LSM6DSK320X,
      Acc_Detect.ICM20689    => Adaflight.Board.Acc_ICM20689,
      Acc_Detect.MPU6000     => Adaflight.Board.Acc_MPU6000,
      Acc_Detect.MPU6500_SPI => Adaflight.Board.Acc_MPU6500,
      Acc_Detect.MPU9250     => Adaflight.Board.Acc_MPU9250,
      Acc_Detect.LSM6DSO     => Adaflight.Board.Acc_LSM6DSO,
      Acc_Detect.BMI270      => Adaflight.Board.Acc_BMI270,
      Acc_Detect.ICM426xx    => Adaflight.Board.Acc_ICM426xx,
      Acc_Detect.ICM456xx    => Adaflight.Board.Acc_ICM456xx,
      others                 => False);
   --  The gyro hardware code the detection gives a chip that the ICM20689
   --  driver starts.
   Hardware_ICM20689 : constant Byte := 11;
   --  A gyro on an SPI bus with a select pin.
   function Device_Config (Position : Gyro_Position) return Layer.Device_Config is
     (Index => Interfaces.Integer_8 (Position), Bus_Type => 2, SPI_Bus => 1, CS_Tag => 1);

   --  Whether the board gives the gyro at a position a bus: the first has
   --  one, a second needs its SPI instance and select pin.
   function Configured (Position : Natural) return Boolean is
     (Position = 0
      or else (Position in Gyro_Position and then Adaflight.Board.Gyro_2_SPI_Device in 1 .. 6
               and then Adaflight.Board.Gyro_2_CS_Tag /= 0));

   --  A second gyro's own bus, pins and line.
   procedure Set_Up (Position : Natural; D : in out Device) is
   begin
      D.Index := Position;
      if Position > 0 then
         D.Bus := Bus_Of (Adaflight.Board.Gyro_2_SPI_Device);
         D.CS := Adaflight.Board.Gyro_2_CS_Pin;
         D.Line := Adaflight.Board.Gyro_2_EXTI_Pin;
         D.Has_Line := Adaflight.Board.Gyro_2_EXTI_Tag /= 0;
      end if;
   end Set_Up;

   procedure Detect (Position : Natural; Hardware_LPF : Byte; High_Range : Boolean; R : out Report) is
      Chip_Found : Boolean;
      Found      : Boolean;
      Hardware   : Byte := Gyro_Detect.Hardware_None;
      Rates      : Gyro_Start.Rates;
   begin
      R := (others => <>);
      if Position not in Gyro_Position or else not Configured (Position) then
         return;
      end if;
      declare
         D : Device renames Devices (Position);
         S : Layer.State renames States (Position);
      begin
         Set_Up (Position, D);
         Layer.Preinit (D, Device_Config (Position));
         Layer.Detect (D, S, Device_Config (Position), Chip_Found);
         Gyro_Detect.Detect_Sensor (Build, Chip_Found, S.Sensor, Hardware, Found);
         if not Found then
            return;
         end if;
         Found := False;
         if Hardware = Layer.Hardware_MPU6000 then
            if Adaflight.Board.Gyro_MPU6000 then
               MPU6000.Gyro_Detect (S, Found, R.Scale);
            end if;
         elsif Hardware = Hardware_ICM20689 then
            if Adaflight.Board.Gyro_ICM20689 then
               ICM20689.Gyro_Detect (S, Found, R.Scale);
            end if;
         elsif LSM_Built and then Is_LSM (S.Sensor) then
            LSM6DSV.Gyro_Detect (S, Found);
         elsif Adaflight.Board.Gyro_LSM6DSO and then S.Sensor = LSM6DSO.Sensor_LSM6DSO then
            LSM6DSO.Gyro_Detect (S, Found, R.Scale);
         elsif Adaflight.Board.Gyro_BMI270 and then S.Sensor = BMI270.Sensor_BMI270 then
            BMI270.Gyro_Detect (S, Found, R.Scale);
            D.Offset := 0;
         elsif Adaflight.Board.Gyro_ICM426xx and then ICM426xx.Is_ICM426xx (S.Sensor) then
            ICM426xx.Gyro_Detect (S, Found, R.Scale);
         elsif Adaflight.Board.Gyro_ICM456xx and then ICM456xx.Is_ICM456xx (S.Sensor) then
            ICM456xx.Gyro_Detect (S, Found);
         elsif Adaflight.Board.Gyro_MPU6500 and then MPU6500.Acc_Detect (S) then
            MPU6500.Gyro_Detect (S, High_Range, Found, R.Scale);
         elsif Adaflight.Board.Gyro_MPU9250 and then MPU9250.Gyro_Detect (S) then
            Found := True;
            R.Scale := MPU9250.Gyro_Scale;
         end if;
         if not Found then
            return;
         end if;
         Found_Gyros (Position) := True;
         S.Interrupt_Pin := D.Has_Line;
         S.Hardware_LPF := Hardware_LPF;
         S.Hardware := Hardware;
         Rates := Gyro_Start.Sample_Rates (S.Sensor, Hardware_LPF);
         S.Rate_KHz := Rates.Rate_Code;
         R.Found := True;
         R.Hardware := Hardware;
         R.Sensor := S.Sensor;
         R.ICM456xx := Adaflight.Board.Gyro_ICM456xx and then ICM456xx.Is_ICM456xx (S.Sensor);
         R.Sample_Rate_Hz := Rates.Gyro_Hz;
         R.Acc_Sample_Rate_Hz := Rates.Acc_Hz;
         R.Overflow_Protected := Gyro_Start.Overflow_Protected (Hardware);
      end;
   end Detect;

   procedure Init
     (Position : Natural; Hardware_LPF : Byte; High_Range : Boolean; Acc_Configured : Byte; R : in out Report) is
   begin
      if Position not in Gyro_Position or else not Found_Gyros (Position) then
         return;
      end if;
      In_Use (Position) := True;
      declare
         D        : Device renames Devices (Position);
         S        : Layer.State renames States (Position);
         Hardware : constant Byte := S.Hardware;
      begin
         if Hardware = Layer.Hardware_MPU6000 then
            if Adaflight.Board.Gyro_MPU6000 then
               MPU6000.Gyro_Init (D, S, Gyro_Start.Divider_Drops);
            end if;
         elsif Hardware = Hardware_ICM20689 then
            if Adaflight.Board.Gyro_ICM20689 then
               ICM20689.Gyro_Init (D, S, Gyro_Start.Divider_Drops);
            end if;
         elsif LSM_Built and then Is_LSM (S.Sensor) then
            LSM6DSV.Gyro_Init (D, S, Hardware_LPF, R.Scale);
         elsif Adaflight.Board.Gyro_LSM6DSO and then S.Sensor = LSM6DSO.Sensor_LSM6DSO then
            LSM6DSO.Gyro_Init (D, S);
         elsif Adaflight.Board.Gyro_BMI270 and then S.Sensor = BMI270.Sensor_BMI270 then
            BMI270.Gyro_Init (D, S);
         elsif Adaflight.Board.Gyro_ICM426xx and then ICM426xx.Is_ICM426xx (S.Sensor) then
            ICM426xx.Gyro_Init (D, S, Hardware_LPF, Gyro_Start.Divider_Drops);
         elsif Adaflight.Board.Gyro_ICM456xx and then ICM456xx.Is_ICM456xx (S.Sensor) then
            ICM456xx.Gyro_Init (D, S, Hardware_LPF, False, R.Scale);
         elsif Adaflight.Board.Gyro_MPU6500 and then MPU6500.Acc_Detect (S) then
            MPU6500.Gyro_Init (D, S, High_Range, Gyro_Start.Divider_Drops);
         elsif Adaflight.Board.Gyro_MPU9250 and then MPU9250.Gyro_Detect (S) then
            MPU9250.Gyro_Init (D, S, Gyro_Start.Divider_Drops);
         end if;
         R.Init_Failed := D.Failed;
         Acc_Detect.Detect (Acc_Build, Acc_Configured, S.Sensor, R.Acc_Hardware, R.Acc_Found);
         if R.Acc_Found and then Adaflight.Board.Acc_ICM426xx and then ICM426xx.Is_ICM426xx (S.Sensor) then
            R.One_G := Positive (ICM426xx.Acc_One_G (S));
         elsif R.Acc_Found and then Adaflight.Board.Acc_ICM456xx and then ICM456xx.Is_ICM456xx (S.Sensor) then
            ICM456xx.Acc_Init (D, S, False);
            R.One_G := ICM456xx.Acc_One_G;
         elsif R.Acc_Found and then LSM_Built and then Is_LSM (S.Sensor) then
            R.One_G := LSM6DSV.Acc_One_G (S);
         elsif R.Acc_Found and then Adaflight.Board.Acc_LSM6DSO and then S.Sensor = LSM6DSO.Sensor_LSM6DSO then
            R.One_G := LSM6DSO.Acc_One_G;
         end if;
      end;
   end Init;

   --  A read in flight waited for and taken as the last sample, with the
   --  interrupt's reads held off by the caller. A read past its time limit
   --  leaves the gyro to polled transfers for good. The limit is judged
   --  before the read's state, so a read that ended while interrupt handlers
   --  ran is taken.
   procedure Take_Read (P : Gyro_Position; OK : out Boolean) is
      D     : Device renames Devices (P);
      Began : Unsigned_32;
      Late  : Boolean;
   begin
      OK := True;
      if not In_Flight (P) then
         return;
      end if;
      if not SPI.Streams.Complete (D.Bus) then
         Began := Time.Cycle_Count;
         loop
            Late := Time.Cycle_Count - Began > Read_Limit;
            OK := SPI.Streams.Complete (D.Bus);
            exit when OK or else Late;
         end loop;
      end if;
      if OK then
         Deselect_Chip (D);
         SPI.Streams.Finish (D.Bus);
         Samples (P) := (Received (P) (0), Received (P) (1), Received (P) (2), Received (P) (3));
      else
         SPI.Streams.Give_Up (D.Bus);
         Deselect_Chip (D);
         States (P).Mode := Layer.EXTI_Int;
      end if;
      In_Flight (P) := False;
   end Take_Read;

   --  A read collected for the driver. Idle_Limit runs in a row with no
   --  read begun mean a data ready line that stopped: the gyro is then one
   --  without interrupts, read by polled transfers for good. The LSM6DSV16X
   --  family's latches a read with its completion, whose time since the
   --  interrupt is the gyro task's and not the read's.
   procedure Collect (P : Gyro_Position) is
      S       : Layer.State renames States (P);
      Begun   : Boolean;
      Longest : Interfaces.Integer_32;
      OK      : Boolean;
   begin
      Armed (P) := False;
      Begun := In_Flight (P);
      Take_Read (P, OK);
      if Begun then
         Idle_Runs (P) := 0;
      else
         Idle_Runs (P) := Idle_Runs (P) + 1;
         if Idle_Runs (P) = Idle_Limit then
            S.Mode := Layer.EXTI_No_Int;
            OK := False;
         end if;
      end if;
      Armed (P) := OK;
      if LSM_Built and then OK and then Is_LSM (S.Sensor) then
         Longest := S.DMA_Max_Duration;
         LSM6DSV.Transfer_Complete (Devices (P), S, Latches (P));
         S.DMA_Max_Duration := Longest;
      end if;
   end Collect;

   --  Reads by DMA begun once the layer picks them, with one read that gives
   --  the time from a data ready interrupt to its sample: the gyro task's
   --  start follows the interrupts by that time.
   procedure Begin_DMA_Reads (P : Gyro_Position) is
      use System.Storage_Elements;
      D     : Device renames Devices (P);
      S     : Layer.State renames States (P);
      Began : Unsigned_32;
   begin
      for I in S.Tx'Range loop
         Sent (P) (I) := S.Tx (I);
      end loop;
      Received (P) := (others => 0);
      SPI.Streams.Set_Up (D.Bus, Sent (P)'Address, Received (P)'Address + Storage_Offset (D.Offset));
      Idle_Runs (P) := 0;
      Began := Time.Cycle_Count;
      Begin_Read (D, S.DMA_Length);
      Collect (P);
      if Armed (P) then
         S.DMA_Max_Duration := Interfaces.Integer_32 (Time.Cycle_Count - Began);
      end if;
   end Begin_DMA_Reads;

   procedure Set_Active (Position : Natural) is
   begin
      if Position in Gyro_Position then
         Active := Position;
      end if;
   end Set_Active;

   procedure Read_Gyro (Position : Natural; Raw : out Axis_Values; OK : out Boolean) is
   begin
      Raw := (others => 0);
      OK := False;
      if Position not in Gyro_Position then
         return;
      end if;
      declare
         D : Device renames Devices (Position);
         S : Layer.State renames States (Position);
      begin
         if Adaflight.Board.SPI_Streams and then Armed (Position) then
            Collect (Position);
         end if;
         if Adaflight.Board.Gyro_BMI270 and then S.Sensor = BMI270.Sensor_BMI270 then
            BMI270.Read_Gyro (D, S, OK);
         elsif LSM_Built and then Is_LSM (S.Sensor) then
            LSM6DSV.Read_Gyro (D, S, Latches (Position), OK);
         elsif Adaflight.Board.Gyro_ICM456xx and then ICM456xx.Is_ICM456xx (S.Sensor) then
            ICM456xx.Read_Gyro (D, S, OK);
         elsif Adaflight.Board.Gyro_LSM6DSO and then S.Sensor = LSM6DSO.Sensor_LSM6DSO then
            LSM6DSO.Read_Gyro (D, S, OK);
         else
            Layer.Read_Gyro_SPI (D, S, OK);
         end if;
         if Adaflight.Board.SPI_Streams and then S.Mode = Layer.EXTI_Int_DMA and then not Armed (Position) then
            Begin_DMA_Reads (Position);
         end if;
         Raw := (S.Raw (0), S.Raw (1), S.Raw (2));
      end;
   end Read_Gyro;

   procedure Read_Acc (Raw : out Axis_Values; OK : out Boolean) is
      D : Device renames Devices (Active);
      S : Layer.State renames States (Active);
   begin
      if Adaflight.Board.Gyro_BMI270 and then S.Sensor = BMI270.Sensor_BMI270 then
         BMI270.Read_Acc (D, S, OK);
      elsif LSM_Built and then Is_LSM (S.Sensor) then
         LSM6DSV.Read_Acc (D, S, Latches (Active), OK);
      elsif Adaflight.Board.Gyro_ICM456xx and then ICM456xx.Is_ICM456xx (S.Sensor) then
         ICM456xx.Read_Acc (D, S, OK);
      elsif Adaflight.Board.Gyro_LSM6DSO and then S.Sensor = LSM6DSO.Sensor_LSM6DSO then
         LSM6DSO.Read_Acc (D, S, OK);
      else
         Layer.Read_Acc_SPI (D, S, OK);
      end if;
      Raw := (S.Acc_Raw (0), S.Acc_Raw (1), S.Acc_Raw (2));
   end Read_Acc;

   function Mode_At (P : Gyro_Position) return Read_Mode is
     (case States (P).Mode is
         when Layer.EXTI_Init    => Interrupt_Init,
         when Layer.EXTI_Int_DMA => Interrupt_DMA,
         when Layer.EXTI_Int     => Interrupt,
         when Layer.EXTI_No_Int  => No_Interrupt);

   function Mode return Read_Mode is (Mode_At (Active));

   function Link_Of (Position : Natural) return Link is
     (if Position in Gyro_Position and then Devices (Position).Attached
      then (Bus     => SPI.Bus'Pos (Devices (Position).Bus) + 1,
            Devices => SPI.Devices (Devices (Position).Bus),
            Mode    => Mode_At (Position))
      else (others => <>));

   function Interrupt_Count return Unsigned_32 is (States (Active).Detected_EXTI);

   function Sync_Cycles return Unsigned_32 is (States (Active).Sync_EXTI);

   function Short_Period return Boolean is (States (Active).Short_Period /= 0);
   procedure Poll_Temperature (Now_Us : Adaflight.Scheduler.Time_Us) is
      pragma Unreferenced (Now_Us);
   begin
      Polled_Temperature :=
        (if Found_Gyros (Active) then States (Active).Temperature else Interfaces.Integer_16'First);
   end Poll_Temperature;

   function Temperature return Interfaces.Integer_16 is (Polled_Temperature);

   --  Reads by DMA on that bus, this gyro's or another's, wait meanwhile.
   procedure Dump_Register (Position : Natural; Register : Byte; Value : out Byte) is
      By_DMA : Flag_List := (others => False);
      OK     : Flag_List := (others => False);
   begin
      Value := 0;
      if Position in Gyro_Position and then Found_Gyros (Position) then
         for P in Gyro_Position loop
            By_DMA (P) := Adaflight.Board.SPI_Streams and then Armed (P)
              and then Devices (P).Bus = Devices (Position).Bus;
            if By_DMA (P) then
               Armed (P) := False;
               Take_Read (P, OK (P));
            end if;
         end loop;
         Read_Register (Devices (Position), Register, Value);
         for P in Gyro_Position loop
            if By_DMA (P) then
               Armed (P) := OK (P);
            end if;
         end loop;
      end if;
   end Dump_Register;

end Adaflight.STM32.Gyro_Chip;
