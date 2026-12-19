"""Offline sculpts for the monsters: one head per species, and clawed, skeletal and stone hands.
Same units as sculpt_heads.py (canonical 1.75 m body). Each sculpt also tags materials:
0 skin, 1 lips, 2 horn, 3 teeth/tusk/bone, 4 dark cavity, 5 claw.
Writes chars/sculpt_raw/<name>.npz; then sculpt_post.py, decimate_sculpt.py and pack_sculpt.py as for the people."""
import sys, numpy as np
sys.path.insert(0, "/home/claude/scripts")
from sculpt_heads import ell, cap, smin, smax, build, EYE, EY, EZ, head as human_head, FACES, AX
import sculpt_heads as SH

class M:
    def __init__(s, P): s.P = P; s.d = None; s.tags = []
    def add(s, d, k=0.01): s.d = d if s.d is None else smin(s.d, d, k)
    def cut(s, d, k=0.004): s.d = smax(s.d, -d, k)
    def tag(s, i, d): s.tags.append((i, d))

def V3(*a): return np.array(a, np.float32)

def blade(P, a, b, r1, r2, n, th):
    """a flat leaf (ears, frills): a tapered capsule squashed to a slab of half-thickness th across normal n"""
    n = V3(*n); n = n / np.linalg.norm(n)
    return smax(cap(P, a, b, r1, r2), np.abs((P - V3(*a)) @ n) - th, 0.003)

def rbox(P, c, h, r):
    q = np.abs(P - V3(*c)) - (V3(*h) - r)
    return (np.linalg.norm(np.maximum(q, 0), axis=-1) + np.minimum(np.max(q, axis=-1), 0) - r).astype(np.float32)

def chain(P, pts, rads):
    d = None
    for i in range(len(pts) - 1):
        e = cap(P, pts[i], pts[i + 1], rads[i], rads[i + 1]); d = e if d is None else np.minimum(d, e)
    return d

_TAB = np.random.default_rng(11).random((64, 64, 64)).astype(np.float32)
def vnoise(P, f):
    """smooth value noise (trilinear over a random lattice, smoothstep weights): no grid streaks"""
    q = P * f; i = np.floor(q).astype(np.int64); t = q - i; t = t * t * (3 - 2 * t)
    out = 0
    for dx in (0, 1):
        for dy in (0, 1):
            for dz in (0, 1):
                w = (t[..., 0] if dx else 1 - t[..., 0]) * (t[..., 1] if dy else 1 - t[..., 1]) * (t[..., 2] if dz else 1 - t[..., 2])
                out = out + w * _TAB[(i[..., 0] + dx) % 64, (i[..., 1] + dy) % 64, (i[..., 2] + dz) % 64]
    return out - 0.5

def bumps(P, amp, f):
    return (amp * 2 * (vnoise(P, f) + 0.5 * vnoise(P, f * 2.1) + 0.25 * vnoise(P, f * 4.3))).astype(np.float32)

def eyes(m, ex=EYE, ey=EY, ez=EZ, deep=1.0, lids=True):
    P = m.P
    for s in (1, -1):
        m.cut(ell(P, [ex * s, ey + 0.002, ez + 0.0065], [0.0168, 0.0138 * deep, 0.0122 * deep]), 0.008)
    if lids:
        for s in (1, -1):
            m.add(ell(P, [ex * s, ey + 0.0108, ez + 0.0052], [0.0168, 0.0078, 0.0118]), 0.004)
            m.add(ell(P, [ex * s, ey - 0.0102, ez + 0.0045], [0.0152, 0.0048, 0.0104]), 0.004)

def neck(m, r=0.05, z=-0.014):
    m.add(cap(m.P, [0, 1.47, z], [0, 1.6, z + 0.004], r, r * 0.92), 0.045)

def teeth_row(m, y, z0, half, n, up, h=0.006, r=0.0028, curve=0.6):
    """a row of pointed teeth along an arc; up=+1 points them up (lower jaw), -1 down"""
    P = m.P; d = None
    for i in range(n):
        x = -half + 2 * half * i / max(1, n - 1); z = z0 - curve * x * x / half
        e = cap(P, [x, y, z], [x * 0.98, y + up * h, z + 0.001], r, 0.0006)
        d = e if d is None else np.minimum(d, e)
    m.add(d, 0.0015); m.tag(3, d)

# ---------- heads ----------
def goblin(P):
    m = M(P)
    m.add(ell(P, [0, 1.676, -0.022], [0.079, 0.088, 0.094]))                       # cranium, high at the back
    m.add(ell(P, [0, 1.684, 0.028], [0.066, 0.058, 0.05]), 0.05)                    # low sloping brow
    m.add(ell(P, [0, 1.618, 0.046], [0.055, 0.036, 0.04]), 0.035)                   # wide grinning lower face
    for s in (1, -1):
        m.add(ell(P, [0.046 * s, 1.645, 0.046], [0.018, 0.012, 0.016]), 0.016)      # sharp cheekbones
        m.cut(ell(P, [0.05 * s, 1.612, 0.06], [0.012, 0.016, 0.012]), 0.012)        # hollow under them
    m.add(cap(P, [-0.046, 1.687, 0.072], [0.046, 1.687, 0.072], 0.0105, 0.0105), 0.014)   # heavy brow
    m.add(ell(P, [0, 1.693, 0.081], [0.012, 0.009, 0.008]), 0.008)                   # knot between the brows
    for k in range(3): m.cut(cap(P, [-0.035, 1.705 + 0.01 * k, 0.074 - 0.006 * k], [0.035, 1.705 + 0.01 * k, 0.074 - 0.006 * k], 0.0016, 0.0016), 0.002)  # forehead wrinkles
    eyes(m)
    nose = chain(P, [[0, 1.684, 0.08], [0, 1.655, 0.112], [0, 1.632, 0.138], [0, 1.617, 0.132]], [0.0075, 0.0095, 0.0115, 0.0085])
    m.add(nose, 0.008)                                                                # long hooked nose
    for s in (1, -1):
        m.add(ell(P, [0.011 * s, 1.623, 0.118], [0.0085, 0.0075, 0.009]), 0.005)
        m.cut(ell(P, [0.007 * s, 1.619, 0.124], [0.0032, 0.0022, 0.0035]), 0.002)
    # the mouth: a wide grin curving up at the corners, with the lower teeth showing
    mouth = None
    for i in range(9):
        x = -0.042 + 0.0105 * i; y = 1.596 + 9 * x * x; z = 0.088 - 9 * x * x
        e = ell(P, [x, y, z], [0.0065, 0.0016, 0.007]); mouth = e if mouth is None else np.minimum(mouth, e)
    m.add(ell(P, [0, 1.589, 0.079], [0.036, 0.0075, 0.01]), 0.006); m.tag(1, ell(P, [0, 1.589, 0.081], [0.037, 0.0085, 0.012]))
    m.cut(mouth, 0.002); m.tag(4, mouth - 0.001)
    teeth_row(m, 1.594, 0.086, 0.024, 4, +1, h=0.0065, r=0.0028)
    m.add(ell(P, [0, 1.57, 0.056], [0.018, 0.018, 0.02]), 0.024)   # chin
    for s in (1, -1):   # long ears, out to the side and up, with a bowl on the front
        a, b = [0.072 * s, 1.664, -0.008], [0.205 * s, 1.712, -0.045]
        m.add(blade(P, a, b, 0.024, 0.003, [0.15 * s, -0.25, 1.0], 0.0055), 0.01)
        m.cut(blade(P, [0.085 * s, 1.667, -0.002], [0.18 * s, 1.703, -0.032], 0.016, 0.002, [0.15 * s, -0.25, 1.0], 0.0045) + 0.0 * P[..., 0], 0.002)
        m.add(ell(P, [0.1 * s, 1.652, -0.012], [0.012, 0.008, 0.006]), 0.006)       # a nick of lobe
    neck(m, 0.043)
    return m

def orc(P):
    m = M(P)
    m.add(ell(P, [0, 1.676, -0.02], [0.086, 0.084, 0.094]))
    m.add(ell(P, [0, 1.688, 0.03], [0.074, 0.058, 0.05]), 0.05)
    m.add(ell(P, [0, 1.62, 0.046], [0.058, 0.042, 0.045]), 0.035)
    m.add(cap(P, [-0.05, 1.685, 0.074], [0.05, 1.685, 0.074], 0.0145, 0.0145), 0.016)    # a shelf of a brow
    m.add(ell(P, [0, 1.69, 0.08], [0.02, 0.012, 0.01]), 0.01)
    for s in (1, -1):
        m.add(ell(P, [0.048 * s, 1.643, 0.046], [0.022, 0.015, 0.019]), 0.02)
        m.add(ell(P, [0.058 * s, 1.592, 0.0], [0.02, 0.03, 0.03]), 0.03)            # jaw muscle
    eyes(m, deep=1.05)
    m.add(ell(P, [0, 1.648, 0.09], [0.016, 0.03, 0.014]), 0.012)                    # broad flat nose
    m.add(ell(P, [0, 1.63, 0.1], [0.024, 0.014, 0.014]), 0.01)
    for s in (1, -1):
        m.add(ell(P, [0.02 * s, 1.628, 0.094], [0.011, 0.01, 0.01]), 0.006)
        m.cut(ell(P, [0.011 * s, 1.624, 0.106], [0.0048, 0.0035, 0.0045]), 0.002)
    # an underbite: the lower jaw in front of the upper, a thick lower lip, tusks up from it
    m.add(ell(P, [0, 1.583, 0.06], [0.056, 0.032, 0.04]), 0.03)
    m.add(ell(P, [0, 1.584, 0.09], [0.036, 0.013, 0.015]), 0.01); m.tag(1, ell(P, [0, 1.583, 0.096], [0.036, 0.012, 0.012]))
    m.add(ell(P, [0, 1.607, 0.083], [0.03, 0.007, 0.009]), 0.006)
    m.cut(ell(P, [0, 1.596, 0.094], [0.03, 0.0014, 0.012]), 0.002); m.tag(4, ell(P, [0, 1.596, 0.094], [0.03, 0.0025, 0.012]))
    m.add(ell(P, [0, 1.56, 0.07], [0.03, 0.022, 0.024]), 0.025)                       # square chin
    for s in (1, -1):
        t = cap(P, [0.025 * s, 1.588, 0.094], [0.032 * s, 1.634, 0.106], 0.0075, 0.0018)
        m.add(t, 0.003); m.tag(3, t)
        m.add(blade(P, [0.08 * s, 1.664, -0.012], [0.138 * s, 1.708, -0.075], 0.02, 0.003, [1.0 * s, 0.1, 0.55], 0.006), 0.01)  # ears swept back
        m.cut(blade(P, [0.09 * s, 1.664, -0.01], [0.128 * s, 1.698, -0.06], 0.012, 0.002, [1.0 * s, 0.1, 0.55], 0.004) - 0.0, 0.002)
    for k in range(3): m.cut(cap(P, [0.03 - 0.02 * k, 1.72, 0.06], [0.02 - 0.02 * k, 1.66, 0.084], 0.0012, 0.0012), 0.0015) if k == 1 else None
    neck(m, 0.062, -0.02)
    return m

def troll(P):
    m = M(P)
    m.add(ell(P, [0, 1.67, -0.03], [0.085, 0.074, 0.092]))                          # low flat skull
    m.add(ell(P, [0, 1.676, 0.03], [0.072, 0.048, 0.05]), 0.05)
    m.add(ell(P, [0, 1.606, 0.04], [0.068, 0.05, 0.05]), 0.04)                      # huge lower face
    m.add(cap(P, [-0.055, 1.684, 0.07], [0.055, 1.684, 0.07], 0.016, 0.016), 0.018)
    eyes(m, deep=1.1)
    for s in (1, -1): m.add(ell(P, [0.031 * s, 1.651, EZ + 0.006], [0.016, 0.007, 0.009]), 0.006)   # baggy lower lids
    nose = chain(P, [[0, 1.678, 0.083], [0, 1.645, 0.112], [0, 1.612, 0.14]], [0.009, 0.013, 0.018])
    m.add(nose, 0.01); m.add(ell(P, [0, 1.6, 0.14], [0.022, 0.02, 0.019]), 0.01)       # long drooping nose with a bulb
    for s in (1, -1): m.cut(ell(P, [0.009 * s, 1.588, 0.138], [0.004, 0.003, 0.004]), 0.002)
    m.add(ell(P, [0, 1.572, 0.068], [0.062, 0.03, 0.04]), 0.03)                      # jutting jaw
    m.add(ell(P, [0, 1.576, 0.098], [0.04, 0.01, 0.012]), 0.008); m.tag(1, ell(P, [0, 1.577, 0.1], [0.042, 0.011, 0.012]))
    m.cut(ell(P, [0, 1.588, 0.1], [0.04, 0.0016, 0.012]), 0.002); m.tag(4, ell(P, [0, 1.588, 0.1], [0.04, 0.0028, 0.012]))
    for s in (1, -1):
        t = cap(P, [0.03 * s, 1.58, 0.098], [0.036 * s, 1.613, 0.108], 0.0062, 0.0016); m.add(t, 0.003); m.tag(3, t)
        m.add(blade(P, [0.08 * s, 1.655, -0.016], [0.165 * s, 1.6, -0.04], 0.022, 0.004, [0.3 * s, 1.0, 0.25], 0.006), 0.012)  # long hanging ears
    rng = np.random.default_rng(7)
    for _ in range(14):    # warts on the nose, cheeks and brow
        c = rng.choice(4)
        p = [[0, 1.63, 0.125], [0.05, 1.63, 0.07], [-0.05, 1.62, 0.07], [0, 1.69, 0.085]][c] + rng.normal(0, 0.012, 3)
        r = rng.uniform(0.003, 0.006); m.add(ell(P, p, [r, r, r]), 0.003)
    m.d = m.d + bumps(P, 0.0016, 70)
    neck(m, 0.07, -0.03)
    return m

def minotaur(P):
    m = M(P)
    m.add(ell(P, [0, 1.69, -0.02], [0.088, 0.078, 0.09]))
    m.add(rbox(P, [0, 1.7, 0.035], [0.07, 0.045, 0.04], 0.03), 0.04)                # broad flat forehead
    muzzle = cap(P, [0, 1.655, 0.06], [0, 1.615, 0.17], 0.05, 0.04)
    m.add(muzzle, 0.04)
    m.add(ell(P, [0, 1.612, 0.188], [0.042, 0.032, 0.02]), 0.015)                     # the nose pad
    for s in (1, -1):
        m.cut(ell(P, [0.019 * s, 1.613, 0.205], [0.0075, 0.011, 0.01]), 0.004); m.tag(4, ell(P, [0.019 * s, 1.613, 0.205], [0.009, 0.012, 0.012]))
        m.add(ell(P, [0.06 * s, 1.672, 0.045], [0.02, 0.018, 0.022]), 0.02)          # bony brows over side-set eyes
    m.add(ell(P, [0, 1.572, 0.12], [0.036, 0.02, 0.07]), 0.025)                       # lower jaw
    m.add(ell(P, [0, 1.585, 0.0], [0.07, 0.045, 0.05]), 0.04)                          # jowls into the neck
    m.cut(chain(P, [[0, 1.586, 0.204], [0.035, 1.588, 0.17], [0.045, 1.59, 0.12]], [0.0018, 0.0018, 0.0012]), 0.002)
    m.cut(chain(P, [[0, 1.586, 0.204], [-0.035, 1.588, 0.17], [-0.045, 1.59, 0.12]], [0.0018, 0.0018, 0.0012]), 0.002)
    m.tag(1, ell(P, [0, 1.612, 0.19], [0.044, 0.034, 0.024]) + 0.0)                 # the nose pad takes the lip colour
    ex, ey, ez = 0.058, 1.672, 0.058                                                 # eyes set out to the sides
    for s in (1, -1):
        m.cut(ell(P, [ex * s, ey + 0.002, ez + 0.006], [0.0168, 0.0138, 0.0122]), 0.008)
        m.add(ell(P, [ex * s, ey + 0.0108, ez + 0.0052], [0.017, 0.0078, 0.0118]), 0.004)
        m.add(ell(P, [ex * s, ey - 0.0102, ez + 0.0045], [0.0152, 0.0048, 0.0104]), 0.004)
        m.add(blade(P, [0.08 * s, 1.69, -0.02], [0.145 * s, 1.672, -0.035], 0.02, 0.006, [0.2 * s, 0.25, 1.0], 0.006), 0.01)   # ears out sideways
        horn = chain(P, [[0.06 * s, 1.74, 0.0], [0.13 * s, 1.765, 0.0], [0.19 * s, 1.79, 0.03], [0.215 * s, 1.85, 0.065], [0.205 * s, 1.9, 0.09]], [0.026, 0.021, 0.016, 0.01, 0.003])
        rings = np.sin(np.abs(P[..., 0]) * 300) * 0.0005 * (np.abs(P[..., 0]) < 0.17)
        m.add(horn + rings.astype(np.float32), 0.012); m.tag(2, horn + 0.002)
    m.add(ell(P, [0, 1.75, 0.0], [0.06, 0.02, 0.04]), 0.03)                           # the poll between the horns
    m.d = m.d + bumps(P, 0.0009, 90)
    neck(m, 0.085, -0.03)
    m.eye = [ex, ey, ez]
    return m

def lich(P):
    m = M(P)
    m.add(ell(P, [0, 1.682, -0.015], [0.072, 0.086, 0.09]))                          # the brain case
    for s in (1, -1): m.cut(ell(P, [0.08 * s, 1.67, 0.02], [0.016, 0.022, 0.03]), 0.02)   # hollow temples
    m.add(cap(P, [-0.042, 1.687, 0.07], [0.042, 1.687, 0.07], 0.0085, 0.0085), 0.012)
    m.add(ell(P, [0, 1.63, 0.045], [0.044, 0.035, 0.035]), 0.03)                       # maxilla
    for s in (1, -1):
        m.add(ell(P, [0.046 * s, 1.645, 0.044], [0.016, 0.011, 0.016]), 0.012)        # cheekbones
        m.add(cap(P, [0.05 * s, 1.643, 0.035], [0.074 * s, 1.643, -0.002], 0.006, 0.005), 0.01)
        m.cut(ell(P, [0.044 * s, 1.612, 0.052], [0.014, 0.018, 0.016]), 0.01)         # sunken cheeks
    for s in (1, -1):   # deep orbits, dark inside (the eyes glow from in there)
        orb = ell(P, [0.031 * s, EY + 0.002, EZ + 0.004], [0.019, 0.0175, 0.02])
        m.cut(orb, 0.004); m.tag(4, orb - 0.004)
    nas = np.minimum(ell(P, [0.006, 1.633, 0.085], [0.0075, 0.014, 0.02]), ell(P, [-0.006, 1.633, 0.085], [0.0075, 0.014, 0.02]))
    m.cut(nas, 0.002); m.tag(4, nas - 0.003)
    teeth = None
    for row, (y, up) in enumerate([(1.607, -1), (1.592, 1)]):
        for i in range(10):
            x = -0.026 + 0.0058 * i; z = 0.077 - 14 * x * x
            e = rbox(P, [x, y, z], [0.0024, 0.0062, 0.0035], 0.0012); teeth = e if teeth is None else np.minimum(teeth, e)
    m.add(teeth, 0.001); m.tag(3, teeth + 0.0004)
    m.cut(ell(P, [0, 1.5995, 0.072], [0.03, 0.0012, 0.02]), 0.001)
    mand = smax(ell(P, [0, 1.585, 0.03], [0.054, 0.03, 0.05]), -ell(P, [0, 1.6, 0.012], [0.044, 0.03, 0.05]), 0.004)   # a jaw shell
    mand = smax(mand, P[..., 1] - 1.6, 0.004)
    for s in (1, -1): mand = smin(mand, rbox(P, [0.053 * s, 1.608, 0.0], [0.006, 0.024, 0.013], 0.004), 0.006)   # the rami up to the skull
    m.add(mand, 0.006)
    m.add(ell(P, [0, 1.566, 0.066], [0.02, 0.012, 0.012]), 0.008)
    m.add(cap(P, [0, 1.47, -0.02], [0, 1.6, -0.03], 0.016, 0.016), 0.01)              # the spine
    for k in range(4): m.add(ell(P, [0, 1.49 + 0.03 * k, -0.025], [0.024, 0.007, 0.02]), 0.006)
    m.d = m.d + bumps(P, 0.0007, 110)
    return m

def demon(P):
    m = M(P)
    m.add(ell(P, [0, 1.676, -0.02], [0.08, 0.088, 0.094]))
    m.add(ell(P, [0, 1.69, 0.028], [0.068, 0.062, 0.05]), 0.05)
    m.add(ell(P, [0, 1.622, 0.045], [0.044, 0.04, 0.04]), 0.035)
    for s in (1, -1):
        m.add(cap(P, [0.006 * s, 1.68, 0.082], [0.05 * s, 1.698, 0.066], 0.0085, 0.006), 0.008)   # brows in a scowling V
        m.add(ell(P, [0.047 * s, 1.645, 0.045], [0.02, 0.013, 0.017]), 0.014)
        m.cut(ell(P, [0.047 * s, 1.613, 0.056], [0.012, 0.016, 0.012]), 0.01)
    eyes(m)
    m.add(cap(P, [0, 1.68, 0.08], [0, 1.634, 0.1], 0.006, 0.01), 0.008)                # narrow nose
    for s in (1, -1): m.cut(ell(P, [0.006 * s, 1.627, 0.096], [0.0035, 0.0045, 0.004]), 0.002)
    m.add(ell(P, [0, 1.6, 0.074], [0.028, 0.012, 0.014]), 0.008); m.tag(1, ell(P, [0, 1.6, 0.077], [0.03, 0.013, 0.015]))
    mouth = None
    for i in range(7):
        x = -0.027 + 0.009 * i; e = ell(P, [x, 1.599 + 6 * x * x, 0.085 - 8 * x * x], [0.0065, 0.0017, 0.008]); mouth = e if mouth is None else np.minimum(mouth, e)
    m.cut(mouth, 0.002); m.tag(4, mouth - 0.001)
    for s in (1, -1):
        f = cap(P, [0.017 * s, 1.603, 0.084], [0.018 * s, 1.588, 0.087], 0.0028, 0.0005); m.add(f, 0.001); m.tag(3, f)   # fangs
    m.add(ell(P, [0, 1.565, 0.06], [0.016, 0.02, 0.018]), 0.02); m.add(cap(P, [0, 1.566, 0.064], [0, 1.545, 0.07], 0.009, 0.004), 0.01)
    for s in (1, -1):
        m.add(blade(P, [0.074 * s, 1.664, -0.01], [0.132 * s, 1.716, -0.05], 0.018, 0.002, [0.5 * s, -0.2, 1.0], 0.0045), 0.008)
        horn = chain(P, [[0.042 * s, 1.73, 0.045], [0.085 * s, 1.81, 0.02], [0.098 * s, 1.88, -0.04], [0.08 * s, 1.93, -0.11], [0.05 * s, 1.94, -0.16]], [0.02, 0.016, 0.012, 0.007, 0.002])
        ridge = (np.sin((P[..., 1] + P[..., 2] * 0.5) * 300) * 0.0005).astype(np.float32)
        m.add(horn + ridge, 0.012); m.tag(2, horn + 0.002)
    m.add(cap(P, [0, 1.74, 0.05], [0, 1.77, -0.07], 0.007, 0.004), 0.01)               # a crest down the skull
    neck(m, 0.058, -0.02)
    return m

def imp(P):
    m = M(P)
    m.add(ell(P, [0, 1.684, -0.012], [0.08, 0.086, 0.088]))                          # bulbous forehead
    m.add(ell(P, [0, 1.616, 0.04], [0.048, 0.036, 0.038]), 0.035)
    for s in (1, -1): m.add(ell(P, [0.045 * s, 1.643, 0.046], [0.018, 0.014, 0.016]), 0.014)
    m.add(cap(P, [-0.04, 1.686, 0.074], [0.04, 1.686, 0.074], 0.007, 0.007), 0.012)
    eyes(m)
    m.add(cap(P, [0, 1.676, 0.082], [0, 1.633, 0.107], 0.006, 0.009), 0.008); m.add(ell(P, [0, 1.63, 0.105], [0.009, 0.008, 0.008]), 0.005)
    for s in (1, -1): m.cut(ell(P, [0.005 * s, 1.623, 0.1], [0.003, 0.0022, 0.0032]), 0.002)
    mouth = None
    for i in range(11):
        x = -0.046 + 0.0092 * i; e = ell(P, [x, 1.598 + 12 * x * x, 0.083 - 10 * x * x], [0.006, 0.002, 0.008]); mouth = e if mouth is None else np.minimum(mouth, e)
    m.cut(mouth, 0.002); m.tag(4, mouth - 0.001)                                        # ear to ear grin
    teeth_row(m, 1.602, 0.084, 0.026, 6, -1, h=0.0048, r=0.0024)
    m.tag(1, ell(P, [0, 1.596, 0.08], [0.045, 0.012, 0.014]) + 0.0)
    m.add(ell(P, [0, 1.572, 0.056], [0.015, 0.014, 0.016]), 0.02)
    for s in (1, -1):
        m.add(blade(P, [0.074 * s, 1.664, -0.01], [0.19 * s, 1.68, -0.03], 0.03, 0.004, [0.1 * s, -0.4, 1.0], 0.005), 0.01)   # bat ears
        m.cut(blade(P, [0.088 * s, 1.666, -0.003], [0.17 * s, 1.678, -0.024], 0.02, 0.003, [0.1 * s, -0.4, 1.0], 0.004), 0.002)
        horn = chain(P, [[0.03 * s, 1.742, 0.045], [0.043 * s, 1.772, 0.032], [0.04 * s, 1.79, 0.015]], [0.011, 0.0065, 0.0015])
        m.add(horn, 0.006); m.tag(2, horn + 0.002)
    neck(m, 0.04)
    return m

def kobold(P):
    m = M(P)
    m.add(ell(P, [0, 1.682, -0.025], [0.066, 0.06, 0.08]))
    snout = cap(P, [0, 1.66, 0.03], [0, 1.642, 0.175], 0.045, 0.021)
    snout = smax(snout, P[..., 1] - (1.684 - 0.12 * np.maximum(P[..., 2] - 0.04, 0)), 0.01)  # flattened top
    m.add(snout, 0.03)
    m.add(cap(P, [0, 1.63, 0.02], [0, 1.622, 0.165], 0.032, 0.016), 0.02)             # lower jaw
    m.cut(chain(P, [[0.0, 1.633, 0.19], [0.026, 1.634, 0.15], [0.042, 1.637, 0.06]], [0.0016, 0.0018, 0.0012]), 0.0015)
    m.cut(chain(P, [[0.0, 1.633, 0.19], [-0.026, 1.634, 0.15], [-0.042, 1.637, 0.06]], [0.0016, 0.0018, 0.0012]), 0.0015)
    for s in (1, -1):
        d = None
        for i in range(6):
            z = 0.07 + 0.018 * i; x = (0.042 - 0.0015 * i * i * 0.9) * s
            e = cap(P, [x, 1.637, z], [x * 1.02, 1.627, z + 0.001], 0.0022, 0.0004); d = e if d is None else np.minimum(d, e)
        m.add(d, 0.001); m.tag(3, d)
        m.cut(ell(P, [0.011 * s, 1.664, 0.17], [0.004, 0.003, 0.006]), 0.002)         # nostrils on top of the snout tip
        m.add(cap(P, [0.03 * s, 1.69, 0.04], [0.036 * s, 1.685, 0.09], 0.009, 0.004), 0.008)   # eye ridges
        for k, (a, b, r) in enumerate([([0.03, 1.71, -0.04], [0.06, 1.72, -0.14], 0.009), ([0.05, 1.69, -0.05], [0.085, 1.68, -0.13], 0.007), ([0.055, 1.665, -0.04], [0.095, 1.64, -0.09], 0.006)]):
            h = cap(P, [a[0] * s, a[1], a[2]], [b[0] * s, b[1], b[2]], r, 0.0012); m.add(h, 0.005); m.tag(2, h + 0.0015)   # swept-back horns and frill spines
    eyes(m, 0.034, 1.67, 0.06, lids=True)
    m.d = m.d + bumps(P, 0.0009, 180)                                                  # scales over the top of the head
    neck(m, 0.048, -0.03)
    m.eye = [0.034, 1.67, 0.06]
    return m

def golem(P):
    m = M(P)
    m.add(rbox(P, [0, 1.668, -0.005], [0.074, 0.078, 0.08], 0.016))                   # a block of stone
    m.add(rbox(P, [0, 1.69, 0.066], [0.074, 0.014, 0.022], 0.006), 0.006)            # brow slab
    m.add(rbox(P, [0, 1.6, 0.04], [0.062, 0.026, 0.05], 0.01), 0.008)                 # jaw slab
    for s in (1, -1):
        m.add(rbox(P, [0.06 * s, 1.645, 0.045], [0.018, 0.02, 0.03], 0.008), 0.006)   # cheek stones
        sl = rbox(P, [0.031 * s, EY, EZ + 0.004], [0.02, 0.0085, 0.016], 0.003)        # eye slits (the eyes glow inside)
        m.cut(sl, 0.002); m.tag(4, sl - 0.003)
    m.add(rbox(P, [0, 1.645, 0.088], [0.012, 0.028, 0.01], 0.004), 0.004)             # a nose ridge
    mo = rbox(P, [0, 1.598, 0.09], [0.034, 0.003, 0.012], 0.001); m.cut(mo, 0.001); m.tag(4, mo - 0.002)
    rng = np.random.default_rng(3)
    for _ in range(10):   # chipped edges and cracks
        c = rng.uniform([-0.08, 1.6, -0.08], [0.08, 1.75, 0.09]); h = rng.uniform(0.006, 0.016, 3)
        m.cut(rbox(P, c, h, 0.002), 0.002)
    for a, b in [([-0.03, 1.75, 0.07], [-0.01, 1.7, 0.09]), ([0.05, 1.74, 0.0], [0.075, 1.66, 0.03]), ([0.02, 1.62, 0.09], [0.045, 1.58, 0.07])]:
        cr = cap(P, a, b, 0.0018, 0.0012); m.cut(cr, 0.001); m.tag(4, cr - 0.002)
    m.d = m.d + bumps(P, 0.0022, 60)
    m.add(rbox(P, [0, 1.52, -0.01], [0.055, 0.08, 0.05], 0.015), 0.02)                # neck block
    return m

def gnome(P):
    m = M(P); v = dict(FACES["m_old"]); v.update(nose=1.5, cheek=1.12, jowls=True)
    m.d = human_head(P, v)
    for s in (1, -1): m.add(blade(P, [0.08 * s, 1.66, -0.012], [0.11 * s, 1.7, -0.03], 0.012, 0.003, [1.0 * s, 0, 0.4], 0.005), 0.006)   # pointed ear tips
    m.add(ell(P, [0, 1.63, 0.112], [0.016, 0.014, 0.014]), 0.01)                       # a round red nose
    m.tag(1, SH.lips_mask_sdf(P, v) if hasattr(SH, "lips_mask_sdf") else ell(P, [0, 1.599, 0.081], [0.023, 0.013, 0.011]))
    return m

HEADS = {"goblin": goblin, "orc": orc, "troll": troll, "minotaur": minotaur, "lich": lich, "demon": demon, "imp": imp, "kobold": kobold, "golem": golem, "gnome": gnome}
BOX = {"minotaur": [[-0.25, 1.45, -0.13], [0.25, 1.93, 0.23]], "demon": [[-0.16, 1.45, -0.2], [0.16, 1.98, 0.13]], "kobold": [[-0.12, 1.45, -0.16], [0.12, 1.76, 0.21]],
       "goblin": [[-0.23, 1.45, -0.13], [0.23, 1.79, 0.16]], "imp": [[-0.22, 1.45, -0.12], [0.22, 1.84, 0.13]], "troll": [[-0.19, 1.45, -0.14], [0.19, 1.78, 0.18]],
       "orc": [[-0.16, 1.45, -0.13], [0.16, 1.79, 0.13]]}

# ---------- hands ----------
def claw(P):
    """a gnarled monster hand: long knobbly fingers, dark claws"""
    m = M(P); ax = AX
    m.add(ell(P, [ax + 0.006, 0.888, 0.006], [0.015, 0.038, 0.034]), 0.008)
    m.add(cap(P, [ax + 0.004, 0.955, 0.002], [ax + 0.004, 0.925, 0.004], 0.018, 0.017), 0.01)
    FL = [0.085, 0.094, 0.088, 0.07]; FZ = [0.025, 0.0085, -0.0075, -0.022]; FR = [0.0085, 0.009, 0.0085, 0.0074]
    claws = None
    for f in range(4):
        z, L, r = FZ[f], FL[f], FR[f]
        b0 = np.array([ax + 0.008, 0.85, z * 0.95]); curl = 0.016 + 0.003 * f
        j1 = b0 + [-0.004, -L * 0.42, z * 0.1]; j2 = j1 + [-curl, -L * 0.28, z * 0.05]; tip = j2 + [-curl * 1.3, -L * 0.2, z * 0.03]
        m.add(ell(P, b0, [r * 1.25, r * 1.05, r * 1.15]), 0.004)
        for a, b, ra, rb in [(b0, j1, r, r * 0.8), (j1, j2, r * 0.8, r * 0.75), (j2, tip, r * 0.75, r * 0.6)]:
            m.add(cap(P, a, b, ra, rb), 0.002)
        for j in (j1, j2): m.add(ell(P, j + [0.002, 0, 0], [r * 1.05, r * 0.95, r * 1.02]), 0.002)   # knobbly joints
        c = cap(P, tip + [0.001, 0.004, 0], tip + [-0.014, -0.016, 0.0], r * 0.62, 0.0006); claws = c if claws is None else np.minimum(claws, c)
    t0 = np.array([ax - 0.004, 0.9, 0.027]); t1 = t0 + [-0.004, -0.032, 0.022]; t2 = t1 + [-0.005, -0.028, 0.008]; t3 = t2 + [-0.006, -0.02, 0.0]
    m.add(ell(P, t0 + [0, -0.008, 0.004], [0.012, 0.02, 0.014]), 0.008)
    m.add(cap(P, t0, t1, 0.012, 0.0095), 0.004); m.add(cap(P, t1, t2, 0.0095, 0.0085), 0.003); m.add(cap(P, t2, t3, 0.0085, 0.006), 0.002)
    c = cap(P, t3 + [0, 0.004, 0], t3 + [-0.012, -0.015, 0.002], 0.0055, 0.0006); claws = np.minimum(claws, c)
    m.add(claws, 0.0015); m.tag(5, claws + 0.0008)
    return m

def bone(P):
    """a skeleton's hand: carpals, separate metacarpals and phalanges, knuckle heads"""
    m = M(P); ax = AX
    m.add(ell(P, [ax + 0.005, 0.925, 0.003], [0.012, 0.012, 0.02]), 0.006)                    # carpals
    m.add(cap(P, [ax + 0.004, 0.96, 0.0], [ax + 0.004, 0.93, 0.003], 0.007, 0.008), 0.006)   # the wrist bones
    FL = [0.068, 0.076, 0.072, 0.058]; FZ = [0.023, 0.008, -0.007, -0.021]
    for f in range(4):
        z, L = FZ[f], FL[f]
        m0 = np.array([ax + 0.005, 0.915, z * 0.5]); b0 = np.array([ax + 0.007, 0.852, z * 0.95]); curl = 0.012 + 0.003 * f
        j1 = b0 + [-0.004, -L * 0.44, z * 0.08]; j2 = j1 + [-curl * 0.8, -L * 0.28, z * 0.05]; tip = j2 + [-curl * 1.2, -L * 0.2, z * 0.03]
        m.add(cap(P, m0, b0, 0.0035, 0.004), 0.002)
        for a, b in [(b0, j1), (j1, j2), (j2, tip)]:
            m.add(cap(P, a, b, 0.0036, 0.003), 0.0015); m.add(ell(P, a, [0.0052, 0.0048, 0.0052]), 0.0015)
    t0 = np.array([ax - 0.002, 0.915, 0.016]); t1 = t0 + [-0.004, -0.03, 0.02]; t2 = t1 + [-0.004, -0.026, 0.008]; t3 = t2 + [-0.003, -0.02, 0.002]
    for a, b in [(t0, t1), (t1, t2), (t2, t3)]:
        m.add(cap(P, a, b, 0.0042, 0.0034), 0.0015); m.add(ell(P, a, [0.0055, 0.005, 0.0055]), 0.0015)
    m.d = m.d + bumps(P, 0.0004, 150)
    return m

def stone(P):
    """a golem's hand: a block of a palm, three thick stone fingers and a thumb"""
    m = M(P); ax = AX
    m.add(rbox(P, [ax + 0.006, 0.885, 0.005], [0.022, 0.045, 0.042], 0.01))
    m.add(rbox(P, [ax + 0.004, 0.94, 0.003], [0.022, 0.022, 0.03], 0.008), 0.008)
    for z in (0.024, 0.0, -0.024):
        b0 = np.array([ax + 0.008, 0.84, z]); j1 = b0 + [-0.006, -0.04, 0]; tip = j1 + [-0.018, -0.032, 0]
        m.add(rbox(P, (b0 + j1) / 2, [0.0125, 0.022, 0.0105], 0.004), 0.004)
        m.add(rbox(P, (j1 + tip) / 2 + [0.003, 0, 0], [0.0115, 0.019, 0.0098], 0.004), 0.004)
    t0 = np.array([ax - 0.008, 0.9, 0.035]); m.add(rbox(P, t0 + [-0.004, -0.02, 0.012], [0.011, 0.024, 0.011], 0.004), 0.006)
    rng = np.random.default_rng(5)
    for _ in range(6): m.cut(rbox(P, rng.uniform([ax - 0.02, 0.8, -0.04], [ax + 0.03, 0.96, 0.05]), rng.uniform(0.004, 0.009, 3), 0.001), 0.001)
    m.d = m.d + bumps(P, 0.0016, 70)
    return m

HANDS = {"claw": claw, "bone": bone, "stone": stone}

def sdf(nm):
    f = HEADS.get(nm) or HANDS.get(nm)
    return lambda P: f(P).d

def mats(nm, V):
    """material id per vertex of a finished mesh"""
    f = HEADS.get(nm) or HANDS.get(nm); m = f(V.reshape(-1, 1, 1, 3))
    out = np.zeros(len(V), np.uint8)
    for i, d in m.tags: out[d.reshape(-1) < 0.0007] = i
    return out, getattr(m, "eye", None)

if __name__ == "__main__":
    which = sys.argv[1:] or list(HEADS) + list(HANDS)
    for k in which:
        if k in HANDS: build("hand_" + k, sdf(k), [[0.22, 0.74, -0.05], [0.335, 0.98, 0.08]], 0.0007)
        else: build("mon_" + k, sdf(k), BOX.get(k, [[-0.12, 1.45, -0.13], [0.12, 1.8, 0.13]]), 0.0012 if k not in ("minotaur", "demon", "goblin", "imp") else 0.0014)
