--  I2C master for STM32F4, polled. Before a bus starts, clocks
--  free it from a device that keeps it low. To read a register, the driver
--  writes its number, sends a repeated start and takes the bytes. A missing
--  acknowledge, a lost arbitration or a timeout fails a transfer and counts
--  as an error. The last two also restart the bus.
with System;
with System.Machine_Code;
with Interfaces;
with Adaflight.STM32.GPIO;
with Adaflight.STM32.Memory;
with Adaflight.STM32.Platform;
with Adaflight.STM32.Time;
package body Adaflight.STM32.I2C is
   package GPIO renames Adaflight.STM32.GPIO;
   subtype Unsigned_32 is Interfaces.Unsigned_32;
   use type Interfaces.Unsigned_8;
   use type Interfaces.Unsigned_16;
   use type Interfaces.Unsigned_32;
   use type Adaflight.Pins.Port_Name;

   type Registers is record
      CR1   : Unsigned_32;
      CR2   : Unsigned_32;
      OAR1  : Unsigned_32;
      OAR2  : Unsigned_32;
      DR    : Unsigned_32;
      SR1   : Unsigned_32;
      SR2   : Unsigned_32;
      CCR   : Unsigned_32;
      TRISE : Unsigned_32;
   end record with Volatile;
   for Registers use record
      CR1   at 16#00# range 0 .. 31;
      CR2   at 16#04# range 0 .. 31;
      OAR1  at 16#08# range 0 .. 31;
      OAR2  at 16#0C# range 0 .. 31;
      DR    at 16#10# range 0 .. 31;
      SR1   at 16#14# range 0 .. 31;
      SR2   at 16#18# range 0 .. 31;
      CCR   at 16#1C# range 0 .. 31;
      TRISE at 16#20# range 0 .. 31;
   end record;

   --  The STM32F4 has three buses.
   subtype Real_Bus is Bus range I2C1 .. I2C3;
   Base : constant array (Real_Bus) of System.Address :=
     (I2C1 => System'To_Address (16#4000_5400#), I2C2 => System'To_Address (16#4000_5800#),
      I2C3 => System'To_Address (16#4000_5C00#));
   Clock_Bit : constant array (Real_Bus) of Unsigned_32 := (I2C1 => 2 ** 21, I2C2 => 2 ** 22, I2C3 => 2 ** 23);
   RCC_APB1ENR  : Unsigned_32
     with Volatile, Import, Address => System'To_Address (Adaflight.STM32.Memory.RCC_APB1_Enable);
   RCC_APB1RSTR : Unsigned_32
     with Volatile, Import, Address => System'To_Address (Adaflight.STM32.Memory.RCC_APB1_Reset);

   Enable        : constant Unsigned_32 := 2 ** 0;
   Start         : constant Unsigned_32 := 2 ** 8;
   Stop          : constant Unsigned_32 := 2 ** 9;
   Acknowledge   : constant Unsigned_32 := 2 ** 10;
   Next_Byte_Ack : constant Unsigned_32 := 2 ** 11;

   Start_Sent        : constant Unsigned_32 := 2 ** 0;
   Address_Sent      : constant Unsigned_32 := 2 ** 1;
   Byte_Finished     : constant Unsigned_32 := 2 ** 2;
   Receive_Not_Empty : constant Unsigned_32 := 2 ** 6;
   Bus_Error         : constant Unsigned_32 := 2 ** 8;
   Arbitration_Lost  : constant Unsigned_32 := 2 ** 9;
   Not_Acknowledged  : constant Unsigned_32 := 2 ** 10;

   --  A bit that software keeps set.
   Own_Address_Kept : constant Unsigned_32 := 2 ** 14;

   Fast_Mode   : constant Unsigned_32 := 2 ** 15;
   Bus_Clock_M : constant := Adaflight.STM32.Platform.APB1_Hz / 1_000_000;
   Bus_Clock_K : constant := Adaflight.STM32.Platform.APB1_Hz / 1_000;
   Standard_KHz : constant := 100;

   type Bus_Pins is record
      SCL, SDA : Adaflight.Pins.Pin := (Adaflight.Pins.Port_A, 0);
      Speed    : Speed_KHz := Speed_KHz'Last;
   end record;
   Pins    : array (Real_Bus) of Bus_Pins;
   Running : array (Bus) of Boolean := (others => False);
   Failed  : Interfaces.Unsigned_16 := 0;

   --  AF4, and AF9 for an STM32F411's second data pins of I2C2 and I2C3.
   function Data_Function (B : Real_Bus; P : Adaflight.Pins.Pin) return GPIO.Alternate_Function is
     (if P.Port = Adaflight.Pins.Port_B
        and then ((B = I2C2 and then P.Number in 3 | 9) or else (B = I2C3 and then P.Number in 4 | 8))
      then 9 else 4);

   --  Interrupts off for a change of pin modes, since the motor interrupt
   --  changes other pins of the same port.
   function Mask_Interrupts return Unsigned_32 is
      Mask : Unsigned_32;
   begin
      System.Machine_Code.Asm
        ("mrs %0, primask" & ASCII.LF & ASCII.HT & "cpsid i",
         Outputs => Unsigned_32'Asm_Output ("=r", Mask), Volatile => True);
      return Mask;
   end Mask_Interrupts;
   procedure Restore_Interrupts (Mask : Unsigned_32) is
   begin
      System.Machine_Code.Asm ("msr primask, %0", Inputs => Unsigned_32'Asm_Input ("r", Mask), Volatile => True);
   end Restore_Interrupts;

   --  Whether a pin is on a function. Another peripheral that starts later
   --  can take a pin, and a bus without both of its pins gets no transfer.
   function On_Function (P : Adaflight.Pins.Pin; Func : GPIO.Alternate_Function) return Boolean is
      type Words is array (0 .. 9) of Unsigned_32 with Volatile_Components;
      Regs   : Words with Import, Address => GPIO.Port_Base (P.Port);
      Number : constant Natural := Natural (P.Number);
   begin
      return (Interfaces.Shift_Right (Regs (0), 2 * Number) and 3) = 2
        and then (Interfaces.Shift_Right (Regs (8 + Number / 8), 4 * (Number mod 8)) and 15) = Unsigned_32 (Func);
   end On_Function;
   function Usable (B : Bus) return Boolean is
     (B in Real_Bus and then Running (B) and then On_Function (Pins (B).SCL, 4)
      and then On_Function (Pins (B).SDA, Data_Function (B, Pins (B).SDA)));

   --  Nine clocks for a device that still sends a byte, each one after the
   --  device lets the clock rise, then a stop. A clock kept low ends it.
   procedure Free_Bus (P : Bus_Pins) is
      Half_Clock_Us : constant := 5;
      Clock_High : Boolean;
      Mask       : Unsigned_32;
      procedure Wait_For_Clock is
         Poll_Us : constant := 10;
      begin
         for Poll in 1 .. 50 loop
            exit when GPIO.Is_High (P.SCL);
            Adaflight.STM32.Time.Delay_Us (Poll_Us);
         end loop;
         Clock_High := GPIO.Is_High (P.SCL);
      end Wait_For_Clock;
   begin
      GPIO.Set_High (P.SCL);
      GPIO.Set_High (P.SDA);
      Mask := Mask_Interrupts;
      GPIO.Set_Output (P.SCL);
      GPIO.Set_Open_Drain (P.SCL);
      GPIO.Set_Output (P.SDA);
      GPIO.Set_Open_Drain (P.SDA);
      Restore_Interrupts (Mask);
      for Clock in 1 .. 9 loop
         Wait_For_Clock;
         if not Clock_High then
            return;
         end if;
         GPIO.Set_Low (P.SCL);
         Adaflight.STM32.Time.Delay_Us (Half_Clock_Us);
         GPIO.Set_High (P.SCL);
         Adaflight.STM32.Time.Delay_Us (Half_Clock_Us);
      end loop;
      Wait_For_Clock;
      GPIO.Set_Low (P.SCL);
      Adaflight.STM32.Time.Delay_Us (Half_Clock_Us);
      GPIO.Set_Low (P.SDA);
      Adaflight.STM32.Time.Delay_Us (Half_Clock_Us);
      GPIO.Set_High (P.SCL);
      Adaflight.STM32.Time.Delay_Us (Half_Clock_Us);
      GPIO.Set_High (P.SDA);
      Adaflight.STM32.Time.Delay_Us (Half_Clock_Us);
   end Free_Bus;

   procedure Start_Bus (B : Real_Bus) is
      Regs : Registers with Import, Address => Base (B);
      P    : Bus_Pins renames Pins (B);
      Mask : Unsigned_32;
   begin
      Free_Bus (P);
      Mask := Mask_Interrupts;
      GPIO.Set_Alternate (P.SCL, 4, GPIO.Up);
      GPIO.Set_Open_Drain (P.SCL);
      GPIO.Set_Alternate (P.SDA, Data_Function (B, P.SDA), GPIO.Up);
      GPIO.Set_Open_Drain (P.SDA);
      Restore_Interrupts (Mask);
      RCC_APB1RSTR := RCC_APB1RSTR or Clock_Bit (B);
      RCC_APB1RSTR := RCC_APB1RSTR and not Clock_Bit (B);
      Regs.CR2 := Bus_Clock_M;
      Regs.OAR1 := Own_Address_Kept;
      --  Standard mode at 100 kHz has equal clock halves and a rise time of up to 1 us. In fast mode, a clock is low
      --  for two thirds of its period and rises within 300 ns.
      if P.Speed = Standard_KHz then
         Regs.TRISE := Bus_Clock_M + 1;
         Regs.CCR := Bus_Clock_K / (2 * Standard_KHz);
      else
         Regs.TRISE := Bus_Clock_M * 300 / 1_000 + 1;
         Regs.CCR := Fast_Mode or Bus_Clock_K / (3 * Unsigned_32 (P.Speed));
      end if;
      Regs.CR1 := Enable or Acknowledge;
   end Start_Bus;

   procedure Init (B : Bus; SCL, SDA : Adaflight.Pins.Pin; Speed : Speed_KHz := Speed_KHz'Last) is
   begin
      if B not in Real_Bus then
         return;
      end if;
      RCC_APB1ENR := RCC_APB1ENR or Clock_Bit (B);
      GPIO.Enable_Port (SCL.Port);
      GPIO.Enable_Port (SDA.Port);
      Pins (B) := (SCL, SDA, Speed);
      Start_Bus (B);
      Running (B) := True;
   end Init;

   function Started (B : Bus) return Boolean is (Running (B));

   function Errors return Interfaces.Unsigned_16 is (Failed);

   --  Wait for a status flag. A missing acknowledge ends the transfer with a
   --  stop. The bus error flag can be set with no error on the bus, so it is
   --  cleared and the transfer goes on.
   procedure Wait (B : Real_Bus; Flag : Unsigned_32; OK : out Boolean) is
      Regs   : Registers with Import, Address => Base (B);
      Since  : constant Unsigned_32 := Adaflight.STM32.Time.Micros;
      Status : Unsigned_32;
   begin
      loop
         Status := Regs.SR1;
         if (Status and Bus_Error) /= 0 then
            Regs.SR1 := not Bus_Error;
         end if;
         if (Status and Not_Acknowledged) /= 0 then
            Regs.SR1 := not Not_Acknowledged;
            Regs.CR1 := Enable or Acknowledge or Stop;
            Failed := Failed + 1;
            OK := False;
            return;
         elsif (Status and Arbitration_Lost) /= 0 then
            Start_Bus (B);
            Failed := Failed + 1;
            OK := False;
            return;
         elsif (Status and Flag) /= 0 then
            OK := True;
            return;
         elsif Adaflight.STM32.Time.Micros - Since > Timeout_Us then
            Start_Bus (B);
            Failed := Failed + 1;
            OK := False;
            return;
         end if;
      end loop;
   end Wait;

   --  Sends a start and an address after an earlier stop was sent. The
   --  address flag stays set, which keeps the clock low.
   procedure Address_Device
     (B : Real_Bus; Address : Byte; Reading : Boolean; Control : Unsigned_32; OK : out Boolean)
   is
      Regs  : Registers with Import, Address => Base (B);
      Since : constant Unsigned_32 := Adaflight.STM32.Time.Micros;
   begin
      while (Regs.CR1 and Stop) /= 0 loop
         if Adaflight.STM32.Time.Micros - Since > Timeout_Us then
            Start_Bus (B);
            Failed := Failed + 1;
            OK := False;
            return;
         end if;
      end loop;
      Regs.CR1 := Control or Start;
      Wait (B, Start_Sent, OK);
      if OK then
         Regs.DR := Interfaces.Shift_Left (Unsigned_32 (Address), 1) or Boolean'Pos (Reading);
         Wait (B, Address_Sent, OK);
      end if;
   end Address_Device;

   --  Reading the second status register clears the address flag.
   procedure Clear_Address (B : Real_Bus) is
      Regs   : Registers with Import, Address => Base (B);
      Ignore : Unsigned_32;
   begin
      Ignore := Regs.SR2;
   end Clear_Address;

   --  Clears it and writes a control word within one byte's time, so no
   --  interrupt comes between.
   procedure Clear_Address (B : Real_Bus; Then_Control : Unsigned_32) is
      Regs : Registers with Import, Address => Base (B);
      Mask : constant Unsigned_32 := Mask_Interrupts;
   begin
      Clear_Address (B);
      Regs.CR1 := Then_Control;
      Restore_Interrupts (Mask);
   end Clear_Address;

   procedure Send (B : Real_Bus; Value : Byte; OK : out Boolean) is
      Regs : Registers with Import, Address => Base (B);
   begin
      Regs.DR := Unsigned_32 (Value);
      Wait (B, Byte_Finished, OK);
   end Send;

   --  Takes bytes after a device acknowledged its address. The last one gets
   --  no acknowledge, and a stop follows it.
   procedure Receive (B : Real_Bus; Data : in out Byte_Array; OK : out Boolean) is
      Regs : Registers with Import, Address => Base (B);
      Last : constant Natural := Data'Last;
   begin
      if Data'Length = 1 then
         Regs.CR1 := Enable;
         Clear_Address (B, Then_Control => Enable or Stop);
         Wait (B, Receive_Not_Empty, OK);
         if OK then
            Data (Last) := Byte (Regs.DR and 16#FF#);
         end if;
         return;
      elsif Data'Length = 2 then
         Clear_Address (B, Then_Control => Enable or Next_Byte_Ack);
      else
         Clear_Address (B);
         for I in Data'First .. Last - 3 loop
            Wait (B, Receive_Not_Empty, OK);
            if not OK then
               return;
            end if;
            Data (I) := Byte (Regs.DR and 16#FF#);
         end loop;
         Wait (B, Byte_Finished, OK);
         if not OK then
            return;
         end if;
         Regs.CR1 := Enable;
         Data (Last - 2) := Byte (Regs.DR and 16#FF#);
      end if;
      Wait (B, Byte_Finished, OK);
      if OK then
         Regs.CR1 := Enable or Stop;
         Data (Last - 1) := Byte (Regs.DR and 16#FF#);
         Data (Last) := Byte (Regs.DR and 16#FF#);
      end if;
   end Receive;

   procedure Read (B : Bus; Address : Byte; Register : Byte; Data : out Byte_Array; OK : out Boolean) is
   begin
      Data := (others => 0);
      OK := False;
      if not Usable (B) then
         return;
      end if;
      if Register /= No_Register then
         Address_Device (B, Address, Reading => False, Control => Enable or Acknowledge, OK => OK);
         if not OK then
            return;
         end if;
         Clear_Address (B);
         Send (B, Register, OK);
         if not OK then
            return;
         end if;
      end if;
      Address_Device
        (B, Address, Reading => True,
         Control => Enable or Acknowledge or (if Data'Length = 2 then Next_Byte_Ack else 0), OK => OK);
      if OK then
         Receive (B, Data, OK);
      end if;
   end Read;

   procedure Write (B : Bus; Address : Byte; Register : Byte; Value : Byte; OK : out Boolean) is
   begin
      OK := False;
      if not Usable (B) then
         return;
      end if;
      Address_Device (B, Address, Reading => False, Control => Enable or Acknowledge, OK => OK);
      if not OK then
         return;
      end if;
      Clear_Address (B);
      if Register /= No_Register then
         Send (B, Register, OK);
         if not OK then
            return;
         end if;
      end if;
      Send (B, Value, OK);
      if OK then
         declare
            Regs : Registers with Import, Address => Base (B);
         begin
            Regs.CR1 := Enable or Acknowledge or Stop;
         end;
      end if;
   end Write;
end Adaflight.STM32.I2C;
