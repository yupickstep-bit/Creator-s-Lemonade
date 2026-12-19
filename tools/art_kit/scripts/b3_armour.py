"""Batch 3c: every armour piece, worn on the body. Each item has its own shape (a style plus its own details)
and its own materials (main / secondary / trim, painted into the vertex colour R / G / B).
Usage: python3 b3_armour.py [item ...] -> b3/ar_<sex>_<item>_raw.npz (+ _mat.npz after --paint)"""
import sys, json, numpy as np
sys.path.insert(0, "/home/claude/scripts")
from b3_sdf import Sculpt, _cap, _ell, _box, smin
from b3_body import V3, ARM_ANGLE
from b3_mhsdf import body, head_offset
from b3_clothes import Piece, ybetween, arms_to, legs_to, _neck_hole, _skirt, _scalp, _face_open, CUR

# the armour shapes were drawn on the old sculpted body; on the MakeHuman bodies each slot's own shapes are
# mapped back to those coordinates (head: moved; chest: scaled to this torso; legs and feet: moved to the joints)
OLD = {"m": dict(knee=(0.088, 0.012), ankle=(0.084, -0.01)), "f": dict(knee=(0.1, 0.012), ankle=(0.094, -0.01))}
def torso(sx):
    d = np.load(f"/home/claude/b3/{sx}_built.npz"); V = d["v"]; W = d["weights"]; B = [str(b) for b in d["bones"]]
    tor = W[:, [B.index("chest"), B.index("spine"), B.index("hips")]].sum(1) > 0.7
    Q = V[tor & (np.abs(V[:, 1] - 1.27) < 0.015)]
    hw = float(np.abs(Q[:, 0]).max()); z0, z1 = float(Q[:, 2].min()), float(Q[:, 2].max())
    return dict(kx=max((hw + 0.012) / 0.175, 0.94), kz=max(((z1 - z0) / 2 + 0.02) / 0.135, 0.94), cz=(z0 + z1) / 2)   # never shrink details much (pauldrons stay man-sized)
def slot_map(slot, sx):
    J = body(sx)[1]
    if slot == "head":
        ho = head_offset(sx); return lambda P: P - ho
    if slot == "chest":
        T = torso(sx); k = np.array([1 / T["kx"], 1.0, 1 / T["kz"]], np.float32); c = np.array([0, 0, T["cz"]], np.float32); o = np.array([0, 0, 0.012], np.float32)
        return lambda P: (P - c) * k + o
    if slot in ("legs", "feet"):
        key, j = ("knee", "knee_1") if slot == "legs" else ("ankle", "ankle_1")
        dx = float(J[j][0]) - OLD[sx][key][0]; dz = float(J[j][2]) - OLD[sx][key][1]
        def f(P):
            Q = P.copy(); Q[..., 0] = Q[..., 0] - np.sign(Q[..., 0]) * dx; Q[..., 2] = Q[..., 2] - dz; return Q
        return f
    return lambda P: P

def sph(P, c, r): return np.linalg.norm(P - V3(*c), axis=-1) - r
def ring(P, y, r, tube, z0=0.0, sx=1.0):
    q = np.hypot(P[..., 0] * sx, P[..., 2] - z0) - r; return np.hypot(q, P[..., 1] - y) - tube
def cone(P, base, tip, r):
    """a pointed cone (spikes, horns): radius r at base, 0 at tip"""
    return _cap(P, V3(*base), V3(*tip), r, 0.0005)

# -------- head --------
def helm(style, o):
    """worn on the head: returns (thickness, region, extras[(sdf, slot)])"""
    E = []; head_top = lambda P: 1.6 - P[..., 1]
    if style == "cap" and (o.get("circlet") or o.get("crown") or o.get("halo") or o.get("leaves")):
        # circlets and crowns: a narrow band round the brow, the hair stays visible
        reg = lambda P: np.maximum(_scalp(P, 0.03), np.abs(P[..., 1] - (1.705 + float(head_offset(CUR["sx"])[1]))) - 0.007)
    elif style == "cap":
        reg = lambda P: _scalp(P, 0.03)
    elif style == "hood":
        reg = lambda P: np.maximum(np.maximum(1.44 - P[..., 1], _face_open(P)), np.abs(P[..., 0]) - 0.3)
        E.append((lambda P: _ell(P, V3(0, 1.72, -0.07), V3(0.1, 0.1, 0.12)), 0))
    elif style == "coif":
        reg = lambda P: np.maximum(np.maximum(1.42 - P[..., 1], _face_open(P)), np.abs(P[..., 0]) - 0.32)
    else:   # metal helmets: a shell over the cranium down to the brow / ears
        low = {"kettle": 1.665, "nasal": 1.675, "pot": 1.67, "great": 1.5, "bascinet": 1.6, "visor": 1.56}.get(style, 1.665)
        reg = lambda P, low=low: np.maximum(low - P[..., 1], -1 + 0 * P[..., 1])
        if style == "kettle": E.append((lambda P: np.maximum(np.abs(P[..., 1] - 1.668) - 0.004, np.hypot(P[..., 0], P[..., 2] + 0.01) - 0.16), 0))   # wide brim
        if style == "nasal":
            E.append((lambda P: _box(P, V3(0, 1.655, 0.1), V3(0.008, 0.035, 0.004), 0.002), 2))
            E.append((lambda P: cone(P, (0, 1.76, -0.005), (0, 1.81, -0.01), 0.05), 0))           # pointed crown
        if style == "great":
            E.append((lambda P: _box(P, V3(0, 1.64, -0.005), V3(0.1, 0.13, 0.105), 0.03), 0))
        if style == "bascinet":
            E.append((lambda P: cone(P, (0, 1.75, -0.02), (0, 1.84, -0.06), 0.07), 0))
            E.append((lambda P: cone(P, (0, 1.63, 0.06), (0, 1.62, 0.19), 0.06), 0))                # hounskull snout visor
        if style == "visor":
            E.append((lambda P: _ell(P, V3(0, 1.64, 0.045), V3(0.085, 0.08, 0.07)), 0))
    return reg, E

def helm_details(o):
    E = []
    if o.get("crest"): E.append((lambda P: _box(P, V3(0, 1.79, -0.03), V3(0.008, 0.035, 0.1), 0.006), 2))
    if o.get("horns"):
        for s in (1, -1): E.append((lambda P, s=s: cone(P, (0.07 * s, 1.74, 0.0), (0.16 * s, 1.85, -0.06), 0.022), 2))
    if o.get("crown"):
        E.append((lambda P: ring(P, 1.735, 0.085, 0.006, -0.012), 2))
        for k in range(o["crown"]):
            a = k / o["crown"] * 2 * np.pi; E.append((lambda P, a=a: cone(P, (0.085 * np.sin(a), 1.735, 0.085 * np.cos(a) - 0.012), (0.09 * np.sin(a), 1.79, 0.09 * np.cos(a) - 0.012), 0.012), 2))
    if o.get("circlet"): E.append((lambda P: ring(P, 1.7, 0.083, 0.004, -0.008), 2))
    if o.get("gem"): E.append((lambda P: sph(P, (0, 1.705, 0.078), 0.008), 2))
    if o.get("halo"): E.append((lambda P: ring(P, 1.86, 0.11, 0.006, -0.02), 2))
    if o.get("slit"): E.append((lambda P: _box(P, V3(0, 1.668, 0.1), V3(0.07, 0.006, 0.02), 0.002), -1))   # eye slit (cut)
    if o.get("skull"):   # bone mask over the face
        E.append((lambda P: _ell(P, V3(0, 1.64, 0.07), V3(0.07, 0.08, 0.045)), 1))
    if o.get("wolf"):   # a wolf's head worn over the hood
        E.append((lambda P: _ell(P, V3(0, 1.77, 0.02), V3(0.08, 0.05, 0.09)), 1)); E.append((lambda P: _cap(P, V3(0, 1.77, 0.08), V3(0, 1.75, 0.16), 0.04, 0.025), 1))
        for s in (1, -1): E.append((lambda P, s=s: cone(P, (0.05 * s, 1.8, -0.01), (0.07 * s, 1.86, -0.02), 0.02), 1))
    if o.get("lamp"): E.append((lambda P: _cap(P, V3(0, 1.73, 0.08), V3(0, 1.73, 0.11), 0.02, 0.024), 2))
    if o.get("plume"): E.append((lambda P: _cap(P, V3(0, 1.8, -0.02), V3(0, 1.77, -0.2), 0.03, 0.01), 1))
    if o.get("leaves"):
        for k in range(9):
            a = (k / 9 - 0.5) * 2.6; E.append((lambda P, a=a: _ell(P, V3(0.083 * np.sin(a), 1.71, 0.083 * np.cos(a) - 0.01), V3(0.015, 0.008, 0.006)), 2))
    if o.get("flames"):
        for k in range(5): E.append((lambda P, k=k: cone(P, (0.03 * (k - 2), 1.77, 0.05 - abs(k - 2) * 0.02), (0.04 * (k - 2), 1.85, 0.03 - abs(k - 2) * 0.03), 0.018), 2))
    if o.get("spikes"):
        for k in range(o["spikes"]):
            a = k / o["spikes"] * 2 * np.pi; E.append((lambda P, a=a: cone(P, (0.075 * np.sin(a), 1.74, 0.075 * np.cos(a) - 0.015), (0.11 * np.sin(a), 1.8, 0.11 * np.cos(a) - 0.015), 0.012), 2))
    return E

# -------- chest --------
def _arm_out(P, sx):
    """the arms beyond the shoulder joint (cut away from chest pieces)"""
    out = None; J = body(sx)[1]
    for s in ("1", "-1"):
        sh, el, wr = [J[k + s].astype(np.float32) for k in ("shoulder_", "elbow_", "wrist_")]
        d = (el - sh) / np.linalg.norm(el - sh)
        v = np.minimum(_cap(P, sh + d * 0.07, el, 0.1, 0.1), _cap(P, el, wr + (wr - el) * 0.5, 0.1, 0.1)); out = v if out is None else np.minimum(out, v)
    return out

def chest(style, o, sx):
    E = []; L = o.get("len", 0.86)
    if style in ("robe", "vestments"):
        reg = lambda P: np.maximum(np.maximum(arms_to(P, 0.96, sx) * 0 + np.minimum(np.maximum(ybetween(P, 0.05, 1.5), np.abs(P[..., 0]) - 0.3), arms_to(P, 0.96, sx)), _neck_hole(P)), -1)
        E.append((lambda P: _skirt(P, 1.02, 0.05, 0.17, 0.32, 0.16), 0)); t = 0.008
    elif style == "mail":
        reg = lambda P: np.maximum(np.minimum(np.maximum(ybetween(P, L - 0.1, 1.5), np.abs(P[..., 0]) - 0.26), arms_to(P, 0.55, sx)), _neck_hole(P, 0.07))
        E.append((lambda P: _skirt(P, 0.98, L - 0.1, 0.17, 0.2, 0.12, folds=16), 0)); t = 0.009
    elif style in ("jerkin", "garb"):
        reg = lambda P: np.maximum(np.maximum(ybetween(P, L, 1.49), np.abs(P[..., 0]) - 0.21), _neck_hole(P, 0.075)); t = 0.01
    else:   # cuirass / plate / scale / bone: a rounded rigid shell over the torso, open at the arms
        arm = lambda P: _arm_out(P, sx)
        reg = lambda P: np.maximum(np.maximum(ybetween(P, L, 1.49), -arm(P)), _neck_hole(P, 0.08)); t = 0.017      # over a gambeson; the rigid shell below gives the shape
        chestshell = lambda P: np.maximum(np.maximum(_ell(P, V3(0, 1.27, 0.012), V3(0.175, 0.26, 0.135)), ybetween(P, L, 1.47)), -arm(P))
        E.append((chestshell, 0))
        E.append((lambda P: _cap(P, V3(0, 1.4, 0.142), V3(0, 1.05, 0.128), 0.006, 0.006), 2))   # centre ridge
        E.append((lambda P: np.maximum(np.abs(_ell(P, V3(0, 1.27, 0.012), V3(0.18, 0.265, 0.14))) - 0.006, np.abs(P[..., 1] - (L + 0.012)) - 0.012), 2))   # rolled lower edge
    return t, reg, E

def chest_details(o, sx):
    E = []; sh = 0.185 if sx == "m" else 0.155
    if o.get("pauldrons"):
        k = o["pauldrons"]
        for s in (1, -1):
            for j in range(3):   # three lames, each a little wider and lower than the one above
                E.append((lambda P, s=s, j=j, k=k: np.maximum(np.maximum(_ell(P, V3(sh * s * 1.05, 1.455 - 0.03 * j, -0.005), V3(0.088, 0.064, 0.085) * k * (1 + 0.07 * j)),
                                                                   (1.385 - 0.035 * j) - P[..., 1]), P[..., 1] - (1.53 - 0.045 * j) if j else -1 + 0 * P[..., 1]), 0 if j < 2 else 2))
            if o.get("spiked"): E.append((lambda P, s=s: cone(P, (sh * s * 1.1, 1.49, 0.0), (sh * s * 1.25, 1.6, -0.01), 0.022), 2))
    if o.get("faulds"):   # a flared band of plates below the waist
        E.append((lambda P: _skirt(P, 0.98, 0.8, 0.172, 0.19, 0.128, folds=1), 0))
        E.append((lambda P: np.maximum(np.abs(_skirt(P, 0.98, 0.8, 0.176, 0.194, 0.132, folds=1)) - 0.003, np.abs(np.abs(P[..., 1] - 0.89) - 0.045) - 0.004), 2))
    if o.get("ribs"):   # bone armour: ribs across the chest
        for k in range(5): E.append((lambda P, k=k: np.maximum(ring(P, 1.18 + k * 0.05, 0.155, 0.008, -0.005, 1.0), -P[..., 2] + 0.02), 2))
    if o.get("scales"): E.append((lambda P: -1 + 0 * P[..., 0], -2))   # marker: scale bulk (applied as bulk)
    if o.get("trim"): E.append((lambda P: ring(P, 1.0, 0.145, 0.006, 0.0, 1.0), 2))
    if o.get("collar"): E.append((lambda P: ring(P, 1.49, 0.085, 0.014, -0.005), 2))
    if o.get("mantle"): E.append((lambda P: np.maximum(_ell(P, V3(0, 1.45, -0.01), V3(0.26, 0.09, 0.15)), 1.38 - P[..., 1]), 1))
    if o.get("sunburst"):
        for k in range(8):
            a = k / 8 * 2 * np.pi; E.append((lambda P, a=a: _cap(P, V3(0, 1.3, 0.125), V3(0.06 * np.sin(a), 1.3 + 0.06 * np.cos(a), 0.12), 0.006, 0.003), 2))
    if o.get("harness"):   # gladiator straps across the chest and one big pauldron
        E.append((lambda P: np.maximum(np.abs((P[..., 1] - 1.25) - P[..., 0] * 1.3) - 0.025, np.abs(_ell(P, V3(0, 1.26, 0.012), V3(0.19, 0.27, 0.145))) - 0.008), 1))   # strap wrapped round the chest
        E.append((lambda P: np.maximum(_ell(P, V3(sh * 1.05, 1.45, -0.005), V3(0.1, 0.07, 0.09)), 1.37 - P[..., 1]), 0))
    if o.get("thorns"):
        for k in range(10):
            a = (k / 10 - 0.5) * 2.4; y = 1.1 + 0.3 * ((k * 7) % 10) / 10
            E.append((lambda P, a=a, y=y: cone(P, (0.15 * np.sin(a), y, 0.11 * np.cos(a)), (0.2 * np.sin(a), y + 0.02, 0.16 * np.cos(a)), 0.012), 2))
    if o.get("feathers"):
        for k in range(9):
            a = (k / 9 - 0.5) * 2.4; E.append((lambda P, a=a: _ell(P, V3(0.2 * np.sin(a), 1.45, 0.12 * np.cos(a) - 0.03), V3(0.035, 0.012, 0.06)), 2))
    return E

# -------- legs and feet --------
def legs(style, o):
    E = []
    if style in ("trews", "hose", "breeches", "wraps"):
        yend = {"breeches": 0.44, "wraps": 0.1}.get(style, 0.08); reg = lambda P, y=yend: legs_to(P, y); t = 0.006 if style != "hose" else 0.009
    elif style == "chausses":
        reg = lambda P: legs_to(P, 0.08); t = 0.009
    else:   # plate: cuisses over the thighs, knee cops, greaves on the shins; tassets hang in front
        reg = lambda P: legs_to(P, 0.06); t = 0.015
        for s in (1, -1):
            E.append((lambda P, s=s: _ell(P, V3(0.09 * s, 0.5, 0.05), V3(0.048, 0.05, 0.034)), 2))   # knee cop
            E.append((lambda P, s=s: np.maximum(_ell(P, V3(0.09 * s, 0.5, 0.07), V3(0.03, 0.03, 0.012)), -1), 2))   # its fan
        if style == "tassets":
            for s in (1, -1):   # a curved plate hanging over the front of each thigh
                E.append((lambda P, s=s: np.maximum(np.abs(np.hypot((P[..., 0] - 0.09 * s) / 1.0, P[..., 2] + 0.0) - 0.115) - 0.006,
                                                    np.maximum(np.abs(P[..., 1] - 0.86) - 0.1, np.maximum(-P[..., 2] + 0.03, np.abs(P[..., 0] - 0.09 * s) - 0.085))), 0))
    return t, reg, E

def boots(style, o):
    E = []; top = {"sandal": 0.08, "shoe": 0.1, "boot": 0.34, "tall": 0.44, "plate": 0.42}.get(style, 0.34)
    reg = lambda P, y=top: np.maximum(P[..., 1] - y, np.abs(P[..., 0]) - 0.25); t = {"plate": 0.013, "sandal": 0.004}.get(style, 0.007)
    if o.get("fur"): E.append((lambda P: np.maximum(ring(P, top - 0.02, 0.0, 0.0) * 0 + np.minimum(*[np.hypot(np.hypot(P[..., 0] - s * 0.09, P[..., 2] + 0.01), (P[..., 1] - (top - 0.015)) * 2.5) - 0.07 for s in (1, -1)]), -1), 1))
    if o.get("spur"):
        for s in (1, -1): E.append((lambda P, s=s: _cap(P, V3(0.085 * s, 0.07, -0.07), V3(0.085 * s, 0.07, -0.12), 0.006, 0.004), 2))
    if o.get("cuff"):
        for s in (1, -1): E.append((lambda P, s=s: np.hypot(np.hypot(P[..., 0] - s * 0.088, P[..., 2] + 0.005) - 0.058, P[..., 1] - (top - 0.01)) - 0.009, 2))
    if o.get("wings"):
        for s in (1, -1):
            for side in (1, -1): E.append((lambda P, s=s, side=side: _ell(P, V3(0.088 * s + side * 0.05, top - 0.03, -0.02), V3(0.006, 0.04, 0.05)), 2))
    if o.get("wraps"):
        for k in range(5): E.append((lambda P, k=k: np.minimum(*[np.hypot(np.hypot(P[..., 0] - s * 0.088, P[..., 2] + 0.005) - 0.052, P[..., 1] - (0.12 + k * 0.05)) - 0.005 for s in (1, -1)]), 1))
    return t, reg, E

# -------- shields (held on the left forearm; separate rigid meshes) --------
def shield(style, o):
    E = []
    if style == "buckler": d = lambda P: np.maximum(np.hypot(P[..., 0], P[..., 1]) - 0.17, np.abs(P[..., 2] - 0.02 * (1 - np.hypot(P[..., 0], P[..., 1]) / 0.17)) - 0.008); E.append((lambda P: sph(P, (0, 0, 0.03), 0.04), 2))
    elif style == "round": d = lambda P: np.maximum(np.hypot(P[..., 0], P[..., 1]) - 0.3, np.abs(P[..., 2]) - 0.012); E.append((lambda P: sph(P, (0, 0, 0.012), 0.06), 2)); E.append((lambda P: np.hypot(np.hypot(P[..., 0], P[..., 1]) - 0.295, P[..., 2]) - 0.012, 2))
    elif style in ("kite", "aegis"):
        def d(P):
            y = P[..., 1]; w = np.where(y > 0.1, 0.24, 0.24 * np.clip((y + 0.45) / 0.55, 0, 1) ** 0.7)
            return np.maximum(np.maximum(np.abs(P[..., 0]) - w, np.maximum(y - 0.32, -0.42 - y)), np.abs(P[..., 2] - 0.05 * (1 - (P[..., 0] / 0.24) ** 2)) - 0.012)
        E.append((lambda P: _box(P, V3(0, 0, 0.065), V3(0.008, 0.36, 0.006), 0.003), 2))
    elif style == "tower": d = lambda P: np.maximum(_box(P, V3(0, 0, 0), V3(0.26, 0.55, 0.06), 0.02), np.abs(P[..., 2] - 0.06 * (1 - (P[..., 0] / 0.26) ** 2)) - 0.014)
    elif style == "pavise": d = lambda P: np.maximum(_box(P, V3(0, 0, 0), V3(0.3, 0.6, 0.05), 0.03), np.abs(P[..., 2]) - 0.02); E.append((lambda P: _box(P, V3(0, 0, 0.022), V3(0.05, 0.55, 0.008), 0.004), 2))
    elif style == "mirror": d = lambda P: np.maximum(np.hypot(P[..., 0], P[..., 1]) - 0.28, np.abs(P[..., 2]) - 0.01); E.append((lambda P: np.hypot(np.hypot(P[..., 0], P[..., 1]) - 0.28, P[..., 2]) - 0.015, 2))
    if o.get("spikes"):
        for k in range(o["spikes"]):
            a = k / o["spikes"] * 2 * np.pi; E.append((lambda P, a=a: cone(P, (0.15 * np.sin(a), 0.15 * np.cos(a), 0.02), (0.17 * np.sin(a), 0.17 * np.cos(a), 0.1), 0.018), 2))
    if o.get("boss_spike"): E.append((lambda P: cone(P, (0, 0, 0.03), (0, 0, 0.14), 0.035), 2))
    if o.get("sun"):
        for k in range(12):
            a = k / 12 * 2 * np.pi; E.append((lambda P, a=a: _cap(P, V3(0, 0, 0.07), V3(0.2 * np.sin(a), 0.2 * np.cos(a), 0.04), 0.008, 0.004), 2))
    if o.get("frost"):
        for k in range(6):
            a = k / 6 * 2 * np.pi; E.append((lambda P, a=a: cone(P, (0.1 * np.sin(a), 0.1 * np.cos(a), 0.03), (0.26 * np.sin(a), 0.26 * np.cos(a), 0.05), 0.03), 2))
    return d, E

# -------- the items: style + details + materials (main, secondary, trim) --------
# materials are texture-set names from the pack plus a tint (hex) for each
M = {"iron": ("world/iron", "#7a7c80"), "steel": ("world/iron", "#a8acb2"), "dark": ("world/iron", "#2c2a30"), "gold": ("world/gold", "#d8b060"), "bronze": ("world/bronze", "#a87848"),
     "rust": ("world/rusted_iron", "#8a6a50"), "leather": ("people/leather", "#5a3e26"), "dleather": ("people/leather", "#2e221a"), "cloth": ("people/linen", "#8a8070"),
     "wool": ("people/wool", "#6a6050"), "fur": ("people/fur", "#6a5a48"), "bone": ("people/bone", "#d8cbb0"), "chain": ("people/chainmail", "#8a8c90"), "scale": ("people/scales", "#6a8a70")}
def MAT(a, b="leather", c="gold"): return [a, b, c]
I = {}
def item(key, name, slot, style, mats, **o): I[key] = dict(n=name, slot=slot, style=style, mats=mats, o=o)
# chest (and the long robes)
item("plate", "Plate", "chest", "cuirass", MAT("steel", "leather", "steel"), pauldrons=1.0, faulds=1, len=0.9)
item("robe", "Robe", "chest", "robe", MAT("wool", "leather", "cloth"))
item("spiked", "Spiked Mail", "chest", "mail", MAT("chain", "dleather", "iron"), pauldrons=0.9, spiked=1)
item("chain", "Chainmail", "chest", "mail", MAT("chain", "leather", "iron"), len=0.74)
item("leather", "Leather Vest", "chest", "jerkin", MAT("leather", "dleather", "bronze"), len=0.9, collar=1)
item("scale", "Scale Mail", "chest", "mail", MAT("scale", "leather", "bronze"), scales=1, pauldrons=0.8)
item("bone", "Bone Armor", "chest", "cuirass", MAT("bone", "dleather", "bone"), ribs=1, pauldrons=0.85, spiked=1)
item("arcrobe", "Arcane Vestments", "chest", "robe", MAT("cloth", "leather", "gold"), mantle=1, trim=1)
item("cinder", "Cinder Robe", "chest", "robe", MAT("wool", "dleather", "bronze"), collar=1)
item("holy", "Holy Vestments", "chest", "robe", MAT("cloth", "gold", "gold"), mantle=1, sunburst=1)
item("dragon", "Dragonscale", "chest", "cuirass", MAT("scale", "dleather", "gold"), scales=1, pauldrons=1.15, spiked=1, faulds=1)
item("shadow", "Shadow Garb", "chest", "garb", MAT("dleather", "cloth", "dark"), len=0.8, mantle=1)
item("golden", "Golden Cuirass", "chest", "cuirass", MAT("gold", "leather", "gold"), sunburst=1, len=0.92)
item("aegis", "Aegis Plate", "chest", "cuirass", MAT("steel", "leather", "gold"), pauldrons=1.2, faulds=1, trim=1)
item("sunforged", "Sunforged Plate", "chest", "cuirass", MAT("gold", "leather", "bronze"), pauldrons=1.1, sunburst=1, faulds=1)
item("rosewraith", "Rosewraith Shroud", "chest", "robe", MAT("dark", "cloth", "rust"), mantle=1, thorns=1)
item("glacier", "Glacierguard Armor", "chest", "cuirass", MAT("steel", "fur", "steel"), pauldrons=1.1, collar=1)
item("thornhide", "Thornhide Armor", "chest", "jerkin", MAT("leather", "dleather", "bone"), thorns=1, len=0.82)
item("infernal", "Infernal Warplate", "chest", "cuirass", MAT("dark", "dleather", "rust"), pauldrons=1.25, spiked=1, faulds=1)
item("tidecaller", "Tidecaller Mail", "chest", "mail", MAT("scale", "cloth", "bronze"), scales=1, collar=1)
item("stormward", "Stormwarden Plate", "chest", "cuirass", MAT("steel", "dleather", "bronze"), pauldrons=1.0, faulds=1, collar=1)
item("phoenixm", "Phoenix Mantle", "chest", "robe", MAT("cloth", "gold", "gold"), feathers=1, mantle=1)
item("bloodknight", "Bloodknight Armor", "chest", "cuirass", MAT("dark", "leather", "rust"), pauldrons=1.1, spiked=1, faulds=1, trim=1)
item("bonelord", "Bonelord Armor", "chest", "cuirass", MAT("bone", "dark", "bone"), ribs=1, pauldrons=1.25, spiked=1)
item("titan", "Titan's Plate", "chest", "cuirass", MAT("bronze", "leather", "gold"), pauldrons=1.35, faulds=1, collar=1)
item("jade", "Jade Serpent Armor", "chest", "mail", MAT("scale", "cloth", "gold"), scales=1, mantle=1)
item("azure", "Azure Vanguard", "chest", "cuirass", MAT("steel", "cloth", "gold"), pauldrons=1.0, trim=1)
item("magma", "Magma Plate", "chest", "cuirass", MAT("dark", "dleather", "bronze"), pauldrons=1.15, faulds=1)
item("voidwalk", "Voidwalker Armor", "chest", "garb", MAT("dark", "dleather", "dark"), mantle=1, len=0.78)
item("spectral", "Spectral Plate", "chest", "cuirass", MAT("steel", "cloth", "steel"), pauldrons=0.9, collar=1)
item("nightfall", "Nightfall Armor", "chest", "cuirass", MAT("dark", "leather", "steel"), pauldrons=1.0, faulds=1)
item("verdant", "Verdant Ranger Mail", "chest", "mail", MAT("chain", "leather", "bronze"), mantle=1, len=0.72)
item("dreadarc", "Dread Arcanist Plate", "chest", "cuirass", MAT("dark", "cloth", "gold"), pauldrons=1.0, collar=1, trim=1)
item("gladiator", "Bronze Gladiator Rig", "chest", "jerkin", MAT("leather", "leather", "bronze"), harness=1, len=1.0)
# helmets (22 new + the forged ones)
for k, n, st, m, o in [("leathcap", "Leather Cap", "cap", "leather", {}), ("rawhood", "Raw Wool Hood", "hood", "wool", {}), ("pothelm", "Iron Pot Helm", "pot", "iron", {}),
        ("kettlehat", "Kettle Hat", "kettle", "iron", {}), ("nasalhelm", "Nasal Helm", "nasal", "steel", {}), ("mailcoif", "Mail Coif", "coif", "chain", {}),
        ("greathelm", "Great Helm", "great", "steel", {"slit": 1}), ("bascinet", "Hounskull Bascinet", "bascinet", "steel", {"slit": 1}), ("shadecowl", "Shadow Cowl", "hood", "dleather", {}),
        ("seerhood", "Seer's Hood", "hood", "cloth", {"circlet": 1, "gem": 1}), ("embercowl", "Ember Cowl", "hood", "wool", {"flames": 1}), ("rimehelm", "Rimeguard Helm", "visor", "steel", {"spikes": 6}),
        ("bonemask", "Bone Mask", "hood", "dleather", {"skull": 1}), ("wolfhood", "Wolfpelt Hood", "hood", "fur", {"wolf": 1}), ("sunhalo", "Sunlit Circlet", "cap", "gold", {"circlet": 1, "halo": 1}),
        ("stormcrown", "Storm Crown", "cap", "steel", {"crown": 7}), ("gildcrown", "Gilded Crown", "cap", "gold", {"crown": 5, "gem": 1}), ("leafcirclet", "Leafwoven Circlet", "cap", "leather", {"leaves": 1}),
        ("dreadvisor", "Dread Visor", "visor", "dark", {"slit": 1, "horns": 1}), ("pilgrimhood", "Pilgrim's Hood", "hood", "wool", {}), ("lamphelm", "Miner's Lamp Helm", "pot", "iron", {"lamp": 1}),
        ("phoenixcrest", "Phoenix Crest", "nasal", "gold", {"plume": 1, "crest": 1})]:
    item(k, n, "head", st, MAT(m, "leather", "gold" if m != "gold" else "bronze"), **o)
# legs
for k, n, st, m in [("roughtrews", "Rough Trews", "trews", "wool"), ("leathbreech", "Leather Breeches", "breeches", "leather"), ("paddedhose", "Padded Hose", "hose", "cloth"),
        ("chausses", "Mail Chausses", "chausses", "chain"), ("cuisses", "Plate Cuisses", "cuisses", "steel"), ("steeltassets", "Steel Tassets", "tassets", "steel"),
        ("shadowlegs", "Shadow Leggings", "trews", "dleather"), ("emberweave", "Emberweave Trousers", "trews", "wool"), ("rimelegs", "Rimewalker Legguards", "cuisses", "steel"),
        ("bonelegs", "Bonebound Legguards", "cuisses", "bone"), ("stormlegs", "Stormweave Leggings", "hose", "cloth"), ("templarfaulds", "Templar Faulds", "tassets", "iron"),
        ("gildcuisses", "Gilded Cuisses", "cuisses", "gold"), ("leafstride", "Leafstride Leggings", "trews", "leather"), ("titanlegs", "Titan's Legguards", "tassets", "bronze"),
        ("hunterchaps", "Hunter's Chaps", "breeches", "leather"), ("bloodcuisses", "Bloodknight Cuisses", "cuisses", "dark"), ("runewraps", "Runed Legwraps", "wraps", "cloth"),
        ("greaves", "Greaves", "cuisses", "iron")]:
    item(k, n, "legs", st, MAT(m, "leather", "gold"))
# boots
for k, n, st, m, o in [("boots", "Leather Boots", "boot", "leather", {}), ("ironboots", "Ironshod Boots", "plate", "iron", {"cuff": 1}), ("windboots", "Windwalker Boots", "boot", "cloth", {"wings": 1}),
        ("sandals", "Sandals", "sandal", "leather", {}), ("spurred", "Spurred Boots", "tall", "dleather", {"spur": 1}), ("frostboots", "Frostwalkers", "boot", "leather", {"fur": 1}),
        ("emberboots", "Emberstriders", "boot", "dleather", {"cuff": 1}), ("shadeboots", "Shadowstep Boots", "tall", "dleather", {}), ("stormboots", "Stormtreads", "boot", "leather", {"cuff": 1, "wings": 1}),
        ("bloodboots", "Bloodtreads", "tall", "dark", {"cuff": 1}), ("gildboots", "Gilded Boots", "plate", "gold", {"cuff": 1}), ("pilgrim", "Pilgrim Boots", "shoe", "wool", {"wraps": 1})]:
    item(k, n, "feet", st, MAT(m, "leather", "gold"), **o)
# shields
for k, n, st, m, o in [("kshield", "Knight's Shield", "kite", "steel", {}), ("ironbuckler", "Iron Buckler", "buckler", "iron", {}), ("towershield", "Tower Shield", "tower", "iron", {}),
        ("kiteshield", "Kite Shield", "kite", "leather", {}), ("thornshield", "Thornback Shield", "round", "leather", {"spikes": 8, "boss_spike": 1}), ("sunaegis", "Sunward Aegis", "aegis", "gold", {"sun": 1}),
        ("rimewall", "Rimewall Shield", "round", "steel", {"frost": 1}), ("mirror", "Mirror Shield", "mirror", "steel", {}), ("pavise", "Pavise", "pavise", "leather", {}), ("roundshield", "Round Shield", "round", "leather", {})]:
    item(k, n, "shield", st, MAT(m, "leather", "iron" if m != "iron" else "bronze"), **o)
# forged armour blueprints: one shape each; the forge picks the material look
for k, n, slot, st, o in [("f_leathercap", "Leather Cap", "head", "cap", {}), ("f_mailcoif", "Mail Coif", "head", "coif", {}), ("f_platehelm", "Plate Helm", "head", "pot", {}),
        ("f_greathelm", "Great Helm", "head", "great", {"slit": 1}), ("f_wardenhelm", "Warden's Helm", "head", "visor", {"crest": 1}), ("f_burnedcrown", "Crown of the Burned King", "head", "cap", {"crown": 9}),
        ("f_jerkin", "Leather Jerkin", "chest", "jerkin", {"len": 0.88}), ("f_hauberk", "Mail Hauberk", "chest", "mail", {"len": 0.72}), ("f_breastplate", "Breastplate", "chest", "cuirass", {"len": 0.95}),
        ("f_fullplate", "Full Plate", "chest", "cuirass", {"pauldrons": 1.1, "faulds": 1}), ("f_gothic", "Gothic Plate", "chest", "cuirass", {"pauldrons": 1.2, "faulds": 1, "spiked": 1, "collar": 1}),
        ("f_scalehauberk", "Scale Hauberk", "chest", "mail", {"scales": 1}), ("f_leathlegs", "Leather Leggings", "legs", "trews", {}), ("f_mailchausses", "Mail Chausses", "legs", "chausses", {}),
        ("f_plategreaves", "Plate Greaves", "legs", "cuisses", {}), ("f_leathboots", "Leather Boots", "feet", "boot", {}), ("f_mailboots", "Mail Boots", "feet", "boot", {"cuff": 1}),
        ("f_sabatons", "Sabatons", "feet", "plate", {}), ("f_pathfinder", "Pathfinder's Boots", "feet", "tall", {"wraps": 1}), ("f_buckler", "Buckler", "shield", "buckler", {}),
        ("f_roundshield", "Round Shield", "shield", "round", {}), ("f_kiteshield", "Kite Shield", "shield", "kite", {}), ("f_towershield", "Tower Shield", "shield", "tower", {}),
        ("f_pavise", "Pavise", "shield", "pavise", {}), ("f_cathedral", "Cathedral Aegis", "shield", "aegis", {"sun": 1}), ("f_mirror", "Mirror Shield", "shield", "mirror", {})]:
    item(k, n, slot, st, MAT("steel", "leather", "bronze"), forged=1, **o)

def build(key, sx):
    it = I[key]; st, o, slot = it["style"], it["o"], it["slot"]
    if slot == "shield":
        d, E = shield(st, o); S = None
        class Sh:
            def eval(s_, P, ctr=None, rad=None):
                v = d(P)
                for f, mt in E: v = smin(v, f(P), 0.004)
                return v
            mesh = Sculpt.mesh
        return Sh(), E
    CUR["sx"] = sx; S, J = body(sx)
    if slot == "head": reg, E = helm(st, o); E += helm_details(o); t = {"cap": 0.005, "hood": 0.009, "coif": 0.008}.get(st, 0.013)
    elif slot == "chest": t, reg, E = chest(st, o, sx); E += chest_details(o, sx)
    elif slot == "legs": t, reg, E = legs(st, o)
    else: t, reg, E = boots(st, o)
    mp = slot_map(slot, sx)
    E = [(lambda P, f=f, mp=mp: f(mp(P)), m) for f, m in E]
    bulk = (lambda P: 0.004 * np.abs(np.sin(P[..., 1] * 160) * np.sin(P[..., 0] * 120))) if o.get("scales") else None
    adds = [(f, m) for f, m in E if m >= 0]; cuts = [f for f, m in E if m == -1]
    def extra(P):
        v = None
        for f, m in adds:
            x = f(P); v = x if v is None else np.minimum(v, x)
        return v if v is not None else np.full(P.shape[:-1], 1.0, np.float32)
    cut = (lambda P: np.minimum.reduce([f(P) for f in cuts])) if cuts else None
    return Piece(S, t, reg, extra, cut=cut, bulk=bulk), E

def paint(key, sx, V):
    """material weights per vertex: R main, G secondary, B trim (nearest tagged detail wins)"""
    it = I[key]; _, E = build(key, sx); W = np.zeros((len(V), 3), np.float32); W[:, 0] = 1
    for f, m in E:
        if m in (1, 2):
            near = f(V) < 0.004; W[near] = 0; W[near, m] = 1
    return W

if __name__ == "__main__":
    A = [a for a in sys.argv[1:] if not a.startswith("-")]
    json.dump({k: {"name": v["n"], "slot": v["slot"], "style": v["style"], "materials": [M[m] for m in v["mats"]], "details": v["o"]} for k, v in I.items()},
              open("/home/claude/b3/armour_items.json", "w"), indent=1)
    for key in (A or list(I)):
        it = I[key]; sexes = "mf" if it["slot"] in ("chest", "legs") else "m"
        for sx in sexes:
            p, _ = build(key, sx)
            box = ([-0.4, -0.7, -0.2], [0.4, 0.7, 0.2]) if it["slot"] == "shield" else ([-0.45, -0.02, -0.25], [0.45, 1.95, 0.27])
            V, F = p.mesh(box[0], box[1], 0.003 if it["slot"] in ("head", "shield") else 0.004, block=40)
            np.savez(f"/home/claude/b3/ar_{sx}_{key}_raw.npz", v=V, f=F); print(sx, key, len(F), flush=True)
