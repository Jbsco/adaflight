#!/usr/bin/env python3
"""Thumb code with its branch and link targets as absolute halfword numbers, and back, as Adaflight.Thumb_Filter
restores it. Such code packs smaller, since calls of one subprogram have equal bytes.
usage: thumb_filter.py vectors <out.csv>
The vectors mode writes the Ada unit's test cases: a base address, filtered code and that code restored, each hex
string as a chunk count and its chunks.
"""
import random
import sys

FIELD = 0x3FFFFF


def walk(data: bytes, base: int, sign: int) -> bytes:
    """Each branch and link's 22-bit field moved by its own halfword number, added for sign 1 and taken off for -1."""
    d = bytearray(data)
    i = 0
    while i + 4 <= len(d):
        if d[i + 1] & 0xF8 == 0xF0 and d[i + 3] & 0xF8 == 0xF8:
            field = (d[i + 1] & 7) << 19 | d[i] << 11 | (d[i + 3] & 7) << 8 | d[i + 2]
            field = (field + sign * ((base + i + 4) >> 1)) & FIELD
            d[i + 1] = 0xF0 | field >> 19
            d[i] = field >> 11 & 0xFF
            d[i + 3] = 0xF8 | field >> 8 & 7
            d[i + 2] = field & 0xFF
            i += 4
        else:
            i += 2
    return bytes(d)


def apply(code: bytes, base: int) -> bytes:
    """Code with absolute branch and link targets, from code as it runs at base."""
    return walk(code, base, 1)


def restore(code: bytes, base: int) -> bytes:
    """Code as it runs at base, from code with absolute targets."""
    return walk(code, base, -1)


def chunks(hexs: str) -> str:
    """A hex string as its chunk count and chunks of at most 4000 characters, short enough for the checker's fields."""
    parts = [hexs[k:k + 4000] for k in range(0, len(hexs), 4000)] or [""]
    return f"{len(parts)}," + ",".join(parts)


def draw(rng: random.Random, kind: int) -> bytes:
    """Drawn code of one kind. Kind 0 is any bytes. Kinds 1 and 2 are halfwords with branch and link pairs among them,
    and kind 2 starts them at an odd offset. Either may end in a cut pair."""
    if kind == 0:
        return bytes(rng.randrange(256) for _ in range(rng.choice((0, 1, 2, 3, 4, 5, 6, 7, 64, 513))))
    out = bytearray(rng.randrange(256) for _ in range(kind == 2))
    for _ in range(rng.randint(1, 120)):
        if rng.random() < 0.4:
            field = rng.choice((0, 1, FIELD, FIELD >> 1, (FIELD >> 1) + 1, rng.randrange(FIELD + 1)))
            out += bytes((field >> 11 & 0xFF, 0xF0 | field >> 19, field & 0xFF, 0xF8 | field >> 8 & 7))
        else:
            out += bytes((rng.randrange(256), rng.choice((0x46, 0xB5, 0xF0, 0xF7, 0xF8, 0xFF, rng.randrange(256)))))
    return bytes(out[:len(out) - rng.choice((0, 0, 1, 2, 3))])


def vectors(path: str) -> None:
    rng = random.Random(20261228)
    lines = []
    for case in range(240):
        code = draw(rng, case % 3)
        base = rng.choice((0, 1, 0x20010000, 0x2003FFFE, 0xFFFFFFFC, 0xFFFFFFFF, rng.randrange(1 << 32)))
        filtered = apply(code, base)
        assert restore(filtered, base) == code and apply(restore(code, base), base) == code
        # One case in nine gives the unit bytes that no filter wrote.
        given = code if case % 9 == 4 else filtered
        lines.append(f"thumbfilter,{case},{base},{chunks(given.hex())},{chunks(restore(given, base).hex())}")
    # Fixed cases: one pair, that pair cut by one byte, that pair with one byte after it, a pair after one halfword
    # and a pair at an odd offset.
    pair = bytes((0x12, 0xF3, 0x45, 0xFE))
    for case, code in enumerate((pair, pair[:3], pair + b"\x46", b"\xc0\x46" + pair, b"\x46" + pair), 240):
        base = (0x20010000, 1, 0xFFFFFFFE)[case % 3]
        assert restore(apply(code, base), base) == code
        lines.append(f"thumbfilter,{case},{base},{chunks(code.hex())},{chunks(restore(code, base).hex())}")
    with open(path, "w") as f:
        f.write("\n".join(lines) + "\n")


def main() -> None:
    if len(sys.argv) == 3 and sys.argv[1] == "vectors":
        vectors(sys.argv[2])
    else:
        raise SystemExit(__doc__)


if __name__ == "__main__":
    main()
