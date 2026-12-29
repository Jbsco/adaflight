--  The host's log of chosen pins and of one SPI bus, for checks of drivers
--  that have no model here. The file ADAFLIGHT_PIN_LOG names takes a line
--  per level change and pull resistor of each pin that ADAFLIGHT_PIN_LOG_PINS
--  lists, as C07,C02. Each start of an I2C bus adds a line with its speed in
--  kHz and its pins. A UART's first start adds a line with the pins it uses,
--  and swap where it exchanges them. Each transfer on the SPI bus of number
--  ADAFLIGHT_PIN_LOG_SPI adds one too. A line starts with the image's milliseconds.
with Adaflight.Bytes; use Adaflight.Bytes;
with Adaflight.Pins; use Adaflight.Pins;
with Interfaces;
package Adaflight.Host_Pin_Log is
   procedure Level (P : Pin; High : Boolean);
   procedure Pulled (P : Pin; Up : Boolean);
   procedure I2C_Start (Bus : Positive; Speed_KHz : Positive; SCL, SDA : Pin);
   procedure UART_Start (Number : Positive; TX, RX : Interfaces.Unsigned_8; Swap : Boolean);
   procedure Transfer (Bus : Positive; Tx : Byte_Array);
end Adaflight.Host_Pin_Log;
