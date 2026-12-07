"""Compare 1P game (P1 human, P2 CPU) vs P2-only game (P1 CPU, P2 human).
A player-type flag pair shows up as two addresses with mirrored values:
  addr A: 1P=x, P2only=y      addr B: 1P=y, P2only=x
Optionally a 2P game (both human) narrows it further: A and B both = human value.
"""
import sys
from pathlib import Path
from collections import defaultdict

d = Path(sys.argv[1] if len(sys.argv) > 1 else "lua/cpuai/dumps2")
def load(m): return [(d / f"{m}_game_{s}.bin").read_bytes() for s in "abc"]
g1, gp2 = load("1P"), load("P2")
g2 = load("2P") if (d / "2P_game_a.bin").exists() and "--no2p" not in sys.argv else None

def const(group, i):
    v = group[0][i]
    return v if group[1][i] == v and group[2][i] == v else None

diff = {}
for i in range(len(g1[0])):
    a = const(g1, i)
    if a is None: continue
    b = const(gp2, i)
    if b is None or a == b: continue
    diff[i] = (a, b)
print("addresses constant per mode but different:", len(diff))

by_val = defaultdict(list)
for i, (a, b) in diff.items():
    by_val[(a, b)].append(i)

pairs = []
for i, (a, b) in diff.items():
    for j in by_val.get((b, a), []):
        if i < j <= i + 0x8000:
            pairs.append((i, j, a, b))
print("mirrored pairs:", len(pairs))

out = []
for i, j, a, b in pairs:
    # i: 1P=a, P2only=b  -> i is P1 flag if a is "human"
    tag = ""
    if g2:
        hi, hj = const(g2, i), const(g2, j)
        # both human in 2P: P1 flag shows its 1P value, P2 flag shows its P2only value
        if hi == a and hj == a: tag = "  <-- 2P consistent (i=P1 flag, j=P2 flag, human=%02X)" % a
        elif hi == b and hj == b: tag = "  <-- 2P consistent (j=P1 flag, i=P2 flag, human=%02X)" % b
    out.append((tag != "", f"{i:06X} {j:06X} off={j-i:X} vals {a:02X}/{b:02X}{tag}"))
out.sort(key=lambda t: not t[0])
small = [s for _, s in out]
Path(d / "pairs.txt").write_text("\n".join(small))
for s in small[:80]: print(s)
