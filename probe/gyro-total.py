#!/usr/bin/env python3
"""gyro-total.py <host-smoke.py> <host image> RUNS: starts the image RUNS times with the gyro calibration end group's
settings and prints the gyro row of the task list before and after a calibration by the sticks."""
import importlib.util
import os
import sys
import tempfile
import time

spec = importlib.util.spec_from_file_location("host_smoke", sys.argv[1])
hs = importlib.util.module_from_spec(spec)
spec.loader.exec_module(hs)
image = os.path.abspath(sys.argv[2])
hs.features = hs.build_features(image)


def row(sock):
    sock.sendall(b"#")
    hs.read_all(sock, 0.8)
    text = hs.cli(sock, "tasks", 1.5)
    hs.cli(sock, "exit noreboot")
    found = [line.strip() for line in text.split("\n") if "GYRO)" in line]
    return found[0] if found else repr(text[-200:])


with tempfile.TemporaryDirectory() as work:
    store = os.path.join(work, "gyro-total.bin")
    proc, sock = hs.start(image, store)
    try:
        time.sleep(2.5)
        sock.sendall(b"#")
        hs.read_all(sock, 0.8)
        for line in ("set rx_uart = UART3", "aux 0 0 0 1700 2100 0 0", "set gyro_cal_on_first_arm = ON"):
            hs.cli(sock, line)
        hs.cli(sock, "save", wait=2.0)
        proc.wait(timeout=10)
    finally:
        hs.stop(proc)
        sock.close()
    for k in range(int(sys.argv[3])):
        proc, sock = hs.start(image, store)
        receiver = hs.Receiver()
        receiver.start()
        try:
            time.sleep(10.0)
            first = row(sock)
            receiver.set(992, 172, 172, 172)
            hs.until(lambda: hs.arming_reasons(sock), lambda r: r is not None and r & 0x1000 != 0, wait=6.0)
            receiver.set(992, 992, 172, 992)
            hs.until(lambda: hs.arming_reasons(sock), lambda r: r is not None and r & 0x1000 == 0, wait=10.0)
            time.sleep(1.2)
            print(f"run {k} before {first}", flush=True)
            print(f"run {k} after  {row(sock)}", flush=True)
        finally:
            receiver.stop.set()
            hs.stop(proc)
            sock.close()
