#!/bin/bash
# share.sh PART. share: native release cores and board images in one tree, by turns, since both keep their core objects in
# core/obj/release: a board image before and after native builds, and a native pass after a board build. denom: flight
# loop bench of two commits with a PID loop divider of 1.
set -o pipefail
part=$1; cd "$(git rev-parse --show-toplevel)" || exit 1
image() { # NAME BOARD
  BOARD=$2 bash target.do > "$1.log" 2>&1 || { tail -n 20 "$1.log"; exit 1; }
  cp targets/stm32f4/bin/adaflight_stm32f4 "$1.elf"; grep -o '^target: code .*\|.* bytes of flash left' "$1.log" | tail -n 2
}
same() { # A B: bytes that differ in loaded sections, and where
  ( cd targets/stm32f4 && for f in "$1" "$2"; do alr -n exec -- arm-eabi-objcopy -O binary "../../$f.elf" "../../$f.bin"; done )
  ls -l "$1.bin" "$2.bin" | awk '{print $5, $9}'
  echo "bytes that differ: $(cmp -l "$1.bin" "$2.bin" | wc -l)"; cmp -l "$1.bin" "$2.bin" | awk '{print $1}' | head -n 30 | tr '\n' ' '; echo
}
case $part in
share)
  for b in OMNIBUSF4 GEPRCF411; do
    git clean -fdxq -e '*.elf' -e '*.bin' -e '*.log' -e '/alire_install' . && command -v alr || exit 1
    echo "== $b in a clean tree"; image "$b-a" $b
    echo "== native release cores"; CORE=release bash test.do 2>&1 | grep -E '^test:|all cases|FAILURES|error'
    echo "== $b after native builds"; image "$b-b" $b; same "$b-a" "$b-b"
    echo "== native release cores after a board build"; CORE=release bash test.do 2>&1 | grep -E '^test:|all cases|FAILURES|error'
  done ;;
denom)
  mkdir -p ~/renode out
  curl -sSL https://github.com/renode/renode/releases/download/v1.17.0/renode-1.17.0.linux-portable.tar.gz | tar xz --strip-components=1 -C ~/renode
  for c in 5af357b62db94546da954681052a4d9ae04e09df 81b49bf447405b30171a756d5cd798adb6477c6f; do
    git fetch -q --depth 1 origin "$c" && git checkout -q --force --detach "$c" \
      && git submodule -q update --init third_party/board-configs || exit 1
    sed -i 's/Pid_Process_Denom := H.PID_Denom;/Pid_Process_Denom := 1;/' core/src/adaflight-board_info.adb; git diff --stat | tail -n 1
    image "out/${c:0:8}" OMNIBUSF4
    ( cd targets/stm32f4 && alr -n exec -- python3 ../../tools/bench/bench.py --renode ~/renode/renode bin/adaflight_stm32f4 ) \
      | sed "s/^/${c:0:8} /"
    git checkout -q --force .
  done ;;
esac
