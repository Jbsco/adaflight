--  The control loop on the board: the rate controller, the mixer and the
--  servo mixer with their settings from the stored configuration, run as the
--  PID loop pass over the units in the task's order, with the mix written to
--  the motors and the servos.
with Interfaces;
with Adaflight.Arming;
with Adaflight.Axes;
with Adaflight.Config_Groups;
with Adaflight.Mixer;
with Adaflight.MSP_Motor_In;
with Adaflight.PID_Controller;
with Adaflight.RC_Command;
with Adaflight.Servo_Mixer;
with Adaflight.Wing_Launch;
package Adaflight.STM32.Control is
   --  Parts of the loop that start over with changed settings: the RC
   --  commands with the throttle curve and feedforward, the chirp series,
   --  the controller's filters, and the RPM limiter.
   type Loop_Parts is record
      RC_Commands  : Boolean := False;
      Chirp_Series : Boolean := False;
      Filters      : Boolean := False;
      RPM_Limiter  : Boolean := False;
   end record;
   Every_Part : constant Loop_Parts := (others => True);
   --  The settings from the configuration over the pilot's selected
   --  profiles. The controller and the mixer keep their states, except for
   --  the parts named.
   procedure Reload (Config : Adaflight.Config_Groups.Configuration; Runtime_Features : Interfaces.Unsigned_32;
                     Again : Loop_Parts; Battery_Voltage : Interfaces.Unsigned_16);
   --  The servo mixer's setup over the configuration and the build's
   --  features with the receiver's channel count at the PID loop's period in
   --  microseconds, then the servo outputs when the mixer drives servos.
   procedure Init_Servos
     (Config : Adaflight.Config_Groups.Configuration; Runtime_Features : Interfaces.Unsigned_32;
      Channel_Count : Natural; Loop_Time_Us : Positive);
   --  The servo mixer's settings the configuration changes while it runs:
   --  the servo parameters, the tricopter's unarmed servo, the first channel
   --  forwarded, the lowpass cutoff, the mixed tilt and the receiver's middle
   --  and aux channel count.
   procedure Set_Servo_Config (Config : Adaflight.Config_Groups.Configuration);
   --  The custom servo rules as the servo mixer's rules, which an MSP servo
   --  rule write asks for.
   procedure Load_Servo_Rules (Rules : Adaflight.Config_Groups.Servo_Mixer_Record_List_16);
   --  Whether the mixer drives servos, and a servo's value, which the MSP
   --  servo reply and the flight log read.
   function Uses_Servos return Boolean;
   function Servo (Index : Adaflight.Servo_Mixer.Servo_Index) return Interfaces.Integer_16;
   --  The values the motors take while disarmed, which the motor test of the
   --  MSP and the command line sets: all of them back to the disarm output,
   --  each motor of the mix from a request, one motor or every motor of the
   --  mix, and whether the motors run, armed or under the test.
   procedure Reset_Disarmed;
   procedure Set_Disarmed (Values : Adaflight.MSP_Motor_In.Motor_Values);
   procedure Set_Disarmed_Motor (Index : Natural; Value : Float);
   procedure Set_Disarmed_All (Value : Float);
   function Motors_Running return Boolean;
   --  Every motor of the mix at the disarm output, written to the motors,
   --  then a 50 ms wait for the timers and ESCs, which a reboot from the
   --  menus does first.
   procedure Stop_Motors;
   --  The RPM limiter's reset when a battery connects and at arming.
   procedure Reset_RPM_Limiter (Battery_Voltage : Interfaces.Unsigned_16);
   --  The I terms' reset at a launch control trigger, and the modelled
   --  airspeed's when a wing arms.
   procedure Reset_Iterm;
   procedure Reset_TPA_Speed;
   --  The mixer's throttle, which the virtual current meter reads.
   function Throttle return Float;
   --  What the arming's receiver pass asked of the controller: the
   --  stabilisation state and the zero throttle I term reset, kept until the
   --  next receiver pass.
   procedure Set_Stabilisation (Enabled : Boolean; Iterm_Reset : Boolean);
   --  What the arming's modes pass asked: the anti-gravity state.
   procedure Set_Anti_Gravity (Enabled : Boolean);
   --  Whether anti gravity raises the I term enough for the OSD to show it.
   function Anti_Gravity_Active return Boolean;

   --  The acro trainer on or off, and its limits cleared at arming.
   procedure Set_Acro_Trainer (Enabled : Boolean);
   procedure Acro_Trainer_Init;

   --  The chirp series as the OSD reads it: one sweep finished, its axis,
   --  the repeats asked for and the one running, and the series finished.
   function Chirp_Finished return Boolean;
   function Chirp_Axis return Natural;
   function Chirp_Repeat_Total return Natural;
   function Chirp_Repeat_Current return Natural;
   function Chirp_Series_Finished return Boolean;
   --  The next pass's inputs. The flight writes what the board senses, and
   --  the pass writes what it reads from pilot, motors and mixer. The mixer
   --  reads Next too, after the controller. Next_Launch is for a wing build.
   Next        : Adaflight.PID_Controller.Inputs;
   Next_Mix    : Adaflight.Mixer.Inputs;
   Next_Launch : Adaflight.Wing_Launch.Inputs;
   --  What the runaway check asked on the last pass, which only a disarm
   --  writes.
   Step : Adaflight.Arming.Outputs;
   Step_Written : Boolean := False;
   --  Set after anything that can change what a pass reads from other tasks.
   --  While it is False, a pass keeps its earlier values.
   Inputs_Changed : Boolean := True;
   --  Receiver channels and conditions of each pass from here on.
   procedure Set_Conditions
     (Channels : Adaflight.RC_Command.Channel_Values; Resets_Yaw, Log_Device, CLI_Open, PID_Audio : Boolean);
   --  One PID loop pass over Next: the yaw reset when the sticks ask for
   --  it, the RC command, the controller with the runaway check, the mix,
   --  and the servos when the mixer drives them, with the flight log and
   --  the PID audio as the pass's conditions name them.
   procedure Pass;
   --  Whether the mixer's throttle step changed on the last pass, which
   --  moves the gyro's dynamic lowpass, and the throttle it moved to.
   function Throttle_Step_Changed return Boolean;
   function Throttle_Step return Float;
   function Motors return Adaflight.Mixer.Motor_Outputs;
   function Motor_Count return Natural;
   --  What the flight log reads: the controller's terms and its last
   --  setpoint per axis, and the mixer's motor output range.
   function Terms (A : Adaflight.Axes.Axis) return Adaflight.PID_Controller.Terms;
   function Previous_Setpoint (A : Adaflight.Axes.Axis) return Float;
   function Output_Low return Float;
   function Disarm_Output return Float;
   function Output_High return Float;
   --  Whether the controller's crash recovery runs, which the failsafe reads.
   function Crash_Recovery_Active return Boolean;
   --  Whether that recovery sounds the beeper.
   function Crash_Beep return Boolean;
   function PID_Sums return Adaflight.Arming.Axis_Sums;
   --  The last pass's controller, motor update and subprocess times, and
   --  the motor update interval, in microseconds, for the debug values.
   function Controller_Us return Interfaces.Unsigned_32;
   function Motor_Us return Interfaces.Unsigned_32;
   function Subprocess_Us return Interfaces.Unsigned_32;
   function Motor_Interval_Us return Interfaces.Unsigned_32;

end Adaflight.STM32.Control;
