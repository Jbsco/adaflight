with System.Machine_Code;
with Adaflight.STM32.GPIO;
with Adaflight.STM32.Time;
package body Adaflight.STM32.I2C.Lines is
   function Mask_Interrupts return Interfaces.Unsigned_32 is
      Mask : Interfaces.Unsigned_32;
   begin
      System.Machine_Code.Asm
        ("mrs %0, primask" & ASCII.LF & ASCII.HT & "cpsid i",
         Outputs => Interfaces.Unsigned_32'Asm_Output ("=r", Mask), Volatile => True);
      return Mask;
   end Mask_Interrupts;
   procedure Restore_Interrupts (Mask : Interfaces.Unsigned_32) is
   begin
      System.Machine_Code.Asm
        ("msr primask, %0", Inputs => Interfaces.Unsigned_32'Asm_Input ("r", Mask), Volatile => True);
   end Restore_Interrupts;

   procedure Free_Bus (SCL, SDA : Adaflight.Pins.Pin) is
      Half_Clock_Us : constant := 5;
      Clock_High : Boolean;
      Mask       : Interfaces.Unsigned_32;
      procedure Wait_For_Clock is
         Poll_Us : constant := 10;
      begin
         for Poll in 1 .. 50 loop
            exit when GPIO.Is_High (SCL);
            Adaflight.STM32.Time.Delay_Us (Poll_Us);
         end loop;
         Clock_High := GPIO.Is_High (SCL);
      end Wait_For_Clock;
   begin
      GPIO.Set_High (SCL);
      GPIO.Set_High (SDA);
      Mask := Mask_Interrupts;
      GPIO.Set_Output (SCL);
      GPIO.Set_Open_Drain (SCL);
      GPIO.Set_Output (SDA);
      GPIO.Set_Open_Drain (SDA);
      Restore_Interrupts (Mask);
      for Clock in 1 .. 9 loop
         Wait_For_Clock;
         if not Clock_High then
            return;
         end if;
         GPIO.Set_Low (SCL);
         Adaflight.STM32.Time.Delay_Us (Half_Clock_Us);
         GPIO.Set_High (SCL);
         Adaflight.STM32.Time.Delay_Us (Half_Clock_Us);
      end loop;
      Wait_For_Clock;
      GPIO.Set_Low (SCL);
      Adaflight.STM32.Time.Delay_Us (Half_Clock_Us);
      GPIO.Set_Low (SDA);
      Adaflight.STM32.Time.Delay_Us (Half_Clock_Us);
      GPIO.Set_High (SCL);
      Adaflight.STM32.Time.Delay_Us (Half_Clock_Us);
      GPIO.Set_High (SDA);
      Adaflight.STM32.Time.Delay_Us (Half_Clock_Us);
   end Free_Bus;
end Adaflight.STM32.I2C.Lines;
