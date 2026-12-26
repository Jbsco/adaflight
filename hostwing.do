#!/bin/bash
# Gate: host images without flight plan, each build followed by its checks.
# - multirotor build without servos, LED strip, SD card, flash chip, compass, barometer and rangefinders: no box, build
#   option, command, line or pin of these or of the flight plan. MAVLink telemetry sends streams and answers requests.
# - multirotor build without GPS, flight log, pitot sensor, OLED dashboard, race transponder, gimbal control, software
#   serial ports and iBus and MAVLink telemetry: no command, line, setting, message or pin of these, and no msc command
# - wing build: wing boxes, build options and settings, then a board's alignment, mixer and gyro axes in its readings
#   and fresh configuration
# - build for a board with a gyro alignment: readings turned by it
# - build for a board with two gyros: both run
# - build for a board with the MPU9250 driver alone: gyro start with it
set -e
cd "$(dirname "$0")/targets/host"
# Neither build has the flight plan, so the core project leaves it out here.
export ADAFLIGHT_FLIGHT_PLAN=off
ADAFLIGHT_WING=off ADAFLIGHT_SERVOS=off ADAFLIGHT_LED_STRIP=off ADAFLIGHT_SD_CARD=off ADAFLIGHT_FLASH_CHIP=off \
    ADAFLIGHT_COMPASS=off ADAFLIGHT_BAROMETER=off ADAFLIGHT_RANGEFINDER=off \
    FEATURES=-flash_chip,-servos,-led_strip,-sd_card,-compass,-barometer,-rangefinder alr -n build
python3 ../../tools/host-plan-off-check.py bin/adaflight_host
python3 ../../tools/host-servo-off-check.py bin/adaflight_host
python3 ../../tools/host-led-off-check.py bin/adaflight_host
python3 ../../tools/host-sd-off-check.py bin/adaflight_host
python3 ../../tools/host-flash-off-check.py bin/adaflight_host
python3 ../../tools/host-compass-off-check.py bin/adaflight_host
python3 ../../tools/host-baro-off-check.py bin/adaflight_host
python3 ../../tools/host-rangefinder-off-check.py bin/adaflight_host
cp bin/adaflight_host bin/adaflight_host_gps
ADAFLIGHT_WING=off ADAFLIGHT_GPS=off ADAFLIGHT_SD_CARD=off ADAFLIGHT_BLACKBOX=off ADAFLIGHT_PITOT=off \
    ADAFLIGHT_DASHBOARD=off ADAFLIGHT_TRANSPONDER=off ADAFLIGHT_GIMBAL=off ADAFLIGHT_SOFT_SERIAL=off \
    ADAFLIGHT_IBUS_TELEMETRY=off ADAFLIGHT_MAVLINK_TELEMETRY=off \
    FEATURES=-gps,-blackbox,-pitot,-dashboard,-transponder,-gimbal,-soft_serial,-ibus_telemetry,-mavlink_telemetry \
    alr -n build
python3 ../../tools/host-gps-off-check.py bin/adaflight_host bin/adaflight_host_gps
python3 ../../tools/host-blackbox-off-check.py bin/adaflight_host
python3 ../../tools/host-pitot-off-check.py bin/adaflight_host
python3 ../../tools/host-dashboard-off-check.py bin/adaflight_host
python3 ../../tools/host-transponder-off-check.py bin/adaflight_host
python3 ../../tools/host-gimbal-off-check.py bin/adaflight_host
python3 ../../tools/host-soft-serial-off-check.py bin/adaflight_host
python3 ../../tools/host-ibus-telemetry-off-check.py bin/adaflight_host
python3 ../../tools/host-mavlink-telemetry-off-check.py bin/adaflight_host
BOARD_DEFINES="$(python3 ../../tools/host-axes-check.py --defines)" FEATURES=+wing,+flash_chip alr -n build
python3 ../../tools/host-wing-check.py bin/adaflight_host
python3 ../../tools/host-axes-check.py bin/adaflight_host
BOARD=LUXF4OSD FEATURES=+wing,+flash_chip alr -n build
python3 ../../tools/host-board-check.py bin/adaflight_host
BOARD=IFLIGHT_F405_TWING FEATURES=+wing,+flash_chip alr -n build
python3 ../../tools/host-two-gyro-check.py bin/adaflight_host
ADAFLIGHT_WING=off BOARD=SPARKY2 FEATURES=+flash_chip alr -n build
python3 ../../tools/host-gyro-check.py --align CW270 bin/adaflight_host MPU9250
echo "hostwing: ok"
