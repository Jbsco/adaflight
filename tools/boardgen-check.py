#!/usr/bin/env python3
"""Checks the board generator against the gyro device vectors: each line's define set, written as a board
configuration file, must give the board values the line lists: the gyro count, the default enabled mask, and
for each gyro of that count its SPI bus or zero without a gyro driver on an SPI bus, its select, interrupt and
clock pin tags, its alignment code and its custom angles. An ADC line's define set must give the values it lists for
the battery, RSSI, current and external inputs (whether the board has the input, its pin tag, its converter), the
board's converter, the three converters' DMA options, the voltage meter's scale, divider and multiplier and the current
meter's scale and offset. A port line's define set must give the values it lists for the serial receiver's port and
protocol, the GPS, ESC sensor and OSD ports, the video transmitter's kind and port and the enabled features, air mode
and anti gravity among them. A port that an image of the board does not list must come out as none: UART1 to UART6 are
listed where a board has both pins. An axis line's define set must give the values it lists for the board's roll,
pitch and yaw degrees, its mixer and its yaw motors' direction, and must turn a BMI270's axes where the line's sample
is turned. A motor line's define set must give the motor protocol, burst output, telemetry and bit-banged driver it
lists. A board driver line names a board configuration by its position in the byte-ordered list of configuration
paths, and whether it builds the SPI MPU6500 gyro driver and the accelerometer one; every board has one. Board pin lines
list a board configuration's pin defines, timer map entries, alignment and mixer defines and motor defines with its MCU,
by the board's position, as the C preprocessor reads the file alone. The generator must read the same, no more and no
fewer. Board lines go unchecked, and are reported, where the board configuration submodule is not checked out.
Usage: boardgen-check.py <gyrodev.csv, adcdev.csv, portdev.csv, axisdev.csv, motordev.csv, boarddrv.csv or
boardpins.csv>"""
import importlib.util
import os
import re
import sys
import tempfile

here = os.path.dirname(os.path.abspath(__file__))
spec = importlib.util.spec_from_file_location("boardgen", os.path.join(here, "boardgen.py"))
boardgen = importlib.util.module_from_spec(spec)
spec.loader.exec_module(boardgen)
NAMES = (("Gyro_1_SPI_Device", "Gyro_1_CS_Tag", "Gyro_1_EXTI_Tag", "Gyro_Clkin_Tag", "Gyro_1_Align",
          "Gyro_1_Align_Roll", "Gyro_1_Align_Pitch", "Gyro_1_Align_Yaw"),
         ("Gyro_2_SPI_Device", "Gyro_2_CS_Tag", "Gyro_2_EXTI_Tag", "Gyro_2_Clkin_Tag", "Gyro_2_Align",
          "Gyro_2_Align_Roll", "Gyro_2_Align_Pitch", "Gyro_2_Align_Yaw"))
ADC_NAMES = ("ADC_Device", "ADC1_DMA_Option", "ADC2_DMA_Option", "ADC3_DMA_Option", "Default_Voltage_Meter_Scale",
             "Default_Voltage_Meter_Divider", "Default_Voltage_Meter_Multiplier", "Default_Current_Meter_Scale",
             "Default_Current_Meter_Offset")
LISTED_PORTS = (-1, 20, 30, 31)
PORT_NAMES = ("Serial_RX_UART", "Serial_RX_Provider", "GPS_UART", "ESC_Sensor_UART", "MSP_Display_Port_UART",
              "VTX_Type", "VTX_UART")
AXIS_NAMES = ("Default_Align_Roll", "Default_Align_Pitch", "Default_Align_Yaw", "Default_Mixer")
AXIS_DEFINES = ("DEFAULT_ALIGN_BOARD_ROLL", "DEFAULT_ALIGN_BOARD_PITCH", "DEFAULT_ALIGN_BOARD_YAW", "DEFAULT_MIXER",
                "YAW_MOTORS_REVERSED", "ENABLE_BMI270_ALIGN_AS_ICM")
MOTOR_NAMES = ("Default_Motor_Protocol", "Default_DShot_Burst", "Default_DShot_Telemetry", "Default_DShot_Bitbang")
MOTOR_NUMBERS = {"PWM_TYPE_DSHOT300": 6, "PWM_TYPE_DSHOT600": 7, "DSHOT_DMAR_OFF": 0, "DSHOT_DMAR_ON": 1,
                 "DSHOT_DMAR_AUTO": 2, "DSHOT_TELEMETRY_OFF": 0, "DSHOT_TELEMETRY_ON": 1, "DSHOT_BITBANG_OFF": 0,
                 "DSHOT_BITBANG_ON": 1, "DSHOT_BITBANG_AUTO": 2}


def wanted_motor_defaults(motor: dict) -> list:
    """The motor protocol, burst output, telemetry and bit-banged driver of a board's motor defines and its MCU."""
    mcu = motor["FC_TARGET_MCU"]
    return [6 if mcu == "STM32F411" else MOTOR_NUMBERS[motor.get("DEFAULT_MOTOR_DSHOT_SPEED", "PWM_TYPE_DSHOT600")],
            0 if mcu.startswith("AT32") else MOTOR_NUMBERS[motor.get("DEFAULT_DSHOT_BURST", "DSHOT_DMAR_OFF")],
            MOTOR_NUMBERS[motor.get("DEFAULT_DSHOT_TELEMETRY", "DSHOT_TELEMETRY_OFF")],
            MOTOR_NUMBERS[motor.get("DEFAULT_DSHOT_BITBANG", "DSHOT_BITBANG_AUTO")]]


def define_set_values(defines: str) -> dict:
    """The constants of the board package generated from a define set, written as a board configuration file."""
    with tempfile.TemporaryDirectory() as work:
        board = os.path.join(work, "MAKER", "BOARD")
        os.makedirs(board)
        config = os.path.join(board, "config.h")
        with open(config, "w") as out:
            for define in defines.split(";"):
                name, _, value = define.partition("=")
                out.write(f"#define {name} {value}".rstrip() + "\n")
        text = boardgen.generate(boardgen.Path(config), {})
    return dict(re.findall(r"^   (\w+) +: constant(?: Boolean)? := (-?\w+);", text, re.M))


failures = lines = 0
configs = os.path.join(here, "..", "third_party", "board-configs", "configs")
boards = sorted(os.path.relpath(d, configs) for d, _, files in os.walk(configs) if "config.h" in files)
driver_lines = skipped = 0
pins, timers, axes, motors = {}, {}, {}, {}
for line in open(sys.argv[1]):
    f = line.rstrip("\n").split(",")
    if f[0] in ("boarddrv", "boardpin", "boardtimer", "boardaxis", "boardmotor") and not boards:
        skipped += 1
        continue
    if f[0] == "boardpin":
        pins.setdefault(int(f[1]), {})[f[2]] = f[3]
        continue
    if f[0] == "boardtimer":
        timers.setdefault(int(f[1]), []).append((int(f[3]), f[4], int(f[5]), int(f[6])))
        continue
    if f[0] == "boardaxis":
        axes.setdefault(int(f[1]), {})[f[2]] = f[3]
        continue
    if f[0] == "boardmotor":
        motors.setdefault(int(f[1]), {})[f[2]] = f[3]
        continue
    if f[0] == "boarddrv":
        lines += 1
        driver_lines += 1
        board = boards[int(f[1])]
        with open(os.path.join(configs, board, "config.h")) as config:
            got = [int(v) for v in boardgen.mpu6500_drivers(boardgen.config_defines(config.read()))]
        if got != [int(f[2]), int(f[3])]:
            failures += 1
            if failures <= 10:
                print(f"boardgen-check: {board}: MPU6500 drivers {got}, want {f[2:4]}")
        continue
    if f[0] == "adcdev":
        lines += 1
        values = define_set_values(f[2])
        got = []
        for name in ("VBAT", "RSSI", "CURR", "External1"):
            tag = int(values[f"ADC_{name}_Tag"])
            got += [int(tag != 0), tag, int(values[f"ADC_{name}_Device"])]
        got += [int(values[name]) for name in ADC_NAMES]
        wanted = [int(v) for v in f[3:]]
        if got != wanted:
            failures += 1
            print(f"boardgen: ADC define set {f[1]} gives {got}, the vectors list {wanted}")
        continue
    if f[0] == "portdev":
        lines += 1
        for directions in (("TX", "RX"), ("RX",), ("TX",), ()):
            uart_pins = "".join(f";UART{n}_{d}_PIN=PA{n}" for n in range(1, 11) for d in directions)
            values = define_set_values(f[2] + uart_pins)
            features = (boardgen.FEATURES["FEATURE_AIRMODE"] | boardgen.FEATURES["FEATURE_ANTI_GRAVITY"]
                        | int(values["Default_RX_Feature"]) | int(values["Default_Features"]))
            got = [int(values[name]) for name in PORT_NAMES] + [features]
            listed = LISTED_PORTS + (tuple(range(51, 57)) if len(directions) == 2 else ())
            wanted = [int(v) if not name.endswith("_UART") or int(v) in listed else -1
                      for name, v in zip(PORT_NAMES + ("Features",), f[3:], strict=True)]
            if got != wanted:
                failures += 1
                print(f"boardgen: port define set {f[1]} with {' and '.join(directions) or 'no'} pins gives {got}, "
                      f"the vectors list {wanted}")
        continue
    if f[0] == "axisdev":
        lines += 1
        values = define_set_values(f[2])
        got = [int(values[name]) for name in AXIS_NAMES] + [int(values["Yaw_Motors_Reversed"] == "True")] \
            + ([2, -1, 3] if values["BMI270_Align_As_ICM"] == "True" else [1, 2, 3])
        wanted = [int(v) for v in f[3:]]
        if got != wanted:
            failures += 1
            print(f"boardgen: axis define set {f[1]} gives {got}, the vectors list {wanted}")
        continue
    if f[0] == "motordev":
        lines += 1
        values = define_set_values(f[2])
        got = [int(values[name]) for name in MOTOR_NAMES]
        wanted = [int(f[n]) for n in (3, 6, 7, 9)]
        if got != wanted:
            failures += 1
            print(f"boardgen: motor define set {f[1]} gives {got}, the vectors list {wanted}")
        continue
    if f[0] != "gyrodev":
        continue
    lines += 1
    values = define_set_values(f[2])
    count = int(values["Gyro_Count"])
    got = [count, int(values["Default_Gyros_Enabled"])]
    for gyro, names in enumerate(NAMES):
        row = [int(values[n]) for n in names] if gyro < count else [0] * len(names)
        if values["Gyro_SPI"] != "True":
            row[0] = 0
        got += row
    wanted = [int(v) for v in f[3:21]]
    if got != wanted:
        failures += 1
        print(f"boardgen: gyro define set {f[1]} gives {got}, the vectors list {wanted}")
for position in range(len(boards)) if pins or timers else ():
    lines += 1
    board = boards[position]
    with open(os.path.join(configs, board, "config.h")) as config:
        defines = boardgen.config_defines(config.read())
    got = {k: v for k, v in defines.items() if k.endswith("_PIN")}
    entries = boardgen.timer_entries(defines)
    # The receiver input, I2C and UART pins' tags the generated board package gives the configuration reset.
    text = boardgen.generate(boardgen.Path(os.path.join(configs, board, "config.h")), {})
    values = dict(re.findall(r"^   (\w+) +: constant(?: Boolean)? := (-?\w+);", text, re.M))
    for name, define in [("PPM_Tag", "RX_PPM_PIN")] + [(f"PWM{i}_Tag", f"RX_PWM{i}_PIN") for i in range(1, 5)] \
            + [(f"I2C{n}_{d}_Tag", f"I2C{n}_{d}_PIN") for n in range(1, 4) for d in ("SCL", "SDA")] \
            + [(f"UART{n}_{d}_Tag", f"UART{n}_{d}_PIN") for n in range(1, 7) for d in ("TX", "RX")]:
        if int(values[name]) != boardgen.pin_tag(pins.get(position, {}).get(define, "")):
            failures += 1
            if failures <= 10:
                print(f"boardgen-check: {board}: {name} {values[name]}, the vectors' {define} is "
                      f"{pins.get(position, {}).get(define)}")
    axis = axes.get(position, {})
    want = [int(axis.get(define, 0)) for define in AXIS_DEFINES[:3]] \
        + [boardgen.MIXERS[axis.get("DEFAULT_MIXER", "MIXER_QUADX")]] \
        + [int(int(axis.get(define, 0)) != 0) for define in AXIS_DEFINES[4:]]
    read = [int(values[name]) for name in AXIS_NAMES] \
        + [int(values[name] == "True") for name in ("Yaw_Motors_Reversed", "BMI270_Align_As_ICM")]
    if read != want or {k: v for k, v in defines.items() if k in AXIS_DEFINES} != axis:
        failures += 1
        if failures <= 10:
            print(f"boardgen-check: {board}: alignment and mixer {read}, want {want}")
    read, want = [int(values[name]) for name in MOTOR_NAMES], wanted_motor_defaults(motors[position])
    if read != want:
        failures += 1
        if failures <= 10:
            print(f"boardgen-check: {board}: motor defaults {read}, want {want}")
    listed = LISTED_PORTS + tuple(50 + n for n in range(1, 7) if values[f"Has_UART{n}"] == "True")
    unlisted = [name for name, value in values.items() if name.endswith("_UART") and int(value) not in listed]
    if unlisted:
        failures += 1
        if failures <= 10:
            print(f"boardgen-check: {board}: {unlisted} name ports that an image of the board does not list")
    if got != pins.get(position, {}) or entries != timers.get(position, []):
        failures += 1
        if failures <= 10:
            differ = sorted(k for k in set(got) | set(pins.get(position, {}))
                            if got.get(k) != pins.get(position, {}).get(k))
            print(f"boardgen-check: {board}: pins {differ[:4]} or timer map entries read differently")
if driver_lines and driver_lines != len(boards):
    failures += 1
    print(f"boardgen-check: {driver_lines} board driver lines for {len(boards)} board configurations")
if skipped and not lines and not failures:
    print(f"boardgen check: {skipped} board lines not checked, the board configuration submodule is not checked out")
    sys.exit(0)
if failures or not lines:
    print(f"boardgen check: {failures} of {lines} define sets differ")
    sys.exit(1)
print("boardgen checks passed")
