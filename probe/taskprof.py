# Splits a Renode PC trace by task body. A segment starts at the entry of a root function and ends when execution
# is back in the function that called it. Prints instructions per segment and the share of each function inside.
# Usage: taskprof.py trace.pcs image.syms ROOT_SUBSTRING [ROOT_SUBSTRING ...]   (image.syms from nm -S)
import sys, bisect
syms = []
for l in open(sys.argv[2]):
    p = l.split()
    if len(p) == 4 and p[2] in "tTwW": syms.append((int(p[0], 16) & ~1, int(p[1], 16), p[3]))
syms.sort(); starts = [s[0] for s in syms]
def sym_of(pc):
    i = bisect.bisect_right(starts, pc) - 1
    return i if i >= 0 and pc < syms[i][0] + max(syms[i][1], 2) else -1
roots = {i: n for i, (a, s, n) in enumerate(syms) if any(r in n for r in sys.argv[3:])}
entry = {syms[i][0]: i for i in roots}
cache = {}; cur = None; caller = -1; prev = -1; seg = 0
stats = {i: [0, 0, {}] for i in roots}   # segments, instructions, per-function counts
for line in open(sys.argv[1]):
    try: pc = int(line, 16) & ~1
    except ValueError: continue
    s = cache.get(pc)
    if s is None: s = cache[pc] = sym_of(pc)
    if cur is None:
        if pc in entry and prev != entry[pc]:
            cur = entry[pc]; caller = prev; seg = 0; stats[cur][0] += 1
    elif s == caller:
        stats[cur][1] += seg; cur = None
    if cur is not None:
        seg += 1; d = stats[cur][2]; d[s] = d.get(s, 0) + 1
    prev = s
for i, (n, total, d) in sorted(stats.items(), key=lambda kv: -kv[1][1]):
    if not n: continue
    print("\n%s: %d runs, %d instructions per run" % (syms[i][2].replace("adaflight__", ""), n, total // n))
    for s, c in sorted(d.items(), key=lambda kv: -kv[1])[:22]:
        print("   %7d per run  %5.1f%%  %s" % (c // n, 100.0 * c / max(1, total), (syms[s][2] if s >= 0 else "?").replace("adaflight__", "")[:70]))
