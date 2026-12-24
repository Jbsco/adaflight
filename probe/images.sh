#!/bin/bash
# images.sh OUT SPEC...: one OMNIBUSF4 image per SPEC (name:commit, or name:commit:switch for one more link switch), kept
# as OUT/name with sector0.bin, code.bin and image.elf, and its bench.
out=$1; shift; mkdir -p "$out"
for spec in "$@"; do
  IFS=: read -r name c flag <<< "$spec"
  git cat-file -e "$c^{commit}" 2> /dev/null || git fetch -q --depth 1 origin "$c" || { echo "$c: not fetched"; continue; }
  git checkout -q --force --detach "$c" && git submodule -q update --init third_party/board-configs
  if [ -n "$flag" ]; then
    sed -i "s|\"-flto-partition=one\", \"-Os\",|\"-flto-partition=one\", \"-Os\", \"$flag\",|" targets/stm32f4/adaflight_stm32f4.gpr
    grep -q -- "\"$flag\"" targets/stm32f4/adaflight_stm32f4.gpr || { echo "IMAGE $name: $flag not set"; continue; }
  fi
  BOARD=OMNIBUSF4 bash target.do > "$out/$name.log" 2>&1; r=$?
  echo "IMAGE $name ${c:0:8} ${flag:-plain} exit $r $(grep -o '^target: code .*' "$out/$name.log" | tail -n 1)"
  if [ $r = 0 ]; then
    mkdir -p "$out/$name" && cp targets/stm32f4/bin/sector0.bin targets/stm32f4/bin/code.bin "$out/$name/" \
      && cp targets/stm32f4/bin/adaflight_stm32f4 "$out/$name/image.elf"
    sha256sum "$out/$name/code.bin" "$out/$name/sector0.bin"
    ( cd targets/stm32f4 && alr -n exec -- python3 ../../tools/bench/bench.py --renode ~/renode/renode bin/adaflight_stm32f4 ) \
      > "$out/$name.bench" 2>&1; echo "bench exit $?"
    grep '^bench:' "$out/$name.bench" | sed "s/^/SPEED $name /"
  fi
  git checkout -q --force HEAD -- targets
done
