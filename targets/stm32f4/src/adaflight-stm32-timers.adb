with Adaflight.DShot_Bitbang;
with Adaflight.PWM_Output;
with Adaflight.STM32.Memory;
package body Adaflight.STM32.Timers is

   RCC_APB1RSTR : Unsigned_32
     with Volatile, Import, Address => System'To_Address (Adaflight.STM32.Memory.RCC_APB1_Reset);
   RCC_APB2RSTR : Unsigned_32
     with Volatile, Import, Address => System'To_Address (Adaflight.STM32.Memory.RCC_APB2_Reset);
   RCC_DMA_ENR  : Unsigned_32
     with Volatile, Import, Address => System'To_Address (Adaflight.STM32.Memory.RCC_DMA_Enable);
   RCC_APB1ENR  : Unsigned_32
     with Volatile, Import, Address => System'To_Address (Adaflight.STM32.Memory.RCC_APB1_Enable);
   RCC_APB2ENR  : Unsigned_32
     with Volatile, Import, Address => System'To_Address (Adaflight.STM32.Memory.RCC_APB2_Enable);

   Table : Adaflight.Timer_Allocation.Table;

   function Tagged_Pin (Tag : Unsigned_8) return Boolean is (Tag / 16 in 1 .. Port_Name'Pos (Port_Name'Last) + 1);

   function Pin_Of (Tag : Unsigned_8) return Pin is
     ((Port => Port_Name'Val (Natural (Tag / 16) - 1), Number => Pin_Number (Tag mod 16)))
     with Pre => Tagged_Pin (Tag);

   --  A timer by its number in the timer table.
   function Name_Of (N : Adaflight.Timer_Tables.Timer_Number) return Timer_Name is
     (case N is
         when 1 => TIM1, when 2 => TIM2, when 3 => TIM3, when 4 => TIM4, when 5 => TIM5, when 8 => TIM8,
         when 9 => TIM9, when 10 => TIM10, when 11 => TIM11, when 12 => TIM12, when 13 => TIM13,
         when 14 => TIM14, when 15 => TIM15, when 16 => TIM16, when 17 => TIM17, when 20 => TIM20,
         when others => TIM1);

   Numbers : constant array (Timer_Name) of Adaflight.Timer_Tables.Timer_Number :=
     (TIM1 => 1, TIM2 => 2, TIM3 => 3, TIM4 => 4, TIM5 => 5, TIM8 => 8, TIM9 => 9, TIM10 => 10, TIM11 => 11,
      TIM12 => 12, TIM13 => 13, TIM14 => 14, TIM15 => 15, TIM16 => 16, TIM17 => 17, TIM20 => 20);
   function Number_Of (T : Timer_Name) return Adaflight.Timer_Tables.Timer_Number is (Numbers (T));

   procedure Option_Stream (E : Timer_Entry; Option : Integer; Found : out Boolean; S : out DMA_Stream) is
      T : Adaflight.Timer_Tables.DMA_Stream;
   begin
      Adaflight.Timer_Tables.Timer_Option (Number_Of (E.Timer), E.Channel, Option, Found, T);
      S := (T.Controller, T.Stream, T.Channel);
   end Option_Stream;

   --  The configured channel of a pin, zero for none.
   function Channel_Of (Tag : Unsigned_8) return Adaflight.Timer_Allocation.Channel_Index is
     (if Tagged_Pin (Tag) then Adaflight.Timer_Allocation.Configured_Channel (Table, Tag) else 0);

   --  The channels kept for the motors in use, zero for none.
   Motor_Channels : array (0 .. 7) of Adaflight.Timer_Allocation.Channel_Index := (others => 0);

   procedure Load (C : Adaflight.Config_Groups.Configuration; Motors : Natural) is
      Dev       : Adaflight.Config_Groups.Motor_Dev_Config_Record renames C.Motor_Config.Dev;
      On_Timers : constant Boolean :=
        Dev.Motor_Protocol in Adaflight.PWM_Output.Protocol
        or else (Dev.Motor_Protocol in 5 .. 7
                 and then not Adaflight.DShot_Bitbang.Active
                   (Dev.Use_Dshot_Bitbang, Dev.Use_Dshot_Telemetry /= 0, Dev.Motor_Protocol,
                    Platform.Bitbang_Needs_Telemetry));
   begin
      Adaflight.Timer_Allocation.Load (Table, C.Timer_Io_Config);
      for M in Motor_Channels'Range loop
         Motor_Channels (M) :=
           (if On_Timers and then M < Motors
            then Channel_Of (Dev.Io_Tags (Natural (Dev.Motor_Output_Reordering (M)) mod 8)) else 0);
      end loop;
   end Load;

   --  Whether a channel waits for a motor in use, and goes to no other owner.
   function Kept_From (Who : Adaflight.CLI_Resources.Owner; K : Positive) return Boolean is
      use type Adaflight.CLI_Resources.Owner;
      use Adaflight.Timer_Tables;
   begin
      return Who /= Adaflight.CLI_Resources.Motor
        and then (for some M of Motor_Channels =>
                    M /= 0 and then Channel (M).Timer = Channel (K).Timer
                    and then Channel (M).Channel = Channel (K).Channel);
   end Kept_From;

   function Owners return Adaflight.CLI_Resources.Timer_Owner_List is (Table.Owners);
   function Allocation return Adaflight.Timer_Allocation.Table is (Table);

   function Held_By (T : Timer_Name; Who : Adaflight.CLI_Resources.Owner) return Boolean is
      use type Adaflight.CLI_Resources.Owner;
      K : Adaflight.Timer_Allocation.Channel_Index;
   begin
      for S in Adaflight.Timer_Allocation.Slot loop
         if Table.Owners (S).Held and then Table.Owners (S).Owner = Who then
            K := Adaflight.Timer_Allocation.Channel_Of (Table, S);
            if K /= 0 and then Name_Of (Adaflight.Timer_Tables.Channel (K).Timer) = T then
               return True;
            end if;
         end if;
      end loop;
      return False;
   end Held_By;
   function Option_Of (Slot : Adaflight.Timer_Allocation.Slot) return Integer is
     (Integer (Adaflight.Timer_Allocation.Option_Of (Table, Slot)));

   procedure Allocate
     (Tag : Unsigned_8; Who : Adaflight.CLI_Resources.Owner; E : out Timer_Entry; Slot : out Natural;
      Found : out Boolean; Ordinal : Natural := 0)
   is
      K : Adaflight.Timer_Allocation.Channel_Index := Channel_Of (Tag);
   begin
      E := (TIM1, 1, False, (Port_A, 0), 1);
      if K /= 0 and then Kept_From (Who, K) then
         Slot := Adaflight.Timer_Allocation.Slot'Last + 1;
         Found := False;
         return;
      end if;
      Adaflight.Timer_Allocation.Allocate (Table, Tag, Who, Natural'Min (Ordinal, 16), K, Slot);
      Found := K /= 0 and then Tagged_Pin (Tag);
      if Found then
         declare
            C : Adaflight.Timer_Tables.Timer_Channel renames Adaflight.Timer_Tables.Channel (K);
         begin
            E := (Timer => Name_Of (C.Timer), Channel => C.Channel, N => C.N, Where => Pin_Of (Tag),
                  AF => Adaflight.STM32.GPIO.Alternate_Function (C.AF));
         end;
      end if;
   end Allocate;

   function Entry_Of (K : Positive; Tag : Unsigned_8) return Timer_Entry is
     (Timer   => Name_Of (Adaflight.Timer_Tables.Channel (K).Timer),
      Channel => Adaflight.Timer_Tables.Channel (K).Channel,
      N       => Adaflight.Timer_Tables.Channel (K).N,
      Where   => Pin_Of (Tag),
      AF      => Adaflight.STM32.GPIO.Alternate_Function (Adaflight.Timer_Tables.Channel (K).AF));

   --  The pin's configured channel when the owner holds it, zero otherwise.
   function Held_By
     (Tag : Unsigned_8; Who : Adaflight.CLI_Resources.Owner) return Adaflight.Timer_Allocation.Channel_Index
   is
      use type Adaflight.CLI_Resources.Owner;
      K : constant Adaflight.Timer_Allocation.Channel_Index := Channel_Of (Tag);
   begin
      if K /= 0 then
         declare
            O : constant Adaflight.CLI_Resources.Timer_Owner := Adaflight.Timer_Allocation.Channel_Owner (Table, K);
         begin
            if O.Held and then O.Owner = Who then
               return K;
            end if;
         end;
      end if;
      return 0;
   end Held_By;

   function Can_Take (Tag : Unsigned_8; Who : Adaflight.CLI_Resources.Owner) return Boolean is
      K : constant Adaflight.Timer_Allocation.Channel_Index := Channel_Of (Tag);
   begin
      return K /= 0 and then not Kept_From (Who, K)
        and then (not Adaflight.Timer_Allocation.Register_Held (Table, K) or else Held_By (Tag, Who) /= 0);
   end Can_Take;

   procedure Take (Tag : Unsigned_8; Who : Adaflight.CLI_Resources.Owner; E : out Timer_Entry; Found : out Boolean)
   is
      Slot : Natural;
      K    : constant Adaflight.Timer_Allocation.Channel_Index := Held_By (Tag, Who);
   begin
      if K /= 0 then
         E := Entry_Of (K, Tag);
         Found := True;
      else
         Allocate (Tag, Who, E, Slot, Found);
      end if;
   end Take;

   procedure Peek (Tag : Unsigned_8; E : out Timer_Entry; Found : out Boolean) is
      K : constant Adaflight.Timer_Allocation.Channel_Index := Channel_Of (Tag);
   begin
      Found := K /= 0;
      E := (if Found then Entry_Of (K, Tag) else (TIM1, 1, False, (Port_A, 0), 1));
   end Peek;

   procedure Clear_Flags (S : DMA_Stream) is
      Clear : Unsigned_32 with Volatile, Import, Address => Flag_Clear_Address (S);
   begin
      Clear := Flag_Clear_Value (S);
   end Clear_Flags;

   procedure Enable_DMA (S : DMA_Stream) is
   begin
      RCC_DMA_ENR := RCC_DMA_ENR or Shift_Left (1, Adaflight.STM32.Memory.DMA1_Enable_Bit - 1 + S.Controller);
      if Request_Mux then
         declare
            Route : Unsigned_32 with Volatile, Import,
              Address => System'To_Address
                (Adaflight.STM32.Memory.DMAMUX1_Base + 4 * Unsigned_32 (8 * (S.Controller - 1) + S.Stream));
         begin
            Route := Unsigned_32 (S.Channel);
         end;
      end if;
   end Enable_DMA;

   procedure Enable_Clock (T : Timer_Name) is
   begin
      if On_APB2 (T) then
         RCC_APB2ENR := RCC_APB2ENR or Shift_Left (1, Enable_Bit (T));
      else
         RCC_APB1ENR := RCC_APB1ENR or Shift_Left (1, Enable_Bit (T));
      end if;
   end Enable_Clock;

   procedure Reset (T : Timer_Name) is
   begin
      if On_APB2 (T) then
         RCC_APB2RSTR := RCC_APB2RSTR or Shift_Left (1, Enable_Bit (T));
         RCC_APB2RSTR := RCC_APB2RSTR and not Shift_Left (1, Enable_Bit (T));
      else
         RCC_APB1RSTR := RCC_APB1RSTR or Shift_Left (1, Enable_Bit (T));
         RCC_APB1RSTR := RCC_APB1RSTR and not Shift_Left (1, Enable_Bit (T));
      end if;
   end Reset;

   procedure Set_Time_Base (T : Timer_Name; Reload : Unsigned_32; Prescale : Unsigned_32) is
      Regs : Timer_Registers with Import, Address => Timer_Base (T);
   begin
      if T in TIM1 | TIM2 | TIM3 | TIM4 | TIM5 | TIM8 then
         Regs.CR1 := Regs.CR1 and not 2#111_0000#;
      end if;
      Regs.CR1 := Regs.CR1 and not (2 ** 8 or 2 ** 9);
      Regs.ARR := Reload;
      Regs.PSC := Prescale;
      if Advanced (T) then
         Regs.RCR := 0;
      end if;
      Regs.EGR := UG;
   end Set_Time_Base;

   procedure Set_Output_Compare (E : Timer_Entry; Pulse : Unsigned_16; Inverted : Boolean) is
      Regs    : Timer_Registers with Import, Address => Timer_Base (E.Timer);
      CCR     : Unsigned_32 with Volatile, Import, Address => System'To_Address (CCR_Value (E.Timer, E.Channel));
      Byte    : constant Natural := (if E.Channel mod 2 = 1 then 0 else 8);
      Base    : constant Natural := 4 * (E.Channel - 1);
      Idle    : constant Natural := 8 + 2 * (E.Channel - 1);
      Mode    : Unsigned_32;
      Enables : Unsigned_32;
      Control : Unsigned_32;
   begin
      Regs.CCER := Regs.CCER and not Shift_Left (2#0001#, Base);
      Enables := Regs.CCER and not Shift_Left (2#0010#, Base);
      Control := Regs.CR2;
      Mode := (if E.Channel <= 2 then Regs.CCMR1 else Regs.CCMR2);
      Mode := (Mode and not Shift_Left (16#73#, Byte)) or Shift_Left (16#60#, Byte);
      if not E.N then
         Enables := Enables or Shift_Left (2#0001#, Base) or (if Inverted then Shift_Left (2#0010#, Base) else 0);
      end if;
      if Advanced (E.Timer) then
         if E.Channel < 4 then
            Enables := Enables and not Shift_Left (2#1100#, Base);
            if E.N then
               Enables := Enables or Shift_Left (2#0100#, Base) or (if Inverted then Shift_Left (2#1000#, Base) else 0);
            end if;
            Control := Control and not Shift_Left (2#11#, Idle);
         else
            Control := Control and not Shift_Left (2#01#, Idle);
         end if;
         if not E.N then
            Control := Control or Shift_Left (1, Idle);
         end if;
      end if;
      Regs.CR2 := Control;
      if E.Channel <= 2 then
         Regs.CCMR1 := Mode;
      else
         Regs.CCMR2 := Mode;
      end if;
      CCR := Unsigned_32 (Pulse);
      Regs.CCER := Enables;
      if E.Channel <= 2 then
         Regs.CCMR1 := Regs.CCMR1 or Shift_Left (16#08#, Byte);
      else
         Regs.CCMR2 := Regs.CCMR2 or Shift_Left (16#08#, Byte);
      end if;
   end Set_Output_Compare;

   procedure Configure_PWM
     (E : Timer_Entry; Hz : Unsigned_32; Period : Unsigned_16; Pulse : Unsigned_16; Inverted : Boolean)
   is
      Regs : Timer_Registers with Import, Address => Timer_Base (E.Timer);
      CCR  : Unsigned_32 with Volatile, Import, Address => System'To_Address (CCR_Value (E.Timer, E.Channel));
   begin
      Enable_Clock (E.Timer);
      Set_Time_Base
        (E.Timer, Adaflight.PWM_Output.Auto_Reload (Period),
         Adaflight.PWM_Output.Prescaler (Timer_Clock_Hz (E.Timer), Hz));
      Set_Output_Compare (E, Pulse, Inverted);
      if Advanced (E.Timer) then
         Regs.BDTR := Regs.BDTR or MOE;
      end if;
      Regs.CR1 := Regs.CR1 or CEN;
      CCR := 0;
   end Configure_PWM;

end Adaflight.STM32.Timers;
