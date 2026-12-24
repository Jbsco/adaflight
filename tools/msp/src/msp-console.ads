with Interfaces;
with MSP.Transport;

--  A flight controller's command line over the link: bytes sent, and the text read until its prompt or a
--  restart ends it.
package MSP.Console with SPARK_Mode is

   use type Interfaces.Unsigned_8;

   Max_Text : constant := 2 ** 16;
   subtype Text_Length is Natural range 0 .. Max_Text;
   subtype Text_Buffer is Byte_Array (1 .. Max_Text);

   Max_Line  : constant := 1024;
   Max_Reads : constant := 100_000;

   --  A prompt ended the text, a restart did, neither came, or the bytes did not go out.
   type Status is (Prompted, Restarting, No_End, Not_Sent);

   --  The command line's prompt after a line end, which a text ends with once a command is done.
   function Ends_With_Prompt (Text : Text_Buffer; Last : Text_Length) return Boolean
   is (Last >= 4
       and then Text (Last - 3) = 13
       and then Text (Last - 2) = 10
       and then Text (Last - 1) = Character'Pos ('#')
       and then Text (Last) = Character'Pos (' '));

   --  A restart's line: a line feed and the word Rebooting, which a board prints last before it restarts.
   Restart_Line : constant Byte_Array :=
     (10, Character'Pos ('R'), Character'Pos ('e'), Character'Pos ('b'), Character'Pos ('o'), Character'Pos ('o'),
      Character'Pos ('t'), Character'Pos ('i'), Character'Pos ('n'), Character'Pos ('g'));

   function Ends_With_Restart (Text : Text_Buffer; Last : Text_Length) return Boolean
   is (Last >= Restart_Line'Length
       and then (for all K in Restart_Line'Range =>
                   Text (Last - (Restart_Line'Last - K)) = Restart_Line (K)));

   --  Sends a line's bytes and reads the link. A text is done when it ends with a prompt or a restart's line
   --  and Quiet empty reads follow in a row, since a line of text can itself start as a prompt does.
   --  Without such an end the reads stop after Patience empty reads in a row. Text is what arrived up to its
   --  size, Last is its length, and Cut says that more arrived than it has room for.
   procedure Exchange
     (Line     : Byte_Array;
      Quiet    : Positive;
      Patience : Positive;
      Text     : out Text_Buffer;
      Last     : out Text_Length;
      Cut      : out Boolean;
      Result   : out Status)
   with
     Global => (In_Out => Transport.Link),
     Pre    => Line'Length <= Max_Line,
     Post   =>
       (if Result = Not_Sent then Last = 0)
       and then (if Result = Prompted and then not Cut then Ends_With_Prompt (Text, Last))
       and then (if Result = Restarting and then not Cut then Ends_With_Restart (Text, Last));

end MSP.Console;
