--  The pilot's side of the board: the arming logic, the modes and the RC
--  commands over the receiver's channels, as the receiver task's three
--  steps run them, with their settings from the stored configuration.
with Interfaces;
with Adaflight.Arming;
with Adaflight.Attitude;
with Adaflight.Axes;
with Adaflight.Config_Groups;
with Adaflight.Mixer_Init;
with Adaflight.Modes;
with Adaflight.PID_Config;
with Adaflight.PID_Profile;
with Adaflight.RC_Command;
with Adaflight.Wing_Launch;
package Adaflight.STM32.Pilot is
   subtype Time_Us is Interfaces.Unsigned_32;
   --  What the settings read beside the configuration: the sensors detected,
   --  the gyro's sample period with the loop ratio, and a CRSF receiver.
   type Facts is record
      Sensors        : Adaflight.Arming.Sensor_Set;
      Sample_Time_Us : Natural := 125;
      Loop_Ratio     : Positive := 1;
      CRSF           : Boolean := False;
   end record;
   --  The settings from the configuration and the facts, over the selected
   --  profiles, with the maximum rates; the states stay.
   procedure Configure (Config : Adaflight.Config_Groups.Configuration; Runtime_Features : Interfaces.Unsigned_32;
                        F : Facts);
   --  The arming and the modes start over with the settings.
   procedure Init;
   --  The RC commands take the settings: the stick dividers, the throttle
   --  curve and the smoothing, and feedforward starts from zero.
   procedure Reload_RC_Commands;
   --  The mode conditions read again after a message changed them.
   procedure Reload_Modes (Config : Adaflight.Config_Groups.Configuration);
   --  The receiver task's steps over what the board senses and the flight
   --  and auxiliary channels.
   procedure Receiver_Pass
     (Failsafe_Monitoring : Boolean; PID_Sums : Adaflight.Arming.Axis_Sums;
      Channels : Adaflight.RC_Command.Channel_Values; Now_Us : Time_Us; Step : in out Adaflight.Arming.Outputs);
   --  True when a modes pass may try to arm, and so reads readiness inputs.
   function May_Arm return Boolean;
   procedure Modes_Pass
     (Sensed : Adaflight.Arming.Inputs; Ready : Adaflight.Arming.Readiness;
      Channels : Adaflight.RC_Command.Channel_Values; Aux : Adaflight.Modes.Aux_Values; Now_Us : Time_Us;
      Delta_Us : Natural; Step : in out Adaflight.Arming.Outputs);
   --  The update step: the RC commands, turned into the headfree frame of the
   --  attitude in headfree mode, then arming status, which reads readiness
   --  inputs only while disarmed.
   procedure Update_Commands
     (Channels : Adaflight.RC_Command.Channel_Values; Inp : Adaflight.RC_Command.Command_Inputs;
      Att : in out Adaflight.Attitude.State);
   procedure Update_Status
     (Ready : Adaflight.Arming.Readiness; Channels : Adaflight.RC_Command.Channel_Values; Now_Us : Time_Us;
      Step : in out Adaflight.Arming.Outputs);
   --  The receiver's frame rate tracked for the RC command smoothing.
   procedure Update_Refresh_Rate (Now_Us : Time_Us; Receiving : Boolean; Frame_Time_Us : Time_Us);
   --  A disarm a message or the failsafe asks for.
   procedure Disarm
     (Reason : Adaflight.Arming.Disarm_Reason; Now_Us : Time_Us; Step : in out Adaflight.Arming.Outputs);
   --  The failsafe's flight mode, set as the failsafe has it; Changed says it
   --  changed.
   procedure Set_Failsafe_Mode (On : Boolean; Changed : out Boolean);
   --  The PID loop's RC command pass, the yaw command reset before it, and
   --  the arming's controller pass with the runaway check.
   procedure Process_Commands;
   --  The position controller's yaw: whether it holds the yaw and its rate,
   --  which the RC processing takes in the modes the controller serves.
   procedure Set_Autopilot_Yaw (Held : Boolean; Rate_Dps : Float);
   procedure Reset_Yaw;
   procedure Runaway_Check
     (PID_Sums : Adaflight.Arming.Axis_Sums; Gyro_Abs_Dps : Adaflight.Arming.Axis_Rates_Dps;
      Channels : Adaflight.RC_Command.Channel_Values; Now_Us : Time_Us; Step : in out Adaflight.Arming.Outputs);
   type Runtime_View is access constant Adaflight.PID_Config.Runtime;
   type Profile_View is access constant Adaflight.PID_Profile.Profile;
   function Loop_Runtime return Runtime_View;
   function Profile return Profile_View;
   function Mixer_Mode return Adaflight.Mixer_Init.Mixer_Mode;
   function Sticks_Arm return Boolean;
   function Throttle_Raised return Boolean;
   function Crash_Flip_Active return Boolean;
   function Launch_Control_Active return Boolean;
   --  The wing launch's pass over the angle targets the level controller
   --  reads, and the launch's state for the controller and the mixer.
   procedure Launch_Update
     (Inp : Adaflight.Wing_Launch.Inputs; Angle_Roll, Angle_Pitch : in out Adaflight.Wing_Launch.Angle_Deg);
   function Launch return Adaflight.Wing_Launch.Launch;
   function Airmode_Enabled return Boolean;
   function PID_Audio_Present return Boolean;
   --  The RC command's values the controller and the mixer read, the stick
   --  deflections within their ranges.
   subtype Stick_Deflection is Float range -1.0 .. 1.0;
   subtype Stick_Magnitude is Float range 0.0 .. 1.0;
   function Setpoint_Rate (A : Adaflight.Axes.Axis) return Float;
   function Feedforward (A : Adaflight.Axes.Axis) return Float;
   function Deflection (A : Adaflight.Axes.Axis) return Stick_Deflection;
   function Deflection_Abs (A : Adaflight.Axes.Axis) return Stick_Magnitude;
   function Max_Deflection_Abs return Stick_Magnitude;
   function Max_Rate (A : Adaflight.Axes.Axis) return Float;
   function Throttle_Command return Float;
   function Motors_Reversed return Boolean;
   --  Whether the throttle is low, as the virtual current meter reads it.
   function Throttle_Low (Channels : Adaflight.RC_Command.Channel_Values) return Boolean;
   --  The throttle above the minimum check in percent, negative for the
   --  reversed thrust of a 3D switch.
   function Throttle_Percent (Channels : Adaflight.RC_Command.Channel_Values) return Integer;
   --  An arming disable reason the arming logic does not decide itself:
   --  the missing gyro, the failsafe's two, the command line, the MSP and the
   --  reboot request.
   procedure Set_Reason (Reason : Adaflight.Arming.Disable_Reason; On : Boolean);
   --  Pauses or resumes the runaway takeoff check for a configurator.
   procedure Pause_Runaway_Check (Paused : Boolean);
   --  Rescue satellite minimum, arming without a fix, and yaw stick deadband under autopilot.
   procedure Take_Hold_Settings
     (R : Adaflight.Config_Groups.Gps_Rescue_Record; A : Adaflight.Config_Groups.Autopilot_Config_Record);
   --  A box a ground station forces on over the switches, or releases.
   procedure Set_Mode_Override (B : Adaflight.Modes.Box; Enabled : Boolean);
   procedure Clear_Mode_Overrides;
   function Armed return Boolean;
   function Was_Ever_Armed return Boolean;
   --  The time of the last disarm and whether an arming waits, which the
   --  beeper reads.
   function Last_Disarm_Us return Time_Us;
   function Trying_To_Arm return Boolean;
   function Disabled return Adaflight.Arming.Disable_Set;
   function Reason_Active (Reason : Adaflight.Arming.Disable_Reason) return Boolean;
   function Arming_Disabled return Boolean;
   function Flight_Modes return Adaflight.Arming.Mode_Set;
   function Active_Boxes return Adaflight.Modes.Mask;
   function Box_Active (B : Adaflight.Modes.Box) return Boolean;
   --  Whether a box has a mode condition.
   function Box_Configured (B : Adaflight.Modes.Box) return Boolean;
   --  Whether a mode condition asks for the heading hold of a build with one.
   function Heading_Hold_Configured return Boolean;
   function Deflections return Adaflight.Arming.Axis_Deflections;
   --  What the flight log reads: the RC command of a channel, the reason of
   --  the last disarm, and the RC smoothing's running cutoffs and receiver
   --  rate.
   function Command (Ch : Adaflight.RC_Command.Channel) return Float;
   function Last_Disarm_Reason return Adaflight.Arming.Disarm_Reason;
   function Setpoint_Cutoff_Hz return Natural;
   function Throttle_Cutoff_Hz return Natural;
   function RX_Rate_Hz return Float;
   --  The receiver's current frame rate and whether its last interval fell
   --  within the measured limits, as rc_smoothing_info and status report them.
   function Current_RX_Rate_Hz return Float;
   function RX_Rate_Valid return Boolean;
end Adaflight.STM32.Pilot;
