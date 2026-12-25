--  The LED strip, painted and converted in short steps. The status profile
--  paints each LED from its configured function, then runs each overlay
--  layer on its own timer. The race and beacon profiles paint the whole
--  strip one color. A conversion then scales each LED by the brightness
--  and turns it into red, green and blue for the driver.
with Interfaces;
with Adaflight.Color;
with Adaflight.Config_Groups;

package Adaflight.LED_Strip with SPARK_Mode is
   use type Interfaces.Unsigned_8;
   use type Interfaces.Unsigned_16;
   use type Interfaces.Unsigned_32;
   use type Interfaces.Integer_32;

   subtype Unsigned_8 is Interfaces.Unsigned_8;
   subtype Unsigned_16 is Interfaces.Unsigned_16;
   subtype Unsigned_32 is Interfaces.Unsigned_32;
   subtype Integer_32 is Interfaces.Integer_32;
   subtype HSV is Adaflight.Color.HSV;
   subtype RGB is Adaflight.Color.RGB;
   use type Adaflight.Color.HSV;

   Max_Leds : constant := 32;
   subtype Led_Index is Natural range 0 .. Max_Leds - 1;
   subtype Led_Count is Natural range 0 .. Max_Leds;

   Color_Count : constant := 16;
   subtype Color_Index is Natural range 0 .. Color_Count - 1;
   subtype Named_Color is Natural range 0 .. 13;

   type Mode_Id is (Orientation, Headfree_Mode, Horizon_Mode, Angle_Mode, Mag_Mode, Baro_Mode);
   type Direction_Id is (North, East, South, West, Up, Down);

   type Special_Id is (Disarmed, Armed_Color, Animation, Background, Blink_Background, GPS_No_Sats, GPS_No_Lock,
                       GPS_Locked);

   type Profile is (Race, Beacon, Status);

   subtype Brightness_Percent is Unsigned_8 range 0 .. 100;
   subtype Channel_Index is Natural range 0 .. 17;

   --  The stored settings, read in place. A value outside its range is clamped
   --  to it.
   subtype Strip_Config is Config_Groups.Led_Strip_Config_Record;
   subtype Status_Config is Config_Groups.Led_Strip_Status_Mode_Config_Record;

   function Profile_Of (C : Strip_Config) return Profile is
     (case C.Ledstrip_Profile is when 0 => Race, when 1 => Beacon, when others => Status);
   function Aux_Channel_Of (M : Status_Config) return Channel_Index is
     (Natural'Min (Natural (M.Ledstrip_Aux_Channel), Channel_Index'Last));
   function Brightness_Of (C : Strip_Config) return Brightness_Percent is
     (Unsigned_8'Min (C.Ledstrip_Brightness, Brightness_Percent'Last));

   type Battery_State is (OK, Warning, Critical, Not_Present, Init_State);

   subtype Stick is Float range -2000.0 .. 2000.0;
   subtype Pulse is Float range 0.0 .. 4000.0;
   subtype Height_Cm is Integer_32 range -10_000_000 .. 10_000_000;

   --  Readings of a video transmitter: band and channel, each 255 if
   --  unknown, frequency, power index and pit mode. Selected is the stored
   --  settings' frequency.
   type Transmitter is record
      Present     : Boolean := False;
      Band        : Unsigned_8 := 255;
      Channel     : Unsigned_8 := 255;
      Frequency   : Unsigned_16 := 0;
      Power_Known : Boolean := False;
      Power       : Unsigned_8 := 0;
      Pit_Known   : Boolean := False;
      Pit         : Boolean := False;
      Selected    : Unsigned_16 := 0;
   end record;

   type Inputs is record
      Now_Ms          : Unsigned_32 := 0;
      Beeper_Box      : Boolean := False;
      Armed           : Boolean := False;
      Arming_Disabled : Boolean := False;
      Failsafe        : Boolean := False;
      Crash_Flip      : Boolean := False;
      Beeper_On       : Boolean := False;
      Headfree        : Boolean := False;
      Mag             : Boolean := False;
      Horizon         : Boolean := False;
      Angle           : Boolean := False;
      Battery         : Battery_State := OK;
      Voltage_Meter   : Boolean := False;
      Battery_Percent : Unsigned_8 := 0;
      Rssi_Percent    : Unsigned_8 := 0;
      Rx_Signal       : Boolean := False;
      GPS_Present     : Boolean := False;
      Fix             : Boolean := False;
      Num_Sat         : Unsigned_8 := 0;
      Min_Sats        : Unsigned_8 := 8;
      Altitude_Cm     : Height_Cm := 0;
      Roll_Command    : Stick := 0.0;
      Pitch_Command   : Stick := 0.0;
      Aux             : Pulse := 1500.0;
      Throttle        : Pulse := 1000.0;
      VTX             : Transmitter;
   end record;

   type Timer_Id is (Tim_Rainbow, Tim_Blink, Tim_Larson, Tim_Ring, Tim_Indicator, Tim_Vtx, Tim_Gps, Tim_Battery,
                     Tim_Rssi, Tim_Warning);
   type Timers is array (Timer_Id) of Unsigned_32;
   type Timer_Set is array (Timer_Id) of Boolean;

   type Led_Colors is array (Led_Index) of HSV;

   subtype Grid_Bound is Integer range -1 .. 16;
   subtype Larson_Position is Integer range -2 .. Max_Leds + 1;
   subtype Larson_Step is Integer range -1 .. 1;
   subtype Sequence_Length is Positive range 1 .. Max_Leds;
   subtype VTX_Show_Count is Natural range 0 .. 15;

   --  The layout derived from the configuration: the LEDs in use, the
   --  rings and scanners, the grid halves, the timers no overlay needs,
   --  and the bar lengths.
   type Layout is record
      Count           : Led_Count := 0;
      Ring            : Led_Count := 0;
      Larson          : Led_Count := 0;
      Ring_Seq_Len    : Sequence_Length := 6;
      Highest_Y_North : Grid_Bound := 0;
      Lowest_Y_South  : Grid_Bound := 0;
      Highest_X_West  : Grid_Bound := 0;
      Lowest_X_East   : Grid_Bound := 0;
      Disabled        : Timer_Set := (others => False);
      GPS_Bars        : Led_Count := 0;
      Battery_Bars    : Led_Count := 0;
   end record;

   --  Where an update stands: waiting for a timer or a change, painting the
   --  fixed layers LED by LED, painting layer by layer, or converting LED
   --  by LED.
   type Stage_Id is (Waiting, Fixed_Layers, Timer_Layers, Conversion);

   --  The next LED of the fixed layers, and the bar LEDs lit before it.
   type Fixed_Place is record
      Led         : Led_Count := 0;
      GPS_Lit     : Led_Count := 0;
      Battery_Lit : Led_Count := 0;
   end record
     with Predicate => GPS_Lit <= Led and then Battery_Lit <= Led;

   type Strip is record
      Enabled           : Boolean := False;
      Stage             : Stage_Id := Waiting;
      Active            : Timer_Set := (others => False);
      Fixed             : Fixed_Place;
      Layer             : Timer_Id := Timer_Id'First;
      Converted         : Led_Count := 0;
      Brightness        : Brightness_Percent := 100;
      Buffer            : Led_Colors := (others => (0, 0, 0));
      Needs_Full        : Boolean := True;
      Timer             : Timers := (others => 0);
      Warning_Counter   : Unsigned_8 := 0;
      Warning_Flags     : Unsigned_8 := 0;
      Battery_Flash     : Boolean := False;
      Rssi_Flash        : Boolean := False;
      Indicator_Flash   : Boolean := False;
      GPS_Pause         : Unsigned_8 := 0;
      GPS_Flash         : Unsigned_8 := 0;
      Rotation_Phase    : Unsigned_8 := 0;
      Rainbow_Offset    : Unsigned_32 := 0;
      Larson_Brightness : Unsigned_8 := 0;
      Larson_Index      : Larson_Position := 0;
      Larson_Direction  : Larson_Step := 1;
      Blink_Mask        : Unsigned_16 := 0;
      VTX_Frequency     : Unsigned_16 := 0;
      VTX_Power         : Unsigned_8 := 0;
      VTX_Pit           : Boolean := True;
      VTX_State         : Unsigned_16 := 0;
      VTX_Shows         : VTX_Show_Count := 0;
      VTX_Blink         : Boolean := False;
      Previous_Simple   : HSV := (0, 0, 0);
      Color_Update_Us   : Unsigned_32 := 0;
   end record;

   --  The layout from the stored settings. The next conversion then takes
   --  every LED from the first one on, so one taken out of the layout goes dark.
   procedure Evaluate (S : in out Strip; L : out Layout; M : Status_Config);

   --  The strip enabled at start, every LED black and ready to convert.
   procedure Init (S : out Strip);

   --  The LED low switch. A strip that it turns off gets black LEDs, ready to
   --  convert.
   procedure Switch (S : in out Strip; Led_Low : Boolean);

   --  Starts an update of a waiting strip in the status profile when a layer
   --  is due.
   procedure Start_Status (S : in out Strip; L : Layout; Now_Us : Unsigned_32)
     with Pre => S.Stage = Waiting;

   --  One step of an update that Start_Status started: an LED of the fixed
   --  layers, or a layer.
   procedure Paint_Status (S : in out Strip; C : Strip_Config; M : Status_Config; L : Layout; Inp : Inputs)
     with Pre => S.Stage in Fixed_Layers | Timer_Layers;

   --  Paints a waiting strip in the race or beacon profile when its color
   --  changed or a second passed.
   procedure Paint_Simple
     (S : in out Strip; C : Strip_Config; M : Status_Config; L : Layout; Inp : Inputs; Now_Us : Unsigned_32)
     with Pre => S.Stage = Waiting;

   function Has_Unconverted (S : Strip; L : Layout) return Boolean is
     (S.Converted < (if S.Needs_Full then Max_Leds else L.Count));

   --  One step of a conversion: the next LED with its color for the driver.
   --  The first step reads the brightness for all of them.
   procedure Convert (S : in out Strip; C : Strip_Config; L : Layout; Led : out Led_Index; Col : out RGB)
     with Pre => S.Stage = Conversion and then Has_Unconverted (S, L);

   --  The end of an update, once its colors go out.
   procedure End_Update (S : in out Strip)
     with Pre => S.Stage = Conversion;

   Max_Text : constant := 60;

   --  A LED's configuration from its text: the position, the direction
   --  letters, the function and overlay letters and the color.
   procedure Parse_Led (Text : String; Result : out Unsigned_32; OK : out Boolean)
     with Pre => Text'First = 1 and then Text'Last in 0 .. Max_Text;

   --  A color from its text: hue, saturation and value.
   procedure Parse_Color (Text : String; Result : out HSV; OK : out Boolean)
     with Pre => Text'First = 1 and then Text'Last in 0 .. Max_Text;

end Adaflight.LED_Strip;
