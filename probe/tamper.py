#!/usr/bin/env python3
"""tamper.py SET-N: edits the sources in the current tree so that a check of them must fail."""
import sys


def fix():
    F = "targets/stm32f4/src/adaflight-stm32-flight.adb"
    C = "targets/stm32f4/src/adaflight-stm32-control.adb"
    O = "targets/stm32f4/src/adaflight-stm32-osd.adb"
    P = "core/src/adaflight-pid_controller.ads"
    EDITS = {
        "0": [(F, "      F.Output_Low := Adaflight.STM32.Control.Output_Low;\n", ""),
              (F, "      F.Output_High := Adaflight.STM32.Control.Output_High;\n", ""),
              (F, "      F.Anti_Gravity := Adaflight.STM32.Control.Anti_Gravity_Active;\n", ""),
              (F, "      F.Baro_Present := Adaflight.STM32.Baro.Detected;\n", ""),
              (F, "      F.Pitch_Trim := Config.Accelerometer_Config.Accelerometer_Trims (1);\n", ""),
              (O, "Adaflight.OSD_Elements.Need_Channels (Task_Data.Active)",
               "Adaflight.OSD_Elements.Need_Channels (Task_Data.Active) and then F.Motors = 0"),
              (O, "      A.Rescue_Configured := F.Rescue_Configured;\n", ""),
              (O, "      Context.Spec_Inputs.Bidir_DShot := Adaflight.STM32.Motors.Telemetry_On;\n", ""),
              (O, "Natural'Min (100, Natural (C.Pid_Profiles (PID).Launch_Control_Throttle_Percent));",
               "Natural'Min (0, Natural (C.Pid_Profiles (PID).Launch_Control_Throttle_Percent));")],
        "3": [(C, "     (Adaflight.PID_Controller.Anti_Gravity_Active (Ctl, Adaflight.STM32.Pilot.Loop_Runtime.all));\n",
               "     (Anti_Gravity);\n")],
        "4": [(P, "(S.Taps.Iterm_Accelerator > R.Anti_Gravity_Osd_Cutoff)",
               "(S.Taps.Iterm_Accelerator >= R.Anti_Gravity_Osd_Cutoff)")],
        "5": [(P, "(S.Taps.Iterm_Accelerator > R.Anti_Gravity_Osd_Cutoff)", "(S.Iterm_Accelerator > R.Anti_Gravity_Osd_Cutoff)")],
    }
    return EDITS


def page():
    F = "targets/stm32f4/src/adaflight-stm32-flight.adb"
    O = "targets/stm32f4/src/adaflight-stm32-osd.adb"
    K = "core/src/adaflight-osd_task.adb"
    D = "core/src/adaflight-dyn_notch.adb"
    CLOCKS = "         C.Page.Clocks := Clocks (O, C, Clock_Us);\n"
    EDITS = {
        "0": [(K, CLOCKS + "         C.Page.RTC_Variant := C.RTC_Variant;\n         C.Page.Has_Time := C.Has_Time;\n"
                  "         C.Page.Date := C.Date;\n         C.Page.Zone := C.Zone;\n", ""),
              (O, "      if State = Adaflight.OSD_Task.Refresh_Stats then\n", "      if State = Adaflight.OSD_Task.Refresh_Stats and then F.Motors = 0 then\n"),
              (O, "      Context.Page.Current_Meter := C.Battery_Config.Current_Meter_Source /= 0;\n", ""),
              (O, "(if C.Blackbox_Config.Device <= 3 then", "(if C.Blackbox_Config.Device > 3 then")],
        "1": [(F, "         Adaflight.Dyn_Notch.Reset_Max_Center (Gyro_State.Dyn);\n", "")],
        "2": [(D, "      S.Max_Center := 0;\n   end Reset_Max_Center;",
               "      S.Max_Center := Natural'Min (S.Max_Center, 1_000);\n   end Reset_Max_Center;")],
        "3": [(K, CLOCKS, "")],
        "4": [(K, "         C.Page.RTC_Variant := C.RTC_Variant;\n", "")],
        "5": [(F, "            Notch_Throttle := abs Adaflight.STM32.Pilot.Throttle_Percent (Channels);\n", "")],
        "6": [(K, "         C.Page.Date := C.Date;\n", "")],
        "7": [("core/src/adaflight-osd_page.adb", "if Inp.Acc_Present and then (C.G_Force_Visible or else C.Enabled (Adaflight.OSD_Stats.Max_G_Force)) then",
               "if C.G_Force_Visible or else C.Enabled (Adaflight.OSD_Stats.Max_G_Force) then")],
    }
    return EDITS


def steps():
    F = "targets/stm32f4/src/adaflight-stm32-flight.adb"
    R = "core/src/adaflight-osd_render.ads"
    T = "core/src/adaflight-osd_task.ads"
    O = "targets/stm32f4/src/adaflight-stm32-osd.adb"
    return {
        "1": [(R, "         when Altitude | Numerical_Vario => (Sensors, GPS, None),\n",
               "         when Altitude | Numerical_Vario => (Sensors, None, None),\n")],
        "2": [(R, "         when Core_Temperature | G_Force | Throttle_Position | Lidar_Distance | Airspeed => (Sensors, None, None),\n",
               "         when Core_Temperature | G_Force | Throttle_Position | Lidar_Distance | Airspeed => (Sensors, Power, None),\n")],
        "3": [(T, "         when Refresh_Stats => (Page, Date, None),\n", "         when Refresh_Stats => (Page, None, None),\n")],
        "4": [(T, "         when Update_Alarms => (Alarm_Inputs, None, None),\n",
               "         when Update_Alarms => (Alarm_Inputs, Readings, None),\n")],
        "5": [(O, "         Read_Warnings (Context.Draw.Warn_Inputs);\n         Adaflight.OSD_Warnings.Render\n",
               "         Adaflight.OSD_Warnings.Render\n")],
        "6": [(F, "              Adaflight.OSD_Warnings.Armed_Time (Adaflight.STM32.Time.Millis, Stats_Tracker.Arm_Ms),\n",
               "              0,\n")],
    }


name, _, number = sys.argv[1].partition("-")
for path, old, new in {"fix": fix, "page": page, "steps": steps}[name]()[number]:
    s = open(path).read()
    assert s.count(old) == 1, (path, s.count(old), old[:50])
    open(path, "w").write(s.replace(old, new))
print("edit", sys.argv[1], "applied")
