"""Batch 3b: clothing, hair and beards made as shells around the body (so they fit it and its shape keys).
A piece = (the body inflated by a thickness) cut to a region, plus its own extra shapes.
Usage: python3 b3_clothes.py [name ...]  -> b3/cl_<sex>_<name>_raw.npz ; then b3_decimate, then keys (this file, --keys)"""
import sys, json, numpy as np
sys.path.insert(0, "/home/claude/scripts")
from b3_sdf import Sculpt, _cap, _ell, _box, smin
from b3_body import body, KEYS, V3, ARM_ANGLE

class Piece:
    """SDF of a garment on a given body: max(body - t, region) then extra adds/cuts"""
    def __init__(s, bodyS, t, region, extra=None, cut=None, bulk=None):
        s.b, s.t, s.r, s.extra, s.cut, s.bulk = bodyS, t, region, extra, cut, bulk
    def eval(s, P, ctr=None, rad=None):
        d = s.b.eval(P, ctr, rad) - s.t
        if s.bulk is not None: d = d - s.bulk(P)
        d = np.maximum(d, s.r(P))
        if s.extra is not None: d = smin(d, s.extra(P), 0.02)
        if s.cut is not None: d = np.maximum(d, -s.cut(P))
        return d
    mesh = Sculpt.mesh
    project = Sculpt.project

def ybetween(P, y0, y1, soft=0.0):
    return np.maximum(y0 - P[..., 1], P[..., 1] - y1)
def un(*ds): return np.minimum.reduce(ds)
def arms_to(P, frac, sx="m"):
    """region of the arms from the shoulder to a fraction of the way to the wrist (1 = wrist)"""
    out = None; sh = 0.185 if sx == "m" else 0.155
    for s in (1, -1):
        shj = V3(sh * s, 1.445, -0.01); d = V3(np.sin(ARM_ANGLE) * s, -np.cos(ARM_ANGLE), 0.02); d /= np.linalg.norm(d)
        e = shj + d * 0.55 * frac
        v = _cap(P, shj - d * 0.05, e, 0.12, 0.12); out = v if out is None else np.minimum(out, v)
    return out
def legs_to(P, y_end):
    return np.maximum(np.maximum(P[..., 1] - 0.99, y_end - P[..., 1]), np.abs(P[..., 0]) - 0.25)
def head_region(P, y0=1.6, front_open=True):
    r = np.maximum(1.5 - P[..., 1], -1 + 0 * P[..., 1])
    return r

def noise3(P, f, seed=0):
    x, y, z = P[..., 0] * f, P[..., 1] * f, P[..., 2] * f
    return (np.sin(x * 1.7 + seed) * np.sin(y * 1.3 + 2 * seed) * np.sin(z * 1.9 + 3 * seed) + 0.5 * np.sin(x * 3.1 + y * 2.3 + seed * 5)).astype(np.float32)

# ---------------- the catalogue ----------------
def catalogue(sx):
    m = sx == "m"; C = {}
    torso = lambda P, y0, y1: np.maximum(ybetween(P, y0, y1), np.abs(P[..., 0]) - 0.32)
    no_hands = lambda P: P[..., 1] - 0.0     # placeholder
    # shirt: torso to the hips, sleeves to the wrist; tunic: to mid-thigh; both loose
    C["shirt"] = dict(t=0.006, region=lambda P: np.maximum(un(np.maximum(ybetween(P, 0.92, 1.5), np.abs(P[..., 0]) - 0.21), arms_to(P, 0.98, sx)), _neck_hole(P)), slots="cloth")
    C["shirt_short"] = dict(t=0.006, region=lambda P: np.maximum(un(np.maximum(ybetween(P, 0.92, 1.5), np.abs(P[..., 0]) - 0.21), arms_to(P, 0.45, sx)), _neck_hole(P)), slots="cloth")
    C["tunic"] = dict(t=0.009, bulk=lambda P: 0.003 * np.sin(np.arctan2(P[..., 2], P[..., 0]) * 9) * np.clip((1.0 - P[..., 1]) * 6, 0, 1), region=lambda P: np.maximum(un(np.maximum(ybetween(P, 0.66, 1.5), np.abs(P[..., 0]) - 0.24), arms_to(P, 0.98, sx)), _neck_hole(P)),
                      extra=lambda P: _skirt(P, 0.98, 0.66, 0.17, 0.22, 0.12), slots="cloth")
    C["tunic_sleeveless"] = dict(t=0.009, region=lambda P: np.maximum(np.maximum(ybetween(P, 0.66, 1.49), np.abs(P[..., 0]) - 0.2), _neck_hole(P)),
                                 extra=lambda P: _skirt(P, 0.98, 0.66, 0.17, 0.22, 0.12), slots="cloth")
    C["jerkin"] = dict(t=0.014, region=lambda P: np.maximum(np.maximum(ybetween(P, 0.86, 1.49), np.abs(P[..., 0]) - 0.2), _neck_hole(P, 0.075)), slots="leather")
    C["gambeson"] = dict(t=0.022, region=lambda P: np.maximum(un(np.maximum(ybetween(P, 0.8, 1.5), np.abs(P[..., 0]) - 0.22), arms_to(P, 0.9, sx)), _neck_hole(P, 0.07)),
                         bulk=lambda P: 0.004 * np.abs(np.sin(P[..., 1] * 90)), slots="cloth")      # quilted ribs
    C["robe"] = dict(t=0.012, region=lambda P: np.maximum(un(np.maximum(ybetween(P, 0.05, 1.5), np.abs(P[..., 0]) - 0.3), arms_to(P, 0.96, sx)), _neck_hole(P)),
                     extra=lambda P: _skirt(P, 1.02, 0.05, 0.17, 0.34, 0.16), slots="cloth")
    C["dress"] = dict(t=0.007, region=lambda P: np.maximum(un(np.maximum(ybetween(P, 0.06, 1.48), np.abs(P[..., 0]) - 0.3), arms_to(P, 0.95, sx)), _neck_hole(P, 0.085)),
                      extra=lambda P: _skirt(P, 1.0, 0.06, 0.15, 0.36, 0.14, folds=14), slots="cloth")
    C["skirt"] = dict(t=0.008, region=lambda P: np.maximum(ybetween(P, 0.07, 1.04), np.abs(P[..., 0]) - 0.3), extra=lambda P: _skirt(P, 1.02, 0.07, 0.15, 0.32, 0.14, folds=12), slots="cloth")
    C["pants"] = dict(t=0.007, region=lambda P: legs_to(P, 0.07), slots="cloth")
    C["breeches"] = dict(t=0.008, region=lambda P: legs_to(P, 0.44), slots="cloth")
    C["loincloth"] = dict(t=0.005, region=lambda P: np.maximum(ybetween(P, 0.78, 0.99), np.abs(P[..., 0]) - 0.2),
                          extra=lambda P: _box(P, V3(0, 0.74, 0.09), V3(0.09, 0.1, 0.004), 0.003), slots="cloth")
    C["boots"] = dict(t=0.009, region=lambda P: np.maximum(P[..., 1] - 0.34, -P[..., 1] - 1), slots="leather")
    C["shoes"] = dict(t=0.006, region=lambda P: np.maximum(P[..., 1] - 0.09, -P[..., 1] - 1), slots="leather")
    C["gloves"] = dict(t=0.003, region=lambda P: _hands(P, sx, 0.0), slots="leather")
    C["bracers"] = dict(t=0.01, region=lambda P: _forearms(P, sx), slots="leather")
    C["belt"] = dict(t=0.018, region=lambda P: ybetween(P, 0.96, 1.01), extra=lambda P: _box(P, V3(0, 0.985, 0.1), V3(0.022, 0.02, 0.008), 0.003), slots="leather")
    C["apron"] = dict(t=0.016, region=lambda P: np.maximum(np.maximum(ybetween(P, 0.5, 1.3), np.abs(P[..., 0]) - 0.15), 0.02 - P[..., 2]), slots="cloth")
    C["hood"] = dict(t=0.012, region=lambda P: np.maximum(np.maximum(1.43 - P[..., 1], _face_open(P)), np.abs(P[..., 0]) - 0.3),
                     extra=lambda P: _ell(P, V3(0, 1.72, -0.06), V3(0.1, 0.1, 0.12)), slots="cloth")
    C["cap"] = dict(t=0.006, region=lambda P: np.maximum(1.71 - P[..., 1] + 0.03 * (P[..., 2] < 0), 0 * P[..., 1] - 1), slots="cloth")
    C["cloak"] = dict(t=0.06, region=lambda P: np.maximum(np.maximum(ybetween(P, 0.2, 1.5), 0.03 - (-P[..., 2])), np.abs(P[..., 0]) - 0.32),
                      cut_inner=0.048, extra=lambda P: _ell(P, V3(0, 1.47, -0.02), V3(0.2, 0.03, 0.12)), slots="cloth")
    C["scarf"] = dict(t=0.012, region=lambda P: ybetween(P, 1.44, 1.53), slots="cloth")
    C["sash"] = dict(t=0.018, region=lambda P: np.abs((P[..., 1] - 1.2) - P[..., 0] * 1.3) - 0.04, slots="cloth")
    # hair (shells over the scalp, longer styles add volume) and beards
    C["hair_short"] = dict(t=0.007, region=lambda P: _scalp(P), slots="hair")
    C["hair_cropped"] = dict(t=0.003, region=lambda P: _scalp(P), slots="hair")
    C["hair_long"] = dict(t=0.012, region=lambda P: np.minimum(_scalp(P), np.maximum(np.maximum(ybetween(P, 1.36, 1.7), 0.0 - (-P[..., 2])), np.abs(P[..., 0]) - 0.12)), slots="hair",
                          extra=lambda P: _cap(P, V3(0, 1.62, -0.07), V3(0, 1.4, -0.09), 0.07, 0.05))
    C["hair_ponytail"] = dict(t=0.008, region=lambda P: _scalp(P), extra=lambda P: _cap(P, V3(0, 1.66, -0.1), V3(0, 1.43, -0.13), 0.025, 0.012), slots="hair")
    C["hair_bun"] = dict(t=0.008, region=lambda P: _scalp(P), extra=lambda P: _ell(P, V3(0, 1.72, -0.095), V3(0.04, 0.04, 0.035)), slots="hair")
    C["hair_braid"] = dict(t=0.008, region=lambda P: _scalp(P), extra=lambda P: _braid(P), slots="hair")
    C["hair_wild"] = dict(t=0.016, region=lambda P: _scalp(P, 0.03), bulk=lambda P: 0.008 * (noise3(P, 90, 1) + 1), slots="hair")
    C["hair_mohawk"] = dict(t=0.004, region=lambda P: np.maximum(_scalp(P), np.abs(P[..., 0]) - 0.018), extra=lambda P: _cap(P, V3(0, 1.77, 0.03), V3(0, 1.65, -0.1), 0.02, 0.012), slots="hair")
    C["beard_short"] = dict(t=0.006, region=lambda P: _beard(P, 1.56), slots="hair")
    C["beard_full"] = dict(t=0.012, region=lambda P: _beard(P, 1.5), extra=lambda P: _ell(P, V3(0, 1.53, 0.075), V3(0.045, 0.06, 0.03)), slots="hair")
    C["beard_goatee"] = dict(t=0.007, region=lambda P: np.maximum(_beard(P, 1.55), np.abs(P[..., 0]) - 0.022), slots="hair")
    C["moustache"] = dict(t=0.005, region=lambda P: np.maximum(np.maximum(ybetween(P, 1.604, 1.618), np.abs(P[..., 0]) - 0.03), 0.07 - P[..., 2]), slots="hair")
    C["beard_braided"] = dict(t=0.008, region=lambda P: _beard(P, 1.56), extra=lambda P: _cap(P, V3(0, 1.565, 0.08), V3(0, 1.44, 0.09), 0.018, 0.01), slots="hair")
    return C

def _neck_hole(P, r=0.068):
    """positive inside the neck opening (above the collar line, close to the neck): max() it into a region to open it"""
    return np.minimum(P[..., 1] - 1.465, r + 0.007 - np.hypot(P[..., 0], P[..., 2] - 0.005))
def _skirt(P, ytop, ybot, rtop, rbot, depth, folds=10):
    """a flared skirt: elliptic cross-section growing from (rtop, depth) at ytop to (rbot, rbot * .8) at ybot, with folds"""
    t = np.clip((ytop - P[..., 1]) / (ytop - ybot), 0, 1)
    ang = np.arctan2(P[..., 2], P[..., 0]); f = 1 + 0.05 * t * np.sin(ang * folds)
    rx = (rtop + (rbot - rtop) * t) * f; rz = (depth + (rbot * 0.8 - depth) * t) * f
    d = (np.hypot(P[..., 0] / rx, (P[..., 2] + 0.005) / rz) - 1) * np.minimum(rx, rz)
    return np.maximum(d, ybetween(P, ybot, ytop))
def _hands(P, sx, pad):
    out = None
    for s in (1, -1):
        sh = 0.185 if sx == "m" else 0.155; shj = V3(sh * s, 1.445, -0.01); d = V3(np.sin(ARM_ANGLE) * s, -np.cos(ARM_ANGLE), 0.02); d /= np.linalg.norm(d)
        wr = shj + d * 0.55 + V3(0, 0, 0.02); v = _cap(P, wr - d * 0.04, wr + d * 0.25, 0.1, 0.1); out = v if out is None else np.minimum(out, v)
    return out
def _forearms(P, sx):
    out = None
    for s in (1, -1):
        sh = 0.185 if sx == "m" else 0.155; shj = V3(sh * s, 1.445, -0.01); d = V3(np.sin(ARM_ANGLE) * s, -np.cos(ARM_ANGLE), 0.02); d /= np.linalg.norm(d)
        a = shj + d * 0.38; b = shj + d * 0.54; v = _cap(P, a, b, 0.07, 0.07); out = v if out is None else np.minimum(out, v)
    return out
def _scalp(P, low=0.0):
    """the hair line: above the brow at the front, down past the temples, to the nape at the back; ears left bare"""
    th = np.abs(np.arctan2(P[..., 0], P[..., 2]))
    def ss(a, b, x): t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
    h = 1.735 - 0.07 * ss(0.5, 1.3, th) - 0.075 * ss(1.9, 2.7, th) - low
    r = h - P[..., 1]
    for s in (1, -1):
        ear = 0.024 - np.hypot(np.hypot(P[..., 0] - s * 0.083, P[..., 1] - 1.645), P[..., 2] + 0.01)
        r = np.maximum(r, ear)
    return r
def _beard(P, ybot):
    """a rounded beard over the jaw, chin and upper lip, longer down the chin; the lips stay bare"""
    yc = (1.632 + ybot) / 2; ry = (1.632 - ybot) / 2
    r = (np.hypot(P[..., 0] / 0.074, (P[..., 1] - yc) / ry) - 1) * 0.04
    r = np.maximum(r, 0.012 - P[..., 2])
    lips = np.minimum(0.022 - np.hypot(P[..., 0] * 0.9, (P[..., 1] - 1.599) * 1.7), P[..., 2] - 0.06)
    return np.maximum(r, lips)
def _face_open(P):
    """positive inside the face opening of a hood"""
    return np.minimum(0.088 - np.hypot(P[..., 0] * 1.1, (P[..., 1] - 1.63) * 0.85), P[..., 2])
def _braid(P):
    t = np.clip((1.62 - P[..., 1]) / 0.3, 0, 1); c = V3(0, 0, 0)
    x = 0.008 * np.sin(t * 30); z = -0.1 - 0.02 * t
    return np.hypot(P[..., 0] - x, P[..., 2] - z) - (0.022 - 0.01 * t) + np.maximum(0, np.abs(P[..., 1] - 1.47) - 0.15)

def build(sx, name, spec, v=None):
    S, J = body(sx, v)
    reg = spec["region"]
    if spec.get("cut_inner"):          # cloaks: a sheet, not a solid
        inner = spec["cut_inner"]; Sb = S
        p = Piece(S, spec["t"], reg, spec.get("extra"), cut=lambda P: Sb.eval(P) - inner, bulk=spec.get("bulk"))
    else:
        p = Piece(S, spec["t"], reg, spec.get("extra"), bulk=spec.get("bulk"))
    return p

if __name__ == "__main__":
    A = [a for a in sys.argv[1:] if not a.startswith("-")]
    for sx in "mf":
        C = catalogue(sx)
        for nm in (A or list(C)):
            if nm not in C: continue
            if sx == "f" and nm.startswith(("beard", "moustache")): continue
            p = build(sx, nm, C[nm]); hi = 1.82 if not nm.startswith("hair") else 1.82
            V, F = p.mesh([-0.7, -0.02, -0.2], [0.7, 1.84, 0.24], 0.0025 if nm.startswith(("hair", "beard", "moust", "gloves")) else 0.0035, block=40)
            np.savez(f"/home/claude/b3/cl_{sx}_{nm}_raw.npz", v=V, f=F); print(sx, nm, len(F), flush=True)
