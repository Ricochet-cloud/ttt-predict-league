"""Find addresses holding selected character IDs. Dumps are 0x200000-0x3FFFFF taken at fight start."""
import numpy as np, itertools, sys
BASE = 0x200000
labels = {  # slot order: P1 lead, P1 partner, P2 lead, P2 partner
    "s1": ["Nina", "Hwoarang", "Xiaoyu", "Law"],
    "s2": ["Paul", "Lei", "Jin", "Hwoarang"],
    "s3": ["Hwoarang", "Nina", "Yoshimitsu", "King"],
    "s4": ["Jin", "Lei", "Jin", "Yoshimitsu"],
}
suffix = sys.argv[1] if len(sys.argv) > 1 else "fight"
S = list(labels)
D = np.stack([np.fromfile(f"lua/cpuai/sel/{s}_{suffix}.bin", dtype=np.uint8) for s in S])  # (n, N)

def consistent(vals, names, mapping=None):
    m = dict(mapping or {})
    for v, c in zip(vals, names):
        if c in m and m[c] != v: return None
        m[c] = v
    if len(set(m.values())) != len(m): return None
    return m

passing = []
for k in range(4):
    names = [labels[s][k] for s in S]
    # vectorized prefilter: samples with same name must have same value; different names different value
    ok = np.ones(D.shape[1], bool)
    for i, j in itertools.combinations(range(len(S)), 2):
        same = D[i] == D[j]
        ok &= same if names[i] == names[j] else ~same
    idx = np.nonzero(ok)[0]
    passing.append(idx)
    print(f"slot {k}: {len(idx)} candidates")

# search P1lead a, and other slots within +-0x400 consistent with one global mapping
res = []
p = [set(x.tolist()) for x in passing]
for a in passing[0]:
    m0 = consistent(D[:, a], [labels[s][0] for s in S])
    for k in (1, 2, 3):
        pass
    for b in range(max(0, a - 0x400), min(D.shape[1], a + 0x400)):
        if b not in p[1]: continue
        m1 = consistent(D[:, b], [labels[s][1] for s in S], m0)
        if not m1: continue
        for c in range(max(0, a - 0x400), min(D.shape[1], a + 0x400)):
            if c not in p[2]: continue
            m2 = consistent(D[:, c], [labels[s][2] for s in S], m1)
            if not m2: continue
            for d in range(max(0, a - 0x400), min(D.shape[1], a + 0x400)):
                if d not in p[3]: continue
                m3 = consistent(D[:, d], [labels[s][3] for s in S], m2)
                if m3:
                    res.append((a, b, c, d, m3))
print("quadruples:", len(res))
for a, b, c, d, m in res[:40]:
    print(" ".join(f"{x + BASE:06X}" for x in (a, b, c, d)), {k: f"{v:02X}" for k, v in sorted(m.items())})
