#!/usr/bin/env python3
"""Checks a build of the host image without the GPS over its UART1 TCP port. Its GPS feature is unavailable. The
command line knows no gpspassthrough command and its help lists none, status and env print no GPS lines, and its
settings have no GPS, rescue or hold setting. MSP has no GPS reply and refuses GPS writes as unknown. A GPS feature,
rescue switch and rescue procedure stored by an image with the GPS are cleared there. A rescue switch set over MSP
sets no arming flag.

usage: host-gps-off-check.py <host image> <host image with the GPS>"""
import importlib.util
import os
import sys
import tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
spec = importlib.util.spec_from_file_location("host_smoke", os.path.join(HERE, "host-smoke.py"))
hs = importlib.util.module_from_spec(spec)
spec.loader.exec_module(hs)

# Arming disable flags for GPS and the rescue switch.
GPS_REASON, RESCUE_REASON = 1 << 18, 1 << 19
# Settings that only a build with the GPS lists, one from each group.
GPS_SETTINGS = ("gps_provider", "gps_rescue_min_sats", "alt_hold_deadband", "pos_hold_deadband", "frsky_gps_format")


def rescue_reasons(sock):
    """The GPS and rescue arming flags with the first auxiliary channel high, or None."""
    hs.rc_stream(sock, [1500, 1500, 1000, 1500, 1800, 1500, 1500, 1500], 50)
    reasons = hs.arming_reasons(sock)
    return None if reasons is None else reasons & (GPS_REASON | RESCUE_REASON)


def stored_rescue_checks(image, with_gps, store):
    proc, sock = hs.start(with_gps, store)
    try:
        hs.time.sleep(2.5)
        sock.sendall(b"#")
        hs.read_all(sock, 0.8)
        for line in ("feature -RX_SERIAL", "feature RX_MSP", "feature GPS", "set gps_provider = VIRTUAL",
                     "set failsafe_procedure = GPS-RESCUE", "aux 0 46 0 1700 2100 0 0"):
            hs.cli(sock, line)
        hs.cli(sock, "save", wait=2.0)
        proc.wait(timeout=10)
    finally:
        hs.stop(proc)
        sock.close()
    proc, sock = hs.start(with_gps, store)
    try:
        hs.time.sleep(2.5)
        flags = rescue_reasons(sock)
        hs.check("rescue switch without a fix keeps a craft from arming in a build with the GPS",
                 flags == GPS_REASON | RESCUE_REASON, repr(flags))
        sock.sendall(b"#")
        hs.read_all(sock, 0.8)
        text = hs.cli(sock, "get failsafe_procedure")
        hs.check("rescue procedure stays stored in a build with the GPS", "= GPS-RESCUE" in text, text[-160:])
    finally:
        hs.stop(proc)
        sock.close()
    proc, sock = hs.start(image, store)
    try:
        hs.time.sleep(2.5)
        hs.msp(sock, 35, bytes([1, 46, 0, 32, 48]))
        flags = rescue_reasons(sock)
        hs.check("rescue switch set over MSP sets no GPS or rescue arming flag in a build without the GPS", flags == 0,
                 repr(flags))
        sock.sendall(b"#")
        hs.read_all(sock, 0.8)
        text = hs.cli(sock, "aux")
        hs.check("stored rescue switch is gone there and the one set over MSP is listed",
                 "aux 0 0 0 900 900 0 0" in text and "aux 1 46 0 1700 2100 0 0" in text, text[:200])
        text = hs.cli(sock, "get failsafe_procedure")
        hs.check("stored rescue procedure becomes a drop there", "failsafe_procedure = DROP" in text, text[-160:])
        text = hs.cli(sock, "feature GPS")
        hs.check("GPS feature is unavailable there", "Unavailable GPS" in text, text[-120:])
        text = hs.cli(sock, "feature list")
        enabled = [line for line in text.splitlines() if line.startswith("Enabled: ")]
        hs.check("stored GPS feature is off there", len(enabled) == 1 and " GPS" not in enabled[0], repr(enabled))
    finally:
        hs.stop(proc)
        sock.close()


def main() -> int:
    if len(sys.argv) != 3:
        raise SystemExit(__doc__)
    with tempfile.TemporaryDirectory() as work:
        proc, sock = hs.start(sys.argv[1], os.path.join(work, "gpsoff.bin"))
        try:
            hs.time.sleep(2.5)
            kept = hs.msp2(sock, 0x3010, b"motor_pwm_protocol")
            hs.check("setting outside the GPS reads by name over MSP there",
                     kept is not None and kept.startswith(b"motor_pwm_protocol = "), repr(kept))
            hs.check("GPS setting has no name over MSP there", hs.msp2(sock, 0x3010, b"gps_provider") is None)
            hs.check("motor reply still answers there", hs.msp(sock, 104) is not None)
            for command in (106, 107, 132, 135, 136, 164):
                hs.check(f"MSP {command} has no GPS reply there", hs.msp(sock, command) is None)
            # The rescue write range-checks its fields: a build with the GPS takes its own rescue reply back.
            rescue = hs.msp(sock, 135) or bytes(19)
            for command, payload in ((201, bytes(14)), (223, bytes(5)), (225, rescue), (226, bytes(9))):
                hs.check(f"MSP {command} GPS write is refused as unknown there",
                         hs.msp(sock, command, payload) is None)
            sock.sendall(b"#")
            hs.read_all(sock, 0.8)
            hs.check_unavailable(sock, "GPS")
            text = hs.cli(sock, "gpspassthrough")
            hs.check("build without the GPS knows no gpspassthrough command", "UNKNOWN COMMAND" in text, text[-120:])
            text = hs.cli(sock, "help gpspass")
            hs.check("help lists no gpspassthrough command there", "NO MATCHES" in text, text[-120:])
            text = hs.cli(sock, "status")
            hs.check("status prints no GPS line there", "CPU:" in text and "GPS:" not in text, text[-200:])
            text = hs.cli(sock, "env")
            hs.check("env prints no GPS lines there", "OSD_DEVICE" in text and "GPS_" not in text, text[-200:])
            lines = hs.cli(sock, "dump all", 4.0).splitlines()
            names = [line.split()[1] for line in lines if line.startswith("set ") and len(line.split()) > 1]
            hs.check("dump has no GPS, rescue or hold settings there",
                     "motor_pwm_protocol" in names and not any(n in GPS_SETTINGS for n in names),
                     repr([n for n in names if n in GPS_SETTINGS]))
            text = hs.cli(sock, "get gps_provider")
            hs.check("get finds no GPS setting there", "INVALID NAME" in text, text[-120:])
            text = hs.cli(sock, "set gps_rescue_min_sats = 9")
            hs.check("set refuses a rescue setting there", "INVALID NAME" in text, text[-120:])
        finally:
            hs.stop(proc)
            sock.close()
        stored_rescue_checks(sys.argv[1], sys.argv[2], os.path.join(work, "rescue.bin"))
    print("host-gps-off-check: failures", len(hs.failures))
    return 1 if hs.failures else 0


if __name__ == "__main__":
    sys.exit(main())
