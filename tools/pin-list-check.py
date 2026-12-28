#!/usr/bin/env python3
"""Checks the pins that each board's image accepts in a pin command. Each pin that a board configuration names has to be
in that board's list, so its own dump can be entered again. It also compares the lists of a few boards with known
masks. Nothing is checked, and that is reported, where the board configuration submodule is not checked out.
Usage: pin-list-check.py"""
import re
import sys
from pathlib import Path

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))
import memorygen  # noqa: E402
from boardgen import config_defines  # noqa: E402

CONFIGS = Path(__file__).resolve().parent.parent / "third_party/board-configs/configs"
A = 0xFFFF
KNOWN = {"SPRACINGH7EF": (A, 0xFBFB, A, A, 0xF87F, A, A, A, 0),
         "SPRACINGH7EVO": (A, 0xFFBB, A, 0xC7FF, 0xF87B, A, A, A, 0),
         "GEPRCF411": (A, A, A, A, A, 0, 0, 0, 0), "MATEKF405CTR": (A, A, A, A, A, A, 0, 0, 0),
         "BETAFPVF435": (A, A, A, A, 0, 0, 0, A, 0), "MATEKH743": (A,) * 9,
         "NUCLEOF446": (0x9FFF, 0xFFFB, 0x1FFF, 0x0004, 0, 0, 0, 0, 0)}


def main() -> None:
    wrong = []
    seen = set()
    paths = sorted(CONFIGS.glob("**/config.h"))
    if not paths:
        print("pin lists not checked, the board configuration submodule is not checked out")
        return
    for path in paths:
        board = path.parent.name
        defines = config_defines(path.read_text())
        mcu = defines.get("FC_TARGET_MCU", "")
        if mcu not in memorygen.LAYOUTS:
            continue
        pins = memorygen.port_pins(mcu, defines)
        if board in KNOWN:
            seen.add(board)
            if pins != KNOWN[board]:
                wrong.append(f"{board}: masks {[hex(p) for p in pins]}, not {[hex(p) for p in KNOWN[board]]}")
        for name, value in defines.items():
            for port, number in re.findall(r"\bP([A-K])(\d+)\b", value):
                index = ord(port) - ord("A")
                if index > 8 or int(number) > 15 or not pins[index] >> int(number) & 1:
                    wrong.append(f"{board}: {name} on P{port}{number} is not in the board's list")
    wrong += [f"no board {board}" for board in sorted(set(KNOWN) - seen)]
    for line in wrong:
        print(f"pin lists: {line}")
    if wrong:
        raise SystemExit(1)
    print("pin list checks passed")


if __name__ == "__main__":
    main()
