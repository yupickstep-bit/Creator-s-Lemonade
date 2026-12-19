"""Creatures v2: anatomical sculpts for the showcase quadrupeds (wolf, horse). Muscle groups, rib cage, shoulder
blades, hips, real heads (skull, brow, cheekbones, muzzle, nose pad, lips, jaw), proper paws or hooves.
Same joint layout as b4_quad_mesh (MountQuad rig). Writes b4/<id>_raw.npz (col R coat, G mane/long fur, B keratin; eye),
b4/<id>_joints.json and b4v2/<id>_masks.npz (regions for painting: belly, back, muzzle, socks, inner ears...)."""
import sys, json, os, numpy as np
sys.path.insert(0, "/home/claude/scripts")
from b3_sdf import Sculpt
V3 = lambda *a: np.array(a, np.float32)

def wolf(H=0.85):
    S = Sculpt(); J = {}; k = H / 0.85
    def v(*a): return V3(*a) * k
    yb = 0.8 * k                                              # withers height (back line)
    zf, zh = 0.3 * k, -0.33 * k                               # shoulder joint z, hip joint z
    # ---- trunk: rib cage (deep, narrow), waist (tuck-up), pelvis, shoulder blades
    S.ell(v(0, 0.6, 0.14), v(0.115, 0.175, 0.24), k=0.05 * k)                 # rib cage
    S.ell(v(0, 0.66, 0.24), v(0.1, 0.13, 0.12), k=0.05 * k)                   # chest front
    S.ell(v(0, 0.47, 0.18), v(0.075, 0.06, 0.15), k=0.06 * k)                 # brisket (deep keel)
    S.cap(v(0, 0.66, 0.05), v(0, 0.66, -0.28), 0.085 * k, 0.09 * k, k=0.06 * k)  # loin
    S.ell(v(0, 0.56, -0.12), v(0.07, 0.08, 0.12), k=0.08 * k)                 # tucked belly
    S.ell(v(0, 0.65, -0.32), v(0.09, 0.09, 0.12), k=0.06 * k)                # croup / pelvis
    for s in (1, -1):
        S.ell(v(0.075 * s, 0.66, 0.22), v(0.03, 0.09, 0.06), k=0.04 * k)       # shoulder blade
        S.ell(v(0.09 * s, 0.56, 0.27), v(0.05, 0.08, 0.06), k=0.04 * k)       # deltoid / triceps mass
        S.ell(v(0.07 * s, 0.6, -0.33), v(0.045, 0.075, 0.08), k=0.05 * k)       # hip / gluteal
        S.ell(v(0.07 * s, 0.5, -0.3), v(0.042, 0.08, 0.08), k=0.05 * k)      # thigh (biceps femoris, quadriceps)
    # ---- neck: thick, with a mane ruff
    neck0 = v(0, 0.68, 0.33); head0 = v(0, 0.86, 0.5)
    S.cap(neck0, head0, 0.085 * k, 0.065 * k, k=0.05 * k)
    S.cap(neck0 + v(0, 0.02, -0.06), head0 + v(0, -0.01, -0.06), 0.13 * k, 0.095 * k, k=0.05 * k, tag="G")   # ruff (long fur)
    S.ell(v(0, 0.58, 0.3), v(0.1, 0.13, 0.1), k=0.05 * k, tag="G")                                      # chest fur
    # ---- head: skull, brow, zygomatic arches, stop, tapering muzzle, nose pad, lips, lower jaw
    hc = head0 + v(0, 0.02, 0.03)
    S.ell(hc, v(0.06, 0.055, 0.075), k=0.02 * k)                               # cranium
    S.ell(hc + v(0, 0.035, 0.02), v(0.04, 0.03, 0.06), k=0.02 * k)            # sagittal crest
    for s in (1, -1):
        S.ell(hc + v(0.052 * s, -0.012, 0.045), v(0.022, 0.018, 0.045), k=0.015 * k)   # cheekbones
        S.ell(hc + v(0.032 * s, 0.03, 0.065), v(0.022, 0.012, 0.02), k=0.012 * k)      # brow ridge
        S.ell(hc + v(0.03 * s, 0.018, 0.075), v(0.013, 0.012, 0.01), k=0.003 * k, tag="eye")   # eyes (amber)
        S.ell(hc + v(0.03 * s, 0.022, 0.07), v(0.017, 0.014, 0.012), k=0.006 * k, cut=True)  # eye socket
        # ears: tall, pointed, hollow
        e0 = hc + v(0.035 * s, 0.05, -0.01); e1 = e0 + v(0.018 * s, 0.075, -0.012)
        S.cap(e0, e1, 0.03 * k, 0.004 * k, k=0.012 * k)
        S.cap(e0 + v(0, 0.01, 0.012), e1 + v(0, -0.01, 0.006), 0.021 * k, 0.002 * k, k=0.004 * k, cut=True)
        S.ell(hc + v(0.06 * s, -0.035, 0.0), v(0.025, 0.03, 0.04), k=0.02 * k, tag="G")   # cheek fur
    m0 = hc + v(0, -0.005, 0.08); m1 = hc + v(0, -0.03, 0.2)
    S.cap(m0, m1, 0.038 * k, 0.022 * k, k=0.025 * k)                           # muzzle (upper)
    S.ell(m1 + v(0, 0.006, 0.006), v(0.017, 0.014, 0.013), k=0.006 * k, tag="B")   # nose pad (keratin channel = dark)
    for s in (1, -1): S.ell(m1 + v(0.007 * s, 0.006, 0.017), v(0.004, 0.003, 0.004), k=0.002 * k, cut=True)  # nostrils
    j0 = hc + v(0, -0.04, 0.05); j1 = m1 + v(0, -0.024, -0.012)
    S.cap(j0, j1, 0.03 * k, 0.014 * k, k=0.02 * k)                              # lower jaw
    S.cap(m0 + v(-0.034, -0.03, 0.01), m0 + v(0.034, -0.03, 0.01), 0.004 * k, k=0.006 * k, cut=True)   # mouth line (back)
    for s in (1, -1):
        S.cap(m0 + v(0.03 * s, -0.026, 0.0), m1 + v(0.012 * s, -0.022, -0.02), 0.005 * k, 0.003 * k, k=0.004 * k, tag="B")   # dark lip line
        S.cap(m1 + v(0.012 * s, -0.022, -0.03), m1 + v(0.012 * s, -0.04, -0.028), 0.004 * k, 0.001 * k, k=0.002 * k, tag="eye")  # fang tip
    # ---- legs: digitigrade with real joints
    for s, side in ((1, "l"), (-1, "r")):
        x = 0.07 * s
        sh = v(0.085 * s, 0.6, 0.3); el = v(0.075 * s, 0.44, 0.22); wr = v(0.06 * s, 0.14, 0.25); ft = v(0.058 * s, 0.035, 0.27); toe = v(0.058 * s, 0.01, 0.32)
        S.cap(sh, el, 0.052 * k, 0.04 * k, k=0.03 * k)                          # upper arm
        S.cap(el, wr, 0.038 * k, 0.022 * k, k=0.02 * k)                           # forearm (tapering)
        S.ell(el + v(0, -0.07, 0.01), v(0.028, 0.06, 0.03), k=0.02 * k)          # forearm muscle
        S.ell(el + v(0, 0.0, -0.025), v(0.02, 0.02, 0.02), k=0.015 * k)          # elbow point
        S.cap(wr, ft, 0.018 * k, 0.017 * k, k=0.01 * k)                          # pastern
        S.ell(ft + v(0, -0.008, 0.025), v(0.026, 0.017, 0.035), k=0.01 * k)     # paw
        for c in (-1.5, -0.5, 0.5, 1.5):
            tp = ft + v(c * 0.011, -0.016, 0.05 - abs(c) * 0.006)
            S.ell(tp, v(0.009, 0.01, 0.012), k=0.005 * k)                         # toe
            S.cap(tp + v(0, 0.002, 0.008), tp + v(0, -0.01, 0.018), 0.003 * k, 0.001 * k, k=0.001, tag="B")   # claw
        J[f"f{side}"] = [sh.tolist(), el.tolist(), wr.tolist(), ft.tolist(), (ft + v(0, -0.005, 0)).tolist(), toe.tolist()]
        hp = v(0.075 * s, 0.6, -0.34); st = v(0.08 * s, 0.4, -0.22); hk = v(0.07 * s, 0.2, -0.38); ft2 = v(0.065 * s, 0.035, -0.33)
        S.cap(hp, st, 0.05 * k, 0.04 * k, k=0.03 * k)                           # thigh
        S.cap(st, hk, 0.04 * k, 0.019 * k, k=0.02 * k)                         # gaskin
        S.ell(st + v(0, -0.05, -0.04), v(0.028, 0.06, 0.035), k=0.02 * k)       # calf muscle
        S.cap(hk + v(0, 0.01, -0.012), hk, 0.016 * k, k=0.01 * k)               # hock point
        S.cap(hk, ft2, 0.017 * k, 0.016 * k, k=0.01 * k)                         # metatarsus
        S.ell(ft2 + v(0, -0.008, 0.025), v(0.026, 0.017, 0.035), k=0.01 * k)
        for c in (-1.5, -0.5, 0.5, 1.5):
            tp = ft2 + v(c * 0.011, -0.016, 0.05 - abs(c) * 0.006)
            S.ell(tp, v(0.009, 0.01, 0.012), k=0.005 * k); S.cap(tp + v(0, 0.002, 0.008), tp + v(0, -0.01, 0.018), 0.003 * k, 0.001 * k, k=0.001, tag="B")
        J[f"h{side}"] = [hp.tolist(), st.tolist(), hk.tolist(), ft2.tolist(), (ft2 + v(0, -0.005, 0)).tolist(), (ft2 + v(0, -0.02, 0.06)).tolist()]
    # ---- tail: bushy, hanging
    t0 = v(0, 0.64, -0.42); pts = [t0 + v(0, -0.09 * u - 0.03 * u * u, -0.075 * u + 0.012 * u * u) for u in np.linspace(0, 2.6, 5)]
    for i, (r0, r1) in enumerate(((0.028, 0.04), (0.04, 0.052), (0.052, 0.05), (0.05, 0.022))): S.cap(pts[i], pts[i + 1], r0 * k, r1 * k, k=0.025 * k, tag="G")
    J["spine"] = [[0, 0.64 * k, -0.33 * k], [0, 0.65 * k, -0.05 * k], [0, 0.66 * k, 0.18 * k], neck0.tolist()]
    J["neck"] = [neck0.tolist(), ((neck0 + head0) / 2).tolist(), head0.tolist()]
    J["head"] = [head0.tolist(), m1.tolist()]; J["jaw"] = [j0.tolist(), j1.tolist()]
    J["tail"] = [pts[0].tolist(), pts[1].tolist(), pts[3].tolist(), pts[4].tolist()]
    J["ears"] = [[(hc + v(0.035 * s, 0.05, -0.01)).tolist(), (hc + v(0.053 * s, 0.125, -0.022)).tolist()] for s in (1, -1)]
    J["meta"] = dict(H=H, L=0.62 * k, g=0.12 * k)
    box = ([-0.3 * k, -0.02, -0.95 * k], [0.3 * k, 1.05 * k, 0.75 * k])
    return S, J, box

def horse(H=1.6, kind="riding"):
    S = Sculpt(); J = {}; k = H / 1.6
    bw = {"riding": 1.0, "courser": 0.86, "warhorse": 1.18, "duskmane": 1.05}[kind]     # body width / bulk
    lw = {"riding": 1.0, "courser": 0.85, "warhorse": 1.25, "duskmane": 1.05}[kind]     # leg thickness
    def v(*a): return V3(*a) * k
    def vb(x, y, z): return V3(x * bw, y, z) * k
    # ---- trunk: barrel, withers, croup, chest, shoulders, hindquarters
    S.ell(v(0, 1.18, 0.0), vb(0.25, 0.3, 0.62), k=0.1 * k)                     # barrel
    S.ell(v(0, 1.33, 0.4), v(0.14, 0.2, 0.2), k=0.1 * k)                       # withers
    S.ell(v(0, 1.18, 0.56), vb(0.2, 0.25, 0.18), k=0.1 * k)                     # chest
    S.ell(v(0, 1.3, -0.52), vb(0.24, 0.24, 0.26), k=0.1 * k)                    # croup / hindquarters
    S.ell(v(0, 1.02, -0.05), v(0.2, 0.15, 0.4), k=0.12 * k)                    # belly
    for s in (1, -1):
        S.ell(v(0.16 * s, 1.25, 0.45), v(0.08, 0.24, 0.14), k=0.08 * k)        # shoulder
        S.ell(v(0.17 * s, 1.15, -0.52), v(0.12, 0.24, 0.22), k=0.08 * k)       # hip / gaskin mass
        S.ell(v(0.1 * s, 0.98, 0.58), v(0.07, 0.1, 0.07), k=0.06 * k)          # pectoral
    # ---- neck: arched crest, long mane
    neck0 = v(0, 1.35, 0.6); head0 = v(0, 1.82, 0.95)
    S.cap(neck0, head0, 0.2 * k, 0.1 * k, k=0.08 * k)
    S.ell(v(0, 1.62, 0.7), v(0.08, 0.17, 0.12), k=0.08 * k)                     # crest
    for i, u in enumerate(np.linspace(0, 1, 7)):
        c = neck0 * (1 - u) + head0 * u + v(0, 0.12 - 0.03 * u, -0.08 + 0.02 * u)
        ml = 1.8 if kind == "duskmane" else 1.0
        S.cap(c, c + v(0.06, -0.18 * ml, -0.03), 0.035 * k, 0.01 * k, k=0.03 * k, tag="G")    # mane locks falling to the right
    # ---- head: long skull, jaw (cheek) plate, muzzle, nostrils, ears, forelock
    hc = head0 + v(0, 0.0, 0.05)
    S.ell(hc, v(0.1, 0.09, 0.12), k=0.04 * k)                                   # poll and forehead
    for s in (1, -1):
        S.ell(hc + v(0.07 * s, -0.08, -0.02), v(0.035, 0.09, 0.09), k=0.04 * k)  # cheek (jaw) plates
        S.ell(hc + v(0.085 * s, 0.005, 0.07), v(0.022, 0.025, 0.025), k=0.006 * k, tag="eye")
        S.ell(hc + v(0.08 * s, 0.03, 0.07), v(0.03, 0.012, 0.03), k=0.012 * k)   # brow
        e0 = hc + v(0.05 * s, 0.08, -0.04); S.cap(e0, e0 + v(0.02 * s, 0.12, -0.01), 0.035 * k, 0.006 * k, k=0.012 * k)
        S.cap(e0 + v(0, 0.02, 0.012), e0 + v(0.02 * s, 0.1, 0.006), 0.022 * k, 0.003 * k, k=0.004 * k, cut=True)
    mz = hc + v(0, -0.17, 0.32)
    S.cap(hc + v(0, -0.02, 0.06), mz, 0.085 * k, 0.065 * k, k=0.05 * k)      # face to muzzle
    S.ell(mz + v(0, -0.01, 0.01), v(0.075, 0.065, 0.07), k=0.03 * k)         # muzzle
    for s in (1, -1):
        S.ell(mz + v(0.04 * s, 0.01, 0.055), v(0.015, 0.025, 0.012), k=0.006 * k, cut=True)    # nostrils
    S.cap(mz + v(-0.05, -0.045, 0.04), mz + v(0.05, -0.045, 0.04), 0.006 * k, k=0.006 * k, cut=True)   # mouth
    S.cap(hc + v(0, 0.08, 0.02), hc + v(0, 0.0, 0.14), 0.03 * k, 0.012 * k, k=0.02 * k, tag="G")    # forelock
    if kind == "duskmane":
        for s_ in (1, -1):
            pts = [hc + v(0.05 * s_, 0.1, 0.0) + v(0.06 * s_ * u, 0.22 * u, -0.2 * u - 0.12 * u * u) for u in np.linspace(0, 1.4, 7)]
            for i in range(6): S.cap(pts[i], pts[i + 1], (0.03 * (1 - i / 6) + 0.004) * k, (0.03 * (1 - (i + 1) / 6) + 0.003) * k, k=0.01 * k, tag="B")
    j0 = hc + v(0, -0.12, -0.02); j1 = mz + v(0, -0.05, 0.0)
    # ---- legs: long, with real knees, cannon bones, fetlocks, hooves, feathering at the fetlock
    for s, side in ((1, "l"), (-1, "r")):
        sh = v(0.17 * s, 1.15, 0.5); el = v(0.15 * s, 0.92, 0.42); kn = v(0.14 * s, 0.5, 0.46); fl = v(0.14 * s, 0.17, 0.47); hf = v(0.14 * s, 0.05, 0.5)
        S.cap(sh, el, 0.1 * k, 0.08 * k, k=0.06 * k); S.ell(el + v(0, -0.12, 0.02), v(0.07, 0.16, 0.075), k=0.05 * k)    # forearm muscle
        S.cap(el, kn, 0.06 * k, 0.045 * k, k=0.04 * k); S.ell(kn, v(0.045, 0.05, 0.045), k=0.02 * k)                    # knee
        S.cap(kn, fl, 0.034 * k * lw, 0.032 * k * lw, k=0.02 * k)                                                                   # cannon
        S.ell(fl, v(0.045, 0.045, 0.05), k=0.02 * k); S.cap(fl, hf + v(0, 0.02, 0), 0.038 * k, 0.042 * k, k=0.02 * k)      # fetlock, pastern
        S.cap(fl + v(0, 0.02, -0.03), hf + v(0, 0.0, -0.04), 0.04 * k * lw * (0.0 if kind == "courser" else 1.0) + 0.001, 0.05 * k * lw * (1.5 if kind == "warhorse" else 1.0), k=0.02 * k, tag="G")                     # feathering
        S.cap(hf + v(0, 0.02, 0), hf + v(0, -0.05, 0.02), 0.055 * k, 0.065 * k, k=0.01 * k, tag="B")                      # hoof
        J[f"f{side}"] = [sh.tolist(), el.tolist(), kn.tolist(), fl.tolist(), hf.tolist(), (hf + v(0, -0.05, 0.05)).tolist()]
        hp = v(0.16 * s, 1.25, -0.58); st = v(0.16 * s, 0.85, -0.42); hk = v(0.13 * s, 0.55, -0.68); fl2 = v(0.13 * s, 0.17, -0.6); hf2 = v(0.13 * s, 0.05, -0.57)
        S.cap(hp, st, 0.13 * k, 0.1 * k, k=0.07 * k); S.cap(st, hk, 0.08 * k, 0.045 * k, k=0.05 * k)                       # stifle, gaskin
        S.ell(st + v(0, -0.12, -0.06), v(0.07, 0.15, 0.08), k=0.05 * k)
        S.ell(hk + v(0, 0.02, -0.03), v(0.04, 0.05, 0.05), k=0.02 * k)                                                     # hock
        S.cap(hk, fl2, 0.036 * k * lw, 0.033 * k * lw, k=0.02 * k); S.ell(fl2, v(0.045, 0.045, 0.05), k=0.02 * k)
        S.cap(fl2, hf2 + v(0, 0.02, 0), 0.038 * k, 0.042 * k, k=0.02 * k); S.cap(fl2 + v(0, 0.02, -0.03), hf2 + v(0, 0, -0.04), 0.04 * k, 0.05 * k, k=0.02 * k, tag="G")
        S.cap(hf2 + v(0, 0.02, 0), hf2 + v(0, -0.05, 0.02), 0.055 * k, 0.065 * k, k=0.01 * k, tag="B")
        J[f"h{side}"] = [hp.tolist(), st.tolist(), hk.tolist(), fl2.tolist(), hf2.tolist(), (hf2 + v(0, -0.05, 0.05)).tolist()]
    t0 = v(0, 1.38, -0.75); pts = [t0 + v(0, -0.25 * u - 0.15 * u * u, -0.18 * u) for u in np.linspace(0, 2.2, 6)]
    S.cap(t0, pts[1], 0.06 * k, 0.05 * k, k=0.04 * k)
    for i in range(5): S.cap(pts[i], pts[i + 1], (0.05 + 0.015 * i) * k, (0.06 + 0.015 * i) * k * (0.5 if i == 4 else 1), k=0.04 * k, tag="G")
    J["spine"] = [[0, 1.25 * k, -0.5 * k], [0, 1.26 * k, -0.1 * k], [0, 1.28 * k, 0.3 * k], neck0.tolist()]
    J["neck"] = [neck0.tolist(), ((neck0 + head0) / 2).tolist(), head0.tolist()]
    J["head"] = [head0.tolist(), mz.tolist()]; J["jaw"] = [j0.tolist(), j1.tolist()]
    J["tail"] = [pts[0].tolist(), pts[2].tolist(), pts[4].tolist(), pts[5].tolist()]
    J["ears"] = [[(hc + v(0.05 * s, 0.08, -0.04)).tolist(), (hc + v(0.07 * s, 0.2, -0.05)).tolist()] for s in (1, -1)]
    J["meta"] = dict(H=H, L=1.1 * k, g=0.25 * k)
    box = ([-0.45 * k, -0.02, -1.45 * k], [0.45 * k, 2.15 * k, 1.45 * k])
    return S, J, box

if __name__ == "__main__":
    for sid in sys.argv[1:]:
        fn, H, kw = {"wolf": (wolf, 0.85, {}), "horse": (horse, 1.6, {}), "mount_horse": (horse, 1.6, {}),
                     "mount_courser": (horse, 1.62, {"kind": "courser"}), "mount_warhorse": (horse, 1.72, {"kind": "warhorse"}),
                     "mount_duskmane": (horse, 1.75, {"kind": "duskmane"}), "gb_duskmane": (horse, 6.0, {"kind": "duskmane"})}[sid]
        S, J, (lo, hi) = fn(H, **kw)
        h = min(H / 420, 0.006) if H < 2.6 else H / 420   # Great Beast sizes: coarser voxels, else millions of verts
        V, F = S.mesh(np.array(lo, np.float32), np.array(hi, np.float32), h, block=40)
        tag, names = S.tags(V, h * 1.2)
        col = np.zeros((len(V), 3), np.float32); col[:, 0] = 1
        for nm, ch in (("G", 1), ("B", 2)):
            if nm in names: m = tag == names.index(nm); col[m] = 0; col[m, ch] = 1
        eye = tag == names.index("eye") if "eye" in names else np.zeros(len(V), bool)
        os.makedirs("/home/claude/b4v2", exist_ok=True)
        np.savez(f"/home/claude/b4v2/{sid}_hi.npz", v=V, f=F, col=col, eye=eye); json.dump(J, open(f"/home/claude/b4v2/{sid}_joints.json", "w"), indent=1)
        print(sid, len(V), len(F), "h", round(h, 4), flush=True)
