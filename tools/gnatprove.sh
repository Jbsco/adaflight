#!/bin/bash
# Runs GNATprove on the Alire crate in the current directory with the prover group library preloaded, so the
# prover server can stop every prover it started. GNATprove runs without the library if it does not compile, or
# if the crate's path has a space or a colon, since either one separates entries in LD_PRELOAD.
TOOLS=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
LIBRARY=$PWD/obj/prover-group.so
mkdir -p obj
if [[ $LIBRARY != *[[:space:]:]* ]] && cc -O2 -shared -fPIC -o "$LIBRARY" "$TOOLS/prover-group.c" -ldl 2>/dev/null; then
    export LD_PRELOAD="$LIBRARY${LD_PRELOAD:+:$LD_PRELOAD}"
else
    echo "prover group library not loaded: a prover can run on after its stop request" >&2
fi
exec alr -n exec -- gnatprove "$@"
