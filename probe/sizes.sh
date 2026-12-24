#!/bin/bash
# sizes.sh OUT COMMIT...: default images of the tightest 512 KB STM32F722 boards at each commit, with the flash that
# each one leaves.
out=$1; shift; mkdir -p "$out"
for c in "$@"; do
  git cat-file -e "$c^{commit}" 2> /dev/null || git fetch -q --depth 1 origin "$c" || { echo "$c: not fetched"; continue; }
  git checkout -q --force --detach "$c" && git submodule -q update --init third_party/board-configs
  for b in HOBBYWING_XROTORF7CONV JHEF722HD SPEDIXF722; do
    CRATE=stm32f7 BOARD=$b bash target.do > "$out/${c:0:8}-$b.log" 2>&1; r=$?
    echo "SIZE ${c:0:8} $b exit $r $(grep -o '; [-0-9]* bytes of flash left' "$out/${c:0:8}-$b.log" | tail -n 1) \
$(grep -o 'range [0-9]* -> [0-9]*' "$out/${c:0:8}-$b.log" | tail -n 1) $(grep -o '^target: code .*' "$out/${c:0:8}-$b.log" | tail -n 1)"
  done
done
