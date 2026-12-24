#!/usr/bin/env python3
"""one-group.py <host-smoke.py> <host image> <group function>...: runs the named check groups of a smoke script alone."""
import importlib.util
import os
import sys
import tempfile

spec = importlib.util.spec_from_file_location("host_smoke", sys.argv[1])
hs = importlib.util.module_from_spec(spec)
spec.loader.exec_module(hs)
image = os.path.abspath(sys.argv[2])
hs.features = hs.build_features(image)
for name in sys.argv[3:]:
    with tempfile.TemporaryDirectory() as work:
        getattr(hs, name)(image, work)
        keep = os.environ.get("KEEP_DIR")
        if keep:
            os.makedirs(keep, exist_ok=True)
            for f in os.listdir(work):
                if f.endswith(".txt"):
                    open(os.path.join(keep, name + "-" + f), "wb").write(open(os.path.join(work, f), "rb").read())
print("failures", len(hs.failures))
sys.exit(1 if hs.failures else 0)
