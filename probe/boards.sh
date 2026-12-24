#!/bin/bash
# boards.sh OUT COMMIT BOARD...: default images of boards at one commit, with their code or flash left and the spare
# bytes of the deepest start path. A board name with a slash names its crate first.
out=$1; commit=$2; shift 2; mkdir -p "$out"; bad=0
git checkout -q --force --detach "$commit" && git submodule -q update --init third_party/board-configs || exit 2
for b in "$@"; do
  crate=${b%/*}; board=${b#*/}; log="$out/$board.log"
  CRATE=$crate BOARD=$board bash target.do > "$log" 2>&1; r=$?
  echo "BOARD $board exit $r |$(grep -o '; [-0-9]* bytes of flash left' "$log" | tail -n 1) | $(grep -o '^target: code .*' "$log" | tail -n 1) | $(grep -o '^stackdepth: start path .*' "$log" | tail -n 1)"
  [ $r = 0 ] || { bad=1; tail -n 5 "$log" | cut -c1-200; }
done
exit $bad
