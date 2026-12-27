--  The gyro chips on the board's gyro buses, one per gyro the board names: the SPI gyro layer over the bus
--  driver with the LSM6DSV16X family, ICM20689 family, MPU6000, MPU6500
--  family, LSM6DSO, BMI270, ICM426xx and ICM456xx drivers, each built where the board's
--  configuration names it and probed in that order, the LSM6DSV16X family
--  with one probe for its LSM6DSV chips and one for the LSM6DSK320X, the
--  data ready line's interrupt, the start at boot,
--  and the readings the main takes. The gyro detection's hardware code says
--  which of the ICM20689 and MPU6500 drivers starts a chip both know. The
--  LSM6DSV16X family, the LSM6DSO, the BMI270 and the ICM456xx read through their own drivers,
--  an LSM6DSO's data ready line only marks its data ready, and the
--  BMI270's received bytes start one
--  place earlier in the layer's buffer. An ICM-42688-P takes the gyro
--  clock input where the board has one, and the other ICM426xx chips run
--  from their own clock; the clock goes to the first gyro alone. A second
--  gyro needs an SPI bus and a select pin from the board, and reads without
--  its data ready line where the board names none. An enabled gyro with no
--  other device in use on its bus is read by DMA from its data ready
--  interrupt. That needs DMA streams on that bus, a driver that asks for
--  it and a data ready line that works. Other gyros are read by polled
--  transfers. The LSM6DSO and ICM456xx drivers never ask, and the BMI270's
--  does not with the experimental filter. The operations are the
--  board gyro unit's, which a board image passes on to these.
with Interfaces;
with Adaflight.Scheduler;
with Adaflight.STM32.Gyro; use Adaflight.STM32.Gyro;
package Adaflight.STM32.Gyro_Chip is
   subtype Byte is Interfaces.Unsigned_8;
   procedure Detect (Position : Natural; Hardware_LPF : Byte; High_Range : Boolean; R : out Report);
   procedure Init
     (Position : Natural; Hardware_LPF : Byte; High_Range : Boolean; Acc_Configured : Byte; R : in out Report);
   procedure Set_Active (Position : Natural);
   procedure Read_Gyro (Position : Natural; Raw : out Axis_Values; OK : out Boolean);
   procedure Read_Acc (Raw : out Axis_Values; OK : out Boolean);
   function Mode return Read_Mode;
   function Link_Of (Position : Natural) return Link;
   function Interrupt_Count return Interfaces.Unsigned_32;
   function Sync_Cycles return Interfaces.Unsigned_32;
   function Short_Period return Boolean;
   procedure Poll_Temperature (Now_Us : Adaflight.Scheduler.Time_Us);
   function Temperature return Interfaces.Integer_16;
   procedure Dump_Register (Position : Natural; Register : Byte; Value : out Byte);
end Adaflight.STM32.Gyro_Chip;
