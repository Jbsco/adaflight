#!/usr/bin/env python3
"""Runs a bring-up image under Renode and fails unless its UART1 sends the image's banner and returns the bytes it gets.

usage: echo.py [--renode PATH] CRATE ELF

CRATE is stm32h7 or at32f4. An STM32H7 image runs on Renode's STM32H743 platform. An AT32F435 image runs on its STM32F4
platform, since both have the same UART and GPIO registers.
"""
import argparse
import os
import sys
import tempfile

from bench import emulate

# Each crate's Renode platform and the banner its bring-up image sends.
IMAGES = {"stm32h7": ("stm32h743", "adaflight STM32H7"), "at32f4": ("stm32f4", "adaflight AT32F435")}
TEXT = "The quick brown fox, 0123456789"


def main():
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--renode", default="renode")
    parser.add_argument("crate", choices=sorted(IMAGES))
    parser.add_argument("elf")
    args = parser.parse_args()
    platform, banner = IMAGES[args.crate]
    with tempfile.TemporaryDirectory() as work:
        sent = os.path.join(work, "uart1.txt")
        lines = ["using sysbus", 'mach create "image"',
                 "machine LoadPlatformDescription @platforms/cpus/%s.repl" % platform, "logLevel 3",
                 "sysbus LoadELF @" + os.path.abspath(args.elf), "cpu VectorTableOffset 0x08000000",
                 "usart1 CreateFileBackend @%s true" % sent, 'emulation RunFor "1.5"']
        lines += ["usart1 WriteChar %d" % ord(c) for c in TEXT] + ['emulation RunFor "0.5"', "cpu PC", "quit"]
        resc = os.path.join(work, "echo.resc")
        with open(resc, "w") as f:
            f.write("\n".join(lines) + "\n")
        out = emulate(args.renode, resc)
        got = open(sent, encoding="latin-1").read() if os.path.exists(sent) else ""
    first = got.splitlines()[0] if got else ""
    if first != banner or TEXT not in got:
        print(out[-2000:])
        print(got)
        sys.exit("echo: UART1 of the %s image sent %s and returned %s"
                 % (args.crate, "its banner" if first == banner else "no banner",
                    "each byte" if TEXT in got else "not every byte"))
    print("echo: the %s image sent its banner on UART1 and returned %d bytes" % (args.crate, len(TEXT)))


if __name__ == "__main__":
    main()
