#!/bin/bash
# Style and hygiene gate: Ada style warnings from a fresh compile, markdown
# that renders in the local viewer, no local paths or private material, and
# a board reader for every field the MSP processor exchanges with a board. It
# also checks that release builds of core and board crates have
# -fno-strict-aliasing (DESIGN.md D1048).
exec >&2
FAIL=0

echo "== 1/5  Ada style"
if command -v alr >/dev/null 2>&1; then
    for crate in core tests tools/dfu tools/dfu/tests tools/msp tools/msp/tests; do
        (cd "$crate" && alr -n clean >/dev/null 2>&1)
        OUT=$(cd "$crate" && alr -n build 2>&1)
        N=$(printf '%s\n' "$OUT" | grep -c '(style)\|warning:')
        if [ "$N" != "0" ]; then
            echo "  $crate: $N style warning(s):"
            printf '%s\n' "$OUT" | grep '(style)\|warning:' | sed 's/^/    /'
            FAIL=1
        else
            echo "  $crate: clean"
        fi
    done
else
    echo "  alr not found - skipped"
fi

echo "== 2/5  Markdown renders in the local viewer"
MD=$(git ls-files '*.md')
if [ -n "$MD" ] && command -v markdown >/dev/null 2>&1; then
    if python3 tools/mdlint.py $MD; then
        echo "  clean"
    else
        FAIL=1
    fi
else
    echo "  markdown renderer not found - skipped"
fi

echo "== 3/5  Content sanitization"
PATHS=$(git ls-files -z | xargs -0 grep -nE '~/|/home/[a-z]+/' 2>/dev/null \
        | grep -v '^style.do:' | grep -v '^.github/workflows/' || true)
if [ -n "$PATHS" ]; then
    echo "  local path reference(s):"
    echo "$PATHS" | sed 's/^/    /'
    FAIL=1
fi
# The settings table and the vectors of each build that lists its lookup tables keep the reference's lookup
# strings verbatim, and two of the gated names stand in them as whole upper-case strings (DESIGN.md D2); nothing
# else may.
VERBATIM='core/src/adaflight-settings_table.adb tests/vectors/settings.csv tests/vectors/settings-wing.csv
          tests/vectors/settings-noservo.csv tests/vectors/settings-noled.csv tests/vectors/settings-nogps.csv
          tests/vectors/settings-noledgps.csv tests/vectors/settings-nosd.csv tests/vectors/settings-nobb.csv
          tests/vectors/settings-noflash.csv tests/vectors/settings-nomag.csv tests/vectors/settings-nobaro.csv
          tests/vectors/settings-norange.csv tests/vectors/settings-nobarorange.csv tests/vectors/settings-nopitot.csv
          tests/vectors/settings-nodash.csv tests/vectors/settings-notransp.csv tests/vectors/settings-nogimbal.csv
          tests/vectors/settings-noibus.csv
          tests/vectors/settings-nomavlink.csv'
LEAK=$(git ls-files -z | xargs -0 grep -nliE 'betaflight|cleanflight|inav|ema-gnc|lasp' 2>/dev/null \
       | grep -v '^style.do$' | grep -v '^README.md$' | grep -v '^DESIGN.md$' | grep -v '^ROADMAP.md$' | grep -v '^.gitmodules$' \
       | grep -v '^DIVERGENCES.md$' | grep -v '^docs/upstream/' \
       | grep -vxF -e core/src/adaflight-settings_table.adb -e tests/vectors/settings.csv \
                    -e tests/vectors/settings-wing.csv -e tests/vectors/settings-noservo.csv \
                    -e tests/vectors/settings-noled.csv -e tests/vectors/settings-nogps.csv \
                    -e tests/vectors/settings-noledgps.csv -e tests/vectors/settings-nosd.csv \
                    -e tests/vectors/settings-nobb.csv -e tests/vectors/settings-noflash.csv \
                    -e tests/vectors/settings-nomag.csv -e tests/vectors/settings-nobaro.csv \
                    -e tests/vectors/settings-norange.csv -e tests/vectors/settings-nobarorange.csv \
                    -e tests/vectors/settings-nopitot.csv -e tests/vectors/settings-nodash.csv \
                    -e tests/vectors/settings-notransp.csv -e tests/vectors/settings-nogimbal.csv \
                    -e tests/vectors/settings-noibus.csv \
                    -e tests/vectors/settings-nomavlink.csv || true)
for f in $VERBATIM; do
    if git ls-files --error-unmatch "$f" >/dev/null 2>&1; then
        EXTRA=$(grep -noiE 'betaflight|cleanflight|inav|ema-gnc|lasp' "$f" | grep -vE ':(BETAFLIGHT|INAV)$' || true)
        [ -n "$EXTRA" ] && LEAK="$LEAK${LEAK:+
}$f"
    fi
done
if [ -n "$LEAK" ]; then
    echo "  reference to another project outside the README, the roadmap, the design ledger and the divergence documents:"
    echo "$LEAK" | sed 's/^/    /'
    FAIL=1
fi
[ -z "$PATHS$LEAK" ] && echo "  clean"

echo "== 4/5  Board readers of MSP views and effects"
python3 tools/boardreads.py || FAIL=1

echo "== 5/5  Release builds without type-based alias analysis (DESIGN.md D1048)"
ALIAS=$(git ls-files core/alire.toml 'targets/*/alire.toml' | grep -v '^targets/host' \
        | xargs grep -LE '^("\*"|release)\.optimization = .*"-fno-strict-aliasing"')
if [ -n "$ALIAS" ]; then
    echo "  no -fno-strict-aliasing in release builds of:"
    echo "$ALIAS" | sed 's/^/    /'
    FAIL=1
else
    echo "  clean"
fi

echo "=========================================="
if [ "$FAIL" != "0" ]; then
    echo "style: FAILED"
    exit 1
fi
echo "style: all checks clean"
echo "=========================================="
[ -n "${3:-}" ] && touch "$3"
exit 0
