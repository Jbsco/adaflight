package body MSP.Console with SPARK_Mode is

   subtype Tail_Bytes is Byte_Array (Restart_Line'Range);

   function Is_Prompt (Tail : Tail_Bytes) return Boolean
   is (Tail (Tail'Last - 3) = 13
       and then Tail (Tail'Last - 2) = 10
       and then Tail (Tail'Last - 1) = Character'Pos ('#')
       and then Tail (Tail'Last) = Character'Pos (' '));

   --  The tail is the last bytes of the text, zero before its start.
   function Follows (Tail : Tail_Bytes; Text : Text_Buffer; Last : Text_Length) return Boolean
   is (for all K in Tail'Range =>
         Tail (K) = (if Last > Tail'Last - K then Text (Last - (Tail'Last - K)) else 0))
   with Ghost;

   procedure Exchange
     (Line     : Byte_Array;
      Quiet    : Positive;
      Patience : Positive;
      Text     : out Text_Buffer;
      Last     : out Text_Length;
      Cut      : out Boolean;
      Result   : out Status)
   is
      Sent  : Boolean;
      Chunk : Byte_Array (0 .. 255);
      Got   : Natural;
      Idle  : Natural := 0;
      Reads : Natural := 0;
      --  The last bytes that arrived, kept in the text or not.
      Tail  : Tail_Bytes := (others => 0);
   begin
      Text := (others => 0);
      Last := 0;
      Cut := False;
      Result := No_End;
      Transport.Send (Line, Sent);
      if not Sent then
         Result := Not_Sent;
         return;
      end if;
      while Reads < Max_Reads loop
         pragma Loop_Variant (Increases => Reads);
         pragma Loop_Invariant (Result = No_End);
         pragma Loop_Invariant (if not Cut then Follows (Tail, Text, Last));
         Reads := Reads + 1;
         Transport.Receive (Chunk, Got);
         if Got = 0 then
            if Idle < Natural'Last then
               Idle := Idle + 1;
            end if;
            if Is_Prompt (Tail) and then Idle >= Quiet then
               Result := Prompted;
               return;
            elsif Tail = Restart_Line and then Idle >= Quiet then
               Result := Restarting;
               return;
            elsif Idle >= Patience then
               return;
            end if;
         else
            Idle := 0;
            for I in 0 .. Got - 1 loop
               pragma Loop_Invariant (Result = No_End);
               pragma Loop_Invariant (if not Cut then Follows (Tail, Text, Last));
               Tail := Tail (Tail'First + 1 .. Tail'Last) & Chunk (I);
               if Last < Max_Text then
                  Last := Last + 1;
                  Text (Last) := Chunk (I);
               else
                  Cut := True;
               end if;
            end loop;
         end if;
      end loop;
   end Exchange;

end MSP.Console;
