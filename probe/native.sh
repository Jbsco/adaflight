#!/bin/bash
# native.sh OUT KIND PART SWITCHES...: the core as a board image has it, linked as one unit with the switches, on the
# runner itself: every vector (KIND vectors) or one part of the host smoke (KIND host).
set -u
out=$1 kind=$2 part=$3; shift 3; mkdir -p "$out"
list='"-flto", "-flto-partition=one", "-Os"'; for f in "$@"; do list="$list, \"$f\""; done
if [ "$kind" = vectors ]; then d=tests gpr=tests/adaflight_tests.gpr; else d=targets/host gpr=targets/host/adaflight_host.gpr; fi
sed -i 's/^adaflight_core = "validation"/adaflight_core = "release"/' $d/alire.toml
grep -q '^adaflight_core = "release"' $d/alire.toml || exit 2
sed -i "s|^   package Binder is|   package Linker is\n      for Default_Switches (\"Ada\") use ($list);\n   end Linker;\n\n   package Binder is|" $gpr
if [ "$kind" = host ]; then
  extra=""; for f in "$@"; do extra="$extra\"$f\", "; done
  printf '\n[build-switches]\n"*".optimization = ["-Os", FLAGS"-gnatn", "-ffunction-sections", "-fdata-sections", "-flto", "-ffat-lto-objects"]\n' | sed "s|FLAGS|$extra|" >> $d/alire.toml
fi
for f in "$@"; do sed -i "s|\"-Os\",|\"-Os\", \"$f\",|" core/alire.toml; done
git diff | cat
( cd $d && alr -n toolchain --select gnat_native=16.1.0 ) || exit 2
if [ "$kind" = vectors ]; then
  ( cd tests && alr -n build ) > "$out/build.log" 2>&1 || { tail -n 40 "$out/build.log" | cut -c1-240; exit 1; }
  ( cd tests && ulimit -s 65536; ./bin/vector_check vectors ) > "$out/check.log" 2>&1; r=$?
  echo "NATIVE vectors ${*:-base}: exit $r, $(wc -l < "$out/check.log") lines"; tail -n 3 "$out/check.log" | cut -c1-200
  sed -E 's/[0-9]+/N/g' "$out/check.log" | sort | uniq -c | sort -rn | head -n 15 | cut -c1-200
  exit $r
fi
( cd tools/msp && alr -n build ) > /dev/null 2>&1 || { echo "tools/msp does not build"; exit 2; }
( cd targets/host && FEATURES=+flash_chip,+mass_storage alr -n build ) > "$out/build.log" 2>&1 \
  || { tail -n 40 "$out/build.log" | cut -c1-240; exit 1; }
size targets/host/bin/adaflight_host
python3 -u tools/host-smoke.py targets/host/bin/adaflight_host "$part" > "$out/part$part.log" 2>&1; r=$?
echo "NATIVE host part $part ${*:-base}: exit $r, $(grep -c '^PASS' "$out/part$part.log") passed"
grep '^FAIL' "$out/part$part.log" | cut -c1-700
tail -n 2 "$out/part$part.log" | cut -c1-300
exit $r
