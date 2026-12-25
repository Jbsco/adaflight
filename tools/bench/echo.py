#!/usr/bin/env python3
"""Runs a bring-up image under Renode and fails unless its UART1 sends the image's banner and returns the bytes it gets.

usage: echo.py [--renode PATH] MCU ELF

MCU is stm32h743, stm32h730 or at32f435. STM32H7 images run on Renode's STM32H743 platform, with external flash mapped
for an STM32H730 image. An AT32F435 image runs on the STM32F4 platform, since UART and GPIO registers are the same.

An STM32H7 image starts with its core already on PLL1 at 480 MHz, a clock that a boot loader can leave. Afterwards its
clock registers must give the image's own core clock. In 2.5 s it must print two lines with its timers' counts, which
differ by 1,000.
"""
import argparse
import os
import re
import sys
import tempfile

from bench import emulate

# Each MCU's Renode platform, its image's banner, where that image starts and an STM32H7's core clock in MHz.
IMAGES = {"stm32h743": ("stm32h743", "adaflight STM32H7", 0x08000000, 400),
          "stm32h730": ("stm32h743", "adaflight STM32H7", 0x90100000, 520),
          "at32f435": ("stm32f4", "adaflight AT32F435", 0x08000000, None)}
TEXT = "The quick brown fox, 0123456789"
CRYSTAL_MHZ = 8

# An STM32H7's clock control, clock source, PLL source and PLL1 divider registers.
CR, CFGR, PLLCKSELR, PLL1DIVR = 0x58024400, 0x58024410, 0x58024428, 0x58024430
# Crystal on, PLL1 at 480 MHz from it, all three PLLs on, then the core on PLL1.
BOOT_LOADER = ((CR, 0x00010001), (PLLCKSELR, 0x02020042), (PLL1DIVR, 0x010103DF), (CR, 0x15010001), (CFGR, 0x3))
EXTERNAL_FLASH = "externalFlash1: Memory.MappedMemory @ sysbus 0x90000000 { size: 0x400000 }"


def core_mhz(source, select, dividers):
    """The core clock that an STM32H7's clock registers give, or 0 if the core does not run on PLL1 from the crystal."""
    if source >> 3 & 7 != 3 or select & 3 != 2:
        return 0
    return CRYSTAL_MHZ / (select >> 4 & 0x3F) * ((dividers & 0x1FF) + 1) / ((dividers >> 9 & 0x7F) + 1)


def clock_fault(out, text, mhz):
    """What is wrong with an STM32H7's clock registers or with the timers' lines that its image printed, or nothing."""
    words = [int(w, 16) for w in re.findall(r"^(0x[0-9A-Fa-f]{8})\r?$", out, re.M)]
    if len(words) != 6:
        return "%d clock registers read" % len(words)
    if core_mhz(*words[:3]) != 480:
        return "it started at %g MHz" % core_mhz(*words[:3])
    if core_mhz(*words[3:]) != mhz:
        return "its core runs at %g MHz, not %d" % (core_mhz(*words[3:]), mhz)
    lines = [[int(n) for n in m.split()] for m in re.findall(r"^tim((?: \d+)+)\r?$", text, re.M)]
    if len(lines) != 2:
        return "%d seconds passed on the image's clock in 2.5 s" % len(lines)
    counts = [b - a for a, b in zip(*lines)]
    if any(abs(n - 1000) > 5 for n in counts):
        return "timers count %s per second at 1 kHz" % counts
    return None


def main():
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--renode", default="renode")
    parser.add_argument("mcu", choices=sorted(IMAGES))
    parser.add_argument("elf")
    args = parser.parse_args()
    platform, banner, start, mhz = IMAGES[args.mcu]
    reads = ["sysbus ReadDoubleWord 0x%08X" % register for register in (CFGR, PLLCKSELR, PLL1DIVR)] if mhz else []
    with tempfile.TemporaryDirectory() as work:
        sent = os.path.join(work, "uart1.txt")
        lines = ["using sysbus", 'mach create "image"',
                 "machine LoadPlatformDescription @platforms/cpus/%s.repl" % platform, "logLevel 3"]
        if mhz:
            lines += ['machine LoadPlatformDescriptionFromString "%s"' % EXTERNAL_FLASH]
        lines += ["sysbus LoadELF @" + os.path.abspath(args.elf), "cpu VectorTableOffset 0x%08X" % start]
        if mhz:
            lines += ["sysbus WriteDoubleWord 0x%08X 0x%08X" % register for register in BOOT_LOADER] + reads
        lines += ["usart1 CreateFileBackend @%s true" % sent, 'emulation RunFor "1.5"']
        lines += ["usart1 WriteChar %d" % ord(c) for c in TEXT] + ['emulation RunFor "1.0"'] + reads + ["quit"]
        resc = os.path.join(work, "echo.resc")
        with open(resc, "w") as f:
            f.write("\n".join(lines) + "\n")
        out = emulate(args.renode, resc)
        got = open(sent, encoding="latin-1").read() if os.path.exists(sent) else ""
    first = got.splitlines()[0] if got else ""
    fault = clock_fault(out, got.replace(TEXT, ""), mhz) if mhz else None
    if first != banner or TEXT not in got or fault:
        print(out[-2000:])
        print(got)
        sys.exit("echo: UART1 of the %s image sent %s and returned %s%s"
                 % (args.mcu, "its banner" if first == banner else "no banner",
                    "each byte" if TEXT in got else "not every byte", "; " + fault if fault else ""))
    print("echo: the %s image sent its banner on UART1 and returned %d bytes%s"
          % (args.mcu, len(TEXT), ", its core runs at %d MHz and its timers count at 1 kHz" % mhz if mhz else ""))


if __name__ == "__main__":
    main()
