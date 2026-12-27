--  Plays an arming pass's requests on the beeper. The beeper is silenced
--  first if the pass asked for that, then the pass's sound is requested.
with Adaflight.Arming;
with Adaflight.Beeper;

package Adaflight.Arming_Beeps with SPARK_Mode is

   procedure Play
     (S : in out Beeper.State; C : Beeper.Settings; Cond : Beeper.Conditions; Requests : Arming.Beeps)
     with Global => null;

end Adaflight.Arming_Beeps;
