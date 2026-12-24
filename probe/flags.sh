#!/bin/bash
# flags.sh PROBE OUT K N: one tight STM32F722 image for each variant of flags.txt whose number is K modulo N.
probe=$1 out=$2 k=$3 n=$4; mkdir -p "$out"
i=0
while read -r name flags; do
  [ -n "$name" ] || continue
  i=$((i + 1)); [ $((i % n)) = "$k" ] || continue
  git checkout -q --force HEAD -- core targets
  if [ -n "$flags" ]; then
    list=""; for f in $flags; do list="$list \"$f\","; done
    for t in core/alire.toml targets/stm32f7/alire.toml targets/stm32f7/adaflight_stm32f7.gpr; do
      sed -i "s|\"-Os\",|\"-Os\",$list|" $t; grep -q -- "${flags%% *}" $t || { echo "SIZE $name not applied in $t"; continue 2; }
    done
  fi
  b=$SECONDS
  CRATE=stm32f7 BOARD=HOBBYWING_XROTORF7CONV bash target.do > "$out/$name.log" 2>&1; r=$?
  echo "SIZE $name exit $r $(grep -o '; [-0-9]* bytes of flash left' "$out/$name.log" | tail -n 1) \
$(grep -o 'range [0-9]* -> [0-9]*' "$out/$name.log" | tail -n 1) $(grep '^datapack' "$out/$name.log" | grep -o 'ITCM.*' | tail -n 1 | cut -c1-60) \
$(grep '^stackdepth: \(start\|interrupts\)' "$out/$name.log" | cut -c1-60 | tr '\n' ' ') $((SECONDS - b)) s | $flags"
  [ $r = 0 ] || grep -m 2 'error\|overflow' "$out/$name.log" | cut -c1-200
  if [ "$name" = base ]; then cp targets/stm32f7/bin/adaflight_stm32f7 "$out/base.elf"; fi
done < "$probe/flags.txt"
