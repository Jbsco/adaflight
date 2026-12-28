with Adaflight.CLI_Resources;
with Interfaces;
with System;
with System.Machine_Code;
with System.Storage_Elements;
with Adaflight.Board;
with Adaflight.DShot;
with Adaflight.DShot_Debug;
with Adaflight.DShot_Streams;
with Adaflight.STM32.Clocks;
with Adaflight.STM32.Debug_Values;
with Adaflight.STM32.DMA;
with Adaflight.Pins; use Adaflight.Pins;
with Adaflight.PWM_Output;
with Adaflight.STM32.GPIO;
with Adaflight.STM32.Time;
with Adaflight.STM32.Timers; use Adaflight.STM32.Timers;
with Adaflight.STM32.Platform;
with Adaflight.STM32.Memory;
package body Adaflight.STM32.Motors is
   use Interfaces;
   package GPIO renames Adaflight.STM32.GPIO;

   RCC_APB1ENR : Unsigned_32
     with Volatile, Import, Address => System'To_Address (Adaflight.STM32.Memory.RCC_APB1_Enable);
   RCC_APB2ENR : Unsigned_32
     with Volatile, Import, Address => System'To_Address (Adaflight.STM32.Memory.RCC_APB2_Enable);

   --  The DShot timings: the bit's twenty counts, and the counts a zero
   --  and a one stay high.
   Bit_Length : constant := 20;
   Bit_0      : constant := 7;
   Bit_1      : constant := 14;
   Buffer_Size : constant := 18;
   --  Each nibble of a frame as its four bit times, highest bit first, and a
   --  frame's bits as four nibbles.
   type Nibble_Times is array (0 .. 3) of Unsigned_32;
   type Frame_Nibbles is array (0 .. 3) of Nibble_Times;
   Nibble_Bits : constant array (Unsigned_16 range 0 .. 15) of Nibble_Times :=
     (0  => (Bit_0, Bit_0, Bit_0, Bit_0),
      1  => (Bit_0, Bit_0, Bit_0, Bit_1),
      2  => (Bit_0, Bit_0, Bit_1, Bit_0),
      3  => (Bit_0, Bit_0, Bit_1, Bit_1),
      4  => (Bit_0, Bit_1, Bit_0, Bit_0),
      5  => (Bit_0, Bit_1, Bit_0, Bit_1),
      6  => (Bit_0, Bit_1, Bit_1, Bit_0),
      7  => (Bit_0, Bit_1, Bit_1, Bit_1),
      8  => (Bit_1, Bit_0, Bit_0, Bit_0),
      9  => (Bit_1, Bit_0, Bit_0, Bit_1),
      10 => (Bit_1, Bit_0, Bit_1, Bit_0),
      11 => (Bit_1, Bit_0, Bit_1, Bit_1),
      12 => (Bit_1, Bit_1, Bit_0, Bit_0),
      13 => (Bit_1, Bit_1, Bit_0, Bit_1),
      14 => (Bit_1, Bit_1, Bit_1, Bit_0),
      15 => (Bit_1, Bit_1, Bit_1, Bit_1));
   Input_Length : constant := Adaflight.DShot.Input_Length;

   --  A motor's buffer: a frame's slots, then with bidirectional DShot the
   --  edge times of the reply its channel captures.
   subtype Motor_Slot is Natural range 0 .. 7;
   type Frame_Buffer is array (0 .. Input_Length - 1) of Unsigned_32;
   pragma Volatile_Components (Frame_Buffer);
   Buffers : array (Motor_Slot) of aliased Frame_Buffer := (others => (others => 0))
     with Linker_Section => Adaflight.STM32.Platform.DMA_Section;

   --  A timer with burst output, in the order that motors take them: TIM1 to
   --  TIM5 and TIM8 have both channels and an update stream.
   type Burst_Slot is range 0 .. 5;

   type Output is record
      Configured : Boolean := False;
      Where      : Pin := (Port => Port_A, Number => 0);
      Timer      : Timer_Name := TIM1;
      Channel    : Channel_Number := 1;
      Source     : Unsigned_32 := 0;
      Stream     : DMA_Stream;
      Handle     : DMA.Handle;
      N          : Boolean := False;
      Low        : Boolean := False;
      AF         : GPIO.Alternate_Function := 1;
      Lead       : Motor_Slot := 0;
      Burst      : Burst_Slot := 0;
   end record;
   Outputs : array (Motor_Slot) of Output;
   Driven  : Natural range 0 .. 8 := 0;
   --  The motors whose stream waits for the next transfers: each motor with a
   --  loaded frame, or its timer's first motor with burst output.
   Loaded  : array (Motor_Slot) of Boolean := (others => False);
   --  Burst output: each timer has one stream, which writes all four compare
   --  registers at each update.
   Bursts  : Boolean := False;

   --  Bidirectional DShot: the frames' signal and checksum inverted, and each
   --  channel in input capture from the end of its frame until the read of
   --  its reply, which needs the deadtime from the first change.
   Bidir       : Boolean := False;
   Deadtime_Us : Integer_32 := 0;

   --  A channel in input capture at both edges, its filter at two samples
   --  without a prescaler, the timer counting to its top.
   procedure Input_Capture (E : Output) is
      Regs : Timer_Registers with Import, Address => Timer_Base (E.Timer);
      Byte : constant Natural := (if E.Channel mod 2 = 1 then 0 else 8);
      Base : constant Natural := 4 * (E.Channel - 1);
      Mode : Unsigned_32;
   begin
      Regs.CR1 := Regs.CR1 or ARPE;
      Regs.ARR := 16#FFFF_FFFF#;
      Regs.CCER := Regs.CCER and not Shift_Left (1, Base);
      Mode := (if E.Channel <= 2 then Regs.CCMR1 else Regs.CCMR2);
      Mode := (Mode and not Shift_Left (16#F3#, Byte)) or Shift_Left (16#21#, Byte);
      Mode := Mode and not Shift_Left (16#0C#, Byte);
      if E.Channel <= 2 then
         Regs.CCMR1 := Mode and 16#FFFF#;
      else
         Regs.CCMR2 := Mode and 16#FFFF#;
      end if;
      Regs.CCER := (Regs.CCER and not Shift_Left (2#1010#, Base)) or Shift_Left (2#1011#, Base);
   end Input_Capture;

   --  The bit-banged driver: on when the configuration chose it, with its
   --  setup and status. Each running group has its port, its pacer timer with
   --  that channel's DMA request, its stream with two transfers, its pins'
   --  mode bits and outputs, and a set or reset word that keeps its pins at
   --  idle. Streams write the groups' frames into the ports and store their
   --  samples.
   package BB renames Adaflight.DShot_Bitbang;
   BB_On     : Boolean := False;
   BB_Status : BB.Status_Kind := BB.OK;
   BB_Setup  : BB.Setup;
   --  What a pin's setup needs again when the 4-way interface hands it back:
   --  the configured inversion, and a bit-banged output's idle level.
   Pin_Inverted : Boolean := False;
   BB_Idle_Low  : array (Motor_Slot) of Boolean := (others => False);

   type Group_Hardware is record
      Running     : Boolean := False;
      Port        : System.Address := System.Null_Address;
      Timer       : System.Address := System.Null_Address;
      Request     : Unsigned_32 := 0;
      Stream      : DMA.Handle;
      Frame       : DMA.Transfer;
      Samples     : DMA.Transfer;
      Mode_Mask   : Unsigned_32 := 0;
      Mode_Output : Unsigned_32 := 0;
      Idle        : Unsigned_32 := 0;
   end record;
   Groups : array (BB.Port_Index) of Group_Hardware;

   --  A timer's registers and its motors' or groups' DMA requests.
   type Timer_Use is record
      Registers : System.Address := System.Null_Address;
      Requests  : Unsigned_32 := 0;
   end record;
   Pacers : array (BB.Port_Index) of Timer_Use;

   BB_Frames : array (BB.Port_Index) of aliased BB.Port_Buffer := (others => (others => 0))
     with Linker_Section => Adaflight.STM32.Platform.DMA_Section;
   --  Two sets of samples: the streams fill one while the last replies are
   --  read from the other. Burst frames, below, use the same memory.
   type Sample_Set is mod 2;
   BB_Samples : array (Sample_Set) of BB.Port_Samples := (others => (others => (others => 0)))
     with Alignment => 4, Linker_Section => Adaflight.STM32.Platform.DMA_Section;

   --  Each burst timer's frames: a word per channel for each bit. Bit-banged
   --  output never runs with bursts, so they share its sample buffer.
   type Burst_Bit is array (Channel_Number) of Unsigned_32;
   type Burst_Frame is array (0 .. Buffer_Size - 1) of Burst_Bit;
   Burst_Length : constant := 4 * Buffer_Size;
   Burst_Frames : array (Burst_Slot) of Burst_Frame with Import, Address => BB_Samples'Address;
   pragma Compile_Time_Error (Burst_Frames'Size > BB_Samples'Size, "burst frames need more room than samples have");

   function Address_Of (A : System.Address) return Unsigned_32 is
     (Unsigned_32 (System.Storage_Elements.To_Integer (A)));

   --  What the motors' interrupt shares with tasks: each motor whose channel
   --  captures its reply, the time of the first change to input and cycle
   --  counts around the last one. The bit-banged driver adds the sample set
   --  that streams fill, each group to reload after a transfer error, and
   --  each group in input.
   Inputs       : array (Motor_Slot) of Boolean := (others => False) with Atomic_Components;
   Switch_Stamp : Unsigned_32 := 0 with Atomic;
   Change_Began : Unsigned_32 := 0 with Atomic;
   Change_Ended : Unsigned_32 := 0 with Atomic;
   BB_Fill      : Sample_Set := 0 with Atomic;
   BB_Reload    : array (BB.Port_Index) of Boolean := (others => False) with Atomic_Components;
   BB_Input     : array (BB.Port_Index) of Boolean := (others => False) with Atomic_Components;

   --  Whether a group still samples its replies. No interrupt changes that.
   function BB_Pending (G : BB.Port_Index) return Boolean is
     (BB_Input (G) and then not DMA.Transfer_Complete (Groups (G).Stream));

   --  The set of the last replies: the other set while a group sends a
   --  frame or samples replies that no wait gave up. A group that ends its
   --  frame during this call counts as sending.
   function BB_Filled (Ports : BB.Port_Inputs) return Sample_Set is
     (if (for all G in 0 .. BB_Setup.Used_Ports - 1 =>
            not Groups (G).Running
            or else (BB_Input (G) and then (Ports (G).Aborted or else not BB_Pending (G))))
      then BB_Fill else BB_Fill + 1);

   --  A group's pins inputs and its stream from the port's input register
   --  into its samples, the pacer restarted at the input period.
   procedure BB_To_Input (G : BB.Port_Index) is
      H    : Group_Hardware renames Groups (G);
      Regs : Timer_Registers with Import, Address => H.Timer;
      Port : GPIO.Port_Registers with Import, Address => H.Port;
   begin
      Port.MODER := Port.MODER and not H.Mode_Mask;
      DMA.Load (H.Stream, H.Samples, Address_Of (BB_Samples (BB_Fill) (G)'Address));
      Regs.CNT := 0;
      Regs.ARR := BB_Setup.Input_Period;
      DMA.Start (H.Stream, H.Samples);
      BB_Input (G) := True;
   end BB_To_Input;

   --  A group's frame sent: its stream and request off and its flags
   --  cleared; a transfer error leaves the stream for the next update to
   --  reload. With bidirectional DShot the group turns to input with its
   --  request on.
   procedure BB_End_Frame (G : BB.Port_Index) is
      H        : Group_Hardware renames Groups (G);
      Regs     : Timer_Registers with Import, Address => H.Timer;
      Requests : constant Unsigned_32 := Regs.DIER;
      Failed   : Boolean;
   begin
      DMA.Halt (H.Stream);
      Regs.DIER := Requests and not H.Request;
      DMA.Take_Flags (H.Stream, Failed);
      if Failed then
         BB_Reload (G) := True;
      elsif Bidir then
         BB_To_Input (G);
         Regs.DIER := Requests or H.Request;
      end if;
   end BB_End_Frame;

   --  A motor's frame sent: its stream and its timer's request stop, and the
   --  stream's flags clear. With bidirectional DShot its channel then goes to
   --  input capture, with the time kept for the first motor, and the stream
   --  stores the reply's edges from the compare register.
   procedure End_Frame (M : Motor_Slot) is
      O    : Output renames Outputs (M);
      Regs : Timer_Registers with Import, Address => Timer_Base (O.Timer);
   begin
      if Bidir then
         Change_Began := Adaflight.STM32.Time.Cycle_Count;
      end if;
      DMA.Halt (O.Stream);
      Regs.DIER := Regs.DIER and not O.Source;
      DMA.Wait_Stopped (O.Stream, 1_000);
      DMA.Clear_Flags (O.Stream);
      if Bidir then
         DMA.Set_Toward (O.Stream, DMA.From_Peripheral, Complete_IRQ => False);
         Inputs (M) := True;
         if Switch_Stamp = 0 then
            Switch_Stamp := Adaflight.STM32.Time.Counter_Micros;
         end if;
         Input_Capture (O);
         DMA.Set_Count (O.Stream, Input_Length);
         DMA.Start (O.Stream);
         Regs.DIER := Regs.DIER or O.Source;
         Change_Ended := Adaflight.STM32.Time.Cycle_Count;
      end if;
   end End_Frame;

   --  Each DMA stream's vector points to this entry. It ends each frame sent
   --  by then, so a second motor's interrupt can find none left. This code
   --  runs without the run-time library's interrupt entry, so it calls none
   --  of that library's routines except the last chance handler. The end of
   --  a group's samples raises no interrupt: the next update ends them.
   procedure Frame_Sent with Export, Convention => Asm, External_Name => "adaflight_motor_trap";
   procedure Frame_Sent is
   begin
      if BB_On then
         for G in 0 .. BB_Setup.Used_Ports - 1 loop
            if Groups (G).Running and then not BB_Input (G) and then DMA.Transfer_Complete (Groups (G).Stream) then
               BB_End_Frame (G);
            end if;
         end loop;
      else
         for M in 0 .. Driven - 1 loop
            if not Inputs (M) and then DMA.Transfer_Complete (Outputs (M).Handle) then
               End_Frame (M);
            end if;
         end loop;
      end if;
   end Frame_Sent;

   --  Tasks take this lock to change what the interrupt uses with bit-banged
   --  DShot. It runs at the motor streams' priority, which masks them.
   protected Capture with Interrupt_Priority => System.Interrupt_Priority'First is
      procedure Change_Times (Began, Ended : out Unsigned_32);
      --  A group's stream from its frames into the port's set and reset
      --  register, the pins outputs at idle and the pacer at the output
      --  period; Done is False when the stream does not stop.
      procedure BB_To_Output (G : BB.Port_Index; Done : out Boolean);
      --  The update's transfers: the next samples to the other set, each
      --  running group reloaded after a transfer error, back to output from
      --  input, and its stream on, then each pacer timer's requests on.
      procedure BB_Start;
   end Capture;

   protected body Capture is
      procedure Change_Times (Began, Ended : out Unsigned_32) is
      begin
         Began := Change_Began;
         Ended := Change_Ended;
      end Change_Times;

      procedure BB_To_Output (G : BB.Port_Index; Done : out Boolean) is
         H      : Group_Hardware renames Groups (G);
         Regs   : Timer_Registers with Import, Address => H.Timer;
         Port   : GPIO.Port_Registers with Import, Address => H.Port;
         Ignore : Boolean;
      begin
         Regs.DIER := Regs.DIER and not H.Request;
         DMA.Stop (H.Stream, 100, Done);
         if not Done then
            return;
         end if;
         DMA.Take_Flags (H.Stream, Ignore);
         Port.BSRR := H.Idle;
         Port.MODER := (Port.MODER and not H.Mode_Mask) or H.Mode_Output;
         DMA.Load (H.Stream, H.Frame, Address_Of (BB_Frames (G)'Address));
         Regs.ARR := BB_Setup.Output_Period;
         BB_Input (G) := False;
      end BB_To_Output;

      procedure BB_Start is
         Done : Boolean;
      begin
         BB_Fill := BB_Fill + 1;
         for G in 0 .. BB_Setup.Used_Ports - 1 loop
            if Groups (G).Running then
               Done := True;
               if BB_Reload (G) then
                  BB_To_Output (G, Done);
                  if Done then
                     BB_Reload (G) := False;
                  end if;
               end if;
               if Done and then Bidir and then BB_Input (G) then
                  BB_To_Output (G, Done);
               end if;
               if Done then
                  DMA.Start (Groups (G).Stream, Groups (G).Frame);
               end if;
            end if;
         end loop;
         for P in 0 .. BB_Setup.Used_Pacers - 1 loop
            declare
               Regs : Timer_Registers with Import, Address => Pacers (P).Registers;
            begin
               Regs.DIER := Regs.DIER or Pacers (P).Requests;
            end;
         end loop;
      end BB_Start;
   end Capture;

   Used    : array (Timer_Name) of Boolean := (others => False);
   Used_Timers : array (1 .. Timer_Name'Pos (Timer_Name'Last) + 1) of Timer_Use;
   Used_Count  : Natural range 0 .. Used_Timers'Last := 0;
   Is_On   : Boolean := False;
   Kind    : Adaflight.MSP_Motor_In.Device_Kind := Adaflight.MSP_Motor_In.No_Device;

   --  The analog protocols' outputs: the configured protocol, whether the
   --  outputs update without forced overflows, each motor's timing and
   --  compare register, and whether it forces its timer's overflow.
   Configured_Protocol : Unsigned_8 := 0;
   Continuous          : Boolean := True;
   Timings             : array (Motor_Slot) of Adaflight.PWM_Output.Motor_Timing;
   CCR_Of              : array (Motor_Slot) of Unsigned_32 := (others => 0);
   Forced              : array (Motor_Slot) of Boolean := (others => False);

   --  The analog protocols' outputs as the reference sets them up: each motor
   --  of the mix in output order on the channel its pin holds, the pin on the
   --  timer's alternate function, the timer and channel at the protocol's
   --  timing with the idle pulse and the configured inversion, and the first
   --  motor of each timer forcing its overflow; a motor without a channel
   --  leaves no motor driven.
   procedure Init_Analog (C : Adaflight.Config_Groups.Configuration; Count : Natural; Three_D : Boolean) is
      Dev  : Adaflight.Config_Groups.Motor_Dev_Config_Record renames C.Motor_Config.Dev;
      Idle : constant Unsigned_16 := (if Three_D then C.Flight3_D_Config.Neutral3d else C.Motor_Config.Mincommand);
   begin
      for M in 0 .. Natural'Min (Count, 8) - 1 loop
         declare
            Order : constant Natural := Natural (Dev.Motor_Output_Reordering (M)) mod 8;
            E     : Timer_Entry;
            Index : Natural;
            Found : Boolean;
         begin
            Allocate (Dev.Io_Tags (Order), Adaflight.CLI_Resources.Motor, E, Index, Found, Ordinal => Order + 1);
            if not Found then
               Driven := 0;
               Outputs := (others => (others => <>));
               CCR_Of := (others => 0);
               return;
            end if;
            GPIO.Enable_Port (E.Where.Port);
            GPIO.Set_Alternate (E.Where, E.AF, GPIO.No_Pull, Rate => GPIO.Low);
            Timings (M) := Adaflight.PWM_Output.Motor_Timing_Of
              (Dev.Motor_Protocol, Dev.Motor_Pwm_Rate, Dev.Use_Continuous_Update /= 0, Timer_Clock_Hz (E.Timer), Idle);
            Continuous := Timings (M).Continuous;
            Configure_PWM (E, Timings (M).Hz, Adaflight.PWM_Output.Period_Of (Timings (M)), Timings (M).Idle,
                           Inverted => Dev.Motor_Inversion /= 0);
            CCR_Of (M) := CCR_Value (E.Timer, E.Channel);
            Forced (M) := (for all K in 0 .. M - 1 => Outputs (K).Timer /= E.Timer);
            Outputs (M) :=
              (Configured => True, Where => E.Where, Timer => E.Timer, Channel => E.Channel, AF => E.AF, others => <>);
            Driven := M + 1;
         end;
      end loop;
      Kind := (if Driven > 0 then Adaflight.MSP_Motor_In.PWM else Adaflight.MSP_Motor_In.No_Device);
   end Init_Analog;

   --  Each analog output's compare register cleared, which stops its pulses.
   procedure Clear_Pulses is
   begin
      for M in 0 .. Driven - 1 loop
         if CCR_Of (M) /= 0 then
            declare
               CCR : Unsigned_32 with Volatile, Import, Address => System'To_Address (CCR_Of (M));
            begin
               CCR := 0;
            end;
         end if;
      end loop;
   end Clear_Pulses;

   --  A channel in PWM mode 1 at zero with its output on, low when the
   --  output is inverted, its preload off during the setup and on after.
   --  The channel goes off first, since its direction changes only then, and
   --  on again once its compare value no longer has a captured time.
   procedure Output_Compare (O : Output) is
      Regs : Timer_Registers with Import, Address => Timer_Base (O.Timer);
      Byte : constant Natural := (if O.Channel mod 2 = 1 then 0 else 8);
      Base : constant Natural := 4 * (O.Channel - 1);
      Mode : Unsigned_32;
   begin
      Regs.CCER := Regs.CCER and not Shift_Left (16#F#, Base);
      Mode := (if O.Channel <= 2 then Regs.CCMR1 else Regs.CCMR2);
      Mode := Mode and not Shift_Left (16#08#, Byte);
      Mode := (Mode and not Shift_Left (16#73#, Byte)) or Shift_Left (16#60#, Byte);
      if O.Channel <= 2 then
         Regs.CCMR1 := Mode;
      else
         Regs.CCMR2 := Mode;
      end if;
      declare
         CCR : Unsigned_32 with Volatile, Import, Address => System'To_Address (CCR_Value (O.Timer, O.Channel));
      begin
         CCR := 0;
      end;
      if O.N then
         Regs.CCER := Regs.CCER or Shift_Left (Unsigned_32'(2#0100#), Base)
           or (if O.Low then Shift_Left (Unsigned_32'(2#1000#), Base) else Unsigned_32'(0));
      else
         Regs.CCER := Regs.CCER or Shift_Left (Unsigned_32'(2#0001#), Base)
           or (if O.Low then Shift_Left (Unsigned_32'(2#0010#), Base) else Unsigned_32'(0));
      end if;
      if Advanced (O.Timer) then
         Regs.CR2 := (Regs.CR2 and not Shift_Left (2#11#, 8 + 2 * (O.Channel - 1)))
           or (if O.N then Unsigned_32'(0) else Shift_Left (Unsigned_32'(1), 8 + 2 * (O.Channel - 1)));
      end if;
      Mode := (if O.Channel <= 2 then Regs.CCMR1 else Regs.CCMR2) or Shift_Left (16#08#, Byte);
      if O.Channel <= 2 then
         Regs.CCMR1 := Mode;
      else
         Regs.CCMR2 := Mode;
      end if;
   end Output_Compare;

   --  A motor's stream reset, then from its buffer to its channel's compare
   --  register, with its transfer complete interrupt for bidirectional DShot.
   --  A burst timer's stream goes from that timer's frames to its burst
   --  register instead.
   procedure Stream_Output (Slot : Motor_Slot) is
      O      : Output renames Outputs (Slot);
   begin
      DMA.Stop (O.Stream, 1_000);
      DMA.Reset (O.Stream);
      DMA.Clear_Flags (O.Stream);
      DMA.Configure
        (O.Stream, (Toward => DMA.To_Peripheral, Peripheral_Size => DMA.Bits_32, Memory_Size => DMA.Bits_32,
                    Complete_IRQ => Bidir, FIFO => True, FIFO_Full => Bursts, others => <>),
         0, (if Bursts then DMAR_Value (O.Timer) else CCR_Value (O.Timer, O.Channel)),
         Address_Of (if Bursts then Burst_Frames (O.Burst)'Address else Buffers (Slot)'Address));
   end Stream_Output;

   --  One motor's output as the reference configures it: the pin on the
   --  timer's alternate function, the timer at the protocol's bit clock when
   --  it is the timer just added, the channel in PWM mode 1 with its
   --  preload, the stream from memory to the compare register, and the
   --  outputs on. Lead is the motor that sets up and restarts this stream.
   procedure Configure
     (Slot : Motor_Slot; E : Timer_Entry; S : DMA_Stream; Hz : Unsigned_32; Inverted : Boolean;
      New_Timer : Boolean; Lead : Motor_Slot; Burst : Burst_Slot)
   is
      Regs   : Timer_Registers with Import, Address => Timer_Base (E.Timer);
   begin
      GPIO.Enable_Port (E.Where.Port);
      GPIO.Set_Alternate (E.Where, E.AF, (if Inverted then GPIO.Down else GPIO.Up), Rate => GPIO.High);
      if New_Timer then
         if On_APB2 (E.Timer) then
            RCC_APB2ENR := RCC_APB2ENR or Shift_Left (1, Enable_Bit (E.Timer));
         else
            RCC_APB1ENR := RCC_APB1ENR or Shift_Left (1, Enable_Bit (E.Timer));
         end if;
         Regs.CR1 := Regs.CR1 and not CEN;
         Regs.CR1 := Regs.CR1 and not (2#111_0000# or 2 ** 8 or 2 ** 9);
         Regs.ARR := Bit_Length - 1;
         Regs.PSC := Unsigned_32 (Float'Unbiased_Rounding (Float (Timer_Clock_Hz (E.Timer)) / Float (Hz) + 0.01)) - 1;
         if Advanced (E.Timer) then
            Regs.RCR := 0;
         end if;
         Regs.EGR := UG;
      end if;
      Outputs (Slot) :=
        (Configured => True, Where => E.Where, Timer => E.Timer, Channel => E.Channel,
         Source => (if Bursts then UDE else Shift_Left (1, 8 + E.Channel)), Stream => S, Handle => DMA.Handle_Of (S),
         N => E.N, Low => Inverted /= Bidir, AF => E.AF, Lead => Lead, Burst => Burst);
      Output_Compare (Outputs (Slot));
      if Lead = Slot then
         DMA.Stop (S, 100_000);
         DMA.Enable (S);
         Stream_Output (Slot);
         DMA.Enable_Interrupt (S);
      end if;
      Regs.CR1 := Regs.CR1 or CEN;
      if New_Timer then
         Regs.CR1 := Regs.CR1 or ARPE;
         if Advanced (E.Timer) then
            Regs.BDTR := Regs.BDTR or MOE;
         end if;
         Regs.CR1 := Regs.CR1 or CEN;
      end if;
      if Bidir then
         declare
            CCR : Unsigned_32 with Volatile, Import, Address => System'To_Address (CCR_Value (E.Timer, E.Channel));
         begin
            CCR := 16#FFFF#;
         end;
      end if;
   end Configure;

   --  The bit clock of a DShot protocol number, zero for the others.
   function Protocol_Hz (Protocol : Unsigned_8) return Unsigned_32 is
     (case Protocol is
         when 5 => 3_000_000,
         when 6 => 6_000_000,
         when 7 => 12_000_000,
         when others => 0);

   function Uses_Pins (C : Adaflight.Config_Groups.Configuration) return Boolean is
     (C.Motor_Config.Dev.Motor_Protocol in Adaflight.PWM_Output.Protocol
      or else Protocol_Hz (C.Motor_Config.Dev.Motor_Protocol) /= 0);

   function Bitbang_Active (C : Adaflight.Config_Groups.Configuration) return Boolean is
     (BB.Active (C.Motor_Config.Dev.Use_Dshot_Bitbang, C.Motor_Config.Dev.Use_Dshot_Telemetry /= 0,
                 C.Motor_Config.Dev.Motor_Protocol, Adaflight.STM32.Platform.Bitbang_Needs_Telemetry));

   function Bitbang_On return Boolean is (BB_On);

   function Bitbang_Setup return BB.Setup is (BB_Setup);

   function Bitbang_OK return Boolean is (BB."=" (BB_Status, BB.OK));

   --  The setup over the configuration's pins and settings, the timer map's
   --  owners and the streams owned before it, with no pin held before the
   --  motors. A tag without a port counts as no pin.
   procedure Configure_Bitbang
     (C : Adaflight.Config_Groups.Configuration; Total : Natural; Busy : BB.Stream_Flags; S : out BB.Setup)
   is
      Tags  : BB.Tag_List;
      Order : BB.Order_List;
   begin
      for M in Tags'Range loop
         Tags (M) := C.Motor_Config.Dev.Io_Tags (M);
         if Tags (M) / 16 not in 1 .. Port_Name'Pos (Port_Name'Last) + 1 then
            Tags (M) := 0;
         end if;
         Order (M) := Natural (C.Motor_Config.Dev.Motor_Output_Reordering (M)) mod 8;
      end loop;
      BB.Configure
        (S, Adaflight.STM32.Timers.Allocation, Busy, (others => False), Total, Tags, Order,
         C.Motor_Config.Dev.Use_Dshot_Bitbanged_Timer, Bidir, C.Motor_Config.Dev.Motor_Inversion /= 0,
         C.Motor_Config.Dev.Motor_Protocol, Adaflight.STM32.Platform.APB2_Timer_Hz,
         Adaflight.STM32.Clocks.Has_TIM8, Adaflight.STM32.Platform.Bitbang_Needs_Channel);
   end Configure_Bitbang;

   --  A bit-banged motor's pin: a push-pull output pulled toward its idle
   --  level and set to its output's idle level.
   procedure Set_Bitbang_Pin (P : Pin; Inverted : Boolean; Low : Boolean) is
      Port  : GPIO.Port_Registers with Import, Address => GPIO.Port_Base (P.Port);
      Shift : constant Natural := 2 * Natural (P.Number);
   begin
      GPIO.Set_Output (P);
      Port.OSPEEDR := (Port.OSPEEDR and not Shift_Left (3, Shift))
        or Shift_Left (Adaflight.STM32.Platform.Bitbang_Pin_Speed, Shift);
      Port.PUPDR := (Port.PUPDR and not Shift_Left (3, Shift)) or Shift_Left ((if Inverted then 2 else 1), Shift);
      if Low then
         GPIO.Set_Low (P);
      else
         GPIO.Set_High (P);
      end if;
   end Set_Bitbang_Pin;

   --  The bit-banged start: the motors' pins through the output order as
   --  the setup checks them; a pin conflict leaves no motor driven, else
   --  each pin is a push-pull output pulled toward its idle level and set
   --  to its output's idle level.
   procedure Init_Bitbang (C : Adaflight.Config_Groups.Configuration; Total : Natural) is
      S        : BB.Setup;
      Inverted : constant Boolean := C.Motor_Config.Dev.Motor_Inversion /= 0;
   begin
      BB_On := True;
      Configure_Bitbang (C, Total, (others => False), S);
      BB_Status := S.Status;
      if not S.Init_OK then
         return;
      end if;
      for M in 0 .. Total - 1 loop
         declare
            Tag   : constant Unsigned_8 := S.Motors (M).Tag;
            P     : constant Pin := (Port => Port_Name'Val (Natural (Tag / 16) - 1), Number => Pin_Number (Tag mod 16));
         begin
            Outputs (M).Configured := True;
            Outputs (M).Where := P;
            BB_Idle_Low (M) := (S.Motors (M).Output and 1) /= 0;
            GPIO.Enable_Port (P.Port);
            Set_Bitbang_Pin (P, Inverted, Low => BB_Idle_Low (M));
         end;
      end loop;
      Driven := Total;
      Kind := Adaflight.MSP_Motor_In.DShot;
   end Init_Bitbang;

   --  A group's pacer and stream as the reference starts them: the timer
   --  counting up at the timer clock over the output period with its period
   --  preloaded, the channel in PWM mode 1 at ten counts with a low polarity
   --  and its output idling set, the timer on, and the stream's controller on.
   procedure Start_Group (G : BB.Port_Index) is
      P     : BB.Group_Pacer renames BB_Setup.Ports (G).Pacer;
      Timer : constant Timer_Name := (if P.Timer = 1 then TIM1 else TIM8);
      Regs  : Timer_Registers with Import, Address => Timer_Base (Timer);
      Byte  : constant Natural := (if P.Channel mod 2 = 1 then 0 else 8);
      Base  : constant Natural := 4 * (P.Channel - 1);
      Idle  : constant Natural := 8 + 2 * (P.Channel - 1);
      Mode  : Unsigned_32;
      S     : constant DMA_Stream :=
        (Controller => (P.Stream - 1) / 8 + 1, Stream => (P.Stream - 1) mod 8, Channel => P.Request);
      Port  : constant System.Address := GPIO.Port_Base (Port_Name'Val (Natural (BB_Setup.Ports (G).Port) - 1));
   begin
      Groups (G) :=
        (Running => True, Port => Port, Timer => Timer_Base (Timer), Request => Shift_Left (16#0200#, P.Channel - 1),
         Stream  => DMA.Handle_Of (S),
         Frame   => DMA.Transfer_Of
           (S, (Toward => DMA.To_Peripheral, Peripheral_Size => DMA.Bits_32, Memory_Size => DMA.Bits_32,
                Complete_IRQ => True, FIFO => True, others => <>),
            BB.Buffer_Length, Address_Of (Port) + 16#18#),
         Samples => DMA.Transfer_Of
           (S, (Toward => DMA.From_Peripheral, Peripheral_Size => DMA.Bits_16, Memory_Size => DMA.Bits_32,
                Priority => DMA.Very_High, Complete_IRQ => False, FIFO => True, others => <>),
            Adaflight.DShot.Max_Samples, Address_Of (Port) + 16#10#),
         others  => <>);
      Enable_Clock (Timer);
      Set_Time_Base (Timer, Reload => BB_Setup.Output_Period, Prescale => 0);
      Regs.CR1 := Regs.CR1 or ARPE;
      Regs.CR1 := Regs.CR1 and not CEN;
      Regs.CCER := Regs.CCER and not Shift_Left (1, Base);
      Mode := (if P.Channel <= 2 then Regs.CCMR1 else Regs.CCMR2);
      Mode := (Mode and not Shift_Left (16#73#, Byte)) or Shift_Left (16#60#, Byte);
      Regs.CR2 := (Regs.CR2 and not Shift_Left (2#11#, Idle)) or Shift_Left (1, Idle);
      if P.Channel <= 2 then
         Regs.CCMR1 := Mode and 16#FFFF#;
      else
         Regs.CCMR2 := Mode and 16#FFFF#;
      end if;
      declare
         CCR : Unsigned_32 with Volatile, Import, Address => System'To_Address (CCR_Value (Timer, P.Channel));
      begin
         CCR := 10;
      end;
      Regs.CCER := (Regs.CCER and not Shift_Left (2#1111#, Base)) or Shift_Left (2#0011#, Base);
      Regs.CR1 := Regs.CR1 or CEN;
      DMA.Enable (S);
      DMA.Enable_Interrupt (S);
   end Start_Group;

   --  The motors the outputs drive and the timers they use, in timer order,
   --  as the last start left them.
   procedure Note_Outputs is
   begin
      for M in Enabled_Motors'Range loop
         Enabled_Motors (M) :=
           M < Driven and then Outputs (M).Configured and then (not BB_On or else BB_Setup.Motors (M).Enabled);
      end loop;
      Used_Count := 0;
      for T in Timer_Name loop
         if Used (T) then
            Used_Count := Used_Count + 1;
            Used_Timers (Used_Count) := (Registers => Timer_Base (T), Requests => 0);
            for M in 0 .. Driven - 1 loop
               if Outputs (M).Timer = T then
                  Used_Timers (Used_Count).Requests := Used_Timers (Used_Count).Requests or Outputs (M).Source;
               end if;
            end loop;
         end if;
      end loop;
   end Note_Outputs;

   procedure Post_Init (C : Adaflight.Config_Groups.Configuration; Busy : BB.Stream_Flags) is
      Done : Boolean;
   begin
      if not BB_On or else Driven = 0 then
         return;
      end if;
      Configure_Bitbang (C, Driven, Busy, BB_Setup);
      BB_Status := BB_Setup.Status;
      for G in 0 .. BB_Setup.Used_Ports - 1 loop
         if BB_Setup.Ports (G).Allocated
           and then BB_Setup.Streams (BB_Setup.Ports (G).Pacer.Stream) = BB_Setup.Ports (G).Port
         then
            Start_Group (G);
         end if;
      end loop;
      for P in 0 .. BB_Setup.Used_Pacers - 1 loop
         Pacers (P) := (Registers => Timer_Base (if BB_Setup.Timers (P).Timer = 1 then TIM1 else TIM8),
                        Requests  => Unsigned_32 (BB_Setup.Timers (P).Requests));
      end loop;
      for M in 0 .. Driven - 1 loop
         if BB_Setup.Motors (M).Configured then
            declare
               G   : constant BB.Port_Index := BB_Setup.Motors (M).Group;
               Bit : constant Natural := BB_Setup.Motors (M).Pin;
            begin
               Groups (G).Mode_Mask := Groups (G).Mode_Mask or Shift_Left (3, 2 * Bit);
               Groups (G).Mode_Output := Groups (G).Mode_Output or Shift_Left (1, 2 * Bit);
               Groups (G).Idle := Groups (G).Idle or (if Bidir then Shift_Left (1, Bit) else Shift_Left (1, Bit + 16));
               if Bidir then
                  GPIO.Set_High (Outputs (M).Where);
               else
                  GPIO.Set_Low (Outputs (M).Where);
               end if;
               BB.Init (BB_Frames (G), Shift_Left (1, Bit), Inverted => Bidir);
               Capture.BB_To_Output (G, Done);
            end;
         end if;
      end loop;
      Note_Outputs;
   end Post_Init;

   procedure Update_Init is
   begin
      if BB_On then
         for G in 0 .. BB_Setup.Used_Ports - 1 loop
            BB.Clear (BB_Frames (G));
         end loop;
      end if;
   end Update_Init;

   procedure Telemetry_Wait (Ports : in out BB.Port_Inputs) is
      function Pending return Boolean is (for some G in 0 .. BB_Setup.Used_Ports - 1 => BB_Pending (G));
      Start   : Unsigned_32;
      Elapsed : Unsigned_32;
   begin
      if not BB_On or else not Pending then
         return;
      end if;
      Start := Adaflight.STM32.Time.Micros;
      loop
         Elapsed := Adaflight.STM32.Time.Micros - Start;
         if Elapsed < 2 ** 31 and then Integer_32 (Elapsed) > BB_Setup.Timeout_Us then
            for G in 0 .. BB_Setup.Used_Ports - 1 loop
               if BB_Pending (G) then
                  Ports (G).Aborted := True;
               end if;
            end loop;
            Adaflight.DShot_Debug.Record_Timeout (Adaflight.STM32.Debug_Values.State);
            exit;
         end if;
         exit when not Pending;
      end loop;
   end Telemetry_Wait;

   procedure Read_Replies
     (T : in out Adaflight.DShot.Telemetry; Counts : in out Adaflight.DShot.Read_Counts;
      Q : in out Adaflight.DShot.Qualities; D : in out Adaflight.DShot.Edge_Decoder; Ports : in out BB.Port_Inputs;
      Commands : Adaflight.DShot.Command_List; Now_Us : Adaflight.DShot.Time_Us; Now_Ms : Adaflight.DShot.Time_Ms)
   is
      Pins       : BB.Motor_Pins;
      Configured : Adaflight.DShot.Motor_Total := 0;
      Filled     : Sample_Set;
   begin
      if not BB_On then
         return;
      end if;
      for M in 0 .. Driven - 1 loop
         exit when not BB_Setup.Motors (M).Configured;
         Pins (M) := (Port => BB_Setup.Motors (M).Group, Pin => BB_Setup.Motors (M).Pin);
         Configured := M + 1;
      end loop;
      Filled := BB_Filled (Ports);
      --  The compiler reads the samples from memory after this point.
      System.Machine_Code.Asm ("", Clobber => "memory", Volatile => True);
      BB.Read_Replies (T, Counts, Q, D, BB_Samples (Filled), Ports, BB_Setup.Used_Ports, Pins, Configured, Bidir,
                       Commands, Now_Us, Now_Ms);
   end Read_Replies;

   procedure Start_Outputs (C : Adaflight.Config_Groups.Configuration; Count : Natural; Three_D : Boolean) is
      Hz      : constant Unsigned_32 := Protocol_Hz (C.Motor_Config.Dev.Motor_Protocol);
      Total   : constant Natural := Natural'Min (Count, 8);
      Last    : Timer_Name := TIM1;
      Added   : Boolean := False;
      Entries : array (Motor_Slot) of Timer_Entry;
      Plan    : Adaflight.DShot_Streams.Output_List := (others => <>);
      Streams : Adaflight.DShot_Streams.Stream_List;
      Found   : Boolean;
      Leads   : array (Timer_Name) of Motor_Slot := (others => 0);
      Slots   : array (Timer_Name) of Burst_Slot := (others => 0);
      Next    : Natural := 0;
   begin
      Driven := 0;
      Kind := Adaflight.MSP_Motor_In.No_Device;
      Configured_Protocol := C.Motor_Config.Dev.Motor_Protocol;
      Pin_Inverted := C.Motor_Config.Dev.Motor_Inversion /= 0;
      Bidir := Telemetry_Configured (C);
      BB_On := False;
      BB_Status := BB.OK;
      Bursts := False;
      if Configured_Protocol in Adaflight.PWM_Output.Protocol then
         Init_Analog (C, Count, Three_D);
         return;
      end if;
      if Hz = 0 then
         return;
      end if;
      if Bitbang_Active (C) then
         Init_Bitbang (C, Total);
         return;
      end if;
      Deadtime_Us := 35 + Integer_32 (320_000_000 / Hz);
      Bursts := Adaflight.DShot_Streams.Burst_Active (C.Motor_Config.Dev.Use_Burst_Dshot, Telemetry => Bidir);
      Outputs := (others => (others => <>));
      for M in 0 .. Total - 1 loop
         declare
            Order : constant Natural := Natural (C.Motor_Config.Dev.Motor_Output_Reordering (M)) mod 8;
            Index : Natural;
         begin
            Allocate
              (C.Motor_Config.Dev.Io_Tags (Order), Adaflight.CLI_Resources.Motor, Entries (M), Index, Found,
               Ordinal => Order + 1);
            if not Found then
               return;
            end if;
            Plan (M) :=
              (Timer => Number_Of (Entries (M).Timer), Channel => Entries (M).Channel, Option => Option_Of (Index));
         end;
      end loop;
      Adaflight.DShot_Streams.Assign (Plan, Total, Bursts, Streams, Found);
      if not Found then
         return;
      end if;
      if Bursts then
         Burst_Frames := (others => (others => (others => 0)));
      end if;
      for M in 0 .. Total - 1 loop
         declare
            E : Timer_Entry renames Entries (M);
         begin
            Added := not Used (E.Timer);
            if Added then
               Used (E.Timer) := True;
               Last := E.Timer;
               Leads (E.Timer) := M;
               if Bursts then
                  Slots (E.Timer) := Burst_Slot (Next);
                  Next := Next + 1;
               end if;
            end if;
            Configure
              (M, E, (Streams (M).Controller, Streams (M).Stream, Streams (M).Channel), Hz,
               Inverted => C.Motor_Config.Dev.Motor_Inversion /= 0, New_Timer => E.Timer = Last,
               Lead => (if Bursts then Leads (E.Timer) else M), Burst => Slots (E.Timer));
            Driven := M + 1;
         end;
      end loop;
      Kind := (if Driven > 0 then Adaflight.MSP_Motor_In.DShot else Adaflight.MSP_Motor_In.No_Device);
   end Start_Outputs;

   procedure Init (C : Adaflight.Config_Groups.Configuration; Count : Natural; Three_D : Boolean) is
   begin
      Start_Outputs (C, Count, Three_D);
      Note_Outputs;
   end Init;

   procedure Enable is
   begin
      Is_On := Driven > 0;
   end Enable;

   procedure Disable is
   begin
      Clear_Pulses;
      Is_On := False;
   end Disable;

   procedure Shutdown is
   begin
      Clear_Pulses;
      Is_On := False;
      Adaflight.STM32.Time.Delay_Us
        (1_500 + (if Configured_Protocol in Adaflight.PWM_Output.Protocol_PWM .. Adaflight.PWM_Output.Protocol_MultiShot
                  then 500_000 else 0));
   end Shutdown;

   procedure Write_Pulse (Index : Natural; Value : Float) is
   begin
      if Index < Driven and then CCR_Of (Index) /= 0 then
         declare
            CCR : Unsigned_32 with Volatile, Import, Address => System'To_Address (CCR_Of (Index));
         begin
            CCR := Adaflight.PWM_Output.Motor_Pulse
              (Timings (Index), Float'Max (Adaflight.PWM_Output.Write_Value'First,
                                           Float'Min (Adaflight.PWM_Output.Write_Value'Last, Value)));
         end;
      end if;
   end Write_Pulse;

   procedure Complete_Pulses is
   begin
      if Continuous or else Adaflight.MSP_Motor_In."/=" (Kind, Adaflight.MSP_Motor_In.PWM) then
         return;
      end if;
      for M in 0 .. Driven - 1 loop
         declare
            Regs : Timer_Registers with Import, Address => Timer_Base (Outputs (M).Timer);
            CCR  : Unsigned_32 with Volatile, Import, Address => System'To_Address (CCR_Of (M));
         begin
            if Forced (M) then
               Regs.EGR := Regs.EGR or UG;
            end if;
            CCR := 0;
         end;
      end loop;
   end Complete_Pulses;

   function Enabled return Boolean is (Is_On);

   procedure Hold_Idle is
   begin
      for Index in 0 .. Driven - 1 loop
         if Outputs (Index).Configured then
            GPIO.Set_Output (Outputs (Index).Where);
            GPIO.Set_High (Outputs (Index).Where);
         end if;
      end loop;
   end Hold_Idle;

   function Has_Pin (Index : Natural) return Boolean is (Index < Driven and then Outputs (Index).Configured);

   function Pin_Of (Index : Natural) return Pin is (Outputs (Index).Where);

   --  The pin as its start left it: a bit-banged output at its idle level,
   --  or the timer's alternate function with the analog protocols' or
   --  DShot's pull and speed.
   procedure Reinstate_Pin (Index : Natural; OK : out Boolean) is
   begin
      OK := Has_Pin (Index);
      if not OK then
         return;
      end if;
      declare
         O : Output renames Outputs (Index);
      begin
         if BB_On then
            Set_Bitbang_Pin (O.Where, Pin_Inverted, Low => BB_Idle_Low (Index));
         elsif Adaflight.MSP_Motor_In."=" (Kind, Adaflight.MSP_Motor_In.PWM) then
            GPIO.Set_Alternate (O.Where, O.AF, GPIO.No_Pull, Rate => GPIO.Low);
         else
            GPIO.Set_Alternate
              (O.Where, O.AF, (if Pin_Inverted then GPIO.Down else GPIO.Up), Rate => GPIO.High);
         end if;
      end;
   end Reinstate_Pin;

   function Stream_Of (Index : Natural) return Natural is
     (if Index < Driven and then Outputs (Index).Configured and then CCR_Of (Index) = 0 and then not BB_On
      then (Outputs (Index).Stream.Controller - 1) * 8 + Outputs (Index).Stream.Stream + 1
      else 0);

   function Burst_Timer (Index : Natural) return Natural is
     (if Bursts and then Stream_Of (Index) > 0 then Number_Of (Outputs (Index).Timer) else 0);

   function Count return Natural is (Driven);

   function Device return Adaflight.MSP_Motor_In.Device_Kind is (Kind);

   --  Each motor's frame into its buffer, most significant bit first, then
   --  two zero slots, into its channel's words of its timer's buffer with
   --  burst output, or into its group's buffer with the bit-banged driver.
   procedure Load_Frames
     (Values : Frame_Values; Requests : Frame_Requests; First : Adaflight.DShot.Motor_Index;
      Count  : Adaflight.DShot.Motor_Total)
   is
      Last     : constant Integer := First + Count - 1;
      Inverted : constant Boolean := Bidir;

      function Packet (M : Motor_Slot) return Unsigned_16 is
        (Adaflight.DShot.Frame
           (Adaflight.DShot.Frame_Value (Unsigned_16'Min (Values (M), 2_047)),
            Request_Telemetry => Requests (M), Inverted_Checksum => Inverted))
        with Inline_Always;
   begin
      if BB_On then
         for M in First .. Last loop
            if Enabled_Motors (M) then
               BB.Set (BB_Frames (BB_Setup.Motors (M).Group), BB_Setup.Motors (M).Pin, Packet (M), Inverted);
            end if;
         end loop;
         return;
      end if;
      if Bursts then
         for M in First .. Last loop
            if Enabled_Motors (M) then
               declare
                  Bits : constant Unsigned_16 := Packet (M);
                  O    : Output renames Outputs (M);
                  --  The timer's frame from this channel's first word on: its
                  --  words are the first of each four.
                  View : Burst_Frame with Import, Address => Burst_Frames (O.Burst) (0) (O.Channel)'Address;
               begin
                  for N in 0 .. 3 loop
                     declare
                        Times : Nibble_Times renames Nibble_Bits (Shift_Right (Bits, 12 - 4 * N) and 15);
                     begin
                        View (4 * N) (1) := Times (0);
                        View (4 * N + 1) (1) := Times (1);
                        View (4 * N + 2) (1) := Times (2);
                        View (4 * N + 3) (1) := Times (3);
                     end;
                  end loop;
                  Loaded (O.Lead) := True;
               end;
            end if;
         end loop;
         return;
      end if;
      for M in First .. Last loop
         if Enabled_Motors (M) then
            declare
               Bits    : constant Unsigned_16 := Packet (M);
               Nibbles : Frame_Nibbles with Import, Address => Buffers (M)'Address;
            begin
               Nibbles (0) := Nibble_Bits (Shift_Right (Bits, 12));
               Nibbles (1) := Nibble_Bits (Shift_Right (Bits, 8) and 15);
               Nibbles (2) := Nibble_Bits (Shift_Right (Bits, 4) and 15);
               Nibbles (3) := Nibble_Bits (Bits and 15);
            end;
            Buffers (M) (16) := 0;
            Buffers (M) (17) := 0;
            Loaded (M) := True;
         end if;
      end loop;
   end Load_Frames;

   function Telemetry_Configured (C : Adaflight.Config_Groups.Configuration) return Boolean is
     (C.Motor_Config.Dev.Use_Dshot_Telemetry /= 0 and then C.Motor_Config.Dev.Motor_Protocol in 5 .. 7);

   function Telemetry_On return Boolean is (Bidir);

   procedure Direction_Change (Began, Ended : out Unsigned_32) is
   begin
      Capture.Change_Times (Began, Ended);
   end Direction_Change;

   --  The motors read leave input: a motor in input stops its timer's
   --  request, then each takes its output compare and its stream from the
   --  buffer back; once every motor is read the switch time clears and the
   --  channels' outputs go on.
   procedure Leave_Input (Processed : Natural; Done : Boolean) is
   begin
      for M in 0 .. Natural'Min (Processed, Driven) - 1 loop
         declare
            O    : Output renames Outputs (M);
            Regs : Timer_Registers with Import, Address => Timer_Base (O.Timer);
         begin
            if Inputs (M) then
               Regs.DIER := Regs.DIER and not O.Source;
            end if;
            Stream_Output (M);
            Inputs (M) := False;
            Output_Compare (O);
         end;
      end loop;
      if Done and then Bidir then
         Switch_Stamp := 0;
         for M in 0 .. Driven - 1 loop
            declare
               O    : Output renames Outputs (M);
               Regs : Timer_Registers with Import, Address => Timer_Base (O.Timer);
            begin
               Regs.CCER := Regs.CCER or Shift_Left (Unsigned_32'(if O.N then 2#0100# else 2#0001#), 4 * (O.Channel - 1));
            end;
         end loop;
      end if;
   end Leave_Input;

   --  Each motor's capture has its input state, the deadtime and an edge
   --  count, which comes from its stream's remaining transfers. The time is
   --  read after the switch time, so it is never earlier.
   procedure Read_Captures
     (T : in out Adaflight.DShot.Telemetry; Counts : in out Adaflight.DShot.Read_Counts;
      Q : in out Adaflight.DShot.Qualities; Commands : Adaflight.DShot.Command_List;
      Now_Ms : Unsigned_32; Done : out Boolean)
   is
      Times     : Adaflight.DShot.Input_Buffers with Import, Address => Buffers'Address;
      pragma Compile_Time_Error (Times'Size /= Buffers'Size, "edge times and stream buffers differ in size");
      C         : Adaflight.DShot.Captures;
      Stamp     : Unsigned_32;
      Processed : Adaflight.DShot.Motor_Total;
      Now_Us    : Unsigned_32;
   begin
      for M in 0 .. Driven - 1 loop
         declare
            Left : constant Natural := DMA.Remaining (Outputs (M).Stream);
         begin
            C (M) := (Input => Inputs (M), Deadtime => Deadtime_Us,
                      Edges => (if Left >= Input_Length then 0 else Input_Length - Left));
         end;
      end loop;
      Stamp := Switch_Stamp;
      Now_Us := Adaflight.STM32.Time.Micros;
      System.Machine_Code.Asm ("", Clobber => "memory", Volatile => True);
      Adaflight.DShot.Read_Replies
        (T, Counts, Q, C, Times, Driven, Bidir, Commands, Now_Us, Now_Ms, Stamp, Processed, Done);
      Leave_Input (Processed, Done);
   end Read_Captures;

   --  The requests the last frames left on end before a stream starts, or it
   --  would take one at once and send its frame a bit early. Each timer then
   --  restarts, with its period reloaded where input capture changed it.
   procedure Start_Transfers is
   begin
      --  The frames are in memory before a stream reads them.
      System.Machine_Code.Asm ("dmb", Clobber => "memory", Volatile => True);
      if BB_On then
         Capture.BB_Start;
         return;
      end if;
      for K in 1 .. Used_Count loop
         declare
            Regs : Timer_Registers with Import, Address => Used_Timers (K).Registers;
         begin
            Regs.DIER := Regs.DIER and not Used_Timers (K).Requests;
         end;
      end loop;
      for M in 0 .. Driven - 1 loop
         if Loaded (M) then
            DMA.Restart (Outputs (M).Handle, (if Bursts then Burst_Length else Buffer_Size), Spins => 1_000);
            Loaded (M) := False;
         end if;
      end loop;
      for K in 1 .. Used_Count loop
         declare
            Regs : Timer_Registers with Import, Address => Used_Timers (K).Registers;
         begin
            if Bidir then
               Regs.CR1 := Regs.CR1 and not ARPE;
               Regs.ARR := Bit_Length - 1;
               Regs.CR1 := Regs.CR1 or ARPE;
            end if;
            --  This write starts the next burst at the first compare register,
            --  after a frame that was cut within a burst as well.
            if Bursts then
               Regs.DCR := Compare_Burst;
            end if;
            Regs.CNT := 0;
            Regs.DIER := Regs.DIER or Used_Timers (K).Requests;
         end;
      end loop;
   end Start_Transfers;
end Adaflight.STM32.Motors;
