#!/bin/bash
# commits.sh OUT "COMMIT..." CRATE BOARD...: default images of each board at each commit: exit status, flash left or
# code size, the longest stack path, and the bench of an OMNIBUSF4 image.
out=$1 commits=$2 crate=$3; shift 3; mkdir -p "$out"
for c in $commits; do
  git cat-file -e "$c^{commit}" 2> /dev/null || git fetch -q --depth 1 origin "$c" || { echo "$c: not fetched"; continue; }
  git checkout -q --force --detach "$c" && git submodule -q update --init third_party/board-configs
  for b in "$@"; do
    l="$out/${c:0:8}-$b.log"
    CRATE=$crate BOARD=$b bash target.do > "$l" 2>&1; r=$?
    echo "SIZE ${c:0:8} $b exit $r $(grep -o '[-0-9]* bytes of flash left' "$l" | tail -n 1) | $(grep -o '^target: code .*' "$l" | tail -n 1)" \
      "| $(grep -o '^stackdepth: start.*' "$l" | tail -n 1 | cut -c1-90)"
    [ $r = 0 ] || grep -m 2 'error\|overflow' "$l" | cut -c1-200
    if [ "$b" = OMNIBUSF4 ] && [ $r = 0 ]; then
      ( cd targets/stm32f4 && alr -n exec -- python3 ../../tools/bench/bench.py --renode ~/renode/renode bin/adaflight_stm32f4 ) \
        > "$out/${c:0:8}-$b.bench" 2>&1; echo "bench exit $?"
      grep '^bench:' "$out/${c:0:8}-$b.bench" | sed "s/^/SPEED ${c:0:8} /"
    fi
  done
done
