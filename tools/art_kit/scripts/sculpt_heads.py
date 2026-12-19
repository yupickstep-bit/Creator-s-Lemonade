"""Offline sculpts for the character generator: heads (several faces) and a hand.
Built as signed-distance sculpts in the game's own units (a 1.75 m body: H = 1, metres), with carving
(eye sockets, nostrils, mouth line, ear folds, cheek hollows) that the game's runtime mesher cannot do, at ~1.2 mm.
Writes chars/sculpt_raw/<name>.npz (marching-cubes mesh + lips mask); decimation is done in Blender after."""
import sys, os, numpy as np
from skimage.measure import marching_cubes
OUT = "/home/claude/chars/sculpt_raw"; os.makedirs(OUT, exist_ok=True)

# ---------- SDF primitives (numpy, float32) ----------
def ell(P, c, r):
    q = (P - np.array(c, np.float32)) / np.array(r, np.float32)
    k0 = np.linalg.norm(q, axis=-1); k1 = np.linalg.norm(q / np.array(r, np.float32), axis=-1)
    return (k0 * (k0 - 1) / np.maximum(k1, 1e-9)).astype(np.float32)

def cap(P, a, b, r1, r2):
    a = np.array(a, np.float32); b = np.array(b, np.float32); ba = b - a
    t = np.clip(((P - a) @ ba) / float(ba @ ba), 0, 1)
    d = np.linalg.norm(P - (a + t[..., None] * ba), axis=-1)
    return (d - (r1 + (r2 - r1) * t)).astype(np.float32)

def smin(a, b, k):
    h = np.clip(0.5 + 0.5 * (b - a) / k, 0, 1); return b + (a - b) * h - k * h * (1 - h)
def smax(a, b, k): return -smin(-a, -b, k)

class S:
    """a sculpt: add and carve primitives in order"""
    def __init__(s, P): s.P = P; s.d = None
    def add(s, d, k=0.01): s.d = d if s.d is None else smin(s.d, d, k)
    def cut(s, d, k=0.004): s.d = smax(s.d, -d, k)

# ---------- heads ----------
EYE = 0.031; EY = 1.666; EZ = 0.068        # where the game puts the eyeballs (r = 0.0128)

def head(P, v):
    """v: a dict of face parameters. Built like a sculptor: skull, face mass, jaw, then features; carving kept gentle."""
    m = S(P)
    jw, br, ns, lp, ch, cn = v["jaw"], v["brow"], v["nose"], v["lips"], v["cheek"], v["chin"]
    g = 0.85 if v["gaunt"] else 1.0
    m.add(ell(P, [0, 1.672, -0.016], [0.077, 0.093, 0.093]))                          # cranium
    m.add(ell(P, [0, 1.688, 0.03], [0.07, 0.07, 0.055]), 0.05)                         # frontal bone, blended wide (no seam)
    m.add(ell(P, [0, 1.654, -0.08], [0.058, 0.05, 0.032]), 0.04)                       # back of the skull
    # the face mass: maxilla and cheeks, pushed forward so the face is not a flat mask
    m.add(ell(P, [0, 1.63, 0.043], [0.046 * ch * g, 0.04, 0.04]), 0.035)
    m.add(ell(P, [0, 1.603, 0.052], [0.031, 0.023, 0.026]), 0.02)                      # the teeth under the lips
    for s in (1, -1):
        m.add(ell(P, [0.043 * s, 1.643, 0.045], [0.019 * ch, 0.013, 0.018]), 0.025)    # cheekbone
        m.add(cap(P, [0.048 * s, 1.643, 0.036], [0.072 * s, 1.641, 0.0], 0.007, 0.006), 0.02)  # zygomatic arch
        if not v["gaunt"]: m.add(ell(P, [0.04 * s, 1.614, 0.05], [0.017, 0.02, 0.018]), 0.025)  # cheek flesh
    # jaw: angle under the ear, a defined line forward to a forward chin
    for s in (1, -1):
        m.add(ell(P, [0.05 * s * jw, 1.592, -0.008], [0.013, 0.022, 0.024]), 0.022)
        m.add(cap(P, [0.05 * s * jw, 1.582, -0.008], [0.016 * s, 1.566, 0.058], 0.0095 * jw, 0.011), 0.026)
    m.add(ell(P, [0, 1.567, 0.066], [0.023 * cn, 0.019, 0.018]), 0.026)              # chin
    m.add(cap(P, [-0.043, 1.689, 0.076], [0.043, 1.689, 0.076], 0.0095 * br, 0.0095 * br), 0.016)  # brow ridge
    for s in (1, -1):
        m.cut(ell(P, [0.031 * s, EY + 0.002, EZ + 0.0065], [0.0168, 0.0138, 0.0122]), 0.008)   # eye socket
    for s in (1, -1):
        m.add(ell(P, [0.031 * s, 1.6768, EZ + 0.0052], [0.0168, 0.0078, 0.0118]), 0.004)   # upper lid
        m.add(ell(P, [0.031 * s, 1.6558, EZ + 0.0045], [0.0152, 0.0048, 0.0104]), 0.004)  # lower lid
        if v["bags"]: m.add(ell(P, [0.031 * s, 1.651, EZ + 0.004], [0.013, 0.005, 0.007]), 0.008)
    # nose
    nx = v.get("crook", 0.0)
    m.add(cap(P, [0, 1.682, 0.079], [nx, 1.638, 0.096 + 0.004 * ns], 0.0072 * ns, 0.011 * ns), 0.008)
    m.add(ell(P, [nx, 1.633, 0.097 + 0.004 * ns], [0.0115 * ns, 0.0098, 0.0098]), 0.006)
    for s in (1, -1):
        m.add(ell(P, [0.0125 * s * ns + nx, 1.631, 0.088], [0.0084, 0.0074, 0.0084]), 0.005)   # nostril wing
        m.cut(ell(P, [0.0068 * s + nx, 1.6255, 0.093], [0.0033, 0.0024, 0.0036]), 0.0025)    # nostril
    # mouth
    m.add(ell(P, [0, 1.6045, 0.0822], [0.0215 * lp, 0.0064 * lp, 0.0088]), 0.007)       # upper lip
    m.add(ell(P, [0, 1.5935, 0.0802], [0.019 * lp, 0.0076 * lp, 0.0088]), 0.007)      # lower lip
    m.cut(ell(P, [0, 1.599, 0.089], [0.0195 * lp, 0.0008, 0.0085]), 0.0025)              # the mouth line
    if v["jowls"]:
        for s in (1, -1): m.add(ell(P, [0.04 * s, 1.58, 0.046], [0.019, 0.019, 0.017]), 0.02)
    if v.get("scar"): m.cut(cap(P, [0.03, 1.69, 0.082], [0.052, 1.615, 0.07], 0.0012, 0.0008), 0.0015)
    # ears
    for s in (1, -1):
        m.add(ell(P, [0.079 * s, 1.648, -0.012], [0.012, 0.03, 0.02]), 0.006)
        m.cut(ell(P, [0.089 * s, 1.647, -0.008], [0.0065, 0.019, 0.012]), 0.004)
        m.cut(ell(P, [0.087 * s, 1.638, -0.004], [0.004, 0.006, 0.005]), 0.002)
        m.add(ell(P, [0.082 * s, 1.623, -0.007], [0.0065, 0.009, 0.0065]), 0.006)
    m.add(cap(P, [0, 1.47, -0.016], [0, 1.59, -0.012], 0.051, 0.046), 0.04)          # neck stump, sloping into the jaw
    return m.d

def lips_mask(V, v):
    lp = v["lips"]
    d1 = ell(V, [0, 1.6045, 0.0822], [0.022 * lp + 0.002, 0.006 * lp + 0.0015, 0.0105])
    d2 = ell(V, [0, 1.5935, 0.0802], [0.0195 * lp + 0.002, 0.007 * lp + 0.0015, 0.0105])
    return (np.minimum(d1, d2) < 0.0006) & (V[:, 2] > 0.07)

FACES = {
    "m_gaunt":  dict(jaw=1.0, brow=1.1, nose=1.05, lips=0.95, cheek=1.05, chin=1.0, gaunt=True, bags=True, jowls=False, fold=1.3),
    "m_broad":  dict(jaw=1.12, brow=1.3, nose=1.15, lips=1.0, cheek=1.1, chin=1.15, gaunt=False, bags=False, jowls=False, fold=1.0, crook=0.0035, scar=True),
    "m_old":    dict(jaw=1.02, brow=1.15, nose=1.12, lips=0.9, cheek=0.95, chin=0.95, gaunt=True, bags=True, jowls=True, fold=1.8),
    "f_young":  dict(jaw=0.9, brow=0.75, nose=0.9, lips=1.12, cheek=1.0, chin=0.88, gaunt=False, bags=False, jowls=False, fold=0.6),
    "f_hard":   dict(jaw=0.94, brow=0.9, nose=0.98, lips=1.0, cheek=1.08, chin=0.92, gaunt=True, bags=True, jowls=False, fold=1.0),
}

# ---------- the hand (left, in the A-pose: hanging, palm toward the thigh, fingers down, index forward) ----------
AX = 0.285                                   # the hand bone's x for shoulders = 1
def hand(P):
    m = S(P); ax = AX
    m.add(ell(P, [ax + 0.006, 0.89, 0.006], [0.0135, 0.036, 0.033]), 0.008)            # palm
    m.add(ell(P, [ax + 0.004, 0.928, 0.004], [0.016, 0.013, 0.023]), 0.012)            # wrist
    m.add(cap(P, [ax + 0.004, 0.955, 0.002], [ax + 0.004, 0.928, 0.004], 0.0165, 0.016), 0.01)  # forearm stub (hidden in the arm)
    FL = [0.072, 0.081, 0.076, 0.06]; FZ = [0.0245, 0.0085, -0.0075, -0.022]; FR = [0.0088, 0.0094, 0.0088, 0.0076]
    for f in range(4):
        z, L, r = FZ[f], FL[f], FR[f]
        b0 = np.array([ax + 0.008, 0.852, z * 0.95]); curl = 0.011 + 0.003 * f
        j1 = b0 + [-0.004, -L * 0.44, z * 0.08]; j2 = j1 + [-curl * 0.8, -L * 0.28, z * 0.05]; tip = j2 + [-curl * 1.2, -L * 0.2, z * 0.03]
        m.add(ell(P, b0, [r * 1.1, r * 0.95, r * 1.05]), 0.004)                       # knuckle
        m.add(cap(P, b0, j1, r, r * 0.92), 0.0025); m.add(cap(P, j1, j2, r * 0.92, r * 0.85), 0.002); m.add(cap(P, j2, tip, r * 0.85, r * 0.72), 0.002)
        m.add(ell(P, tip + [0.0045, 0.006, 0], [0.002, 0.0065, r * 0.7]), 0.0015)      # nail (back of the finger faces +x)
        m.add(cap(P, [ax + 0.013, 0.915, z * 0.5], b0 + [0.004, 0.004, 0], 0.0022, 0.0022), 0.003)  # tendon over the back of the hand
    # thumb: from the base of the palm, forward and down
    t0 = np.array([ax - 0.004, 0.9, 0.026]); t1 = t0 + [-0.004, -0.03, 0.02]; t2 = t1 + [-0.004, -0.026, 0.008]; t3 = t2 + [-0.003, -0.02, 0.002]
    m.add(ell(P, t0 + [0, -0.008, 0.004], [0.012, 0.02, 0.014]), 0.008)                 # thumb muscle
    m.add(cap(P, t0, t1, 0.0125, 0.0105), 0.005); m.add(cap(P, t1, t2, 0.0105, 0.0095), 0.003); m.add(cap(P, t2, t3, 0.0095, 0.0078), 0.002)
    return m.d

def build(name, fn, box, h):
    (x0, y0, z0), (x1, y1, z1) = box
    xs = np.arange(x0, x1, h, dtype=np.float32); ys = np.arange(y0, y1, h, dtype=np.float32); zs = np.arange(z0, z1, h, dtype=np.float32)
    out = np.empty((len(xs), len(ys), len(zs)), np.float32)
    for i in range(0, len(xs), 24):                          # in slabs, to keep memory low
        X, Y, Z = np.meshgrid(xs[i:i + 24], ys, zs, indexing="ij")
        out[i:i + 24] = fn(np.stack([X, Y, Z], -1))
    verts, faces, normals, _ = marching_cubes(out, 0.0, spacing=(h, h, h))
    verts += np.array([x0, y0, z0], np.float32)
    np.savez_compressed(f"{OUT}/{name}.npz", v=verts.astype(np.float32), f=faces.astype(np.int32))
    print(name, out.shape, len(verts), "verts", len(faces), "tris")

if __name__ == "__main__":
    which = sys.argv[1:] or list(FACES) + ["hand"]
    for k in which:
        if k == "hand": build("hand", hand, [[0.22, 0.77, -0.05], [0.33, 0.98, 0.075]], 0.0007)
        else: build(k, lambda P, k=k: head(P, FACES[k]), [[-0.11, 1.45, -0.13], [0.11, 1.8, 0.13]], 0.0012)
