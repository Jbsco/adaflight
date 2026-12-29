--  The OSD task: the update check that wakes it at the frame rate, and the
--  update that steps its state machine one state a call through the boot
--  screen, the three statistics steps and the page, the alarms, the canvas,
--  the element draw cycle, the spec prearm screen, the commit and the
--  transfer. The display port's answers come in with each call and its
--  operations go back in order; the scheduler takes each state's timing.
--  Settings, readings and the display stay with the target.
with Interfaces;
with Adaflight.OSD_Draw;
with Adaflight.OSD_Elements;
with Adaflight.OSD_Format;
with Adaflight.OSD_Page;
with Adaflight.OSD_Render;
with Adaflight.OSD_Spec;
with Adaflight.OSD_Stats;
with Adaflight.OSD_Warnings;
with Adaflight.RTC;
with Adaflight.Scheduler;

package Adaflight.OSD_Task with SPARK_Mode is
   use type Interfaces.Unsigned_8;
   use type Interfaces.Unsigned_16;
   use type Interfaces.Unsigned_32;

   subtype Unsigned_8 is Interfaces.Unsigned_8;
   subtype Unsigned_16 is Interfaces.Unsigned_16;
   subtype Unsigned_32 is Interfaces.Unsigned_32;

   type Task_State is
     (Init, Idle, Check, Process_Stats_1, Refresh_Stats, Process_Stats_2, Process_Stats_3, Update_Alarms,
      Refresh_Prearm, Update_Canvas, Draw_Element, Display_Element, Update_Heartbeat, Commit, Transfer);

   type Device_Kind is (None, Auto, MAX7456, MSP, FrSky_OSD, Framebuffer);

   --  The display port's answers for this call: ready, a transfer under
   --  way, a heartbeat that took extra action, more of the screen to draw,
   --  grabbed by the menu.
   type Display_Answers is record
      Ready                : Boolean := True;
      Transfer_In_Progress : Boolean := False;
      Heartbeat_Taken      : Boolean := False;
      More_To_Draw         : Boolean := False;
      Grabbed              : Boolean := False;
   end record;

   --  A display operation; Attr holds the write's attribute or font, the
   --  clear's wait, the system element, the layer or the transaction's
   --  option. The logo's characters start at X and Y.
   type Op_Kind is
     (Clear, Write, Write_Logo_Characters, Write_Logo, Write_Sys, Select_Layer, Layer_Copy, Redraw_Background, Redraw,
      Begin_Transaction, Commit_Transaction, Heartbeat, Draw_Screen);
   type Op is record
      Kind : Op_Kind := Write;
      X, Y : Unsigned_8 := 0;
      Attr : Unsigned_8 := 0;
      Line : Adaflight.OSD_Format.Text;
   end record;

   --  A call's display operations in order in 1 .. Count, and the warnings
   --  line's reports from its draws. A call makes a page's writes, a draw's
   --  operations and at most three of its own.
   Max_Ops : constant := Adaflight.OSD_Page.Max_Writes + Adaflight.OSD_Draw.Max_Ops + 3;
   type Op_Array is array (1 .. Max_Ops) of Op;
   type Ops is record
      List     : Op_Array;
      Count    : Natural range 0 .. Max_Ops := 0;
      Reported : Adaflight.OSD_Warnings.Reports;
   end record;

   subtype Frame_Rate is Unsigned_16 range 1 .. 60;
   Max_Version : constant := 20;

   --  What the task reads: the display's kind, layer and blink, the frame
   --  rate, the spec screen's setting, the version, and the settings and
   --  readings of the page, alarms, elements, renderers and spec screen,
   --  with the clock for the boot screen.
   type Context is record
      Device           : Device_Kind := MAX7456;
      Background_Layer : Boolean := False;
      Device_Blink     : Boolean := False;
      Rate_Hz          : Frame_Rate := 12;
      Show_Spec        : Boolean := False;
      Version          : String (1 .. Max_Version) := (others => ' ');
      Version_Length   : Natural range 1 .. Max_Version := 1;
      Page_Settings    : Adaflight.OSD_Page.Settings;
      Page_Inputs      : Adaflight.OSD_Page.Inputs;
      Readings         : Adaflight.OSD_Stats.Readings;
      Page             : Adaflight.OSD_Stats.Page;
      Alarm_Settings   : Adaflight.OSD_Elements.Alarm_Settings;
      Alarm_Inputs     : Adaflight.OSD_Elements.Alarm_Inputs;
      Element_Inputs   : Adaflight.OSD_Elements.Element_Inputs;
      Positions        : Adaflight.OSD_Elements.Positions := (others => 0);
      Draw             : Adaflight.OSD_Draw.Context;
      Spec_Settings    : Adaflight.OSD_Spec.Settings;
      Spec_Inputs      : Adaflight.OSD_Spec.Inputs;
      RTC_Variant      : Adaflight.OSD_Format.Element_Type := Adaflight.OSD_Format.Type_1;
      Has_Time         : Boolean := False;
      Date             : Adaflight.RTC.Date_Time;
      Zone             : Adaflight.RTC.Settings;
   end record;

   function Context_Valid (C : Context) return Boolean is
     (Adaflight.OSD_Draw.Context_Valid (C.Draw) and then C.Spec_Settings.Min_Cell /= C.Spec_Settings.Max_Cell
      and then C.Date.Month in 1 .. 12);

   --  The records of the context that the flight fills for a step, with None
   --  to fill a list: Date is the date with its zone, and Pilot the drawing
   --  group that a background shows.
   type Input_Record is
     (None, Page_Inputs, Readings, Page, Alarm_Inputs, Element_Inputs, Spec_Inputs, Date, Pilot);
   subtype Flight_Record is Input_Record range Page_Inputs .. Pilot;
   type Record_List is array (1 .. 3) of Input_Record;

   --  The records that a state's step reads. Every step reads whether the
   --  craft is armed, in Page_Inputs. A draw reads its element's groups
   --  too, and the warnings element its own inputs.
   function Records_Of (S : Task_State) return Record_List is
     (case S is
         when Init => (Element_Inputs, Date, Pilot),
         when Process_Stats_1 => (Page_Inputs, Readings, None),
         when Refresh_Stats => (Page, Date, None),
         when Process_Stats_2 | Process_Stats_3 => (Page_Inputs, None, None),
         when Update_Alarms => (Alarm_Inputs, None, None),
         when Update_Canvas => (Page_Inputs, Element_Inputs, Pilot),
         when Refresh_Prearm => (Spec_Inputs, None, None),
         when Idle | Check | Draw_Element | Display_Element | Update_Heartbeat | Commit | Transfer =>
           (None, None, None));

   type State_Times is array (Task_State) of Unsigned_16;
   type Element_Times is array (0 .. Adaflight.OSD_Elements.Max_Active) of Unsigned_32;

   --  The task's state: the state on turn, the next frame's due time, the
   --  draw cycle's progress, the GPS sensor last seen, and the states' and
   --  elements' running peak times. With Analysis_Due the next canvas update
   --  analyzes the elements of Profile, the shown one. Page, statistics,
   --  blink, active list, draw cycle, renderer, warnings and spec screen
   --  states follow, with the craft name.
   type OSD is record
      State            : Task_State := Init;
      Due_Us           : Unsigned_32 := 0;
      More_Elements    : Boolean := False;
      Last_GPS         : Boolean := False;
      Analysis_Due     : Boolean := False;
      Background_Layer : Boolean := False;
      Profile          : Adaflight.OSD_Elements.Profile_Mask := 1;
      State_Time       : State_Times := (others => 0);
      Element_Time     : Element_Times := (others => 0);
      Page             : Adaflight.OSD_Page.State;
      Stats            : Adaflight.OSD_Stats.Statistics;
      Blink            : Adaflight.OSD_Elements.Blink;
      Active           : Adaflight.OSD_Elements.Active_List;
      Cycle            : Adaflight.OSD_Draw.Cycle;
      Render           : Adaflight.OSD_Render.State;
      Warnings         : Adaflight.OSD_Warnings.State;
      Spec             : Adaflight.OSD_Spec.State;
      Craft            : Adaflight.OSD_Render.Craft_Name_Buffer := (others => Character'Val (0));
   end record;

   --  The scheduler's check: an idle task wakes once the frame is due, the
   --  due time stepping past the clock by whole frames; a check or transfer
   --  waits while the display transfers.
   procedure Update_Check
     (O : in out OSD; C : Context; Now_Us : Unsigned_32; Transfer_In_Progress : Boolean; Due : out Boolean);

   --  The stored profile at a start, or a profile change. An index up to the
   --  profile count becomes the shown profile, with zero as the first, and
   --  the next canvas update analyzes its elements. This also sets the name
   --  to show and the page's flags for three elements.
   procedure Change_Profile (O : in out OSD; C : in out Context; Index : Unsigned_8)
     with Post => Context_Valid (C) = Context_Valid (C)'Old;

   --  One state of the update, with the clock's reading for what it shows. A
   --  draw sets its own clocks in C. Draw_List is work space for a draw.
   --  Timed is True when Record_Times is due for this step. While a
   --  menu has the display, a step that draws elements, the statistics page
   --  or the pre-arm screen makes no operation.
   procedure Update
     (O : in out OSD; C : in out Context; Now_Us, Clock_Us : Unsigned_32; Answers : Display_Answers;
      Sched : in out Adaflight.Scheduler.State; Draw_List : in out Adaflight.OSD_Draw.Ops; Result : in out Ops;
      Timed : out Boolean)
     with Pre  => Context_Valid (C) and then Adaflight.OSD_Spec.Valid (O.Spec)
                  and then O.Render.ESC_Motor < Unsigned_8 (C.Draw.Inputs.Motors.Count),
          Post => Context_Valid (C);

   --  The times of a step that began in state From, with element Element on
   --  turn: Draw_Us for a draw with the readings it took, and Step_Us for
   --  the whole step. The scheduler gets the next step's expected time.
   procedure Record_Times
     (O : in out OSD; From : Task_State; Element : Natural; Draw_Us, Step_Us : Unsigned_32;
      Sched : in out Adaflight.Scheduler.State)
     with Pre => Element <= Adaflight.OSD_Elements.Max_Active;

end Adaflight.OSD_Task;
