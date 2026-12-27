package body Adaflight.Arming_Beeps with SPARK_Mode is

   procedure Play
     (S : in out Beeper.State; C : Beeper.Settings; Cond : Beeper.Conditions; Requests : Arming.Beeps)
   is
      procedure Request (M : Beeper.Sound) is
      begin
         Beeper.Request (S, C, Cond, M);
      end Request;
   begin
      if Requests.Silenced then
         Beeper.Silence_Beeper (S);
      end if;
      case Requests.Sound is
         when Arming.Silence => null;
         when Arming.Disarm_Tone => Request (Beeper.Disarming);
         when Arming.Arm_Tone => Request (Beeper.Arming);
         when Arming.GPS_Fix_Arm_Tone => Request (Beeper.Arming_GPS_Fix);
         when Arming.GPS_No_Fix_Arm_Tone => Request (Beeper.Arming_GPS_No_Fix);
         when Arming.Rx_Set_Tone => Request (Beeper.Rx_Set);
         when Arming.Acc_Calibration_Tone => Request (Beeper.Acc_Calibration);
         when Arming.Acc_Calibration_Fail_Tone => Request (Beeper.Acc_Calibration_Fail);
         when Arming.Warning_Tones => Beeper.Warning_Beeps (S, C, Cond, Requests.Sound_Count);
         when Arming.Confirmation_Tones => Beeper.Confirmation_Beeps (S, C, Cond, Requests.Sound_Count);
         when Arming.Disarm_Repeat_Tone => Request (Beeper.Disarm_Repeat);
         when Arming.Armed_Tone => Request (Beeper.Armed);
         when Arming.Crash_Flip_Tone => Request (Beeper.Crash_Flip);
      end case;
   end Play;

end Adaflight.Arming_Beeps;
