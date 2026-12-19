"""Batch 4 group 4: humanoid monsters built on the MakeHuman body (scaled, thickened, with their own heads, horns,
tusks, bellies, hides and gear sculpted in). They keep the people skeleton, so all people animations work.
Paint: R skin/hide, G cloth/leather/hair, B horn/bone/metal; eye flag (glowing eyes). Writes b4/<id>_raw.npz,
b4/<id>_joints.json (scaled people joints) and the nearest MakeHuman vertex per vertex (for the skin weights)."""
import sys, json, numpy as np
sys.path.insert(0, "/home/claude/scripts")
from b3_sdf import Sculpt, _cap, _ell, _box, smin
from b3_mhsdf import body
from scipy.spatial import cKDTree
V3 = lambda *a: np.array(a, np.float32)

class Monster:
    """SDF: the MakeHuman body scaled by k (about the feet) and inflated by t, plus extras; tagged parts for paint"""
    def __init__(s, sx, k, t):
        s.S, s.JJ = body(sx); s.k, s.t = k, t; s.add = []; s.cut = []
    # everything is authored at human scale (k = 1) around the MakeHuman joints and scaled by k as a whole
    def J(s, name): return np.asarray(s.JJ[name], np.float32)
    def ueval(s, Q):
        d = s.S.eval(Q) - s.t
        for f, kk, tag in s.add: d = smin(d, f(Q), kk)
        for f in s.cut: d = np.maximum(d, -f(Q))
        return d
    def eval(s, P, ctr=None, rad=None): return s.ueval(P / s.k) * s.k
    def tags(s, P, w):
        Q = P / s.k; out = np.zeros(P.shape[:-1], np.int32); names = [None]
        for f, kk, tag in s.add:
            if tag is None: continue
            if tag not in names: names.append(tag)
            out[f(Q) < w / s.k] = names.index(tag)
        return out, names
    mesh = Sculpt.mesh
    def ell(s, c, r, k=0.02, tag=None): s.add.append((lambda P, c=np.asarray(c, np.float32), r=np.asarray(r, np.float32): _ell(P, c, r), k, tag))
    def cap(s, a, b, r1, r2=None, k=0.02, tag=None):
        r2 = r1 if r2 is None else r2; s.add.append((lambda P, a=np.asarray(a, np.float32), b=np.asarray(b, np.float32): _cap(P, a, b, r1, r2), k, tag))
    def shell(s, region, t, tag, bulk=None):
        """clothing or armour: the scaled body inflated by t inside region(P) < 0"""
        s.add.append((lambda P: np.maximum(s.S.eval(P) - min(max(s.t, 0.0), 0.06) - t - (bulk(P) if bulk else 0), region(P)), 0.004, tag))
    def horn(s, base, d1, d2, r, segs=6, tag="bone"):
        pts = [base + d1 * u + d2 * u * u for u in np.linspace(0, 1, segs + 1)]
        for i in range(segs): s.cap(pts[i], pts[i + 1], r * (1 - i / segs) + 0.003, r * (1 - (i + 1) / segs) + 0.002, k=0.01, tag=tag)

def ybetween(P, a, b): return np.maximum(a - P[..., 1], P[..., 1] - b)
def loin(M, top, bot, w=0.32):
    k = 1.0; return lambda P: np.maximum(ybetween(P, bot * k, top * k), np.abs(P[..., 0]) - w * k)

def eyes(M, r=0.012, fwd=0.0, tag="eye"):
    for n in ("1", "-1"):
        e = M.J("eye_" + n); M.ell(e + V3(0, 0, fwd), V3(r, r, r), k=0.003, tag=tag)

def build(mid):
    if mid == "goblin":
        M = Monster("m", 0.62, 0.004)
        h = M.J("head"); M.ell(h + V3(0, 0.1, -0.05), V3(0.08, 0.075, 0.075), k=0.04)                  # big head
        for s in (1, -1): M.cap(h + V3(0.07 * s, 0.05, -0.01), h + V3(0.2 * s, 0.11, -0.05), 0.025, 0.004, k=0.015)   # long ears
        M.cap(h + V3(0, 0.03, 0.09), h + V3(0, -0.01, 0.14), 0.016, 0.007, k=0.01)                 # hooked nose
        M.shell(loin(M, 1.0, 0.72), 0.008, "cloth"); 
        eyes(M, 0.012, 0.01)
    elif mid == "gnome":
        M = Monster("m", 0.48, 0.01)
        M.ell(M.J("spine") + V3(0, 0.02, 0.06), V3(0.14, 0.15, 0.13) * 1.0, k=0.04)                 # pot belly
        h = M.J("head"); M.cap(h + V3(0, -0.03, 0.075), h + V3(0, -0.15, 0.1), 0.06, 0.025, k=0.02, tag="hair")   # beard
        M.ell(h + V3(0, 0.02, 0.1), V3(0.025, 0.022, 0.025), k=0.01)                                          # nose
        M.cap(h + V3(0, 0.07, -0.01), h + V3(0, 0.28, -0.06), 0.1, 0.005, k=0.015, tag="metal")             # pointed hat (B)
        M.shell(lambda P: np.maximum(ybetween(P, 0.5 , 1.42 ), np.abs(P[..., 0]) - 0.2 ), 0.012, "metal")                                 # coat
        eyes(M, 0.008, 0.005)
    elif mid == "kobold":
        M = Monster("m", 0.62, 0.006)
        h = M.J("head"); M.cap(h + V3(0, 0.0, 0.03), h + V3(0, -0.03, 0.17), 0.06, 0.035, k=0.03)            # snout
        for s in (1, -1): M.horn(h + V3(0.04 * s, 0.07, -0.02), V3(0.02 * s, 0.03, -0.06), V3(0, 0.02, -0.02), 0.012)
        hp = M.J("hips"); M.cap(hp + V3(0, -0.02, -0.08), hp + V3(0, -0.45, -0.5), 0.06, 0.01, k=0.03)          # tail
        M.shell(lambda P: np.maximum(ybetween(P, 0.85 , 1.42 ), np.abs(P[..., 0]) - 0.19 ), 0.01, "cloth")
        eyes(M, 0.011, 0.012)
    elif mid == "orc":
        M = Monster("m", 1.19, 0.01)
        h = M.J("head"); M.ell(h + V3(0, 0.04, 0.07), V3(0.08, 0.025, 0.04), k=0.02)                          # brow
        for s in (1, -1):
            M.cap(h + V3(0.025 * s, -0.06, 0.09), h + V3(0.035 * s, -0.0, 0.12), 0.01, 0.003, k=0.004, tag="bone")   # tusks
            M.cap(h + V3(0.08 * s, 0.03, -0.02), h + V3(0.13 * s, 0.07, -0.05), 0.022, 0.004, k=0.01)                  # ears
        M.shell(lambda P: np.maximum(ybetween(P, 0.62 , 1.42 ), np.abs(P[..., 0]) - 0.19 ), 0.012, "cloth",
                bulk=lambda P: 0.0025 * np.abs(np.sin(P[..., 1] * 28)))                                                   # hide armour
        for s in (1, -1): M.ell(M.J("shoulder_" + ("1" if s > 0 else "-1")) + V3(0.02 * s, 0.06, 0), V3(0.11, 0.07, 0.11), k=0.01, tag="metal")  # pauldron
        eyes(M, 0.012, 0.006)
    elif mid == "troll":
        M = Monster("m", 1.7, 0.016)
        h = M.J("head"); M.cap(h + V3(0, 0.02, 0.1), h + V3(0, -0.06, 0.2), 0.05, 0.035, k=0.03)               # huge nose
        for s in (1, -1):
            M.cap(h + V3(0.04 * s, -0.12, 0.12), h + V3(0.06 * s, -0.04, 0.17), 0.018, 0.004, k=0.006, tag="bone")
            n = "1" if s > 0 else "-1"; M.ell(M.J("wrist_" + n) + V3(0.0, -0.08, 0.03), V3(0.09, 0.13, 0.08), k=0.04)   # big hands
        M.ell(M.J("chest") + V3(0, 0.12, -0.12), V3(0.3, 0.22, 0.2), k=0.08)                                   # hunched back
        M.shell(loin(M, 1.0, 0.68, 0.3), 0.02, "cloth")
        eyes(M, 0.01, 0.01)
    elif mid == "ogre":
        M = Monster("m", 1.64, 0.022)
        M.ell(M.J("spine") + V3(0, -0.05, 0.12), V3(0.36, 0.4, 0.32), k=0.08)                                # belly
        h = M.J("head"); M.ell(h + V3(0, -0.06, 0.06), V3(0.12, 0.1, 0.09), k=0.04)                            # jowls
        M.shell(loin(M, 1.0, 0.7, 0.4), 0.025, "cloth")
        for i in range(9):
            a = (i / 8 - 0.5) * 2.4; c = M.J("neck") + V3(0.2 * np.sin(a), -0.12 - 0.05 * np.cos(a * 1.3), 0.14 * np.cos(a) + 0.04)
            M.cap(c, c + V3(0, -0.07, 0.02), 0.02, 0.008, k=0.005, tag="bone")                                    # bone necklace
        eyes(M, 0.012, 0.008)
    elif mid == "minotaur":
        M = Monster("m", 1.58, 0.014)
        h = M.J("head"); M.ell(h + V3(0, 0.03, 0.03), V3(0.14, 0.13, 0.15), k=0.06)                            # bull skull
        M.cap(h + V3(0, -0.02, 0.08), h + V3(0, -0.12, 0.26), 0.1, 0.075, k=0.05)                             # muzzle
        for s in (1, -1):
            M.horn(h + V3(0.1 * s, 0.1, 0.0), V3(0.25 * s, 0.05, 0.05), V3(0.05 * s, 0.18, 0.08), 0.045)
            M.cap(h + V3(0.12 * s, 0.06, -0.03), h + V3(0.2 * s, 0.02, -0.05), 0.03, 0.01, k=0.01)              # ears
        M.ell(M.J("neck") + V3(0, 0.02, -0.06), V3(0.22, 0.18, 0.18), k=0.08)                                   # neck hump
        M.shell(loin(M, 1.02, 0.62, 0.36), 0.02, "cloth"); M.ell(h + V3(0, -0.11, 0.3), V3(0.04, 0.04, 0.01), k=0.005, tag="metal")   # nose ring
        eyes(M, 0.014, 0.03)
    elif mid == "golem":
        M = Monster("m", 1.47, 0.04)
        rng = np.random.default_rng(3)
        for b0, b1, r in (("chest", "neck", 0.3), ("hips", "chest", 0.28), ("shoulder_1", "elbow_1", 0.16), ("shoulder_-1", "elbow_-1", 0.16),
                          ("elbow_1", "wrist_1", 0.15), ("elbow_-1", "wrist_-1", 0.15), ("thigh_1", "knee_1", 0.17), ("thigh_-1", "knee_-1", 0.17),
                          ("knee_1", "ankle_1", 0.15), ("knee_-1", "ankle_-1", 0.15)):
            a, b = M.J(b0), M.J(b1); c = (a + b) / 2; L = np.linalg.norm(b - a)
            M.add.append((lambda P, c=c, h=V3(r * 0.5, L * 0.48, r * 0.45) * (0.9 + 0.2 * rng.random()): _box(P, c, h, 0.03), 0.03, None))
            M.add.append((lambda P, c=c: np.abs(P[..., 1] - c[1]) - 0.012 + np.maximum(0, _ell(P, c, V3(r * 0.56, 0.02, r * 0.5))), 0.004, "metal"))   # iron band
        M.ell(M.J("head") + V3(0, 0.02, 0.02), V3(0.15, 0.13, 0.14), k=0.04)
        eyes(M, 0.02, 0.06)
    elif mid == "imp":
        M = Monster("m", 0.55, 0.003)
        h = M.J("head")
        for s_ in (1, -1):
            M.horn(h + V3(0.035 * s_, 0.1, 0.02), V3(0.02 * s_, 0.06, -0.01), V3(0, 0.01, -0.04), 0.014)
            M.cap(h + V3(0.07 * s_, 0.04, -0.01), h + V3(0.12 * s_, 0.07, -0.03), 0.016, 0.003, k=0.008)
            c = M.J("chest") + V3(0.06 * s_, 0.02, -0.08)                     # small bat wings, folded up behind the shoulders
            M.cap(c, c + V3(0.12 * s_, 0.18, -0.06), 0.012, 0.006, k=0.01, tag="bone")
            M.add.append((lambda P, c=c, s_=s_: np.maximum(np.abs(P[..., 2] - (c[2] - 0.05) + 0.2 * (P[..., 0] - c[0]) * s_) - 0.004,
                          np.maximum(_ell(P, c + V3(0.09 * s_, 0.06, -0.04), V3(0.11, 0.16, 0.2)), -(P[..., 1] - c[1] + 0.12))), 0.004, "cloth"))
        hp = M.J("hips"); M.cap(hp + V3(0, -0.03, -0.07), hp + V3(0, -0.3, -0.3), 0.02, 0.006, k=0.02)
        M.ell(hp + V3(0, -0.3, -0.31), V3(0.02, 0.03, 0.01), k=0.005, tag="bone")
        eyes(M, 0.012, 0.01)
    elif mid == "demon":
        M = Monster("m", 1.55, 0.01)
        h = M.J("head")
        for s_ in (1, -1):
            M.horn(h + V3(0.06 * s_, 0.12, 0.03), V3(0.12 * s_, 0.12, -0.05), V3(0.02 * s_, 0.06, -0.16), 0.04)
            n = "1" if s_ > 0 else "-1"; M.ell(M.J("shoulder_" + n) + V3(0.02 * s_, 0.03, 0), V3(0.1, 0.08, 0.1), k=0.05)
            c = M.J("chest") + V3(0.08 * s_, 0.05, -0.12)                    # large folded wings
            M.cap(c, c + V3(0.35 * s_, 0.45, -0.15), 0.03, 0.012, k=0.02, tag="bone")
            M.cap(c + V3(0.35 * s_, 0.45, -0.15), c + V3(0.45 * s_, -0.4, -0.2), 0.012, 0.004, k=0.01, tag="bone")
            M.add.append((lambda P, c=c, s_=s_: np.maximum(np.abs(P[..., 2] - (c[2] - 0.12) + 0.3 * (P[..., 0] - c[0]) * s_) - 0.006,
                          np.maximum(_ell(P, c + V3(0.25 * s_, 0.0, -0.15), V3(0.25, 0.5, 0.3)), -(P[..., 1] - c[1] + 0.45))), 0.006, "cloth"))
        hp = M.J("hips"); M.cap(hp + V3(0, -0.05, -0.12), hp + V3(0, -0.75, -0.6), 0.06, 0.012, k=0.04)
        M.shell(loin(M, 1.0, 0.75, 0.3), 0.012, "cloth")
        M.ell(M.J("chest") + V3(0, 0.02, 0.06), V3(0.2, 0.1, 0.08), k=0.06)
        eyes(M, 0.012, 0.01)
    elif mid == "lich":
        M = build("skeleton"); k = M.k
        M.shell(lambda P: ybetween(P, 0.08, 1.45), 0.04, "cloth",
                bulk=lambda P: 0.03 * np.clip((0.95 - P[..., 1]) / 0.9, 0, 1) + 0.008 * np.abs(np.sin(np.arctan2(P[..., 0], P[..., 2]) * 9)))
        h = M.J("head"); M.cap(h + V3(0, 0.12, -0.02), h + V3(0, 0.22, -0.1), 0.11, 0.03, k=0.03, tag="cloth")      # hood back
        for i in range(7):
            a = (i / 6 - 0.5) * 2.2; c = h + V3(0.08 * np.sin(a), 0.14, 0.08 * np.cos(a))
            M.cap(c, c + V3(0, 0.07, 0), 0.012, 0.003, k=0.004, tag="metal")                                          # crown
        return M
    elif mid == "skeleton":   # base for g_skel, lich and risen dead: bones only
        M = Monster("m", 1.0, -0.2)                                  # the body itself is cut away entirely
        M.add = []
        def bonecap(a, b, r): M.cap(a, b, r, r * 0.8, k=0.006, tag="bone")
        J = lambda n: M.J(n)
        M.ell(J("head") + V3(0, 0.05, 0.02), V3(0.075, 0.09, 0.095), k=0.01, tag="bone")               # skull
        M.cap(J("head") + V3(0, -0.03, 0.04), J("head") + V3(0, -0.06, 0.08), 0.045, 0.035, k=0.01, tag="bone")   # jaw
        for k_ in range(6): M.add.append((lambda P, k_=k_: np.maximum(np.abs(np.hypot(P[..., 0] / 1.15, P[..., 2] - J("chest")[2]) - 0.11 + k_ * 0.005) - 0.008, np.abs(P[..., 1] - (J("chest")[1] + 0.12 - k_ * 0.05)) - 0.01), 0.008, "bone"))
        bonecap(J("hips"), J("neck"), 0.022); bonecap(J("neck"), J("head"), 0.016)
        M.ell(J("hips") + V3(0, -0.02, 0), V3(0.13, 0.07, 0.07), k=0.01, tag="bone")
        for n in ("1", "-1"):
            bonecap(J("clav_" + n), J("shoulder_" + n), 0.01); bonecap(J("shoulder_" + n), J("elbow_" + n), 0.017); bonecap(J("elbow_" + n), J("wrist_" + n), 0.013)
            bonecap(J("wrist_" + n), J("hand_end_" + n), 0.01); bonecap(J("thigh_" + n), J("knee_" + n), 0.022); bonecap(J("knee_" + n), J("ankle_" + n), 0.018)
            bonecap(J("ankle_" + n), J("toe_end_" + n), 0.014)
            for e in ("elbow_", "knee_"): M.ell(J(e + n), V3(0.025, 0.025, 0.025), k=0.01, tag="bone")
        M.t = -5.0     # no flesh
        eyes(M, 0.015, -0.02)
    else:
        raise SystemExit("unknown " + mid)
    return M

if __name__ == "__main__":
    import os
    for mid in sys.argv[1:]:
        M = build(mid); k = M.k
        V, F = M.mesh([-0.75 * k, -0.03, -0.45 * k], [0.75 * k, 1.95 * k + 0.4, 0.5 * k], max(0.004, 0.0035 * k), block=40)
        tag, names = M.tags(V, 0.006 * k)
        col = np.zeros((len(V), 3), np.float32); col[:, 0] = 1
        for nm, ch in (("cloth", 1), ("hair", 1), ("bone", 2), ("metal", 2)):
            if nm in names: m = tag == names.index(nm); col[m] = 0; col[m, ch] = 1
        eye = tag == names.index("eye") if "eye" in names else np.zeros(len(V), bool)
        d = np.load(f"/home/claude/b3/{'m'}_built.npz"); BV = d["v"] * k
        near = cKDTree(BV).query(V)[1]
        J = {n: (np.asarray(v) * k).tolist() if isinstance(v, list) else v for n, v in json.load(open("/home/claude/b3/m_joints.json")).items()}
        J["meta"] = dict(k=k)
        np.savez(f"/home/claude/b4/{mid}_raw.npz", v=V, f=F, col=col, eye=eye, near=near); json.dump(J, open(f"/home/claude/b4/{mid}_joints.json", "w"), indent=1)
        print(mid, len(V), len(F), flush=True)
