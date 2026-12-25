--  The STM32 timers: the timer table, each timer's registers, clock and
--  enable bit, the owners of the configured timer pin map's entries, and a
--  channel's setup as a PWM output. TIM15 to TIM17 are STM32H7 timers, at
--  the addresses and with the enable bits of an F4's TIM9 to TIM11, and
--  TIM20 is an AT32F435 timer, after them with enable bit 20.
with Interfaces;
with System;
with Adaflight.Pins; use Adaflight.Pins;
with Adaflight.CLI_Resources;
with Adaflight.Config_Groups;
with Adaflight.Timer_Allocation;
with Adaflight.Timer_Tables;
with Adaflight.STM32.GPIO;
with Adaflight.STM32.Platform;
with Adaflight.STM32.Memory;
package Adaflight.STM32.Timers is
   use Interfaces;

   type Timer_Name is
     (TIM1, TIM2, TIM3, TIM4, TIM5, TIM8, TIM9, TIM10, TIM11, TIM12, TIM13, TIM14, TIM15, TIM16, TIM17, TIM20);
   subtype Channel_Number is Positive range 1 .. 4;

   --  An entry of the processor's timer table: the timer, the channel,
   --  whether the pin is the complementary output, the pin, and the pin's
   --  alternate function for that timer.
   type Timer_Entry is record
      Timer   : Timer_Name;
      Channel : Channel_Number;
      N       : Boolean;
      Where   : Pin;
      AF      : Adaflight.STM32.GPIO.Alternate_Function;
   end record;

   Timer_Base_Value : constant array (Timer_Name) of Unsigned_32 :=
     (TIM1  => 16#4001_0000#, TIM2  => 16#4000_0000#, TIM3  => 16#4000_0400#, TIM4  => 16#4000_0800#,
      TIM5  => 16#4000_0C00#, TIM8  => 16#4001_0400#, TIM9  => 16#4001_4000#, TIM10 => 16#4001_4400#,
      TIM11 => 16#4001_4800#, TIM12 => 16#4000_1800#, TIM13 => 16#4000_1C00#, TIM14 => 16#4000_2000#,
      TIM15 => 16#4001_4000#, TIM16 => 16#4001_4400#, TIM17 => 16#4001_4800#, TIM20 => 16#4001_4C00#);

   function Timer_Base (T : Timer_Name) return System.Address is (System'To_Address (Timer_Base_Value (T)));

   --  The timers on the APB2 bus count at its timer clock, the others at APB1's.
   Timer_Clock_Hz : constant array (Timer_Name) of Unsigned_32 :=
     (TIM1 | TIM8 | TIM9 | TIM10 | TIM11 | TIM15 | TIM16 | TIM17 | TIM20 => Adaflight.STM32.Platform.APB2_Timer_Hz,
      others => Adaflight.STM32.Platform.APB1_Timer_Hz);

   --  The timers with a repetition counter, complementary outputs and a main
   --  output enable.
   Advanced : constant array (Timer_Name) of Boolean :=
     (TIM1 | TIM8 | TIM15 | TIM16 | TIM17 | TIM20 => True, others => False);

   --  The enable bit of each timer in RCC_APB1ENR, or in RCC_APB2ENR for
   --  the APB2 timers.
   On_APB2    : constant array (Timer_Name) of Boolean :=
     (TIM1 | TIM8 | TIM9 | TIM10 | TIM11 | TIM15 | TIM16 | TIM17 | TIM20 => True, others => False);
   Enable_Bit : constant array (Timer_Name) of Natural :=
     (TIM2 => 0, TIM3 => 1, TIM4 => 2, TIM5 => 3, TIM12 => 6, TIM13 => 7, TIM14 => 8,
      TIM1 => 0, TIM8 => 1, TIM9 => 16, TIM10 => 17, TIM11 => 18, TIM15 => 16, TIM16 => 17, TIM17 => 18, TIM20 => 20);

   type Timer_Registers is record
      CR1, CR2, SMCR, DIER, SR, EGR, CCMR1, CCMR2, CCER, CNT, PSC, ARR, RCR : Unsigned_32;
      CCR                                                                : Unsigned_32;
      CCR2, CCR3, CCR4, BDTR, DCR                                        : Unsigned_32;
   end record with Volatile;
   for Timer_Registers use record
      CR1   at 16#00# range 0 .. 31;
      CR2   at 16#04# range 0 .. 31;
      SMCR  at 16#08# range 0 .. 31;
      DIER  at 16#0C# range 0 .. 31;
      SR    at 16#10# range 0 .. 31;
      EGR   at 16#14# range 0 .. 31;
      CCMR1 at 16#18# range 0 .. 31;
      CCMR2 at 16#1C# range 0 .. 31;
      CCER  at 16#20# range 0 .. 31;
      CNT   at 16#24# range 0 .. 31;
      PSC   at 16#28# range 0 .. 31;
      ARR   at 16#2C# range 0 .. 31;
      RCR   at 16#30# range 0 .. 31;
      CCR   at 16#34# range 0 .. 31;
      CCR2  at 16#38# range 0 .. 31;
      CCR3  at 16#3C# range 0 .. 31;
      CCR4  at 16#40# range 0 .. 31;
      BDTR  at 16#44# range 0 .. 31;
      DCR   at 16#48# range 0 .. 31;
   end record;

   CEN  : constant Unsigned_32 := 2 ** 0;
   ARPE : constant Unsigned_32 := 2 ** 7;
   UG   : constant Unsigned_32 := 2 ** 0;
   MOE  : constant Unsigned_32 := 2 ** 15;
   UDE  : constant Unsigned_32 := 2 ** 8;
   --  A burst of four transfers from the first compare register on.
   Compare_Burst : constant Unsigned_32 := 3 * 2 ** 8 or 13;

   --  The channel's compare register.
   function CCR_Value (T : Timer_Name; C : Channel_Number) return Unsigned_32 is
     (Timer_Base_Value (T) + 16#34# + 4 * Unsigned_32 (C - 1));

   --  The register that a burst's transfers go through.
   function DMAR_Value (T : Timer_Name) return Unsigned_32 is (Timer_Base_Value (T) + 16#4C#);

   --  A timer's number.
   function Number_Of (T : Timer_Name) return Adaflight.Timer_Tables.Timer_Number;

   --  A DMA stream: its controller, its number and its channel, or the DMA
   --  multiplexer's request on a family that has one.
   type DMA_Stream is record
      Controller : Positive range 1 .. 2 := 1;
      Stream     : Natural range 0 .. 7 := 0;
      Channel    : Natural range 0 .. 127 := 0;
   end record;

   --  Whether a timer channel has a DMA option of a number, and the stream its
   --  request reaches there, from the MCU family's timer table.
   procedure Option_Stream (E : Timer_Entry; Option : Integer; Found : out Boolean; S : out DMA_Stream);

   DMA_Base : constant array (1 .. 2) of Unsigned_32 :=
     (Adaflight.STM32.Memory.DMA1_Base, Adaflight.STM32.Memory.DMA2_Base);

   type Stream_Registers is record
      CR, NDTR, PAR, M0AR, M1AR, FCR : Unsigned_32;
   end record with Volatile;
   for Stream_Registers use record
      CR   at 16#00# range 0 .. 31;
      NDTR at 16#04# range 0 .. 31;
      PAR  at 16#08# range 0 .. 31;
      M0AR at 16#0C# range 0 .. 31;
      M1AR at 16#10# range 0 .. 31;
      FCR  at 16#14# range 0 .. 31;
   end record;

   function Stream_Address (S : DMA_Stream) return System.Address is
     (System'To_Address (DMA_Base (S.Controller) + 16#10# + 16#18# * Unsigned_32 (S.Stream)));

   --  Whether the family routes each stream's request through DMAMUX1 in
   --  place of the stream's channel selection bits.
   Request_Mux : constant Boolean := Adaflight.STM32.Memory.DMAMUX1_Base /= 0;

   --  The stream control register's channel selection bits.
   function Request_Bits (S : DMA_Stream) return Unsigned_32 is
     (if Request_Mux then 0 else Shift_Left (Unsigned_32 (S.Channel), 25));

   EN       : constant Unsigned_32 := 2 ** 0;
   DIR_M2P  : constant Unsigned_32 := 2 ** 6;
   MINC     : constant Unsigned_32 := 2 ** 10;
   PSIZE_32 : constant Unsigned_32 := 2 ** 12;
   MSIZE_32 : constant Unsigned_32 := 2 ** 14;
   PL_High  : constant Unsigned_32 := 2 ** 17;
   DMDIS    : constant Unsigned_32 := 2 ** 2;

   --  A stream's interrupt flag clear register and the value that clears its
   --  six-bit group in it.
   function Flag_Clear_Address (S : DMA_Stream) return System.Address is
     (System'To_Address (DMA_Base (S.Controller) + (if S.Stream < 4 then 16#08# else 16#0C#)));
   function Flag_Clear_Value (S : DMA_Stream) return Unsigned_32 is
     (Shift_Left (16#3D#, (case S.Stream mod 4 is when 0 => 0, when 1 => 6, when 2 => 16, when others => 22)));

   --  A stream's flags cleared, and its controller's clock on with the
   --  stream's request routed to it through DMAMUX1 on a family that has one.
   procedure Clear_Flags (S : DMA_Stream);
   procedure Enable_DMA (S : DMA_Stream);

   --  The configured timer pin map taken in at boot, every entry free. Where
   --  timers drive the motors, the channels on the pins of the motors in use
   --  are kept for them, since other outputs start ahead of the motors.
   procedure Load (C : Adaflight.Config_Groups.Configuration; Motors : Natural);

   --  The timer channel of a pin by its tag, which the owner holds from then
   --  on: the pin's first map entry at its occurrence among the pin's
   --  channels, with the entry's slot. A pin without an entry, an occurrence
   --  past the pin's channels, or a channel held for this or another pin
   --  gives none, and so does a channel kept for a motor to another owner.
   procedure Allocate
     (Tag : Unsigned_8; Who : Adaflight.CLI_Resources.Owner; E : out Timer_Entry; Slot : out Natural;
      Found : out Boolean; Ordinal : Natural := 0);

   --  The timer channel of a pin for an owner that holds it already or
   --  takes it now, without an ordinal, and whether such a take would find
   --  one. A channel another owner holds gives none.
   function Can_Take (Tag : Unsigned_8; Who : Adaflight.CLI_Resources.Owner) return Boolean;
   procedure Take (Tag : Unsigned_8; Who : Adaflight.CLI_Resources.Owner; E : out Timer_Entry; Found : out Boolean);
   --  A pin's configured timer channel, whoever holds it.
   procedure Peek (Tag : Unsigned_8; E : out Timer_Entry; Found : out Boolean);

   --  The map entries' owners with their ordinals, and an entry's DMA
   --  option, minus one for none.
   function Owners return Adaflight.CLI_Resources.Timer_Owner_List;
   --  Whether an owner holds a channel of the timer.
   function Held_By (T : Timer_Name; Who : Adaflight.CLI_Resources.Owner) return Boolean;
   function Allocation return Adaflight.Timer_Allocation.Table;
   function Option_Of (Slot : Adaflight.Timer_Allocation.Slot) return Integer;

   --  A timer's clock on.
   procedure Enable_Clock (T : Timer_Name);
   --  A timer's registers back at their reset values.
   procedure Reset (T : Timer_Name);
   --  A timer counting up without clock division at a prescaler over an
   --  auto-reload value, the repetition counter cleared and the update
   --  generated.
   procedure Set_Time_Base (T : Timer_Name; Reload : Unsigned_32; Prescale : Unsigned_32);
   --  A channel in PWM mode 1 at Pulse with its preload and its output on,
   --  high or, when Inverted, low.
   procedure Set_Output_Compare (E : Timer_Entry; Pulse : Unsigned_16; Inverted : Boolean);

   --  A channel set up as a PWM output: the timer's clock on, the timer
   --  counting up at Hz over Period, the channel in PWM mode 1 at Pulse with
   --  its preload and its output on, high or, when Inverted, low, then the
   --  outputs and the timer on and the compare register cleared.
   procedure Configure_PWM
     (E : Timer_Entry; Hz : Unsigned_32; Period : Unsigned_16; Pulse : Unsigned_16; Inverted : Boolean);

end Adaflight.STM32.Timers;
