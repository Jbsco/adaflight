--  What a gyro calibration's end depends on beside the gyro filters' own
--  state: the arming reasons that decide its beep.
with Adaflight.Arming;

package Adaflight.Gyro_Calibration_End with SPARK_Mode is

   use type Arming.Disable_Reason;

   --  Whether a gyro calibration that ends sounds its beep: every one until
   --  the first arming calibration was started, and after that only while no
   --  reason but Calibrating blocks arming.
   function Beeps (First_Arm_Started : Boolean; Disabled : Arming.Disable_Set) return Boolean is
     (not First_Arm_Started
      or else (for all R in Arming.Disable_Reason => R = Arming.Calibrating or else not Disabled (R)));

end Adaflight.Gyro_Calibration_End;
