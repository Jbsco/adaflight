#!/usr/bin/env python3
"""Runs a packed image under Renode up to its elaboration and fails unless what its start-up unpacked equals the
image's sections.

usage: unpacked.py [--renode PATH] MCU ELF

MCU is stm32f405, stm32f411 or stm32f722. Files sector0.bin and code.bin beside ELF are loaded as a flasher writes
them. A run stops at adainit. By then start-up has unpacked initialized data and elaboration code, and on an STM32F7
its tables, its RAM code and its ITCM code.
"""
import argparse
import os
import subprocess
import sys
import tempfile

from bench import emulate, symbol, tool

# Each MCU's Renode platform and memory that its platform lacks.
PLATFORMS = {"stm32f405": ("stm32f4", "ccm: Memory.MappedMemory @ sysbus 0x10000000 { size: 0x10000 }"),
             "stm32f411": ("stm32f4", ""),
             "stm32f722": ("stm32f746", "itcm: Memory.MappedMemory @ sysbus 0x0 { size: 0x4000 }")}
SECTIONS = (".data", ".packed_tables", ".ram_text", ".boot_code", ".itcm_text")
CODE_START = 0x08008000


def sections(elf):
    """Size and address of each unpacked section in an image."""
    found = {}
    listing = subprocess.run([tool("objdump"), "-h", elf], capture_output=True, text=True, check=True).stdout
    for line in listing.splitlines():
        parts = line.split()
        if len(parts) >= 4 and parts[1] in SECTIONS and int(parts[2], 16):
            found[parts[1]] = (int(parts[2], 16), int(parts[3], 16))
    return found


def main():
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--renode", default="renode")
    parser.add_argument("mcu", choices=sorted(PLATFORMS))
    parser.add_argument("elf")
    args = parser.parse_args()
    elf = os.path.abspath(args.elf)
    platform, memory = PLATFORMS[args.mcu]
    found = sections(elf)
    if ".boot_code" not in found:
        sys.exit("unpacked: the image has no boot code section; it is a plain build")
    faults = []
    with tempfile.TemporaryDirectory() as work:
        reads = "; ".join("File.WriteAllBytes('%s', self.Bus.ReadBytes(0x%x, %d))"
                          % (os.path.join(work, name), address, size) for name, (size, address) in found.items())
        lines = ["using sysbus", 'mach create "image"',
                 "machine LoadPlatformDescription @platforms/cpus/%s.repl" % platform, "logLevel 3"]
        if memory:
            lines += ['machine LoadPlatformDescriptionFromString "%s"' % memory]
        lines += ["sysbus LoadBinary @%s 0x08000000" % os.path.join(os.path.dirname(elf), "sector0.bin"),
                  "sysbus LoadBinary @%s 0x%08X" % (os.path.join(os.path.dirname(elf), "code.bin"), CODE_START),
                  "cpu VectorTableOffset 0x08000000",
                  'cpu AddHook 0x%x "from System.IO import File; %s; self.IsHalted = True"'
                  % (symbol(elf, "adainit"), reads),
                  'emulation RunFor "2.0"', "quit"]
        resc = os.path.join(work, "unpacked.resc")
        with open(resc, "w") as f:
            f.write("\n".join(lines) + "\n")
        out = emulate(args.renode, resc)
        for name in found:
            path = os.path.join(work, name)
            if not os.path.exists(path):
                print(out[-2000:])
                sys.exit("unpacked: the %s image did not reach adainit" % args.mcu)
            want = os.path.join(work, name + ".elf")
            subprocess.run([tool("objcopy"), "-O", "binary", "--only-section=" + name, elf, want], check=True)
            got, expected = open(path, "rb").read(), open(want, "rb").read()
            differing = [k for k in range(len(expected)) if got[k] != expected[k]]
            if differing:
                faults.append("%s differs in %d bytes, first at 0x%08x"
                              % (name, len(differing), found[name][1] + differing[0]))
    if faults:
        sys.exit("unpacked: the %s image's memory at adainit is not its sections: %s" % (args.mcu, "; ".join(faults)))
    print("unpacked: the %s image's memory at adainit equals %s"
          % (args.mcu, ", ".join("%s (%d bytes)" % (name, found[name][0]) for name in found)))


if __name__ == "__main__":
    main()
