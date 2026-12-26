package body Adaflight.Unsent_Bytes with SPARK_Mode is

   procedure Put (S : in out Store; B : Byte) is
   begin
      if S.Count < Size then
         S.Data (S.Count) := B;
         S.Count := S.Count + 1;
      end if;
   end Put;

   procedure Drop (S : in out Store; Taken : Natural) is
   begin
      if Taken > 0 then
         S.Data (0 .. S.Count - Taken - 1) := S.Data (Taken .. S.Count - 1);
         S.Count := S.Count - Taken;
      end if;
   end Drop;

end Adaflight.Unsent_Bytes;
