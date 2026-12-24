#!/usr/bin/env python3
"""Print memory in use and the three largest processes at an interval, for a job's log,
until ended. Each process has its resident memory, its name and its last argument. For a
prover that argument is its unit's or subprogram's file.

Usage: memory-log.py [SECONDS]."""
import pathlib
import sys
import time

interval = float(sys.argv[1]) if len(sys.argv) > 1 else 120.0


def megabytes(text, key):
    """A kB field of a /proc status file, in MB."""
    for line in text.splitlines():
        if line.startswith(key + ":"):
            return int(line.split()[1]) // 1024
    return 0


def processes():
    """Resident memory in MB, name and last argument of every process that has arguments."""
    for entry in pathlib.Path("/proc").iterdir():
        if not entry.name.isdigit():
            continue
        try:
            resident = megabytes((entry / "status").read_text(), "VmRSS")
            arguments = (entry / "cmdline").read_bytes().decode(errors="replace").split("\0")
        except OSError:
            continue
        arguments = [a for a in arguments if a]
        if arguments:
            yield resident, pathlib.PurePath(arguments[0]).name, pathlib.PurePath(arguments[-1]).name


while True:
    time.sleep(interval)
    memory = pathlib.Path("/proc/meminfo").read_text()
    total = megabytes(memory, "MemTotal")
    largest = sorted(processes(), reverse=True)[:3]
    print(f"memory: {total - megabytes(memory, 'MemAvailable')} of {total} MB in use; "
          + "; ".join(f"{resident} MB {name} {last}" for resident, name, last in largest), flush=True)
