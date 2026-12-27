--  A learned run time for one step of a task. A longer run raises it at
--  once, and every other run lowers it by a 32nd of a microsecond. A task
--  gives its next step's time to the scheduler.
with Interfaces;

package Adaflight.Step_Times with SPARK_Mode, Pure is
   use type Interfaces.Integer_32;
   use type Interfaces.Unsigned_32;

   Max_Us : constant := 2 ** 20;

   --  In 32nds of a microsecond.
   subtype Estimate is Interfaces.Integer_32 range 0 .. 32 * Max_Us;

   --  A run longer than Max_Us counts as Max_Us.
   procedure Learn (E : in out Estimate; Run_Us : Interfaces.Unsigned_32)
     with Global => null,
          Post   => (if Run_Us >= Max_Us then E = 32 * Max_Us
                     elsif 32 * Interfaces.Integer_32 (Run_Us) > E'Old then E = 32 * Interfaces.Integer_32 (Run_Us)
                     else E = Interfaces.Integer_32'Max (0, E'Old - 1));

   --  Whole microseconds, rounded up.
   function Next_Run_Us (E : Estimate) return Interfaces.Integer_32 is ((E + 31) / 32)
     with Global => null;

end Adaflight.Step_Times;
