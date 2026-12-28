--  I2C master for STM32F4. A bus's event and error interrupts run each
--  transfer. Before a bus starts, clocks
--  free it from a device that keeps it low. To read a register, the driver
--  writes its number, sends a repeated start and takes the bytes. A missing
--  acknowledge, a lost arbitration or a timeout fails a transfer and counts
--  as an error. The last two also restart the bus.
with Ada.Interrupts.Names;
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
   Transmit_Empty    : constant Unsigned_32 := 2 ** 7;
   Bus_Error         : constant Unsigned_32 := 2 ** 8;
   Arbitration_Lost  : constant Unsigned_32 := 2 ** 9;
   Not_Acknowledged  : constant Unsigned_32 := 2 ** 10;
   Overrun           : constant Unsigned_32 := 2 ** 11;

   --  The second control register's interrupt enables, above the bus clock.
   Error_Interrupt  : constant Unsigned_32 := 2 ** 8;
   Event_Interrupt  : constant Unsigned_32 := 2 ** 9;
   Buffer_Interrupt : constant Unsigned_32 := 2 ** 10;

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

   --  A bus's transfer. Index counts its bytes, is -1 before its register
   --  goes out, and is one past Count at its end.
   type Transfer is record
      By            : User;
      Address       : Byte;
      Register      : Byte;
      Value         : Byte;
      Reading       : Boolean;
      Register_Sent : Boolean;
      Target        : System.Address;
      Count         : Natural;
      Index         : Integer;
      Since         : Unsigned_32;
      Limit_Us      : Unsigned_32;
   end record;
   Jobs : array (Real_Bus) of Transfer with Linker_Section => ".bss.ccm", Suppress_Initialization;
   --  What the handlers leave for a task.
   Busy_Now      : array (Real_Bus) of Boolean := (others => False) with Atomic_Components;
   Last_Failed   : array (Real_Bus, User) of Boolean := (others => (others => False)) with Atomic_Components;
   Needs_Restart : array (Real_Bus) of Boolean := (others => False) with Atomic_Components;

   --  A transfer's end, with its bus's interrupts off until the next one.
   procedure Finish (B : Real_Bus; Bad : Boolean) is
      Regs : Registers with Import, Address => Base (B);
   begin
      Regs.CR2 := Bus_Clock_M;
      Jobs (B).Register_Sent := False;
      Last_Failed (B, Jobs (B).By) := Bad;
      if Bad then
         Failed := Failed + 1;
      end if;
      Busy_Now (B) := False;
   end Finish;

   --  Reading the second status register clears the address flag.
   procedure Clear_Address (B : Real_Bus) is
      Regs   : Registers with Import, Address => Base (B);
      Ignore : Unsigned_32;
   begin
      Ignore := Regs.SR2;
   end Clear_Address;

   --  Next byte of a transfer's first part: its register, then a write's
   --  value. The buffer interrupt goes off with the last of them.
   procedure Send_Next (B : Real_Bus) is
      Regs : Registers with Import, Address => Base (B);
      J    : Transfer renames Jobs (B);
   begin
      if J.Index = -1 then
         J.Index := 0;
         Regs.DR := Unsigned_32 (J.Register);
         if J.Reading then
            Regs.CR2 := Regs.CR2 and not Buffer_Interrupt;
         end if;
      else
         Regs.DR := Unsigned_32 (J.Value);
         J.Index := J.Index + 1;
         Regs.CR2 := Regs.CR2 and not Buffer_Interrupt;
      end if;
   end Send_Next;

   procedure Store (J : in out Transfer; Value : Unsigned_32) is
      Bytes : Byte_Array (0 .. 254) with Import, Address => J.Target;
   begin
      if J.Index in 0 .. J.Count - 1 then
         Bytes (J.Index) := Byte (Value and 16#FF#);
      end if;
      J.Index := J.Index + 1;
   end Store;

   --  One event of a transfer: its start, its address, or bytes. A read's
   --  last three bytes come with the buffer interrupt off: two bytes received
   --  stop the clock, the acknowledge goes off and one byte is taken, and with
   --  the last two received the stop goes out. A handler that runs late finds
   --  the clock stopped and takes one byte.
   procedure Serve_Event (B : Real_Bus) is
      Regs   : Registers with Import, Address => Base (B);
      J      : Transfer renames Jobs (B);
      Status : Unsigned_32;
      --  Whether a read takes its bytes now, how many are to come, and
      --  whether its register or a write's value is still to go out.
      Taking  : Boolean;
      Left    : Integer;
      To_Send : Boolean;
   begin
      if not Busy_Now (B) then
         return;
      end if;
      Status := Regs.SR1;
      Taking := J.Reading and then J.Register_Sent;
      Left := J.Count - J.Index;
      To_Send := not Taking and then (J.Index = -1 or else (not J.Reading and then J.Index < J.Count));
      if (Status and Start_Sent) /= 0 then
         Regs.CR1 := (Regs.CR1 and not Next_Byte_Ack) or Acknowledge;
         J.Index := 0;
         if J.Reading and then (J.Register_Sent or else J.Register = No_Register) then
            J.Register_Sent := True;
            if J.Count = 2 then
               Regs.CR1 := Regs.CR1 or Next_Byte_Ack;
            end if;
            Regs.DR := Interfaces.Shift_Left (Unsigned_32 (J.Address), 1) or 1;
         else
            Regs.DR := Interfaces.Shift_Left (Unsigned_32 (J.Address), 1);
            if J.Register /= No_Register then
               J.Index := -1;
            end if;
         end if;
      elsif (Status and Address_Sent) /= 0 then
         if Taking and then J.Count = 1 then
            --  The stop has to be set within one byte's time.
            declare
               Mask : constant Unsigned_32 := Mask_Interrupts;
            begin
               Regs.CR1 := Regs.CR1 and not Acknowledge;
               Clear_Address (B);
               Regs.CR1 := Regs.CR1 or Stop;
               Restore_Interrupts (Mask);
            end;
            Regs.CR2 := Regs.CR2 or Buffer_Interrupt;
         elsif Taking and then J.Count = 2 then
            --  The acknowledge has to be off within one byte's time.
            declare
               Mask : constant Unsigned_32 := Mask_Interrupts;
            begin
               Clear_Address (B);
               Regs.CR1 := Regs.CR1 and not Acknowledge;
               Restore_Interrupts (Mask);
            end;
            Regs.CR2 := Regs.CR2 and not Buffer_Interrupt;
         else
            Clear_Address (B);
            if Taking and then J.Count = 3 then
               Regs.CR2 := Regs.CR2 and not Buffer_Interrupt;
            else
               Regs.CR2 := Regs.CR2 or Buffer_Interrupt;
            end if;
         end if;
      elsif (Status and Byte_Finished) /= 0 then
         if Taking and then Left > 3 then
            Store (J, Regs.DR);
            if Left = 4 then
               Regs.CR2 := Regs.CR2 and not Buffer_Interrupt;
            end if;
         elsif Taking and then Left = 3 then
            Regs.CR1 := Regs.CR1 and not Acknowledge;
            Store (J, Regs.DR);
         elsif Taking and then Left = 2 then
            Regs.CR1 := Regs.CR1 or Stop;
            Store (J, Regs.DR);
            Store (J, Regs.DR);
            J.Index := J.Index + 1;
         elsif Taking then
            Store (J, Regs.DR);
            J.Index := J.Count + 1;
         elsif To_Send then
            Send_Next (B);
         elsif J.Reading then
            Regs.CR1 := Regs.CR1 or Start;
            J.Register_Sent := True;
            --  This flag stays set until that start is out.
            declare
               Since : constant Unsigned_32 := Adaflight.STM32.Time.Micros;
            begin
               while (Regs.CR1 and Start) /= 0 loop
                  if Adaflight.STM32.Time.Micros - Since > Byte_Timeout_Us then
                     Needs_Restart (B) := True;
                     Finish (B, Bad => True);
                     return;
                  end if;
               end loop;
            end;
         else
            Regs.CR1 := Regs.CR1 or Stop;
            J.Index := J.Index + 1;
         end if;
      elsif (Status and Receive_Not_Empty) /= 0 and then Taking then
         if Left > 3 then
            Store (J, Regs.DR);
            if Left = 4 then
               Regs.CR2 := Regs.CR2 and not Buffer_Interrupt;
            end if;
         elsif Left = 1 then
            Store (J, Regs.DR);
            J.Index := J.Index + 1;
         else
            Regs.CR2 := Regs.CR2 and not Buffer_Interrupt;
         end if;
      elsif (Status and Transmit_Empty) /= 0 and then To_Send then
         Send_Next (B);
      end if;
      if J.Index = J.Count + 1 then
         Finish (B, Bad => False);
      end if;
   end Serve_Event;

   --  A missing acknowledge ends a transfer with a stop. A lost
   --  arbitration, or a start that is still to go out, leaves the bus for a
   --  restart. The bus error flag can be set with no error on the bus, so it
   --  is cleared and the transfer goes on.
   procedure Serve_Error (B : Real_Bus) is
      Regs   : Registers with Import, Address => Base (B);
      Status : constant Unsigned_32 := Regs.SR1;
      Ended  : constant Boolean := (Status and (Arbitration_Lost or Not_Acknowledged or Overrun)) /= 0;
   begin
      Regs.SR1 := not (Status and (Bus_Error or Arbitration_Lost or Not_Acknowledged or Overrun));
      if not Ended or else not Busy_Now (B) then
         return;
      end if;
      Clear_Address (B);
      if (Status and Arbitration_Lost) /= 0 or else (Regs.CR1 and Start) /= 0 then
         Needs_Restart (B) := True;
      elsif (Regs.CR1 and Stop) = 0 then
         Regs.CR1 := Regs.CR1 or Stop;
      end if;
      Finish (B, Bad => True);
   end Serve_Error;

   protected Vectors with Interrupt_Priority => System.Interrupt_Priority'First is
   private
      procedure Event_1 with Attach_Handler => Ada.Interrupts.Names.I2C1_EV_Interrupt;
      procedure Error_1 with Attach_Handler => Ada.Interrupts.Names.I2C1_ER_Interrupt;
      procedure Event_2 with Attach_Handler => Ada.Interrupts.Names.I2C2_EV_Interrupt;
      procedure Error_2 with Attach_Handler => Ada.Interrupts.Names.I2C2_ER_Interrupt;
      procedure Event_3 with Attach_Handler => Ada.Interrupts.Names.I2C3_EV_Interrupt;
      procedure Error_3 with Attach_Handler => Ada.Interrupts.Names.I2C3_ER_Interrupt;
   end Vectors;

   protected body Vectors is
      procedure Event_1 is
      begin
         Serve_Event (I2C1);
      end Event_1;

      procedure Error_1 is
      begin
         Serve_Error (I2C1);
      end Error_1;

      procedure Event_2 is
      begin
         Serve_Event (I2C2);
      end Event_2;

      procedure Error_2 is
      begin
         Serve_Error (I2C2);
      end Error_2;

      procedure Event_3 is
      begin
         Serve_Event (I2C3);
      end Event_3;

      procedure Error_3 is
      begin
         Serve_Error (I2C3);
      end Error_3;
   end Vectors;

   --  A transfer that got no further: its interrupts go off first, so no
   --  handler works on the bus while it restarts.
   procedure Give_Up (B : Real_Bus) is
      Mask  : constant Unsigned_32 := Mask_Interrupts;
      Ended : constant Boolean := not Busy_Now (B);
   begin
      if not Ended then
         Finish (B, Bad => True);
      end if;
      Restore_Interrupts (Mask);
      if not Ended then
         Start_Bus (B);
         Needs_Restart (B) := False;
      end if;
   end Give_Up;

   --  Sends a transfer's start after an earlier stop went out,
   --  and leaves the rest to the interrupts.
   procedure Begin_Transfer (B : Real_Bus) is
      Regs  : Registers with Import, Address => Base (B);
      Since : constant Unsigned_32 := Adaflight.STM32.Time.Micros;
   begin
      Busy_Now (B) := True;
      if Needs_Restart (B) then
         Start_Bus (B);
         Needs_Restart (B) := False;
      end if;
      while (Regs.CR1 and Stop) /= 0 loop
         if Adaflight.STM32.Time.Micros - Since > Timeout_Us then
            Give_Up (B);
            return;
         end if;
      end loop;
      Jobs (B).Since := Adaflight.STM32.Time.Micros;
      --  A handler reads this transfer from the first event on.
      System.Machine_Code.Asm ("", Clobber => "memory", Volatile => True);
      Regs.CR1 := Regs.CR1 or Start;
      Regs.CR2 := Bus_Clock_M or Event_Interrupt or Error_Interrupt;
   end Begin_Transfer;

   procedure Start_Read
     (B : Bus; By : User; Address : Byte; Register : Byte; Into : System.Address; Length : Positive;
      Started : out Boolean) is
   begin
      if B in Real_Bus and then Busy_Now (B) then
         Started := False;
         return;
      end if;
      Started := True;
      if not Usable (B) then
         if B in Real_Bus then
            Last_Failed (B, By) := True;
         end if;
         return;
      end if;
      Jobs (B) :=
        (By => By, Address => Address, Register => Register, Value => 0, Reading => True, Register_Sent => False,
         Target => Into, Count => Length, Index => 0, Since => 0,
         Limit_Us => Timeout_Us + Byte_Timeout_Us * Unsigned_32 (Length));
      Begin_Transfer (B);
   end Start_Read;

   procedure Start_Write (B : Bus; By : User; Address : Byte; Register : Byte; Value : Byte; Started : out Boolean) is
   begin
      if B in Real_Bus and then Busy_Now (B) then
         Started := False;
         return;
      end if;
      Started := True;
      if not Usable (B) then
         if B in Real_Bus then
            Last_Failed (B, By) := True;
         end if;
         return;
      end if;
      Jobs (B) :=
        (By => By, Address => Address, Register => Register, Value => Value, Reading => False,
         Register_Sent => False, Target => System.Null_Address, Count => 1, Index => 0, Since => 0,
         Limit_Us => Timeout_Us + Byte_Timeout_Us);
      Begin_Transfer (B);
   end Start_Write;

   procedure Check (B : Bus; By : User; Busy : out Boolean; Failed : out Boolean) is
   begin
      if B not in Real_Bus then
         Busy := False;
         Failed := True;
         return;
      end if;
      if Busy_Now (B) and then Adaflight.STM32.Time.Micros - Jobs (B).Since > Jobs (B).Limit_Us then
         Give_Up (B);
      end if;
      Busy := Busy_Now (B);
      Failed := Last_Failed (B, By);
      --  Handlers store received bytes that the compiler does not see.
      System.Machine_Code.Asm ("", Clobber => "memory", Volatile => True);
   end Check;

   --  Waits for a bus's transfer to end.
   procedure Wait (B : Real_Bus; By : User; OK : out Boolean) is
      Busy : Boolean;
      Bad  : Boolean;
   begin
      loop
         Check (B, By, Busy, Bad);
         exit when not Busy;
      end loop;
      OK := not Bad;
   end Wait;

   --  Read and Write let a started transfer end first.
   procedure Read (B : Bus; Address : Byte; Register : Byte; Data : out Byte_Array; OK : out Boolean) is
      Ignore : Boolean;
   begin
      Data := (others => 0);
      OK := False;
      if not Usable (B) then
         return;
      end if;
      Wait (B, Other, Ignore);
      Start_Read (B, Other, Address, Register, Data'Address, Data'Length, Ignore);
      Wait (B, Other, OK);
      if not OK then
         Data := (others => 0);
      end if;
   end Read;

   procedure Write (B : Bus; Address : Byte; Register : Byte; Value : Byte; OK : out Boolean) is
      Ignore : Boolean;
   begin
      OK := False;
      if not Usable (B) then
         return;
      end if;
      Wait (B, Other, Ignore);
      Start_Write (B, Other, Address, Register, Value, Ignore);
      Wait (B, Other, OK);
   end Write;
end Adaflight.STM32.I2C;
