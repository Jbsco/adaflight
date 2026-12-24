#!/bin/bash
# image.sh SCRIPTS OUT KIND...: for each kind an OMNIBUSF4 image of the current tree, 0.8 s of its program counter under
# Renode from 9 s on, past the boot screen, and the instructions of each display step in it. The kind shown gives
# sixteen elements a visible default position first, plain changes nothing.
set -u
scripts=$1; out=$2; shift 2
top=$PWD
bad=0
for kind in "$@"; do
  cd "$top" && git checkout -q -- . || exit 2
  o="$out/$kind"; mkdir -p "$o"
  echo "== $kind $(date -u +%H:%M:%S)"
  [ "$kind" != shown ] || python3 "$scripts/shown.py" || { bad=1; continue; }
  BOARD=OMNIBUSF4 bash target.do > "$o/build.log" 2>&1 || { tail -n 40 "$o/build.log" | cut -c1-240; bad=1; continue; }
  grep -E '^target: code|^stackdepth:' "$o/build.log" | cut -c1-240
  cp targets/stm32f4/bin/adaflight_stm32f4 "$o/image.elf"
  cd targets/stm32f4 || exit 2
  alr -n exec -- arm-eabi-nm -S "$o/image.elf" > "$o/image.syms"
  alr -n exec -- arm-eabi-size -A "$o/image.elf" | head -n 30
  RENODE=$HOME/renode/renode alr -n exec -- python3 "$scripts/trace.py" "$top" "$o/image.elf" "$o/image.pcs" 0.8 9.0 \
    > "$o/trace.log" 2>&1 || { tail -n 20 "$o/trace.log" | cut -c1-240; bad=1; continue; }
  tail -n 1 "$o/trace.log"
  root=$(awk '{print $4}' "$o/image.syms" | grep 'flight__run_osd' | head -n 1)
  [ -n "$root" ] || root=$(awk '{print $4}' "$o/image.syms" | grep 'osd_frames__run' | head -n 1)
  echo "root ${root:-none}: $(awk '{print $4}' "$o/image.syms" | grep -E 'flight__run_osd|osd_frames__' | tr '\n' ' ')"
  python3 "$scripts/taskprof.py" "$o/image.pcs" "$o/image.syms" "$root" > "$o/prof.txt" || bad=1
  python3 "$scripts/taskruns.py" "$o/image.pcs" "$o/image.syms" "$root" 5 > "$o/runs.txt" || bad=1
  rm -f "$o/image.pcs"
  head -n 26 "$o/prof.txt" | cut -c1-130
  cut -c1-230 "$o/runs.txt"
done
cd "$top" && git checkout -q -- .
exit $bad
