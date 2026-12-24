#!/usr/bin/env python3
"""shown.py: gives sixteen OSD elements a visible default position in the sources of the current tree."""
p = "core/src/adaflight-config_groups.ads"
s = open(p).read()
a = "Osd_Element_Config => (Item_Pos => ("
i = s.index(a) + len(a)
j = s.index(")", i)
v = [int(x) for x in s[i:j].replace("\n", " ").split(",")]
assert len(v) == 99
# Rows 1 to 8 of columns 1 and 16 in the first OSD profile: values, clocks, text, GPS, gains and warnings.
for k, n in enumerate([0, 1, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 19, 21]):
    v[n] = 2048 + (1 + k // 2) * 32 + (1 if k % 2 == 0 else 16)
lines = []
for k in range(0, 99, 12):
    lines.append(", ".join(str(x) for x in v[k:k + 12]))
open(p, "w").write(s[:i] + ",\n     ".join(lines) + s[j:])
print("sixteen elements shown")
