package body Adaflight.Step_Times with SPARK_Mode is

   procedure Learn (E : in out Estimate; Run_Us : Interfaces.Unsigned_32) is
      Run : constant Estimate :=
        (if Run_Us >= Max_Us then 32 * Max_Us else 32 * Interfaces.Integer_32 (Run_Us));
   begin
      if Run > E or else Run = Estimate'Last then
         E := Run;
      elsif E > 0 then
         E := E - 1;
      end if;
   end Learn;

end Adaflight.Step_Times;
