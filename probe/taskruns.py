# Instructions of each run of one task body in a Renode PC trace, in order, with the largest callees of each run.
# Usage: taskruns.py trace.pcs image.syms ROOT_SYMBOL [CALLEES]
import sys, bisect
syms = []
for l in open(sys.argv[2]):
    p = l.split()
    if len(p) == 4 and p[2] in "tTwW": syms.append((int(p[0], 16) & ~1, int(p[1], 16), p[3]))
syms.sort(); starts = [s[0] for s in syms]
def sym_of(pc):
    i = bisect.bisect_right(starts, pc) - 1
    return i if i >= 0 and pc < syms[i][0] + max(syms[i][1], 2) else -1
root = [i for i, (a, s, n) in enumerate(syms) if n == sys.argv[3]]
assert len(root) == 1, root
root = root[0]; entry = syms[root][0]; top = int(sys.argv[4]) if len(sys.argv) > 4 else 4
cache = {}; cur = False; caller = -1; prev = -1; seg = 0; d = {}; n = 0
for line in open(sys.argv[1]):
    try: pc = int(line, 16) & ~1
    except ValueError: continue
    s = cache.get(pc)
    if s is None: s = cache[pc] = sym_of(pc)
    if not cur:
        if pc == entry and prev != root:
            cur = True; caller = prev; seg = 0; d = {}
    elif s == caller:
        n += 1
        parts = ", ".join("%s %d" % (syms[k][2].replace("adaflight__", "")[:38] if k >= 0 else "?", c)
                          for k, c in sorted(d.items(), key=lambda kv: -kv[1])[:top])
        print("run %2d: %6d instructions: %s" % (n, seg, parts))
        cur = False
    if cur:
        seg += 1; d[s] = d.get(s, 0) + 1
    prev = s
