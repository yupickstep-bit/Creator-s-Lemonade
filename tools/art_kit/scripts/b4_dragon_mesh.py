"""Batch 4 group 7: dragons. One builder, many breeds: great (4 legs, 2 wings), wyvern (wings are its arms), drake
(wingless crawler), hydra (3 or 5 heads), the 13 elemental dragons, the 4 dragon gods and the two dragon mounts, each
with its own proportions and features (horns, crests, frills, fins, whiskers, crystals, rock plates, spikes, bones,
gems, coins, glowing cracks). Y up, +Z forward. Writes b4/<id>_raw.npz and b4/<id>_joints.json (template "dragon").
Paint: R back scales, G belly plates and wing membranes, B horn, claw, spikes; eye flag = eyes and glowing parts."""
import sys, json, numpy as np
sys.path.insert(0, "/home/claude/scripts")
from b3_sdf import Sculpt, _ell, _cap
from b4_misc_mesh import B
V3 = lambda *a: np.array(a, np.float32)

BASE = dict(H=3.5, form="great", body=1.0, neck=1.0, tail=1.0, legs=1.0, wing=1.0, heads=1, feats=())
DR = {
 "dr_great":   dict(H=4.0, feats=("horns_back", "spikes", "belly")),
 "dragon":     dict(H=3.5, feats=("horns_back", "spikes", "belly")),
 "dr_wyvern":  dict(H=3.2, form="wyvern", body=0.85, neck=1.1, tail=1.2, feats=("horns_curl", "spikes")),
 "dr_drake":   dict(H=1.8, form="drake", body=1.3, neck=0.6, tail=0.9, legs=0.55, feats=("frill", "armour", "belly")),
 "dr_hydra":   dict(H=3.0, form="hydra", heads=3, body=1.3, neck=1.2, tail=0.8, legs=0.8, feats=("belly", "scars")),
 "dr_hydra5":  dict(H=3.4, form="hydra", heads=5, body=1.45, neck=1.25, tail=0.8, legs=0.85, feats=("belly", "scars")),
 "w_fire":     dict(feats=("horns_back", "spikes", "belly", "throat_glow")),
 "w_ice":      dict(feats=("horns_back", "crystal_crest", "belly"), wing=1.05),
 "w_storm":    dict(feats=("horns_curl", "fin_crest", "storm_stripes")),
 "w_earth":    dict(body=1.15, legs=1.1, wing=0.9, feats=("rock_plates", "horns_back", "belly")),
 "w_venom":    dict(feats=("frill", "spikes", "belly")),
 "w_shadow":   dict(neck=1.1, feats=("horns_curl", "spikes", "smoke")),
 "w_tide":     dict(feats=("fin_crest", "whiskers", "fins", "belly")),
 "w_wind":     dict(body=0.85, wing=1.25, tail=1.2, feats=("feather_fins", "horns_back")),
 "w_crystal":  dict(feats=("crystal_crest", "crystals", "belly")),
 "w_magma":    dict(body=1.1, feats=("horns_back", "rock_plates", "lava_cracks")),
 "w_bone":     dict(body=0.9, feats=("horns_back", "bone", "soul_ribs")),
 "w_sun":      dict(feats=("horns_back", "sun_crest", "belly")),
 "w_god_space":  dict(H=6.0, neck=1.15, tail=1.2, wing=1.15, feats=("crystal_crest", "frill", "stars", "belly")),
 "w_god_time":   dict(H=6.0, neck=1.3, tail=1.3, wing=1.0, feats=("whiskers", "horns_curl", "rings", "belly")),
 "w_god_wealth": dict(H=6.0, body=1.2, feats=("horns_back", "gems", "coins", "belly")),
 "w_god_ruler":  dict(H=6.0, feats=("tall_spikes", "collar_frill", "horns_back", "belly")),
 "mount_dragon": dict(H=2.8, body=0.95, feats=("horns_back", "spikes", "belly", "saddle_scars")),
 "gb_thornmaw":  dict(H=7.0, form="drake", body=1.5, neck=0.7, tail=1.0, legs=0.9, feats=("tall_spikes", "crystals", "armour", "horns_back")),
 "gb_glasswing": dict(H=6.0, form="great", body=0.8, neck=1.2, tail=1.3, wing=1.45, feats=("crystal_crest", "crystals", "horns_curl")),
 "mount_drake":  dict(H=1.6, form="drake", body=1.25, neck=0.65, tail=0.9, legs=0.6, feats=("frill", "armour", "belly", "crystal_crest")),
}

def curve(p0, p1, bend, n):
    """n+1 points from p0 to p1 bowed by 'bend' (vector added at the middle)"""
    return [p0 * (1 - u) + p1 * u + bend * (4 * u * (1 - u)) for u in np.linspace(0, 1, n + 1)]

def membrane(S, poly, th, tag="G"):
    P3 = np.array(poly, np.float32)
    def f(P, P3=P3):
        x, z = P[..., 0], P[..., 2]; px, pz = P3[:, 0], P3[:, 2]
        inside = np.zeros(P.shape[:-1], bool); j = len(px) - 1
        for i in range(len(px)):
            cond = ((pz[i] > z) != (pz[j] > z)) & (x < (px[j] - px[i]) * (z - pz[i]) / (pz[j] - pz[i] + 1e-9) + px[i]); inside ^= cond; j = i
        # height: inverse-distance blend of the polygon's corners
        d2 = (x[..., None] - px) ** 2 + (z[..., None] - pz) ** 2 + 1e-4; w = 1 / d2; yy = (w * P3[:, 1]).sum(-1) / w.sum(-1)
        return np.where(inside, np.abs(P[..., 1] - yy) - th, 1.0)
    S._push("add", f, P3.mean(0), float(np.ptp(P3, 0).max()), th, tag)

def sculpt(sid):
    p = dict(BASE); p.update(DR[sid]); H = p["H"]; F = set(p["feats"]); form = p["form"]; S = Sculpt(); b = B()
    k = H / 3.5                                                    # 1.0 = a 3.5 m (standing height) dragon
    lg = 1.05 * k * p["legs"]; rb = 0.42 * k * p["body"]; BL = 1.5 * k * p["body"]
    hy = lg + rb * 0.55
    if form == "drake": hy = lg + rb * 0.75
    hip = V3(0, hy, -BL / 2); sh = V3(0, hy + (0.35 * k if form == "wyvern" else 0.05 * k), BL / 2)
    # body
    S.cap(hip, sh, rb * 0.95, rb, k=0.15 * k, tag="R"); S.ell((hip + sh) / 2 + V3(0, -rb * 0.15, 0), V3(rb * 1.05, rb * 0.9, BL * 0.6), k=0.2 * k, tag="R")
    if "belly" in F: S.ell((hip + sh) / 2 + V3(0, -rb * 0.45, 0.05 * k), V3(rb * 0.75, rb * 0.55, BL * 0.55), k=0.08 * k, tag="G")
    b("root", [0, 0, 0], [0, 0.4 * k, 0]); b("pelvis", hip, hip + V3(0, 0, BL * 0.3), "root")
    sp = curve(hip + V3(0, 0, BL * 0.3), sh, V3(0, 0.08 * k, 0), 3)
    for i in range(3): b(f"spine_{i + 1:02d}", sp[i], sp[i + 1], "pelvis" if i == 0 else f"spine_{i:02d}")
    # necks and heads
    nh = p["heads"]; NL = 1.25 * k * p["neck"] * (0.75 if form == "drake" else 1)
    for hi in range(nh):
        spread = 0 if nh == 1 else (hi / (nh - 1) - 0.5) * (1.4 if nh == 3 else 1.9) * k
        big = 1.25 if (nh == 5 and hi == 2) else 1.0
        n0 = sh + V3(spread * 0.25, rb * 0.35, rb * 0.5); n1 = sh + V3(spread, NL * (0.35 if form == "drake" else 0.62) * big, NL * 0.85 * big)
        npts = curve(n0, n1, V3(0, NL * 0.1, -NL * 0.15), 4)
        rn = rb * (0.5 if nh == 1 else 0.4) * big
        for i in range(4): S.cap(npts[i], npts[i + 1], rn * (1 - 0.12 * i), rn * (0.88 - 0.12 * i), k=0.08 * k, tag="R")
        pre = "" if nh == 1 else f"h{hi + 1}_"
        for i in range(4): b(f"{pre}neck_{i + 1:02d}", npts[i], npts[i + 1], "spine_03" if i == 0 else f"{pre}neck_{i:02d}")
        hs = 0.36 * k * big * (0.85 if nh > 1 else 1); hd = npts[-1] + V3(0, hs * 0.2, hs * 0.5)
        S.ell(hd, V3(hs * 0.62, hs * 0.5, hs * 0.7), k=0.05 * k, tag="R")                                      # skull
        sn = hd + V3(0, -hs * 0.12, hs * 1.15); S.cap(hd + V3(0, 0, hs * 0.3), sn, hs * 0.42, hs * 0.25, k=0.05 * k, tag="R")   # snout
        jw0 = hd + V3(0, -hs * 0.3, -hs * 0.1); jw1 = sn + V3(0, -hs * 0.22, -hs * 0.08)
        S.cap(jw0, jw1, hs * 0.3, hs * 0.16, k=0.04 * k, tag="R")                                               # jaw
        for s in (1, -1):
            S.ell(hd + V3(hs * 0.42 * s, hs * 0.18, hs * 0.35), V3(hs * 0.11, hs * 0.08, hs * 0.11), k=0.01 * k, tag="eye")
            S.ell(hd + V3(hs * 0.4 * s, hs * 0.3, hs * 0.35), V3(hs * 0.16, hs * 0.07, hs * 0.2), k=0.03 * k, tag="R")   # brow ridge
            S.cap(sn + V3(hs * 0.1 * s, hs * 0.12, 0), sn + V3(hs * 0.1 * s, hs * 0.16, -hs * 0.05), hs * 0.04, k=0.01, cut=True)  # nostril
            for t_ in range(4): S.cap(sn + V3(hs * 0.16 * s, -hs * 0.2, -hs * 0.15 * t_), sn + V3(hs * 0.16 * s, -hs * 0.32, -hs * 0.15 * t_ - hs * 0.02), hs * 0.035, hs * 0.005, k=0.005, tag="B")  # teeth
            if F & {"horns_back", "horns_curl"}:
                h0 = hd + V3(hs * 0.3 * s, hs * 0.35, -hs * 0.35)
                d1 = V3(hs * 0.25 * s, hs * 0.35, -hs * 1.1); d2 = V3(hs * 0.1 * s, -hs * 0.6, -hs * 0.2) if "horns_curl" in F else V3(0, hs * 0.15, -hs * 0.2)
                pts = [h0 + d1 * u + d2 * u * u for u in np.linspace(0, 1, 7)]
                for i in range(6): S.cap(pts[i], pts[i + 1], hs * 0.13 * (1 - i / 6) + 0.006 * k, hs * 0.13 * (1 - (i + 1) / 6) + 0.004 * k, k=0.01 * k, tag="B")
            if "whiskers" in F:
                pts = curve(sn + V3(hs * 0.2 * s, 0, -hs * 0.05), sn + V3(hs * 1.6 * s, -hs * 0.6, -hs * 1.2), V3(0, -hs * 0.3, hs * 0.3), 5)
                for i in range(5): S.cap(pts[i], pts[i + 1], hs * 0.05 * (1 - i / 6), hs * 0.05 * (1 - (i + 1) / 6), k=0.004, tag="B")
            if F & {"frill", "collar_frill"}:
                for i in range(5):
                    a = np.radians(-60 + 30 * i); c = hd + V3(hs * 0.5 * s, 0, -hs * 0.5)
                    S.cap(c, c + V3(s * hs * 1.1 * np.cos(a) * (1.4 if "collar_frill" in F else 1), hs * 1.1 * np.sin(a) + hs * 0.2, -hs * 0.4), hs * 0.06, hs * 0.02, k=0.01, tag="B")
                    membrane_pts = None
        if F & {"frill", "collar_frill"}:
            for s in (1, -1):        # frill skin between the spines: a thin fan
                c = hd + V3(hs * 0.5 * s, 0, -hs * 0.5); R_ = hs * 1.1 * (1.4 if "collar_frill" in F else 1)
                S._push("add", lambda P, c=c, R_=R_, s=s: np.maximum(np.abs((P[..., 2] - c[2]) + 0.35 * (P[..., 0] - c[0]) * s * 0 + 0.0 * P[..., 1] + 0.3 * R_ * 0) - 0.012 * k,
                         np.maximum(np.hypot(P[..., 0] - c[0], P[..., 1] - c[1] - 0.2 * hs) - R_ * 0.95, -(P[..., 0] - c[0]) * s)), c, R_, 0.01, "G")
        if F & {"crystal_crest", "fin_crest", "sun_crest", "feather_fins"}:
            pts = [hd + V3(0, hs * 0.45, -hs * 0.2)] + npts[::-1]
            for i in range(len(pts) - 1):
                c = pts[i]; h_ = hs * (0.7 if i == 0 else 0.45) * (1 - i * 0.12)
                if "crystal_crest" in F or "sun_crest" in F:
                    S.cap(c + V3(0, rn * 0.6, 0), c + V3(0, rn * 0.6 + h_, -h_ * 0.4), h_ * 0.2, h_ * 0.03, k=0.01, tag="eye" if "sun_crest" in F else "B")
                else:
                    S.ell(c + V3(0, rn * 0.7 + h_ * 0.4, 0), V3(0.012 * k, h_ * 0.55, NL * 0.1), k=0.02 * k, tag="G")
        if "throat_glow" in F:
            S.ell(npts[2] + V3(0, -rn * 0.6, rn * 0.25), V3(rn * 0.45, rn * 0.3, rn * 0.7), k=0.02 * k, tag="eye")
        b(f"{pre}head", npts[-1], hd + V3(0, 0, hs * 0.6), f"{pre}neck_04"); b(f"{pre}jaw", jw0, jw1, f"{pre}head")
    # tail
    TL = 3.2 * k * p["tail"]
    tp = curve(hip + V3(0, rb * 0.15, -rb * 0.5), hip + V3(0, -hy * 0.75, -TL), V3(0, hy * 0.35, -TL * 0.05), 6)
    for i in range(6): S.cap(tp[i], tp[i + 1], rb * 0.75 * (1 - i / 6.5), rb * 0.75 * (1 - (i + 1) / 6.5) + 0.02 * k, k=0.08 * k, tag="R")
    for i in range(6): b(f"tail_{i + 1:02d}", tp[i], tp[i + 1], "pelvis" if i == 0 else f"tail_{i:02d}")
    if "fins" in F or "feather_fins" in F:
        S.ell(tp[-1] + V3(0, 0.05 * k, 0.1 * k), V3(0.4 * k, 0.015 * k, 0.35 * k), k=0.02 * k, tag="G")
    else:
        S.cap(tp[-1], tp[-1] + V3(0, 0.02 * k, -0.25 * k), 0.09 * k, 0.01, k=0.03 * k, tag="B")                # tail spade / spike
    # back spikes and plates
    spine_line = curve(sh + V3(0, rb * 0.9, 0), hip + V3(0, rb * 0.85, 0), V3(0, 0.05 * k, 0), 6) + tp[1:5]
    for i, c in enumerate(spine_line):
        up = V3(0, 1, 0)
        if F & {"spikes", "tall_spikes", "bone"}:
            hgt = (0.35 if "tall_spikes" in F else 0.2) * k * (1 - i / 14)
            S.cap(c + V3(0, -0.02 * k, 0), c + V3(0, hgt, -hgt * 0.5), 0.07 * k * (1 - i / 14), 0.008 * k, k=0.02 * k, tag="B")
        if "rock_plates" in F and i < 10:
            for s in (1, -1): S.box(c + V3(rb * 0.35 * s, 0.03 * k, 0), V3(0.18 * k, 0.07 * k, 0.16 * k) * (1 - i / 16), r=0.04 * k, k=0.04 * k, tag="B")
        if "crystals" in F and i % 2 == 0:
            for s in (1, -1): S.cap(c + V3(rb * 0.3 * s, 0, 0), c + V3(rb * 0.55 * s, 0.35 * k * (1 - i / 14), -0.05 * k), 0.07 * k, 0.01 * k, k=0.01, tag="B")
    if "armour" in F:
        for i in range(7):
            z = -BL / 2 + BL * i / 6
            for s in (1, -1, 0): S.ell(V3(rb * 0.45 * s, hy + rb * 0.75 - abs(s) * rb * 0.2, z), V3(rb * 0.3, rb * 0.12, BL * 0.1), k=0.04 * k, tag="B")
    if "lava_cracks" in F or "storm_stripes" in F:
        for i in range(9):
            a = i * 1.7; z = -BL / 2 + BL * ((i * 0.31) % 1)
            S.cap(V3(rb * 0.95 * np.sin(a), hy + rb * 0.4 * np.cos(a), z), V3(rb * 0.9 * np.sin(a + 0.4), hy + rb * 0.5 * np.cos(a + 0.4), z + 0.3 * k), 0.025 * k, k=0.004, tag="eye")
    if "stars" in F:
        rng = np.random.default_rng(5)
        for i in range(40):
            a = rng.uniform(-1.3, 1.3); z = rng.uniform(-BL * 0.6, BL * 0.6); S.ell(V3(rb * 0.98 * np.sin(a), hy + rb * 0.98 * np.cos(a), z), V3(0.02, 0.02, 0.02) * k, k=0.002, tag="eye")
    if "rings" in F:
        for i in range(5):
            z = -BL / 2 + BL * i / 4; S._push("add", lambda P, z=z: np.maximum(np.abs(np.hypot(P[..., 0], P[..., 1] - hy) - rb * 1.02) - 0.02 * k, np.abs(P[..., 2] - z) - 0.03 * k), V3(0, hy, z), rb * 1.1, 0.01, "B")
    if "gems" in F:
        rng = np.random.default_rng(9)
        for i in range(18):
            a = rng.uniform(-1.4, 1.4); z = rng.uniform(-BL * 0.6, BL * 0.6); S.ell(V3(rb * 0.98 * np.sin(a), hy + rb * 0.95 * np.cos(a), z), V3(0.06, 0.05, 0.06) * k, k=0.01, tag="eye")
    if "coins" in F:
        rng = np.random.default_rng(11)
        for i in range(30):
            x = rng.uniform(-rb * 0.6, rb * 0.6); z = rng.uniform(-BL * 0.5, BL * 0.5); S.ell(V3(x, hy - rb * 0.92, z), V3(0.05, 0.008, 0.05) * k, k=0.005, tag="B")
    if "soul_ribs" in F:
        for i in range(6):
            z = -BL * 0.35 + BL * 0.13 * i
            for s in (1, -1): S.cap(V3(rb * 0.2 * s, hy + rb * 0.85, z), V3(rb * 1.0 * s, hy - rb * 0.3, z + 0.05 * k), 0.05 * k, 0.03 * k, k=0.02 * k, tag="B")
        S.ell((hip + sh) / 2, V3(rb * 0.55, rb * 0.5, BL * 0.35), k=0.05 * k, tag="eye")
    if "scars" in F:
        for i in range(nh - 1): S.ell(sh + V3((i - 0.5) * rb, rb * 0.7, rb * 0.4), V3(0.08, 0.06, 0.08) * k, k=0.04 * k, tag="B")
    # legs
    front = form not in ("wyvern",)
    for s, L in ((1, "L"), (-1, "R")):
        if front:
            a0 = sh + V3(rb * 0.75 * s, -rb * 0.2, -0.05 * k); el = V3(a0[0] + 0.05 * k * s, lg * 0.55, a0[2] - 0.12 * k)
            wr = V3(a0[0] + 0.07 * k * s, 0.12 * k, a0[2] + 0.05 * k); toe = wr + V3(0.02 * k * s, -0.1 * k, 0.28 * k); toe[1] = 0.03 * k
            if form == "drake": el = el + V3(0.25 * k * s, 0, 0); wr = wr + V3(0.35 * k * s, 0, 0); toe = toe + V3(0.4 * k * s, 0, 0)
            pts = [a0, el, wr, toe]; rr = [0.17, 0.12, 0.09, 0.05]
            for i in range(3): S.cap(pts[i], pts[i + 1], rr[i] * k * p["legs"] ** 0.5, rr[i + 1] * k * p["legs"] ** 0.5, k=0.05 * k, tag="R")
            for c_ in (-1, 0, 1): S.cap(toe, toe + V3(0.06 * k * c_, -0.01 * k, 0.12 * k), 0.035 * k, 0.008 * k, k=0.01 * k, tag="B")
            for i, nm in enumerate(("_1", "_2", "_3")): b(f"leg_f{L.lower()}{nm}", pts[i], pts[i + 1], "spine_03" if i == 0 else f"leg_f{L.lower()}_{i}")
        h0 = hip + V3(rb * 0.8 * s, -rb * 0.1, 0.1 * k); kn = V3(h0[0] + 0.05 * k * s, lg * 0.62, h0[2] + 0.35 * k)
        hk = V3(h0[0] + 0.07 * k * s, lg * 0.25, h0[2] - 0.12 * k); ft = V3(h0[0] + 0.08 * k * s, 0.03 * k, h0[2] + 0.18 * k)
        if form == "drake": kn = kn + V3(0.3 * k * s, 0, 0); hk = hk + V3(0.38 * k * s, 0, 0); ft = ft + V3(0.42 * k * s, 0, 0)
        pts = [h0, kn, hk, ft]; rr = [0.26 if form != "wyvern" else 0.3, 0.15, 0.1, 0.06]
        for i in range(3): S.cap(pts[i], pts[i + 1], rr[i] * k * p["legs"] ** 0.5, rr[i + 1] * k * p["legs"] ** 0.5, k=0.06 * k, tag="R")
        for c_ in (-1, 0, 1): S.cap(ft, ft + V3(0.07 * k * c_, -0.01 * k, 0.15 * k), 0.04 * k, 0.01 * k, k=0.01 * k, tag="B")
        for i, nm in enumerate(("_1", "_2", "_3")): b(f"leg_h{L.lower()}{nm}", pts[i], pts[i + 1], "pelvis" if i == 0 else f"leg_h{L.lower()}_{i}")
        # wings
        if form in ("great", "wyvern"):
            W = 2.6 * k * p["wing"]
            w0 = sh + V3(rb * 0.55 * s, rb * 0.75, -0.1 * k) if form == "great" else sh + V3(rb * 0.8 * s, rb * 0.1, 0.05 * k)
            w1 = w0 + V3(W * 0.35 * s, W * 0.18, -W * 0.05); w2 = w1 + V3(W * 0.33 * s, W * 0.05, W * 0.08)
            tips = [w2 + V3(W * 0.45 * s, -W * 0.02, W * 0.02), w2 + V3(W * 0.4 * s, -W * 0.1, -W * 0.35), w2 + V3(W * 0.2 * s, -W * 0.15, -W * 0.6)]
            S.cap(w0, w1, 0.1 * k, 0.075 * k, k=0.03 * k, tag="R"); S.cap(w1, w2, 0.075 * k, 0.05 * k, k=0.02 * k, tag="R")
            for tp_ in tips: S.cap(w2, tp_, 0.04 * k, 0.012 * k, k=0.01 * k, tag="B" if "bone" in F else "R")
            S.cap(w2, w2 + V3(0.02 * k * s, 0.12 * k, 0.12 * k), 0.035 * k, 0.006 * k, k=0.005, tag="B")         # thumb claw
            root_back = hip + V3(rb * 0.6 * s, rb * 0.5, -0.1 * k)
            poly = [w0, w1, w2] + tips + [root_back]
            if not ("bone" in F):
                membrane(S, poly, 0.01 * k)
            else:
                membrane(S, [w0, w1, w2, tips[0], tips[1]], 0.008 * k)                                         # torn: only the leading part
            b(f"wing_{L}_1", w0, w1, "spine_03"); b(f"wing_{L}_2", w1, w2, f"wing_{L}_1")
            for j, tp_ in enumerate(tips): b(f"wing_{L}_f{j + 1}", w2, tp_, f"wing_{L}_2")
        if "fins" in F:
            S.ell(sh + V3(rb * 0.9 * s, rb * 0.2, -0.2 * k), V3(0.35 * k, 0.015 * k, 0.25 * k), k=0.03 * k, tag="G")
    if "saddle_scars" in F:
        S.ell(sh + V3(0, rb * 0.95, -0.35 * k), V3(0.35, 0.03, 0.3) * k, k=0.06 * k, tag="G")
    if "smoke" in F:
        for i in range(5): S.ell(tp[i] + V3(0, rb * 0.5 * (1 - i / 6), 0), V3(0.12, 0.08, 0.2) * k, k=0.08 * k, tag="G")
    span = (2.6 * k * p["wing"] * 1.25 + rb) if form in ("great", "wyvern") else (rb + 0.9 * k)
    lo = V3(-span, -0.02, -BL / 2 - TL - 0.4 * k); hi = V3(span, hy + NL * 1.3 + 1.3 * k + (0.8 * k if form in ("great", "wyvern") else 0), BL / 2 + NL + 0.9 * k)
    b("socket_rider", sh + V3(0, rb + 0.1 * k, -0.4 * k), sh + V3(0, rb + 0.3 * k, -0.4 * k), "spine_03")
    return S, b.L, (lo, hi), k

if __name__ == "__main__":
    for sid in sys.argv[1:]:
        S, bones, (lo, hi), k = sculpt(sid)
        h = max(0.009, 0.011 * k)
        V, F = S.mesh(lo, hi, h, block=40)
        tag, names = S.tags(V, h * 1.2)
        col = np.zeros((len(V), 3), np.float32); col[:, 0] = 1
        for nm, ch in (("R", 0), ("G", 1), ("B", 2)):
            if nm in names: m = tag == names.index(nm); col[m] = 0; col[m, ch] = 1
        eye = tag == names.index("eye") if "eye" in names else np.zeros(len(V), bool)
        np.savez(f"/home/claude/b4/{sid}_raw.npz", v=V, f=F, col=col, eye=eye)
        json.dump({"template": "dragon", "form": DR[sid].get("form", "great"), "heads": DR[sid].get("heads", 1), "bones": bones, "meta": {"H": float(DR[sid].get("H", 3.5))}},
                  open(f"/home/claude/b4/{sid}_joints.json", "w"), indent=1)
        print(sid, len(V), len(F), len(bones), "bones", flush=True)
