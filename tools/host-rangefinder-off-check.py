#!/usr/bin/env python3
"""Checks a build of the host image without rangefinders over its UART1 TCP port. Its rangefinder and optical flow
features are unavailable, and its settings have no rangefinder or optical flow setting. Without barometer they have no
setting for the altitude log field. Its resource command neither lists nor takes a sonar pin, and its MSP sensor
configuration write passes over rangefinder and optical flow hardware.

usage: host-rangefinder-off-check.py <host image>"""
import importlib.util
import os
import sys
import tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
spec = importlib.util.spec_from_file_location("host_smoke", os.path.join(HERE, "host-smoke.py"))
hs = importlib.util.module_from_spec(spec)
spec.loader.exec_module(hs)


def main() -> int:
    if len(sys.argv) != 2:
        raise SystemExit(__doc__)
    with tempfile.TemporaryDirectory() as work:
        proc, sock = hs.start(sys.argv[1], os.path.join(work, "rangefinderoff.bin"))
        try:
            hs.time.sleep(2.5)
            # A build with the rangefinders refuses a hardware value outside its setting's range.
            sensors = hs.msp(sock, 96) or bytes(5)
            hs.check("sensor configuration write passes over the rangefinder hardware there",
                     hs.msp(sock, 97, sensors[:3] + bytes([200]) + sensors[4:]) is not None)
            hs.check("sensor configuration write passes over the optical flow hardware there",
                     hs.msp(sock, 97, sensors[:4] + bytes([200]) + sensors[5:]) is not None)
            sock.sendall(b"#")
            hs.read_all(sock, 0.8)
            hs.check_unavailable(sock, "RANGEFINDER", "OPTICALFLOW")
            lines = hs.cli(sock, "dump all", 4.0).splitlines()
            names = [line.split()[1] for line in lines if line.startswith("set ") and len(line.split()) > 1]
            gone = ("rangefinder_hardware", "rangefinder_uart", "opticalflow_", "osd_lidar_dist_pos")
            hs.check("dump has no rangefinder or optical flow settings there",
                     "rangefinder_max_range_cm" in names and not any(n.startswith(gone) for n in names),
                     repr([n for n in names if n.startswith(gone)]))
            # The altitude log field needs the barometer or the rangefinders, and this build has neither.
            hs.check("dump has no altitude log field setting without the barometer either there",
                     "blackbox_disable_alt" not in names)
            text = hs.cli(sock, "get rangefinder_hardware")
            hs.check("get finds no rangefinder setting there", "INVALID NAME" in text, text[-120:])
            hs.check("dump has no sonar pins there",
                     any(line.startswith("resource MOTOR ") for line in lines)
                     and not any("SONAR_" in line for line in lines if "resource" in line))
            text = hs.cli(sock, "resource SONAR_TRIGGER A01")
            hs.check("resource takes no sonar pin there", "INVALID RESOURCE NAME" in text, text[-120:])
        finally:
            hs.stop(proc)
            sock.close()
    print("host-rangefinder-off-check: failures", len(hs.failures))
    return 1 if hs.failures else 0


if __name__ == "__main__":
    sys.exit(main())
