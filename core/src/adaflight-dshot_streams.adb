package body Adaflight.DShot_Streams with SPARK_Mode is

   procedure Assign
     (Outputs : Output_List; Count : Motor_Total; Burst : Boolean; Streams : out Stream_List; OK : out Boolean)
   is
      Found : Boolean;
      S     : DMA_Stream;
   begin
      Streams := (others => (1, 0, 0));
      OK := False;
      for M in 0 .. Count - 1 loop
         if Burst then
            Found := Has_Update_Stream (Outputs (M).Timer);
            S := (if Found then Update_Stream (Outputs (M).Timer) else (1, 0, 0));
         else
            Timer_Option (Outputs (M).Timer, Outputs (M).Channel, Outputs (M).Option, Found, S);
         end if;
         if not Found
           or else (for some K in 0 .. M - 1 =>
                      Same_Stream (Streams (K), S)
                      and then not (Burst and then Outputs (K).Timer = Outputs (M).Timer))
         then
            return;
         end if;
         Streams (M) := S;
         pragma Loop_Invariant
           (for all I in 0 .. M =>
              (for all J in 0 .. M =>
                 (if I /= J and then Same_Stream (Streams (I), Streams (J))
                  then Burst and then Outputs (I).Timer = Outputs (J).Timer)));
         pragma Loop_Invariant
           (if Burst then
              (for all I in 0 .. M =>
                 Has_Update_Stream (Outputs (I).Timer)
                 and then Streams (I) = Update_Stream (Outputs (I).Timer)));
      end loop;
      OK := True;
   end Assign;

end Adaflight.DShot_Streams;
