#!/usr/bin/env python3
"""PC trace of an STM32F405 flight image under Renode on the flight loop bench's platform, after a start-up time, 3.1 s by default.

usage (under alr exec, for the ARM tools): trace.py TREE ELF OUT.pcs [SECONDS [START]]"""
import os
import sys
import tempfile

tree, elf, out = os.path.abspath(sys.argv[1]), os.path.abspath(sys.argv[2]), os.path.abspath(sys.argv[3])
seconds = sys.argv[4] if len(sys.argv) > 4 else "0.2"
start = sys.argv[5] if len(sys.argv) > 5 else "3.1"
sys.dont_write_bytecode = True
sys.path.insert(0, os.path.join(tree, "tools", "bench"))
import bench  # noqa: E402

with tempfile.TemporaryDirectory() as work:
    bench.script(work, elf, 0, 0, 0, 0, [])
    lines = ["include @" + os.path.join(bench.HERE, "MPU6000.cs"), "using sysbus", 'mach create "f4"',
             "machine LoadPlatformDescription @" + os.path.join(work, "stm32f405.repl"),
             'machine LoadPlatformDescriptionFromString "mpu: Sensors.MPU6000 @ spi1 { IRQ -> gpioPortC@4 }"',
             'machine LoadPlatformDescriptionFromString "gpioPortA: { 4 -> mpu@0 }"',
             "logLevel 3", "sysbus LoadELF @" + elf, "cpu VectorTableOffset 0x08000000",
             'emulation RunFor "%s"' % start, "spi1.mpu SampleReads",
             'cpu CreateExecutionTracing "tracer" @%s PC' % out,
             'emulation RunFor "%s"' % seconds, "cpu DisableExecutionTracing", "spi1.mpu SampleReads", "sleep 3", "quit"]
    resc = os.path.join(work, "trace.resc")
    with open(resc, "w") as f:
        f.write("\n".join(lines) + "\n")
    text = bench.emulate(os.environ.get("RENODE", "renode"), resc)
print(text[-600:])
size = os.path.getsize(out) if os.path.exists(out) else 0
print("trace bytes", size)
sys.exit(0 if size > 1000000 else 1)
