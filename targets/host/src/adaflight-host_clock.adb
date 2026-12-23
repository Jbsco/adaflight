with Ada.Real_Time;
package body Adaflight.Host_Clock is
   use type Ada.Real_Time.Time;
   use type Interfaces.Unsigned_64;
   subtype Unsigned_64 is Interfaces.Unsigned_64;

   Epoch : constant Ada.Real_Time.Time := Ada.Real_Time.Clock;

   function Real_Ns return Unsigned_64 is
     (Unsigned_64 (Long_Float (Ada.Real_Time.To_Duration (Ada.Real_Time.Clock - Epoch)) * 1.0e9));

   --  The scaled time is a base plus the real time since that base at the
   --  rate. A rate above one ends at its step, which it covers over the
   --  real time Span. A rate change rebases, so the tasks that read the
   --  clock share one consistent set and keep no state of their own.
   protected Scaled is
      function Elapsed_Ns return Unsigned_64;
      function Real_Wait_Ns (Scaled_Ns : Unsigned_64) return Unsigned_64;
      procedure Set_Rate (New_Rate : Long_Float; Step_Ns : Unsigned_64);
   private
      Base_Out  : Unsigned_64 := 0;
      Base_Real : Unsigned_64 := 0;
      Rate      : Long_Float := 1.0;
      Step      : Unsigned_64 := 0;
      Span      : Unsigned_64 := 0;
   end Scaled;

   protected body Scaled is
      function Since_Base return Unsigned_64 is
         Now : constant Unsigned_64 := Real_Ns;
      begin
         return (if Now > Base_Real then Now - Base_Real else 0);
      end Since_Base;

      function Covered (Real : Unsigned_64) return Unsigned_64 is
        (if Rate > 1.0 and then Real >= Span then Step + (Real - Span) else Unsigned_64 (Long_Float (Real) * Rate));

      function Elapsed_Ns return Unsigned_64 is (Base_Out + Covered (Since_Base));

      function Real_Wait_Ns (Scaled_Ns : Unsigned_64) return Unsigned_64 is
         Real  : constant Unsigned_64 := Since_Base;
         After : constant Unsigned_64 := Covered (Real) + Scaled_Ns;
      begin
         if Rate > 1.0 and then After >= Step then
            return (if Real >= Span then Scaled_Ns else (Span - Real) + (After - Step));
         end if;
         return Unsigned_64 (Long_Float'Min (Long_Float (Scaled_Ns) / Rate, 1.0e18));
      end Real_Wait_Ns;

      procedure Set_Rate (New_Rate : Long_Float; Step_Ns : Unsigned_64) is
      begin
         if New_Rate > 0.0 then
            declare
               Real : constant Unsigned_64 := Since_Base;
            begin
               Base_Out := Base_Out + Covered (Real);
               Base_Real := Base_Real + Real;
            end;
            Rate := New_Rate;
            Step := Step_Ns;
            Span := (if New_Rate > 1.0 then Unsigned_64 (Long_Float (Step_Ns) / New_Rate) else 0);
         end if;
      end Set_Rate;
   end Scaled;

   procedure Set_Rate (Rate : Long_Float; Step_Ns : Unsigned_64) is
   begin
      Scaled.Set_Rate (Rate, Step_Ns);
   end Set_Rate;

   function Elapsed_Ns return Unsigned_64 is (Scaled.Elapsed_Ns);

   function Real_Wait_Ns (Scaled_Ns : Unsigned_64) return Unsigned_64 is (Scaled.Real_Wait_Ns (Scaled_Ns));
end Adaflight.Host_Clock;
