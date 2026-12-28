with Adaflight.GPS_Debug;
with Adaflight.STM32.Debug_Values;
with Adaflight.Bytes; use Adaflight.Bytes;
with Adaflight.Config_Fix;
with Adaflight.Config_Runtime;
with Adaflight.STM32.MCU;
with Adaflight.STM32.RTC;
with Adaflight.STM32.Status_LED;
with Adaflight.STM32.Time;
package body Adaflight.STM32.GPS is
   use type Adaflight.STM32.USART.Number;
   use type Interfaces.Unsigned_32;
   package SFM renames Adaflight.Serial_Feature_Map;
   package USART renames Adaflight.STM32.USART;

   Port_Ids : constant array (USART.Number) of SFM.Port_Id :=
     (USART.UART1 => 51, USART.UART2 => 52, USART.UART3 => 53, USART.UART4 => 54, USART.UART5 => 55, USART.UART6 => 56,
      USART.Soft1 => 30, USART.Soft2 => 31);

   Open     : Boolean := False;
   Feature_On : Boolean := False;
   Which    : USART.Number := USART.UART4;
   Port     : USART.Port;
   Link     : Adaflight.GPS_Link.Link;
   Rx       : Adaflight.GPS_Frames.Receiver;
   Settings : Adaflight.GPS_Link.Settings;
   Solution_At : Interfaces.Unsigned_32 := 0;
   Input    : Byte_Array (0 .. 255);

   function Baud_Index_Of (B : Adaflight.GPS_Link.Baud_Rate) return SFM.Baud_Index is
     (case B is
         when Adaflight.GPS_Link.B_9600   => 1,
         when Adaflight.GPS_Link.B_19200  => 2,
         when Adaflight.GPS_Link.B_38400  => 3,
         when Adaflight.GPS_Link.B_57600  => 4,
         when Adaflight.GPS_Link.B_115200 => 5,
         when Adaflight.GPS_Link.B_230400 => 6);

   procedure Init
     (Config : Adaflight.Config_Groups.Configuration; Runtime_Features : Interfaces.Unsigned_32;
      Now_Ms : Interfaces.Unsigned_32)
   is
      Assigned : constant SFM.Assignments := Adaflight.Config_Fix.Serial_Assignments (Config);
   begin
      Open := False;
      Feature_On := (Runtime_Features and Adaflight.Config_Fix.Feature_GPS) /= 0;
      if Feature_On then
         for N of USART.Present_Set loop
            if (SFM.Function_Mask (Adaflight.Config_Fix.Serial_Options, Assigned, Port_Ids (N))
                and SFM.Function_GPS) /= 0
            then
               Which := N;
               Open := True;
               exit;
            end if;
         end loop;
      end if;
      Settings := Adaflight.Config_Runtime.GPS_Link_Settings_Of (Config.Gps_Config, Config.Gps_Rescue_Config, Open);
      Rx := (others => <>);
      Adaflight.GPS_Link.Init (Link, Rx, Settings, Now_Ms, Port_Opened => Open);
      if Open then
         Port.Which := Which;
         USART.Init (Which, Positive (Adaflight.GPS_Link.Rate_Of (Link.Port_Baud)));
         if not USART.Current (Which).Started then
            Adaflight.GPS_Link.Init (Link, Rx, Settings, Now_Ms, Port_Opened => False);
         end if;
      end if;
   end Init;

   procedure Take_Home_Settings (Min_Sats : Interfaces.Unsigned_8; Set_Home_Once : Boolean) is
   begin
      Settings.Min_Sats := Interfaces.Unsigned_8'Max (5, Interfaces.Unsigned_8'Min (50, Min_Sats));
      Settings.Set_Home_Once := Set_Home_Once;
   end Take_Home_Settings;

   --  The feature with a port, or with a provider that needs none.
   function Enabled return Boolean is
     (Feature_On and then (Open or else Settings.Source in Adaflight.GPS_Link.MSP | Adaflight.GPS_Link.Virtual));

   function Holds (N : USART.Number) return Boolean is (Open and then N = Which);

   --  The bytes a link call asks to send, to the module's port.
   procedure Send (Tx : Adaflight.GPS_Link.Transmission) is
   begin
      if Open and then Tx.Length > 0 then
         declare
            Out_Bytes : Byte_Array (0 .. Tx.Length - 1);
         begin
            for I in Out_Bytes'Range loop
               Out_Bytes (I) := Tx.Data (I);
            end loop;
            USART.Put (Port, Out_Bytes);
         end;
      end if;
   end Send;

   procedure Run (Now_Ms, Now_Us : Interfaces.Unsigned_32; Armed : Boolean; R : out Report) is
      use type Adaflight.GPS_Link.Provider;
      Count    : Natural := 0;
      E        : Adaflight.GPS_Link.Events;
      Has_Time : Boolean;
   begin
      R := (others => <>);
      if not Open and then Settings.Source in Adaflight.GPS_Link.NMEA | Adaflight.GPS_Link.UBlox then
         return;
      end if;
      if Open then
         USART.Take (Which, Input, Count);
      end if;
      if Settings.Source = Adaflight.GPS_Link.Virtual then
         declare
            Fresh : Boolean;
            Fix   : Adaflight.STM32.MCU.Simulator_Fix;
         begin
            Adaflight.STM32.MCU.Simulator_GPS (Fresh, Fix);
            if Fresh then
               Adaflight.GPS_Link.Offer_Virtual
                 (Link, Fix.Lat, Fix.Lon, Fix.Alt_Cm, Fix.Ground_Speed, Fix.Speed_3D, Fix.Course, Fix.Vel_North,
                  Fix.Vel_East, Fix.Vel_Down);
            end if;
         end;
      end if;
      Has_Time := Adaflight.STM32.RTC.Has_Time;
      Adaflight.GPS_Link.Update
        (Link, Rx, Settings, Now_Ms, Now_Us, Input (0 .. Count - 1),
         Tx_Empty => not Open or else USART.Transmit_Empty (Which), Armed => Armed,
         Clock_Has_Time => Has_Time, E => E);
      Adaflight.GPS_Debug.Record_Update
        (Adaflight.STM32.Debug_Values.State, Link, Rx,
         Natural (Unsigned_32'Min (Adaflight.STM32.Time.Micros - Now_Us, 65_535)));
      if E.Indicator then
         Adaflight.STM32.Status_LED.Toggle (1);
      end if;
      if E.Clock.Set then
         Adaflight.STM32.RTC.Set_Date
           ((Year => E.Clock.Year, Month => E.Clock.Month, Day => E.Clock.Day, Hours => E.Clock.Hours,
             Minutes => E.Clock.Minutes, Seconds => E.Clock.Seconds, Millis => E.Clock.Millis));
      end if;
      Send (E.Tx);
      if E.Baud_Changed and then Open then
         USART.Init (Which, Positive (Adaflight.GPS_Link.Rate_Of (E.New_Baud)));
      end if;
      if E.Solutions > 0 then
         Solution_At := Now_Ms;
      end if;
      R := (Ready_Beep => E.Ready_Beep, Rate => E.Rate, Solutions => E.Solutions);
   end Run;

   procedure Reset_Home is
      Tx : Adaflight.GPS_Link.Transmission;
   begin
      Adaflight.GPS_Link.Reset_Home (Link, Rx, Settings, Tx);
      Send (Tx);
   end Reset_Home;

   procedure Set_Home (Lat, Lon, Alt_Cm : Interfaces.Integer_32) is
   begin
      Link.Home := (Lat => Lat, Lon => Lon, Alt_Cm => Alt_Cm);
      Link.Fix_Home := True;
   end Set_Home;

   procedure Offer (S : Adaflight.MSP_Runtime_In.GPS_Solution; Sensor : Boolean) is
   begin
      if Sensor then
         Adaflight.GPS_Link.Offer_Sensor_Solution
           (Link, Rx, S.Time_Ms, S.Fix, S.Satellites, S.H_Accuracy, S.V_Accuracy, S.S_Accuracy, S.PDOP, S.Latitude,
            S.Longitude, S.Altitude_Cm, S.Ground_Speed, S.Ground_Course);
      else
         Adaflight.GPS_Link.Offer_Solution
           (Link, Rx, S.Fix, S.Satellites, S.Latitude, S.Longitude, S.Altitude_Cm, S.Ground_Speed);
      end if;
   end Offer;

   function Current return Readings is
     ((Present             => Link.Sensor_Present,
       Fix                 => Rx.Fix,
       Fix_Home            => Link.Fix_Home,
       Fix_Ever            => Rx.Fix_Ever,
       Healthy             => Adaflight.GPS_Link.Healthy (Link),
       Satellites          => Rx.Sol.Num_Sat,
       Latitude            => Rx.Sol.Llh.Lat,
       Longitude           => Rx.Sol.Llh.Lon,
       Altitude_Cm         => Rx.Sol.Llh.Alt_Cm,
       Ground_Speed        => Rx.Sol.Ground_Speed,
       Speed_3D            => Rx.Sol.Speed_3d,
       Ground_Course       => Rx.Sol.Ground_Course,
       Velocity            => Rx.Sol.Velned,
       PDOP                => Rx.Sol.Dop.Pdop,
       HDOP                => Rx.Sol.Dop.Hdop,
       VDOP                => Rx.Sol.Dop.Vdop,
       Distance_To_Home_M  => Link.Distance_To_Home_M,
       Distance_To_Home_Cm => Link.Distance_To_Home_Cm,
       Direction_To_Home   => Link.Direction_To_Home,
       Distance_Flown_Cm   => Link.Distance_Flown_Cm,
       Time_Ms             => Rx.Sol.Time,
       Solution_Ms         => Solution_At,
       Use_3D_Speed        => Settings.Use_3D_Speed,
       Home                => Link.Home,
       In_View             => Rx.Num_Channels,
       Tick                => Link.Tick,
       Stamp               => Link.Stamp,
       Rate_Hz             => Link.Data_Frequency_Hz,
       Cos_Lat             => Link.Cos_Lat,
       Accuracy            => Rx.Sol.Acc));

   function Has_Fix return Boolean is (Rx.Fix);

   function Sensor_Present return Boolean is (Link.Sensor_Present);

   function Satellites return Interfaces.Unsigned_8 is (Rx.Sol.Num_Sat);

   function Solution_Ms return Interfaces.Unsigned_32 is (Solution_At);

   function Speed_3D_M_S return Float is (if Rx.Fix then Float (Rx.Sol.Speed_3d) / 100.0 else 0.0);

   function Link_State return Adaflight.GPS_Link.Link_State is (Link.State);

   function Platform return Adaflight.GPS_Frames.Platform is (Rx.UBX.Version);

   function Port_Baud return SFM.Baud_Index is (if Open then Baud_Index_Of (Link.Port_Baud) else SFM.Baud_Auto);

   function Satellite (I : Adaflight.GPS_Frames.Satellite_Index) return Adaflight.GPS_Frames.Satellite is
     (Rx.Sats (I));

   function Link_Trace return Link_Record is
     ((Trace => Rx.Trace, Timeouts => Link.Timeouts, Interval_Ms => Rx.Sol.Nav_Interval_Ms));

   function Time return Adaflight.GPS_Frames.Date_Time is (Rx.Sol.Utc);
end Adaflight.STM32.GPS;
