#!/usr/bin/env python3
"""one-group.py <host-smoke.py> <host image> <group>...: runs check groups of a smoke script alone.

A group is a function of the script, or displays:STORE for the block of Checks.displays that uses that store."""
import importlib.util
import os
import sys
import tempfile
import textwrap

spec = importlib.util.spec_from_file_location("host_smoke", sys.argv[1])
hs = importlib.util.module_from_spec(spec)
spec.loader.exec_module(hs)
image = os.path.abspath(sys.argv[2])
hs.features = hs.build_features(image)
shown = hs.check


def told(name, ok, detail=""):
    """A check's line, and its detail on a pass too."""
    shown(name, ok, detail)
    if ok and detail:
        print("     " + detail)


hs.check = told


def block(name, work):
    text = open(sys.argv[1], encoding="utf-8").read()
    body = text[text.index("    def displays(image, work):\n"):]
    helpers = body[body.index("        def screen_row("):body.index('        for name, port in (("customtext.bin"')]
    wait = body.index("        def row_wait(")
    helpers += body[wait:body.index("        store = ", wait)]
    first = body.index(f'        store = os.path.join(work, "{name}.bin")\n')
    ends = [body.find(mark, first + 1) for mark in ("        def row_wait(", "\n        store = os.path.join(work, ")]
    exec(textwrap.dedent(helpers + body[first:min(e for e in ends if e > 0) + 1]), dict(vars(hs), image=image, work=work))


for name in sys.argv[3:]:
    with tempfile.TemporaryDirectory() as work:
        if name.startswith("displays:"):
            block(name.split(":", 1)[1], work)
        else:
            getattr(hs, name)(image, work)
        keep = os.environ.get("KEEP_DIR")
        if keep:
            os.makedirs(keep, exist_ok=True)
            for f in os.listdir(work):
                if f.endswith(".txt"):
                    open(os.path.join(keep, name.replace(":", "-") + "-" + f), "wb").write(open(os.path.join(work, f), "rb").read())
print("failures", len(hs.failures))
sys.exit(1 if hs.failures else 0)
