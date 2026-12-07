"""Find P1/P2 human-vs-CPU flag candidates from RAM dumps.

demo        : P1=CPU,   P2=CPU
1P game     : P1=human, P2=CPU
2P game     : P1=human, P2=human
"""
import sys
from pathlib import Path

d = Path(sys.argv[1] if len(sys.argv) > 1 else "lua/cpuai/dumps")
def load(names): return [ (d / n).read_bytes() for n in names ]

demo = load([f"{m}_demo_{s}.bin" for m in ("1P", "2P") for s in "abc"])
g1 = load([f"1P_game_{s}.bin" for s in "abc"])
g2 = load([f"2P_game_{s}.bin" for s in "abc"])
N = len(demo[0])

def const(group, i):
    v = group[0][i]
    return v if all(b[i] == v for b in group[1:]) else None

p1, p2 = [], []
for i in range(N):
    dv = const(demo, i)
    if dv is None: continue
    hv = const(g2, i)
    if hv is None or hv == dv: continue
    ov = const(g1, i)
    if ov is None: continue
    if ov == hv: p1.append((i, dv, hv))
    elif ov == dv: p2.append((i, dv, hv))

print(f"P1 candidates: {len(p1)}  P2 candidates: {len(p2)}")
p2set = {i: (dv, hv) for i, dv, hv in p2}
from collections import Counter
offs = Counter()
for i, dv, hv in p1:
    for j, (dv2, hv2) in p2set.items():
        if dv2 == dv and hv2 == hv and 0 < abs(j - i) <= 0x4000:
            offs[j - i] += 1
print("most common P1->P2 offsets with same values:", offs.most_common(10))
with open(d / "candidates.txt", "w") as f:
    for i, dv, hv in p1:
        f.write(f"P1 {i:06X} cpu={dv:02X} human={hv:02X}\n")
    for i, dv, hv in p2:
        f.write(f"P2 {i:06X} cpu={dv:02X} human={hv:02X}\n")
for i, dv, hv in p1[:60]:
    print(f"P1 {i:06X} cpu={dv:02X} human={hv:02X}")
