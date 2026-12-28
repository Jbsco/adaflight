# adaflight

[![SPARK Proofs](https://github.com/Jbsco/adaflight/actions/workflows/prove.yml/badge.svg)](https://github.com/Jbsco/adaflight/actions/workflows/prove.yml)
[![Vector Checks](https://github.com/Jbsco/adaflight/actions/workflows/test.yml/badge.svg)](https://github.com/Jbsco/adaflight/actions/workflows/test.yml)
[![Style](https://github.com/Jbsco/adaflight/actions/workflows/style.yml/badge.svg)](https://github.com/Jbsco/adaflight/actions/workflows/style.yml)

adaflight is flight control firmware for multirotors and fixed-wing aircraft, written in Ada and SPARK as a port of [Betaflight](https://github.com/betaflight/betaflight). It aims at parity with Betaflight in features and flight behaviour. Its core is proved free of run-time errors with SPARK. No filter or controller can produce an infinity or a NaN whatever its input history. No decoder can index outside its buffer, and every motor command is in range by type.

## Contents

- [Status](#status)
- [Features](#features)
- [Differences from Betaflight](#differences-from-betaflight)
- [Building and testing](#building-and-testing)
- [Verification](#verification)
- [Repository layout](#repository-layout)
- [License](#license)

## Status

Flight software is ported and runs on host, where each ported function replays inputs recorded from Betaflight's host build and must reproduce its results bit for bit. Phase 7 of `ROADMAP.md` is in progress: `targets/stm32f4` and `targets/stm32f7` build STM32F4 and STM32F7 images, `targets/stm32h7` STM32H743 and STM32H730 images, and `targets/at32f4` AT32F435 images, which no board has run yet.

## Features

- **Flight control**: Betaflight, Raceflight, KISS, Actual and Quick rates, RC smoothing and feedforward, PID controller with anti-gravity, I-term relax, TPA and dynamic idle, launch control, crash flip, EZ landing, in-flight adjustments, simplified tuning, failsafe
- **Filters**: gyro and D-term lowpass and notch filters, dynamic notch over a sliding DFT, RPM filter
- **Motors and servos**: multirotor and wing mixers with custom mixes, servos, 3D mode, DShot on timers or bit-banged on GPIO ports with bidirectional telemetry and commands, PWM, OneShot, MultiShot and brushed outputs
- **Attitude and navigation**: attitude estimator with compass heading, accelerometer calibration, position estimate from barometer, rangefinder, optical flow, accelerometer and GPS, altitude hold, heading hold, position hold, GPS rescue, flight plans with waypoints, NMEA and UBX GPS with u-blox configuration
- **Gyros and accelerometers**: MPU6000, MPU6500, MPU9250, ICM20689 family, ICM426xx, ICM456xx, ICM40609, ICM56686, LSM6DSO, LSM6DSV16X, BMI160, BMI270, BMI423. STM32F405 and STM32F446 boards read a gyro by DMA where no other device in use is on its SPI bus
- **Barometers**: BMP085, BMP280, BMP388, BMP5xx, DPS310, MS5611, LPS, LPS22DF, QMP6988, 2SMPB-02B
- **Compasses**: HMC5883L, QMC5883, IST8310, LIS3MDL, LIS2MDL, AK8963, AK8975, AK9916, MMC560X, BMM350
- **Rangefinders, optical flow and airspeed**: TF, Nooploop, HC-SR04 and MT rangefinders, MT and UP-T1 optical flow, pitot airspeed
- **Receivers**: SBUS, CRSF, SUMD, SUMH, IBUS, Spektrum, XBUS, Jeti EX Bus, Ghost, SRXL2, FPORT, PPM, PWM, MSP and MAVLink. SPI receivers for ExpressLRS, FrSky D8 and X, Redpine, S-FHSS, FlySky AFHDS and AFHDS 2A, Spektrum DSM2 and DSMX and NRF24L01 protocols
- **Telemetry**: CRSF, SmartPort, FrSky hub, iBus, HoTT, Ghost, SRXL, LTM, MAVLink with the mission protocol, Jeti EX Bus, MSP over telemetry
- **Configuration**: parameter groups and settings of a board build, command line with Betaflight's setting names, dump and diff, resource, timer and dma commands, MSP with the messages Betaflight Configurator uses, configuration storage image
- **OSD and menus**: MAX7456, MSP display port, FrSky OSD and OLED dashboard, OSD elements, warnings, statistics and navigation map, menus over the OSD, OLED display and CRSF
- **Flight log**: blackbox to SPI flash, to an SD card over SPI or SDIO with its FAT file system, or to a serial port
- **Peripherals**: video transmitter control over SmartAudio, Tramp, MSP and RTC6705, LED strip, beeper and DShot beacon, ESC sensor, BLHeli and ESC serial passthrough, RunCam, camera control keys, gimbal, PINIO, race transponder, GPS lap timer, real-time clock, software serial ports, USB virtual serial port and joystick
- **Scheduler**: cooperative scheduler with Betaflight's task set

## Differences from Betaflight

adaflight keeps the operation order of Betaflight's code, so a host build of each gives the same results for the same inputs. `DIVERGENCES.md` lists every place where adaflight differs on purpose. Most of them keep a value in range where Betaflight's result is undefined, overflows or reads outside a buffer. Some fix Betaflight bugs found while porting, and [`docs/upstream/`](docs/upstream/README.md) has a write-up of each for Betaflight.

## Building and testing

[Alire](https://alire.ada.dev) provides the compiler and the prover.

    cd core && alr build                      # build the core
    cd tests && alr build && ./bin/vector_check vectors
    CORE=release bash test.do                 # vectors on release cores
    bash target.do                            # STM32F4 image, BOARD names the board (CLRACINGF4 when unset)
    CRATE=stm32f7 bash target.do              # STM32F7 image, KAKUTEF7 when BOARD is unset
    CRATE=stm32h7 bash target.do              # STM32H743 flight image and bring-up image, MATEKH743 when BOARD is unset
    CRATE=at32f4 bash target.do               # AT32F435 flight image and bring-up image, BETAFPVF435 when BOARD is unset
    bash host.do                              # host image, checked over its UART1 TCP port
    bash hostwing.do                          # host images without flight plan: multirotor, then wing
    bash prove.do                             # SPARK proof of the core
    bash verify.do                            # every gate, cheapest first

A change is finished when `verify.do` passes.

Feature selection, board flashing and host image: [`docs/building.md`](docs/building.md).
Host image simulator link (flight dynamics in, sticks in, motors out, clock rate): [`docs/building.md`](docs/building.md).

## Verification

- Every unit in `core/` is SPARK and proved free of run-time errors at Silver or Gold, except the bodies outside SPARK that `DESIGN.md` names. Those are the accurate power (D15), the rescue's arctangent (D83), the configuration codec (D166) and the configuration fix's call sequence (D167). The proof gate counts such bodies on every run.
- No `pragma Assume` and no justified suppression. `prove.do` counts both on every run.
- Pull requests prove the units whose sources they changed and the units that depend on a changed specification (`tools/changed-units.py`). A nightly run proves every core unit in parallel groups. Both prove a generic unit through its instantiations, with the GNATprove release that `core/alire/alire.lock` names.
- Continuous integration runs an OMNIBUSF4 image with a CRSF receiver under Renode (`tools/bench/bench.py`). It fails when gyro, filter and PID tasks and interrupt handlers together exceed their instruction budget per gyro sample, or when the receiver task's average per run exceeds its own. It also fails on wrong gyro values, on a clock that does not count from reset, on a lost receiver byte, on frames that the receiver task misses and on an overrun that stops the flight loop.
- Continuous integration also starts STM32H743, STM32H730 and AT32F435 bring-up images under Renode (`tools/bench/echo.py`). Each has to return every byte that UART1 receives. An STM32H7 image starts there with its core on PLL1 at 480 MHz, a clock that a boot loader can leave. It has to set its own core clock, and its timers have to count 1,000 ticks per second.
- Continuous integration starts packed STM32F405, STM32F411 and STM32F722 images under Renode as well (`tools/bench/unpacked.py`). At `adainit`, memory that start-up unpacked has to equal each image's sections.
- Ported functions keep the operation order of their Betaflight originals, so the host build reproduces their results bit for bit. The vector checker reports the distance in representable values for every case, and each deliberate difference has a declared tolerance and a line in `DIVERGENCES.md`.
- Vectors under `tests/vectors` were recorded from a host build of Betaflight at commit af0638839 by a tool outside this repository.
- Continuous integration runs vectors on a core with run-time checks and assertions, and on release cores with link-time optimization. Both are native builds. Bit-banged DShot setup vectors also run on cores with STM32H7's and AT32F435's timer and DMA tables.

## Repository layout

| Path | Contents |
|---|---|
| `core/` | SPARK library crate `adaflight_core`: the proved, hardware-independent core |
| `tests/` | Host crate `adaflight_tests`: replays `tests/vectors` through the core |
| `targets/stm32f4/` | Alire crate `adaflight_stm32f4`: the core on STM32F4 boards with the platform drivers |
| `targets/host/` | Alire crate `adaflight_host`: the STM32F4 flight software on the host, with its UARTs on TCP |
| `tools/` | Repository tooling: changed units for CI, GNATprove runner with its prover group library, markdown rendering check, board package generator, flight loop benchmark, UART check and unpack check under Renode (`tools/bench`) |
| `tools/dfu/` | Alire crate `adaflight_dfu`: flashes images through the STM32 bootloader over USB, its descriptor parsing, erase plan and requests in SPARK |
| `tools/msp/` | Alire crate `adaflight_msp`: sends MSP requests to a flight controller on a serial port or a TCP port, dumps every read command, and backs up, restores and compares a configuration through its command line, with frame encoding, reply decoding, request exchange and command line reads in SPARK |
| `third_party/` | Third-party material with its license and source, and the board configuration repository as a pinned submodule |
| `docs/upstream/` | Write-ups of Betaflight bugs that adaflight fixes |
| `style.do`, `test.do`, `target.do`, `host.do`, `hostwing.do`, `prove.do`, `verify.do` | The gates, runnable with `bash` or `redo` |
| `DESIGN.md` | Numbered design decisions with their reasons |
| `DIVERGENCES.md` | Every place where adaflight differs from Betaflight on purpose |
| `ROADMAP.md` | Phases and the coverage of Betaflight's source areas |

## License

GPL-3.0-or-later. See `LICENSE`.

`core/src/adaflight-bmi270_config.ads` contains Bosch Sensortec's BMI270 configuration file under BSD-3-Clause license. `third_party/bosch-bmi270` contains that license and names the source.
