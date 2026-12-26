#!/usr/bin/env python3
"""Checks which boards the generators take as reading one gyro by DMA, and the PID loop divider floor that follows. A
board file that meets each condition gets a floor of 1. Every other case changes one part of that file and lists the
answer wanted for it. Usage: gyro-dma-check.py"""
import importlib.util
import os
import re
import subprocess
import sys
import tempfile

here = os.path.dirname(os.path.abspath(__file__))
sys.dont_write_bytecode = True
spec = importlib.util.spec_from_file_location("boardgen", os.path.join(here, "boardgen.py"))
boardgen = importlib.util.module_from_spec(spec)
spec.loader.exec_module(boardgen)

BOARD = {"FC_TARGET_MCU": "STM32F405", "USE_GYRO_SPI_MPU6000": "", "GYRO_1_SPI_INSTANCE": "SPI1",
         "GYRO_1_CS_PIN": "PA4", "GYRO_1_EXTI_PIN": "PC4", "MAX7456_SPI_INSTANCE": "SPI2"}
SECOND = {"GYRO_2_SPI_INSTANCE": "SPI1", "GYRO_2_CS_PIN": "PB12", "GYRO_2_EXTI_PIN": "PC5"}


def timers(**pins: tuple) -> dict:
    """Pins by define name, each with its timer map occurrence and DMA option."""
    entries = " ".join(f"TIMER_PIN_MAP({n}, {pin}, {occurrence}, {option})"
                       for n, (pin, occurrence, option) in enumerate(pins.values()))
    return {name: pin for name, (pin, _, _) in pins.items()} | {"TIMER_PIN_MAPPING": entries}


# SPI1 receives by stream 0 or 2 of controller 2 and sends by its stream 3 or 5. ADC1 takes stream 0 with option 0 and
# ADC2 stream 3 with option 1. PC6 on TIM8 takes stream 2 with option 1. PA8 on TIM1 takes stream 6 with option 0,
# stream 3 with option 2 and stream 5 for burst DShot.
MOTOR = timers(MOTOR1_PIN=("PC6", 2, 1))
STRIP = timers(LED_STRIP_PIN=("PC6", 2, 1))
TIM1_MOTOR = timers(MOTOR1_PIN=("PA8", 1, 0))
TIM1_STRIP = timers(LED_STRIP_PIN=("PA8", 1, 0))
ADC1 = {"ADC1_DMA_OPT": "0"}
ADC2 = {"ADC_INSTANCE": "ADC2", "ADC2_DMA_OPT": "1"}
BURST = {"DEFAULT_DSHOT_BURST": "DSHOT_DMAR_ON"}
TELEMETRY = {"DEFAULT_DSHOT_TELEMETRY": "DSHOT_TELEMETRY_ON", "DEFAULT_DSHOT_BITBANG": "DSHOT_BITBANG_OFF"}
AUTO_BURST = {"DEFAULT_DSHOT_BURST": "DSHOT_DMAR_AUTO"}
# SPI3 sends by stream 5 or 7 of controller 1, and TIM2's update takes that stream 7. PA15 is on TIM2.
TIM2_MOTOR = timers(MOTOR1_PIN=("PA15", 1, 0)) | {"GYRO_1_SPI_INSTANCE": "SPI3", "SPI3_TX_DMA_OPT": "1"}
CASES = (
    ("board that meets each condition", {}, True),
    ("STM32F446", {"FC_TARGET_MCU": "STM32F446"}, True),
    ("STM32F411", {"FC_TARGET_MCU": "STM32F411"}, False),
    ("no data ready line", {"GYRO_1_EXTI_PIN": None}, False),
    ("flash chip on the gyro's bus", {"FLASH_SPI_INSTANCE": "SPI1"}, False),
    ("flash chip on another bus", {"FLASH_SPI_INSTANCE": "SPI3"}, True),
    ("ICM45686 driver", {"USE_ACCGYRO_ICM45686": ""}, False),
    ("LSM6DSO driver", {"USE_ACCGYRO_LSM6DSO": ""}, False),
    ("second gyro position on the bus, first gyro enabled", SECOND, True),
    ("second gyro enabled", SECOND | {"DEFAULT_GYRO_TO_USE": "GYRO_CONFIG_USE_GYRO_2"}, True),
    ("second gyro enabled without its data ready line",
     SECOND | {"DEFAULT_GYRO_TO_USE": "GYRO_CONFIG_USE_GYRO_2", "GYRO_2_EXTI_PIN": None}, False),
    ("both gyros enabled", SECOND | {"DEFAULT_GYRO_TO_USE": "GYRO_CONFIG_USE_GYRO_BOTH"}, False),
    ("bit-banged DShot", {"DEFAULT_DSHOT_BITBANG": "DSHOT_BITBANG_ON"}, False),
    ("bit-banged DShot with the gyro on SPI3",
     {"DEFAULT_DSHOT_BITBANG": "DSHOT_BITBANG_ON", "GYRO_1_SPI_INSTANCE": "SPI3"}, True),
    ("DShot telemetry with an automatic driver", {"DEFAULT_DSHOT_TELEMETRY": "DSHOT_TELEMETRY_ON"}, False),
    ("DShot telemetry with bit-banged DShot off",
     {"DEFAULT_DSHOT_TELEMETRY": "DSHOT_TELEMETRY_ON", "DEFAULT_DSHOT_BITBANG": "DSHOT_BITBANG_OFF"}, True),
    ("motor on one receive stream", MOTOR, True),
    ("ADC on one receive stream", ADC1, True),
    ("motor and ADC on both receive streams", MOTOR | ADC1, False),
    ("LED strip and ADC on both receive streams", STRIP | ADC1, False),
    ("ADC that the board does not use", MOTOR | ADC1 | {"ADC_INSTANCE": "ADC2"}, True),
    ("burst DShot and ADC on both transmit streams", TIM1_MOTOR | ADC2 | BURST, False),
    ("automatic burst DShot and ADC on both transmit streams", TIM1_MOTOR | ADC2 | AUTO_BURST, False),
    ("automatic burst DShot with telemetry, which stops bursts", TIM1_MOTOR | ADC2 | AUTO_BURST | TELEMETRY, True),
    ("burst DShot on with telemetry, which stops bursts", TIM1_MOTOR | ADC2 | BURST | TELEMETRY, True),
    ("burst DShot of TIM2 on the transmit stream", TIM2_MOTOR | BURST, False),
    ("same TIM2 motor without burst DShot", TIM2_MOTOR, True),
    ("same motor and ADC without burst DShot", TIM1_MOTOR | ADC2, True),
    ("LED strip in place of that motor", TIM1_STRIP | ADC2 | BURST, True),
    ("receive stream named by the board and taken", ADC1 | {"SPI1_RX_DMA_OPT": "0"}, False),
    ("receive stream named by the board and free", ADC1 | {"SPI1_RX_DMA_OPT": "1"}, True),
    ("transmit stream named by the board, motor on another", TIM1_MOTOR | {"SPI1_TX_DMA_OPT": "0"}, True),
    ("transmit stream named by the board, motor on it",
     timers(MOTOR1_PIN=("PA8", 1, 2)) | {"SPI1_TX_DMA_OPT": "0"}, False),
)
# Defines that the floor of a whole board file follows, by MCU and by a shared bus, then defines given to the generator.
FLOORS = (({}, (), 1), ({"FLASH_SPI_INSTANCE": "SPI1"}, (), 2), ({"FC_TARGET_MCU": "STM32F411"}, (), 2),
          ({"FC_TARGET_MCU": "STM32F745", "FLASH_SPI_INSTANCE": "SPI1"}, (), 1),
          ({}, ("FLASH_SPI_INSTANCE=SPI1",), 2), ({"FLASH_SPI_INSTANCE": "SPI1"}, ("FLASH_SPI_INSTANCE=SPI2",), 1))


def text_of(changes: dict) -> str:
    """The board file with some defines changed, added or left out."""
    defines = {name: value for name, value in (BOARD | changes).items() if value is not None}
    return "".join(f"#define {name} {value}".rstrip() + "\n" for name, value in defines.items())


failures = 0
for label, changes, wanted in CASES:
    got = boardgen.one_gyro_by_dma(boardgen.config_defines(text_of(changes)))
    if got != wanted:
        failures += 1
        print(f"gyro DMA check: {label} gives {got}, want {wanted}")
for changes, given, wanted in FLOORS:
    with tempfile.TemporaryDirectory() as work:
        board = os.path.join(work, "configs", "MAKE", "CHECKBOARD")
        os.makedirs(board)
        with open(os.path.join(board, "config.h"), "w") as out:
            out.write(text_of(changes))
        subprocess.run([sys.executable, os.path.join(here, "memorygen.py"), os.path.join(work, "configs"), "CHECKBOARD",
                        os.path.join(work, "memory.ld"), *given], check=True, stdout=subprocess.DEVNULL)
        with open(os.path.join(work, "adaflight-stm32-clocks.ads")) as clocks:
            floor = int(re.search(r"PID_Denom_Floor : constant := (\d+);", clocks.read()).group(1))
    if floor != wanted:
        failures += 1
        print(f"gyro DMA check: {changes or 'the board'} with {given or 'no defines'} gives a divider floor "
              f"of {floor}, want {wanted}")
if failures:
    sys.exit(1)
print("gyro DMA checks passed")
