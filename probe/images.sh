#!/bin/bash
# images.sh OUT SPEC...: one OMNIBUSF4 image per SPEC (name:commit:shift). All code after the vector tables starts shift
# bytes later, in sector 0 and in the code region, so each function moves within its 16-byte flash line.
out=$1; shift; mkdir -p "$out"
for spec in "$@"; do
  IFS=: read -r name c by <<< "$spec"
  git cat-file -e "$c^{commit}" 2> /dev/null || git fetch -q --depth 1 origin "$c" || { echo "$c: not fetched"; continue; }
  git checkout -q --force --detach "$c" && git submodule -q update --init third_party/board-configs
  python3 - "$by" <<'PY' || { echo "IMAGE $name: script not edited"; continue; }
import sys
p = "targets/stm32f4/ld/adaflight-stm32f4.ld"
t = open(p).read()
for old in ("  .text0 :\n  {\n", "    *libgnarl.a:handler.o(.text)\n"):
    assert t.count(old) == 1, old
    t = t.replace(old, old + "    . = . + %d;\n" % int(sys.argv[1]))
open(p, "w").write(t)
PY
  BOARD=OMNIBUSF4 bash target.do > "$out/$name.log" 2>&1; r=$?
  echo "IMAGE $name ${c:0:8} shift $by exit $r $(grep -o '^target: code .*' "$out/$name.log" | tail -n 1)"
  if [ $r = 0 ]; then
    mkdir -p "$out/$name" && cp targets/stm32f4/bin/sector0.bin targets/stm32f4/bin/code.bin "$out/$name/" \
      && cp targets/stm32f4/bin/adaflight_stm32f4 "$out/$name/image.elf"
    sha256sum "$out/$name/code.bin" "$out/$name/sector0.bin"
    ( cd targets/stm32f4 && alr -n exec -- arm-eabi-nm "$out/$name/image.elf" ) | grep -iE 'filter|run_gyro|scheduler' | sort | head -n 12
  else tail -n 12 "$out/$name.log"; fi
  git checkout -q --force HEAD -- targets
done
