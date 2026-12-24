#!/bin/bash
# boards.sh PROBE OUT K N: the images of boards.txt whose number is K modulo N. A line is: name, crate, board, where the
# switches go (link: the linker's alone, all: every compile too), switches, those behind a slash to the linker alone. An OMNIBUSF4 image also runs the bench.
probe=$1 out=$2 k=$3 n=$4; mkdir -p "$out"
top=$PWD i=0
while read -r name crate board where flags; do
  [ -n "$name" ] || continue
  i=$((i + 1)); [ $((i % n)) = "$k" ] || continue
  cd "$top" && git checkout -q --force HEAD -- core targets
  # Switches behind a slash go to the linker alone.
  every=${flags%%/*} last=""; case $flags in */*) last=${flags#*/} ;; esac
  [ "$where" = link ] && last="$every $last" every=""
  gpr="targets/$crate/adaflight_$crate.gpr"
  for f in $every; do sed -i "s|\"-Os\",|\"-Os\", \"$f\",|" "$gpr" core/alire.toml "targets/$crate/alire.toml"; done
  for f in $last; do sed -i "s|\"-Os\",|\"-Os\", \"$f\",|" "$gpr"; done
  for f in $every; do for t in core/alire.toml "targets/$crate/alire.toml"; do
    grep -q -- "\"$f\"" "$t" || { echo "SIZE $name: $f not in $t"; continue 3; }; done; done
  for f in $every $last; do grep -q -- "\"$f\"" "$gpr" || { echo "SIZE $name: $f not in $gpr"; continue 2; }; done
  b=$SECONDS
  CRATE=$crate BOARD=$board bash target.do > "$out/$name.log" 2>&1; r=$?
  echo "SIZE $name exit $r $(grep -o '[-0-9]* bytes of flash left' "$out/$name.log" | tail -n 1) | $(grep -o '^target: code .*' "$out/$name.log" | tail -n 1) \
| $(grep -o '^stackdepth: start.*' "$out/$name.log" | tail -n 1 | cut -c1-70) | $((SECONDS - b)) s | $board $where $flags"
  [ $r = 0 ] || grep -m 2 'error\|overflow' "$out/$name.log" | cut -c1-200
  if [ "$board" = OMNIBUSF4 ] && [ $r = 0 ]; then
    cp targets/stm32f4/bin/adaflight_stm32f4 "$out/$name.elf"
    ( cd targets/stm32f4 && alr -n exec -- python3 ../../tools/bench/bench.py --renode ~/renode/renode bin/adaflight_stm32f4 ) \
      > "$out/$name.bench" 2>&1; echo "bench exit $?"
    grep '^bench:' "$out/$name.bench" | sed "s/^/SPEED $name /"
  fi
done < "$probe/boards.txt"
