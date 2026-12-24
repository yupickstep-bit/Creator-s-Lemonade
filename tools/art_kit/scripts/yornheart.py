"""The yornheart item. Writes b4v2/yornheart_hi.npz + joints (meta H) for v2_build_sdf.py (paint recipe with glow on the core).
The cocoons it comes from: yorn_cocoon.py."""
import sys, json, numpy as np
sys.path.insert(0, "/home/claude/scripts")
from b3_sdf import Sculpt
V3 = lambda *a: np.array(a, np.float32)

def yornheart():
    S = Sculpt(); H = 0.3
    S.ell(V3(-0.03, 0.15, 0), V3(0.06, 0.07, 0.05), k=0.02, tag="G"); S.ell(V3(0.03, 0.15, 0), V3(0.06, 0.07, 0.05), k=0.02, tag="G")
    S.cap(V3(0, 0.15, 0), V3(0, 0.04, 0), 0.07, 0.005, k=0.03, tag="G")
    for i in range(6): a = i * 1.05; S.cap(V3(0.0, 0.15, 0), V3(0.13 * np.cos(a), 0.15 + 0.1 * np.sin(a), 0.03), 0.008, 0.002, k=0.01, tag="B")   # stone veins
    return S, H, ([-0.2, -0.02, -0.12], [0.2, 0.32, 0.12])

if __name__ == "__main__":
    nm = "yornheart"; S, H, (lo, hi) = yornheart()
    h = max(H / 350, 0.0012)
    V, F = S.mesh(np.array(lo, np.float32), np.array(hi, np.float32), h, block=40)
    tag, names = S.tags(V, h * 1.2)
    col = np.zeros((len(V), 3), np.float32); col[:, 0] = 1
    for n_, ch in (("G", 1), ("B", 2)):
        if n_ in names: m = tag == names.index(n_); col[m] = 0; col[m, ch] = 1
    np.savez(f"/home/claude/b4v2/{nm}_hi.npz", v=V, f=F, col=col, eye=np.zeros(len(V), bool))
    json.dump({"meta": {"H": H}}, open(f"/home/claude/b4v2/{nm}_joints.json", "w"))
    print(nm, len(V), flush=True)
