--  An I2C bus's two pins outside a transfer: a bus freed from a device that
--  still sends, and interrupts off for a change of pin modes, since the motor
--  interrupt changes other pins of the same port.
private package Adaflight.STM32.I2C.Lines is
   function Mask_Interrupts return Interfaces.Unsigned_32;
   procedure Restore_Interrupts (Mask : Interfaces.Unsigned_32);
   --  Nine clocks for a device that still sends a byte, each one after the
   --  device lets the clock rise, then a stop. A clock kept low ends it. The
   --  pins stay outputs in open drain.
   procedure Free_Bus (SCL, SDA : Adaflight.Pins.Pin);
end Adaflight.STM32.I2C.Lines;
