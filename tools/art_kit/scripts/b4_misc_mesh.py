"""Batch 4 group 5: small monsters with their own anatomy - slime, skull, eye, gazer, shroom, spider, spiderq, beetle,
worm, bat, pet_bat, dummy. Y up, +Z forward, metres. Writes b4/<id>_raw.npz (col R main, G second, B third; eye) and
b4/<id>_joints.json with the template name and the bone list [name, head, tail, parent] used by b4_gen_rig.py."""
import sys, json, numpy as np
sys.path.insert(0, "/home/claude/scripts")
from b3_sdf import Sculpt, _ell
V3 = lambda *a: np.array(a, np.float32)

class B:
    def __init__(s): s.L = []
    def __call__(s, n, h, t, p=None): s.L.append([n, [float(x) for x in h], [float(x) for x in t], p]); return np.asarray(t, np.float32)
    def chain(s, pre, pts, parent):
        for i in range(len(pts) - 1): parent = s(f"{pre}_{i + 1}", pts[i], pts[i + 1], parent) is not None and f"{pre}_{i + 1}"
        return parent

def legs_arachnid(S, b, c, body_r, span, n, thick, root, tag="G", reach=1.0):
    """n legs a side, each 3 segments arching up then down to the ground"""
    for s, L in ((1, "L"), (-1, "R")):
        for i in range(n):
            a = np.radians(-50 + 100 * i / max(n - 1, 1))                 # spread from front to back
            d = V3(np.sin(np.radians(90)) * s * np.cos(a), 0, np.sin(a) * -1 + 0.0) ; d = V3(s * np.cos(a), 0, np.sin(-a) * 1.0)
            d = V3(s * np.cos(a * 0.9), 0, -np.sin(a * 0.9)) if True else d
            p0 = c + d * body_r * 0.8; knee = p0 + d * span * 0.22 * reach + V3(0, span * 0.16, 0)
            ank = p0 + d * span * 0.42 * reach + V3(0, span * 0.05, 0); foot = p0 + d * span * 0.5 * reach; foot[1] = 0.01
            pts = [p0, knee, ank, foot]
            for j in range(3): S.cap(pts[j], pts[j + 1], thick * (1 - 0.25 * j), thick * (0.75 - 0.2 * j), k=0.01, tag=tag)
            for j in range(3): b(f"leg_{L}{i + 1}_{j + 1}", pts[j], pts[j + 1], root if j == 0 else f"leg_{L}{i + 1}_{j}")

def sculpt(sid):
    S = Sculpt(); b = B(); T = ""
    if sid == "slime":
        T = "amorphous"; H = 0.7
        S.ell(V3(0, 0.3, 0), V3(0.45, 0.3, 0.42), k=0.05); S.ell(V3(0, 0.05, 0), V3(0.55, 0.08, 0.52), k=0.12)
        for i in range(7):                                    # surface lumps
            a = i * 0.9; S.ell(V3(0.3 * np.sin(a), 0.32 + 0.1 * np.cos(a * 2), 0.28 * np.cos(a)), V3(0.15, 0.13, 0.15), k=0.08)
        S.ell(V3(0, 0.42, 0.02), V3(0.08, 0.06, 0.07), k=0.01, tag="B"); S.cap(V3(0.12, 0.25, -0.1), V3(0.25, 0.2, 0.05), 0.022, k=0.004, tag="B")   # helm, bone
        for s in (1, -1): S.ell(V3(0.12 * s, 0.48, 0.3), V3(0.045, 0.045, 0.04), k=0.01, tag="eye")
        S.cap(V3(-0.1, 0.3, 0.38), V3(0.1, 0.3, 0.38), 0.03, k=0.02, tag="G")          # mouth lip
        b("root", [0, 0, 0], [0, 0.15, 0]); b("core", [0, 0.1, 0], [0, 0.35, 0], "root"); b("blob_top", [0, 0.35, 0], [0, 0.62, 0], "core")
        for i in range(4):
            a = i * np.pi / 2; d = V3(np.sin(a), 0, np.cos(a)); b(f"blob_side_0{i + 1}", V3(0, 0.25, 0) + d * 0.15, V3(0, 0.22, 0) + d * 0.5, "core")
        for i, s in enumerate((1, -1)):
            b(f"pseudopod_0{i + 1}_1", [0.2 * s, 0.35, 0.15], [0.35 * s, 0.45, 0.3], "core"); b(f"pseudopod_0{i + 1}_2", [0.35 * s, 0.45, 0.3], [0.45 * s, 0.5, 0.45], f"pseudopod_0{i + 1}_1")
        box = ([-0.65, -0.02, -0.6], [0.65, 0.75, 0.6])
    elif sid == "skull":
        T = "floating"; y = 1.5
        S.ell(V3(0, y + 0.08, -0.03), V3(0.2, 0.2, 0.24), k=0.02, tag="R")
        S.ell(V3(0, y - 0.05, 0.12), V3(0.17, 0.12, 0.13), k=0.04, tag="R")
        for s in (1, -1):
            S.ell(V3(0.085 * s, y + 0.02, 0.2), V3(0.06, 0.055, 0.06), k=0.02, cut=True)                 # sockets
            S.ell(V3(0.085 * s, y + 0.01, 0.17), V3(0.03, 0.03, 0.02), k=0.005, tag="eye")              # embers
            S.ell(V3(0.15 * s, y - 0.08, 0.06), V3(0.05, 0.05, 0.06), k=0.03, tag="R")                  # cheekbones
        S.cap(V3(0, y - 0.03, 0.24), V3(0, y - 0.08, 0.26), 0.025, 0.012, k=0.01, cut=True)              # nose hole
        for i in range(8):                                                                               # teeth
            a = (i / 7 - 0.5) * 2.0; S.cap(V3(0.11 * np.sin(a), y - 0.12, 0.2 * np.cos(a) + 0.02), V3(0.11 * np.sin(a), y - 0.16, 0.2 * np.cos(a) + 0.02), 0.014, k=0.003, tag="B")
        S.cap(V3(-0.13, y - 0.2, 0.0), V3(0.13, y - 0.2, 0.0), 0.03, k=0.01, tag="R"); S.ell(V3(0, y - 0.22, 0.13), V3(0.12, 0.04, 0.09), k=0.04, tag="R")   # jaw
        S.cap(V3(0, y - 0.25, -0.05), V3(0, y - 0.55, -0.15), 0.05, 0.01, k=0.04, tag="G")             # grave-dust wisp
        b("root", [0, 0, 0], [0, 0.2, 0]); b("core", [0, y - 0.1, -0.05], [0, y + 0.25, -0.05], "root"); b("jaw", [0, y - 0.15, -0.05], [0, y - 0.2, 0.18], "core")
        b("tail_1", [0, y - 0.25, -0.05], [0, y - 0.4, -0.1], "core"); b("tail_2", [0, y - 0.4, -0.1], [0, y - 0.55, -0.15], "tail_1")
        box = ([-0.3, y - 0.65, -0.35], [0.3, y + 0.35, 0.35])
    elif sid in ("eye", "gazer"):
        T = "floating"; g = sid == "gazer"; R = 0.5 if not g else 0.75; y = 1.3 if not g else 2.0
        S.ell(V3(0, y, 0), V3(R, R, R), k=0.02, tag="R")
        S.ell(V3(0, y, R * 0.72), V3(R * 0.55, R * 0.55, R * 0.32), k=0.01, tag="eye")            # iris (glowing)
        S.ell(V3(0, y + R * 0.42, -R * 0.05), V3(R * 1.05, R * 0.62, R * 1.0), k=0.03, tag="G")        # heavy upper lid
        S.ell(V3(0, y - R * 0.55, -R * 0.1), V3(R * 0.9, R * 0.45, R * 0.85), k=0.03, tag="G")         # lower lid
        b("root", [0, 0, 0], [0, 0.2, 0]); b("core", [0, y - R * 0.5, 0], [0, y + R * 0.5, 0], "root")
        b("lid_up", [0, y, -R * 0.2], [0, y + R * 0.6, R * 0.5], "core"); b("iris", [0, y, R * 0.6], [0, y, R * 0.95], "core")
        ns = 6 if not g else 8
        for i in range(ns):
            a = i * 2 * np.pi / ns; d = V3(np.sin(a), 0, np.cos(a))
            p0 = V3(0, y, 0) + d * R * 0.55 + V3(0, -R * 0.72, 0); p1 = p0 + d * R * 0.35 + V3(0, -R * 0.45, 0); p2 = p1 + d * R * 0.15 + V3(0, -R * (0.4 if not g else 0.7), 0)
            S.cap(p0, p1, R * 0.11, R * 0.07, k=0.03, tag="G"); S.cap(p1, p2, R * 0.07, R * 0.03, k=0.02, tag="G")
            if g: S.cap(p2, p2 + d * R * 0.12 + V3(0, R * 0.05, 0), R * 0.03, R * 0.01, k=0.01, tag="B")
            b(f"stalk_{i + 1:02d}_1", p0, p1, "core"); b(f"stalk_{i + 1:02d}_2", p1, p2, f"stalk_{i + 1:02d}_1")
        if g:
            for i in range(7):                                                                         # ring of lesser eyes
                a = (i / 6 - 0.5) * 2.6; c = V3(R * 0.95 * np.sin(a), y + R * 0.75 * np.cos(a * 0.4) * 0.9, R * 0.55 * np.cos(a))
                c = V3(0, y, 0) + (c - V3(0, y, 0)) / np.linalg.norm(c - V3(0, y, 0)) * R * 0.98
                S.ell(c, V3(R * 0.12, R * 0.12, R * 0.12), k=0.02, tag="G"); S.ell(c + (c - V3(0, y, 0)) * 0.1, V3(R * 0.07, R * 0.07, R * 0.07), k=0.005, tag="eye")
        box = ([-R * 1.4, y - R * 2.4, -R * 1.4], [R * 1.4, y + R * 1.3, R * 1.4])
    elif sid == "shroom":
        T = "fungal_walker"
        S.cap(V3(0, 0.3, 0), V3(0, 0.85, 0), 0.17, 0.13, k=0.05, tag="B")                              # stalk
        S.ell(V3(0, 0.95, 0), V3(0.5, 0.22, 0.5), k=0.05, tag="R"); S.ell(V3(0, 0.82, 0), V3(0.48, 0.1, 0.48), k=0.02, cut=True)   # cap, hollow under
        S.ell(V3(0, 0.86, 0), V3(0.44, 0.05, 0.44), k=0.02, tag="G")                                    # gills
        for i in range(10):
            a = i * 2.4; r = 0.15 + 0.25 * ((i * 0.37) % 1)
            S.ell(V3(r * np.sin(a), 0.95 + 0.2 * np.sqrt(max(0, 1 - (r / 0.5) ** 2)), r * np.cos(a)), V3(0.04, 0.03, 0.04), k=0.01, tag="B")   # warts
        S.cap(V3(0, 0.45, 0.14), V3(0, 0.65, 0.13), 0.022, k=0.01, cut=True)                              # slit mouth
        for s in (1, -1): S.ell(V3(0.08 * s, 0.8, 0.13), V3(0.018, 0.018, 0.015), k=0.003, tag="eye")
        b("root", [0, 0, 0], [0, 0.2, 0]); b("stalk_01", [0, 0.3, 0], [0, 0.6, 0], "root"); b("stalk_02", [0, 0.6, 0], [0, 0.85, 0], "stalk_01"); b("cap", [0, 0.85, 0], [0, 1.15, 0], "stalk_02")
        for s, L in ((1, "L"), (-1, "R")):
            for j, ang in enumerate((0.6, -0.6)):
                pre = f"leg_{L}{j + 1}"; d = V3(s * np.cos(ang) * 0.7, 0, np.sin(ang))
                p0 = V3(0, 0.32, 0) + d * 0.1; p1 = p0 + d * 0.22 + V3(0, -0.12, 0); p2 = p1 + d * 0.1 + V3(0, -0.2, 0)
                S.cap(p0, p1, 0.06, 0.04, k=0.04, tag="B"); S.cap(p1, p2, 0.04, 0.015, k=0.02, tag="B")
                b(pre + "_1", p0, p1, "root"); b(pre + "_2", p1, p2, pre + "_1")
        box = ([-0.6, -0.02, -0.6], [0.6, 1.25, 0.6])
    elif sid in ("spider", "spiderq"):
        T = "arachnid"; q = sid == "spiderq"; k_ = 2.6 if q else 1.0
        c = V3(0, 0.42, 0.12) * k_; a = V3(0, 0.52, -0.38) * k_
        S.ell(c, V3(0.2, 0.13, 0.22) * k_, k=0.03 * k_, tag="R")
        S.ell(a, V3(0.27, 0.24, 0.34) * k_ * (1.25 if q else 1.0), k=0.05 * k_, tag="R")
        S.cap(c + V3(0, 0, -0.12) * k_, a + V3(0, -0.05, 0.25) * k_, 0.07 * k_, k=0.04 * k_)                   # waist
        h = c + V3(0, 0.02, 0.22) * k_; S.ell(h, V3(0.11, 0.09, 0.09) * k_, k=0.03 * k_, tag="R")
        for i, (ex, ey) in enumerate(((0.04, 0.05), (-0.04, 0.05), (0.075, 0.035), (-0.075, 0.035), (0.03, 0.08), (-0.03, 0.08), (0.09, 0.06), (-0.09, 0.06))):
            S.ell(h + V3(ex, ey, 0.07) * k_, V3(0.018, 0.018, 0.018) * k_ * (1.3 if i < 2 else 1), k=0.004, tag="eye")
        for s, L in ((1, "L"), (-1, "R")):
            f0 = h + V3(0.035 * s, -0.05, 0.06) * k_; f1 = f0 + V3(0.01 * s, -0.09, 0.03) * k_
            S.cap(f0, f1, 0.022 * k_, 0.006 * k_, k=0.008, tag="B"); b(f"fang.{L}", f0, f1, "head")
        S.ell(a + V3(0, 0.22, -0.05) * k_, V3(0.06, 0.012, 0.12) * k_, k=0.01, tag="B")                    # hourglass scar
        if q:
            for i in range(6):
                ang = (i / 5 - 0.5) * 2.4; cc = h + V3(0.09 * np.sin(ang), 0.09 + 0.02 * np.cos(ang), 0.02) * k_
                S.cap(cc, cc + V3(0.02 * np.sin(ang), 0.1, -0.02) * k_, 0.015 * k_, 0.004 * k_, k=0.005, tag="B")   # bone crown
            for i in range(5):
                ang = i * 1.3; S.ell(a + V3(0.24 * np.sin(ang), 0.05 + 0.1 * np.cos(ang * 2), 0.28 * np.cos(ang)) * k_ * 1.2, V3(0.07, 0.06, 0.07) * k_, k=0.02 * k_, tag="G")  # egg sacs
        b("root", [0, 0, 0], [0, 0.2 * k_, 0]); b("body", c + V3(0, 0, -0.15) * k_, c + V3(0, 0, 0.15) * k_, "root"); b("head", c + V3(0, 0, 0.15) * k_, h + V3(0, 0, 0.1) * k_, "body")
        b("abdomen", a + V3(0, 0, 0.3) * k_, a + V3(0, 0, -0.35) * k_, "body")
        b.L = [x for x in b.L if not x[0].startswith("fang")] + [x for x in b.L if x[0].startswith("fang")]     # fangs after head
        legs_arachnid(S, b, c, 0.18 * k_, 2.4 * k_ if not q else 7.0 * 0.4 * k_ / 1.0, 4, 0.03 * k_, "body", tag="G")
        sp = 1.3 * k_; box = ([-sp, -0.02, -sp], [sp, 1.1 * k_, sp])
    elif sid == "beetle":
        T = "insectoid"
        S.ell(V3(0, 0.3, -0.05), V3(0.27, 0.2, 0.36), k=0.03, tag="R")                                    # shell
        S.ell(V3(0, 0.18, -0.03), V3(0.25, 0.08, 0.34), k=0.04, tag="G")                                   # belly
        S.cap(V3(0, 0.45, -0.38), V3(0, 0.48, 0.2), 0.012, k=0.004, cut=True)                              # elytra seam
        S.ell(V3(0, 0.27, 0.33), V3(0.14, 0.1, 0.1), k=0.03, tag="R")                                      # head
        S.cap(V3(0, 0.3, 0.4), V3(0, 0.42, 0.52), 0.035, 0.008, k=0.02, tag="B")                           # horn
        for s in (1, -1):
            S.ell(V3(0.09 * s, 0.3, 0.4), V3(0.025, 0.025, 0.02), k=0.003, tag="eye")
            S.cap(V3(0.05 * s, 0.22, 0.42), V3(0.08 * s, 0.2, 0.5), 0.015, 0.005, k=0.005, tag="B")          # mandibles
        b("root", [0, 0, 0], [0, 0.15, 0]); b("body", [0, 0.28, -0.3], [0, 0.28, 0.25], "root"); b("head", [0, 0.27, 0.25], [0, 0.3, 0.45], "body")
        b("elytra.L", [0.05, 0.45, 0.15], [0.12, 0.42, -0.35], "body"); b("elytra.R", [-0.05, 0.45, 0.15], [-0.12, 0.42, -0.35], "body")
        for s, L in ((1, "L"), (-1, "R")):
            for i, z in enumerate((0.18, 0.0, -0.18)):
                p0 = V3(0.2 * s, 0.2, z); p1 = p0 + V3(0.18 * s, 0.08, z * 0.4); p2 = p1 + V3(0.1 * s, -0.27, z * 0.3)
                S.cap(p0, p1, 0.03, 0.022, k=0.01, tag="G"); S.cap(p1, p2, 0.022, 0.01, k=0.008, tag="G")
                b(f"leg_{L}{i + 1}_1", p0, p1, "body"); b(f"leg_{L}{i + 1}_2", p1, p2, f"leg_{L}{i + 1}_1")
        box = ([-0.6, -0.02, -0.5], [0.6, 0.6, 0.65])
    elif sid == "worm":
        T = "serpent"; n = 10; L_ = 5.0; r0 = 0.42
        pts = [V3(0.35 * np.sin(i * 0.55), r0 * (1.0 - 0.05 * i) , 1.5 - L_ * i / n) for i in range(n + 1)]
        pts[0] = V3(0, 0.8, 1.7); pts[1] = V3(0.05, 0.55, 1.3)                                              # head reared a little
        for i in range(n):
            r = r0 * (1 - 0.45 * i / n); S.cap(pts[i], pts[i + 1], r, r * 0.93, k=0.04, tag="R")
            S.add_ring = None
            mid = (pts[i] + pts[i + 1]) / 2; d = pts[i + 1] - pts[i]; d /= np.linalg.norm(d)
            S._push("add", lambda P, c=mid, d=d, r=r: np.maximum(np.abs((P - c) @ d) - 0.03, np.linalg.norm((P - c) - np.outer((P - c).reshape(-1, 3) @ d, d).reshape(P.shape), axis=-1) - r - 0.025), mid, r + 0.05, 0.02, "G")
        m = pts[0] + V3(0, 0.15, 0.25); S.ell(m, V3(0.36, 0.36, 0.2), k=0.05, tag="R"); S.ell(m + V3(0, 0, 0.12), V3(0.24, 0.24, 0.15), k=0.02, cut=True)
        for i in range(12):
            a = i * 2 * np.pi / 12; S.cap(m + V3(0.22 * np.cos(a), 0.22 * np.sin(a), 0.03), m + V3(0.14 * np.cos(a), 0.14 * np.sin(a), 0.05), 0.02, 0.004, k=0.004, tag="B")
        b("root", [0, 0, 0], [0, 0.3, 0]); prev = "root"
        for i in range(n):
            nm = f"seg_{i + 1:02d}"; b(nm, pts[n - i], pts[n - i - 1], prev); prev = nm                       # tail to head
        b("mouth", pts[0], m + V3(0, 0, 0.2), prev)
        for j in range(3):
            a = j * 2 * np.pi / 3 + np.pi / 2; d = V3(np.cos(a), np.sin(a), 0); b(f"petal_{j + 1}", m + d * 0.15, m + d * 0.32 + V3(0, 0, 0.1), "mouth")
        box = ([-1.0, -0.02, -3.8], [1.0, 1.4, 2.2])
    elif sid in ("bat", "pet_bat"):
        T = "chiropteran"; k_ = 1.0 if sid == "bat" else 0.55; c = V3(0, 0.35, 0) * k_
        S.ell(c, V3(0.11, 0.1, 0.17) * k_, k=0.03 * k_, tag="R")
        h = c + V3(0, 0.08, 0.17) * k_; S.ell(h, V3(0.075, 0.07, 0.08) * k_ * (1.25 if k_ < 1 else 1), k=0.02 * k_, tag="R")
        for s in (1, -1):
            S.cap(h + V3(0.04 * s, 0.05, -0.02) * k_, h + V3(0.08 * s, 0.15, -0.04) * k_, 0.03 * k_, 0.006 * k_, k=0.01 * k_, tag="G")   # ears
            S.ell(h + V3(0.035 * s, 0.02, 0.065) * k_, V3(0.014, 0.014, 0.012) * k_ * (1.6 if k_ < 1 else 1), k=0.003, tag="eye")
        S.ell(h + V3(0, 0.0, 0.08) * k_, V3(0.025, 0.03, 0.015) * k_, k=0.01, tag="G")                     # leaf nose
        b("root", [0, 0, 0], np.array([0, 0.2, 0]) * k_); b("body", c + V3(0, 0, -0.15) * k_, c + V3(0, 0, 0.14) * k_, "root"); b("head", c + V3(0, 0.03, 0.14) * k_, h + V3(0, 0, 0.1) * k_, "body")
        span = 1.4 * k_ / 2
        for s, L in ((1, "L"), (-1, "R")):
            sh = c + V3(0.08 * s, 0.05, 0.08) * k_; el = sh + V3(span * 0.3 * s, 0.06 * k_, -0.05 * k_); wr = el + V3(span * 0.35 * s, 0.03 * k_, 0.05 * k_)
            S.cap(sh, el, 0.025 * k_, 0.016 * k_, k=0.01, tag="B"); S.cap(el, wr, 0.016 * k_, 0.01 * k_, k=0.008, tag="B")
            tips = [wr + V3(span * 0.3 * s, 0.02 * k_, 0.02 * k_), wr + V3(span * 0.25 * s, -0.08 * k_, -0.12 * k_), wr + V3(span * 0.12 * s, -0.1 * k_, -0.25 * k_)]
            for tp in tips: S.cap(wr, tp, 0.008 * k_, 0.003 * k_, k=0.005, tag="B")
            poly = [sh, el, wr] + tips + [c + V3(0.05 * s, -0.02, -0.17) * k_]
            P3 = np.array(poly); n_ = V3(0, 1, 0)
            def memb(P, P3=P3, s=s):     # thin membrane: inside the polygon in x/z, near its height plane
                x, z = P[..., 0] * s, P[..., 2]; px, pz = P3[:, 0] * s, P3[:, 2]
                inside = np.zeros(P.shape[:-1], bool); j = len(px) - 1
                for i in range(len(px)):
                    cond = ((pz[i] > z) != (pz[j] > z)) & (x < (px[j] - px[i]) * (z - pz[i]) / (pz[j] - pz[i] + 1e-9) + px[i]); inside ^= cond; j = i
                yy = np.interp(x, np.sort(px), P3[np.argsort(px), 1])
                return np.where(inside, np.abs(P[..., 1] - yy) - 0.004 * k_, 0.05)
            S._push("add", memb, P3.mean(0), float(np.ptp(P3, 0).max()), 0.004, "G")
            b(f"wing_{L}_1", sh, el, "body"); b(f"wing_{L}_2", el, wr, f"wing_{L}_1"); b(f"wing_{L}_3", wr, tips[0], f"wing_{L}_2")
            hp = c + V3(0.05 * s, -0.05, -0.12) * k_; kn = hp + V3(0.03 * s, -0.12, -0.02) * k_; ft = kn + V3(0, -0.12 * k_, 0.02 * k_)
            ft[1] = max(ft[1], 0.01)
            S.cap(hp, kn, 0.018 * k_, 0.01 * k_, k=0.01, tag="B"); S.cap(kn, ft, 0.01 * k_, 0.006 * k_, k=0.005, tag="B")
            b(f"leg_{L}_1", hp, kn, "body"); b(f"leg_{L}_2", kn, ft, f"leg_{L}_1")
        box = (np.array([-span * 1.15, -0.02, -0.35 * k_]), np.array([span * 1.15, 0.65 * k_, 0.4 * k_]))
    elif sid in ("shark", "piranha"):
        T = "fish"; sh = sid == "shark"; L_ = 2.5 if sh else 0.45; y = 1.0 if sh else 0.5
        prof = [(0.0, 0.05), (0.12, 0.13), (0.3, 0.17), (0.5, 0.15), (0.7, 0.09), (0.86, 0.04), (0.95, 0.025)] if sh else [(0.0, 0.12), (0.15, 0.26), (0.35, 0.3), (0.55, 0.25), (0.75, 0.13), (0.9, 0.05)]
        pts = [V3(0, y, L_ * (0.45 - u)) for u, r in prof]
        fl = 0.75 if sh else 0.5                                                  # side-to-side flattening
        for i in range(len(prof) - 1):
            for u in np.linspace(0, 1, 4, endpoint=False):
                c = pts[i] * (1 - u) + pts[i + 1] * u; r = (prof[i][1] * (1 - u) + prof[i + 1][1] * u) * L_
                S.ell(c, V3(r * fl, r, L_ * 0.09), k=0.03 * L_, tag="R")
        if sh: S.ell(V3(0, y - 0.05 * L_, L_ * 0.25), V3(0.12, 0.06, 0.3) * L_, k=0.05 * L_, tag="G")          # pale belly
        else:  S.ell(V3(0, y - 0.12 * L_, L_ * 0.2), V3(0.1, 0.12, 0.28) * L_, k=0.05 * L_, tag="G")           # red belly
        S.ell(V3(0, y + (0.17 if sh else 0.28) * L_, L_ * (0.05 if sh else 0.0)), V3(0.012, 0.13, 0.08) * L_, k=0.03 * L_, tag="B")        # dorsal fin
        tz = L_ * (0.45 - prof[-1][0]); S.ell(V3(0, y + 0.12 * L_, tz - 0.08 * L_), V3(0.01, 0.16, 0.06) * L_, k=0.02 * L_, tag="B")       # tail fin, upper
        S.ell(V3(0, y - 0.08 * L_, tz - 0.06 * L_), V3(0.01, 0.1 if sh else 0.16, 0.05) * L_, k=0.02 * L_, tag="B")                        # tail fin, lower
        for s_ in (1, -1):
            S.ell(V3(0.14 * s_, y - 0.08, 0.1) * V3(L_, 1, L_) + V3(0, 0, 0), V3(0.12, 0.012, 0.06) * L_, k=0.02 * L_, tag="B")     # pectorals
            S.ell(V3(0.045 * s_ * L_ * (1.0 if sh else 1.2), y + 0.03 * L_, L_ * (0.4 if sh else 0.36)), V3(0.012, 0.012, 0.01) * L_ * (1 if sh else 2.2), k=0.003, tag="eye")
        mz = L_ * 0.45; S.cap(V3(-0.05 * L_, y - 0.04 * L_, mz - 0.04 * L_), V3(0.05 * L_, y - 0.04 * L_, mz - 0.04 * L_), 0.012 * L_, k=0.005, cut=True)   # mouth slit
        if not sh:
            for i in range(7): a = (i / 6 - 0.5) * 2; S.cap(V3(0.08 * L_ * np.sin(a), y - 0.03 * L_, mz - 0.05 * L_ + 0.02 * L_ * np.cos(a)), V3(0.08 * L_ * np.sin(a), y - 0.0 * L_, mz - 0.03 * L_ + 0.02 * L_ * np.cos(a)), 0.008 * L_, 0.001, k=0.002, tag="B")
        b("root", [0, 0, 0], [0, 0.2 * L_, 0])
        sp = [V3(0, y, L_ * (0.45 - u)) for u in np.linspace(0.0, 0.95, 7)]
        prev = "root"; bn = []
        for i in range(6, 0, -1): pass
        # spine from head (01) to tail (06)
        for i in range(6): nm = f"spine_{i + 1:02d}"; b(nm, sp[i + 1] if False else sp[i], sp[i + 1], prev if i == 0 else f"spine_{i:02d}"); prev = nm
        b("jaw", V3(0, y - 0.03 * L_, L_ * 0.3), V3(0, y - 0.05 * L_, L_ * 0.45), "spine_01")
        for s_, Lr in ((1, "L"), (-1, "R")): b(f"fin.{Lr}", V3(0.08 * s_ * L_, y - 0.06 * L_, 0.1 * L_), V3(0.24 * s_ * L_, y - 0.08 * L_, 0.04 * L_), "spine_02")
        box = ([-0.35 * L_, y - 0.35 * L_, -0.65 * L_], [0.35 * L_, y + 0.4 * L_, 0.68 * L_])
    elif sid in ("eel", "serpent"):
        T = "serpent"; e = sid == "eel"; n = 10; L_ = 3.5 if e else 9.0; r0 = 0.14 if e else 0.55
        pts = [V3(0.3 * L_ / 4 * np.sin(i * 0.7), r0 + 0.02, L_ * 0.4 - L_ * i / n) for i in range(n + 1)]
        pts[0] = pts[0] + V3(0, r0 * 1.5, 0)
        for i in range(n):
            r = r0 * (1.0 - 0.75 * (i / n) ** 1.5); S.cap(pts[i], pts[i + 1], r, r * 0.92, k=0.03 * L_ / 4, tag="R")
            S.cap(pts[i] + V3(0, r * 0.9, 0), pts[i + 1] + V3(0, r * 0.85, 0), r * 0.25, r * 0.2, k=0.02 * L_ / 4, tag="B" if not e else "G")   # fin ridge / spine stripe
        hd = pts[0] + V3(0, 0.0, r0 * 1.4); S.ell(hd, V3(r0 * 1.05, r0 * 0.75, r0 * 1.6), k=0.03 * L_ / 4, tag="R")
        for s_ in (1, -1):
            S.ell(hd + V3(r0 * 0.7 * s_, r0 * 0.35, r0 * 0.6), V3(r0 * 0.18, r0 * 0.18, r0 * 0.15), k=0.003, tag="eye")
            if not e:
                S.cap(hd + V3(r0 * 0.5 * s_, r0 * 0.6, -r0 * 0.2), hd + V3(r0 * 1.3 * s_, r0 * 1.6, -r0 * 1.4), r0 * 0.2, r0 * 0.03, k=0.02, tag="B")    # horns
                S.cap(hd + V3(r0 * 0.6 * s_, -r0 * 0.2, r0 * 1.3), hd + V3(r0 * 1.6 * s_, -r0 * 0.9, r0 * 0.6), r0 * 0.05, r0 * 0.015, k=0.01, tag="B")  # whiskers
        S.cap(hd + V3(-r0 * 0.8, -r0 * 0.25, r0 * 1.2), hd + V3(r0 * 0.8, -r0 * 0.25, r0 * 1.2), r0 * 0.08, k=0.01, cut=True)
        b("root", [0, 0, 0], [0, 0.3, 0]); prev = "root"
        for i in range(n): nm = f"seg_{i + 1:02d}"; b(nm, pts[n - i], pts[n - i - 1], prev); prev = nm
        b("mouth", pts[0], hd + V3(0, 0, r0 * 1.6), prev); b("jaw", hd + V3(0, -r0 * 0.3, -r0 * 0.5), hd + V3(0, -r0 * 0.4, r0 * 1.5), "mouth")
        box = ([-L_ * 0.3, -0.02, -L_ * 0.7], [L_ * 0.3, r0 * 5 + 0.1, L_ * 0.55])
    elif sid == "jelly":
        T = "floating"; y = 1.4
        S.ell(V3(0, y, 0), V3(0.45, 0.32, 0.45), k=0.03, tag="R"); S.ell(V3(0, y - 0.22, 0), V3(0.4, 0.22, 0.4), k=0.03, cut=True)   # bell
        for i in range(4): a = i * np.pi / 2; S.cap(V3(0, y + 0.1, 0), V3(0.3 * np.cos(a), y - 0.05, 0.3 * np.sin(a)), 0.03, k=0.03, tag="eye")   # glowing canals
        S.cap(V3(0, y, 0), V3(0, y - 0.45, 0), 0.08, 0.03, k=0.04, tag="G")                                                       # oral arm
        b("root", [0, 0, 0], [0, 0.2, 0]); b("core", [0, y - 0.1, 0], [0, y + 0.3, 0], "root")
        for i in range(8):
            a = i * np.pi / 4; p0 = V3(0.38 * np.cos(a), y - 0.12, 0.38 * np.sin(a))
            pp = [p0 + V3(0.05 * np.cos(a) * j, -0.35 * j, 0.05 * np.sin(a) * j) for j in range(4)]
            for j in range(3): S.cap(pp[j], pp[j + 1], 0.02 - 0.005 * j, 0.015 - 0.004 * j, k=0.01, tag="G")
            for j in range(3): b(f"stalk_{i + 1:02d}_{j + 1}", pp[j], pp[j + 1], "core" if j == 0 else f"stalk_{i + 1:02d}_{j}")
        box = ([-0.6, y - 1.25, -0.6], [0.6, y + 0.4, 0.6])
    elif sid == "crab":
        T = "insectoid"; y = 0.45
        S.ell(V3(0, y, 0), V3(0.5, 0.2, 0.38), k=0.04, tag="R"); S.ell(V3(0, y + 0.08, 0.0), V3(0.46, 0.12, 0.34), k=0.06, tag="R")
        for i in range(9): a = i * 2.1; S.ell(V3(0.35 * np.sin(a), y + 0.16, 0.25 * np.cos(a * 1.3)), V3(0.035, 0.03, 0.035), k=0.01, tag="B")   # barnacles
        for s_ in (1, -1):
            S.cap(V3(0.12 * s_, y + 0.12, 0.3), V3(0.14 * s_, y + 0.25, 0.34), 0.015, k=0.01, tag="R"); S.ell(V3(0.14 * s_, y + 0.27, 0.34), V3(0.03, 0.03, 0.03), k=0.004, tag="eye")
        b("root", [0, 0, 0], [0, 0.2, 0]); b("body", [0, y, -0.3], [0, y, 0.3], "root"); b("head", [0, y, 0.3], [0, y + 0.1, 0.45], "body")
        for s_, Lr in ((1, "L"), (-1, "R")):
            p0 = V3(0.35 * s_, y, 0.3); p1 = p0 + V3(0.25 * s_, 0.05, 0.25); p2 = p1 + V3(-0.02 * s_, 0.05, 0.3)
            S.cap(p0, p1, 0.07, 0.07, k=0.02, tag="R"); S.ell(p2, V3(0.15, 0.13, 0.24), k=0.04, tag="R")       # claw
            S.cap(p2 + V3(0.05 * s_, -0.06, 0.15), p2 + V3(0.0, -0.08, 0.35), 0.05, 0.015, k=0.01, tag="R")      # pincer
            b(f"claw.{Lr}_1", p0, p1, "body"); b(f"claw.{Lr}_2", p1, p2 + V3(0, 0, 0.2), f"claw.{Lr}_1")
            for i, z in enumerate((0.15, 0.0, -0.15, -0.28)):
                q0 = V3(0.42 * s_, y - 0.02, z); q1 = q0 + V3(0.3 * s_, 0.15, z * 0.3); q2 = q1 + V3(0.18 * s_, -0.58, z * 0.2)
                S.cap(q0, q1, 0.04, 0.03, k=0.01, tag="R"); S.cap(q1, q2, 0.03, 0.008, k=0.008, tag="R")
                b(f"leg_{Lr}{i + 1}_1", q0, q1, "body"); b(f"leg_{Lr}{i + 1}_2", q1, q2, f"leg_{Lr}{i + 1}_1")
        b.L = [[n.replace("claw.L", "claw_L").replace("claw.R", "claw_R"), h, t, p.replace("claw.L", "claw_L").replace("claw.R", "claw_R") if p else p] for n, h, t, p in b.L]
        box = ([-1.1, -0.02, -0.7], [1.1, 0.85, 1.2])
    elif sid == "kraken":
        T = "cephalopod"; k_ = 3.0; y = 2.2 * k_ / 3
        S.ell(V3(0, y + 1.6, -0.8), V3(1.3, 1.9, 1.3), k=0.2, tag="R")                                         # mantle
        S.ell(V3(0, y, 0.2), V3(1.25, 0.9, 1.2), k=0.3, tag="R")                                               # head
        for s_ in (1, -1): S.ell(V3(0.95 * s_, y + 0.25, 0.75), V3(0.28, 0.32, 0.22), k=0.05, tag="eye")
        for i in range(14): a = i * 2.3; S.ell(V3(1.2 * np.sin(a), y + 1.0 + 1.6 * ((i * 0.37) % 1), -0.8 + 1.2 * np.cos(a)), V3(0.07, 0.07, 0.07), k=0.02, tag="B")   # glow spots
        S.cap(V3(0, y - 0.65, 0.4), V3(0, y - 0.9, 0.55), 0.22, 0.05, k=0.05, tag="B")                          # beak
        b("root", [0, 0, 0], [0, 0.5, 0]); b("core", [0, y - 0.5, 0], [0, y + 0.8, 0], "root"); b("mantle", [0, y + 0.8, 0], [0, y + 3.2, -1.2], "core")
        for i in range(8):
            a = i * np.pi / 4 + np.pi / 8; d = V3(np.sin(a), 0, np.cos(a))
            pp = [V3(0, y - 0.5, 0.2) + d * 0.7] + [V3(0, y - 0.5, 0.2) + d * (0.7 + 1.5 * j) + V3(0, -(y - 0.5) * min(1, j / 1.5) + 0.2, 0) for j in range(1, 5)]
            for j in range(4): S.cap(pp[j], pp[j + 1], 0.36 - 0.08 * j, 0.3 - 0.07 * j, k=0.15, tag="G" if j else "R")
            for j in range(4): b(f"arm_{i + 1:02d}_{j + 1}", pp[j], pp[j + 1], "core" if j == 0 else f"arm_{i + 1:02d}_{j}")
        box = ([-7.2, -0.05, -7.2], [7.2, y + 3.8, 7.2])
    elif sid == "gb_hollow_matriarch":
        T = "arachnid"; k_ = 6.5
        c = V3(0, 0.42, 0.12) * k_; a = V3(0, 0.62, -0.42) * k_
        S.ell(c, V3(0.2, 0.13, 0.22) * k_, k=0.03 * k_, tag="R")
        S.ell(a, V3(0.3, 0.3, 0.4) * k_, k=0.05 * k_, tag="R")                                     # abdomen shell
        S.ell(a, V3(0.25, 0.25, 0.34) * k_, k=0.02 * k_, cut=True)                                  # hollow inside
        for i in range(7):                                                                          # windows in the shell between ribs
            ang = (i / 6 - 0.5) * 2.6; w = a + V3(0.3 * np.sin(ang), 0.05, 0.38 * np.cos(ang) * 0.0 - 0.05) * k_
            S.ell(a + V3(0.29 * np.sin(ang), 0.12 * np.cos(ang * 2), 0.1 * np.cos(ang)) * k_, V3(0.07, 0.12, 0.09) * k_, k=0.01 * k_, cut=True)
        S.ell(a, V3(0.12, 0.12, 0.14) * k_, k=0.02 * k_, tag="G")                                   # glowing brood heart inside
        S.cap(c + V3(0, 0, -0.12) * k_, a + V3(0, -0.05, 0.3) * k_, 0.07 * k_, k=0.04 * k_)
        h = c + V3(0, 0.02, 0.22) * k_; S.ell(h, V3(0.12, 0.1, 0.1) * k_, k=0.03 * k_, tag="R")
        for i in range(8): ang = (i / 7 - 0.5) * 2.4; S.cap(h + V3(0.1 * np.sin(ang), 0.08, 0.02) * k_, h + V3(0.16 * np.sin(ang), 0.3, -0.08) * k_, 0.02 * k_, 0.004 * k_, k=0.01, tag="B")  # bone crown
        for i, (ex, ey) in enumerate(((0.04, 0.05), (-0.04, 0.05), (0.075, 0.035), (-0.075, 0.035))): S.ell(h + V3(ex, ey, 0.08) * k_, V3(0.02, 0.02, 0.02) * k_, k=0.004, tag="eye")
        b("root", [0, 0, 0], [0, 0.2 * k_, 0]); b("body", c + V3(0, 0, -0.15) * k_, c + V3(0, 0, 0.15) * k_, "root"); b("head", c + V3(0, 0, 0.15) * k_, h + V3(0, 0, 0.1) * k_, "body")
        b("abdomen", a + V3(0, 0, 0.3) * k_, a + V3(0, 0, -0.35) * k_, "body")
        for s_, L in ((1, "L"), (-1, "R")):
            f0 = h + V3(0.035 * s_, -0.05, 0.06) * k_; f1 = f0 + V3(0.01 * s_, -0.12, 0.04) * k_; S.cap(f0, f1, 0.025 * k_, 0.005 * k_, k=0.008, tag="B"); b(f"fang.{L}", f0, f1, "head")
        legs_arachnid(S, b, c, 0.18 * k_, 2.2 * k_, 4, 0.032 * k_, "body", tag="R")
        sp = 1.3 * k_; box = ([-sp, -0.02, -sp], [sp, 1.3 * k_, sp])
    elif sid == "gb_riftcaller":
        T = "floating"; y = 5.0
        S.cap(V3(0, y - 3.2, 0), V3(0, y + 0.9, 0), 1.3, 0.5, k=0.3, tag="R")                        # robe, wide at the hem
        S.ell(V3(0, y - 3.4, 0), V3(1.2, 0.6, 1.2), k=0.4, cut=True)                                 # hollow underneath
        for i in range(14):                                                                          # tattered strips trailing down
            a = i * 2 * np.pi / 14; p0 = V3(1.1 * np.cos(a), y - 2.9, 1.1 * np.sin(a)); p1 = p0 + V3(0.1 * np.cos(a), -1.2 - 0.6 * ((i * 0.37) % 1), 0.1 * np.sin(a))
            S.cap(p0, p1, 0.16, 0.03, k=0.1, tag="R")
        hd = V3(0, y + 1.2, 0.25); S.ell(hd, V3(0.6, 0.65, 0.6), k=0.2, tag="R")                     # hood
        S.ell(hd + V3(0, -0.05, 0.35), V3(0.42, 0.48, 0.35), k=0.08, cut=True)                       # the void inside the hood
        S.ell(hd + V3(0, 0.0, 0.08), V3(0.3, 0.36, 0.15), k=0.05, tag="G")                            # void (glows)
        for s_ in (1, -1): S.ell(hd + V3(0.11 * s_, 0.05, 0.22), V3(0.06, 0.04, 0.04), k=0.01, tag="eye")
        b("root", [0, 0, 0], [0, 0.5, 0]); b("core", [0, y - 1.5, 0], [0, y + 1.0, 0], "root")
        for i, s_ in enumerate((1, -1)):                                                            # long arms with claws
            sh = V3(0.7 * s_, y + 0.6, 0.1); el = sh + V3(0.9 * s_, -0.9, 0.5); hn = el + V3(0.3 * s_, -1.0, 0.7)
            S.cap(sh, el, 0.28, 0.2, k=0.15, tag="R"); S.cap(el, hn, 0.2, 0.12, k=0.1, tag="R")
            for c_ in range(4): S.cap(hn, hn + V3((c_ - 1.5) * 0.12 * s_, -0.35, 0.25), 0.05, 0.01, k=0.03, tag="B")
            b(f"stalk_{i + 1:02d}_1", sh, el, "core"); b(f"stalk_{i + 1:02d}_2", el, hn, f"stalk_{i + 1:02d}_1")
        for i in range(6):                                                                           # void rift shards orbiting
            a = i * np.pi / 3; c0 = V3(2.6 * np.cos(a), y + 0.5 * np.sin(a * 2), 2.6 * np.sin(a))
            S.cap(c0 + V3(0, -0.5, 0), c0 + V3(0.08, 0.5, 0.05), 0.12, 0.0, k=0.02, tag="G")
            b(f"stalk_{i + 3:02d}_1", V3(0, y, 0), c0, "core"); b(f"stalk_{i + 3:02d}_2", c0, c0 + V3(0, 0.4, 0), f"stalk_{i + 3:02d}_1")
        b("jaw", hd, hd + V3(0, -0.3, 0.3), "core"); b("tail_1", V3(0, y - 1.5, 0), V3(0, y - 3, 0), "core"); b("tail_2", V3(0, y - 3, 0), V3(0, y - 4.2, 0), "tail_1")
        box = ([-3.2, y - 4.6, -3.2], [3.2, y + 2.0, 3.2])
    elif sid == "gb_ashen_strider":
        T = "insectoid"; H_ = 10.0
        bc = V3(0, 7.6, 0); S.ell(bc, V3(1.1, 0.9, 1.5), k=0.5, tag="R")                             # small round body high up
        for i in range(9): a = i * 0.7; S.box(bc + V3(0.6 * np.sin(a), 0.6 + 0.2 * np.cos(a * 2), 0.9 * np.cos(a)), V3(0.35, 0.18, 0.35), r=0.08, k=0.2, tag="R")   # ash-stone plates
        nk = [bc + V3(0, 0.4, 1.2), bc + V3(0, 1.0, 2.0), bc + V3(0, 0.6, 2.8), bc + V3(0, -0.4, 3.3), bc + V3(0, -1.3, 3.5)]   # long drooping neck
        for i in range(4): S.cap(nk[i], nk[i + 1], 0.42 - 0.07 * i, 0.38 - 0.07 * i, k=0.2, tag="R")
        hd = nk[-1] + V3(0, -0.3, 0.2); S.ell(hd, V3(0.32, 0.45, 0.4), k=0.15, tag="R")
        for s_ in (1, -1): S.ell(hd + V3(0.18 * s_, 0.0, 0.3), V3(0.07, 0.07, 0.05), k=0.02, tag="eye")
        for i in range(10):                                                                          # ember cracks
            a = i * 1.9; S.cap(bc + V3(1.05 * np.sin(a), 0.3 * np.cos(a), 1.2 * np.cos(a * 0.7)), bc + V3(1.0 * np.sin(a + 0.3), 0.4 * np.cos(a + 0.3), 1.3 * np.cos(a * 0.7 + 0.3)), 0.06, k=0.02, tag="G")
        b("root", [0, 0, 0], [0, 1, 0]); b("body", bc + V3(0, 0, -1), bc + V3(0, 0, 1.2), "root"); b("head", nk[2], hd + V3(0, 0, 0.4), "body")
        for s_, L in ((1, "L"), (-1, "R")):                                                          # two towering stilt legs
            p0 = bc + V3(0.7 * s_, -0.4, 0); p1 = V3(1.6 * s_, 4.6, 0.6); p2 = V3(1.3 * s_, 0.08, -0.2)
            S.cap(p0, p1, 0.4, 0.22, k=0.2, tag="R"); S.cap(p1, p2, 0.22, 0.32, k=0.1, tag="R"); S.ell(p1, V3(0.32, 0.32, 0.32), k=0.1, tag="R")
            S.ell(p2 + V3(0, 0.05, 0.15), V3(0.45, 0.15, 0.6), k=0.1, tag="B")
            b(f"leg_{L}1_1", p0, p1, "body"); b(f"leg_{L}1_2", p1, p2, f"leg_{L}1_1")
        box = ([-3.0, -0.05, -2.5], [3.0, 9.4, 4.6])
    elif sid == "boss_drowned_abbot":
        T = "floating"; y = 3.4
        S.cap(V3(0, y - 2.4, 0), V3(0, y + 0.6, 0), 1.25, 0.75, k=0.35, tag="R")                      # sodden robe, bloated
        S.ell(V3(0, y - 0.2, 0.25), V3(0.95, 0.9, 0.8), k=0.4, tag="R")                                # swollen belly
        S.ell(V3(0, y - 2.6, 0), V3(1.1, 0.5, 1.1), k=0.3, cut=True)
        for i in range(16):                                                                          # dripping hem rags
            a = i * 2 * np.pi / 16; p0 = V3(1.15 * np.cos(a), y - 2.2, 1.15 * np.sin(a)); p1 = p0 + V3(0.05 * np.cos(a), -0.8 - 0.5 * ((i * 0.41) % 1), 0.05 * np.sin(a))
            S.cap(p0, p1, 0.14, 0.04, k=0.1, tag="R")
        for i in range(40):                                                                          # barnacle clusters
            a = i * 2.39; h_ = y - 2.0 + 2.4 * ((i * 0.618) % 1); r_ = 1.2 - 0.35 * (h_ - y + 2.0) / 2.4
            S.ell(V3(r_ * np.cos(a), h_, r_ * np.sin(a)), V3(0.09, 0.07, 0.09), k=0.03, tag="B")
        hd = V3(0, y + 1.05, 0.3); S.ell(hd, V3(0.42, 0.48, 0.42), k=0.12, tag="R")                    # drowned face, swollen
        S.cap(hd + V3(0, 0.3, -0.05), hd + V3(0, 1.0, -0.15), 0.38, 0.1, k=0.08, tag="B")             # tall mitre (crusted)
        S.cap(hd + V3(-0.18, -0.2, 0.36), hd + V3(0.18, -0.2, 0.36), 0.05, k=0.02, cut=True)          # gaping mouth
        S.ell(hd + V3(0, -0.2, 0.3), V3(0.14, 0.06, 0.04), k=0.02, tag="G")                            # drowned light inside
        for s_ in (1, -1): S.ell(hd + V3(0.15 * s_, 0.06, 0.34), V3(0.06, 0.05, 0.04), k=0.01, tag="eye")
        b("root", [0, 0, 0], [0, 0.5, 0]); b("core", [0, y - 1.2, 0], [0, y + 0.8, 0], "root"); b("jaw", hd, hd + V3(0, -0.3, 0.3), "core")
        for i, s_ in enumerate((1, -1)):                                                            # long bloated arms, one with a lantern on a chain
            sh = V3(0.85 * s_, y + 0.4, 0.15); el = sh + V3(0.7 * s_, -0.8, 0.45); hn = el + V3(0.2 * s_, -0.9, 0.55)
            S.cap(sh, el, 0.3, 0.24, k=0.15, tag="R"); S.cap(el, hn, 0.24, 0.16, k=0.1, tag="R")
            for c_ in range(4): S.cap(hn, hn + V3((c_ - 1.5) * 0.1 * s_, -0.3, 0.2), 0.05, 0.015, k=0.03, tag="R")
            b(f"stalk_{i + 1:02d}_1", sh, el, "core"); b(f"stalk_{i + 1:02d}_2", el, hn, f"stalk_{i + 1:02d}_1")
            if s_ == 1:
                ln = hn + V3(0.05, -0.9, 0.1)
                for j in range(5): S.ell(hn + (ln - hn) * (j + 0.5) / 5, V3(0.05, 0.07, 0.03), k=0.005, tag="B")   # chain links
                S.cap(ln + V3(0, -0.15, 0), ln + V3(0, 0.2, 0), 0.18, 0.12, k=0.03, tag="B"); S.ell(ln, V3(0.12, 0.13, 0.12), k=0.02, tag="G")   # lantern
        for i in range(4):                                                                           # anchor chains dragging behind
            a = np.pi + (i - 1.5) * 0.4; p0 = V3(0.9 * np.sin(a), y - 1.0, 0.9 * np.cos(a)); p1 = p0 + V3(0.3 * np.sin(a), -2.0, 1.2 * np.cos(a))
            for j in range(7): S.ell(p0 + (p1 - p0) * j / 6, V3(0.07, 0.1, 0.05), k=0.01, tag="B")
            b(f"stalk_{i + 3:02d}_1", p0, (p0 + p1) / 2, "core"); b(f"stalk_{i + 3:02d}_2", (p0 + p1) / 2, p1, f"stalk_{i + 3:02d}_1")
        b("tail_1", V3(0, y - 1.2, 0), V3(0, y - 2.4, 0), "core"); b("tail_2", V3(0, y - 2.4, 0), V3(0, y - 3.2, 0), "tail_1")
        box = ([-2.6, -0.05, -2.8], [2.6, y + 2.3, 2.4])
    elif sid == "boss_slag_colossus":
        T = "insectoid"; rng = np.random.default_rng(9)
        bc = V3(0, 3.6, 0); S.ell(bc, V3(1.3, 1.1, 0.9), k=0.4, tag="R")                               # chest of fused slag and iron
        S.ell(bc + V3(0, -1.0, -0.1), V3(0.9, 0.7, 0.7), k=0.4, tag="R")                               # gut
        for i in range(22):                                                                          # iron plates riveted on
            a = rng.uniform(-1.6, 1.6); h_ = rng.uniform(-1.3, 0.8)
            S.box(bc + V3(1.05 * np.sin(a), h_, 0.75 * np.cos(a)), V3(0.3, 0.22, 0.08), r=0.03, k=0.08, tag="B")
        S.ell(bc + V3(0, 0.1, 0.75), V3(0.45, 0.5, 0.25), k=0.1, cut=True); S.ell(bc + V3(0, 0.1, 0.55), V3(0.42, 0.46, 0.25), k=0.1, tag="G")   # open furnace heart
        for i in range(12):                                                                          # molten seams
            a = i * 1.7; S.cap(bc + V3(1.2 * np.sin(a), 0.6 * np.cos(a * 1.3), 0.8 * np.cos(a)), bc + V3(1.15 * np.sin(a + 0.4), 0.6 * np.cos(a * 1.3 + 0.6), 0.85 * np.cos(a + 0.4)), 0.05, k=0.02, tag="G")
        hd = bc + V3(0, 1.35, 0.35); S.ell(hd, V3(0.45, 0.4, 0.45), k=0.15, tag="R"); S.box(hd + V3(0, 0.05, 0.3), V3(0.38, 0.1, 0.1), r=0.02, k=0.05, tag="B")   # sunken head, visor brow
        for s_ in (1, -1): S.ell(hd + V3(0.15 * s_, -0.05, 0.36), V3(0.07, 0.05, 0.04), k=0.01, tag="eye")
        for i in range(3): S.cap(bc + V3(-0.5 + 0.5 * i, 0.9, -0.6), bc + V3(-0.6 + 0.6 * i, 2.3, -0.9), 0.22, 0.18, k=0.1, tag="B")   # chimney stacks on the back
        b("root", [0, 0, 0], [0, 1, 0]); b("body", bc + V3(0, -1.2, 0), bc + V3(0, 0.9, 0), "root"); b("head", bc + V3(0, 0.9, 0), hd + V3(0, 0, 0.4), "body")
        for s_, L in ((1, "L"), (-1, "R")):
            sh = bc + V3(1.4 * s_, 0.6, 0); el = sh + V3(0.5 * s_, -1.3, 0.3); hn = el + V3(0.1 * s_, -1.2, 0.5)   # arms down to the knees, huge fists
            S.ell(sh, V3(0.6, 0.55, 0.6), k=0.15, tag="B"); S.cap(sh, el, 0.45, 0.38, k=0.15, tag="R"); S.cap(el, hn, 0.38, 0.45, k=0.12, tag="R")
            S.ell(hn + V3(0, -0.25, 0.1), V3(0.55, 0.5, 0.55), k=0.15, tag="R")
            b(f"claw_{L}_1", sh, el, "body"); b(f"claw_{L}_2", el, hn + V3(0, -0.4, 0.1), f"claw_{L}_1")
            hp = bc + V3(0.6 * s_, -1.4, 0); kn = V3(0.8 * s_, 1.2, 0.25); ft = V3(0.85 * s_, 0.1, 0.1)
            S.cap(hp, kn, 0.5, 0.42, k=0.15, tag="R"); S.cap(kn, ft, 0.42, 0.45, k=0.12, tag="R"); S.ell(ft + V3(0, 0.0, 0.2), V3(0.5, 0.25, 0.65), k=0.1, tag="B")
            b(f"leg_{L}1_1", hp, kn, "body"); b(f"leg_{L}1_2", kn, ft, f"leg_{L}1_1")
        box = ([-3.0, -0.05, -2.0], [3.0, 6.6, 2.0])
    elif sid in ("boss_rime_wyrm", "boss_rime_wyrm_coiled"):
        T = "serpent"; n = 10; L_ = 12.0; r0 = 0.75
        pts = [V3(0.9 * np.sin(i * 0.75), r0 + 0.02, L_ * 0.4 - L_ * i / n) for i in range(n + 1)]
        pts[0] = pts[0] + V3(0, r0 * 2.2, 0); pts[1] = pts[1] + V3(0, r0 * 1.0, 0)
        coil = sid.endswith("_coiled"); bpts = pts
        if coil:        # one-turn floor coil, head reared at the middle: about 6.5 m across, so it fits a 10 x 10 m room at full size
            n = 20
            def cp(u_): th = np.pi / 2 + u_ * 2 * np.pi * 1.0; rho = 1.0 + 1.7 * u_; return V3(rho * np.sin(th) - 0.3, r0 + 0.02 + r0 * 2.6 * max(0.0, 1 - u_ * 6) ** 1.5, rho * np.cos(th))
            pts = [cp(i / n) for i in range(n + 1)]; bpts = pts[::2]
        for i in range(n):
            r = r0 * (1.0 - 0.75 * (i / n) ** 1.4); S.cap(pts[i], pts[i + 1], r, r * 0.92, k=0.1, tag="R")
            for j in range(3 if not coil else 2):                                                                       # ice spikes along the spine
                q = pts[i] + (pts[i + 1] - pts[i]) * j / (2 if coil else 3); S.cap(q + V3(0, r * 0.8, 0), q + V3(0.15 * np.sin(i + j), r * (1.6 + 0.6 * ((i * 3 + j) * 0.37 % 1)), -0.2), r * 0.22, 0.01, k=0.03, tag="G")
            S.ell(pts[i] + V3(0, -r * 0.5, 0), V3(r * 0.85, r * 0.4, r * 1.0), k=0.08, tag="B")         # pale belly plates
        hd = pts[0] + V3(0, 0, r0 * 1.6); S.ell(hd, V3(r0 * 1.0, r0 * 0.7, r0 * 1.7), k=0.1, tag="R")
        for s_ in (1, -1):
            S.ell(hd + V3(r0 * 0.65 * s_, r0 * 0.3, r0 * 0.7), V3(r0 * 0.16, r0 * 0.14, r0 * 0.12), k=0.01, tag="eye")
            for j in range(3): S.cap(hd + V3(r0 * 0.5 * s_, r0 * 0.5, -r0 * 0.3 - 0.25 * j), hd + V3(r0 * (1.2 + 0.3 * j) * s_, r0 * (1.4 - 0.2 * j), -r0 * 1.6 - 0.3 * j), r0 * 0.15, 0.01, k=0.02, tag="G")   # ice crown
        S.cap(hd + V3(-r0 * 0.7, -r0 * 0.3, r0 * 1.3), hd + V3(r0 * 0.7, -r0 * 0.3, r0 * 1.3), r0 * 0.1, k=0.01, cut=True)
        for i in range(6): S.cap(hd + V3((i - 2.5) * 0.12, -r0 * 0.3, r0 * 1.35), hd + V3((i - 2.5) * 0.12, -r0 * 0.55, r0 * 1.3), 0.04, 0.005, k=0.005, tag="B")   # fangs
        b("root", [0, 0, 0], [0, 0.3, 0]); prev = "root"
        for i in range(10): nm = f"seg_{i + 1:02d}"; b(nm, bpts[10 - i], bpts[10 - i - 1], prev); prev = nm
        b("mouth", pts[0], hd + V3(0, 0, r0 * 1.7), prev); b("jaw", hd + V3(0, -r0 * 0.3, -r0 * 0.5), hd + V3(0, -r0 * 0.4, r0 * 1.6), "mouth")
        box = ([-L_ * 0.3, -0.05, -L_ * 0.7], [L_ * 0.3, r0 * 6, L_ * 0.6]) if not coil else ([-3.8, -0.05, -3.8], [3.8, r0 * 6, 3.8])
    elif sid == "boss_rootmother":
        T = "fungal_walker"
        S.cap(V3(0, 1.2, 0), V3(0, 4.2, -0.2), 0.75, 0.55, k=0.3, tag="R")                            # trunk body
        for i in range(10):                                                                          # twisted bark ropes around the trunk
            a = i * 2 * np.pi / 10; S.cap(V3(0.7 * np.cos(a), 1.2, 0.7 * np.sin(a)), V3(0.5 * np.cos(a + 1.0), 4.2, 0.5 * np.sin(a + 1.0) - 0.2), 0.14, 0.1, k=0.08, tag="R")
        S.ell(V3(0, 3.0, 0.55), V3(0.4, 0.55, 0.2), k=0.1, cut=True); S.ell(V3(0, 3.0, 0.4), V3(0.36, 0.5, 0.2), k=0.08, tag="G")   # glowing heart hollow
        hd = V3(0, 4.5, 0.1); S.ell(hd, V3(0.55, 0.6, 0.5), k=0.15, tag="R")                          # face knot
        S.cap(hd + V3(-0.2, -0.2, 0.45), hd + V3(0.2, -0.2, 0.45), 0.06, k=0.03, cut=True)
        for s_ in (1, -1): S.ell(hd + V3(0.18 * s_, 0.08, 0.42), V3(0.07, 0.06, 0.04), k=0.01, tag="eye")
        rng = np.random.default_rng(4)
        for i in range(14):                                                                          # crown of branches
            a = i * 2.39; e = rng.uniform(0.5, 1.2); p0 = hd + V3(0.3 * np.cos(a), 0.3, 0.3 * np.sin(a)); p1 = p0 + V3(1.3 * np.cos(a), 1.2 * e, 1.3 * np.sin(a))
            S.cap(p0, p1, 0.12, 0.02, k=0.05, tag="R")
            for t_ in range(3): S.cap(p0 + (p1 - p0) * (0.5 + 0.2 * t_), p0 + (p1 - p0) * (0.5 + 0.2 * t_) + V3(0.4 * np.cos(a + 1.2 * t_), 0.35, 0.4 * np.sin(a + 1.2 * t_)), 0.05, 0.01, k=0.02, tag="R")   # twigs
            S.ell(p0 + (p1 - p0) * 0.4, V3(0.16, 0.08, 0.16), k=0.06, tag="B")                        # moss clump
        for i in range(6): a = i * 1.1; S.ell(V3(0.75 * np.cos(a), 1.6 + 0.4 * i, 0.75 * np.sin(a)), V3(0.25, 0.08, 0.2), k=0.02, tag="B")   # shelf fungus
        b("root", [0, 0, 0], [0, 0.4, 0]); b("stalk_01", [0, 1.2, 0], [0, 2.8, 0], "root"); b("stalk_02", [0, 2.8, 0], [0, 4.2, -0.2], "stalk_01"); b("cap", [0, 4.2, -0.2], [0, 5.6, 0], "stalk_02")
        b("head", hd + V3(0, -0.3, 0), hd + V3(0, 0.3, 0.3), "stalk_02")
        for s_, L in ((1, "L"), (-1, "R")):
            for j, ang in enumerate((0.7, 0.0, -0.7)):                                               # six root legs
                pre = f"leg_{L}{j + 1}"; d = V3(s_ * np.cos(ang), 0, np.sin(ang))
                p0 = V3(0, 1.3, 0) + d * 0.5; p1 = p0 + d * 1.2 + V3(0, 0.3, 0); p2 = p1 + d * 0.9 + V3(0, -1.55, 0)
                S.cap(p0, p1, 0.32, 0.22, k=0.15, tag="R"); S.cap(p1, p2, 0.22, 0.05, k=0.08, tag="R")
                b(pre + "_1", p0, p1, "root"); b(pre + "_2", p1, p2, pre + "_1")
        for s_ in (1, -1):                                                                           # two grasping branch arms
            sh = V3(0.6 * s_, 3.8, 0.1); el = sh + V3(1.0 * s_, -0.4, 0.6); hn = el + V3(0.4 * s_, -0.8, 0.8)
            S.cap(sh, el, 0.22, 0.16, k=0.1, tag="R"); S.cap(el, hn, 0.16, 0.06, k=0.06, tag="R")
            for c_ in range(4): S.cap(hn, hn + V3((c_ - 1.5) * 0.15 * s_, -0.4, 0.35), 0.05, 0.01, k=0.02, tag="R")
        box = ([-3.4, -0.05, -3.4], [3.4, 7.4, 3.4])
    elif sid == "boss_ossuary_colossus":
        T = "arachnid"; k_ = 4.0
        c = V3(0, 0.55, 0.0) * k_
        rng = np.random.default_rng(13)
        S.ell(c, V3(0.42, 0.3, 0.48) * k_, k=0.05 * k_, tag="R")                                    # body: a mound of fused bones
        for i in range(36):                                                                          # skulls packed into the body
            a = rng.uniform(0, 2 * np.pi); e = rng.uniform(-0.2, 0.9); r_ = np.array([0.4 * np.cos(e) * np.sin(a), 0.28 * np.sin(e) + 0.02, 0.46 * np.cos(e) * np.cos(a)]) * k_
            sk = c + V3(*r_); n_ = r_ / np.linalg.norm(r_)
            S.ell(sk, V3(0.05, 0.055, 0.06) * k_, k=0.01 * k_, tag="B")
            S.ell(sk + V3(*(n_ * 0.045 * k_)) + V3(0.018 * k_, 0.005 * k_, 0), V3(0.014, 0.014, 0.012) * k_, k=0.002, cut=True)
            S.ell(sk + V3(*(n_ * 0.045 * k_)) + V3(-0.018 * k_, 0.005 * k_, 0), V3(0.014, 0.014, 0.012) * k_, k=0.002, cut=True)
        for i in range(10):                                                                          # rib cage arching over the back
            z = (i / 9 - 0.5) * 0.6 * k_
            for s_ in (1, -1): S.cap(c + V3(0.05 * s_, 0.2, z / k_) * k_ * 0 + c + V3(0.0, 0.18 * k_, z) - c, c + V3(0.34 * s_ * k_, 0.05 * k_, z), 0.018 * k_, 0.012 * k_, k=0.01 * k_, tag="B")
        h = c + V3(0, 0.14, 0.5) * k_; S.ell(h, V3(0.16, 0.17, 0.18) * k_, k=0.02 * k_, tag="B")      # giant skull head
        S.ell(h + V3(0, -0.1, 0.06) * k_, V3(0.1, 0.05, 0.1) * k_, k=0.02 * k_, tag="B")
        for s_ in (1, -1):
            S.ell(h + V3(0.05 * s_, 0.02, 0.12) * k_, V3(0.04, 0.035, 0.04) * k_, k=0.005 * k_, cut=True)
            S.ell(h + V3(0.05 * s_, 0.02, 0.1) * k_, V3(0.02, 0.02, 0.02) * k_, k=0.003, tag="eye")
            S.cap(h + V3(0.11 * s_, 0.08, 0) * k_, h + V3(0.3 * s_, 0.3, -0.1) * k_, 0.025 * k_, 0.004 * k_, k=0.005 * k_, tag="B")   # horns
        S.ell(c + V3(0, 0.05, 0) * k_, V3(0.12, 0.08, 0.12) * k_, k=0.02 * k_, tag="G")             # grave-light inside
        b("root", [0, 0, 0], [0, 0.2 * k_, 0]); b("body", c + V3(0, 0, -0.2) * k_, c + V3(0, 0, 0.2) * k_, "root"); b("head", c + V3(0, 0, 0.25) * k_, h + V3(0, 0, 0.12) * k_, "body")
        for s_, L in ((1, "L"), (-1, "R")):
            f0 = h + V3(0.04 * s_, -0.12, 0.08) * k_; f1 = f0 + V3(0.03 * s_, -0.15, 0.08) * k_; S.cap(f0, f1, 0.02 * k_, 0.006 * k_, k=0.005, tag="B"); b(f"fang.{L}", f0, f1, "head")
        legs_arachnid(S, b, c, 0.3 * k_, 1.7 * k_, 4, 0.06 * k_, "body", tag="B")
        sp = 1.35 * k_; box = ([-sp, -0.05, -sp], [sp, 1.3 * k_, sp])
    elif sid == "boss_breach_herald":
        T = "floating"; y = 3.8
        S.cap(V3(0, y - 1.6, 0), V3(0, y + 0.7, 0), 0.35, 0.5, k=0.2, tag="R")                       # tall thin torso of dark glass
        S.cap(V3(0, y - 1.6, 0), V3(0, y - 3.2, 0), 0.35, 0.02, k=0.15, tag="R")                     # tapering to a point, no legs
        for i in range(8): a = i * np.pi / 4; S.cap(V3(0, y - 0.9, 0) + V3(0.25 * np.cos(a), 0, 0.25 * np.sin(a)), V3(0, y - 0.2, 0) + V3(0.42 * np.cos(a), 0, 0.42 * np.sin(a)), 0.05, 0.03, k=0.04, tag="B")   # facet ridges
        S.ell(V3(0, y + 0.1, 0.32), V3(0.16, 0.22, 0.08), k=0.04, tag="G")                            # rift wound in the chest
        hd = V3(0, y + 1.05, 0.05); S.ell(hd, V3(0.26, 0.34, 0.28), k=0.06, tag="R")                   # faceless head
        S.cap(hd + V3(0, 0.0, 0.25), hd + V3(0, 0.0, 0.3), 0.08, k=0.02, tag="eye")                    # single eye slit
        for i in range(11):                                                                          # halo of shards
            a = i * 2 * np.pi / 11; c0 = hd + V3(0.75 * np.cos(a), 0.75 * np.sin(a) + 0.2, -0.35)
            S.cap(c0 - V3(0.1 * np.cos(a), 0.1 * np.sin(a), 0), c0 + V3(0.18 * np.cos(a), 0.18 * np.sin(a), 0), 0.06, 0.0, k=0.01, tag="G")
        b("root", [0, 0, 0], [0, 0.5, 0]); b("core", [0, y - 1.2, 0], [0, y + 0.8, 0], "root"); b("jaw", hd, hd + V3(0, 0.3, 0.2), "core")
        for i, s_ in enumerate((1, -1)):                                                            # blade arms
            sh = V3(0.5 * s_, y + 0.55, 0); el = sh + V3(0.6 * s_, -0.6, 0.35); hn = el + V3(0.25 * s_, -0.4, 0.5)
            S.cap(sh, el, 0.14, 0.1, k=0.06, tag="R"); S.cap(el, hn, 0.1, 0.08, k=0.05, tag="R")
            S.cap(hn, hn + V3(0.25 * s_, -0.2, 1.2), 0.1, 0.0, k=0.02, tag="G")                       # rift blade
            b(f"stalk_{i + 1:02d}_1", sh, el, "core"); b(f"stalk_{i + 1:02d}_2", el, hn, f"stalk_{i + 1:02d}_1")
        for i, s_ in enumerate((1, -1, 1, -1)):                                                      # shard wings, two pairs
            up = i < 2; base = V3(0.25 * s_, y + (0.5 if up else 0.0), -0.3)
            for j in range(5):
                tip = base + V3(s_ * (1.0 + 0.45 * j), (1.4 - 0.45 * j) * (1 if up else 0.6) - (0 if up else 0.6), -0.4 - 0.1 * j)
                S.cap(base + (tip - base) * 0.15, tip, 0.1, 0.0, k=0.02, tag="G" if j % 2 else "B")
            b(f"stalk_{i + 3:02d}_1", base, base + V3(s_ * 1.2, 0.8 if up else -0.2, -0.5), "core"); b(f"stalk_{i + 3:02d}_2", base + V3(s_ * 1.2, 0.8 if up else -0.2, -0.5), base + V3(s_ * 2.6, 0.4 if up else -0.6, -0.8), f"stalk_{i + 3:02d}_1")
        b("tail_1", V3(0, y - 1.6, 0), V3(0, y - 2.4, 0), "core"); b("tail_2", V3(0, y - 2.4, 0), V3(0, y - 3.2, 0), "tail_1")
        box = ([-3.2, 0.4, -1.6], [3.2, y + 2.4, 1.4])
    elif sid == "dummy":
        T = "prop_target"
        S.cap(V3(0, 0, 0), V3(0, 1.75, 0), 0.05, k=0.01, tag="B")                                          # post
        S.cap(V3(0, 0.85, 0), V3(0, 1.4, 0), 0.2, 0.22, k=0.06, tag="R"); S.ell(V3(0, 1.62, 0), V3(0.13, 0.15, 0.13), k=0.04, tag="R")
        S.cap(V3(-0.5, 1.32, 0), V3(0.5, 1.32, 0), 0.06, k=0.05, tag="R")                                  # arms (cross bar)
        for r, w in ((0.16, 0.018), (0.1, 0.018), (0.04, 0.03)):
            S._push("add", lambda P, r=r, w=w: np.maximum(np.abs(np.hypot(P[..., 0], P[..., 1] - 1.15) - r) - w, np.abs(P[..., 2] - 0.215) - 0.012), V3(0, 1.15, 0.2), 0.2, 0.003, "G")  # target
        S.ell(V3(0.1, 0.95, -0.17), V3(0.08, 0.08, 0.03), k=0.01, tag="G")                                # leather patch
        b("root", [0, 0, 0], [0, 0.3, 0]); b("post", [0, 0.3, 0], [0, 0.8, 0], "root"); b("body", [0, 0.8, 0], [0, 1.55, 0], "post"); b("head", [0, 1.5, 0], [0, 1.8, 0], "body")
        b("arm.L", [0.05, 1.32, 0], [0.5, 1.32, 0], "body"); b("arm.R", [-0.05, 1.32, 0], [-0.5, 1.32, 0], "body")
        box = ([-0.6, -0.02, -0.3], [0.6, 1.85, 0.3])
    else:
        raise SystemExit("unknown " + sid)
    return S, b.L, T, box

if __name__ == "__main__":
    for sid in sys.argv[1:]:
        S, bones, T, (lo, hi) = sculpt(sid); lo = np.asarray(lo, np.float32); hi = np.asarray(hi, np.float32)
        h = max(0.003, float((hi - lo).max()) / 260)
        V, F = S.mesh(lo, hi, h, block=40)
        tag, names = S.tags(V, h * 1.2)
        col = np.zeros((len(V), 3), np.float32); col[:, 0] = 1
        for nm, ch in (("R", 0), ("G", 1), ("B", 2)):
            if nm in names: m = tag == names.index(nm); col[m] = 0; col[m, ch] = 1
        eye = tag == names.index("eye") if "eye" in names else np.zeros(len(V), bool)
        np.savez(f"/home/claude/b4/{sid}_raw.npz", v=V, f=F, col=col, eye=eye)
        json.dump({"template": T, "bones": bones, "meta": {"H": float(hi[1])}}, open(f"/home/claude/b4/{sid}_joints.json", "w"), indent=1)
        print(sid, T, len(V), len(F), len(bones), "bones", flush=True)
