#!/usr/bin/env python3
"""Runs an STM32F405 flight image under Renode with an MPU6000 model on SPI1 and reports the flight loop's cost.

usage: bench.py [--renode PATH] [--budget N] ELF

The image starts on Renode's STM32F4 platform with SysTick at 168 MHz, the core coupled RAM mapped, Renode's DWT cycle
counter, a USB core stub and SPI1's receive requests on DMA2 stream 0. That platform connects each port's pin 4 to
interrupt line 4, so chip select on PA4 is taken off it and data ready on PC4 stays. Hooks on each call of the flight
unit's Run_Task count the instructions each gyro, filter and PID task run executes.

After start-up the raw gyro debug values must be the model's. The debug values are then set to the PID loop mode for
half an emulated second. The script then reports instructions per task run and their sum per gyro sample, flight loops
per second, gyro samples that DMA read and the median of each of the PID loop's four stage times. Stage times run at 100
MIPS. With --budget the run fails when the sum per gyro sample exceeds it.

Instructions of an interrupt count apart from those of the task that it falls in, so a task's figure does not depend on
where interrupts fall. The sum per gyro sample includes them.

A branch around a call lands on that call's return address, so a hook there counts a run only after an entry into
Run_Task.
"""
import argparse
import os
import re
import shutil
import signal
import subprocess
import sys
import tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
STAGES = ("gyro update", "PID controller", "motor update", "PID subprocesses")
WARMUP_S = 3.0
WINDOW_S = 0.5
SAMPLES = 50
TIMEOUT_S = 900
# The gyro registers' values in the MPU6000 model.
RAW_GYRO = (12, -7, 3)


def debug_mode_number(name):
    """The position of a debug mode in Adaflight.Debug.Mode."""
    text = open(os.path.join(ROOT, "core", "src", "adaflight-debug.ads")).read()
    found = re.search(r"type Mode is\s*\(([^)]*)\)", text)
    if not found:
        sys.exit("bench: no Mode type in adaflight-debug.ads")
    modes = [m.strip() for m in found.group(1).split(",")]
    return modes.index(name)


def task_names():
    """Adaflight.Scheduler.Task_Id literals in position order."""
    text = open(os.path.join(ROOT, "core", "src", "adaflight-scheduler.ads")).read()
    found = re.search(r"type Task_Id is\s*\(([^)]*)\)", text)
    if not found:
        sys.exit("bench: no Task_Id type in adaflight-scheduler.ads")
    return [m.strip() for m in found.group(1).split(",")]


def tool(name):
    path = shutil.which("arm-eabi-" + name)
    if not path:
        sys.exit("bench: arm-eabi-%s not on PATH (run under alr exec)" % name)
    return path


def symbol(elf, name):
    for line in subprocess.run([tool("nm"), elf], capture_output=True, text=True, check=True).stdout.splitlines():
        parts = line.split()
        if len(parts) == 3 and parts[2] == name:
            return int(parts[0], 16) & ~1
    sys.exit("bench: no symbol " + name)


def call_returns(elf, name):
    """Return addresses of the direct calls to a function."""
    listing = subprocess.run([tool("objdump"), "-d", "--no-show-raw-insn", elf], capture_output=True, text=True,
                             check=True).stdout
    sites = re.findall(r"^\s*([0-9a-f]+):\s+bl\s+[0-9a-f]+ <%s>" % re.escape(name), listing, re.M)
    if not sites:
        sys.exit("bench: no direct calls to " + name)
    return [int(s, 16) + 4 for s in sites]


def script(work, elf, state, raw_mode, mode, entry, returns):
    platform = os.path.join(work, "stm32f405.repl")
    with open(platform, "w") as f:
        f.write('using "platforms/cpus/stm32f4.repl"\n\n'
                "nvic:\n    systickFrequency: 168000000\n\n"
                "ccm: Memory.MappedMemory @ sysbus 0x10000000\n    size: 0x10000\n\n"
                "dwt: Miscellaneous.DWT @ sysbus 0xE0001000\n    frequency: 168000000\n\n"
                "otg: Python.PythonPeripheral @ sysbus 0x50000000\n    size: 0x40000\n    initable: true\n"
                '    filename: "%s"\n\n'
                "gpioPortA:\n    4 -> none\n\n"
                "spi1:\n    DMAReceive -> dma2@0\n" % os.path.join(HERE, "otg_stub.py"))
    lines = ["include @" + os.path.join(HERE, "MPU6000.cs"), "using sysbus", 'mach create "f4"',
             "machine LoadPlatformDescription @" + platform,
             'machine LoadPlatformDescriptionFromString "mpu: Sensors.MPU6000 @ spi1 { IRQ -> gpioPortC@4 }"',
             'machine LoadPlatformDescriptionFromString "gpioPortA: { 4 -> mpu@0 }"',
             "logLevel 3", "sysbus LoadELF @" + elf, "cpu VectorTableOffset 0x08000000",
             'emulation RunFor "%g"' % WARMUP_S, "sysbus WriteDoubleWord 0x%x %d" % (state, raw_mode),
             'emulation RunFor "0.01"', 'echo "RAW"',
             "sysbus ReadDoubleWord 0x%x" % (state + 4), "sysbus ReadDoubleWord 0x%x" % (state + 8),
             "sysbus WriteDoubleWord 0x%x %d" % (state, mode), 'emulation RunFor "0.05"']
    # The hooks can start inside a task run, so a return with no entry before it counts for no task.
    lines += ['python "import sys; sys.bench_sum = {}; sys.bench_runs = {}; sys.bench_at = 0; sys.bench_id = -1"',
              'cpu AddHook 0x%x "import sys; sys.bench_at = self.ExecutedInstructions - sys.irq_sum; '
              'sys.bench_id = int(self.GetRegisterUnsafe(0).RawValue); sys.bench_open = 1"' % entry]
    # A window can start inside an interrupt, so a return without its entry counts nothing.
    lines += ['python "import sys; sys.irq_sum = sys.irq_runs = sys.irq_depth = sys.irq_at = sys.bench_open = 0"',
              'cpu AddHookAtInterruptBegin "import sys; sys.irq_at = sys.irq_at if sys.irq_depth else '
              'self.ExecutedInstructions; sys.irq_depth += 1; sys.irq_runs += 1"',
              'cpu AddHookAtInterruptEnd "import sys; sys.irq_sum += self.ExecutedInstructions - sys.irq_at '
              'if sys.irq_depth == 1 else 0; sys.irq_depth = max(0, sys.irq_depth - 1)"']
    irq = 'python "import sys; print(\'IRQ %d %d\' % (sys.irq_sum, sys.irq_runs))"'
    for site in returns:
        lines.append('cpu AddHook 0x%x "import sys; sys.bench_sum[sys.bench_id] = sys.bench_sum.get(sys.bench_id, 0) + '
                     'sys.bench_open * (self.ExecutedInstructions - sys.irq_sum - sys.bench_at); '
                     'sys.bench_runs[sys.bench_id] = sys.bench_runs.get(sys.bench_id, 0) + sys.bench_open; '
                     'sys.bench_open = 0"' % site)
    lines += [irq, 'echo "COUNT"', "cpu ExecutedInstructions", "spi1.mpu SampleReads", "spi1.mpu FrameReads"]
    # Without this clear, a run with these hooks does not end within its time limit.
    for _ in range(SAMPLES):
        lines += ["cpu ClearTranslationCache", 'emulation RunFor "%g"' % (WINDOW_S / SAMPLES), 'echo "STAGE"',
                  "sysbus ReadDoubleWord 0x%x" % (state + 4), "sysbus ReadDoubleWord 0x%x" % (state + 8)]
    lines += [irq, 'echo "COUNT"', "cpu ExecutedInstructions", "spi1.mpu SampleReads", "spi1.mpu FrameReads",
              'python "import sys; print(\'TASKS \' + \' \'.join(\'%d:%d:%d\' % '
              '(k, sys.bench_sum[k], sys.bench_runs[k]) for k in sorted(sys.bench_sum) if k >= 0))"', "quit"]
    path = os.path.join(work, "bench.resc")
    with open(path, "w") as f:
        f.write("\n".join(lines) + "\n")
    return path


def emulate(renode, resc):
    """A Renode run's console text without its colors. A run past its time is stopped with every process it started, and
    the end of its output is printed."""
    # Renode fills its memory from a console input at end of file, so it gets a pipe that stays open.
    quiet, held = os.pipe()
    run = subprocess.Popen([renode, "--disable-xwt", "--console", "-e", "include @" + resc], stdin=quiet,
                           stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True, start_new_session=True)
    try:
        out, err = run.communicate(timeout=TIMEOUT_S)
    except subprocess.TimeoutExpired:
        os.killpg(run.pid, signal.SIGKILL)
        print("".join(run.communicate())[-2000:])
        sys.exit("bench: the Renode run took more than %d s" % TIMEOUT_S)
    finally:
        if run.poll() is None:
            os.killpg(run.pid, signal.SIGKILL)
            run.wait()
        os.close(quiet)
        os.close(held)
    return re.sub(r"\x1b\[[0-9;]*m", "", out + err)


def signed(x):
    x &= 0xFFFF
    return x - 0x10000 if x & 0x8000 else x


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--renode", default="renode")
    parser.add_argument("--budget", type=int)
    parser.add_argument("elf")
    args = parser.parse_args()
    elf = os.path.abspath(args.elf)
    state = symbol(elf, "adaflight__stm32__debug_values__state")
    raw_mode = debug_mode_number("Gyro_Raw")
    mode = debug_mode_number("PID_Loop")
    run_task = "adaflight__stm32__flight__run_task"
    with tempfile.TemporaryDirectory() as work:
        resc = script(work, elf, state, raw_mode, mode, symbol(elf, run_task), call_returns(elf, run_task))
        out = emulate(args.renode, resc)
    raw = re.search(r"^RAW\s*\n(0x[0-9A-Fa-f]+)\s*\n(0x[0-9A-Fa-f]+)", out, re.M)
    counts = re.findall(r"^COUNT\s*\n(0x[0-9A-Fa-f]+)\s*\n(0x[0-9A-Fa-f]+)\s*\n(0x[0-9A-Fa-f]+)", out, re.M)
    stages = re.findall(r"^STAGE\s*\n(0x[0-9A-Fa-f]+)\s*\n(0x[0-9A-Fa-f]+)", out, re.M)
    tasks = re.search(r"^TASKS ([0-9: ]*)$", out, re.M)
    irqs = [(int(s), int(n)) for s, n in re.findall(r"^IRQ (\d+) (\d+)$", out, re.M)]
    if not raw or len(counts) != 2 or len(irqs) != 2 or not stages or not tasks:
        print(out[-2000:])
        sys.exit("bench: the Renode run did not finish its readings")
    low, high = (int(word, 16) for word in raw.groups())
    values = (signed(low), signed(low >> 16), signed(high))
    if values != RAW_GYRO:
        sys.exit("bench: raw gyro values %d, %d, %d differ from the model's %d, %d, %d" % (values + RAW_GYRO))
    samples = int(counts[1][1], 16) - int(counts[0][1], 16)
    frames = int(counts[1][2], 16) - int(counts[0][2], 16)
    names = task_names()
    runs = {names[int(k)]: (int(s), int(n)) for k, s, n in (f.split(":") for f in tasks.group(1).split())}
    gyro_runs = runs.get("Gyro", (0, 0))[1]
    if samples == 0 or gyro_runs == 0:
        sys.exit("bench: the image took no gyro samples")
    for name in ("Gyro", "Filter", "PID"):
        total, count = runs.get(name, (0, 0))
        print("bench: %-6s task %6d instructions per run, %d runs" % (name, total // max(count, 1), count))
    in_irqs, irq_runs = irqs[1][0] - irqs[0][0], irqs[1][1] - irqs[0][1]
    print("bench: interrupts  %6d instructions per run, %d runs" % (in_irqs // max(irq_runs, 1), irq_runs))
    per_sample = (sum(total for total, _ in runs.values()) + in_irqs) // gyro_runs
    print("bench: %d instructions per gyro sample, %d of them in interrupts, %d flight loops per second"
          % (per_sample, in_irqs // gyro_runs, gyro_runs / WINDOW_S))
    print("bench: %d gyro samples read by DMA over %d gyro task runs" % (frames, gyro_runs))
    rows = [(signed(int(a, 16)), signed(int(a, 16) >> 16), signed(int(b, 16)), signed(int(b, 16) >> 16))
            for a, b in stages]
    for i, name in enumerate(STAGES):
        values = sorted(r[i] for r in rows)
        print("bench: %-17s %4d us median at 100 MIPS" % (name, values[len(values) // 2]))
    if args.budget is not None and per_sample > args.budget:
        sys.exit("bench: %d instructions per sample exceed the budget of %d" % (per_sample, args.budget))


if __name__ == "__main__":
    main()
