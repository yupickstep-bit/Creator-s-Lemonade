"""Batch 4.2 / handoff item 1: mount_horse body (heavy working horse). Sculpted as an SDF, meshed, painted:
vertex colour R coat, G hair (mane, tail, feathering), B hoof; alpha unused. Writes b4/horse_raw.npz + b4/horse_joints.json.
Y-up, facing +Z, metres, origin on the ground under the barrel."""
import sys, json, os, numpy as np
sys.path.insert(0, "/home/claude/scripts")
from b3_sdf import Sculpt, _cap, _ell
os.makedirs("/home/claude/b4", exist_ok=True)
def sculpt():
    S = Sculpt(); V = lambda *a: np.array(a, np.float32)
    J = {}
    # trunk: barrel, chest and shoulders, hindquarters, withers and croup
    S.ell(V(0, 1.25, 0.0), V(0.32, 0.38, 0.62), k=0.06)
    S.ell(V(0, 1.30, 0.52), V(0.28, 0.37, 0.33), k=0.08)
    S.ell(V(0, 1.35, -0.6), V(0.32, 0.33, 0.37), k=0.08)
    S.ell(V(0, 1.47, 0.42), V(0.1, 0.12, 0.22), k=0.06)          # withers
    S.ell(V(0, 1.03, 0.05), V(0.24, 0.1, 0.45), k=0.06)           # belly
    for s in (1, -1):
        S.ell(V(0.17 * s, 1.36, -0.7), V(0.15, 0.24, 0.24), k=0.06)    # haunches
        S.ell(V(0.2 * s, 1.27, 0.55), V(0.1, 0.26, 0.16), k=0.06)      # shoulder blades
    # neck and head (head carried at about 45 degrees)
    S.cap(V(0, 1.42, 0.62), V(0, 1.82, 0.98), 0.22, 0.12, k=0.07)
    S.cap(V(0, 1.52, 0.62), V(0, 1.9, 0.94), 0.1, 0.07, k=0.06)     # crest
    S.ell(V(0, 1.9, 1.07), V(0.115, 0.13, 0.16), k=0.05)            # skull
    S.ell(V(0, 1.78, 1.08), V(0.11, 0.12, 0.15), k=0.05)              # jowls
    S.cap(V(0, 1.84, 1.13), V(0, 1.62, 1.34), 0.09, 0.08, k=0.05)    # face
    S.ell(V(0, 1.59, 1.36), V(0.085, 0.08, 0.08), k=0.03)           # muzzle
    for s in (1, -1):
        S.cap(V(0.055 * s, 2.0, 1.02), V(0.075 * s, 2.13, 1.0), 0.03, 0.008, k=0.02)   # ears
        S.ell(V(0.035 * s, 1.58, 1.43), V(0.014, 0.014, 0.011), k=0.004, cut=True)       # nostrils
        S.ell(V(0.085 * s, 1.88, 1.14), V(0.022, 0.018, 0.022), k=0.008, tag="eye")    # eyes
    # legs: front (shoulder, elbow, knee, fetlock, hoof) and hind (hip, stifle, hock, fetlock, hoof)
    for s, side in ((1, "l"), (-1, "r")):
        x = 0.18 * s
        sh, el, kn, fe, ho = V(0.2 * s, 1.28, 0.6), V(x, 1.0, 0.5), V(x * 0.95, 0.52, 0.52), V(x * 0.95, 0.17, 0.55), V(x * 0.95, 0.045, 0.6)
        S.cap(sh, el, 0.14, 0.11, k=0.06); S.cap(el, kn, 0.1, 0.058, k=0.04); S.ell(kn, V(0.055, 0.05, 0.055), k=0.02)
        S.cap(kn, fe, 0.05, 0.045, k=0.02); S.ell(fe, V(0.05, 0.05, 0.055), k=0.02); S.cap(fe, ho, 0.04, 0.045, k=0.02)
        S.cap(ho + V(0, 0.035, 0), ho + V(0, -0.04, 0.01), 0.07, 0.078, k=0.01, tag="hoof")
        S.cap(fe + V(0, 0.08, -0.03), ho + V(0, 0.0, -0.02), 0.06, 0.085, k=0.02, tag="hair")       # feathering
        J[f"f{side}"] = [sh.tolist(), el.tolist(), kn.tolist(), fe.tolist(), ho.tolist(), (ho + V(0, -0.04, 0.1)).tolist()]
        hp, st, hk, fe2, ho2 = V(0.2 * s, 1.32, -0.66), V(0.22 * s, 1.02, -0.42), V(x, 0.6, -0.74), V(x * 0.95, 0.17, -0.66), V(x * 0.95, 0.045, -0.62)
        S.ell((hp + st) / 2, V(0.13, 0.22, 0.17), k=0.06); S.cap(st, hk, 0.11, 0.06, k=0.05); S.ell(hk, V(0.05, 0.06, 0.06), k=0.02)
        S.cap(hk, fe2, 0.052, 0.045, k=0.02); S.ell(fe2, V(0.05, 0.05, 0.055), k=0.02); S.cap(fe2, ho2, 0.04, 0.045, k=0.02)
        S.cap(ho2 + V(0, 0.035, 0), ho2 + V(0, -0.04, 0.01), 0.07, 0.078, k=0.01, tag="hoof")
        S.cap(fe2 + V(0, 0.08, -0.03), ho2 + V(0, 0.0, -0.02), 0.06, 0.085, k=0.02, tag="hair")
        J[f"h{side}"] = [hp.tolist(), st.tolist(), hk.tolist(), fe2.tolist(), ho2.tolist(), (ho2 + V(0, -0.04, 0.1)).tolist()]
    # mane, forelock and tail (hair)
    for i in range(9):
        t = i / 8; a = V(0, 1.7, 0.5) * (1 - t) + V(0, 2.03, 0.98) * t
        S.cap(a, a + V(0.07, -0.18 - 0.05 * np.sin(t * 9), -0.03), 0.045, 0.014, k=0.03, tag="hair")
        S.cap(a, a + V(0, 0.02, 0), 0.04, 0.03, k=0.03, tag="hair")
    S.cap(V(0, 2.03, 1.02), V(0.0, 1.92, 1.15), 0.04, 0.015, k=0.02, tag="hair")
    S.cap(V(0, 1.55, -0.95), V(0, 1.3, -1.06), 0.07, 0.06, k=0.04)                 # dock
    S.cap(V(0, 1.42, -1.02), V(0, 0.95, -1.12), 0.09, 0.08, k=0.04, tag="hair")
    S.cap(V(0, 0.95, -1.12), V(0.02, 0.5, -1.08), 0.08, 0.03, k=0.04, tag="hair")
    J["spine"] = [[0, 1.33, -0.62], [0, 1.36, -0.1], [0, 1.4, 0.35], [0, 1.45, 0.62]]
    J["neck"] = [[0, 1.45, 0.62], [0, 1.68, 0.82], [0, 1.9, 1.0]]
    J["head"] = [[0, 1.9, 1.0], [0, 1.6, 1.42]]
    J["jaw"] = [[0, 1.78, 1.06], [0, 1.58, 1.38]]
    J["tail"] = [[0, 1.55, -0.95], [0, 1.3, -1.06], [0, 0.95, -1.12], [0.02, 0.5, -1.08]]
    return S, J, V

if __name__ == "__main__":
    S, J, V = sculpt()
    V_, F = S.mesh([-0.45, -0.06, -1.3], [0.45, 2.2, 1.6], 0.006, block=40)
    tag, names = S.tags(V_, 0.006)
    col = np.zeros((len(V_), 3), np.float32); col[:, 0] = 1
    for nm, ch in (("hair", 1), ("hoof", 2)):
        if nm in names: m = tag == names.index(nm); col[m] = 0; col[m, ch] = 1
    eye = tag == names.index("eye") if "eye" in names else np.zeros(len(V_), bool)
    np.savez("/home/claude/b4/horse_raw.npz", v=V_, f=F, col=col, eye=eye)
    json.dump(J, open("/home/claude/b4/horse_joints.json", "w"), indent=1)
    print("horse", len(V_), len(F), names)
