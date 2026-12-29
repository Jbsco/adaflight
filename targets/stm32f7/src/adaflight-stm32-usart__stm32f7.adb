with Ada.Interrupts.Names;
with System;
with Adaflight.Board;
with Adaflight.Pins; use Adaflight.Pins;
with Adaflight.STM32.GPIO;
with Adaflight.STM32.Time;
with Adaflight.STM32.Platform;
--  The STM32F7's UART register set: the control registers first, the
--  status in ISR with its clear register, and the data split into RDR and
--  TDR. The overrun flag is cleared through ICR before the bytes are read.
with Adaflight.STM32.Memory;
with Adaflight.UART_Pins;
package body Adaflight.STM32.USART is
   use type Interfaces.Unsigned_32;
   type Registers is record
      CR1  : Unsigned_32;
      CR2  : Unsigned_32;
      CR3  : Unsigned_32;
      BRR  : Unsigned_32;
      GTPR : Unsigned_32;
      RTOR : Unsigned_32;
      RQR  : Unsigned_32;
      ISR  : Unsigned_32;
      ICR  : Unsigned_32;
      RDR  : Unsigned_32;
      TDR  : Unsigned_32;
   end record with Volatile;
   for Registers use record
      CR1  at 16#00# range 0 .. 31;
      CR2  at 16#04# range 0 .. 31;
      CR3  at 16#08# range 0 .. 31;
      BRR  at 16#0C# range 0 .. 31;
      GTPR at 16#10# range 0 .. 31;
      RTOR at 16#14# range 0 .. 31;
      RQR  at 16#18# range 0 .. 31;
      ISR  at 16#1C# range 0 .. 31;
      ICR  at 16#20# range 0 .. 31;
      RDR  at 16#24# range 0 .. 31;
      TDR  at 16#28# range 0 .. 31;
   end record;
   Base : constant array (Hardware) of System.Address :=
     (UART1 => System'To_Address (16#4001_1000#),
      UART2 => System'To_Address (16#4000_4400#),
      UART3 => System'To_Address (16#4000_4800#),
      UART4 => System'To_Address (16#4000_4C00#),
      UART5 => System'To_Address (16#4000_5000#),
      UART6 => System'To_Address (16#4001_1400#));
   Bus_Hz : constant array (Hardware) of Positive :=
     (UART1 | UART6 => Adaflight.STM32.Platform.APB2_Hz, UART2 | UART3 | UART4 | UART5 => Adaflight.STM32.Platform.APB1_Hz);
   TX : constant array (Hardware) of Pin :=
     (UART1 => Adaflight.Board.UART1_TX_Pin, UART2 => Adaflight.Board.UART2_TX_Pin,
      UART3 => Adaflight.Board.UART3_TX_Pin, UART4 => Adaflight.Board.UART4_TX_Pin,
      UART5 => Adaflight.Board.UART5_TX_Pin, UART6 => Adaflight.Board.UART6_TX_Pin);
   RX : constant array (Hardware) of Pin :=
     (UART1 => Adaflight.Board.UART1_RX_Pin, UART2 => Adaflight.Board.UART2_RX_Pin,
      UART3 => Adaflight.Board.UART3_RX_Pin, UART4 => Adaflight.Board.UART4_RX_Pin,
      UART5 => Adaflight.Board.UART5_RX_Pin, UART6 => Adaflight.Board.UART6_RX_Pin);

   --  A software serial port's pin by its tag, port A's first pin for none.
   function Soft_Pin (Tag : Interfaces.Unsigned_8) return Pin is (Pin_Of (Natural'Max (16, Natural (Tag))));

   function TX_Pin (N : Number) return Pin is
     (if N in Software then Soft_Pin (Soft_Serial.TX_Tag (Soft_Port (N))) else TX (N));
   function RX_Pin (N : Number) return Pin is
     (if N in Software then Soft_Pin (Soft_Serial.RX_Tag (Soft_Port (N))) else RX (N));
   RCC_APB1ENR : Unsigned_32
     with Volatile, Import, Address => System'To_Address (Adaflight.STM32.Memory.RCC_APB1_Enable);
   RCC_APB2ENR : Unsigned_32
     with Volatile, Import, Address => System'To_Address (Adaflight.STM32.Memory.RCC_APB2_Enable);

   Receive_Not_Empty : constant Unsigned_32 := 2 ** 5;
   Overrun           : constant Unsigned_32 := 2 ** 3;
   Register_Empty    : constant Unsigned_32 := 2 ** 7;
   Receiver_Enable   : constant Unsigned_32 := 2 ** 2;
   Transmitter       : constant Unsigned_32 := 2 ** 3;
   Receive_Interrupt : constant Unsigned_32 := 2 ** 5;
   Transmit_Interrupt : constant Unsigned_32 := 2 ** 7;
   Enable            : constant Unsigned_32 := 2 ** 0;
   Stop_Bits_2       : constant Unsigned_32 := 2 ** 13;
   Swap_Lines        : constant Unsigned_32 := 2 ** 15;
   Parity_Control    : constant Unsigned_32 := 2 ** 10;
   Word_9_Bits       : constant Unsigned_32 := 2 ** 12;
   Half_Duplex_Select : constant Unsigned_32 := 2 ** 3;

   Ring_Size : constant := 256;
   type Ring_Index is mod Ring_Size;
   type Ring_Bytes is array (Ring_Index) of Byte;
   type Ring_Times is array (Ring_Index) of Unsigned_32;
   --  The received bytes: the interrupt appends while the ring has room and
   --  drops the rest, the take removes from the head.
   type Ring is record
      Bytes : Ring_Bytes := (others => 0);
      Head  : Ring_Index := 0;
   end record;
   --  The bytes in each port's ring. Interrupts add to a count, and takes in
   --  the protected object subtract. Take reads it first and ends on zero.
   type Counts is array (Hardware) of Natural range 0 .. Ring_Size with Atomic_Components;
   Waiting : Counts := (others => 0);
   --  Each port the board has takes a ring, numbered in port order; a port it lacks takes none.
   Through_1 : constant := Boolean'Pos (Adaflight.Board.Has_UART1);
   Through_2 : constant := Through_1 + Boolean'Pos (Adaflight.Board.Has_UART2);
   Through_3 : constant := Through_2 + Boolean'Pos (Adaflight.Board.Has_UART3);
   Through_4 : constant := Through_3 + Boolean'Pos (Adaflight.Board.Has_UART4);
   Through_5 : constant := Through_4 + Boolean'Pos (Adaflight.Board.Has_UART5);
   Slots     : constant := Through_5 + Boolean'Pos (Adaflight.Board.Has_UART6);
   subtype Slot_Number is Natural range 0 .. Slots;
   Slot_Of : constant array (Hardware) of Slot_Number :=
     (UART1 => Through_1,
      UART2 => Through_2 * Boolean'Pos (Adaflight.Board.Has_UART2),
      UART3 => Through_3 * Boolean'Pos (Adaflight.Board.Has_UART3),
      UART4 => Through_4 * Boolean'Pos (Adaflight.Board.Has_UART4),
      UART5 => Through_5 * Boolean'Pos (Adaflight.Board.Has_UART5),
      UART6 => Slots * Boolean'Pos (Adaflight.Board.Has_UART6));
   type Rings is array (1 .. Slots) of Ring;
   Queues : Rings;

   --  A transmit ring: the bytes queued, the next to send and the count.
   type Send_Ring is record
      Bytes : Ring_Bytes := (others => 0);
      Head  : Ring_Index := 0;
      Fill  : Natural range 0 .. Ring_Size := 0;
   end record;
   type Send_Rings is array (1 .. Slots) of Send_Ring;
   Sends : Send_Rings;

   --  The ring whose bytes keep their arrival times, zero for none.
   Timed_Slot : Slot_Number := 0 with Atomic;
   --  The arrival times of the bytes in the timed UART's ring.
   Stamps : Ring_Times := (others => 0);

   --  A UART's interrupt: a received byte into its ring, then its next byte
   --  to send. An empty transmit ring turns that interrupt off.
   procedure Serve (N : Hardware) with No_Inline;
   procedure Serve (N : Hardware) is
      Regs   : Registers with Import, Address => Base (N);
      S      : constant Slot_Number := Slot_Of (N);
      Status : constant Unsigned_32 := Regs.ISR;
   begin
      if S = 0 then
         return;
      end if;
      if (Status and Overrun) /= 0 then
         Regs.ICR := Overrun;
      end if;
      if (Status and Receive_Not_Empty) /= 0 then
         declare
            Value : constant Unsigned_32 := Regs.RDR and 16#FF#;
            Fill  : constant Natural := Waiting (N);
            Next  : Ring_Index;
         begin
            if Fill < Ring_Size then
               Next := Queues (S).Head + Ring_Index'Mod (Unsigned_32 (Fill));
               Queues (S).Bytes (Next) := Byte (Value);
               if S = Timed_Slot then
                  Stamps (Next) := Time.Counter_Micros;
               end if;
               Waiting (N) := Fill + 1;
            end if;
         end;
      end if;
      if (Status and Register_Empty) /= 0 and then (Regs.CR1 and Transmit_Interrupt) /= 0 then
         declare
            Q : Send_Ring renames Sends (S);
         begin
            if Q.Fill > 0 then
               Regs.TDR := Unsigned_32 (Q.Bytes (Q.Head));
               Q.Head := Q.Head + 1;
               Q.Fill := Q.Fill - 1;
            end if;
            if Q.Fill = 0 then
               Regs.CR1 := Regs.CR1 and not Transmit_Interrupt;
            end if;
         end;
      end if;
   end Serve;

   --  The entries that the vector table names for the UARTs. The run-time
   --  library does not know that one runs, so Serve calls none of its
   --  routines except the last chance handler.
   procedure Enter_1 with Export, Convention => Asm, External_Name => "adaflight_uart1_trap";
   procedure Enter_2 with Export, Convention => Asm, External_Name => "adaflight_uart2_trap";
   procedure Enter_3 with Export, Convention => Asm, External_Name => "adaflight_uart3_trap";
   procedure Enter_4 with Export, Convention => Asm, External_Name => "adaflight_uart4_trap";
   procedure Enter_5 with Export, Convention => Asm, External_Name => "adaflight_uart5_trap";
   procedure Enter_6 with Export, Convention => Asm, External_Name => "adaflight_uart6_trap";

   procedure Enter_1 is
   begin
      Serve (UART1);
   end Enter_1;

   procedure Enter_2 is
   begin
      Serve (UART2);
   end Enter_2;

   procedure Enter_3 is
   begin
      Serve (UART3);
   end Enter_3;

   procedure Enter_4 is
   begin
      Serve (UART4);
   end Enter_4;

   procedure Enter_5 is
   begin
      Serve (UART5);
   end Enter_5;

   procedure Enter_6 is
   begin
      Serve (UART6);
   end Enter_6;

   --  The rings' lock. A task has it at the UART vectors' own priority, which
   --  masks them. Its handlers never run: attaching one sets its vector's
   --  priority and enables it.
   protected Receivers with Interrupt_Priority => System.Interrupt_Priority'First is
      procedure Take (N : Hardware; Into : out Byte_Array; Times : out Time_Array; Count : out Natural);
      procedure Queue (N : Hardware; Data : Byte_Array; Taken : out Natural);
      function Free (N : Hardware) return Natural;
      function Empty (N : Hardware) return Boolean;
   private
      procedure Vector_1 with Attach_Handler => Ada.Interrupts.Names.USART1_Interrupt;
      procedure Vector_2 with Attach_Handler => Ada.Interrupts.Names.USART2_Interrupt;
      procedure Vector_3 with Attach_Handler => Ada.Interrupts.Names.USART3_Interrupt;
      procedure Vector_4 with Attach_Handler => Ada.Interrupts.Names.UART4_Interrupt;
      procedure Vector_5 with Attach_Handler => Ada.Interrupts.Names.UART5_Interrupt;
      procedure Vector_6 with Attach_Handler => Ada.Interrupts.Names.USART6_Interrupt;
   end Receivers;

   protected body Receivers is
      procedure Vector_1 is null;
      procedure Vector_2 is null;
      procedure Vector_3 is null;
      procedure Vector_4 is null;
      procedure Vector_5 is null;
      procedure Vector_6 is null;

      procedure Queue (N : Hardware; Data : Byte_Array; Taken : out Natural) is
         Regs : Registers with Import, Address => Base (N);
         S    : constant Slot_Number := Slot_Of (N);
         Next : Ring_Index;
         --  Bytes that fit before the ring wraps.
         Before_End : Natural;
      begin
         Taken := 0;
         if S = 0 then
            return;
         end if;
         declare
            Q    : Send_Ring renames Sends (S);
            Ring : Byte_Array (0 .. Ring_Size - 1) with Import, Address => Q.Bytes'Address;
         begin
            Taken := Natural'Min (Data'Length, Ring_Size - Q.Fill);
            Next := Q.Head + Ring_Index'Mod (Unsigned_32 (Q.Fill));
            Before_End := Natural'Min (Taken, Ring_Size - Natural (Next));
            Ring (Natural (Next) .. Natural (Next) + Before_End - 1) := Data (Data'First .. Data'First + Before_End - 1);
            Ring (0 .. Taken - Before_End - 1) := Data (Data'First + Before_End .. Data'First + Taken - 1);
            Q.Fill := Q.Fill + Taken;
            if Q.Fill > 0 then
               Regs.CR1 := Regs.CR1 or Transmit_Interrupt;
            end if;
         end;
      end Queue;

      function Free (N : Hardware) return Natural is
        (if Slot_Of (N) = 0 then 0 else Ring_Size - Sends (Slot_Of (N)).Fill);

      function Empty (N : Hardware) return Boolean is
         Regs : Registers with Import, Address => Base (N);
      begin
         return Slot_Of (N) = 0 or else (Sends (Slot_Of (N)).Fill = 0 and then (Regs.ISR and Register_Empty) /= 0);
      end Empty;

      procedure Take (N : Hardware; Into : out Byte_Array; Times : out Time_Array; Count : out Natural) is
         S     : constant Slot_Number := Slot_Of (N);
         Timed : constant Boolean := S = Timed_Slot;
         Now   : constant Interfaces.Unsigned_32 := (if Timed or else Times'Length = 0 then 0 else Time.Micros);
      begin
         Count := 0;
         if S = 0 then
            return;
         end if;
         declare
            Q : Ring renames Queues (S);
         begin
            Count := Natural'Min (Into'Length, Waiting (N));
            for K in 0 .. Count - 1 loop
               Into (Into'First + K) := Q.Bytes (Q.Head);
               if Times'Length > 0 then
                  Times (Times'First + K) := (if Timed then Stamps (Q.Head) else Now);
               end if;
               Q.Head := Q.Head + 1;
            end loop;
            Waiting (N) := Waiting (N) - Count;
         end;
      end Take;
   end Receivers;

   --  A half duplex line configures the transmit pin alone at low speed, as
   --  the reference does on the F4, and sets the half duplex selection.
   --  The inverter pins by UART, zero where the board has none.
   Inverter_Tags : constant array (Hardware) of Natural :=
     (UART1 => Adaflight.Board.Inverter_UART1_Tag, UART2 => Adaflight.Board.Inverter_UART2_Tag,
      UART3 => Adaflight.Board.Inverter_UART3_Tag, UART4 => Adaflight.Board.Inverter_UART4_Tag,
      UART5 => Adaflight.Board.Inverter_UART5_Tag, UART6 => Adaflight.Board.Inverter_UART6_Tag);

   procedure Set_Inverter (N : Hardware; On : Boolean) is
      Tag : constant Natural := Inverter_Tags (N);
   begin
      if Tag /= 0 then
         declare
            P : constant Pin := (Port => Port_Name'Val (Tag / 16 - 1), Number => Pin_Number (Tag mod 16));
         begin
            GPIO.Enable_Port (P.Port);
            GPIO.Set_Output (P);
            if On then
               GPIO.Set_High (P);
            else
               GPIO.Set_Low (P);
            end if;
         end;
      end if;
   end Set_Inverter;

   procedure Init_Inverters is
   begin
      for N in Hardware loop
         Set_Inverter (N, False);
      end loop;
   end Init_Inverters;

   Started_With : array (Number) of Settings;

   function Current (N : Number) return Settings is (Started_With (N));

   --  How UART N uses pin P as line L.
   function Pin_Use (N : Hardware; L : UART_Pins.Line; P : Pin) return UART_Pins.Pin_Use is
     (UART_Pins.Use_Of
        (Adaflight.STM32.Memory.Pin_Chip, Hardware'Pos (N) + 1, L, Interfaces.Unsigned_8 (Tag_Of (P))));

   procedure Start
     (N : Hardware; Baud : Positive; Two_Stop_Bits : Boolean; Line : Half_Duplex; Even_Parity : Boolean;
      Inverted : Boolean)
   is
      Regs : Registers with Import, Address => Base (N);
      --  Sixteen times the baud rate divider, rounded.
      Divider : constant Natural := (Bus_Hz (N) + Baud / 2) / Baud;
      TX_Use  : constant UART_Pins.Pin_Use := Pin_Use (N, UART_Pins.TX, TX (N));
      RX_Use  : constant UART_Pins.Pin_Use := Pin_Use (N, UART_Pins.RX, RX (N));
   begin
      Started_With (N) :=
        (Started => True, Baud => Baud, Two_Stop_Bits => Two_Stop_Bits, Line => Line, Even_Parity => Even_Parity,
         Inverted => Inverted);
      Set_Inverter (N, Inverted);
      if TX_Use.AF /= 0 then
         GPIO.Enable_Port (TX (N).Port);
         if Line.On then
            GPIO.Set_Alternate (TX (N), GPIO.Alternate_Function (TX_Use.AF), Line.Resistor, Rate => GPIO.Low);
            if not Line.Push_Pull then
               GPIO.Set_Open_Drain (TX (N));
            end if;
         else
            GPIO.Set_Alternate (TX (N), GPIO.Alternate_Function (TX_Use.AF));
         end if;
      end if;
      if RX_Use.AF /= 0 and then not Line.On then
         GPIO.Enable_Port (RX (N).Port);
         GPIO.Set_Alternate (RX (N), GPIO.Alternate_Function (RX_Use.AF), GPIO.Up);
      end if;
      case N is
         when UART1 => RCC_APB2ENR := RCC_APB2ENR or 2 ** 4;
         when UART6 => RCC_APB2ENR := RCC_APB2ENR or 2 ** 5;
         when UART2 => RCC_APB1ENR := RCC_APB1ENR or 2 ** 17;
         when UART3 => RCC_APB1ENR := RCC_APB1ENR or 2 ** 18;
         when UART4 => RCC_APB1ENR := RCC_APB1ENR or 2 ** 19;
         when UART5 => RCC_APB1ENR := RCC_APB1ENR or 2 ** 20;
      end case;
      Regs.CR1 := 0;
      Regs.BRR := Unsigned_32 (Divider / 16) * 16 + Unsigned_32 (Divider mod 16);
      Regs.CR2 := (if Two_Stop_Bits then Stop_Bits_2 else 0)
        or (if TX_Use.Swapped or else RX_Use.Swapped then Swap_Lines else 0);
      Regs.CR3 := (if Line.On then Half_Duplex_Select else 0);
      Regs.CR1 := (if Even_Parity then Word_9_Bits or Parity_Control else 0)
        or Enable or Transmitter or Receiver_Enable or Receive_Interrupt;
   end Start;

   procedure Init
     (N : Number; Baud : Positive; Two_Stop_Bits : Boolean := False; Line : Half_Duplex := Full_Duplex;
      Even_Parity : Boolean := False; Inverted : Boolean := False)
   is
      Opened : Boolean;
   begin
      if not Present (N) then
         return;
      end if;
      if N in Software then
         if Soft_Serial.Is_Open (Soft_Port (N)) then
            Soft_Serial.Set_Baud (Soft_Port (N), Baud, Opened);
            if Opened then
               Started_With (N).Baud := Baud;
            end if;
         else
            Soft_Serial.Open (Soft_Port (N), Baud, Line.On, Inverted, Line.Resistor, Opened);
            Started_With (N) :=
              (Started => Opened, Baud => Baud, Two_Stop_Bits => False, Line => Line, Even_Parity => False,
               Inverted => Inverted);
         end if;
      else
         Start (N, Baud, Two_Stop_Bits, Line, Even_Parity, Inverted);
      end if;
   end Init;

   procedure Put (Into : in out Port; Text : String) is
      Data : Byte_Array (0 .. Text'Length - 1);
   begin
      for I in Data'Range loop
         Data (I) := Byte (Character'Pos (Text (Text'First + I)));
      end loop;
      Put (Into, Data);
   end Put;

   --  Every byte queued, waiting for room while the interrupt drains the
   --  ring. A software serial port that cannot send takes none.
   procedure Put (Into : in out Port; Data : Byte_Array) is
      Next  : Natural := Data'First;
      Taken : Natural;
   begin
      if Into.Which in Software then
         declare
            P : constant Soft_Serial.Port_Number := Soft_Port (Into.Which);
         begin
            while Next <= Data'Last loop
               Soft_Serial.Queue (P, Data (Next .. Data'Last), Taken);
               exit when Taken = 0 and then Soft_Serial.Free (P) = 0 and then Soft_Serial.Transmit_Empty (P);
               Next := Next + Taken;
            end loop;
         end;
         return;
      end if;
      while Next <= Data'Last loop
         Receivers.Queue (Into.Which, Data (Next .. Data'Last), Taken);
         Next := Next + Taken;
      end loop;
   end Put;

   procedure Queue (N : Number; Data : Byte_Array; Taken : out Natural) is
   begin
      if N in Software then
         Soft_Serial.Queue (Soft_Port (N), Data, Taken);
      else
         Receivers.Queue (N, Data, Taken);
      end if;
   end Queue;

   function Free (N : Number) return Natural is
     (if N in Software then Soft_Serial.Free (Soft_Port (N)) else Receivers.Free (N));

   function Transmit_Empty (N : Number) return Boolean is
     (if N in Software then Soft_Serial.Transmit_Empty (Soft_Port (N)) else Receivers.Empty (N));

   procedure Take (N : Number; Into : out Byte_Array; Count : out Natural) is
      Untimed : Time_Array (1 .. 0);
   begin
      if N in Software then
         Soft_Serial.Take (Soft_Port (N), Into, Count);
      elsif Waiting (N) = 0 then
         Count := 0;
      else
         Receivers.Take (N, Into, Untimed, Count);
      end if;
   end Take;

   --  A software serial port's bytes take the time of the take.
   procedure Take (N : Number; Into : out Byte_Array; Times : out Time_Array; Count : out Natural) is
   begin
      if N in Software then
         Soft_Serial.Take (Soft_Port (N), Into, Count);
         Times := (others => Time.Micros);
      elsif Waiting (N) = 0 then
         Count := 0;
      else
         Receivers.Take (N, Into, Times, Count);
      end if;
   end Take;

   procedure Keep_Times (N : Hardware) is
   begin
      Timed_Slot := Slot_Of (N);
   end Keep_Times;

   function Set_Within (Last : Number) return Number_List is
      Set   : Number_List (1 .. Number'Pos (Last) + 1);
      Count : Natural := 0;
   begin
      for N in Number'First .. Last loop
         if Present (N) then
            Count := Count + 1;
            Set (Count) := N;
         end if;
      end loop;
      return Set (1 .. Count);
   end Set_Within;

   function Present_Set return Number_List is (Set_Within (Number'Last));

   function UART_Set return Number_List is (Set_Within (Hardware'Last));
end Adaflight.STM32.USART;
