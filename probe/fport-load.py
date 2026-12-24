#!/usr/bin/env python3
"""fport-load.py <host-smoke.py> <host image> RUNS BUSY: the smoke's FPORT telemetry block RUNS times beside BUSY busy
processes. Prints for each run the replies of every kind, the data replies and the MSP reply chunks, then how many runs
got no MSP chunk. Run it under taskset so that image, sender and busy processes share the named CPUs."""
import importlib.util
import os
import subprocess
import sys
import tempfile
import time

spec = importlib.util.spec_from_file_location("host_smoke", sys.argv[1])
hs = importlib.util.module_from_spec(spec)
spec.loader.exec_module(hs)
image = os.path.abspath(sys.argv[2])
runs, busy = int(sys.argv[3]), int(sys.argv[4])
tries = int(sys.argv[5]) if len(sys.argv) > 5 else 1
hs.features = hs.build_features(image)
missing = 0
with tempfile.TemporaryDirectory() as work:
    store = os.path.join(work, "fporttlm.bin")
    proc, sock = hs.start(image, store)
    try:
        time.sleep(2.5)
        sock.sendall(b"#")
        hs.read_all(sock, 0.8)
        hs.cli(sock, "set serialrx_provider = FPORT")
        hs.cli(sock, "set rx_uart = UART3")
        hs.cli(sock, "save", wait=2.0)
        proc.wait(timeout=10)
    finally:
        hs.stop(proc)
        sock.close()
    hogs = [subprocess.Popen([sys.executable, "-I", "-c", "while True: pass"]) for _ in range(busy)]
    try:
        for k in range(runs):
            proc, sock = hs.start(image, store)
            sender = hs.SerialReceiver([hs.fport_frame([992, 1150, 172, 992] + [992] * 12), hs.fport_telemetry_request()])
            sender.start()
            try:
                time.sleep(2.0)
                sent = 0
                for _ in range(tries):
                    sender.outbox.append(hs.fport_telemetry_request(0x30, bytes([0x30, 0x00, 0x01, 0x00, 0x00, 0x00])))
                    sent += 1
                    answered, _ = hs.until(lambda: hs.fport_replies(sender.received),
                                           lambda found: any(r[0] == 0x32 for r in found), wait=2.0)
                    if answered:
                        break
                time.sleep(0.5)
                replies = hs.fport_replies(sender.received)
                data = [r for r in replies if r[0] == 0x10]
                chunks = [r[1].to_bytes(2, "little") + r[2].to_bytes(4, "little") for r in replies if r[0] == 0x32]
                whole = chunks[-2:] == [bytes([0x30, 3, 1, 0, 1, 49]), bytes([0x21, 0, 0, 0, 0, 0])]
                missing += not whole
                print(f"run {k}: replies {len(replies)}, data {len(data)}, MSP chunks {len(chunks)}, requests {sent}, "
                      f"last two chunks whole {whole}", flush=True)
            finally:
                sender.stop.set()
                hs.stop(proc)
                sock.close()
    finally:
        for h in hogs:
            h.kill()
print(f"busy {busy}, tries {tries}: {missing} of {runs} runs without a whole MSP reply")
