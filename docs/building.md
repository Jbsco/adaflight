# Building and flashing

The STM32F4 crate builds STM32F405, STM32F411 and STM32F446 boards, the STM32F7 crate STM32F722 and STM32F745 boards. The board's MCU sets the image's features through its flash size. A board with 1024 KB or more builds every feature but the flight plan. A 512 KB board leaves out menu system, gimbal control, rangefinders, optical flow, pitot, OLED dashboard, LED strip, race transponder, software serial ports, SD card logging, iBus, LTM and MAVLink telemetry, Jeti EX Bus, SUMD, SUMH and MAVLink receivers. It also leaves out the board crate's run-time checks.

The STM32H7 crate builds the flight image for STM32H743 and STM32H730 boards and a bring-up image beside it: `CRATE=stm32h7 bash target.do`, MATEKH743 by default. No H7 board has run either yet.

The AT32F4 crate builds a bring-up image for AT32F435 boards that sends a banner on UART1 at 115200 baud, echoes what it receives and blinks the board's first LED: `CRATE=at32f4 bash target.do`, BETAFPVF435 by default. No AT32 board has run it yet.

The bring-up image blinks an LED, echoes UART1 at 115200 baud, reports rising edges on the first gyro's interrupt pin, counts timer updates, copies memory by DMA and prints ADC readings each second. It also reads the second gyro's identity over SPI4, keeps a marker block in its configuration sector and echoes its USB serial port. An R on UART1 makes a request in the backup registers and resets, to check that the next start finds it, and a BMP180's identifier is read over I2C4. An SD card on SDMMC1 is identified and its block 0 read.

A board builds its compass and barometer only when its configuration names them, and a board of any size its flash chip only when its configuration names one.

A 512 KB board keeps its flight log only when its configuration names a flash chip. SD card logging is left out at that size, so a board with an SD card alone would have no log storage. `FEATURES=+blackbox,+sd_card` builds both where flash allows. An STM32F411 or STM32F446 board leaves its flight log and its flash chip code out, since no such image fits its flash with them. `FEATURES=+blackbox` selects them again for a build that makes room another way.

A 512 KB board with a compass, a barometer and a flash chip of its own leaves the GPS out, since a board's own hardware comes before a peripheral its owner may not have. `FEATURES=+gps,-compass` is one selection that fits.

An STM32F411 or STM32F446 board leaves the servos and the GPS, with its rescue, altitude hold and position hold, out. A 512 KB board also leaves out debug values. A 512 KB board with a CC2500 leaves out FlySky receivers. A board whose default receiver is a FlySky one has an A7105, so its 512 KB build has those receivers and leaves the CC2500 families out, as `FEATURES=-cc2500_receiver,+flysky_receiver` does on another board.

A build without a feature leaves it out of command line, settings and MSP. A name in brackets below is a feature of the `feature` command. It is unavailable in such a build, and loading or saving settings turns it off.

- Servos (`SERVO_TILT`, `CHANNEL_FORWARDING`): no `servo` or `smix` command, no servo setting and no servo pin, and MSP servo writes change nothing. It offers no CAMSTAB mode.
- LED strip (`LED_STRIP`): no `led`, `color` or `mode_color` command, no LED strip setting and no LED strip pin, and MSP answers LED writes as unknown. It offers no LEDLOW mode.
- GPS (`GPS`): no `gpspassthrough` command, no GPS lines in `status` and `env`, no GPS, rescue or hold setting, and MSP answers GPS messages as unknown. Loading settings also clears a stored GPS rescue switch and failsafe GPS rescue procedure.
- SD card: no `sd_info` command, no SD card line in `status`, no SD card setting and no SD card pin.
- Flight log: no SD card, flash chip or mass storage mode. Its command line has no `msc` command, no flight log, storage or mass storage setting and no mass storage pin. It offers no flight log mode, and MSP answers flight log writes and flash erase as unknown.
- Flash chip: no `flash_erase`, `flash_info`, `flash_read`, `flash_scan` or `flash_write` command, no flash bus setting and no flash chip pin. It offers no BLACKBOX ERASE mode, and MSP answers flash erase as unknown.
- Compass: no compass line in `peripherals`, no compass setting and no compass pin. MSP answers compass configuration writes and compass calibration as unknown, and sensor writes pass over compass fields. It offers no MAG mode.
- Barometer: no barometer line in `peripherals`, no barometer setting and no barometer pin. MSP sensor writes pass over barometer fields.
- Gimbal control: no gimbal setting.
- MAVLink telemetry: no MAVLink receiver and no `mavlink_*` setting.
- iBus telemetry: no `ibus_sensor` setting.
- Software serial ports (`SOFTSERIAL`): no software serial pin, and board information over MSP reports none.
- OLED dashboard (`DISPLAY`): no dashboard setting.
- Race transponder (`TRANSPONDER`): no transponder setting and no transponder pin, and MSP lists no provider and answers its write as unknown.
- Pitot sensor: no pitot setting, and MSP sensor writes pass over its hardware field.
- Rangefinders (`RANGEFINDER`, `OPTICALFLOW`): no optical flow, no rangefinder or optical flow setting and no sonar pin. MSP sensor writes pass over rangefinder and optical flow fields. Without barometer as well, no `blackbox_disable_alt`.
- SPI receiver (`RX_SPI`): only boards whose configuration names a radio chip have one. Its settings stay in every build.

No board builds the flight plan unless `FEATURES` names `Flight_Plan`: its executor with rescue plans, its `waypoint` command, its settings, its mode boxes, its OSD map and its MAVLink mission protocol. Without it the GPS rescue is a flight mode of its own.

No board builds mass storage mode unless `FEATURES` names `Mass_Storage`. That mode shows a flash chip's flight logs to a USB host as a read-only disk after `msc`, an MSP reboot or the on-screen menu asks for it. STM32F4 and STM32F7 boards serve that disk over their full-speed USB port. No board has run this mode yet.

`FEATURES` adds or removes features by name, `FLASH_KB` sets the flash size instead, and `tools/featuregen.py` lists the features. `featuregen.py --json` prints a board's features with their defaults for a configurator, and `target.do` reports the code file's size against its flash region. A build past that region fails and names the overflow in bytes. `tools/featuresize.py BOARD` measures each feature's flash cost on a board, a build per feature, for a configurator's fit bar:

    FEATURES="-Menus" bash target.do          # every default feature but the menu system
    FEATURES="+Flight_Plan" bash target.do    # with the flight plan
    FLASH_KB=512 bash target.do               # the features of a 512 KB board
    FEATURES="+Menus" FLASH_KB=512 bash target.do   # a 512 KB board with its menu system
    FLASH_KB=512 bash host.do                 # the host smoke on those features

`BOARD_DEFINES` adds defines to a board's own, each as `NAME=VALUE`, for pins, ports and defaults. Features still follow that board's configuration and `FEATURES`:

    BOARD=OMNIBUSF4 BOARD_DEFINES=SERIALRX_UART=SERIAL_PORT_USART1 bash target.do   # its serial receiver on UART1

`tools/boardsurvey.py` builds one board from each set of boards that share an MCU and features, with a second from a set of ten or more. It prints each build's code size, its overflow or its failure, and `--list` prints those sets.

`target.do` also checks each image's deepest call paths against its main stack. `tools/stackdepth.py` adds up function frames along each path from start-up and fails a build whose path leaves less than 1,024 bytes of stack. In a packed image, unpacking must fit above its model and elaboration above boot code. Run it by hand with `--paths N` to list further paths from start-up, each the deepest one that avoids the largest frame of those listed before it.

It also checks interrupt handlers against the run-time library's interrupt stack, which nested handlers share: a context switch, one handler of each priority and an alarm, each with its exception frame, must leave 256 bytes. Gyro interrupt lines, UARTs and the motors' DMA streams enter their handlers straight from the vector table, so a build also fails where one of those handlers can reach a routine of that library other than its last chance handler.

An image is flashed through the STM32 bootloader over USB with the board in DFU mode. `target.do` writes two flash files beside the image. `sector0.bin` contains the vector table and the code placed beside it in sector 0. `code.bin` contains the code from sector 2: 0x08008000, or 0x08010000 on an F745 or F746. Sector 1 keeps the configuration, and neither file writes it. `target.do` also writes `adaflight_stm32f4.hex` or `adaflight_stm32f7.hex`, both files as one Intel HEX image with the configuration sector left out, for a configurator's local firmware flash.

A 512 KB STM32F7 build packs its cold tables, initialized data, elaboration code and part of its command line code: they run from RAM, and their compressed stream follows the code in flash, unpacked at start. Its ITCM code is a second stream, unpacked into ITCM. Packed code has absolute branch and link targets, so calls of one subprogram pack alike, and start-up turns them back into offsets. A 512 KB STM32F4 build packs its initialized data and elaboration code only, and its tables stay in flash. `target.do` reports the flash left, or the overflow.

A 512 KB STM32F7 build also packs the code that handles command lines, lists the configuration and runs the commands `serial` and `dma`. If main RAM overflows with a selection's features, `target.do` builds again with those two commands in flash, and about 2 KB less flash is left. If main RAM still overflows, a third build has all of that code in flash, and about 6 KB less is left. Set `COMMANDS_IN_FLASH=1` or `DISPATCH_IN_FLASH=1` to build either way at once.

`tools/dfu` builds `adaflight_dfu`, which flashes both files in one run. It reads a flash layout from the bootloader, erases only pages the files write into, writes them, compares a read back and starts the image. A directory argument names a directory with `sector0.bin` and `code.bin`, which go at the flash's start and from its third page. Files with addresses suit any other layout. It needs libusb 1.0 and access to USB device 0483:df11:

    cd tools/dfu && alr build
    bin/adaflight_dfu ../../targets/stm32f7/bin
    bin/adaflight_dfu code.bin@0x08008000 sector0.bin@0x08000000

A read protected flash stops a run before any erase. `--unprotect` removes protection, which erases all flash, configuration included, and resets a bootloader. Flash again once a board is back in DFU mode.

dfu-util flashes one file per run. A bootloader leaves through the address of its last write, so `sector0.bin` goes last:

    cd targets/stm32f4/bin
    dfu-util -a 0 -s 0x08008000 -D code.bin
    dfu-util -a 0 -s 0x08000000:leave -D sector0.bin

The image serves the board's USB port as a virtual serial port, where a configurator connects, and answers the firmware variant `ADFL`. The stock configurator opens its command line tab alone for that variant; [adaflight-configurator](https://github.com/Jbsco/adaflight-configurator) accepts it with the full tabs.

The host image runs the board's flight software on Linux, with each UART as a TCP server on port 5760 plus its number and its software serial ports on 5767 and 5768. An ESC serial link's ESC line is port 5769. A configurator connects to the virtual serial port at `tcp://localhost:5780` or to UART1 at `tcp://localhost:5761`, and a receiver's frames go to its UART's port, UART3 at 5763 in `tools/host-smoke.py`. A save or a reboot ends the process, so a loop starts it again:

    cd targets/host && alr build
    while ./bin/adaflight_host; do :; done

`BOARD` names the host image's board, CLRACINGF4 when unset, and `BOARD_DEFINES` adds to its defines as in a board's image:

    BOARD=LUXF4OSD BOARD_DEFINES="DEFAULT_ALIGN_BOARD_YAW=90" alr build

With `ADAFLIGHT_SIMULATOR=gazebo` or `legacy`, the host image links to a flight simulator over UDP. Flight dynamics packets arrive on port 9003 and feed the virtual gyro and accelerometer, and the attitude estimate runs on them. `ADAFLIGHT_SIMULATOR_ATTITUDE=direct` takes each packet's attitude instead. Motor packets go to ports 9002 and 9001 of the simulator, at `127.0.0.1` or the address after a comma (`gazebo,192.168.1.5`). The virtual barometer takes its pressure from the packets, the virtual compass its field from their attitude, and `set gps_provider = VIRTUAL` takes the GPS solution from them.

`feature -RX_SERIAL` with `feature RX_UDP` takes the sticks from packets of sixteen pulses on port 9004. A serial receiver feature left on wins. With `motor_pwm_protocol = PWM` the motor outputs return as speed and raw packets, one pair per flight dynamics packet. Packet timestamps set the image's clock rate: a simulator at half speed slows flight software with it.

The configuration is kept in `adaflight-eeprom.bin` in the working directory, or in the file `ADAFLIGHT_EEPROM` names. With the OSD on, its screen is written to `adaflight-osd.txt`, or to the file `ADAFLIGHT_OSD_SCREEN` names. A second file, with `.codes` added to that name, has each character's code. With `ADAFLIGHT_BEEPER_LOG` set, each change of the beeper's state is written to the file it names, as a time in milliseconds and 1 or 0. `ADAFLIGHT_START_STALL_MS` pauses the image that many milliseconds between start-up and its first scheduler pass, for a check of its start on a busy host.

## MSP client

`tools/msp` builds `adaflight_msp`, which sends MSP requests to a flight controller on a serial device or a TCP port, as the host image's. `request` sends one command with an optional payload in hexadecimal and prints its reply's payload. `dump` sends every read command and prints a line per command: its name, its code and its reply, `refused` or `no reply`. `request` sends writes as well as reads, so check a command code before sending it to a board.

    cd tools/msp && alr build
    bin/adaflight_msp request /dev/ttyACM0 2
    bin/adaflight_msp dump tcp:127.0.0.1:5761

`backup` prints a board's configuration as its command line lists it with `diff all`, or with `dump all` when `all` follows the target. `restore` sends a backup file's lines to the command line in order and saves when no line fails. After a failed line it prints that line with its error and saves nothing. It reports a save once the board prints its restart, which follows the write of its configuration. When a board closes its port after `save` with no error, `restore` says so and exits with 0. Every other end is a failure.

`diff` compares two backup files setting by setting and exits with 1 when they differ. `backup` and `restore` each restart the board. A `dump all` backup of an older image can list `NONE` for each UART and I2C pin. Remove those `resource` lines before a restore. A backup that starts with `defaults nosave` replaces a board's whole configuration, and a file of a few lines changes those settings alone.

    bin/adaflight_msp backup /dev/ttyACM0 > before.txt
    bin/adaflight_msp restore /dev/ttyACM0 before.txt
    bin/adaflight_msp diff before.txt after.txt
