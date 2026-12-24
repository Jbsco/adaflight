#!/bin/bash
# release.sh PART: checks of the release vector builds. gate: test.do's own pass. noswitch: the same three builds of a core
# without -fno-strict-aliasing, with each failing family. order: release pass, then the checked pass, whose checker is
# compared with one from a clean tree.
set -o pipefail
part=$1; cd "$(git rev-parse --show-toplevel)" || exit 1
case $part in
gate)
  CORE=release bash test.do 2>&1 | tee gate.log | grep -E '^test:|all cases|FAILURES'; rc=$?
  ls -la tests/bin/release/vector_check tests/bin/release-points-to/vector_check; sha256sum tests/bin/release*/vector_check
  exit $rc ;;
noswitch)
  sed -i 's/^release.optimization = \["-Os", "-fno-strict-aliasing", /release.optimization = ["-Os", /' core/alire.toml
  grep -n '^release.optimization' core/alire.toml
  cd tests || exit 1; ulimit -s 65536
  while read -r ADAFLIGHT_SPEED_UNITS ADAFLIGHT_POINTS_TO checker; do
    export ADAFLIGHT_SPEED_UNITS ADAFLIGHT_POINTS_TO
    echo "== speed units $ADAFLIGHT_SPEED_UNITS, points-to analysis $ADAFLIGHT_POINTS_TO"
    alr -n build --profiles=adaflight_core=release </dev/null > build.log 2>&1 || { tail -n 20 build.log; exit 1; }
    "./$checker/vector_check" vectors </dev/null > run.log 2>&1; echo "exit $?"
    grep -E 'FAILURES|all cases' run.log
    awk 'NF == 5 && $2 ~ /^[0-9]+$/ && $4 > $5 { print "  " $0 }' run.log | head -n 20
  done <<'BUILDS'
off off bin/release
off on bin/release-points-to
on off bin/release
BUILDS
  ;;
order)
  CORE=release bash test.do 2>&1 | grep -E '^test:|all cases|FAILURES'
  bash test.do > after.log 2>&1; echo "checked pass after release pass: exit $?"; grep -E 'all cases|FAILURES' after.log
  cp tests/bin/vector_check "$RUNNER_TEMP/after"
  git clean -fdxq . ; git status --short | head -n 5
  bash test.do > clean.log 2>&1; echo "checked pass in a clean tree: exit $?"; grep -E 'all cases|FAILURES' clean.log
  sha256sum tests/bin/vector_check "$RUNNER_TEMP/after"
  cmp tests/bin/vector_check "$RUNNER_TEMP/after" && echo "equal checkers" ;;
esac
