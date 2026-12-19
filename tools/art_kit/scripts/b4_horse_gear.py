"""mount_horse gear, fitted to the horse SDF and skinned to the MountQuad rig in b4_horse_dress (Blender):
tack (saddle with blanket, girth, stirrups; bridle with reins) and Varrowmark barding (chanfron, crinet, peytral,
flanchards, crupper). Vertex colour: R main, G secondary, B trim (like the people armour)."""
import sys, numpy as np
sys.path.insert(0, "/home/claude/scripts")
from b3_sdf import Sculpt, _cap, _ell, _box, smin
import b4_horse_mesh as H
S, J, V3 = H.sculpt()
def body(P): return S.eval(P)
class Gear:
    def __init__(s, t, region, extra=None, cut=None): s.t, s.r, s.extra, s.cut = t, region, extra, cut
    def eval(s, P, ctr=None, rad=None):
        d = np.maximum(S.eval(P, ctr, rad) - s.t, s.r(P))
        if s.extra is not None: d = smin(d, s.extra(P), 0.01)
        if s.cut is not None: d = np.maximum(d, -s.cut(P))
        return d
    mesh = Sculpt.mesh
def slab(P, y0, y1): return np.maximum(y0 - P[..., 1], P[..., 1] - y1)
def zrange(P, z0, z1): return np.maximum(z0 - P[..., 2], P[..., 2] - z1)
PIECES = {}
# saddle: a blanket on the back, the seat with cantle and pommel, a girth strap, stirrup leathers and irons (main leather, G cloth, B iron)
blanket = lambda P: np.maximum(np.maximum(zrange(P, -0.05, 0.55), 1.2 - P[..., 1]), np.abs(P[..., 0]) - 0.34)
seat = lambda P: np.maximum(np.maximum(zrange(P, 0.02, 0.48), 1.45 - P[..., 1]), np.abs(P[..., 0]) - 0.2)
girth = lambda P: np.maximum(np.abs(P[..., 2] - 0.42) - 0.035, -1 + 0 * P[..., 0])
def saddle_extra(P):
    v = _ell(P, V3(0, 1.66, 0.04), V3(0.13, 0.07, 0.05))                          # cantle
    v = np.minimum(v, _ell(P, V3(0, 1.67, 0.44), V3(0.1, 0.07, 0.05)))            # pommel
    for s in (1, -1):
        v = np.minimum(v, _cap(P, V3(0.24 * s, 1.5, 0.26), V3(0.27 * s, 1.05, 0.27), 0.012, 0.012))       # leathers
        v = np.minimum(v, np.maximum(np.abs(_ell(P, V3(0.28 * s, 0.99, 0.27), V3(0.012, 0.05, 0.055))) - 0.006, -1 + 0 * P[..., 0]))  # irons
    return v
PIECES["tack_saddle"] = dict(parts=[(Gear(0.012, blanket), 1), (Gear(0.035, seat, saddle_extra), 0), (Gear(0.006, girth), 0)],
                             paint=[(lambda P: _ell(P, V3(0.28, 0.99, 0.27), V3(0.03, 0.07, 0.08)), 2), (lambda P: _ell(P, V3(-0.28, 0.99, 0.27), V3(0.03, 0.07, 0.08)), 2)])
# bridle: headstall straps, noseband, browband, bit rings and reins to the withers
def bridle_region(P):
    q = P - V3(0, 1.75, 1.17)
    strap1 = np.abs((q[..., 2]) * 0.9 + q[..., 1] * 0.45) - 0.012          # cheek piece running down the face
    nose = np.abs(np.hypot(P[..., 0], (P[..., 2] - 1.3)) - 0.0) * 0 + np.abs(P[..., 1] - 1.68 + (P[..., 2] - 1.25) * 0.6) - 0.014
    brow = np.abs(P[..., 2] - 1.02 - (P[..., 1] - 2.0) * 0.3) - 0.012
    return np.maximum(np.minimum(np.minimum(strap1, nose), brow), np.maximum(1.5 - P[..., 1], P[..., 2] - 1.45))
def reins(P):
    v = None
    for s in (1, -1):
        r = _cap(P, V3(0.07 * s, 1.63, 1.3), V3(0.17 * s, 1.55, 0.6), 0.008, 0.008); v = r if v is None else np.minimum(v, r)
        v = np.minimum(v, np.abs(np.hypot(P[..., 1] - 1.62, P[..., 2] - 1.31) - 0.025) - 0.004 + np.abs(P[..., 0] - 0.075 * s))   # bit rings
    return v
PIECES["tack_bridle"] = dict(parts=[(Gear(0.008, bridle_region, reins), 0)],
                             paint=[(lambda P: np.minimum(_ell(P, V3(0.075, 1.62, 1.31), V3(0.02, 0.04, 0.04)), _ell(P, V3(-0.075, 1.62, 1.31), V3(0.02, 0.04, 0.04))), 2)])
def trunk(P):   # near the trunk only (keeps plates and cloth off the legs)
    v = _ell(P, V3(0, 1.25, 0.0), V3(0.32, 0.38, 0.62))
    v = np.minimum(v, _ell(P, V3(0, 1.3, 0.52), V3(0.28, 0.37, 0.33))); v = np.minimum(v, _ell(P, V3(0, 1.35, -0.6), V3(0.34, 0.33, 0.37)))
    return v - 0.07
# Varrowmark barding: blackened iron plates over red cloth (main iron, G red cloth caparison, B brass trim)
chanfron = lambda P: np.maximum(np.maximum(1.0 - P[..., 2], 1.62 - P[..., 1] + (P[..., 2] - 1.0) * 0.6), np.abs(P[..., 0]) - 0.1)
crinet = lambda P: np.maximum(np.maximum(zrange(P, 0.62, 1.0), 1.62 - P[..., 1] + (P[..., 2] - 0.62) * 0.4), np.abs(P[..., 0]) - 0.15)
peytral = lambda P: np.maximum(np.maximum(0.55 - P[..., 2], slab(P, 0.95, 1.55)), trunk(P))
flank = lambda P: np.maximum(np.maximum(zrange(P, -0.25, 0.5), slab(P, 0.9, 1.35)), np.maximum(0.2 - np.abs(P[..., 0]), trunk(P)))
crupper = lambda P: np.maximum(np.maximum(P[..., 2] + 0.3, slab(P, 1.0, 1.75)), np.maximum(trunk(P), -np.abs(P[..., 0]) + 0.025 * 0 - 1 + 1 * (np.abs(P[..., 0]) < 0.04) * 0))
cloth = lambda P: np.maximum(np.maximum(zrange(P, -1.0, 0.75), slab(P, 0.9, 1.7)), trunk(P))
spike = lambda P: _cap(P, V3(0, 1.98, 1.12), V3(0, 2.12, 1.22), 0.02, 0.002)
PIECES["barding_varrowmark"] = dict(parts=[(Gear(0.03, cloth, cut=lambda P: P[..., 1] - 0.95 + 0 * P[..., 0]), 1), (Gear(0.022, chanfron, spike), 0), (Gear(0.04, crinet), 0),
                                           (Gear(0.045, peytral), 0), (Gear(0.045, flank), 0), (Gear(0.045, crupper), 0)],
                                    paint=[(lambda P: np.abs(P[..., 1] - 1.0) - 0.012, 2)])
# unicorn horn: a long spiral of opal growing from the forehead (main opal, trim gold ring at the base)
def horn(P):
    a, b = V3(0, 1.98, 1.12), V3(0, 2.42, 1.4); ab = b - a; t = np.clip(((P - a) @ ab) / float(ab @ ab), 0, 1)
    q = P - (a + t[..., None] * ab); ang = np.arctan2(q[..., 0], q[..., 1] * 0.5 + q[..., 2]); r = 0.035 * (1 - t) + 0.003
    return np.linalg.norm(q, axis=-1) - r - 0.004 * np.sin(ang * 2 + t * 40) * (1 - t)
PIECES["unicorn_horn"] = dict(parts=[(Gear(-1.0, lambda P: np.full(P.shape[:-1], 1.0, np.float32), horn), 0)],
                              paint=[(lambda P: np.abs(np.linalg.norm(P - V3(0, 2.0, 1.13), axis=-1) - 0.04) - 0.006, 2)])
if __name__ == "__main__":
    import os
    only = sys.argv[1:]
    for nm, spec in PIECES.items():
        if only and nm not in only: continue
        Vs, Fs, Cs = [], [], []; off = 0
        for g, ch in spec["parts"]:
            V, F = g.mesh([-0.5, -0.05, -1.35], [0.5, 2.25, 1.6], 0.006, block=40)
            c = np.zeros((len(V), 3), np.float32); c[:, ch] = 1
            for f, m in spec.get("paint", []):
                near = f(V) < 0.01; c[near] = 0; c[near, m] = 1
            Vs.append(V); Fs.append(F + off); Cs.append(c); off += len(V)
        np.savez(f"/home/claude/b4/{nm}_raw.npz", v=np.concatenate(Vs), f=np.concatenate(Fs), col=np.concatenate(Cs)); print(nm, off, flush=True)
