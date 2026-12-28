#!/bin/bash
# Vector gate: the core reproduces every recorded reference result bit for
# bit, except where a tolerance is declared in the checker. CORE=release runs the vectors alone on three release cores,
# each with the switches of one kind of board image: flight loop units built for size, that core with points-to
# analysis at the link, and flight loop units built for speed.
exec >&2
if ! command -v alr >/dev/null 2>&1; then
    echo "test: alr not found - skipping vector check"
    [ -n "${3:-}" ] && touch "$3"
    exit 0
fi
# Each vector file has a reader: the checker, its run for one MCU family, or a tool that is named below.
program=tests/src/vector_check.adb
for file in tests/vectors/*.csv; do
    name=${file##*/}
    name=${name%.csv}
    family=${name##*-}
    grep -qF "\"/$name.csv\"" "$program" || grep -qF " $file " test.do \
        || { grep -qF "\"/${name%"$family"}\"" "$program" && grep -q "^for family in .*\b$family\b" test.do; } \
        || { echo "test: nothing reads $file"; exit 1; }
done
cd tests || exit 1
if [ "${CORE:-}" = release ]; then
    ulimit -s 65536 2>/dev/null || :
    export ADAFLIGHT_SPEED_UNITS ADAFLIGHT_POINTS_TO
    while read -r ADAFLIGHT_SPEED_UNITS ADAFLIGHT_POINTS_TO checker; do
        echo "test: release core, speed units $ADAFLIGHT_SPEED_UNITS, points-to analysis $ADAFLIGHT_POINTS_TO"
        alr -n build --profiles=adaflight_core=release </dev/null >/dev/null 2>&1 \
            || { alr -n build --profiles=adaflight_core=release </dev/null; exit 1; }
        "./$checker/vector_check" vectors </dev/null || exit 1
    done <<'BUILDS'
off off bin/release
off on bin/release-points-to
on off bin/release
BUILDS
    cd .. || exit 1
    [ -n "${3:-}" ] && touch "$3"
    exit 0
fi
alr -n build >/dev/null 2>&1 || { alr -n build; exit 1; }
# The checker's tables fill most of a default 8 MB stack, so it runs with a larger one where a host allows it.
ulimit -s 65536 2>/dev/null || :
./bin/vector_check vectors || exit 1
# The tables of the other MCU families, each in a core and a checker of its own.
for family in stm32h7 at32f4; do
    export ADAFLIGHT_MCU_FAMILY=$family
    alr -n build >/dev/null 2>&1 || { alr -n build; exit 1; }
    "./bin/$family/vector_check" vectors "$family" || exit 1
done
unset ADAFLIGHT_MCU_FAMILY
cd ../tools/dfu/tests || exit 1
alr -n build >/dev/null 2>&1 || { alr -n build; exit 1; }
./bin/dfu_check || exit 1
cd ../../msp/tests || exit 1
alr -n build >/dev/null 2>&1 || { alr -n build; exit 1; }
./bin/msp_check || exit 1
cd ../../.. || exit 1
python3 tools/boardgen-check.py tests/vectors/gyrodev.csv || exit 1
python3 tools/boardgen-check.py tests/vectors/adcdev.csv || exit 1
python3 tools/boardgen-check.py tests/vectors/portdev.csv || exit 1
python3 tools/boardgen-check.py tests/vectors/axisdev.csv || exit 1
python3 tools/boardgen-check.py tests/vectors/motordev.csv || exit 1
python3 tools/boardgen-check.py tests/vectors/boarddrv.csv || exit 1
python3 tools/boardgen-check.py tests/vectors/boardpins.csv || exit 1
python3 tools/gyro-dma-check.py || exit 1
python3 tools/pin-list-check.py || exit 1
python3 tools/prover-group-check.py || exit 1
[ -n "${3:-}" ] && touch "$3"
exit 0
