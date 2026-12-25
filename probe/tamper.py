#!/usr/bin/env python3
"""tamper.py SET-N: edits the sources in the current tree so that a check of them must fail."""
import subprocess
import sys

FLIGHT = "targets/stm32f4/src/adaflight-stm32-flight.adb"
TASK = "core/src/adaflight-osd_task.adb"
ADJUST = "core/src/adaflight-adjustments.adb"
OSD = "targets/stm32f4/src/adaflight-stm32-osd.adb"
MENU = "targets/stm32f4/src/adaflight-stm32-menu.adb"
RENDER = "core/src/adaflight-osd_render.adb"
PROC = "core/src/adaflight-msp_processor.adb"
SETTING = "core/src/adaflight-msp_cli_setting.adb"
TAKEN = "            E.OSD_Settings := R = Ack;\n"
EDITS = {
    # The OSD takes its settings without the stored profile.
    "board-1": [(OSD, "      Change_Profile (O.Osd_Profile_Index);\n", "")],
    # A profile from a switch changes the settings alone.
    "board-2": [(FLIGHT, "         Adaflight.STM32.OSD.Change_Profile (Config.Osd_Config.Osd_Profile_Index);\n", "")],
    # The page's flags are lost behind the page's settings.
    "board-3": [(OSD, "      Change_Profile (O.Osd_Profile_Index);\n", ""),
                (OSD, "      Context.Page_Settings := ", "      Change_Profile (O.Osd_Profile_Index);\n"
                      "      Context.Page_Settings := ")],
    # The switch compares its position with the first profile.
    "board-4": [(FLIGHT, "      Sel.OSD_Profile := Natural (Config.Osd_Config.Osd_Profile_Index);\n", "")],
    # The OSD keeps its settings after a page of the menu.
    "board-5": [(FLIGHT, "      if R.Page_Change or else ", "      if ")],
    # The name of the shown profile stays.
    "board-6": [(TASK, "         C.Draw.Settings.OSD_Profile_Index := Positive'Max (1, Natural (Index));\n", "")],
    # The settings are not taken after a message of one unit.
    "live-1": [(PROC, TAKEN + "            E.Text.OSD_Elements := ", "            E.Text.OSD_Elements := ")],
    "live-4": [(PROC, "MSP_Battery_In.Ack then Ack else Error);\n" + TAKEN, "MSP_Battery_In.Ack then Ack else Error);\n")],
    "live-5": [(PROC, "MSP_Hardware_In.Ack then Ack else Error);\n" + TAKEN, "MSP_Hardware_In.Ack then Ack else Error);\n")],
    "live-6": [(PROC, "B, S, R);\n         E.OSD_Settings := R = Ack and then MSP_CLI_Setting.Writes (Request);\n",
                "B, S, R);\n")],
    "live-7": [(PROC, "MSP_Text_In.Ack then Ack else Error);\n" + TAKEN, "MSP_Text_In.Ack then Ack else Error);\n")],
    "live-8": [(PROC, "         E.OSD_Settings := True;\n", "")],
    "live-9": [(PROC, "MSP_Tuning_In.Ack then Ack else Error);\n" + TAKEN, "MSP_Tuning_In.Ack then Ack else Error);\n")],
    # No request by name counts as a write.
    "live-10": [(SETTING, "         elsif B = Character'Pos ('=') then\n            return True;\n",
                 "         elsif B = Character'Pos ('=') then\n            return False;\n")],
    # Pages take the stored canvas, and the map the analog display's size.
    "size-1": [(OSD, "         Dimensions (Context.Page_Settings.Cols, Context.Page_Settings.Rows);\n", "")],
    "size-2": [(OSD, "Context.Draw.Inputs.Screen_Rows := Context.Page_Settings.Rows;", "Context.Draw.Inputs.Screen_Rows := Port.Rows;"),
               (OSD, "Context.Draw.Inputs.Screen_Cols := Context.Page_Settings.Cols;", "Context.Draw.Inputs.Screen_Cols := Port.Cols;")],
    # The transmitter element shows a channel of its own.
    "live-2": [(FLIGHT, "               Channel             => Stored.Channel,\n", "               Channel             => 1,\n")],
    # The settings are taken when the OSD page or the element page is left alone.
    "live-3": [(MENU, "      R.Page_Change := Page /= Last_Page;\n",
                "      R.Page_Change := Asked.Element_Analyses /= Before.Element_Analyses\n"
                "        or else Asked.Profile_Changes /= Before.Profile_Changes;\n")],
    # The transmitter element takes another input for its channel, and its power with the setting off.
    "vtx-1": [(RENDER, "      Channel   : Natural := Natural (Inp.VTX.Channel);\n", "      Channel   : Natural := Natural (Inp.VTX.Band);\n")],
    "vtx-2": [(RENDER, "         if Inp.VTX.Low_Power_Disarm /= 0 and then", "         if Inp.VTX.Low_Power_Disarm = 0 and then")],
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
    # A profile adjustment shows its value on the display.
    "profile-8": [(ADJUST, "K not in Rate_Profile | OSD_Profile then", "K /= Rate_Profile then")],
    # A profile adjustment reports no change.
    "profile-9": [(ADJUST, "               Result.OSD_Profile_Change := True;\n", "")],
    # The request for an analysis stays set.
    "profile-10": [(TASK, "                  O.Analysis_Due := False;\n", "")],
}
if sys.argv[1] == "old":
    # The sources of the commit that the local branch old names, with the checks of this tree.
    subprocess.run(["git", "restore", "--source=old", "--worktree", "--", "core/src", "targets/stm32f4/src"], check=True)
    print("sources of", subprocess.run(["git", "rev-parse", "old"], check=True, stdout=subprocess.PIPE).stdout.decode().strip())
    sys.exit(0)
for path, old, new in EDITS[sys.argv[1]]:
    text = open(path).read()
    if text.count(old) != 1:
        sys.exit("%s: %d places in %s" % (sys.argv[1], text.count(old), path))
    open(path, "w").write(text.replace(old, new))
print("edited for", sys.argv[1])
