--  The host's pins: every output level kept with its rising edges, so a
--  model reads the select pin of its device, and the SD card detect pin
--  high while the environment names a card image in ADAFLIGHT_SD_IMAGE. The
--  USB detect pin reads low while ADAFLIGHT_USB_UNPLUGGED is set. Level
--  changes and pull resistors of chosen pins go to the host's pin log.
with Ada.Environment_Variables;
with Adaflight.Board;
with Adaflight.Host_Pin_Log;
with Adaflight.Host_Pins;
package body Adaflight.STM32.GPIO is
   Levels : array (Port_Name, Pin_Number) of Boolean := (others => (others => True));

   procedure Enable_Port (Port : Port_Name) is null;
   procedure Set_Output (P : Pin) is null;
   procedure Set_Open_Drain (P : Pin) is null;
   procedure Set_Input (P : Pin; Resistor : Pull := No_Pull) is
   begin
      if Resistor /= No_Pull then
         Adaflight.Host_Pin_Log.Pulled (P, Up => Resistor = Up);
      end if;
   end Set_Input;
   procedure Set_Analog (P : Pin) is null;
   procedure Set_Alternate
     (P : Pin; Func : Alternate_Function; Resistor : Pull := No_Pull; Rate : Speed := High) is null;

   function Is_High (P : Pin) return Boolean is
   begin
      if P = Adaflight.Board.SDCARD_Detect_Pin then
         return Ada.Environment_Variables.Exists ("ADAFLIGHT_SD_IMAGE");
      end if;
      if P = Adaflight.Board.USB_Detect_Pin then
         return not Ada.Environment_Variables.Exists ("ADAFLIGHT_USB_UNPLUGGED");
      end if;
      return Levels (P.Port, P.Number);
   end Is_High;

   procedure Set_High (P : Pin) is
   begin
      if not Levels (P.Port, P.Number) then
         Adaflight.Host_Pins.Rose (P);
         Adaflight.Host_Pin_Log.Level (P, True);
      end if;
      Levels (P.Port, P.Number) := True;
   end Set_High;

   procedure Set_Low (P : Pin) is
   begin
      if Levels (P.Port, P.Number) then
         Adaflight.Host_Pin_Log.Level (P, False);
      end if;
      Levels (P.Port, P.Number) := False;
   end Set_Low;

   procedure Toggle (P : Pin) is
   begin
      if not Levels (P.Port, P.Number) then
         Adaflight.Host_Pins.Rose (P);
      end if;
      Levels (P.Port, P.Number) := not Levels (P.Port, P.Number);
      Adaflight.Host_Pin_Log.Level (P, Levels (P.Port, P.Number));
   end Toggle;
end Adaflight.STM32.GPIO;
