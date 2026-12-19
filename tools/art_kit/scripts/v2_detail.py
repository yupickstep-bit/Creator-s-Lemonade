"""Creatures v2: procedural surface detail and paint, shared by all creature types (numpy, no Blender).
detail(P, N, kind, masks) -> displacement along the normal (metres)
paint(P, N, disp, curv, kind, masks) -> albedo RGB (0..1, sRGB) and roughness
P, N: (n, 3) points and normals in metres at rest; masks: dict of 0..1 arrays (regions)."""
import numpy as np

def _hash(ix, iy, iz, seed):
    h = (ix * 73856093) ^ (iy * 19349663) ^ (iz * 83492791) ^ (seed * 2654435761)
    h = (h ^ (h >> 13)) * 1274126177
    return ((h ^ (h >> 16)) & 0xFFFFFF).astype(np.float32) / float(0xFFFFFF)

CH = 150000
def _chunked(fn):
    def w(P, *a, **k):
        if len(P) <= CH: return fn(P, *a, **k)
        outs = [fn(P[i:i + CH], *a, **k) for i in range(0, len(P), CH)]
        if isinstance(outs[0], tuple): return tuple(np.concatenate([o[j] for o in outs]) for j in range(len(outs[0])))
        return np.concatenate(outs)
    return w

@_chunked
def vnoise(P, freq, seed=0):
    """smooth 3D value noise, -1..1"""
    Q = P * freq; I = np.floor(Q).astype(np.int64); F = Q - I; F = F * F * (3 - 2 * F)
    out = 0
    for dx in (0, 1):
        for dy in (0, 1):
            for dz in (0, 1):
                w = (F[:, 0] if dx else 1 - F[:, 0]) * (F[:, 1] if dy else 1 - F[:, 1]) * (F[:, 2] if dz else 1 - F[:, 2])
                out = out + w * _hash(I[:, 0] + dx, I[:, 1] + dy, I[:, 2] + dz, seed)
    return out * 2 - 1

def fbm(P, freq, octaves=4, seed=0, gain=0.5):
    a, s, f = 1.0, 0, freq
    for o in range(octaves): s = s + a * vnoise(P, f, seed + o * 17); a *= gain; f *= 2.03
    return s

def ridged(P, freq, octaves=3, seed=0):
    a, s, f = 1.0, 0, freq
    for o in range(octaves): s = s + a * (1 - np.abs(vnoise(P, f, seed + o * 31))) ** 3; a *= 0.5; f *= 2.1
    return s

def cells(P, freq, seed=0):
    return _cells(P, freq, seed)

@_chunked
def _cells(P, freq, seed=0):
    """distance to the nearest jittered feature point (Worley F1), in cell units 0..~1; and F2-F1 (edges)"""
    Q = P * freq; I = np.floor(Q).astype(np.int64)
    d1 = np.full(len(P), 9.0, np.float32); d2 = np.full(len(P), 9.0, np.float32)
    for dx in (-1, 0, 1):
        for dy in (-1, 0, 1):
            for dz in (-1, 0, 1):
                C = I + [dx, dy, dz]
                J = np.stack([_hash(C[:, 0], C[:, 1], C[:, 2], seed + k) for k in range(3)], 1)
                d = np.linalg.norm(Q - (C + J), axis=1)
                d2 = np.where(d < d1, d1, np.minimum(d2, d)); d1 = np.minimum(d1, d)
    return d1, d2 - d1

# per-kind recipes: amplitudes in metres for a 1.8 m creature (scaled by size)
KINDS = {
 "goblin": dict(wrinkle=0.0032, wfreq=50, pores=0.0005, warts=0.004, wart_freq=22, wart_amt=0.17, veins=0.0018, scales=0.0,
                base=(0.25, 0.33, 0.14), mottle=(0.34, 0.27, 0.12), cavity=(0.07, 0.07, 0.03), flush=(0.48, 0.24, 0.16), nail=(0.16, 0.13, 0.08), rough=0.6),
 "orc":    dict(wrinkle=0.0024, wfreq=40, pores=0.0005, warts=0.0, veins=0.0022, scars=0.004, scales=0.0,
                base=(0.25, 0.31, 0.19), mottle=(0.2, 0.22, 0.15), cavity=(0.08, 0.09, 0.06), flush=(0.36, 0.24, 0.18), nail=(0.14, 0.12, 0.1), rough=0.55),
 "gnome":  dict(wrinkle=0.0028, wfreq=48, pores=0.0004, warts=0.0015, wart_freq=20, wart_amt=0.12,
                base=(0.62, 0.45, 0.36), mottle=(0.66, 0.4, 0.32), cavity=(0.25, 0.14, 0.1), flush=(0.72, 0.36, 0.3), nail=(0.4, 0.33, 0.25), rough=0.6),
 "ogre":   dict(wrinkle=0.0026, wfreq=34, pores=0.0006, warts=0.003, wart_freq=12, wart_amt=0.18, veins=0.0018,
                base=(0.48, 0.38, 0.28), mottle=(0.42, 0.33, 0.26), cavity=(0.16, 0.11, 0.08), flush=(0.55, 0.3, 0.24), nail=(0.22, 0.18, 0.12), rough=0.62),
 "imp":    dict(wrinkle=0.0018, wfreq=50, pores=0.0003, warts=0.0, veins=0.0016,
                base=(0.45, 0.12, 0.08), mottle=(0.32, 0.08, 0.06), cavity=(0.1, 0.03, 0.02), flush=(0.6, 0.2, 0.1), nail=(0.06, 0.04, 0.03), rough=0.5),
 "troll":  dict(wrinkle=0.0042, wfreq=26, pores=0.0008, warts=0.006, wart_freq=14, wart_amt=0.22, veins=0.0, scars=0.0, scales=0.0, lichen=1.0,
                base=(0.33, 0.35, 0.3), mottle=(0.24, 0.27, 0.19), cavity=(0.1, 0.11, 0.09), flush=(0.38, 0.3, 0.26), nail=(0.18, 0.15, 0.11), rough=0.75),
}

def detail(P, N, kind, masks, size=1.8):
    K = KINDS[kind]; s = size / 1.8
    d = np.zeros(len(P), np.float32)
    # wrinkles: thin ridged folds, stronger on the face, joints and belly
    fold = masks.get("folds", np.ones(len(P), np.float32))
    # fine skin creases everywhere, deep folds on the face and joints
    d -= K["wrinkle"] * s * (ridged(P / s * [1.0, 2.2, 1.0], K["wfreq"] * 1.6, 2, 1) - 0.3) * (0.18 + 0.9 * fold)
    # broad muscle/fat undulation (gentle)
    d += 0.0015 * s * fbm(P / s, 5, 2, 2)
    # pores
    d -= K["pores"] * s * (vnoise(P / s, 900, 3) > 0.55)
    if K.get("warts"):
        f1, _ = cells(P / s, K["wart_freq"], 4); bump = np.clip(1 - f1 / K["wart_amt"], 0, 1) ** 2
        d += K["warts"] * s * bump * np.clip(fbm(P / s, 2.5, 2, 9) * 2.0 - 0.2, 0, 1)
    if K.get("veins"):
        v = ridged(P / s, 9, 2, 5); d += K["veins"] * s * np.clip((v - 0.9) * 10, 0, 1) * masks.get("limbs", 1) * np.clip(fbm(P / s, 3, 1, 6) + 0.2, 0, 1)
    if K.get("scars"):
        sc = np.abs(vnoise(P / s * [1, 0.25, 1], 7, 11)); d -= K["scars"] * s * np.clip(1 - sc * 14, 0, 1) * (fbm(P / s, 2, 1, 12) > 0.3)
    return d

def paint(P, N, disp, curv, kind, masks, size=1.8):
    K = KINDS[kind]; s = size / 1.8
    base = np.array(K["base"]); mot = np.array(K["mottle"]); cav = np.array(K["cavity"]); fl = np.array(K["flush"])
    m = 0.5 + 0.5 * fbm(P / s, 4, 4, 21)
    C = base * (1 - m[:, None] * 0.6) + mot * (m[:, None] * 0.6)
    # blotches
    b = np.clip(fbm(P / s, 11, 3, 22) * 2.0 - 0.3, 0, 1)
    C = C * (1 - 0.35 * b[:, None]) + mot * 0.8 * 0.35 * b[:, None]
    # flush on nose, ears, lips, knuckles; darker nails
    f = np.clip(masks.get("nose", 0) * 0.9 + masks.get("ears", 0) * 0.6 + masks.get("lips", 0) * 0.8 + masks.get("knuckles", 0) * 0.5, 0, 1)
    C = C * (1 - f[:, None] * 0.6) + fl * f[:, None] * 0.6
    nails = np.clip(masks.get("fingers_tip", 0) + masks.get("toes_tip", 0), 0, 1) ** 4
    C = C * (1 - nails[:, None]) + np.array(K["nail"]) * nails[:, None]
    # cavities darker, ridges lighter (painterly)
    c = np.clip(curv, -1, 1)
    C = C * (1 + 0.35 * np.clip(c, 0, 1)[:, None]) * (1 - 0.0 * np.clip(-c, 0, 1)[:, None]) * 1.0
    C = C * (1 - np.clip(-c, 0, 1)[:, None] * 0.55) + cav * np.clip(-c, 0, 1)[:, None] * 0.55
    # grime towards the feet and on the hands
    g = np.clip((0.35 * size - P[:, 1]) / (0.35 * size), 0, 1) ** 1.5 * (0.6 + 0.4 * fbm(P / s, 9, 2, 23))
    C = C * (1 - 0.45 * g[:, None]) + np.array([0.12, 0.1, 0.07]) * 0.45 * g[:, None]
    if K.get("lichen"):
        l = np.clip(fbm(P / s, 7, 3, 24) * 2.5 - 0.9, 0, 1) * (N[:, 1] > -0.2)
        C = C * (1 - 0.5 * l[:, None]) + np.array([0.32, 0.36, 0.18]) * 0.5 * l[:, None]
    R = np.clip(K["rough"] + 0.15 * fbm(P / s, 13, 2, 25) - 0.25 * masks.get("lips", 0) - 0.2 * nails, 0.25, 0.95)
    return np.clip(C, 0, 1), R
