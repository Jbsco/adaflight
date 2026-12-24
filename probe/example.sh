#!/bin/bash
# example.sh OUT VERSION: the prover server example of the report, and a small unit whose checks one prover does not prove.
out=$1 version=$2; mkdir -p "$out"; cd "$RUNNER_TEMP" || exit 1
alr -n index --reset-community > /dev/null; alr -n get gnatprove="$version" > /dev/null || exit 1
P=$(ls -d "$PWD"/gnatprove_"$version"_*/bin); N=$(ls -d ~/.local/share/alire/toolchains/gnat_native_*/bin | tail -n 1)
G=$(ls -d ~/.local/share/alire/toolchains/gprbuild_*/bin | tail -n 1); export PATH=$P:$N:$G:$PATH
gnatprove --version | head -n 4 | cut -c1-160; uname -srm; nproc; . /etc/os-release; echo "$PRETTY_NAME"
server=$P/../libexec/spark/bin/why3server; sha256sum "$server"
echo "== server alone, idle"
for gap in 0 200 500 1000; do python3 -I "$HERE/lost.py" "$server" "$gap"; done
echo "== each prover alone, 10 s"
cp -r "$HERE/unit" unit; cd unit || exit 1
for p in cvc5 z3 altergo; do
  gnatprove -P repro.gpr -j4 --prover=$p --steps=0 --timeout=10 -f --output=oneline 2>&1 | sed "s/^/$p /" | cut -c1-200
done
round () {  # label, runs
  for i in $(seq "$2"); do
    s=$(date +%s); : > "$out/seen.txt"
    gnatprove -P repro.gpr -j4 --level=2 --timeout=60 -f --output=oneline > "$out/prove.txt" 2>&1 & gp=$!
    while kill -0 $gp 2> /dev/null; do
      ps -C alt-ergo,z3,cvc5 -o pid=,etimes=,comm= | awk '$2 >= 10 {print $1, $3}' >> "$out/seen.txt"; sleep 1
    done
    wait $gp
    echo "$1 run $i: $(( $(date +%s) - s )) s, provers past 10 s: $(sort -u "$out/seen.txt" | awk '{print $2}' | sort | uniq -c | tr '\n' ' ')," \
      "$(tail -n 1 "$out/prove.txt" | cut -c1-120)"
  done
}
echo "== proofs, idle"; round idle 6
for i in $(seq 8); do timeout 3000 sh -c 'while :; do :; done' & done; sleep 10
echo "== server alone, beside 8 busy processes"
for gap in 0 1000 5000; do python3 -I "$HERE/lost.py" "$server" "$gap"; done
echo "== proofs, beside 8 busy processes"; round busy 12
