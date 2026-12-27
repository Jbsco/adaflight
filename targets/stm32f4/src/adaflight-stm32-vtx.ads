--  The video transmitter control of the board: the device the stored
--  configuration names on the UART it names, SmartAudio at 4800 baud with
--  two stop bits, half duplex and push-pull with a pull-down, or Tramp at
--  9600 baud, half duplex and open drain when the configuration asks for
--  it, the port taken when the receiver and the GPS do not hold it; the
--  core's control layer started over the running table, run as the VTX
--  task with the bytes the device sent and its frames queued on the port,
--  the channel switches applied after the mode pass, and the readings the
--  MSP replies take.
with Interfaces;
with Adaflight.Arming;
with Adaflight.Config_Groups;
with Adaflight.LED_Strip;
with Adaflight.Modes;
with Adaflight.MSP_VTX_In;
with Adaflight.MSP_VTX_Status_Out;
with Adaflight.SmartAudio;
with Adaflight.STM32.USART;
with Adaflight.VTX;
with Adaflight.VTX_MSP;
with Adaflight.VTX_Table;
package Adaflight.STM32.VTX is
   --  The device and its port from the configuration, then the control
   --  layer's start; Save asks for the configuration to be stored when the
   --  start changed a setting, which it wrote back.
   procedure Init (C : in out Adaflight.Config_Groups.Configuration; Save : out Boolean);
   --  The running table read again from the configuration, which a save does after a message changed the table.
   procedure Reload_Table (C : Adaflight.Config_Groups.Configuration);
   --  Whether the transmitter holds a UART, and the serial function it opened
   --  that one for.
   function Holds (N : Adaflight.STM32.USART.Number) return Boolean;
   function Port_Function return Interfaces.Unsigned_32;
   --  The VTX task: the stored settings, the inputs and the device's bytes
   --  into the control layer, its frames out, and the settings it changed
   --  written back; Save asks for the configuration to be stored. The MSP
   --  descriptors are the serial MSP port's on the transmitter's UART and
   --  the telemetry link's, for the MSP driver's debug values.
   procedure Run
     (C                    : in out Adaflight.Config_Groups.Configuration;
      Now_Ms               : Interfaces.Unsigned_32;
      Now_Us               : Interfaces.Unsigned_32;
      Cli_Mode             : Boolean;
      Serial_Descriptor    : Interfaces.Integer_16;
      Telemetry_Descriptor : Interfaces.Integer_16;
      Save                 : out Boolean);
   --  The channel switches after the mode pass.
   procedure Switches
     (C : in out Adaflight.Config_Groups.Configuration; Aux : Adaflight.Modes.Aux_Values; Armed : Boolean);
   --  A stick command's step of the band or the channel.
   procedure Step
     (C : in out Adaflight.Config_Groups.Configuration; Command : Adaflight.Arming.VTX_Command; Armed : Boolean);
   --  A pit mode an MSP write asks for.
   procedure Set_Pit_Mode (Value : Interfaces.Unsigned_8);
   --  A VTX control word a Spektrum or SRXL2 receiver reports, for the next
   --  VTX control pass.
   procedure Offer_Spektrum_Control (Word : Interfaces.Unsigned_32);
   --  An MSP transmitter's port: whether one runs, and its UART.
   function MSP_Running return Boolean;
   --  Whether the MSP transmitter shares the CRSF receiver's port, so its
   --  frames go over the CRSF link.
   function MSP_On_CRSF return Boolean;
   function MSP_Port return Adaflight.STM32.USART.Number;
   --  A VTX configuration read or write came over the MSP transmitter's
   --  link: its MSP port or the receiver's MSP tunnel.
   procedure MSP_Link_Ready;
   --  The configuration frame the MSP transmitter asked to push, taken once.
   procedure Take_MSP_Frame (Frame : out Adaflight.VTX_MSP.Config_Frame; Pending : out Boolean);
   --  The readings of the MSP replies and writes.
   function Device return Adaflight.MSP_VTX_In.Device;
   function Table return Adaflight.VTX_Table.Table;
   function Status return Adaflight.MSP_VTX_Status_Out.Snapshot;
   --  The control layer's state and the running table for the menu's pages,
   --  and that state back with what the pages changed.
   procedure Read_State (State : out Adaflight.VTX.State; Running : out Adaflight.VTX_Table.Table);
   procedure Write_State (State : Adaflight.VTX.State);
   procedure Peripheral (Present, Pit_Mode, Ready : out Boolean; Type_Code : out Interfaces.Unsigned_8);
   --  The power levels in dBm and milliwatts the device reports, none
   --  without levels.
   procedure Power_Levels
     (Count : out Natural; Levels, Powers : out Adaflight.SmartAudio.Level_Values);
   --  What the OSD's channel element reads: whether a transmitter is
   --  present, its status word with the pit mode in bit 0 and a Tramp race
   --  lock in bit 1 when the device answers, and its power index when the
   --  device knows it.
   procedure OSD_Readings
     (Present, Status_Known : out Boolean; Status : out Interfaces.Unsigned_8; Power_Known : out Boolean;
      Power_Index : out Interfaces.Unsigned_8);
   --  Transmitter readings for the LED strip, with the stored settings'
   --  frequency.
   function Strip_Readings (C : Adaflight.Config_Groups.Configuration) return Adaflight.LED_Strip.Transmitter;
end Adaflight.STM32.VTX;
