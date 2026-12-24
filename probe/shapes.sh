#!/bin/bash
# shapes.sh OUT CRATE BOARD...: builds each board with its expanded sources kept, then with its types' sizes written, and
# lists every aliased copy that the compiler makes of a composite value, with the type's size.
out=$1 crate=$2; shift 2; mkdir -p "$out"
for board in "$@"; do
  find core/obj "targets/$crate/obj" \( -name '*.dg' -o -name '*.rep' \) -delete 2> /dev/null
  for list in -gnatD -gnatR2s; do
    git checkout -q -- core/alire.toml "targets/$crate/alire.toml"
    sed -i "s|\"-Os\",|\"-Os\", \"$list\",|" core/alire.toml "targets/$crate/alire.toml"
    CRATE=$crate BOARD=$board bash target.do > "$out/$board$list.log" 2>&1
    echo "BUILD $board $list exit $?"; tail -n 2 "$out/$board$list.log" | cut -c1-200
  done
  find core targets \( -name '*.dg' -o -name '*.rep' \) | tar czf "$out/$board.tgz" -T -
  python3 -I probe/shapes.py $(find core targets -name '*.dg') > "$out/$board.txt"
  cat "$out/$board.txt"
done
