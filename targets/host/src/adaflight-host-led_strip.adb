--  The host's LED strip: the strip's pin takes its timer channel and stream
--  as on the board, and each change of a LED's color adds a line to the file
--  the environment variable ADAFLIGHT_LED_LOG names: the LED and its color as
--  six hexadecimal digits of red, green and blue.
with Ada.Environment_Variables;
with Ada.Text_IO;
with Interfaces;
with Adaflight.CLI_Resources;
with Adaflight.Color;
with Adaflight.STM32.Timers;
package body Adaflight.STM32.LED_Strip is
   use Interfaces;
   use type Adaflight.Color.RGB;

   type Strip_Colors is array (Adaflight.LED_Strip.Led_Index) of Adaflight.LED_Strip.RGB;

   Configured : Boolean := False;
   Next, Last : Strip_Colors := (others => (0, 0, 0));

   procedure Log (Line : String) is
      Name : constant String := Ada.Environment_Variables.Value ("ADAFLIGHT_LED_LOG", "adaflight-led.txt");
      File : Ada.Text_IO.File_Type;
   begin
      begin
         Ada.Text_IO.Open (File, Ada.Text_IO.Append_File, Name);
      exception
         when Ada.Text_IO.Name_Error =>
            Ada.Text_IO.Create (File, Ada.Text_IO.Out_File, Name);
      end;
      Ada.Text_IO.Put_Line (File, Line);
      Ada.Text_IO.Close (File);
   end Log;

   function Hex (B : Unsigned_8) return String is
      Digits_Of : constant String := "0123456789ABCDEF";
   begin
      return Digits_Of (Natural (B / 16) + 1) & Digits_Of (Natural (B mod 16) + 1);
   end Hex;

   procedure Init (C : Adaflight.Config_Groups.Configuration) is
      use Adaflight.STM32.Timers;
      Tag   : constant Unsigned_8 := C.Led_Strip_Config.Io_Tag;
      E     : Timer_Entry;
      Index : Natural;
      Found : Boolean;
      S     : DMA_Stream;
   begin
      Configured := False;
      if Tag = 0 then
         return;
      end if;
      Allocate (Tag, Adaflight.CLI_Resources.LED_Strip, E, Index, Found);
      if Found then
         Option_Stream (E, Option_Of (Index), Found, S);
      end if;
      if Found then
         Configured := True;
         Next := (others => (0, 0, 0));
         Last := Next;
      end if;
   end Init;

   function Ready return Boolean is (Configured);
   function Stream_Number return Natural is (0);

   procedure Put (Led : Adaflight.LED_Strip.Led_Index; Color : Adaflight.LED_Strip.RGB) is
   begin
      Next (Led) := Color;
   end Put;

   procedure Start_Transfer is
   begin
      for L in Next'Range loop
         if Next (L) /= Last (L) then
            Log ("led," & Natural'Image (L) (2 .. Natural'Image (L)'Last) & ","
                 & Hex (Next (L).R) & Hex (Next (L).G) & Hex (Next (L).B));
         end if;
      end loop;
      Last := Next;
   end Start_Transfer;
end Adaflight.STM32.LED_Strip;
