#!/usr/bin/env python3
"""Checks a wing build of the host image without the flight plan over its UART1 TCP port: the MSP box ids offer
launch and leave out launch control, the flight plan's boxes and the altitude and position holds, the build options
list the wing, and the command line has the wing's launch settings and TPA limits without the multirotor rescue
settings. Arming starts the modelled airspeed from rest, and a flight log lists the S terms in use.

usage: host-wing-check.py <host image>"""
import importlib.util
import os
import sys
import tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
spec = importlib.util.spec_from_file_location("host_smoke", os.path.join(HERE, "host-smoke.py"))
hs = importlib.util.module_from_spec(spec)
spec.loader.exec_module(hs)


def airspeed_checks(image, work) -> None:
    """A flying wing's modelled airspeed over the simulator link: full throttle builds it up, a disarm leaves it, and
    arming starts from rest. The link feeds a level craft and the host reads no battery voltage, so the build's board
    alignment and the model's scaling by battery voltage are taken out first."""
    store = os.path.join(work, "airspeed.bin")
    sim_link = {"ADAFLIGHT_SIMULATOR": "gazebo,127.0.0.1"}
    proc, sock = hs.start(image, store, extra=sim_link)
    try:
        hs.time.sleep(2.5)
        sock.sendall(b"#")
        hs.read_all(sock, 0.8)
        for line in ("set rx_uart = UART3", "aux 0 0 0 1700 2100 0 0", "mixer FLYING_WING", "set align_board_roll = 0",
                     "set align_board_pitch = 0", "set align_board_yaw = 0", "set tpa_speed_max_voltage = 0",
                     "set debug_mode = TPA"):
            text = hs.cli(sock, line)
        hs.check("wing checks have the TPA debug values", "debug_mode set to TPA" in text, text[-120:])
        hs.cli(sock, "save", wait=2.0)
        proc.wait(timeout=10)
    finally:
        hs.stop(proc)
        sock.close()
    proc, sock = hs.start(image, store, extra=sim_link)
    receiver, feed = hs.Receiver(), hs.RateFeed()
    receiver.start()
    feed.start()

    def airspeed():
        values = hs.debug_values(sock)
        return values[4] if values else 0

    def arm():
        hs.arming_free(sock)
        receiver.channels[4] = 1811
        return hs.arm_flag(sock)[0]
    try:
        armed = arm()
        receiver.channels[2] = 1811
        flying, speed = hs.until(airspeed, lambda v: v >= 100, wait=15.0)
        receiver.channels[2] = receiver.channels[4] = 172
        hs.time.sleep(0.6)
        left = airspeed()
        again = arm()
        rest, last = hs.until(airspeed, lambda v: v <= 5, wait=1.5)
        hs.check("wing's modelled airspeed builds up at full throttle", armed and flying and left >= 60,
                 repr((armed, speed, left)))
        hs.check("arming starts the modelled airspeed from rest", left >= 60 and again and rest, repr((again, last)))
    finally:
        receiver.stop.set()
        feed.stop.set()
        hs.stop(proc)
        sock.close()


def log_checks(image, work) -> None:
    """A wing's flight log on a flash chip lists the S term of each axis whose gain is not zero."""
    store, chip = os.path.join(work, "wing-log.bin"), os.path.join(work, "wing-log.img")
    with open(chip, "wb") as f:
        f.write(b"\xff" * (16 << 20))
    extra = {"ADAFLIGHT_FLASH_IMAGE": chip}
    proc, sock = hs.start(image, store, extra)
    try:
        hs.time.sleep(2.5)
        sock.sendall(b"#")
        hs.read_all(sock, 0.8)
        replies = [hs.cli(sock, "set " + line) for line in ("s_roll = 40", "s_pitch = 0", "s_yaw = 25",
                                                            "blackbox_device = SPIFLASH", "blackbox_mode = ALWAYS")]
        hs.check("a wing for the log checks has S gains on roll and yaw", "s_roll set to 40" in replies[0]
                 and "s_pitch set to 0" in replies[1] and "s_yaw set to 25" in replies[2], repr(replies))
        hs.cli(sock, "save", wait=2.0)
        proc.wait(timeout=10)
    finally:
        hs.stop(proc)
        sock.close()
    proc, sock = hs.start(image, store, extra)
    try:
        hs.time.sleep(5.0)
    finally:
        hs.stop(proc)
        sock.close()
    with open(chip, "rb") as f:
        head = f.read(1 << 16).split(b"\n")
    names = next((line for line in head if line.startswith(b"H Field I name:")), b"")
    hs.check("wing's flight log lists S terms of the axes with an S gain",
             b"axisS[0],axisS[2]" in names and b"axisS[1]" not in names, repr(names[:200]))


def main() -> int:
    if len(sys.argv) != 2:
        raise SystemExit(__doc__)
    with tempfile.TemporaryDirectory() as work:
        proc, sock = hs.start(sys.argv[1], os.path.join(work, "wing.bin"))
        try:
            hs.time.sleep(2.5)
            ids = (hs.msp(sock, 119) or b"") + (hs.msp(sock, 119, bytes([1])) or b"")
            hs.check("wing box ids leave out launch control and the flight plan's boxes",
                     len(ids) > 20 and 49 not in ids and 56 not in ids and 57 not in ids, repr(list(ids)))
            hs.check("wing box ids offer launch", 58 in ids, repr(list(ids)))
            hs.check("wing box ids leave out altitude and position hold", 3 not in ids and 11 not in ids,
                     repr(list(ids)))
            osd = hs.msp(sock, 84) or b""
            hs.check("wing OSD configuration lists the elements of a build without the flight plan",
                     len(osd) > 7 and osd[7] == 90, repr(osd[:8]))
            hs.check("wing airspeed element placed by its address in that list",
                     hs.msp(sock, 85, bytes([89]) + (2150).to_bytes(2, "little")) == b"")
            sock.sendall(b"#")
            hs.read_all(sock, 0.8)
            text = hs.cli(sock, "get osd_airspeed")
            hs.check("wing command line shows the airspeed position written over MSP", "osd_airspeed = 2150" in text,
                     text[-120:])
            text = hs.cli(sock, "options")
            hs.check("wing build options list the wing", 16424 in {int(w) for w in text.split() if w.isdigit()},
                     text[-160:])
            text = hs.cli(sock, "get launch_throttle")
            hs.check("wing command line lists launch settings", "launch_throttle = 80" in text, text[-120:])
            text = hs.cli(sock, "get gps_rescue_return_alt")
            hs.check("wing command line leaves out multirotor rescue settings", "INVALID NAME" in text, text[-120:])
            text = hs.cli(sock, "get osd_wp")
            hs.check("wing build without the flight plan lists no waypoint element position", "INVALID NAME" in text,
                     text[-120:])
            text = hs.cli(sock, "set tpa_low_rate = -128")
            hs.check("wing command line takes wing TPA limits", "tpa_low_rate set to -128" in text, text[-120:])
            text = hs.cli(sock, "status")
            hs.check("wing status answers", "System Uptime" in text or "MCU" in text, text[:160])
        finally:
            hs.stop(proc)
            sock.close()
        airspeed_checks(sys.argv[1], work)
        log_checks(sys.argv[1], work)
    print("host-wing-check: failures", len(hs.failures))
    return 1 if hs.failures else 0


if __name__ == "__main__":
    sys.exit(main())
