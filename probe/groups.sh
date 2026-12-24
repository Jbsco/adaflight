#!/bin/bash
# groups.sh SCRIPTS OUT "EDIT..." GROUP...: smoke groups on a host image of the current tree, once per edit of its
# sources. The edit none changes nothing and must pass. Every other one must make a check fail. A group named partN is
# the smoke's part N.
set -u
scripts=$1; out=$2; edits=$3; shift 3
bad=0
( cd tools/msp && alr -n build ) > /dev/null 2>&1 || { echo "tools/msp does not build"; exit 2; }
for edit in $edits; do
  git checkout -q -- . || exit 2
  mkdir -p "$out/$edit"
  echo "== $edit $(date -u +%H:%M:%S)"
  if [ "$edit" != none ]; then python3 "$scripts/tamper.py" "$edit" || { bad=1; continue; }; fi
  ( cd targets/host && FEATURES=+flash_chip,+mass_storage alr -n build ) > "$out/$edit/build.log" 2>&1 \
    || { tail -n 40 "$out/$edit/build.log" | cut -c1-240; bad=1; continue; }
  failed=0
  for group in "$@"; do
    case $group in
      part*) python3 -u tools/host-smoke.py targets/host/bin/adaflight_host "${group#part}" > "$out/$edit/$group.log" 2>&1; r=$? ;;
      *) KEEP_DIR="$out/$edit" python3 -u "$scripts/one-group.py" tools/host-smoke.py targets/host/bin/adaflight_host "$group" \
           > "$out/$edit/$group.log" 2>&1; r=$? ;;
    esac
    echo "$edit $group: exit $r $(date -u +%H:%M:%S)"
    if [ $r != 0 ]; then
      failed=1
      grep '^FAIL' "$out/$edit/$group.log" | cut -c1-900
      grep -q '^FAIL' "$out/$edit/$group.log" || tail -n 25 "$out/$edit/$group.log" | cut -c1-300
    fi
  done
  if { [ "$edit" = none ] && [ $failed = 1 ]; } || { [ "$edit" != none ] && [ $failed = 0 ]; }; then
    bad=1; echo "$edit: not the expected result"
  fi
done
git checkout -q -- .
exit $bad
