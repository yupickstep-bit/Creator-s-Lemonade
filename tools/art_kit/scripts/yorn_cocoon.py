"""Yornlands cocoons: cracked stone shell around a pink Riftlight core; cracks widen each stage (1..4); stage 5 is the
hatch burst (the shell broken open, shards around). Also the yornheart item. Writes b4v2/<id>_hi.npz + joints (meta H) for
v2_build_sdf.py (paint recipe with glow on the core)."""
import sys, os, json, numpy as np
sys.path.insert(0, "/home/claude/scripts")
from b3_sdf import Sculpt, _ell
import v2_detail as DT
V3 = lambda *a: np.array(a, np.float32)

def cocoon(stage):
    S = Sculpt(); H = 3.2
    c = V3(0, 1.45, 0); R = V3(1.05, 1.5, 1.0)
    width = {1: 0.012, 2: 0.03, 3: 0.06, 4: 0.11, 5: 0.0}[stage]
    def shell(P):
        out = _ell(P, c, R) + 0.04 * DT.fbm(P, 2.5, 3, 31); inn = _ell(P, c, R * 0.86)
        d = np.maximum(out, -inn)
        if stage < 5:
            _, e = DT.cells(P, 2.2, 32); crack = width - e * 0.55        # >0 inside a crack
            d = np.maximum(d, crack * 0.6)
        else:   # broken open: the top half gone, jagged rim
            rim = c[1] + 0.2 + 0.25 * DT.fbm(P * [1, 0, 1], 3.0, 2, 33)
            d = np.maximum(d, P[..., 1] - rim)
        return d
    S._push("add", shell, c, 1.8, 0.0, "R")
    S.ell(V3(0, 0.12, 0), V3(1.25, 0.25, 1.2), k=0.25, tag="B")                                    # rubble base
    S.ell(c + V3(0, -0.05 if stage < 5 else -0.4, 0), R * (0.72 if stage < 5 else 0.5), k=0.05, tag="G")   # Riftlight core (glows)
    if stage == 5:
        rng = np.random.default_rng(5)
        for i in range(9):                                                                            # fallen shell shards
            a = rng.random() * 6.28; r = 1.4 + rng.random() * 0.9; p = V3(r * np.cos(a), 0.15, r * np.sin(a))
            S.box(p, V3(0.25 + 0.2 * rng.random(), 0.06, 0.18 + 0.15 * rng.random()), r=0.03, k=0.05, tag="R")
    return S, H, ([-2.6, -0.05, -2.6], [2.6, 3.4, 2.6])

def yornheart():
    S = Sculpt(); H = 0.3
    S.ell(V3(-0.03, 0.15, 0), V3(0.06, 0.07, 0.05), k=0.02, tag="G"); S.ell(V3(0.03, 0.15, 0), V3(0.06, 0.07, 0.05), k=0.02, tag="G")
    S.cap(V3(0, 0.15, 0), V3(0, 0.04, 0), 0.07, 0.005, k=0.03, tag="G")
    for i in range(6): a = i * 1.05; S.cap(V3(0.0, 0.15, 0), V3(0.13 * np.cos(a), 0.15 + 0.1 * np.sin(a), 0.03), 0.008, 0.002, k=0.01, tag="B")   # stone veins
    return S, H, ([-0.2, -0.02, -0.12], [0.2, 0.32, 0.12])

if __name__ == "__main__":
    for nm in sys.argv[1:] or [f"cocoon_stage{i}" for i in range(1, 6)] + ["yornheart"]:
        S, H, (lo, hi) = cocoon(int(nm[-1])) if nm.startswith("cocoon") else yornheart()
        h = max(H / 350, 0.0012)
        V, F = S.mesh(np.array(lo, np.float32), np.array(hi, np.float32), h, block=40)
        tag, names = S.tags(V, h * 1.2)
        col = np.zeros((len(V), 3), np.float32); col[:, 0] = 1
        for n_, ch in (("G", 1), ("B", 2)):
            if n_ in names: m = tag == names.index(n_); col[m] = 0; col[m, ch] = 1
        np.savez(f"/home/claude/b4v2/{nm}_hi.npz", v=V, f=F, col=col, eye=np.zeros(len(V), bool))
        json.dump({"meta": {"H": H}}, open(f"/home/claude/b4v2/{nm}_joints.json", "w"))
        print(nm, len(V), flush=True)
