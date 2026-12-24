#!/bin/bash
# issue.sh OUT VERSION PART: commands of the prover server report on one GNATprove release. PART is transcript (steps.txt
# as a shell transcript), idle or busy (proof times and old alt-ergo processes per job count), or fix (the server built
# from source with and without the change), or server (the server alone, for releases whose proofs need another compiler).
out=$1 version=$2 part=$3; mkdir -p "$out"; here=$(cd "$(dirname "$0")" && pwd)
cd "$RUNNER_TEMP" || exit 1
alr -n index --reset-community > /dev/null 2>&1; alr -n get gnatprove="$version" > /dev/null || exit 1
P=$(ls -d "$PWD"/gnatprove_"$version"_*/bin); N=$(ls -d ~/.local/share/alire/toolchains/gnat_native_*/bin | tail -n 1)
G=$(ls -d ~/.local/share/alire/toolchains/gprbuild_*/bin | tail -n 1); export PATH=$P:$N:$G:$PATH
echo "release $(basename "$(dirname "$P")"), $(basename "$(dirname "$N")"), $(basename "$(dirname "$G")")"; . /etc/os-release; echo "$PRETTY_NAME"
server=$P/../libexec/spark/bin/why3server; sha256sum "$server" | cut -c1-64
mkdir work && cp "$here/lost.py" "$here/make.sh" "$here/repro.gpr" work && cd work || exit 1
sample () {  # FILE: each second, every prover process with its age, and the server's program file
  : > "$1"; : > "$1.exe"
  ( while sleep 1; do
      ps -C alt-ergo,cvc5,z3 -o pid=,etimes=,cputimes=,comm= | sed "s/^/$(date +%s) /" >> "$1"
      readlink "/proc/$(pgrep -x why3server | head -n 1)/exe" >> "$1.exe" 2> /dev/null
    done > /dev/null 2>&1 & echo $! > "$out/sampler.pid" )
  sampler=$(cat "$out/sampler.pid")
}
old () {  # PROVER: processes of that prover that reached an age of $AGE s, and the oldest age
  echo "$(awk -v p="$1" -v a="${AGE:-2}" '$3 >= a && $5 == p {print $2}' "$out/samples.txt" | sort -u | wc -l) $1 older than ${AGE:-2} s" \
    "(oldest $(awk -v p="$1" '$5 == p && $3 > m {m = $3} END {print m + 0}' "$out/samples.txt") s)"
}
proofs () {  # LABEL RUNS JOBS...: time of each proof under $PRE, and prover processes that reached an age of 2 s
  label=$1 runs=$2; shift 2
  for j in "$@"; do
    for i in $(seq "$runs"); do
      sample "$out/samples.txt"; s=$(date +%s.%N)
      timeout 1500 $PRE gnatprove -P repro.gpr -j"$j" --level=2 $EXTRA -f > "$out/prove.txt" 2>&1; r=$?
      e=$(date +%s.%N); kill $sampler
      [ $r != 124 ] || { pkill -x gnatwhy3; pkill -x why3server; pkill -x alt-ergo; pkill -x z3; pkill -x cvc5; sleep 2; }
      echo "$label -j$j run $i: $(echo "$e - $s" | bc | cut -d. -f1) s, exit $r, $(old alt-ergo), $(old z3), $(old cvc5)," \
        "$(grep -c 'medium:\|high:' "$out/prove.txt") unproved, $(tail -n 2 "$out/prove.txt" | head -n 1 | cut -c1-60)," \
        "server $(sort -u "$out/samples.txt.exe" | sed "s|$RUNNER_TEMP/||" | tr '\n' ' ')"
    done
  done
}
servers () {  # the server of branch fsf-16 built as it is and with the change, beside a copy of the shipped one
  git clone -q --depth 1 --branch fsf-16 https://github.com/AdaCore/why3 "$RUNNER_TEMP/why3" || exit 1
  ( cd "$RUNNER_TEMP/why3" && git rev-parse HEAD
    build () { gcc -Wall -O -g -o "$1" src/server/{logging,arraylist,options,queue,readbuf,request,proc,writebuf,server-unix,server-win}.c; }
    build "$RUNNER_TEMP/server-before" && python3 "$here/fix.py" src/server/server-unix.c && git diff &&
      build "$RUNNER_TEMP/server-after" ) || exit 1
  cp "$server" "$RUNNER_TEMP/server-shipped"
}
use () { chmod u+w "$server"; cp -f "$RUNNER_TEMP/server-$1" "$server" && echo "server $1 $(sha256sum "$server" | cut -c1-16)"; }
case $part in
transcript2) STEPS=steps2.txt ;;
transcript3) STEPS=steps3.txt ;;
transcript4) STEPS=steps4.txt; echo 'project Repro is end Repro;' > repro.gpr ;;
transcript5) STEPS=steps5.txt; echo 'project Repro is end Repro;' > repro.gpr ;;
esac
case $part in
transcript|transcript2|transcript3|transcript4|transcript5)
  while IFS= read -r line; do
    printf '$ %s\n' "$line"
    case $line in
    *"sleep 90; ps"*|*"while sleep"*|*"-f > /dev/null &") eval "$line" 2>&1 ;;
    *"gnatprove -P"*"&") bg=$((bg + 1)); sample "$out/samples60-$bg.txt"; eval "$line" ;;
    "time wait"*) eval "$line" 2>&1; [ -z "$sampler" ] || kill $sampler ;;
    *) eval "$line" 2>&1 ;;
    esac
  done < "$here/${STEPS:-steps.txt}"
  for f in "$out"/samples60-*.txt; do
    [ -f "$f" ] || continue
    echo "== $(basename "$f"): prover processes that reached an age of 10 s, with their greatest age"
    awk '$3 >= 10 {if ($3 > m[$2 " " $5]) m[$2 " " $5] = $3} END {for (k in m) print k, m[k]}' "$f"
  done
  echo "== prover processes after the proof"; sleep 2; ps -C alt-ergo,cvc5,z3,why3server -o pid,etimes,cputimes,comm
  true ;;
server)
  for gap in 0 200 500 1000; do python3 lost.py "$server" "$gap"; done ;;
strace)  # system calls of the server and its children around interrupts sent at once and after 5 ms
  command -v strace > /dev/null || sudo -n apt-get install -y strace > /dev/null 2>&1; strace --version | head -n 1
  for gap in 0 5000; do
    strace -f -e trace=clone,clone3,fork,vfork,setpgid,kill -o "$out/trace-$gap.txt" python3 lost.py "$server" "$gap"
    id=$(grep -E 'kill\(-[0-9]+, SIGKILL' "$out/trace-$gap.txt" | head -n 1 | cut -d' ' -f1)
    echo "== server $id, first calls with interrupts $gap us after the request"
    grep -E "^$id |setpgid" "$out/trace-$gap.txt" | head -n 14
  done ;;
idle)
  bash make.sh; proofs idle 5 1 2 4 ;;
busy)
  bash make.sh
  for i in $(seq 8); do timeout 3000 sh -c 'while :; do :; done' & done; sleep 5
  for gap in 0 200 500 1000 5000; do python3 lost.py "$server" "$gap"; done
  proofs busy 5 1 2 4 ;;
stat60)  # proofs with a 60 s prover limit on an idle runner, with the shipped server
  bash make.sh; AGE=10 EXTRA=--timeout=60
  proofs "shipped, 60 s limit" 3 1; proofs "shipped, 60 s limit" 10 4; proofs "shipped, 60 s limit" 5 2 ;;
loadfix)  # proofs beside 8 busy processes, with the shipped server and with the changed one
  servers; echo 'project Repro is end Repro;' > repro.gpr; bash make.sh
  for i in $(seq 8); do sh -c 'while :; do :; done' & spin="$spin $!"; done; sleep 5
  proofs "shipped, beside 8 busy processes" 2 1; proofs "shipped, beside 8 busy processes" 3 4
  use after; proofs "after, beside 8 busy processes" 3 4; ps -o pid= -p "$(echo $spin | tr ' ' ,)" | wc -l; kill $spin ;;
fix60)  # the same with the server built from source, without and with the change
  servers; bash make.sh; AGE=10 EXTRA=--timeout=60
  for s in before after; do use $s; proofs "$s, 60 s limit" 8 4; done ;;
pin)  # the proof on one processor and on two, with the shipped server
  for n in 20 100; do
    bash make.sh $n
    PRE="taskset -c 0"; echo "$(python3 lost.py "$server" 0) (unpinned)"
    proofs "$n functions, 1 processor" 2 1 2 4
    PRE="taskset -c 0,1"; proofs "$n functions, 2 processors" 2 2 4
    PRE=; proofs "$n functions, 4 processors" 1 1 2 4
  done ;;
pinfix)  # the same with the server built from source, without and with the change
  servers
  for n in 20 100; do
    bash make.sh $n
    for s in before after shipped; do
      use $s; PRE="taskset -c 0"; proofs "$s, $n functions, 1 processor" 2 2 4
      PRE="taskset -c 0,1"; proofs "$s, $n functions, 2 processors" 1 2 4
    done
  done ;;
fix)
  bash make.sh
  git clone -q --depth 1 --branch fsf-16 https://github.com/AdaCore/why3 "$RUNNER_TEMP/why3" || exit 1
  cd "$RUNNER_TEMP/why3" && git rev-parse HEAD
  build () { gcc -Wall -O -g -o "$1" src/server/{logging,arraylist,options,queue,readbuf,request,proc,writebuf,server-unix,server-win}.c; }
  build "$RUNNER_TEMP/server-before" || exit 1
  python3 "$here/fix.py" src/server/server-unix.c && git diff && build "$RUNNER_TEMP/server-after" || exit 1
  cd "$RUNNER_TEMP/work" && cp "$server" "$RUNNER_TEMP/server-shipped"
  for s in shipped before after; do
    for gap in 0 200; do echo "$s: $(python3 lost.py "$RUNNER_TEMP/server-$s" "$gap")"; done
  done
  for i in $(seq 8); do timeout 3000 sh -c 'while :; do :; done' & spin="$spin $!"; done; sleep 5
  for s in before after; do
    for gap in 0 1000 5000; do echo "$s, beside 8 busy processes: $(python3 lost.py "$RUNNER_TEMP/server-$s" "$gap")"; done
  done
  kill $spin; sleep 2
  for s in before after shipped; do
    chmod u+w "$server"; cp -f "$RUNNER_TEMP/server-$s" "$server" && sha256sum "$server" | cut -c1-64 && proofs "$s" 4 2 4
  done ;;
esac
