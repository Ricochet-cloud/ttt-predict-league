"""Cross-run filter for the player-type flag.
Groups (each dump: who controls P1 / P2):
  CC : demo dumps (both CPU)
  HC : real 1P games (P1 human, P2 CPU)  -- several independent runs
  CH : P2-only games (P1 CPU, P2 human)
P1 flag: same value h in HC, same value c in CC and CH, h != c.
P2 flag: same value c in CC and HC, same value h in CH, h != c.
"""
import glob, sys
import numpy as np

def L(pattern):
    fs = sorted(glob.glob(pattern))
    return np.stack([np.fromfile(f, dtype=np.uint8) for f in fs]), fs

CC, fcc = L("lua/cpuai/dumps/*_demo_*.bin")
HC, fhc = L("lua/cpuai/dumps/1P_game_*.bin")
HC2, _ = L("lua/cpuai/dumps2/1P_game_*.bin")
HC3, _ = L("lua/cpuai/dumps2/2P_game_*.bin")  # these runs were really 1P (only 1 credit)
HC = np.concatenate([HC, HC2, HC3])
CH, fch = L("lua/cpuai/dumps2/P2_game_*.bin")
print("dumps: CC", len(CC), "HC", len(HC), "CH", len(CH))

def const(g):
    ok = (g == g[0]).all(axis=0)
    return ok, g[0]

okcc, vcc = const(CC); okhc, vhc = const(HC); okch, vch = const(CH)

p1 = okcc & okhc & okch & (vcc == vch) & (vhc != vcc)
p2 = okcc & okhc & okch & (vcc == vhc) & (vch != vcc)
i1, i2 = np.nonzero(p1)[0], np.nonzero(p2)[0]
print("P1 candidates", len(i1), " P2 candidates", len(i2))

def show(idx, label, human_v):
    for i in idx[:200]:
        print(f"{label} {i:06X} cpu={vcc[i]:02X} human={human_v[i]:02X}")
show(i1, "P1", vhc)
show(i2, "P2", vch)

# pairs with identical (cpu, human) values
s2 = {}
for j in i2: s2.setdefault((vcc[j], vch[j]), []).append(j)
print("--- pairs (P1 addr, P2 addr, offset)")
for i in i1:
    for j in s2.get((vcc[i], vhc[i]), []):
        if abs(j - i) <= 0x10000:
            print(f"PAIR {i:06X} {j:06X} off={j-i:+X} cpu={vcc[i]:02X} human={vhc[i]:02X}")
