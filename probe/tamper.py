#!/usr/bin/env python3
"""tamper.py NAME: edits the receiver task in the current tree so that a check of it must fail."""
import subprocess
import sys

FLIGHT = "targets/stm32f4/src/adaflight-stm32-flight.adb"
EDITS = {
    # The check step reads channels before its frame check.
    "rx-1": [(FLIGHT, "            if Ready then\n               Channels := Flight_Channels;\n", "            if Ready then\n"),
             (FLIGHT, "         when Adaflight.RX_Task.Check =>\n            Receiver_Step\n",
              "         when Adaflight.RX_Task.Check =>\n            Channels := Flight_Channels;\n            Receiver_Step\n")],
    # The check step reads no channels.
    "rx-2": [(FLIGHT, "            if Ready then\n               Channels := Flight_Channels;\n", "            if Ready then\n")],
    # The modes step reads no auxiliary channels.
    "rx-3": [(FLIGHT, "               Aux (A) := Adaflight.STM32.Radio.Channel (A + Adaflight.Receiver.Flight_Channel_Count);\n",
              "               Aux (A) := 1_500.0;\n")],
    # The modes step reads no stick channels.
    "rx-4": [(FLIGHT, "         when Adaflight.RX_Task.Modes =>\n            Channels := Flight_Channels;\n",
              "         when Adaflight.RX_Task.Modes =>\n")],
    # The update step reads no stick channels.
    "rx-5": [(FLIGHT, "         when Adaflight.RX_Task.Update =>\n            Channels := Flight_Channels;\n",
              "         when Adaflight.RX_Task.Update =>\n")],
}
if sys.argv[1] == "old":
    # The sources of the commit that the local branch old names, with the checks of this tree.
    subprocess.run(["git", "restore", "--source=old", "--worktree", "--", "core/src", "targets/stm32f4/src"], check=True)
    print("sources of", subprocess.run(["git", "rev-parse", "old"], check=True, stdout=subprocess.PIPE).stdout.decode().strip())
    sys.exit()
for path, old, new in EDITS[sys.argv[1]]:
    text = open(path).read()
    if text.count(old) != 1:
        sys.exit("%s: %d places in %s" % (sys.argv[1], text.count(old), path))
    open(path, "w").write(text.replace(old, new))
print(sys.argv[1], "applied")
