--  The clocks the host image stands in for: an STM32F405's, as the board
--  crates read them from their generated package.
package Adaflight.STM32.Clocks is
   Core_Hz : constant := 168_000_000;
   APB1_Hz : constant := 42_000_000;
   APB2_Hz : constant := 84_000_000;
   --  The smallest default of the PID loop's divider of the gyro rate. The
   --  host has room for the loop at the gyro rate.
   PID_Denom_Floor : constant := 1;
   --  Whether bidirectional DShot runs at DShot300 at most and at half an 8 kHz gyro rate.
   Limits_DShot_Telemetry : constant Boolean := True;
   --  Whether the processor selects the source of its clock, which the status reports then.
   Selects_Source : constant Boolean := True;
   --  Whether the MCU has timer 8, which can pace bit-banged DShot ports.
   Has_TIM8 : constant Boolean := True;
end Adaflight.STM32.Clocks;
