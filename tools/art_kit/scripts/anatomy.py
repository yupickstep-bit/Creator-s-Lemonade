"""Parametric muscle-level anatomy for the animals, written against the Sculpt API (ell / cap; tag G long hair,
B keratin, eye). bl_species.py runs these with Blender metaballs. Three bodies:
  carnivore(...)  wolf-derived: dog, fox, cat, bear, rabbit, rat
  ungulate(...)   horse-derived: cow, goat, sheep, pig, boar
  bird(...)       duck, hen, rooster, owl, raven, eagle
Joint layouts match the rigs (MountQuad for quadrupeds, bird rig for birds)."""
import numpy as np
V3 = lambda *a: np.array(a, np.float64)
Sculpt = None   # set by the caller (bl_meta.MetaSculpt)

# ------------------------------------------------------------------ carnivores
CARN = {  # H shoulder height; W width; BL body length; LS leg length; BS body depth; LT leg thickness; head (HS size, ML muzzle length, MW muzzle width)
 "dog":    dict(H=0.6, W=1.05, BL=1.0, LS=1.0, BS=1.0, LT=1.05, HS=1.3, NL=0.9, ML=0.85, MW=1.05, ears="pointed", ear=0.8, tail="plain", ruff=0.3, toes=4),
 "fox":    dict(H=0.4, W=0.85, BL=1.1, LS=0.85, BS=0.9, LT=0.85, HS=1.2, NL=0.9, ML=1.1, MW=0.8, ears="pointed", ear=1.35, tail="bushy", ruff=0.6, toes=4),
 "cat":    dict(H=0.3, W=0.9, BL=1.15, LS=0.85, BS=0.9, LT=0.9, HS=1.75, NL=0.75, ML=0.4, MW=0.9, ears="cat", ear=1.1, tail="long", ruff=0.2, toes=4, cat=True),
 "bear":   dict(H=1.15, W=1.55, BL=1.05, LS=0.85, BS=1.35, LT=1.7, HS=1.4, NL=0.6, ML=1.1, MW=0.9, ears="round", ear=0.7, tail="stub", ruff=0.8, toes=5, plant=True, hump=True),
 "rabbit": dict(H=0.3, W=1.3, BL=0.75, LS=0.6, BS=1.25, LT=1.2, HS=1.5, ML=0.35, MW=1.25, ears="long", ear=2.2, tail="puff", ruff=0.0, toes=4, plant=True, hop=True),
 "rat":    dict(H=0.22, W=1.2, BL=1.15, LS=0.55, BS=1.15, LT=1.0, HS=1.15, ML=1.6, MW=0.62, ears="round", ear=1.2, tail="naked", ruff=0.0, toes=5, plant=True),
}
def carnivore(sid, H=None):
    P = CARN[sid]; H = H or P["H"]; S = Sculpt(); J = {}; k = H / 0.85
    W, BL, LS, BS, LT = P["W"], P["BL"], P["LS"], P["BS"], P["LT"]
    yb0 = 0.5                                        # wolf: legs below 0.5, body above
    def fy(y): return y * LS if y < yb0 else yb0 * LS + (y - yb0) * BS
    def v(x, y, z): return V3(x * W, fy(y), z * BL) * k                     # body / leg points
    def r3(a, b, c): return V3(a * W * BS ** 0.3, b * BS, c * BL) * k          # body radii
    # ---- trunk
    S.ell(v(0, 0.6, 0.14), r3(0.115, 0.175, 0.24), k=0.05 * k)
    S.ell(v(0, 0.66, 0.24), r3(0.1, 0.13, 0.12), k=0.05 * k)
    S.ell(v(0, 0.47, 0.18), r3(0.075, 0.06, 0.15), k=0.06 * k)
    S.cap(v(0, 0.66, 0.05), v(0, 0.66, -0.28), 0.085 * k * BS, 0.09 * k * BS, k=0.06 * k)
    S.ell(v(0, 0.56, -0.12), r3(0.07, 0.08, 0.12) * (1.35 if P.get("hop") or sid == "rat" else 1.0), k=0.08 * k)
    S.ell(v(0, 0.65, -0.32), r3(0.09, 0.09, 0.12) * (1.25 if P.get("hop") else 1.0), k=0.06 * k)
    if P.get("hump"): S.ell(v(0, 0.76, 0.2), r3(0.09, 0.07, 0.13), k=0.06 * k, tag="G")
    for s in (1, -1):
        S.ell(v(0.075 * s, 0.66, 0.22), r3(0.03, 0.09, 0.06), k=0.04 * k)
        S.ell(v(0.09 * s, 0.56, 0.27), r3(0.05, 0.08, 0.06) * LT ** 0.5, k=0.04 * k)
        S.ell(v(0.07 * s, 0.6, -0.33), r3(0.045, 0.075, 0.08) * (1.4 if P.get("hop") else 1.0), k=0.05 * k)
        S.ell(v(0.07 * s, 0.5, -0.3), r3(0.042, 0.08, 0.08) * LT ** 0.5 * (1.5 if P.get("hop") else 1.0), k=0.05 * k)
    # ---- neck
    neck0 = v(0, 0.68, 0.33); head0 = v(0, 0.86 if not P.get("hop") else 0.8, 0.5 if not P.get("hop") else 0.42)
    if sid == "rat": head0 = v(0, 0.7, 0.5)
    head0 = neck0 + (head0 - neck0) * P.get("NL", 1.0)
    S.cap(neck0, head0, 0.085 * k * BS ** 0.7, 0.065 * k * BS ** 0.6, k=0.05 * k)
    if P["ruff"] > 0:
        S.cap(neck0 + V3(0, 0.02, -0.06) * k, head0 + V3(0, -0.01, -0.06) * k, (0.085 + 0.045 * P["ruff"]) * k * BS ** 0.7, (0.065 + 0.03 * P["ruff"]) * k * BS ** 0.6, k=0.05 * k, tag="G")
        S.ell(v(0, 0.58, 0.3), r3(0.1, 0.13, 0.1) * (0.6 + 0.4 * P["ruff"]), k=0.05 * k, tag="G")
    # ---- head (scaled around the cranium centre)
    hs = P["HS"]; hc = head0 + V3(0, 0.02, 0.03) * k * hs
    def h(x, y, z): return hc + V3(x * hs, y * hs, z * hs) * k
    def hr(a, b, c): return V3(a, b, c) * k * hs
    S.ell(hc, hr(0.06, 0.055, 0.075), k=0.02 * k * hs)
    S.ell(h(0, 0.035, 0.02), hr(0.04, 0.03, 0.06), k=0.02 * k * hs)
    for s in (1, -1):
        S.ell(h(0.052 * s, -0.012, 0.045), hr(0.022, 0.018, 0.045) * (1.3 if P.get("cat") else 1.0), k=0.015 * k * hs)
        S.ell(h(0.032 * s, 0.03, 0.065), hr(0.022, 0.012, 0.02), k=0.012 * k * hs)
        ey = 1.35 if P.get("cat") or sid in ("rabbit", "rat") else 1.0
        S.ell(h(0.03 * s * (1.25 if sid == "rabbit" else 1), 0.018, 0.075), hr(0.013, 0.012, 0.01) * ey, k=0.003 * k, tag="eye")
        S.ell(h(0.03 * s, 0.022, 0.07), hr(0.017, 0.014, 0.012) * ey, k=0.006 * k * hs, cut=True)
        e0 = h(0.035 * s, 0.05, -0.01); ea = P["ear"]
        if P["ears"] == "pointed": e1 = e0 + V3(0.018 * s, 0.075, -0.012) * k * hs * ea; S.cap(e0, e1, 0.03 * k * hs * ea ** 0.6, 0.004 * k, k=0.012 * k * hs)
        elif P["ears"] == "cat": e1 = e0 + V3(0.025 * s, 0.06, -0.005) * k * hs * ea; S.cap(e0, e1, 0.032 * k * hs * ea ** 0.6, 0.004 * k, k=0.01 * k * hs)
        elif P["ears"] == "round": e1 = e0 + V3(0.012 * s, 0.035, -0.008) * k * hs * ea; S.ell((e0 + e1) / 2, hr(0.026, 0.026, 0.01) * ea, k=0.01 * k * hs)
        elif P["ears"] == "long": e1 = e0 + V3(0.01 * s, 0.1, -0.04) * k * hs * ea; S.cap(e0, e1, 0.022 * k * hs, 0.018 * k * hs, k=0.012 * k * hs)
        if P["ears"] in ("pointed", "cat", "long"): S.cap(e0 + V3(0, 0.01, 0.012) * k * hs, e1 + V3(0, -0.01, 0.006) * k * hs, 0.021 * k * hs * ea ** 0.6 * (0.6 if P["ears"] == "long" else 1), 0.002 * k, k=0.004 * k, cut=True)
        if P["ruff"] > 0.25: S.ell(h(0.06 * s, -0.035, 0.0), hr(0.025, 0.03, 0.04), k=0.02 * k * hs, tag="G")
    ml, mw = P["ML"], P["MW"]
    m0 = h(0, -0.005, 0.08); m1 = h(0, -0.03 * ml, 0.08 + 0.12 * ml)
    S.cap(m0, m1, 0.038 * k * hs * mw, 0.022 * k * hs * mw ** 1.2, k=0.025 * k * hs)
    if P.get("cat") or sid in ("rabbit", "rat"):
        for s in (1, -1): S.ell(m1 + V3(0.012 * s, -0.004, -0.004) * k * hs, hr(0.016, 0.014, 0.014) * mw, k=0.008 * k * hs)    # whisker pads
    S.ell(m1 + V3(0, 0.006, 0.006) * k * hs, hr(0.017, 0.014, 0.013) * mw * (0.7 if sid in ("cat", "rabbit") else 1.0), k=0.006 * k * hs, tag="B")
    for s in (1, -1): S.ell(m1 + V3(0.007 * s, 0.006, 0.017) * k * hs, hr(0.004, 0.003, 0.004), k=0.002 * k, cut=True)
    j0 = h(0, -0.04, 0.05); j1 = m1 + V3(0, -0.024, -0.012) * k * hs
    S.cap(j0, j1, 0.03 * k * hs * mw ** 0.5, 0.014 * k * hs * mw ** 0.5, k=0.02 * k * hs)
    S.cap(m0 + V3(-0.034, -0.03, 0.01) * k * hs, m0 + V3(0.034, -0.03, 0.01) * k * hs, 0.004 * k * hs, k=0.006 * k * hs, cut=True)
    if sid in ("rabbit", "rat"):
        for s in (1, -1): S.cap(m1 + V3(0.004 * s, -0.012, 0.012) * k * hs, m1 + V3(0.004 * s, -0.03, 0.008) * k * hs, 0.003 * k * hs, 0.0025 * k * hs, k=0.001, tag="B")   # incisors
    # ---- legs
    plant = P.get("plant", False)
    for s, side in ((1, "l"), (-1, "r")):
        sh = v(0.085 * s, 0.6, 0.3); el = v(0.075 * s, 0.44, 0.22); wr = v(0.06 * s, 0.14 if not plant else 0.1, 0.25); ft = v(0.058 * s, 0.035, 0.27); toe = v(0.058 * s, 0.01, 0.32)
        lt = LT * k
        S.cap(sh, el, 0.052 * lt, 0.04 * lt, k=0.03 * k)
        S.cap(el, wr, 0.038 * lt, 0.022 * lt, k=0.02 * k)
        S.ell(el + V3(0, -0.07 * LS, 0.01) * k, V3(0.028, 0.06 * LS, 0.03) * lt, k=0.02 * k)
        S.ell(el + V3(0, 0.0, -0.025) * k, V3(0.02, 0.02, 0.02) * lt, k=0.015 * k)
        S.cap(wr, ft, 0.018 * lt, 0.017 * lt, k=0.01 * k)
        paw(S, ft, lt, k, P["toes"], plant)
        J[f"f{side}"] = [sh.tolist(), el.tolist(), wr.tolist(), ft.tolist(), (ft + V3(0, -0.005, 0) * k).tolist(), toe.tolist()]
        if P.get("hop"):     # rabbit: huge hind thigh, long hind foot flat on the ground
            hp = v(0.075 * s, 0.6, -0.3); st = v(0.09 * s, 0.4, -0.12); hk = v(0.085 * s, 0.08, -0.32); ft2 = v(0.08 * s, 0.03, -0.12)
            S.cap(hp, st, 0.075 * lt, 0.06 * lt, k=0.04 * k); S.cap(st, hk, 0.045 * lt, 0.022 * lt, k=0.02 * k); S.cap(hk, ft2, 0.022 * lt, 0.024 * lt, k=0.01 * k)
            S.ell(ft2 + V3(0, -0.005, 0.0) * k, V3(0.022, 0.014, 0.05) * lt, k=0.01 * k)
        else:
            hp = v(0.075 * s, 0.6, -0.34); st = v(0.08 * s, 0.4, -0.22); hk = v(0.07 * s, 0.2 if not plant else 0.09, -0.38); ft2 = v(0.065 * s, 0.035, -0.33 if not plant else -0.27)
            S.cap(hp, st, 0.05 * lt, 0.04 * lt, k=0.03 * k)
            S.cap(st, hk, 0.04 * lt, 0.019 * lt, k=0.02 * k)
            S.ell(st + V3(0, -0.05 * LS, -0.04) * k, V3(0.028, 0.06 * LS, 0.035) * lt, k=0.02 * k)
            S.cap(hk + V3(0, 0.01, -0.012) * k, hk, 0.016 * lt, k=0.01 * k)
            S.cap(hk, ft2, 0.017 * lt, 0.016 * lt, k=0.01 * k)
            paw(S, ft2, lt, k, P["toes"], plant)
        J[f"h{side}"] = [hp.tolist(), st.tolist(), hk.tolist(), ft2.tolist(), (ft2 + V3(0, -0.005, 0) * k).tolist(), (ft2 + V3(0, -0.02, 0.06) * k).tolist()]
    # ---- tail
    t0 = v(0, 0.64, -0.42)
    if P["tail"] == "bushy":
        pts = [t0 + V3(0, -0.09 * u - 0.03 * u * u, -0.075 * u + 0.012 * u * u) * k * BL for u in np.linspace(0, 2.8, 5)]
        for i, (r0, r1) in enumerate(((0.03, 0.045), (0.045, 0.058), (0.058, 0.055), (0.055, 0.018))): S.cap(pts[i], pts[i + 1], r0 * k, r1 * k, k=0.025 * k, tag="G")
    elif P["tail"] in ("long", "naked"):
        pts = [t0 + V3(0, -0.06 * u + 0.012 * u * u, -0.1 * u) * k * BL for u in np.linspace(0, 3.4 if P["tail"] == "long" else 4.2, 7)]
        for i in range(6): S.cap(pts[i], pts[i + 1], (0.02 - 0.0025 * i) * k, (0.02 - 0.0025 * (i + 1)) * k + 0.001 * k, k=0.01 * k, tag=None if P["tail"] == "long" else "B")
    elif P["tail"] == "puff": pts = [t0, t0 + V3(0, 0.01, -0.03) * k, t0 + V3(0, 0.01, -0.05) * k, t0 + V3(0, 0.0, -0.06) * k, t0 + V3(0, 0, -0.07) * k]; S.ell(t0 + V3(0, 0.02, -0.02) * k, V3(0.045, 0.045, 0.04) * k, k=0.02 * k, tag="G")
    elif P["tail"] == "stub": pts = [t0, t0 + V3(0, -0.01, -0.03) * k, t0 + V3(0, -0.02, -0.05) * k, t0 + V3(0, -0.03, -0.06) * k, t0 + V3(0, -0.04, -0.07) * k]; S.ell(t0 + V3(0, -0.01, -0.03) * k, V3(0.03, 0.035, 0.035) * k, k=0.02 * k, tag="G")
    else:
        pts = [t0 + V3(0, -0.07 * u, -0.08 * u) * k * BL for u in np.linspace(0, 2.4, 5)]
        for i in range(4): S.cap(pts[i], pts[i + 1], (0.025 - 0.004 * i) * k, (0.021 - 0.004 * i) * k, k=0.015 * k)
    J["spine"] = [v(0, 0.64, -0.33).tolist(), v(0, 0.65, -0.05).tolist(), v(0, 0.66, 0.18).tolist(), neck0.tolist()]
    J["neck"] = [neck0.tolist(), ((neck0 + head0) / 2).tolist(), head0.tolist()]
    J["head"] = [head0.tolist(), m1.tolist()]; J["jaw"] = [j0.tolist(), j1.tolist()]
    J["tail"] = [pts[0].tolist(), pts[1].tolist(), pts[-2].tolist(), pts[-1].tolist()]
    J["ears"] = [[h(0.035 * s, 0.05, -0.01).tolist(), h(0.053 * s, 0.125, -0.022).tolist()] for s in (1, -1)]
    J["meta"] = dict(H=H, L=0.62 * k * BL, g=0.12 * k)
    return S, J

def paw(S, ft, lt, k, toes, plant):
    S.ell(ft + V3(0, -0.008, 0.025 if not plant else 0.04) * k, V3(0.026, 0.017, 0.035 if not plant else 0.055) * lt, k=0.01 * k)
    cs = (-1.5, -0.5, 0.5, 1.5) if toes == 4 else (-2, -1, 0, 1, 2)
    for c in cs:
        tp = ft + V3(c * 0.011 * lt / k, -0.016, 0.05 - abs(c) * 0.006 + (0.03 if plant else 0)) * k * np.array([1, 1, 1])
        tp = ft + np.array([c * 0.011 * lt, -0.016 * k, (0.05 - abs(c) * 0.006 + (0.03 if plant else 0)) * k])
        S.ell(tp, V3(0.009, 0.01, 0.012) * lt, k=0.005 * k)
        S.cap(tp + V3(0, 0.002, 0.008) * k, tp + V3(0, -0.01, 0.018 + (0.012 if plant else 0)) * k, 0.003 * lt, 0.001 * k, k=0.001, tag="B")

# ------------------------------------------------------------------ hoofed animals
UNG = {  # H shoulder height; W body width; BL length; LS leg length; LT leg thickness; NL neck length; HL head length; head shape
 "cow":   dict(H=1.4, W=1.35, BL=1.05, LS=0.8, LT=1.35, NL=0.65, NA=0.35, HL=0.85, HW=1.1, horns="cow", tail="tuft", udder=True, dewlap=True),
 "goat":  dict(H=0.75, W=0.9, BL=0.9, LS=0.95, LT=0.85, NL=0.8, NA=0.9, HL=0.85, HW=0.85, horns="goat", tail="flag", beard=True),
 "sheep": dict(H=0.75, W=1.3, BL=0.85, LS=0.75, LT=0.8, NL=0.6, NA=0.65, HL=0.7, HW=0.95, horns=None, tail="stub", wool=True),
 "pig":   dict(H=0.7, W=1.45, BL=1.05, LS=0.36, LT=1.3, NL=0.5, NA=0.3, HL=1.05, HW=1.3, horns=None, tail="curl", snout=True, ears="flop"),
 "boar":  dict(H=0.85, W=1.25, BL=0.95, LS=0.6, LT=1.05, NL=0.3, NA=0.1, HL=0.95, HW=1.15, horns=None, tail="tuft", snout=True, tusks=True, bristle=True, ears="up"),
}
def ungulate(sid, H=None):
    P = UNG[sid]; H = H or P["H"]; S = Sculpt(); J = {}; k = H / 1.6
    W, BL, LS, LT = P["W"], P["BL"], P["LS"], P["LT"]
    yb0 = 0.95
    def fy(y): return y * LS if y < yb0 else yb0 * LS + (y - yb0)
    def v(x, y, z): return V3(x * W, fy(y), z * BL) * k
    def vb(a, b, c): return V3(a * W, b, c * BL) * k
    # trunk
    S.ell(v(0, 1.18, 0.0), vb(0.25, 0.3, 0.62), k=0.1 * k)
    S.ell(v(0, 1.33, 0.4), vb(0.14, 0.2, 0.2), k=0.1 * k)
    S.ell(v(0, 1.18, 0.56), vb(0.2, 0.25, 0.18), k=0.1 * k)
    S.ell(v(0, 1.3, -0.52), vb(0.24, 0.24, 0.26), k=0.1 * k)
    S.ell(v(0, 1.02, -0.05), vb(0.2, 0.15, 0.4) * (1.15 if sid in ("cow", "pig") else 1.0), k=0.12 * k)
    if sid == "cow": S.ell(v(0, 1.42, -0.62), vb(0.12, 0.08, 0.1), k=0.08 * k)        # hip bones (hooks and pins)
    for s in (1, -1):
        S.ell(v(0.16 * s, 1.25, 0.45), vb(0.08, 0.24, 0.14), k=0.08 * k)
        S.ell(v(0.17 * s, 1.15, -0.52), vb(0.12, 0.24, 0.22), k=0.08 * k)
        S.ell(v(0.1 * s, 0.98, 0.58), vb(0.07, 0.1, 0.07), k=0.06 * k)
    if P.get("udder"):
        S.ell(v(0, 0.85, -0.42), V3(0.12, 0.1, 0.13) * k, k=0.06 * k)
        for s in (1, -1):
            for zz in (-0.36, -0.48): S.cap(v(0.05 * s, 0.8, zz), v(0.05 * s, 0.72, zz), 0.014 * k, 0.01 * k, k=0.01 * k)
    if P.get("wool"):
        rng = np.random.default_rng(7)
        for i in range(60):
            a = rng.uniform(-0.3, np.pi + 0.3); z = rng.uniform(-0.75, 0.65)
            S.ell(v(0.27 * np.cos(a), 1.2 + 0.31 * np.sin(a), z), V3(0.12, 0.12, 0.12) * k, k=0.06 * k, tag="G")
    if P.get("bristle"):
        for i, z in enumerate(np.linspace(-0.6, 0.7, 12)): S.cap(v(0, 1.45 + 0.05 * np.sin(i), z), v(0, 1.55 + 0.04 * np.sin(i), z - 0.05), 0.04 * k, 0.012 * k, k=0.03 * k, tag="G")
    # neck
    neck0 = v(0, 1.35, 0.6); nl, na = P["NL"], P["NA"]
    head0 = neck0 + V3(0, 0.47 * na, 0.35 + 0.2 * (1 - na)) * k * nl * 1.15 + V3(0, 0, 0.05 * k)
    S.cap(neck0, head0, 0.2 * k * W ** 0.7, 0.1 * k * P["HW"], k=0.08 * k)
    if P.get("dewlap"): S.ell((neck0 + head0) / 2 + V3(0, -0.12, 0.0) * k, V3(0.05, 0.14, 0.12) * k, k=0.06 * k)
    if P.get("beard") is None and sid in ("goat",): pass
    # head
    hl, hw = P["HL"], P["HW"]; hc = head0 + V3(0, 0.0, 0.05) * k
    def h(x, y, z): return hc + V3(x * hw, y * hl, z * hl) * k
    S.ell(hc, V3(0.1 * hw, 0.09, 0.12 * hl) * k, k=0.04 * k)
    for s in (1, -1):
        S.ell(h(0.07 * s, -0.08, -0.02), V3(0.035 * hw, 0.09 * hl, 0.09 * hl) * k, k=0.04 * k)
        S.ell(h(0.085 * s, 0.005, 0.07), V3(0.022, 0.025, 0.025) * k * (1.1 if sid in ("goat", "sheep") else 1.0), k=0.006 * k, tag="eye")
        S.ell(h(0.08 * s, 0.03, 0.07), V3(0.03, 0.012, 0.03) * k, k=0.012 * k)
        e0 = h(0.05 * s, 0.08, -0.04)
        if P.get("ears") == "flop": S.ell(e0 + V3(0.04 * s, 0.0, 0.08) * k, V3(0.05, 0.015, 0.08) * k, k=0.012 * k)
        elif sid in ("cow", "goat", "sheep"): e1 = e0 + V3(0.13 * s, 0.0, -0.03) * k; S.cap(e0, e1, 0.032 * k, 0.012 * k, k=0.012 * k)
        else: S.cap(e0, e0 + V3(0.02 * s, 0.12, -0.01) * k, 0.035 * k, 0.006 * k, k=0.012 * k)
    mz = h(0, -0.17, 0.32)
    S.cap(hc + V3(0, -0.02, 0.06) * k, mz, 0.085 * k * hw, 0.065 * k * hw, k=0.05 * k)
    if P.get("snout"):
        S.cap(mz, mz + V3(0, -0.01, 0.08) * k, 0.07 * k * hw, 0.068 * k * hw, k=0.02 * k)
        disc = mz + V3(0, -0.01, 0.09) * k; S.ell(disc, V3(0.07, 0.06, 0.02) * k * hw, k=0.01 * k, tag="B")
        for s in (1, -1): S.ell(disc + V3(0.025 * s, 0, 0.012) * k, V3(0.012, 0.016, 0.01) * k, k=0.003 * k, cut=True)
    else:
        S.ell(mz + V3(0, -0.01, 0.01) * k, V3(0.075, 0.065, 0.07) * k * hw, k=0.03 * k)
        S.ell(mz + V3(0, 0.005, 0.06) * k, V3(0.06, 0.04, 0.02) * k * hw, k=0.01 * k, tag="B" if sid == "cow" else None)
        for s in (1, -1): S.ell(mz + V3(0.04 * s, 0.01, 0.055) * k, V3(0.015, 0.025, 0.012) * k, k=0.006 * k, cut=True)
    S.cap(mz + V3(-0.05, -0.045, 0.04) * k, mz + V3(0.05, -0.045, 0.04) * k, 0.006 * k, k=0.006 * k, cut=True)
    if P.get("tusks"):
        for s in (1, -1): S.cap(mz + V3(0.05 * s, -0.03, 0.02) * k, mz + V3(0.09 * s, 0.04, 0.0) * k, 0.012 * k, 0.003 * k, k=0.003 * k, tag="B")
    if P.get("horns") == "cow":
        for s in (1, -1):
            b0 = h(0.07 * s, 0.09, -0.06); pts = [b0 + V3(0.12 * s * u, 0.05 * u + 0.08 * u * u, 0.02 * u) * k for u in np.linspace(0, 1.4, 5)]
            for i in range(4): S.cap(pts[i], pts[i + 1], (0.03 - 0.006 * i) * k, (0.03 - 0.006 * (i + 1)) * k + 0.002 * k, k=0.01 * k, tag="B")
    if P.get("horns") == "goat":
        for s in (1, -1):
            b0 = h(0.04 * s, 0.1, -0.02); pts = [b0 + V3(0.04 * s * u, 0.16 * np.sin(u * 1.3), -0.22 * (1 - np.cos(u * 1.3))) * k for u in np.linspace(0, 1.5, 7)]
            for i in range(6): S.cap(pts[i], pts[i + 1], (0.028 - 0.004 * i) * k, (0.028 - 0.004 * (i + 1)) * k + 0.002 * k, k=0.008 * k, tag="B")
    if P.get("beard"): S.cap(mz + V3(0, -0.06, -0.02) * k, mz + V3(0, -0.2, -0.05) * k, 0.03 * k, 0.008 * k, k=0.02 * k, tag="G")
    if P.get("wool"): S.ell(hc + V3(0, 0.08, -0.04) * k, V3(0.1, 0.07, 0.09) * k, k=0.05 * k, tag="G")
    j0 = hc + V3(0, -0.12, -0.02) * k; j1 = mz + V3(0, -0.05, 0.0) * k
    # legs
    for s, side in ((1, "l"), (-1, "r")):
        lw = LT
        sh = v(0.17 * s, 1.15, 0.5); el = v(0.15 * s, 0.92, 0.42); kn = v(0.14 * s, 0.5, 0.46); fl = v(0.14 * s, 0.17, 0.47); hf = v(0.14 * s, 0.05, 0.5)
        S.cap(sh, el, 0.1 * k * lw ** 0.5, 0.08 * k * lw ** 0.5, k=0.06 * k); S.ell(el + V3(0, -0.12 * LS, 0.02) * k, V3(0.07, 0.16 * LS, 0.075) * k * lw ** 0.5, k=0.05 * k)
        S.cap(el, kn, 0.06 * k * lw ** 0.6, 0.045 * k * lw, k=0.04 * k); S.ell(kn, V3(0.045, 0.05, 0.045) * k * lw, k=0.02 * k)
        S.cap(kn, fl, 0.034 * k * lw, 0.032 * k * lw, k=0.02 * k)
        S.ell(fl, V3(0.045, 0.045, 0.05) * k * lw, k=0.02 * k); S.cap(fl, hf + V3(0, 0.02, 0) * k, 0.038 * k * lw, 0.042 * k * lw, k=0.02 * k)
        hoof(S, hf, k, lw, sid)
        J[f"f{side}"] = [sh.tolist(), el.tolist(), kn.tolist(), fl.tolist(), hf.tolist(), (hf + V3(0, -0.05, 0.05) * k).tolist()]
        zz = lambda z: -0.58 + (z + 0.58) * (0.4 + 0.6 * LS)          # less zig-zag on short legs
        hp = v(0.16 * s, 1.25, -0.58); st = v(0.16 * s, 0.85, zz(-0.42)); hk = v(0.13 * s, 0.55, zz(-0.68)); fl2 = v(0.13 * s, 0.17, zz(-0.6)); hf2 = v(0.13 * s, 0.05, zz(-0.57))
        S.cap(hp, st, 0.13 * k * W ** 0.5, 0.1 * k * lw ** 0.5, k=0.07 * k); S.cap(st, hk, 0.08 * k * lw ** 0.5, 0.045 * k * lw, k=0.05 * k)
        S.ell(st + V3(0, -0.12 * LS, -0.06) * k, V3(0.07, 0.15 * LS, 0.08) * k * lw ** 0.5, k=0.05 * k)
        S.ell(hk + V3(0, 0.02, -0.03) * k, V3(0.04, 0.05, 0.05) * k * lw, k=0.02 * k)
        S.cap(hk, fl2, 0.036 * k * lw, 0.033 * k * lw, k=0.02 * k); S.ell(fl2, V3(0.045, 0.045, 0.05) * k * lw, k=0.02 * k)
        S.cap(fl2, hf2 + V3(0, 0.02, 0) * k, 0.038 * k * lw, 0.042 * k * lw, k=0.02 * k)
        hoof(S, hf2, k, lw, sid)
        J[f"h{side}"] = [hp.tolist(), st.tolist(), hk.tolist(), fl2.tolist(), hf2.tolist(), (hf2 + V3(0, -0.05, 0.05) * k).tolist()]
    t0 = v(0, 1.38, -0.75)
    if P["tail"] == "curl":
        a = np.linspace(0, 3 * np.pi, 10); pts = [t0 + V3(0.04 * np.sin(x), 0.04 * np.cos(x) - 0.04, -0.01 * x) * k for x in a]
        for i in range(9): S.cap(pts[i], pts[i + 1], 0.014 * k, 0.012 * k, k=0.005 * k)
    elif P["tail"] == "stub": pts = [t0 + V3(0, -0.06 * u, -0.05 * u) * k for u in np.linspace(0, 1.5, 6)]; S.ell(pts[2], V3(0.06, 0.1, 0.06) * k, k=0.04 * k, tag="G")
    elif P["tail"] == "flag": pts = [t0 + V3(0, 0.05 * u, -0.06 * u) * k for u in np.linspace(0, 1.5, 6)]; S.cap(pts[0], pts[-1], 0.04 * k, 0.02 * k, k=0.03 * k, tag="G")
    else:
        pts = [t0 + V3(0, -0.25 * u - 0.05 * u * u, -0.08 * u) * k * LS for u in np.linspace(0, 2.6, 6)]
        for i in range(5): S.cap(pts[i], pts[i + 1], 0.025 * k, 0.02 * k, k=0.015 * k)
        S.ell(pts[-1], V3(0.04, 0.09, 0.04) * k, k=0.03 * k, tag="G")
    J["spine"] = [v(0, 1.25, -0.5).tolist(), v(0, 1.26, -0.1).tolist(), v(0, 1.28, 0.3).tolist(), neck0.tolist()]
    J["neck"] = [neck0.tolist(), ((neck0 + head0) / 2).tolist(), head0.tolist()]
    J["head"] = [head0.tolist(), mz.tolist()]; J["jaw"] = [j0.tolist(), j1.tolist()]
    J["tail"] = [pts[0].tolist(), pts[2].tolist(), pts[-2].tolist(), pts[-1].tolist()]
    J["ears"] = [[h(0.05 * s, 0.08, -0.04).tolist(), h(0.07 * s, 0.2, -0.05).tolist()] for s in (1, -1)]
    J["meta"] = dict(H=H, L=1.1 * k * BL, g=0.25 * k)
    return S, J

def hoof(S, hf, k, lw, sid):
    if sid in ("cow", "goat", "sheep", "pig", "boar"):      # cloven: two toes
        for s in (1, -1): S.cap(hf + V3(0.02 * s, 0.02, 0) * k, hf + V3(0.024 * s, -0.05, 0.03) * k, 0.03 * k * lw, 0.036 * k * lw, k=0.006 * k, tag="B")
        S.cap(hf + V3(0, 0.0, -0.045) * k, hf + V3(0, -0.02, -0.05) * k, 0.012 * k, k=0.004 * k, tag="B")     # dew claw
    else: S.cap(hf + V3(0, 0.02, 0) * k, hf + V3(0, -0.05, 0.02) * k, 0.055 * k, 0.065 * k, k=0.01 * k, tag="B")

# ------------------------------------------------------------------ birds
BRD = {
 "duck":    dict(H=0.34, BW=1.0, BH=0.85, BLn=1.15, NL=0.9, HS=1.0, beak="duck", legs=0.55, tail=0.6, crest=None),
 "hen":     dict(H=0.4, BW=1.0, BH=1.05, BLn=1.0, NL=0.8, HS=0.9, beak="short", legs=0.9, tail=1.0, crest="comb"),
 "rooster": dict(H=0.5, BW=0.95, BH=1.05, BLn=1.0, NL=1.05, HS=0.9, beak="short", legs=1.1, tail=2.0, crest="bigcomb"),
 "owl":     dict(H=0.45, BW=1.1, BH=1.35, BLn=0.85, NL=0.3, HS=1.55, beak="hook", legs=0.6, tail=0.7, crest="tufts", disc=True),
 "raven":   dict(H=0.35, BW=0.85, BH=0.85, BLn=1.15, NL=0.7, HS=1.0, beak="crow", legs=0.9, tail=1.2, crest=None),
 "eagle":   dict(H=0.7, BW=0.95, BH=0.95, BLn=1.1, NL=0.75, HS=1.0, beak="hook", legs=0.85, tail=1.2, crest=None, trousers=True),
}
def bird(sid, H=None):
    P = BRD[sid]; H = H or P["H"]; S = Sculpt(); J = {}; k = H / 0.34
    bw, bh, bl_ = P["BW"], P["BH"], P["BLn"]
    yb = 0.06 + 0.08 * P["legs"]
    c = V3(0, yb + 0.075 * bh, 0.0) * k
    S.ell(c, V3(0.075 * bw, 0.07 * bh, 0.12 * bl_) * k, k=0.03 * k)                                     # body
    S.ell(c + V3(0, -0.015, 0.06) * k, V3(0.065 * bw, 0.06 * bh, 0.07) * k, k=0.03 * k)                  # breast
    S.ell(c + V3(0, 0.01, -0.1 * bl_) * k, V3(0.05 * bw, 0.04 * bh, 0.07 * bl_) * k, k=0.03 * k)        # rump
    nl = P["NL"]; n0 = c + V3(0, 0.04 * bh, 0.08 * bl_) * k; hd0 = n0 + V3(0, 0.09 * nl + 0.02, 0.03 * nl) * k
    S.cap(n0, hd0, 0.04 * k * bw, 0.03 * k * P["HS"] ** 0.5, k=0.03 * k)
    hs = P["HS"]; hc = hd0 + V3(0, 0.01, 0.01) * k * hs
    S.ell(hc, V3(0.035, 0.035, 0.04) * k * hs, k=0.015 * k)
    for s in (1, -1):
        S.ell(hc + V3(0.025 * s * (0.7 if P.get("disc") else 1), 0.008, 0.02 * (1.4 if P.get("disc") else 0.6)) * k * hs, V3(0.009, 0.009, 0.007) * k * hs * (1.6 if P.get("disc") else 1), k=0.002 * k, tag="eye")
        if P.get("disc"): S.ell(hc + V3(0.02 * s, 0.0, 0.025) * k * hs, V3(0.022, 0.026, 0.008) * k * hs, k=0.01 * k, tag="G")
        if P["crest"] == "tufts": S.cap(hc + V3(0.02 * s, 0.025, 0.0) * k * hs, hc + V3(0.03 * s, 0.05, -0.01) * k * hs, 0.008 * k * hs, 0.002 * k, k=0.005 * k, tag="G")
    tipdir = V3(0, -0.15, 1.0); tipdir = tipdir / np.linalg.norm(tipdir); b0 = hc + V3(0, 0.0, 0.032) * k * hs
    if P["beak"] == "duck": S.cap(b0, b0 + tipdir * 0.055 * k, 0.012 * k, 0.011 * k, k=0.006 * k, tag="B"); S.ell(b0 + tipdir * 0.045 * k, V3(0.016, 0.005, 0.02) * k, k=0.004 * k, tag="B")
    elif P["beak"] == "hook": S.cap(b0, b0 + tipdir * 0.025 * k * hs, 0.01 * k * hs, 0.007 * k * hs, k=0.004 * k, tag="B"); S.cap(b0 + tipdir * 0.025 * k * hs, b0 + tipdir * 0.03 * k * hs + V3(0, -0.015, 0) * k * hs, 0.007 * k * hs, 0.001 * k, k=0.002 * k, tag="B")
    elif P["beak"] == "crow": S.cap(b0, b0 + tipdir * 0.05 * k, 0.011 * k, 0.002 * k, k=0.004 * k, tag="B")
    else: S.cap(b0, b0 + tipdir * 0.022 * k, 0.009 * k, 0.002 * k, k=0.003 * k, tag="B")
    if P["crest"] in ("comb", "bigcomb"):
        sz = 1.6 if P["crest"] == "bigcomb" else 1.0
        for i in range(5): S.ell(hc + V3(0, 0.035 + 0.004 * (2 - abs(i - 2)) * sz, 0.03 - 0.014 * i) * k, V3(0.004, 0.012 * sz - 0.002 * abs(i - 2), 0.008) * k, k=0.004 * k)
        S.ell(b0 + V3(0, -0.02, -0.005) * k, V3(0.006, 0.012 * sz, 0.008) * k, k=0.004 * k)     # wattle
    # wings: folded against the body (long tapering ellipsoids of feathers)
    span = 0.13 * bl_
    for s in (1, -1):
        w0 = c + V3(0.07 * bw * s, 0.035 * bh, 0.06) * k
        S.ell(w0 + V3(0.005 * s, -0.005, -0.06) * k, V3(0.02, 0.05 * bh, 0.09 * bl_) * k, k=0.015 * k, tag="G")
        S.cap(w0 + V3(0, -0.01, -0.06) * k, w0 + V3(-0.01 * s, 0.0, -0.06 - span * 1.4) * k, 0.03 * k, 0.006 * k, k=0.012 * k, tag="G")
    J["wing_l"] = [[(c + V3(0.07 * bw, 0.035, 0.06) * k)[i] for i in range(3)]]
    for s, key in ((1, "wing_l"), (-1, "wing_r")):
        w0 = c + V3(0.07 * bw * s, 0.035 * bh, 0.06) * k
        J[key] = [w0.tolist()] + [(w0 + V3(0.004 * s * j, -0.003 * j, -(0.03 + span * 0.5) * j) * k).tolist() for j in (1, 2, 3)]   # along the folded wing
    # tail
    t0 = c + V3(0, 0.02, -0.16 * bl_) * k; tl = P["tail"]
    for i in range(5):
        a = (i - 2) * 0.12; up = 0.25 if sid == "rooster" else 0.0
        S.cap(t0, t0 + V3(np.sin(a) * 0.06, 0.02 + up * 0.15 * tl, -np.cos(a) * 0.08) * k * tl, 0.018 * k, 0.006 * k, k=0.01 * k, tag="G")
    if sid == "rooster":
        for i in range(4):
            pts = [t0 + V3(0.01 * (i - 1.5), 0.08 * np.sin(u * 2.2), -0.1 * u - 0.02 * u * u) * k for u in np.linspace(0, 1.6, 6)]
            for j in range(5): S.cap(pts[j], pts[j + 1], 0.01 * k, 0.007 * k, k=0.004 * k, tag="G")
    # legs and feet
    for s, key in ((1, "leg_l"), (-1, "leg_r")):
        hp = c + V3(0.04 * s * bw, -0.04 * bh, -0.01) * k; an = V3(0.045 * s * bw, 0.02, 0.0) * k; ft = V3(0.045 * s * bw, 0.008, 0.02) * k
        S.ell(hp, V3(0.028, 0.035, 0.03) * k * (1.3 if P.get("trousers") else 1.0), k=0.015 * k, tag="G" if P.get("trousers") else None)
        S.cap(hp + V3(0, -0.02, 0) * k, an, 0.009 * k, 0.006 * k, k=0.004 * k, tag="B")
        for a in (-0.45, 0.0, 0.45):
            S.cap(an + V3(0, -0.008, 0) * k, ft + V3(np.sin(a) * 0.035, -0.004, np.cos(a) * 0.035 - 0.02) * k, 0.004 * k, 0.003 * k, k=0.002 * k, tag="B")
        S.cap(an + V3(0, -0.008, 0) * k, an + V3(0, -0.012, -0.025) * k, 0.004 * k, 0.003 * k, k=0.002 * k, tag="B")
        if sid == "duck": S.ell(ft + V3(0, -0.004, 0.0) * k, V3(0.025, 0.003, 0.02) * k, k=0.003 * k, tag="B")
        J[key] = [hp.tolist(), an.tolist(), (ft + V3(0, 0, 0.03) * k).tolist()]
    J["spine"] = [(c + V3(0, 0, -0.1) * k).tolist(), c.tolist(), n0.tolist()]
    J["neck"] = [n0.tolist(), ((n0 + hd0) / 2).tolist(), hd0.tolist()]
    J["head"] = [hd0.tolist(), (b0 + tipdir * 0.03 * k).tolist()]
    J["tail"] = [t0.tolist(), (t0 + V3(0, 0.01, -0.12) * k * tl).tolist()]
    J["meta"] = dict(H=H, span=0.9 * H / 0.34)
    return S, J

# ------------------------------------------------------------------ dragons (bone-driven: the existing rig bones stay exactly as they are)
def dragon(sid, J, feats=(), body=1.0):
    """J: b4/<id>_joints.json with 'bones' [name, head, tail, parent]. Returns S and the wing membrane (V, F) in game coords."""
    S = Sculpt(); H = J["meta"]["H"]; u = H / 4.0
    B = {b[0]: (np.array(b[1], np.float64), np.array(b[2], np.float64)) for b in J["bones"]}
    def mid(n): return (B[n][0] + B[n][1]) / 2
    def L(n): return np.linalg.norm(B[n][1] - B[n][0])
    bw = body * 1.25
    # body: pelvis, ribcage (deep chest), belly, shoulders
    if "pelvis" in B: S.ell(mid("pelvis") + V3(0, -0.05, 0) * u, V3(0.42 * bw, 0.42, max(0.5, L("pelvis") * 0.75 / u)) * u, k=0.2 * u)
    for i, n in enumerate(("spine_01", "spine_02", "spine_03")):
        if n not in B: continue
        f = (0.48, 0.58, 0.55)[i]
        S.ell(mid(n) + V3(0, -0.12 * u * (i + 1) / 3, 0), V3(f * bw, (0.5, 0.62, 0.6)[i] * bw ** 0.7, max(0.38, L(n) * 0.85 / u)) * u, k=0.2 * u)
    if "spine_03" in B:
        for s in (1, -1): S.ell(B["spine_03"][1] + V3(0.3 * s * bw, -0.15, -0.1) * u, V3(0.2, 0.32, 0.25) * u, k=0.12 * u)       # shoulders / pectorals
    if "pelvis" in B:
        for s in (1, -1): S.ell(B["pelvis"][0] + V3(0.32 * s * bw, -0.05, 0.25) * u, V3(0.22, 0.36, 0.34) * u, k=0.12 * u)      # haunches
    # neck(s), head(s), jaw(s)
    prefixes = sorted({n.split("neck")[0] for n in B if "neck_" in n})
    nsc = 1.0 if len(prefixes) == 1 else 0.62; hsc = 1.0 if len(prefixes) == 1 else 1.25
    for p in prefixes:
        necks = sorted([n for n in B if n.startswith(p + "neck_")])
        for i, n in enumerate(necks):
            r0 = 0.3 - 0.13 * i / max(1, len(necks)); r1 = 0.3 - 0.13 * (i + 1) / max(1, len(necks))
            S.cap(B[n][0], B[n][1], r0 * u * nsc, r1 * u * nsc, k=0.08 * u)
            if "spikes" in feats or "tall_spikes" in feats:
                up = V3(0, 1, 0); hgt = 0.22 if "tall_spikes" in feats else 0.12
                S.cap(mid(n) + up * r0 * 0.8 * u, mid(n) + up * (r0 + hgt) * u + (B[n][0] - B[n][1]) * 0.25, 0.05 * u, 0.006 * u, k=0.02 * u, tag="B")
        hd = p + "head"; jw = p + "jaw"
        if hd not in B: continue
        a, b = B[hd]; d = b - a; Ld = np.linalg.norm(d); dn = d / Ld; side = np.cross(dn, V3(0, 1, 0)); side /= np.linalg.norm(side) + 1e-9; up = np.cross(side, dn)
        sk = a + d * 0.22
        u0 = u; u = u * hsc
        S.ell(sk, V3(0.19, 0.17, 0.22) * u, k=0.05 * u)                                                   # skull
        S.cap(a + d * 0.3, b - d * 0.02, 0.14 * u, 0.075 * u, k=0.06 * u)                                # snout
        S.ell(b - d * 0.1 + up * 0.02 * u, V3(0.09, 0.06, 0.08) * u, k=0.03 * u)                         # nose
        for s in (1, -1):
            sv = side * s
            S.ell(sk + sv * 0.13 * u + up * 0.09 * u + dn * 0.06 * u, V3(0.06, 0.04, 0.1) * u, k=0.03 * u)            # brow ridge
            S.ell(sk + sv * 0.14 * u + up * 0.04 * u + dn * 0.08 * u, V3(0.035, 0.03, 0.035) * u, k=0.005 * u, tag="eye")
            S.ell(sk + sv * 0.15 * u + up * 0.05 * u + dn * 0.08 * u, V3(0.045, 0.035, 0.05) * u, k=0.01 * u, cut=True)
            S.ell(b - d * 0.06 + sv * 0.05 * u + up * 0.04 * u, V3(0.02, 0.015, 0.02) * u, k=0.005 * u, cut=True)       # nostrils
            S.ell(sk + sv * 0.15 * u - up * 0.05 * u - dn * 0.02 * u, V3(0.06, 0.08, 0.1) * u, k=0.04 * u)           # cheek / jaw muscle
            if "horns_back" in feats:
                h0 = sk + sv * 0.1 * u + up * 0.12 * u - dn * 0.05 * u
                pts = [h0 + (-dn * 0.55 * t + up * (0.18 * t + 0.06 * t * t) + sv * 0.08 * t) * u for t in np.linspace(0, 1, 5)]
                for i in range(4): S.cap(pts[i], pts[i + 1], (0.06 - 0.013 * i) * u, (0.06 - 0.013 * (i + 1)) * u + 0.005 * u, k=0.02 * u, tag="B")
                S.cap(sk + sv * 0.12 * u - up * 0.04 * u - dn * 0.12 * u, sk + sv * 0.2 * u - up * 0.02 * u - dn * 0.32 * u, 0.03 * u, 0.006 * u, k=0.015 * u, tag="B")   # cheek spike
            if "horns_curl" in feats:
                h0 = sk + sv * 0.12 * u + up * 0.1 * u
                pts = [h0 + (sv * 0.25 * np.sin(t * 2.4) + up * 0.25 * (1 - np.cos(t * 2.4)) - dn * 0.25 * t) * u for t in np.linspace(0, 1, 7)]
                for i in range(6): S.cap(pts[i], pts[i + 1], (0.06 - 0.008 * i) * u, (0.06 - 0.008 * (i + 1)) * u, k=0.015 * u, tag="B")
            if "whiskers" in feats:
                pts = [b - d * 0.1 + sv * 0.07 * u + (sv * 0.4 * t - dn * 0.1 * t - up * 0.25 * t * t) * u for t in np.linspace(0, 1, 6)]
                for i in range(5): S.cap(pts[i], pts[i + 1], 0.015 * u, 0.012 * u, k=0.005 * u, tag="G")
        if "frill" in feats or "collar_frill" in feats:
            for i in range(9):
                ang = (i - 4) * 0.33; dirv = np.cos(ang) * up + np.sin(ang) * side
                S.cap(sk - dn * 0.08 * u + dirv * 0.1 * u, sk - dn * 0.15 * u + dirv * 0.45 * u, 0.04 * u, 0.008 * u, k=0.03 * u, tag="G")
        if "crystal_crest" in feats or "sun_crest" in feats or "fin_crest" in feats:
            for i in range(4): S.cap(sk + up * 0.15 * u - dn * 0.06 * i * u, sk + up * (0.38 - 0.05 * i) * u - dn * (0.1 + 0.06 * i) * u, 0.035 * u, 0.006 * u, k=0.015 * u, tag="B")
        if jw in B:
            ja, jb = B[jw]; S.cap(ja, jb, 0.1 * u, 0.05 * u, k=0.04 * u)
            S.cap(a + d * 0.35 - up * 0.08 * u, b - d * 0.05 - up * 0.07 * u, 0.012 * u, 0.01 * u, k=0.01 * u, cut=True)       # mouth line
            for i in range(7):
                t = 0.4 + 0.08 * i
                for s in (1, -1): S.cap(a + d * t + side * s * 0.06 * u - up * 0.06 * u, a + d * t + side * s * 0.06 * u - up * 0.11 * u, 0.012 * u, 0.002 * u, k=0.003 * u, tag="B")   # teeth
        u = u0
    # tail
    tails = sorted([n for n in B if n.startswith("tail_")])
    for i, n in enumerate(tails):
        r0 = 0.3 * (1 - i / len(tails)) ** 1.1 + 0.02; r1 = 0.3 * (1 - (i + 1) / len(tails)) ** 1.1 + 0.015
        S.cap(B[n][0], B[n][1], r0 * u, r1 * u, k=0.06 * u)
        if "spikes" in feats or "tall_spikes" in feats or "bone" in feats:
            S.cap(mid(n) + V3(0, r0 * 0.8, 0) * u, mid(n) + V3(0, r0 + 0.12, 0) * u + (B[n][0] - B[n][1]) * 0.3, 0.05 * u * (1 - i / len(tails)) + 0.01 * u, 0.004 * u, k=0.015 * u, tag="B")
    if tails and ("spikes" in feats or "tall_spikes" in feats):
        e = B[tails[-1]][1]; dd = B[tails[-1]][1] - B[tails[-1]][0]; dd /= np.linalg.norm(dd)
        for s in (1, -1): S.cap(e - dd * 0.1 * u, e + dd * 0.25 * u + V3(0.12 * s, 0.05, 0) * u, 0.05 * u, 0.005 * u, k=0.02 * u, tag="B")
    # dorsal spikes / plates along the back
    for n in ("pelvis", "spine_01", "spine_02", "spine_03"):
        if n not in B: continue
        top = mid(n) + V3(0, 0.55, 0) * u
        if "spikes" in feats or "tall_spikes" in feats: S.cap(top - V3(0, 0.1, 0) * u, top + V3(0, 0.3 if "tall_spikes" in feats else 0.18, -0.12) * u, 0.07 * u, 0.008 * u, k=0.03 * u, tag="B")
        if "armour" in feats or "rock_plates" in feats:
            for s in (1, -1): S.ell(top + V3(0.18 * s, -0.08, 0) * u, V3(0.16, 0.05, 0.2) * u, k=0.03 * u, tag="B")
        if "fin_crest" in feats or "feather_fins" in feats: S.ell(top + V3(0, 0.08, 0) * u, V3(0.03, 0.18, 0.25) * u, k=0.03 * u, tag="G")
        if "crystals" in feats:
            for s in (1, -1): S.cap(top + V3(0.12 * s, -0.05, 0) * u, top + V3(0.2 * s, 0.25, -0.05) * u, 0.05 * u, 0.004 * u, k=0.01 * u, tag="B")
    # legs
    for side in ("fl", "fr", "hl", "hr"):
        n1, n2, n3 = f"leg_{side}_1", f"leg_{side}_2", f"leg_{side}_3"
        if n1 not in B: continue
        front = side[0] == "f"
        S.cap(B[n1][0], B[n1][1], (0.2 if front else 0.26) * u, 0.13 * u, k=0.08 * u)
        S.ell(mid(n1), V3(0.17, 0.3, 0.2) * u * (1.0 if front else 1.25), k=0.08 * u)                      # upper leg muscle
        S.cap(B[n2][0], B[n2][1], 0.12 * u, 0.08 * u, k=0.05 * u)
        S.ell(B[n2][0] + (B[n2][1] - B[n2][0]) * 0.3, V3(0.1, 0.17, 0.1) * u, k=0.05 * u)
        S.cap(B[n3][0], B[n3][1], 0.08 * u, 0.06 * u, k=0.03 * u)                                          # foot
        f0 = B[n3][1]; fd = B[n3][1] - B[n3][0]; fd[1] = 0; fd /= np.linalg.norm(fd) + 1e-9
        for c in (-1, 0, 1):
            sd = np.cross(V3(0, 1, 0), fd); t0 = f0 + sd * c * 0.07 * u
            S.cap(t0 - fd * 0.05 * u, t0 + fd * 0.12 * u + V3(0, 0.0, 0), 0.04 * u, 0.03 * u, k=0.02 * u)
            S.cap(t0 + fd * 0.1 * u, t0 + fd * 0.2 * u - V3(0, 0.04, 0) * u, 0.025 * u, 0.004 * u, k=0.005 * u, tag="B")   # claw
    # wings: arm and finger bones (the membrane is a separate mesh)
    mem_V, mem_F = [], []
    for s, W_ in ((1, "L"), (-1, "R")):
        n1, n2 = f"wing_{W_}_1", f"wing_{W_}_2"
        if n1 not in B: continue
        S.cap(B[n1][0], B[n1][1], 0.13 * u, 0.08 * u, k=0.05 * u); S.ell(mid(n1), V3(0.12, 0.12, 0.1) * u, k=0.05 * u)
        S.cap(B[n2][0], B[n2][1], 0.08 * u, 0.06 * u, k=0.03 * u)
        tips = []
        for f in ("f1", "f2", "f3"):
            nf = f"wing_{W_}_{f}"
            if nf in B: S.cap(B[nf][0], B[nf][1], 0.05 * u, 0.012 * u, k=0.02 * u); tips.append(B[nf][1])
        S.cap(B[n2][1], B[n2][1] + V3(0.0, 0.12, 0.12) * u, 0.035 * u, 0.004 * u, k=0.01 * u, tag="B")          # wing thumb claw
        wrist, elbow, shoulder = B[n2][1], B[n1][1], B[n1][0]
        hip = (B["pelvis"][0] if "pelvis" in B else B["spine_01"][0]) + V3(0.3 * s, 0.25, 0) * u
        Vm, Fm = membrane(wrist, tips, hip, elbow, shoulder + V3(0, -0.05, -0.1) * u, 0.012 * u, 0.22)
        mem_F.append(Fm + sum(len(v) for v in mem_V)); mem_V.append(Vm)
    if mem_V: return S, (np.concatenate(mem_V), np.concatenate(mem_F))
    return S, None

def membrane(wrist, tips, hip, elbow, shoulder, th, sag, n=14):
    """scalloped wing membrane: fans from the wrist between finger tips, then wrist-last tip-hip-elbow and elbow-hip-shoulder"""
    tris = []
    ring = list(tips) + [hip]
    for i in range(len(ring) - 1): tris.append((wrist, ring[i], ring[i + 1], sag))
    tris.append((elbow, wrist, hip, 0.0)); tris.append((shoulder, elbow, hip, 0.08))
    V, F = [], []
    for A, Bp, Cp, sg in tris:
        base = len(V); grid = []
        for i in range(n + 1):
            a = i / n
            row = []
            for j in range(n + 1):
                b = j / n
                E = Bp + (Cp - Bp) * b
                pull = 1 - sg * np.sin(np.pi * b) * a ** 2          # trailing edge scallops toward the apex
                p = A + (E - A) * a * pull
                row.append(p)
            grid.append(row)
        G = np.array(grid)                                          # (n+1, n+1, 3)
        nrm = np.cross(Bp - A, Cp - A); nrm /= np.linalg.norm(nrm) + 1e-9
        for layer, off in ((0, th / 2), (1, -th / 2)):
            for i in range(n + 1):
                for j in range(n + 1): V.append(G[i, j] + nrm * off * (1 - 0.6 * (i / n)))
        m = (n + 1) * (n + 1)
        for i in range(n):
            for j in range(n):
                q = base + i * (n + 1) + j
                F += [[q, q + n + 1, q + 1], [q + 1, q + n + 1, q + n + 2]]                        # top
                F += [[q + m, q + 1 + m, q + n + 1 + m], [q + 1 + m, q + n + 2 + m, q + n + 1 + m]]  # bottom (flipped)
    return np.array(V, np.float32), np.array(F, np.int32)
