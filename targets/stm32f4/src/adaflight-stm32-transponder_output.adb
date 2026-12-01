with System.Storage_Elements;
with Adaflight.CLI_Resources;
with Adaflight.STM32.ADC;
with Adaflight.STM32.DMA;
with Adaflight.STM32.GPIO;
with Adaflight.STM32.LED_Strip;
with Adaflight.STM32.Motors;
with Adaflight.STM32.Platform;
with Adaflight.STM32.Time;
with Adaflight.STM32.Timers; use Adaflight.STM32.Timers;
package body Adaflight.STM32.Transponder_Output is
   use Interfaces;
   package GPIO renames Adaflight.STM32.GPIO;
   package Core renames Adaflight.Transponder;

   --  The toggles of the code, which the stream reads.
   Toggles : Core.Pattern with Linker_Section => Adaflight.STM32.Platform.DMA_Section;

   Taken   : Boolean := False;
   Coding  : Core.Provider := Core.None;
   Toggle  : Unsigned_16 := 0;
   Channel : Timer_Entry;
   Stream  : DMA_Stream;

   PL_High  : constant Unsigned_32 := 2 * 2 ** 16;

   Load_Wait_Us : constant := 30_000;

   function Number (S : DMA_Stream) return Natural is ((S.Controller - 1) * 8 + S.Stream + 1);

   procedure Take (Tag : Unsigned_8; Found : out Boolean) is
      E     : Timer_Entry;
      Index : Natural;
      S     : DMA_Stream;
   begin
      Taken := False;
      Found := False;
      if Tag = 0 then
         return;
      end if;
      Allocate (Tag, Adaflight.CLI_Resources.Transponder, E, Index, Found);
      if not Found then
         return;
      end if;
      Option_Stream (E, Option_Of (Index), Found, S);
      if not Found then
         return;
      end if;
      Found := False;
      for M in 0 .. Adaflight.STM32.Motors.Count - 1 loop
         if Adaflight.STM32.Motors.Stream_Of (M) = Number (S) then
            return;
         end if;
      end loop;
      if Adaflight.STM32.Motors.Bitbang_Setup.Streams (Number (S)) > 0 then
         return;
      end if;
      if Adaflight.STM32.LED_Strip.Stream_Number = Number (S)
        or else Adaflight.STM32.ADC.Stream_Number = Number (S)
      then
         return;
      end if;
      Channel := E;
      Stream := S;
      Taken := True;
      Found := True;
   end Take;

   --  The pin on the timer's alternate function pulled down, the timer
   --  stopped and counting at the coding's prescaler over its carrier's
   --  period, the channel in PWM mode 1 at zero with its preload, the
   --  outputs and the channel on, and the stream from the toggles to the
   --  compare register at the channel's request, sixteen bits a toggle. A
   --  transmission starts the timer.
   procedure Configure (P : Core.Provider) is
      Regs     : Timer_Registers with Import, Address => Timer_Base (Channel.Timer);
      Clock    : constant Unsigned_32 := Timer_Clock_Hz (Channel.Timer);
      Prescale : constant Unsigned_16 := Core.Prescaler (Clock, P);
      Period   : constant Unsigned_16 := Core.Period (Clock, Prescale, P);
   begin
      if not Taken then
         return;
      end if;
      Coding := P;
      Toggle := Core.Toggle_Of (Period);
      GPIO.Enable_Port (Channel.Where.Port);
      GPIO.Set_Alternate (Channel.Where, Channel.AF, GPIO.Down, Rate => GPIO.High);
      Enable_Clock (Channel.Timer);
      DMA.Enable (Stream);
      DMA.Stop (Stream, 100_000);
      Regs.CR1 := Regs.CR1 and not CEN;
      Set_Time_Base (Channel.Timer, Unsigned_32 (Period), Unsigned_32 (Prescale));
      Set_Output_Compare (Channel, 0, Inverted => False);
      if Advanced (Channel.Timer) then
         Regs.BDTR := Regs.BDTR or MOE;
      end if;
      Regs.CCER :=
        Regs.CCER or Shift_Left (Unsigned_32'(if Channel.N then 2#0100# else 2#0001#), 4 * (Channel.Channel - 1));
      DMA.Reset (Stream);
      DMA.Clear_Flags (Stream);
      DMA.Configure
        (Stream, (Toward => DMA.To_Peripheral, Peripheral_Size => DMA.Bits_16, Memory_Size => DMA.Bits_16,
                  others => <>),
         0, CCR_Value (Channel.Timer, Channel.Channel),
         Unsigned_32 (System.Storage_Elements.To_Integer (Toggles.Buffer'Address)));
      Regs.DIER := Regs.DIER or Shift_Left (1, 8 + Channel.Channel);
   end Configure;

   function Ready return Boolean is (Taken and then not DMA.Running (Stream));

   procedure Load (Data : Core.Code) is
      Start : constant Unsigned_32 := Adaflight.STM32.Time.Micros;
   begin
      if not Taken then
         return;
      end if;
      while not Ready and then Adaflight.STM32.Time.Micros - Start < Load_Wait_Us loop
         null;
      end loop;
      Core.Encode (Coding, Data, Toggle, Toggles);
   end Load;

   procedure Transmit is
      Regs : Timer_Registers with Import, Address => Timer_Base (Channel.Timer);
   begin
      if not Ready then
         return;
      end if;
      DMA.Clear_Flags (Stream);
      DMA.Set_Count (Stream, Toggles.Length);
      Regs.CNT := 0;
      Regs.CR1 := Regs.CR1 or CEN;
      DMA.Start (Stream);
   end Transmit;

   function Stream_Number return Natural is (if Taken then Number (Stream) else 0);

end Adaflight.STM32.Transponder_Output;
