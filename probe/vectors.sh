#!/bin/bash
# vectors.sh SCRIPTS OUT EDIT...: the vector check of the current tree once per edit of its sources. The edit none
# changes nothing and must pass. Every other one must make the check fail.
set -u
scripts=$1; out=$2; shift 2
mkdir -p "$out"
bad=0
for edit in "$@"; do
  git checkout -q -- . || exit 2
  echo "== $edit $(date -u +%H:%M:%S)"
  if [ "$edit" != none ]; then python3 "$scripts/tamper.py" "$edit" || { bad=1; continue; }; fi
  ( cd tests && alr -n build ) > "$out/$edit-build.log" 2>&1 || { tail -n 40 "$out/$edit-build.log" | cut -c1-240; bad=1; continue; }
  ( cd tests && ulimit -s 65536; ./bin/vector_check vectors ) > "$out/$edit-check.log" 2>&1; r=$?
  echo "$edit: exit $r, $(wc -l < "$out/$edit-check.log") lines, $(date -u +%H:%M:%S)"
  if [ "$edit" = none ] && [ $r = 0 ]; then tail -n 2 "$out/$edit-check.log" | cut -c1-200; continue; fi
  grep -aE 'MISMATCH|FAILURES|no step of|raised [A-Z]' "$out/$edit-check.log" | sed -E '/FAILURES/!s/[0-9]+/N/g' | sort | uniq -c | sort -rn | head -n 12 | cut -c1-200
  if [ "$edit" = none ] || [ $r = 0 ]; then bad=1; echo "$edit: not the expected result"; fi
done
git checkout -q -- .
exit $bad
