--  The PID controller's debug values as the reference records them: the TPA
--  factor and wing speed terms, the anti-gravity throttle derivative and
--  boosts, the level modes' targets, errors and angles, roll's I term relax,
--  the landing check's inputs, the wing's S terms, attenuations and
--  setpoints, the D term's raw deltas and values before TPA, and the debug
--  axis's D max factors.
with Adaflight.Axes;
with Adaflight.Debug;
with Adaflight.PID_Config;
with Adaflight.PID_Controller;

package Adaflight.PID_Debug with SPARK_Mode is
   use type Debug.State;

   --  Whether a mode shows values of the controller.
   function Shows_Controller (M : Debug.Mode) return Boolean is
     (M in Debug.TPA | Debug.Anti_Gravity | Debug.Angle_Mode | Debug.Angle_Target | Debug.Current_Angle | Debug.Chirp
         | Debug.Acro_Trainer | Debug.ITerm_Relax | Debug.EZ_Landing | Debug.S_Term | Debug.SPA | Debug.Wing_Setpoint
         | Debug.D_LPF | Debug.D_Max);

   --  After one controller loop with the inputs it took, and the debug axis.
   procedure Record_Loop
     (D : in out Debug.State; S : PID_Controller.State; R : PID_Config.Runtime; Inp : PID_Controller.Inputs;
      Debug_Axis : Axes.Axis)
     with Post => (if not Shows_Controller (Debug.Selected_Mode (D'Old)) then D = D'Old);

end Adaflight.PID_Debug;
