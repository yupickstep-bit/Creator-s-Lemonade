"""Batch 3b: clothing, hair and beards made as shells around the body (so they fit it and its shape keys).
A piece = (the body inflated by a thickness) cut to a region, plus its own extra shapes.
Usage: python3 b3_clothes.py [name ...]  -> b3/cl_<sex>_<name>_raw.npz ; then b3_decimate, then keys (this file, --keys)"""
import sys, os, json, numpy as np
sys.path.insert(0, "/home/claude/scripts")
from b3_sdf import Sculpt, _cap, _ell, _box, smin
from b3_body import KEYS, V3, ARM_ANGLE
from b3_mhsdf import body, head_offset
CUR = {"sx": "m"}          # the body being dressed (set by build)
def _J(): return body(CUR["sx"])[1]
def _S(): return body(CUR["sx"])[0]

class Piece:
    """SDF of a garment on a given body: max(body - t, region) then extra adds/cuts.
    hem: a rolled, stitched edge along the region's border (cloth only)"""
    def __init__(s, bodyS, t, region, extra=None, cut=None, bulk=None, hem=0.0):
        s.b, s.t, s.r, s.extra, s.cut, s.bulk, s.hem = bodyS, t, region, extra, cut, bulk, hem
    def eval(s, P, ctr=None, rad=None):
        d = s.b.eval(P, ctr, rad) - s.t
        if s.bulk is not None: d = d - s.bulk(P)
        r = s.r(P)
        if s.hem:
            band = np.clip(1 + r / 0.009, 0, 1) * np.clip(-r / 0.002, 0, 1)        # just inside the edge
            stitch = 0.35 * (np.sin((P[..., 0] + P[..., 2] * 0.7 + P[..., 1] * 0.3) * 900) > 0.2) * np.clip(1 - np.abs(r + 0.0055) / 0.0012, 0, 1)
            d = d - s.hem * (band - stitch)
        d = np.maximum(d, r)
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
    out = None; J = _J()
    for s in ("1", "-1"):
        sh, el, wr = J["shoulder_" + s].astype(np.float32), J["elbow_" + s].astype(np.float32), J["wrist_" + s].astype(np.float32)
        L1 = np.linalg.norm(el - sh); L2 = np.linalg.norm(wr - el); f = frac * (L1 + L2)
        d1 = (el - sh) / L1
        v = _cap(P, sh - d1 * 0.05, sh + d1 * min(f, L1), 0.12, 0.12)
        if f > L1: v = np.minimum(v, _cap(P, el, el + (wr - el) / L2 * (f - L1), 0.1, 0.1))
        out = v if out is None else np.minimum(out, v)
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
def wrinkles(P, k=1.0):
    """soft cloth creases: mostly horizontal, bunching at elbows, waist and knees"""
    x, y, z = P[..., 0], P[..., 1], P[..., 2]
    w = np.sin(y * 170 + np.sin(x * 45) * 2.5 + z * 30) * np.sin(x * 23 + z * 31 + 0.7)
    return (0.0011 * k * w + 0.00015 * k * noise3(P, 260, 3)).astype(np.float32)
def strands(P, k=1.0):
    """hair strands: grooves running from the crown down and back"""
    x, y, z = P[..., 0], P[..., 1], P[..., 2]
    a = np.arctan2(x, z + 0.02)
    return (0.0016 * k * np.abs(np.sin(a * 46 + np.sin(y * 60) * 0.8)) + 0.0006 * k * noise3(P, 300, 7)).astype(np.float32)
def quilt(P):
    return (0.0028 * np.abs(np.sin(P[..., 1] * 95)) * (0.75 + 0.25 * np.abs(np.sin(P[..., 0] * 95))) + wrinkles(P, 0.5)).astype(np.float32)
def leather(P):
    return (0.0005 * noise3(P, 400, 11) + wrinkles(P, 0.45)).astype(np.float32)

def catalogue(sx):
    m = sx == "m"; C = {}; HO = head_offset(sx)
    H = lambda P: P - HO                      # head-relative shapes were placed on the old head
    # tops: close-fitting, a few millimetres of cloth, creases and rolled hems
    C["shirt"] = dict(t=0.0035, bulk=wrinkles, hem=0.0012, region=lambda P: np.maximum(un(np.maximum(ybetween(P, 0.92, 1.5), np.abs(P[..., 0]) - 0.21), arms_to(P, 0.98, sx)), _neck_hole(P)), slots="cloth")
    C["shirt_short"] = dict(t=0.0035, bulk=wrinkles, hem=0.0012, region=lambda P: np.maximum(un(np.maximum(ybetween(P, 0.92, 1.5), np.abs(P[..., 0]) - 0.21), arms_to(P, 0.45, sx)), _neck_hole(P)), slots="cloth")
    C["tunic"] = dict(t=0.005, hem=0.0014, bulk=lambda P: wrinkles(P) + 0.002 * np.sin(np.arctan2(P[..., 2], P[..., 0]) * 9) * np.clip((1.0 - P[..., 1]) * 6, 0, 1),
                      region=lambda P: np.maximum(un(np.maximum(ybetween(P, 0.66, 1.5), np.abs(P[..., 0]) - 0.24), arms_to(P, 0.98, sx)), _neck_hole(P)),
                      extra=lambda P: _skirt(P, 0.98, 0.66, 0.17, 0.22, 0.12), slots="cloth")
    C["tunic_sleeveless"] = dict(t=0.005, hem=0.0014, bulk=wrinkles, region=lambda P: np.maximum(np.maximum(ybetween(P, 0.66, 1.49), np.abs(P[..., 0]) - 0.2), _neck_hole(P)),
                                 extra=lambda P: _skirt(P, 0.98, 0.66, 0.17, 0.22, 0.12), slots="cloth")
    C["jerkin"] = dict(t=0.008, hem=0.0016, bulk=leather, region=lambda P: np.maximum(np.maximum(ybetween(P, 0.86, 1.49), np.abs(P[..., 0]) - 0.2), _neck_hole(P, 0.075)), slots="leather")
    C["gambeson"] = dict(t=0.011, hem=0.0015, region=lambda P: np.maximum(un(np.maximum(ybetween(P, 0.8, 1.5), np.abs(P[..., 0]) - 0.22), arms_to(P, 0.9, sx)), _neck_hole(P, 0.07)),
                         bulk=quilt, slots="cloth")
    C["robe"] = dict(t=0.0065, hem=0.0015, bulk=wrinkles, region=lambda P: np.maximum(un(np.maximum(ybetween(P, 0.05, 1.5), np.abs(P[..., 0]) - 0.3), arms_to(P, 0.96, sx)), _neck_hole(P)),
                     extra=lambda P: _skirt(P, 1.02, 0.05, 0.17, 0.32, 0.16), slots="cloth")
    C["dress"] = dict(t=0.0045, hem=0.0013, bulk=wrinkles, region=lambda P: np.maximum(un(np.maximum(ybetween(P, 0.06, 1.48), np.abs(P[..., 0]) - 0.3), arms_to(P, 0.95, sx)), _neck_hole(P, 0.085)),
                      extra=lambda P: _skirt(P, 1.0, 0.06, 0.15, 0.33, 0.14, folds=14), slots="cloth")
    C["skirt"] = dict(t=0.005, hem=0.0013, bulk=wrinkles, region=lambda P: np.maximum(ybetween(P, 0.07, 1.04), np.abs(P[..., 0]) - 0.3), extra=lambda P: _skirt(P, 1.02, 0.07, 0.15, 0.3, 0.14, folds=12), slots="cloth")
    C["pants"] = dict(t=0.004, hem=0.0012, bulk=wrinkles, region=lambda P: legs_to(P, 0.07), slots="cloth")
    C["breeches"] = dict(t=0.0045, hem=0.0012, bulk=wrinkles, region=lambda P: legs_to(P, 0.44), slots="cloth")
    C["loincloth"] = dict(t=0.004, hem=0.001, bulk=wrinkles, region=lambda P: np.maximum(ybetween(P, 0.78, 0.99), np.abs(P[..., 0]) - 0.2),
                          extra=lambda P: _box(P, V3(0, 0.74, 0.115), V3(0.085, 0.1, 0.003), 0.003), slots="cloth")
    C["boots"] = dict(t=0.007, hem=0.002, bulk=leather, region=lambda P: np.maximum(P[..., 1] - 0.34, -P[..., 1] - 1), slots="leather",
                      extra=lambda P: np.maximum(ybetween(P, -0.01, 0.012), _S().eval(P) - 0.012))       # a sole
    C["shoes"] = dict(t=0.005, hem=0.0015, bulk=leather, region=lambda P: np.maximum(P[..., 1] - 0.09, -P[..., 1] - 1), slots="leather",
                      extra=lambda P: np.maximum(ybetween(P, -0.01, 0.01), _S().eval(P) - 0.009))
    C["gloves"] = dict(t=0.0022, hem=0.0008, region=lambda P: _hands(P, sx, 0.0), slots="leather")
    C["bracers"] = dict(t=0.006, hem=0.0015, bulk=leather, region=lambda P: _forearms(P, sx), slots="leather")
    C["belt"] = dict(t=0.013, region=lambda P: ybetween(P, 0.965, 0.998), extra=lambda P: _box(P, V3(0, 0.981, 0.14), V3(0.02, 0.018, 0.005), 0.002), slots="leather")
    C["apron"] = dict(t=0.009, hem=0.0012, bulk=wrinkles, region=lambda P: np.maximum(np.maximum(ybetween(P, 0.5, 1.3), np.abs(P[..., 0]) - 0.14), 0.04 - P[..., 2]), slots="cloth")
    C["hood"] = dict(t=0.008, hem=0.0015, bulk=wrinkles, region=lambda P: np.maximum(np.maximum(1.43 - P[..., 1], _face_open(P)), np.abs(P[..., 0]) - 0.3),
                     extra=lambda P: _ell(H(P), V3(0, 1.72, -0.07), V3(0.085, 0.085, 0.1)), slots="cloth")
    C["cap"] = dict(t=0.005, hem=0.0012, region=lambda P: np.maximum(1.722 - P[..., 1] + 0.03 * (H(P)[..., 2] < 0), 0 * P[..., 1] - 1), slots="cloth")
    C["cloak"] = dict(t=0.042, hem=0.0015, bulk=wrinkles, region=lambda P: np.maximum(np.maximum(ybetween(P, 0.2, 1.5), 0.03 - (-P[..., 2])), np.abs(P[..., 0]) - 0.3),
                      cut_inner=0.034, extra=lambda P: _ell(P, V3(0, 1.47, 0.0), V3(0.19, 0.025, 0.11)), slots="cloth")
    C["scarf"] = dict(t=0.009, bulk=lambda P: wrinkles(P, 1.6), region=lambda P: ybetween(P, 1.44, 1.53), slots="cloth")
    C["sash"] = dict(t=0.011, bulk=wrinkles, hem=0.001, region=lambda P: np.abs((P[..., 1] - 1.2) - P[..., 0] * 1.3) - 0.04, slots="cloth")
    # gods and saints: a full, flowing floor-length robe with wide sleeves, and long flowing hair
    C["robe_divine"] = dict(t=0.006, hem=0.0015, bulk=lambda P: wrinkles(P, 0.7),
                            region=lambda P: np.maximum(un(np.maximum(ybetween(P, 0.02, 1.5), np.abs(P[..., 0]) - 0.3), arms_to(P, 0.9, sx)), _neck_hole(P, 0.064)),
                            extra=lambda P: un(_skirt(P, 1.08, 0.015, 0.165, 0.36, 0.16, folds=22, amp=0.025), _sleeves(P, sx)), slots="cloth")
    C["hair_flowing"] = dict(t=0.006, bulk=lambda P: strands(P, 1.3), region=lambda P: _scalp(P, 0.012), slots="hair",
                             extra=lambda P: un(_cap(H(P), V3(0, 1.67, -0.07), V3(0, 1.18, -0.095), 0.08, 0.045) - strands(P, 1.8),
                                                *[_cap(H(P), V3(s * 0.072, 1.64, -0.01), V3(s * 0.095, 1.5, 0.0), 0.02, 0.016) - strands(P) for s in (1, -1)],
                                                *[_cap(H(P), V3(s * 0.095, 1.5, 0.0), V3(s * 0.1, 1.3, 0.035), 0.016, 0.006) - strands(P) for s in (1, -1)]))
    # hair (close shells with strands) and beards
    C["hair_short"] = dict(t=0.0045, bulk=strands, region=lambda P: _scalp(P), slots="hair")
    C["hair_cropped"] = dict(t=0.0018, bulk=lambda P: strands(P, 0.4), region=lambda P: _scalp(P), slots="hair")
    C["hair_long"] = dict(t=0.006, bulk=strands, region=lambda P: np.minimum(_scalp(P), np.maximum(np.maximum(ybetween(P, 1.36, 1.7), 0.0 - (-H(P)[..., 2])), np.abs(P[..., 0]) - 0.11)), slots="hair",
                          extra=lambda P: _cap(H(P), V3(0, 1.62, -0.075), V3(0, 1.4, -0.085), 0.058, 0.035) - strands(P))
    C["hair_ponytail"] = dict(t=0.005, bulk=strands, region=lambda P: _scalp(P), extra=lambda P: _cap(H(P), V3(0, 1.66, -0.1), V3(0, 1.43, -0.125), 0.02, 0.01) - strands(P), slots="hair")
    C["hair_bun"] = dict(t=0.005, bulk=strands, region=lambda P: _scalp(P), extra=lambda P: _ell(H(P), V3(0, 1.72, -0.1), V3(0.035, 0.035, 0.03)) - strands(P, 0.7), slots="hair")
    C["hair_braid"] = dict(t=0.005, bulk=strands, region=lambda P: _scalp(P), extra=lambda P: _braid(P), slots="hair")
    C["hair_wild"] = dict(t=0.009, region=lambda P: _scalp(P, 0.012), bulk=lambda P: 0.005 * (noise3(P, 90, 1) + 1) + strands(P), slots="hair")
    C["hair_mohawk"] = dict(t=0.003, bulk=lambda P: strands(P, 0.5), region=lambda P: np.maximum(_scalp(P), np.abs(P[..., 0]) - 0.016), extra=lambda P: _cap(H(P), V3(0, 1.77, 0.03), V3(0, 1.66, -0.1), 0.016, 0.01) - strands(P), slots="hair")
    C["beard_short"] = dict(t=0.004, bulk=lambda P: strands(P, 0.6), region=lambda P: _beard(P, 1.56), slots="hair")
    C["beard_full"] = dict(t=0.008, bulk=strands, region=lambda P: _beard(P, 1.5), extra=lambda P: _ell(H(P), V3(0, 1.535, 0.07), V3(0.04, 0.055, 0.026)) - strands(P), slots="hair")
    C["beard_goatee"] = dict(t=0.005, bulk=lambda P: strands(P, 0.6), region=lambda P: np.maximum(_beard(P, 1.55), np.abs(P[..., 0]) - 0.022), slots="hair")
    C["moustache"] = dict(t=0.004, bulk=lambda P: strands(P, 0.6), region=lambda P: np.maximum(np.maximum(ybetween(H(P), 1.604, 1.618), np.abs(P[..., 0]) - 0.03), 0.06 - H(P)[..., 2]), slots="hair")
    C["beard_braided"] = dict(t=0.005, bulk=lambda P: strands(P, 0.6), region=lambda P: _beard(P, 1.56), extra=lambda P: _cap(H(P), V3(0, 1.565, 0.075), V3(0, 1.45, 0.085), 0.015, 0.008) - strands(P), slots="hair")
    return C

def _neck_hole(P, r=0.068):
    """positive inside the neck opening (above the collar line, close to the neck): max() it into a region to open it"""
    zc = float(_J()["neck"][2])
    return np.minimum(P[..., 1] - 1.465, r + 0.003 - np.hypot(P[..., 0], P[..., 2] - zc))
def _skirt(P, ytop, ybot, rtop, rbot, depth, folds=10, amp=0.05):
    """a flared skirt: elliptic cross-section growing from (rtop, depth) at ytop to (rbot, rbot * .8) at ybot, with folds"""
    # sized from the old sculpt: shrink the top to this body's hips, keep the flare
    rtop2, depth2 = rtop - 0.008, depth - 0.008; rbot = rbot - (rtop - rtop2); zc = 0.016
    rtop, depth = rtop2, depth2
    t = np.clip((ytop - P[..., 1]) / (ytop - ybot), 0, 1)
    ang = np.arctan2(P[..., 2] - zc, P[..., 0]); f = 1 + amp * t * np.sin(ang * folds) + 0.012 * t * np.sin(ang * folds * 2.3 + 1.0)
    rx = (rtop + (rbot - rtop) * t) * f; rz = (depth + (rbot * 0.8 - depth) * t) * f
    d = (np.hypot(P[..., 0] / rx, (P[..., 2] - zc) / rz) - 1) * np.minimum(rx, rz)
    return np.maximum(d, ybetween(P, ybot, ytop))
def _sleeves(P, sx):
    """wide bell sleeves hanging from the elbow"""
    J = _J(); out = None
    for k in ("1", "-1"):
        el, wr = J["elbow_" + k].astype(np.float32), J["wrist_" + k].astype(np.float32)
        v = _cap(P, el, wr + (wr - el) * 0.05 + V3(0, -0.04, 0), 0.05, 0.085); out = v if out is None else np.minimum(out, v)
    return out
def _hands(P, sx, pad):
    out = None
    for s in (1, -1):
        J = _J(); k = "1" if s > 0 else "-1"; el, wr = J["elbow_" + k].astype(np.float32), J["wrist_" + k].astype(np.float32); d = (wr - el) / np.linalg.norm(wr - el)
        v = _cap(P, wr - d * 0.04, wr + d * 0.25, 0.1, 0.1); out = v if out is None else np.minimum(out, v)
    return out
def _forearms(P, sx):
    out = None
    for s in (1, -1):
        J = _J(); k = "1" if s > 0 else "-1"; el, wr = J["elbow_" + k].astype(np.float32), J["wrist_" + k].astype(np.float32)
        v = _cap(P, el + (wr - el) * 0.3, wr - (wr - el) * 0.02, 0.07, 0.07); out = v if out is None else np.minimum(out, v)
    return out
def _scalp(P, low=0.0):
    """the hair line, read from the body: scalp vertices (ears left bare); low > 0 reaches a little further"""
    return _S().scalp(P, grow=low)
def _beard(P, ybot):
    """beard and sideburns from the body's beard area, cut at ybot (old sculpt heights); the lips stay bare"""
    S = _S()
    if S.beard is None: return np.full(P.shape[:-1], 1.0, np.float32)
    return np.maximum(S.beard(P), (ybot + head_offset(CUR["sx"])[1]) - P[..., 1])
def _face_open(P):
    """positive inside the face opening of a hood"""
    P = P - head_offset(CUR["sx"])
    return np.minimum(0.088 - np.hypot(P[..., 0] * 1.1, (P[..., 1] - 1.63) * 0.85), P[..., 2])
def _braid(P):
    P = P - head_offset(CUR["sx"])
    t = np.clip((1.62 - P[..., 1]) / 0.3, 0, 1); c = V3(0, 0, 0)
    x = 0.008 * np.sin(t * 30); z = -0.1 - 0.02 * t
    return np.hypot(P[..., 0] - x, P[..., 2] - z) - (0.022 - 0.01 * t) + np.maximum(0, np.abs(P[..., 1] - 1.47) - 0.15)

def build(sx, name, spec, v=None):
    CUR["sx"] = sx
    S, J = body(sx, v)
    reg = spec["region"]
    if spec.get("cut_inner"):          # cloaks: a sheet, not a solid
        inner = spec["cut_inner"]; Sb = S
        p = Piece(S, spec["t"], reg, spec.get("extra"), cut=lambda P: Sb.eval(P) - inner, bulk=spec.get("bulk"), hem=spec.get("hem", 0.0))
    else:
        p = Piece(S, spec["t"], reg, spec.get("extra"), bulk=spec.get("bulk"), hem=spec.get("hem", 0.0))
    return p

if __name__ == "__main__":
    A = [a for a in sys.argv[1:] if not a.startswith("-")]
    for sx in os.environ.get("SEXES", "mf"):
        C = catalogue(sx)
        for nm in (A or list(C)):
            if nm not in C: continue
            if sx == "f" and nm.startswith(("beard", "moustache")): continue
            p = build(sx, nm, C[nm]); hi = 1.82 if not nm.startswith("hair") else 1.82
            wide = nm in ("robe", "dress", "skirt", "robe_divine", "cloak")       # flared hems reach well forward and back
            V, F = p.mesh([-0.7, -0.02, -0.4 if wide else -0.2], [0.7, 1.84, 0.42 if wide else 0.24], 0.002 if nm.startswith(("hair", "beard", "moust", "gloves")) else 0.0028, block=40)
            np.savez(f"/home/claude/b3/cl_{sx}_{nm}_raw.npz", v=V, f=F); print(sx, nm, len(F), flush=True)
