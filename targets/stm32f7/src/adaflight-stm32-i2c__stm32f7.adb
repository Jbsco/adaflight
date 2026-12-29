--  I2C master for STM32F7, STM32H7 and AT32. A bus's event and error
--  interrupts run each transfer. The timing register sets the bus clock from
--  the platform's. To read a register, the driver writes its number, sends a
--  repeated start and takes the bytes, and the peripheral sends the stop. A
--  missing acknowledge, a lost arbitration or a timeout fails a transfer and
--  counts as an error. The last two also restart the peripheral.
with Ada.Interrupts.Names;
with System.Machine_Code;
with Interfaces;
with Adaflight.I2C_Pins;
with Adaflight.I2C_Timing;
with Adaflight.STM32.GPIO;
with Adaflight.STM32.Platform;
with Adaflight.STM32.Time;
with Adaflight.STM32.Memory;
with Adaflight.STM32.I2C.Family;
with Adaflight.STM32.I2C.Lines;
package body Adaflight.STM32.I2C is
   package GPIO renames Adaflight.STM32.GPIO;
   subtype Unsigned_32 is Interfaces.Unsigned_32;
   use type Interfaces.Unsigned_8;
   use type Interfaces.Unsigned_16;
   use type Interfaces.Unsigned_32;
   function Shift_Left (Value : Unsigned_32; Amount : Natural) return Unsigned_32 renames Interfaces.Shift_Left;

   type Registers is record
      CR1      : Unsigned_32;
      CR2      : Unsigned_32;
      OAR1     : Unsigned_32;
      OAR2     : Unsigned_32;
      TIMINGR  : Unsigned_32;
      TIMEOUTR : Unsigned_32;
      ISR      : Unsigned_32;
      ICR      : Unsigned_32;
      PECR     : Unsigned_32;
      RXDR     : Unsigned_32;
      TXDR     : Unsigned_32;
   end record with Volatile;
   for Registers use record
      CR1      at 16#00# range 0 .. 31;
      CR2      at 16#04# range 0 .. 31;
      OAR1     at 16#08# range 0 .. 31;
      OAR2     at 16#0C# range 0 .. 31;
      TIMINGR  at 16#10# range 0 .. 31;
      TIMEOUTR at 16#14# range 0 .. 31;
      ISR      at 16#18# range 0 .. 31;
      ICR      at 16#1C# range 0 .. 31;
      PECR     at 16#20# range 0 .. 31;
      RXDR     at 16#24# range 0 .. 31;
      TXDR     at 16#28# range 0 .. 31;
   end record;
   Base : constant array (Bus) of System.Address :=
     (I2C1 => System'To_Address (16#4000_5400#), I2C2 => System'To_Address (16#4000_5800#),
      I2C3 => System'To_Address (16#4000_5C00#), I2C4 => System'To_Address (Adaflight.STM32.Memory.I2C4_Base));
   Clock_Bit : constant array (Bus) of Unsigned_32 :=
     (I2C1 => 2 ** 21, I2C2 => 2 ** 22, I2C3 => 2 ** 23, I2C4 => 2 ** Adaflight.STM32.Memory.I2C4_Enable_Bit);
   RCC_APB1ENR  : Unsigned_32
     with Volatile, Import, Address => System'To_Address (Adaflight.STM32.Memory.RCC_APB1_Enable);
   RCC_APB1RSTR : Unsigned_32
     with Volatile, Import, Address => System'To_Address (Adaflight.STM32.Memory.RCC_APB1_Reset);
   RCC_I2C4_ENR  : Unsigned_32
     with Volatile, Import, Address => System'To_Address (Adaflight.STM32.Memory.RCC_I2C4_Enable);
   RCC_I2C4_RSTR : Unsigned_32
     with Volatile, Import, Address => System'To_Address (Adaflight.STM32.Memory.RCC_I2C4_Reset);
   Enable       : constant Unsigned_32 := 2 ** 0;
   --  Transmit, receive, no acknowledge, stop, transfer complete and errors.
   Interrupts   : constant Unsigned_32 := 2#1111_0110#;
   Read_Request : constant Unsigned_32 := 2 ** 10;
   Start        : constant Unsigned_32 := 2 ** 13;
   Auto_End     : constant Unsigned_32 := 2 ** 25;
   Transmit_Empty            : constant Unsigned_32 := 2 ** 0;
   Transmit_Interrupt_Status : constant Unsigned_32 := 2 ** 1;
   Receive_Not_Empty         : constant Unsigned_32 := 2 ** 2;
   Not_Acknowledged          : constant Unsigned_32 := 2 ** 4;
   Stop_Detected             : constant Unsigned_32 := 2 ** 5;
   Transfer_Complete         : constant Unsigned_32 := 2 ** 6;
   Bus_Error                 : constant Unsigned_32 := 2 ** 8;
   Arbitration_Lost          : constant Unsigned_32 := 2 ** 9;
   Overrun                   : constant Unsigned_32 := 2 ** 10;

   Running : array (Bus) of Boolean := (others => False);
   Failed  : Interfaces.Unsigned_16 := 0;

   Idle : constant Unsigned_32 := Shift_Left (Unsigned_32 (Family.Digital_Filter), 8) or Enable;

   --  Peripheral off, which clears its state, then on with its digital filter
   --  and no interrupts. A read lets that first write take effect.
   procedure Switch_On (B : Bus) is
      Regs   : Registers with Import, Address => Base (B);
      Ignore : Unsigned_32;
   begin
      Regs.CR1 := Idle and not Enable;
      Ignore := Regs.CR1;
      Regs.CR1 := Idle;
   end Switch_On;

   function Pin_Function (B : Bus; L : I2C_Pins.Line; Tag : Interfaces.Unsigned_8) return I2C_Pins.Pin_Function is
     (I2C_Pins.Function_Of (Adaflight.STM32.Memory.Pin_Chip, Bus'Pos (B) + 1, L, Tag))
   with No_Inline;
   function Pin_Function (B : Bus; L : I2C_Pins.Line; P : Adaflight.Pins.Pin) return GPIO.Alternate_Function is
     (GPIO.Alternate_Function (Pin_Function (B, L, Interfaces.Unsigned_8 (Adaflight.Pins.Tag_Of (P)))));

   function On_Bus (B : Bus; SCL, SDA : Interfaces.Unsigned_8) return Boolean is
     (Pin_Function (B, I2C_Pins.SCL, SCL) /= 0 and then Pin_Function (B, I2C_Pins.SDA, SDA) /= 0);

   procedure Init (B : Bus; SCL, SDA : Adaflight.Pins.Pin; Speed : Speed_KHz := Speed_KHz'Last) is
      Regs : Registers with Import, Address => Base (B);
   begin
      if B = I2C4 then
         RCC_I2C4_ENR := RCC_I2C4_ENR or Clock_Bit (B);
         RCC_I2C4_RSTR := RCC_I2C4_RSTR or Clock_Bit (B);
         RCC_I2C4_RSTR := RCC_I2C4_RSTR and not Clock_Bit (B);
      else
         RCC_APB1ENR := RCC_APB1ENR or Clock_Bit (B);
         RCC_APB1RSTR := RCC_APB1RSTR or Clock_Bit (B);
         RCC_APB1RSTR := RCC_APB1RSTR and not Clock_Bit (B);
      end if;
      GPIO.Enable_Port (SCL.Port);
      GPIO.Enable_Port (SDA.Port);
      Lines.Free_Bus (SCL, SDA);
      GPIO.Set_Alternate (SCL, Pin_Function (B, I2C_Pins.SCL, SCL), GPIO.Up);
      GPIO.Set_Open_Drain (SCL);
      GPIO.Set_Alternate (SDA, Pin_Function (B, I2C_Pins.SDA, SDA), GPIO.Up);
      GPIO.Set_Open_Drain (SDA);
      Regs.CR1 := 0;
      Regs.TIMINGR := Adaflight.I2C_Timing.Timing (Adaflight.STM32.Platform.APB1_Hz, Speed, 0);
      Switch_On (B);
      Running (B) := True;
   end Init;

   function Started (B : Bus) return Boolean is (Running (B));

   function Errors return Interfaces.Unsigned_16 is (Failed);
   function Restarts return Interfaces.Unsigned_16 is (0);

   --  The transfer's control word for a device: its address, the byte count
   --  and the direction, with the end automatic when asked.
   function Control (Address : Byte; Count : Natural; Reading : Boolean; Auto : Boolean) return Unsigned_32 is
     (Shift_Left (Unsigned_32 (Address), 1) or Shift_Left (Unsigned_32 (Count), 16)
      or (if Reading then Read_Request else 0) or (if Auto then Auto_End else 0) or Start);

   --  A bus's transfer. Index counts its bytes, is -1 before its register
   --  goes out, and is Count at its end.
   type Transfer is record
      By        : User;
      Address   : Byte;
      Register  : Byte;
      Value     : Byte;
      Reading   : Boolean;
      Restarted : Boolean;
      Refused   : Boolean;
      Target    : System.Address;
      Count     : Natural;
      Index     : Integer;
      Since     : Unsigned_32;
      Limit_Us  : Unsigned_32;
   end record;
   Jobs : array (Bus) of Transfer with Linker_Section => ".bss.ccm", Suppress_Initialization;
   --  What the handlers leave for a task.
   Busy_Now    : array (Bus) of Boolean := (others => False) with Atomic_Components;
   Last_Failed : array (Bus, User) of Boolean := (others => (others => False)) with Atomic_Components;

   --  A transfer's end, with its bus's interrupts off until the next one.
   procedure Finish (B : Bus; Bad : Boolean) is
      Regs : Registers with Import, Address => Base (B);
   begin
      Regs.CR1 := Idle;
      Last_Failed (B, Jobs (B).By) := Bad;
      if Bad then
         Failed := Failed + 1;
      end if;
      Busy_Now (B) := False;
   end Finish;

   procedure Store (J : in out Transfer; Value : Unsigned_32) is
      Bytes : Byte_Array (0 .. 254) with Import, Address => J.Target;
   begin
      if J.Index in 0 .. J.Count - 1 then
         Bytes (J.Index) := Byte (Value and 16#FF#);
      end if;
      J.Index := J.Index + 1;
   end Store;

   --  One event of a transfer. After a missing acknowledge the peripheral
   --  sends a stop by itself, and a byte that did not go out is discarded.
   --  A transfer ends at its stop.
   procedure Serve_Event (B : Bus) is
      Regs   : Registers with Import, Address => Base (B);
      J      : Transfer renames Jobs (B);
      Status : constant Unsigned_32 := Regs.ISR;
   begin
      if not Busy_Now (B) then
         return;
      end if;
      if (Status and Not_Acknowledged) /= 0 then
         Regs.ICR := Not_Acknowledged;
         J.Refused := True;
         if (Status and Transmit_Interrupt_Status) /= 0 then
            Regs.TXDR := 0;
         end if;
         Regs.ISR := Transmit_Empty;
      elsif (Status and Receive_Not_Empty) /= 0 then
         Store (J, Regs.RXDR);
      elsif (Status and Transmit_Interrupt_Status) /= 0 then
         Regs.TXDR := Unsigned_32 (if J.Index < 0 then J.Register else J.Value);
         J.Index := J.Index + 1;
      elsif (Status and Transfer_Complete) /= 0 and then not J.Restarted then
         J.Restarted := True;
         Regs.CR2 := Control (J.Address, J.Count, Reading => True, Auto => True);
      end if;
      if (Status and Stop_Detected) /= 0 then
         Regs.ICR := Stop_Detected;
         Finish (B, Bad => J.Refused or else J.Index /= J.Count);
      end if;
   end Serve_Event;

   --  A lost arbitration ends a transfer. The bus error flag can be set with
   --  no error on the bus, so it is cleared and the transfer goes on.
   procedure Serve_Error (B : Bus) is
      Regs   : Registers with Import, Address => Base (B);
      Status : constant Unsigned_32 := Regs.ISR;
   begin
      Regs.ICR := Bus_Error or Arbitration_Lost or Overrun;
      if (Status and (Arbitration_Lost or Overrun)) /= 0 and then Busy_Now (B) then
         Finish (B, Bad => True);
         Switch_On (B);
      end if;
   end Serve_Error;

   --  I2C4's interrupts have these numbers on STM32F7 and STM32H7. An AT32F435
   --  and an STM32F722 have no I2C4 and nothing at these numbers.
   I2C4_Event : constant Ada.Interrupts.Interrupt_ID := 95;
   I2C4_Error : constant Ada.Interrupts.Interrupt_ID := 96;

   protected Vectors with Interrupt_Priority => System.Interrupt_Priority'First is
   private
      procedure Event_1 with Attach_Handler => Ada.Interrupts.Names.I2C1_EV_Interrupt;
      procedure Error_1 with Attach_Handler => Ada.Interrupts.Names.I2C1_ER_Interrupt;
      procedure Event_2 with Attach_Handler => Ada.Interrupts.Names.I2C2_EV_Interrupt;
      procedure Error_2 with Attach_Handler => Ada.Interrupts.Names.I2C2_ER_Interrupt;
      procedure Event_3 with Attach_Handler => Ada.Interrupts.Names.I2C3_EV_Interrupt;
      procedure Error_3 with Attach_Handler => Ada.Interrupts.Names.I2C3_ER_Interrupt;
      procedure Event_4 with Attach_Handler => I2C4_Event;
      procedure Error_4 with Attach_Handler => I2C4_Error;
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

      procedure Event_4 is
      begin
         Serve_Event (I2C4);
      end Event_4;

      procedure Error_4 is
      begin
         Serve_Error (I2C4);
      end Error_4;
   end Vectors;

   --  A transfer that got no further. Its interrupts are masked, so no
   --  handler runs while its peripheral restarts.
   procedure Give_Up (B : Bus) is
      Mask : constant Unsigned_32 := Lines.Mask_Interrupts;
   begin
      if Busy_Now (B) then
         Finish (B, Bad => True);
         Switch_On (B);
      end if;
      Lines.Restore_Interrupts (Mask);
   end Give_Up;

   --  Starts a transfer and leaves the rest to the interrupts.
   procedure Begin_Transfer (B : Bus) is
      Regs : Registers with Import, Address => Base (B);
      J    : Transfer renames Jobs (B);
      --  A read from a register writes the register's number first. Its handler
      --  then starts the read.
      Reading_First : constant Boolean := J.Reading and then J.Index = 0;
      Bytes         : constant Natural := (if Reading_First then J.Count elsif J.Reading then 1 else J.Count - J.Index);
   begin
      Busy_Now (B) := True;
      J.Since := Adaflight.STM32.Time.Micros;
      --  A handler reads this transfer from the first event on.
      System.Machine_Code.Asm ("", Clobber => "memory", Volatile => True);
      Regs.CR1 := Idle or Interrupts;
      Regs.CR2 := Control (J.Address, Bytes, Reading => Reading_First, Auto => Reading_First or else not J.Reading);
   end Begin_Transfer;

   procedure Start_Read
     (B : Bus; By : User; Address : Byte; Register : Byte; Into : System.Address; Length : Positive;
      Started : out Boolean) is
   begin
      Started := not Busy_Now (B);
      if not Started then
         return;
      end if;
      if not Running (B) then
         Last_Failed (B, By) := True;
         return;
      end if;
      Jobs (B) :=
        (By => By, Address => Address, Register => Register, Value => 0, Reading => True, Restarted => False,
         Refused => False, Target => Into, Count => Length, Index => (if Register = No_Register then 0 else -1),
         Since => 0, Limit_Us => Timeout_Us + Byte_Timeout_Us * Unsigned_32 (Length));
      Begin_Transfer (B);
   end Start_Read;

   procedure Start_Write (B : Bus; By : User; Address : Byte; Register : Byte; Value : Byte; Started : out Boolean) is
   begin
      Started := not Busy_Now (B);
      if not Started then
         return;
      end if;
      if not Running (B) then
         Last_Failed (B, By) := True;
         return;
      end if;
      Jobs (B) :=
        (By => By, Address => Address, Register => Register, Value => Value, Reading => False, Restarted => False,
         Refused => False, Target => System.Null_Address, Count => 1,
         Index => (if Register = No_Register then 0 else -1), Since => 0, Limit_Us => Timeout_Us + Byte_Timeout_Us);
      Begin_Transfer (B);
   end Start_Write;

   procedure Check (B : Bus; By : User; Busy : out Boolean; Failed : out Boolean) is
   begin
      if Busy_Now (B) and then Adaflight.STM32.Time.Micros - Jobs (B).Since > Jobs (B).Limit_Us then
         Give_Up (B);
      end if;
      Busy := Busy_Now (B);
      Failed := Last_Failed (B, By);
      --  Handlers store received bytes that the compiler does not see.
      System.Machine_Code.Asm ("", Clobber => "memory", Volatile => True);
   end Check;

   --  Waits for a bus's transfer to end.
   procedure Wait (B : Bus; By : User; OK : out Boolean) is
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
      Wait (B, Other, Ignore);
      Start_Write (B, Other, Address, Register, Value, Ignore);
      Wait (B, Other, OK);
   end Write;
end Adaflight.STM32.I2C;
