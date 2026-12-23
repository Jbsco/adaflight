#!/usr/bin/env python3
"""Checks a host image whose board names an alignment, a mixer, reversed yaw motors and ICM42688 axes for its BMI270,
over UART1's TCP port. The BMI270 model's acceleration and rates arrive turned onto those axes, then by the board's
alignment. A fresh configuration has that alignment, mixer and motor direction. --defines prints the defines that
such a build takes as BOARD_DEFINES.

usage: host-axes-check.py --defines
       host-axes-check.py <host image>"""
import importlib.util
import math
import os
import struct
import sys
import tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
spec = importlib.util.spec_from_file_location("host_smoke", os.path.join(HERE, "host-smoke.py"))
hs = importlib.util.module_from_spec(spec)
spec.loader.exec_module(hs)

ROLL, PITCH, YAW = 20, -35, 135
# Each define with the line that shows its setting.
SETTINGS = ((f"DEFAULT_ALIGN_BOARD_ROLL={ROLL}", f"align_board_roll = {ROLL}"),
            (f"DEFAULT_ALIGN_BOARD_PITCH={PITCH}", f"align_board_pitch = {PITCH}"),
            (f"DEFAULT_ALIGN_BOARD_YAW={YAW}", f"align_board_yaw = {YAW}"),
            ("DEFAULT_MIXER=MIXER_FLYING_WING", "Mixer: FLYING_WING"),
            ("YAW_MOTORS_REVERSED=1", "yaw_motors_reversed = ON"))
GYRO_AXES = "ENABLE_BMI270_ALIGN_AS_ICM=1"


def turned(v):
    """A BMI270's vector on an ICM42688's axes, then turned by the board's alignment."""
    v = (v[1], -v[0], v[2])
    (sr, cr), (sp, cp), (sy, cy) = ((math.sin(a), math.cos(a)) for a in map(math.radians, (ROLL, PITCH, YAW)))
    rows = ((cy * cp, -cp * sy, sp),
            (sy * cr + sr * cy * sp, cy * cr - sr * sy * sp, -sr * cp),
            (sr * sy - cy * cr * sp, sr * cy + sy * cr * sp, cp * cr))
    return [sum(rows[k][axis] * v[k] for k in range(3)) for axis in range(3)]


def main() -> int:
    if len(sys.argv) != 2:
        raise SystemExit(__doc__)
    if sys.argv[1] == "--defines":
        print(" ".join([define for define, _ in SETTINGS] + [GYRO_AXES]))
        return 0
    with tempfile.TemporaryDirectory() as work:
        began = hs.time.time()
        proc, sock = hs.start(sys.argv[1], os.path.join(work, "axes.bin"), {"ADAFLIGHT_GYRO_CHIP": "BMI270"})

        def raw_imu():
            reply = hs.msp(sock, 102)
            return struct.unpack("<9h", reply) if reply is not None and len(reply) == 18 else None

        def near(values, model):
            return values is not None and all(abs(a - b) <= 2 for a, b in zip(values, turned(model)))

        try:
            hs.time.sleep(max(0.0, began + 4.0 - hs.time.time()))
            still = raw_imu()
            hs.check("board axes turn the BMI270 model's acceleration",
                     near(still and still[:3], (128, -256, 2040)), repr((still, turned((128, -256, 2040)))))
            hs.time.sleep(max(0.0, began + 10.5 - hs.time.time()))
            turning = raw_imu()
            hs.check("board axes turn the BMI270 model's rates",
                     near(turning and turning[3:6], (164, 328, -492)), repr((turning, turned((164, 328, -492)))))
            sock.sendall(b"#")
            hs.read_all(sock, 0.8)
            text = hs.cli(sock, "get align_board") + hs.cli(sock, "mixer") + hs.cli(sock, "get yaw_motors_reversed")
            for define, line in SETTINGS:
                hs.check(f"fresh configuration has the board's {define}", line in text, text[-600:])
        finally:
            hs.stop(proc)
            sock.close()
    print("host-axes-check: failures", len(hs.failures))
    return 1 if hs.failures else 0


if __name__ == "__main__":
    sys.exit(main())
