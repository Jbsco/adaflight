#!/bin/bash
# samples.sh SCRIPTS OUT gyro|fport: samples of one smoke check on a host image of the current tree. gyro prints the gyro
# task's row before and after a calibration. fport repeats a telemetry request beside busy processes on two processors.
set -u
scripts=$1; out=$2; kind=$3
mkdir -p "$out"
( cd targets/host && FEATURES=+flash_chip,+mass_storage alr -n build ) > "$out/build.log" 2>&1 \
  || { tail -n 40 "$out/build.log" | cut -c1-240; exit 2; }
if [ "$kind" = gyro ]; then
  python3 -u "$scripts/gyro-total.py" tools/host-smoke.py targets/host/bin/adaflight_host 12 2>&1 | tee "$out/gyro.log"
  exit "${PIPESTATUS[0]}"
fi
bad=0
for busy in 0 8 24; do
  taskset -c 0,1 python3 -u "$scripts/fport-load.py" tools/host-smoke.py targets/host/bin/adaflight_host 20 $busy 5 \
    > "$out/fport-$busy.log" 2>&1 || { tail -n 20 "$out/fport-$busy.log"; bad=1; }
  tail -n 1 "$out/fport-$busy.log"
  grep -o 'requests [0-9], last two chunks whole [A-Za-z]*' "$out/fport-$busy.log" | sort | uniq -c
done
exit $bad
