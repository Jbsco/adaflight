#!/usr/bin/env python3
"""tamper.py SET-N: edits the sources in the current tree so that a check of them must fail."""
import sys

FLIGHT = "targets/stm32f4/src/adaflight-stm32-flight.adb"
TASK = "core/src/adaflight-osd_task.adb"
ADJUST = "core/src/adaflight-adjustments.adb"
OSD = "targets/stm32f4/src/adaflight-stm32-osd.adb"
EDITS = {
    # A profile from MSP changes the settings alone.
    "board-1": [(FLIGHT, "      if Effects.OSD.Profile_Change then\n"
                         "         Adaflight.STM32.OSD.Change_Profile (Effects.OSD.Profile);\n      end if;\n", "")],
    # A profile from a switch changes the settings alone.
    "board-2": [(FLIGHT, "         Adaflight.STM32.OSD.Change_Profile (Config.Osd_Config.Osd_Profile_Index);\n"
                         "         Adaflight.STM32.OSD.Configure (Config, Version_Text);\n",
                 "         Adaflight.STM32.OSD.Configure (Config, Version_Text);\n")],
    # The task does not get the stored profile.
    "board-3": [(OSD, "      Context.Profile_Index := O.Osd_Profile_Index;\n", "")],
    # The switch compares its position with the first profile.
    "board-4": [(FLIGHT, "      Sel.OSD_Profile := Natural (Config.Osd_Config.Osd_Profile_Index);\n", "")],
    # Armed time from the last arming with the OSD running too.
    "armed-1": [(FLIGHT, "Adaflight.STM32.OSD.Counts_Flight_Time,", "False,")],
    # The first profile's elements whatever the profile.
    "profile-1": [(TASK, "         O.Profile := Profile_Of (Natural (Index));\n", "")],
    # No analysis after a change.
    "profile-2": [(TASK, "         O.Analysis_Due := True;\n", "")],
    # The page's settings keep the first profile's elements.
    "profile-3": [(TASK, "      C.Page_Settings.Aux_Visible := Visible (C.Positions (Aux_Value), O.Profile);\n", "")],
    "profile-4": [(TASK, "      C.Page_Settings.G_Force_Visible := Visible (C.Positions (G_Force), O.Profile);\n", "")],
    "profile-5": [(TASK, "      C.Page_Settings.Warnings_Visible := Visible (C.Positions (Warnings), O.Profile);\n", "")],
    # An index past the last profile changes the profile.
    "profile-6": [(TASK, "      if Index <= Profile_Count then\n", "      if Index <= Profile_Count + 1 then\n")],
    # The stored profile is not shown at the start.
    "profile-7": [(TASK, "      Change_Profile (O, C, C.Profile_Index);\n", "      Change_Profile (O, C, 1);\n")],
    # A profile adjustment shows its value on the display.
    "profile-8": [(ADJUST, "K not in Rate_Profile | OSD_Profile then", "K /= Rate_Profile then")],
    # A profile adjustment reports no change.
    "profile-9": [(ADJUST, "               Result.OSD_Profile_Change := True;\n", "")],
    # The request for an analysis stays set.
    "profile-10": [(TASK, "                  O.Analysis_Due := False;\n", "")],
}
for path, old, new in EDITS[sys.argv[1]]:
    text = open(path).read()
    if text.count(old) != 1:
        sys.exit("%s: %d places in %s" % (sys.argv[1], text.count(old), path))
    open(path, "w").write(text.replace(old, new))
print("edited for", sys.argv[1])
