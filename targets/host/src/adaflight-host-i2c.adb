with Interfaces;
--  The host's I2C buses: the first carries a model of a BMP280 at the
--  address 16#76#, answering its identity, the calibration and the raw
--  readings of its datasheet's worked example, whose compensation gives
--  2508 hundredths of a degree and 100653 pascal, and keeping the control
--  registers written to it, and the OLED display's model when one is on.
--  With the environment variable ADAFLIGHT_BARO_CHIP set to DPS310 or SPL07
--  that address carries a DPS310 or an SPL07-003 in the BMP280's place, the
--  two alike but for the identity: its identity, a status
--  with its coefficients and sensor ready, coefficients and raw readings
--  whose compensation gives 2600 hundredths of a degree and 101015 pascal,
--  and a register store that its soft reset clears. With MS5611 the address
--  16#77# carries an MS5611: the PROM of its datasheet's worked example with
--  its check, and the ADC result of the conversion a command asked for last,
--  whose compensation gives 2007 hundredths of a degree and 100009 pascal.
--  With BMP388 the address 16#76# carries a BMP388: its identity, a
--  calibration, and after a forced measurement raw readings that compensate
--  to 2499 hundredths of a degree and 101332 pascal. With LPS22DF the
--  address 16#5D# carries an LPS22DF and the first address none: its
--  identity, control registers whose reset bit reads clear, and readings of
--  2500 hundredths of a degree and 101325 pascal. With QMP6988 the address
--  16#70# carries a QMP6988, again with no chip at the first address: its
--  identity, the calibration bytes of two offsets with every other
--  coefficient at its base value, and raw readings that compensate to 2546
--  hundredths of a degree and 101324 pascal. With
--  BMP085 the address 16#77# carries a BMP085: its identity, the
--  calibration of its datasheet's worked example, and the temperature or
--  pressure reading that a control write asked for last, the example's at
--  the driver's oversampling, which compensate to 1500 hundredths of a
--  degree and 69963 pascal. With ADAFLIGHT_MAG_CHIP set to HMC5883 the
--  address 16#1E# has an HMC5883 compass: its identity and one field. With
--  AK9916 the address 16#0C# has an AK9916, whose data become ready at the
--  second write of its mode. With MMC560X the address 16#30# has an MMC560X,
--  and with BMM350 the address 16#14# has a BMM350 with trim words of zero.
--  Every other address and bus answers nothing.
with Ada.Environment_Variables;
with Adaflight.Board;
with Adaflight.Host_OLED;
with Adaflight.Host_Pin_Log;
with Adaflight.Host_Chip;
with Adaflight.I2C_Pins;
package body Adaflight.STM32.I2C is
   use type Interfaces.Unsigned_8;
   use type Interfaces.Unsigned_16;
   Running : array (Bus) of Boolean := (others => False);
   Failed  : Interfaces.Unsigned_16 := 0;
   Chip_Address : constant Byte := 16#76#;
   --  An MS4525 pitot at its default address: a fresh frame at 10 to 90 percent of its pressure range plus a
   --  quarter, and a temperature count of 1023. When ADAFLIGHT_PITOT_STEP names a count, the frames after that
   --  many reads show a higher pressure, so a sensor zeroed at rest then reads an airspeed.
   Pitot_Address : constant Byte := 16#28#;
   Pitot_Frame   : constant Byte_Array (0 .. 3) := (16#26#, 16#66#, 16#7F#, 16#E0#);
   Pitot_Moving  : constant Byte_Array (0 .. 3) := (16#28#, 16#66#, 16#7F#, 16#E0#);
   Pitot_Step    : constant Natural := Natural'Value (Ada.Environment_Variables.Value ("ADAFLIGHT_PITOT_STEP", "0"));
   Pitot_Reads   : Natural := 0;
   Chip_Id      : constant Byte := 16#58#;
   --  The calibration of the datasheet's example, little-endian words:
   --  T1 27504, T2 26435, T3 -1000, P1 36477, P2 -10685, P3 3024, P4 2855,
   --  P5 140, P6 -7, P7 15500, P8 -14600, P9 6000.
   Calibration : constant Byte_Array (0 .. 23) :=
     (16#70#, 16#6B#, 16#43#, 16#67#, 16#18#, 16#FC#, 16#7D#, 16#8E#, 16#43#, 16#D6#, 16#D0#, 16#0B#,
      16#27#, 16#0B#, 16#8C#, 16#00#, 16#F9#, 16#FF#, 16#8C#, 16#3C#, 16#F8#, 16#C6#, 16#70#, 16#17#);
   --  The raw pressure 415148 and temperature 519888 as the chip stores
   --  them, twenty bits in three bytes each.
   Readings : constant Byte_Array (0 .. 5) := (16#65#, 16#5A#, 16#C0#, 16#7E#, 16#ED#, 16#00#);
   Control  : Byte := 0;
   Config   : Byte := 0;
   --  The DPS310 model: C0 50, C1 100, C00 100000, C10 -20000, C01 1000 and
   --  C20 2000 in the chip's packing, the rest zero, and the raw pressure
   --  -12698 and temperature 2540, 24 bits each with the high byte first.
   Baro_Chip        : constant String := Ada.Environment_Variables.Value ("ADAFLIGHT_BARO_CHIP", "");
   DPS_Model        : constant Boolean := Baro_Chip = "DPS310" or else Baro_Chip = "SPL07";
   DPS_Id           : constant Byte := (if Baro_Chip = "SPL07" then 16#11# else 16#10#);
   DPS_Coefficients : constant Byte_Array (0 .. 17) :=
     (16#03#, 16#20#, 16#64#, 16#18#, 16#6A#, 16#0F#, 16#B1#, 16#E0#, 16#03#, 16#E8#, 16#00#, 16#00#,
      16#07#, 16#D0#, 16#00#, 16#00#, 16#00#, 16#00#);
   DPS_Readings     : constant Byte_Array (0 .. 5) := (16#FF#, 16#CE#, 16#66#, 16#00#, 16#09#, 16#EC#);
   DPS_Ready        : constant Byte := 16#C0#;
   DPS_Registers    : Byte_Array (0 .. 16#3F#) := (others => 0);
   --  The MS5611 model: PROM words 1, 40127, 36924, 23317, 23282, 33464, 28312
   --  and the check 8, the pressure reading 9085466 and the temperature
   --  reading 8569150, each with the high byte first.
   MS_Model         : constant Boolean := Baro_Chip = "MS5611";
   MS_Address       : constant Byte := 16#77#;
   MS_PROM          : constant Byte_Array (0 .. 15) :=
     (16#00#, 16#01#, 16#9C#, 16#BF#, 16#90#, 16#3C#, 16#5B#, 16#15#, 16#5A#, 16#F2#, 16#82#, 16#B8#,
      16#6E#, 16#98#, 16#00#, 16#08#);
   MS_Pressure      : constant Byte_Array (0 .. 2) := (16#8A#, 16#A2#, 16#1A#);
   MS_Temperature   : constant Byte_Array (0 .. 2) := (16#82#, 16#C1#, 16#3E#);
   MS_Result        : Byte_Array (0 .. 2) := (others => 0);
   --  The BMP388 model: T1 27760, T2 18674, T3 -10, P1 -72, P2 -2596, P3 35,
   --  P4 0, P5 25448, P6 30469, P7 -13, P8 -10, P9 16500, P10 20 and P11 -60
   --  as the chip stores them, and the raw pressure 7032000 and temperature
   --  8548000, 24 bits each with the low byte first.
   B388_Model       : constant Boolean := Baro_Chip = "BMP388";
   B388_Id          : constant Byte := 16#50#;
   B388_Calibration : constant Byte_Array (0 .. 20) :=
     (16#70#, 16#6C#, 16#F2#, 16#48#, 16#F6#, 16#B8#, 16#FF#, 16#DC#, 16#F5#, 16#23#, 16#00#, 16#68#,
      16#63#, 16#05#, 16#77#, 16#F3#, 16#F6#, 16#74#, 16#40#, 16#14#, 16#C4#);
   B388_Readings    : constant Byte_Array (0 .. 5) := (16#C0#, 16#4C#, 16#6B#, 16#A0#, 16#6E#, 16#82#);
   B388_Measured    : Boolean := False;
   B388_Registers   : Byte_Array (0 .. 16#7F#) := (others => 0);
   --  The LPS22DF model: the raw pressure 4150272, in 4096ths of a
   --  hectopascal, and the temperature 2500, each with the low byte first.
   LPS_Model        : constant Boolean := Baro_Chip = "LPS22DF";
   LPS_Address      : constant Byte := 16#5D#;
   LPS_Id           : constant Byte := 16#B4#;
   LPS_Readings     : constant Byte_Array (0 .. 4) := (16#00#, 16#54#, 16#3F#, 16#C4#, 16#09#);
   LPS_Registers    : Byte_Array (0 .. 16#7F#) := (others => 0);
   --  The QMP6988 model: the offsets b00 31660 and a0 5890, in sixteenths
   --  over twenty bits, every other calibration word zero, and the raw
   --  pressure 10438608 and temperature 8288608 with the high byte first.
   QMP_Model        : constant Boolean := Baro_Chip = "QMP6988";
   QMP_Address      : constant Byte := 16#70#;
   QMP_Id           : constant Byte := 16#5C#;
   QMP_Calibration  : constant Byte_Array (0 .. 24) :=
     (0 => 16#7B#, 1 => 16#AC#, 18 => 16#17#, 19 => 16#02#, others => 0);
   QMP_Readings     : constant Byte_Array (0 .. 5) := (16#9F#, 16#47#, 16#D0#, 16#7E#, 16#79#, 16#60#);
   QMP_Registers    : Byte_Array (0 .. 16#FF#) := (others => 0);
   --  The BMP085 model at the MS5611's address: AC1 408, AC2 -72, AC3 -14383,
   --  AC4 32741, AC5 32757, AC6 23153, B1 6190, B2 4, MB -32768, MC -8711 and
   --  MD 2868 with the high byte first, the temperature reading 27898, and
   --  the pressure reading 190744 at eight times oversampling, in the top
   --  nineteen bits of three bytes.
   B085_Model       : constant Boolean := Baro_Chip = "BMP085";
   B085_Id          : constant Byte := 16#55#;
   B085_Calibration : constant Byte_Array (0 .. 21) :=
     (16#01#, 16#98#, 16#FF#, 16#B8#, 16#C7#, 16#D1#, 16#7F#, 16#E5#, 16#7F#, 16#F5#, 16#5A#, 16#71#,
      16#18#, 16#2E#, 16#00#, 16#04#, 16#80#, 16#00#, 16#DD#, 16#F9#, 16#0B#, 16#34#);
   B085_Temperature : constant Byte_Array (0 .. 2) := (16#6C#, 16#FA#, 16#00#);
   B085_Pressure    : constant Byte_Array (0 .. 2) := (16#5D#, 16#23#, 16#00#);
   B085_Result      : Byte_Array (0 .. 2) := (others => 0);

   --  The HMC5883 model: a field of 210, 95 and -430 on X, Y and Z, in the
   --  chip's register order X, Z, Y with the high byte first.
   Mag_Chip         : constant String := Ada.Environment_Variables.Value ("ADAFLIGHT_MAG_CHIP", "");
   HMC_Model        : constant Boolean := Mag_Chip = "HMC5883";
   HMC_Address      : constant Byte := 16#1E#;
   HMC_Id           : constant Byte_Array (0 .. 2) := (16#48#, 16#34#, 16#33#);
   HMC_Field        : constant Byte_Array (0 .. 5) := (16#00#, 16#D2#, 16#FE#, 16#52#, 16#00#, 16#5F#);
   --  The AK9916 model: its status, the words 140, 64 and -286 with the low
   --  byte first, whose field is 210, 96 and -429, and its second status.
   AK_Model         : constant Boolean := Mag_Chip = "AK9916";
   AK_Address       : constant Byte := 16#0C#;
   AK_Id            : constant Byte := 16#09#;
   AK_Field         : constant Byte_Array (0 .. 7) := (16#8C#, 0, 16#40#, 0, 16#E2#, 16#FE#, 0, 0);
   AK_Mode_Writes   : Natural range 0 .. 2 := 0;
   --  The MMC560X model: a field of 210, 95 and -430, the two high bytes of
   --  each axis and then the low ones.
   MMC_Model        : constant Boolean := Mag_Chip = "MMC560X";
   MMC_Address      : constant Byte := 16#30#;
   MMC_Id           : constant Byte := 16#10#;
   MMC_Field        : constant Byte_Array (0 .. 8) :=
     (16#80#, 16#D2#, 16#80#, 16#5F#, 16#7E#, 16#52#, 0, 0, 0);
   --  The BMM350 model: raw readings 2970, 1330 and -5993, a temperature of
   --  49415, each 24 bits with the low byte first after two dummy bytes.
   BMM_Model        : constant Boolean := Mag_Chip = "BMM350";
   BMM_Address      : constant Byte := 16#14#;
   BMM_Id           : constant Byte := 16#33#;
   BMM_Field        : constant Byte_Array (0 .. 11) :=
     (16#9A#, 16#0B#, 0, 16#32#, 16#05#, 0, 16#97#, 16#E8#, 16#FF#, 16#07#, 16#C1#, 0);
   Mag_Registers    : Byte_Array (0 .. 16#FF#) := (others => 0);

   function On_Bus (B : Bus; SCL, SDA : Interfaces.Unsigned_8) return Boolean is
     (Adaflight.I2C_Pins.Function_Of
        (Adaflight.Host_Chip.Board_Chip, Bus'Pos (B) + 1, Adaflight.I2C_Pins.SCL, SCL) /= 0
      and then Adaflight.I2C_Pins.Function_Of
        (Adaflight.Host_Chip.Board_Chip, Bus'Pos (B) + 1, Adaflight.I2C_Pins.SDA, SDA) /= 0);

   procedure Init (B : Bus; SCL, SDA : Adaflight.Pins.Pin; Speed : Speed_KHz := Speed_KHz'Last) is
   begin
      Adaflight.Host_Pin_Log.I2C_Start (Bus'Pos (B) + 1, Speed, SCL, SDA);
      Running (B) := True;
   end Init;

   function Started (B : Bus) return Boolean is (Running (B));

   function Errors return Interfaces.Unsigned_16 is (Failed);
   function Restarts return Interfaces.Unsigned_16 is (0);

   function Answers (B : Bus; Address : Byte) return Boolean is
     (B = I2C1 and then Running (B)
      and then ((Address = Chip_Address and then not LPS_Model and then not QMP_Model
                 and then (if DPS_Model then Adaflight.Board.Baro_DPS310
                           elsif B388_Model then Adaflight.Board.Baro_BMP388
                           else Adaflight.Board.Baro_BMP280))
                or else (Address = MS_Address and then MS_Model and then Adaflight.Board.Baro_MS5611)
                or else (Address = MS_Address and then B085_Model and then Adaflight.Board.Baro_BMP085)
                or else (Address = LPS_Address and then LPS_Model and then Adaflight.Board.Baro_LPS22DF)
                or else (Address = QMP_Address and then QMP_Model and then Adaflight.Board.Baro_QMP6988)
                or else (Address = HMC_Address and then HMC_Model)
                or else (Address = AK_Address and then AK_Model)
                or else (Address = MMC_Address and then MMC_Model)
                or else (Address = BMM_Address and then BMM_Model)
                or else Address = Pitot_Address
                or else (Address = Adaflight.Host_OLED.Address and then Adaflight.Host_OLED.On)));

   --  A device addressed on a started bus: one that is not there fails the transfer.
   procedure Call (B : Bus; Address : Byte; OK : out Boolean) is
   begin
      OK := Answers (B, Address);
      if Running (B) and then not OK then
         Failed := Failed + 1;
      end if;
   end Call;

   --  The byte at one register of the selected compass model, the Index-th
   --  of its transfer.
   function Mag_Byte (Register : Natural; Index : Natural) return Byte is
      R : constant Natural := (if BMM_Model then Natural'Max (Register - 2, 0) else Register);
   begin
      if AK_Model then
         return (if R = 1 then AK_Id
                 elsif R = 16#10# then (if AK_Mode_Writes = 2 then 1 else 0)
                 elsif R in 16#11# .. 16#18# then AK_Field (R - 16#11#)
                 elsif R <= Mag_Registers'Last then Mag_Registers (R)
                 else 0);
      elsif MMC_Model then
         return (if R in MMC_Field'Range then MMC_Field (R)
                 elsif R = 16#39# then MMC_Id
                 elsif R <= Mag_Registers'Last then Mag_Registers (R)
                 else 0);
      elsif Index < 2 then
         return 0;
      end if;
      return (if R = 0 then BMM_Id
              --  The last power command and, after the one for normal mode,
              --  that mode's flag.
              elsif R = 7 then (Mag_Registers (6) and 7) * 32 + (if Mag_Registers (6) = 1 then 8 else 0)
              elsif R in 16#31# .. 16#3C# then BMM_Field (R - 16#31#)
              elsif R = 16#55# then 1
              elsif R <= Mag_Registers'Last and then R not in 16#52# .. 16#53# then Mag_Registers (R)
              else 0);
   end Mag_Byte;

   procedure Read (B : Bus; Address : Byte; Register : Byte; Data : out Byte_Array; OK : out Boolean) is
   begin
      Data := (others => 0);
      Call (B, Address, OK);
      if not OK then
         return;
      end if;
      if Address = Pitot_Address then
         if Pitot_Reads < Natural'Last then
            Pitot_Reads := Pitot_Reads + 1;
         end if;
         for I in Data'Range loop
            Data (I) :=
              (if Pitot_Step > 0 and then Pitot_Reads > Pitot_Step then Pitot_Moving ((I - Data'First) mod 4)
               else Pitot_Frame ((I - Data'First) mod 4));
         end loop;
         return;
      end if;
      if Address = HMC_Address then
         for I in Data'Range loop
            declare
               R : constant Natural := Natural (Register) + (I - Data'First);
            begin
               Data (I) :=
                 (if R in 3 .. 8 then HMC_Field (R - 3)
                  elsif R in 16#0A# .. 16#0C# then HMC_Id (R - 16#0A#)
                  else 0);
            end;
         end loop;
         return;
      end if;
      if (Address = AK_Address and then AK_Model) or else (Address = MMC_Address and then MMC_Model)
        or else (Address = BMM_Address and then BMM_Model)
      then
         for I in Data'Range loop
            Data (I) := Mag_Byte (Natural (Register) + (I - Data'First), I - Data'First);
         end loop;
         return;
      end if;
      if Address = MS_Address and then B085_Model then
         for I in Data'Range loop
            declare
               R : constant Natural := Natural (Register) + (I - Data'First);
            begin
               Data (I) :=
                 (if R = 16#D0# then B085_Id
                  elsif R = 16#D1# then 1
                  elsif R in 16#AA# .. 16#BF# then B085_Calibration (R - 16#AA#)
                  elsif R in 16#F6# .. 16#F8# then B085_Result (R - 16#F6#)
                  else 0);
            end;
         end loop;
         return;
      end if;
      if Address = MS_Address then
         for I in Data'Range loop
            declare
               R : constant Natural := Natural (Register) + (I - Data'First);
            begin
               Data (I) :=
                 (if R in 16#A0# .. 16#AF# then MS_PROM (R - 16#A0#)
                  elsif R in 0 .. 2 then MS_Result (R)
                  else 0);
            end;
         end loop;
         return;
      end if;
      if Address = QMP_Address then
         for I in Data'Range loop
            declare
               R : constant Natural := Natural (Register) + (I - Data'First);
            begin
               Data (I) :=
                 (if R = 16#D1# then QMP_Id
                  elsif R in 16#A0# .. 16#B8# then QMP_Calibration (R - 16#A0#)
                  elsif R in 16#F7# .. 16#FC# then QMP_Readings (R - 16#F7#)
                  elsif R <= QMP_Registers'Last then QMP_Registers (R)
                  else 0);
            end;
         end loop;
         return;
      end if;
      if Address = LPS_Address then
         for I in Data'Range loop
            declare
               R : constant Natural := Natural (Register) + (I - Data'First);
            begin
               Data (I) :=
                 (if R = 16#0F# then LPS_Id
                  elsif R = 16#11# then LPS_Registers (R) and not 16#04#
                  elsif R in 16#28# .. 16#2C# then LPS_Readings (R - 16#28#)
                  elsif R <= LPS_Registers'Last then LPS_Registers (R)
                  else 0);
            end;
         end loop;
         return;
      end if;
      if Address = Chip_Address and then B388_Model then
         for I in Data'Range loop
            declare
               R : constant Natural := Natural (Register) + (I - Data'First);
            begin
               Data (I) :=
                 (if R = 0 then B388_Id
                  elsif R in 4 .. 9 then (if B388_Measured then B388_Readings (R - 4) else 0)
                  elsif R in 16#31# .. 16#45# then B388_Calibration (R - 16#31#)
                  elsif R <= B388_Registers'Last then B388_Registers (R)
                  else 0);
            end;
         end loop;
         return;
      end if;
      if Address = Chip_Address and then DPS_Model then
         for I in Data'Range loop
            declare
               R : constant Natural := Natural (Register) + (I - Data'First);
            begin
               Data (I) :=
                 (if R in 0 .. 5 then DPS_Readings (R)
                  elsif R = 16#08# then DPS_Registers (R) or DPS_Ready
                  elsif R = 16#0D# then DPS_Id
                  elsif R in 16#10# .. 16#21# then DPS_Coefficients (R - 16#10#)
                  elsif R <= DPS_Registers'Last then DPS_Registers (R)
                  else 0);
            end;
         end loop;
         return;
      end if;
      for I in Data'Range loop
         declare
            R : constant Natural := Natural (Register) + (I - Data'First);
         begin
            Data (I) :=
              (if R = 16#D0# then Chip_Id
               elsif R in 16#88# .. 16#9F# then Calibration (R - 16#88#)
               elsif R = 16#F4# then Control
               elsif R = 16#F5# then Config
               elsif R in 16#F7# .. 16#FC# then Readings (R - 16#F7#)
               else 0);
         end;
      end loop;
   end Read;

   procedure Write (B : Bus; Address : Byte; Register : Byte; Value : Byte; OK : out Boolean) is
   begin
      Call (B, Address, OK);
      if OK and then Address = Adaflight.Host_OLED.Address then
         Adaflight.Host_OLED.Write (Register, Value);
      elsif OK and then Address = HMC_Address then
         null;
      elsif OK and then Address in AK_Address | MMC_Address | BMM_Address then
         Mag_Registers (Natural (Register)) := Value;
         if AK_Model and then Register = 16#31# then
            AK_Mode_Writes := Natural'Min (AK_Mode_Writes + 1, 2);
         end if;
      elsif OK and then Address = MS_Address and then B085_Model then
         if Register = 16#F4# then
            B085_Result := (if Value = 16#2E# then B085_Temperature else B085_Pressure);
         end if;
      elsif OK and then Address = MS_Address then
         if Register /= No_Register or else Value = 16#1E# then
            MS_Result := (others => 0);
         elsif (Value and 16#F0#) = 16#40# then
            MS_Result := MS_Pressure;
         elsif (Value and 16#F0#) = 16#50# then
            MS_Result := MS_Temperature;
         end if;
      elsif OK and then Address = QMP_Address then
         QMP_Registers (Natural (Register)) := Value;
      elsif OK and then Address = LPS_Address then
         if Natural (Register) <= LPS_Registers'Last then
            LPS_Registers (Natural (Register)) := Value;
         end if;
      elsif OK and then Address = Chip_Address and then B388_Model then
         if Register = 16#1B# and then (Value and 16#33#) = 16#13# then
            B388_Measured := True;
         end if;
         if Natural (Register) <= B388_Registers'Last then
            B388_Registers (Natural (Register)) := Value;
         end if;
      elsif OK and then Address = Chip_Address and then DPS_Model then
         if Register = 16#0C# and then (Value and 16#0F#) = 16#09# then
            DPS_Registers := (others => 0);
         elsif Natural (Register) <= DPS_Registers'Last then
            DPS_Registers (Natural (Register)) := Value;
         end if;
      elsif OK then
         if Register = 16#F4# then
            Control := Value;
         elsif Register = 16#F5# then
            Config := Value;
         end if;
      end if;
   end Write;

   --  Every caller in this body waits for its transfer's end, so a started
   --  transfer has ended when its start returns.
   Last_Failed : array (Bus, User) of Boolean := (others => (others => False));

   procedure Start_Read
     (B : Bus; By : User; Address : Byte; Register : Byte; Into : System.Address; Length : Positive;
      Started : out Boolean)
   is
      Data : Byte_Array (0 .. Length - 1) with Import, Address => Into;
      OK   : Boolean;
   begin
      Read (B, Address, Register, Data, OK);
      Last_Failed (B, By) := not OK;
      Started := True;
   end Start_Read;

   procedure Start_Write (B : Bus; By : User; Address : Byte; Register : Byte; Value : Byte; Started : out Boolean) is
      OK : Boolean;
   begin
      Write (B, Address, Register, Value, OK);
      Last_Failed (B, By) := not OK;
      Started := True;
   end Start_Write;

   procedure Check (B : Bus; By : User; Busy : out Boolean; Failed : out Boolean) is
   begin
      Busy := False;
      Failed := Last_Failed (B, By);
   end Check;
end Adaflight.STM32.I2C;
