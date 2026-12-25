with System;
with Interfaces; use Interfaces;
with Adaflight.CLI_Resources;
with Adaflight.Pins; use Adaflight.Pins;
with Adaflight.STM32.GPIO;
with Adaflight.STM32.Timers; use Adaflight.STM32.Timers;
package body Adaflight.STM32.Sound is

   Tick_Hz : constant := 1_000_000;

   type Output is (None, Level, Square_Wave);

   Kind        : Output := None;
   The_Pin     : Pin := (Port_B, 4);
   Active_High : Boolean := False;
   --  The square wave's compare register and its value while it sounds.
   Compare     : Unsigned_32 := 0;
   Half        : Unsigned_32 := 0;

   procedure Init (C : Adaflight.Config_Groups.Configuration) is
      Beeper : Adaflight.Config_Groups.Beeper_Dev_Config_Record renames C.Beeper_Dev_Config;
      E      : Timer_Entry;
      Slot   : Natural;
      Found  : Boolean;
      Period : Unsigned_32;
   begin
      if Beeper.Io_Tag / 16 not in 1 .. Port_Name'Pos (Port_Name'Last) + 1 then
         return;
      end if;
      The_Pin := (Port   => Port_Name'Val (Natural (Beeper.Io_Tag / 16) - 1),
                  Number => Pin_Number (Beeper.Io_Tag mod 16));
      GPIO.Enable_Port (The_Pin.Port);
      if Beeper.Frequency = 0 then
         Kind := Level;
         Active_High := Beeper.Is_Inverted /= 0;
         GPIO.Set_Output (The_Pin);
         if Beeper.Is_Open_Drain /= 0 then
            GPIO.Set_Open_Drain (The_Pin);
         end if;
         Set (False);
         return;
      end if;
      Allocate (Beeper.Io_Tag, Adaflight.CLI_Resources.Beeper, E, Slot, Found);
      if Found then
         Period := Tick_Hz / Unsigned_32 (Beeper.Frequency);
         Half := Period / 2;
         GPIO.Set_Alternate (The_Pin, E.AF, GPIO.No_Pull, Rate => GPIO.Low);
         Configure_PWM (E, Tick_Hz, Unsigned_16'Mod (Period), Unsigned_16'Mod (Half), Inverted => False);
         Compare := CCR_Value (E.Timer, E.Channel);
         Kind := Square_Wave;
      end if;
   end Init;

   procedure Set (On : Boolean) is
   begin
      case Kind is
         when None =>
            null;
         when Level =>
            if On = Active_High then
               GPIO.Set_High (The_Pin);
            else
               GPIO.Set_Low (The_Pin);
            end if;
         when Square_Wave =>
            declare
               CCR : Unsigned_32 with Volatile, Import, Address => System'To_Address (Compare);
            begin
               CCR := (if On then Half else 0);
            end;
      end case;
   end Set;
end Adaflight.STM32.Sound;
