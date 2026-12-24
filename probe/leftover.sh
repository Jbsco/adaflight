#!/bin/bash
# leftover.sh OUT VERSION RUNS JOBS LEVEL BUSY...: proofs of a unit of 100 functions with one easy check each, beside each
# number of busy processes: time, and each prover process that is older than 10 s.
out=$1 version=$2 runs=$3 jobs=$4 level=$5; shift 5; mkdir -p "$out"; here=$(cd "$(dirname "$0")" && pwd)
cd "$RUNNER_TEMP" || exit 1
alr -n index --reset-community > /dev/null 2>&1; alr -n get gnatprove="$version" > /dev/null || exit 1
P=$(ls -d "$PWD"/gnatprove_"$version"_*/bin); N=$(ls -d ~/.local/share/alire/toolchains/gnat_native_*/bin | tail -n 1)
G=$(ls -d ~/.local/share/alire/toolchains/gprbuild_*/bin | tail -n 1); export PATH=$P:$N:$G:$PATH
gnatprove --version | cut -c1-160; gnatls --version | head -n 1; gprbuild --version | head -n 1; uname -srm; nproc; . /etc/os-release; echo "$PRETTY_NAME"
mkdir masks && cp "$here/make.sh" "$here/repro.gpr" masks && cd masks && bash make.sh || exit 1
spin=()
for busy in "$@"; do
  while [ ${#spin[@]} -lt "$busy" ]; do timeout 3000 sh -c 'while :; do :; done' & spin+=($!); done; sleep 5
  for i in $(seq "$runs"); do
    s=$(date +%s); : > "$out/seen.txt"
    gnatprove -P repro.gpr -j"$jobs" --level="$level" -f > "$out/prove.txt" 2>&1 & gp=$!
    while kill -0 $gp 2> /dev/null; do
      ps -C alt-ergo,z3,cvc5 -o pid=,etimes=,comm= | awk '$2 >= 10 {print $1, $3}' >> "$out/seen.txt"
      ps -C alt-ergo,z3,cvc5 -o pid=,etimes=,args= | awk '$2 >= 10' | tail -n 1 > "$out/line.txt"; [ -s "$out/line.txt" ] && cp "$out/line.txt" "$out/last.txt"
      sleep 1
    done
    wait $gp
    echo "beside $busy, run $i: $(( $(date +%s) - s )) s, provers past 10 s: $(sort -u "$out/seen.txt" | awk '{print $2}' | sort | uniq -c | tr '\n' ' ')," \
      "$(grep -c 'medium:\|high:' "$out/prove.txt") unproved, $(tail -n 1 "$out/prove.txt" | cut -c1-120)"
  done
done
echo "== last leftover"; cut -c1-300 "$out/last.txt"
echo "== summary"; grep -A 12 'Summary of SPARK' obj/gnatprove/gnatprove.out | cut -c1-170
echo "== output"; head -n 8 "$out/prove.txt" | cut -c1-200
