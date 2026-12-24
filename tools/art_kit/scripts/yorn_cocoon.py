"""The stone cocoons of the Yornlands: one cocoon in five stages (docs/Yornlands_Pack.md, 3).
   blender -b --python tools/art_kit/scripts/yorn_cocoon.py -- <out_dir> [texture px, 1024] [samples a side, 2]
Writes cocoon_stage1..5.glb and the textures they share: cocoon_<shell|core>_<albedo|normal|orm>.png, and for each stage its
own light, cocoon_stage<k>_<shell|core>_emission.png. The .glb files name the pictures, they don't carry copies.

How: a sleeping mass, stone ribs folded round it from the spine to the chest, a row of plates down the back and over the
head, rubble at the foot, all as signed distances (metres, +Y up, the chest looks along -Z). The shell is cut into pieces along
the plates' joints; each piece is meshed, thinned and unwrapped once, and its textures are worked out texel by texel from the
same distances (no high mesh). A stage only moves the pieces: 1 shut, 2-4 they lift and draw apart from the light inside,
5 the upper ones lie on the ground round the heart. So every stage is the same stone."""
import heapq, json, math, mmap, os, struct, sys, time, traceback
import bpy, numpy as np, openvdb
F = np.float32
ARG = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = ARG[0] if ARG else "/tmp/yorn_cocoon"
TEX = int(ARG[1]) if len(ARG) > 1 else 1024
SS = int(ARG[2]) if len(ARG) > 2 else 2
TRIS = dict(foot=1500, shell=6750, veil=420, heart=700)       # at most 9,000 a stage
HEART = np.array([.04, 1.36, -.22], F)                          # the middle of the yornheart: where a light belongs
SHELL, FLOOR = .22, .32                                        # how thick the stone is under the plates; where the hollow ends below


# ---------------- noise and distances
def nrm(v): v = np.asarray(v, F); return v / max(float(np.linalg.norm(v)), 1e-9)
def unit(a): return a / np.maximum(np.linalg.norm(a, axis=1, keepdims=True), 1e-9)
def ss(a, b, x): t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
def mix(a, b, t): t = np.asarray(t, F)[:, None]; return a * (1 - t) + np.asarray(b, F) * t
def smin(a, b, k): h = np.clip(.5 + .5 * (b - a) / k, 0, 1); return b + (a - b) * h - k * h * (1 - h)
def smax(a, b, k): return -smin(-a, -b, k)
def smax_all(L, k):
    d = L[0]
    for x in L[1:]: d = smax(d, x, k)
    return d
def ell(P, c, r):
    r = np.asarray(r, F); q = (P - np.asarray(c, F)) / r; a = np.linalg.norm(q, axis=1)
    return a * (a - 1) / np.maximum(np.linalg.norm(q / r, axis=1), 1e-9)
def cone(P, a, b, r0, r1):
    a = np.asarray(a, F); d = np.asarray(b, F) - a; t = np.clip(((P - a) @ d) / float(d @ d), 0, 1)
    return np.linalg.norm(P - a - t[:, None] * d, axis=1) - (r0 + (r1 - r0) * t)
def hsh(x, y, z, s):
    h = (x * 73856093) ^ (y * 19349663) ^ (z * 83492791) ^ ((s * 2654435761) & 0x7fffffff); h = (h ^ (h >> 13)) * 1274126177
    return ((h ^ (h >> 16)) & 0xFFFFFF).astype(F) / F(0xFFFFFF)
def vn(P, f, s=0):   # smooth noise, -1..1
    Q = P * np.asarray(f, F); I = np.floor(Q).astype(np.int64); T = (Q - I).astype(F); T = T * T * (3 - 2 * T); o = 0
    for a in (0, 1):
        for b in (0, 1):
            for c in (0, 1):
                w = (T[:, 0] if a else 1 - T[:, 0]) * (T[:, 1] if b else 1 - T[:, 1]) * (T[:, 2] if c else 1 - T[:, 2])
                o = o + w * hsh(I[:, 0] + a, I[:, 1] + b, I[:, 2] + c, s)
    return o * 2 - 1
def fbm(P, f, o=3, s=0, g=.5):
    a, r, f = 1.0, 0, np.asarray(f, F)
    for i in range(o): r = r + a * vn(P, f, s + i * 17); a *= g; f = f * 2.03
    return r
def cells(P, f, s=0, n=None):
    """jittered cells: distance to the nearest point, to the next one less that (or, on a surface that faces n, the way along it to the line
    between the two), the cell's own number, its tilted face"""
    Q = (P * np.asarray(f, F)).astype(F); I = np.floor(Q).astype(np.int64); T = (Q - I).astype(F); d1 = np.full(len(P), 9, F); d2 = d1.copy()
    r = 0 * d1; A = np.zeros((len(P), 3), F); B = A.copy(); K = 1 / F(255)
    for a in (-1, 0, 1):
        for b in (-1, 0, 1):
            for c in (-1, 0, 1):
                h = (hsh(I[:, 0] + a, I[:, 1] + b, I[:, 2] + c, s) * 0xFFFFFF).astype(np.int32)
                x, y, z = T[:, 0] - a - (h & 255) * K, T[:, 1] - b - (h >> 8 & 255) * K, T[:, 2] - c - (h >> 16) * K; d = x * x + y * y + z * z
                m = d < d1
                if n is not None: k = ~m & (d < d2); B[m] = A[m]; B[k] = np.stack([x[k], y[k], z[k]], 1)
                d2 = np.where(m, d1, np.minimum(d2, d)); d1 = np.where(m, d, d1); r = np.where(m, h, r); A[m] = np.stack([x[m], y[m], z[m]], 1)
    if n is None: e = np.sqrt(d2) - np.sqrt(d1)
    else:      # none where it lies along the surface: a blot, not a line
        g = np.maximum(np.linalg.norm(A - B, axis=1), 1e-3); k = 1 - (((A - B) * n).sum(1) / g) ** 2
        e = (d2 - d1) / (2 * g) / np.sqrt(np.maximum(k, .02)) + .1 * ss(.35, .12, k)
    i = r.astype(np.int64); tilt = np.stack([hsh(i, i >> 7, i >> 3, s + 7 + k) for k in range(3)], 1)
    return np.sqrt(d1), e, hsh(i, i >> 5, i >> 11, s + 3), (A * tilt).sum(1) * 2 - A.sum(1)
def facet(P, f, s=0): _, e, _, h = cells(P, f, s); return h * np.clip(e * 5, 0, 1)   # chipped stone: every cell a small tilted face


def par(fn, P, n=20000):
    """fn over all of P, by four processes: numpy's own threads only get in each other's way here"""
    one = fn(P[:8]); many = isinstance(one, tuple); one = one if many else (one,); kids = []
    shared = lambda o: np.frombuffer(mmap.mmap(-1, max(len(P) * o[:1].nbytes, 1)), o.dtype, len(P) * o[:1].size)
    out = [shared(o).reshape((len(P),) + o.shape[1:]) for o in one]
    for k in range(4):
        kid = os.fork()
        if kid: kids.append(kid); continue
        bad = 1
        try:
            for i in range(k * n, len(P), 4 * n):
                r = fn(P[i:i + n])
                for o, v in zip(out, r if many else (r,)): o[i:i + n] = v
            bad = 0
        except Exception: traceback.print_exc()
        finally: sys.stderr.flush(); os._exit(bad)
    assert not any([os.waitpid(k, 0)[1] for k in kids]), "a worker failed, see above"
    return tuple(out) if many else out[0]


# ---------------- the shape
MASS = [   # the sleeper: middle, half sizes, how softly it melts into the rest
    ((0, .45, .05), (1.02, .85, .98), 0),
    ((0, 1.20, .24), (.97, .88, .96), .3),
    ((.04, 1.88, .28), (.88, .74, .86), .3),
    ((.11, 2.40, .16), (.50, .54, .60), .22),
    ((.17, 2.78, -.10), (.27, .36, .36), .22),
    ((.18, 2.62, -.42), (.27, .34, .30), .2),
    ((.14, 2.12, -.56), (.30, .56, .32), .2),
    ((.06, 1.62, -.56), (.40, .60, .36), .2),
]
FOOT = ((0, -.10, 0), (1.74, .46, 1.68))
AX = np.array([[-1, 0, .03], [0, 0, .03], [1.3, 0, .14], [2.1, .07, .10], [2.6, .15, -.05], [4, .18, -.2]], F)   # height -> the middle line the ribs go round
def mass(P):
    d = ell(P, *FOOT)
    for i, (c, r, k) in enumerate(MASS): d = smin(d, ell(P, c, r), k if i else .55)
    return d
def grad(f, P, e=.004):
    E = np.array([[1, -1, -1], [-1, -1, 1], [-1, 1, -1], [1, 1, 1]], F); return unit(sum(f(P + k * F(e))[:, None] * k for k in E))
def on(th, y, up, z0):   # the spot of the mass in this direction from its middle: degrees from the chest, height, degrees upward
    a, e = math.radians(th), math.radians(up); d = np.array([math.sin(a) * math.cos(e), math.sin(e), -math.cos(a) * math.cos(e)], F)
    p = np.array([0, y, z0], F) + d * 2.5
    for _ in range(80): p = p - d * float(mass(p[None].astype(F))[0]) * .8
    return p, grad(mass, p[None].astype(F))[0]

def turn(a, deg):
    a = nrm(a); t = math.radians(deg); K = np.array([[0, -a[2], a[1]], [a[2], 0, -a[0]], [-a[1], a[0], 0]], F)
    return np.eye(3, dtype=F) + math.sin(t) * K + (1 - math.cos(t)) * K @ K
class Thorn:   # a stone thorn with a keel, standing on a plate: five hewn sides, a broken tip
    def __init__(s, c, d, keel, L, r, seed):
        g = np.random.default_rng(seed); d = nrm(d); x = nrm(keel - d * (keel @ d)); y = np.cross(d, x); s.c, s.rad = c + d * L * .4, L; N = []
        for k in range(5):
            a = math.radians(72 * k + g.uniform(-15, 15)); b = r / math.hypot(math.cos(a) / 1.7, math.sin(a))
            n = nrm((x * math.cos(a) + y * math.sin(a)) * L + d * b); N.append((n, n @ (c + d * L)))
        for n, k in ((nrm(d + x * g.uniform(-.5, .5) + y * g.uniform(-.5, .5)), .84), (-d, -.4)): N.append((n, n @ (c + d * L * k)))
        s.N, s.q = np.stack([n for n, _ in N]).astype(F), np.array([q for _, q in N], F)
    def sdf(s, P): q = P @ s.N.T - s.q; return smax_all([q[:, i] for i in range(7)], .02)
class Slab:   # a plate of the back or the head: hewn faces on a bent slab, an angular outline
    cut = None
    def __init__(s, n, at, a, b, down=(0, -1, 0), tilt=14, Ru=None, taper=.12, out=.1, seed=0, z0=.05, t=.2, thorn=None):
        g = np.random.default_rng(seed * 7 + 3); c, w = on(*at, z0); v = np.asarray(down, F); v = nrm(v - w * (v @ w)); u = nrm(np.cross(v, w))
        T = math.radians(tilt); w = nrm(w * math.cos(T) - v * math.sin(T)); v = nrm(np.cross(w, u))
        s.n, s.c, s.R, s.a, s.b, s.t = n, (c + w * out).astype(F), np.stack([u, v, w]).astype(F), a, b, t
        s.Ru, s.Rv, s.rad = Ru or a * 1.35, b * 2.4, math.hypot(a, b) + t + .1; s.top = []; s.side = []; D = math.hypot(a, b)
        for x0 in (-.62, -.22, .22, .62):      # planes that touch the bent slab at a few spots; none in the middle line, where a ridge runs
            for y0 in (-.62, 0, .62):
                x, y = (x0 + g.uniform(-.12, .12)) * a, (y0 + g.uniform(-.2, .2)) * b
                w0 = -x * x / (2 * s.Ru) - y * y / (2 * s.Rv) + g.uniform(-.014, .014)
                p, q = -x / s.Ru + g.uniform(-.06, .06), -y / s.Rv + g.uniform(-.06, .06); k = 1 / math.sqrt(1 + p * p + q * q)
                s.top.append((-p * k, -q * k, k, (p * x + q * y - w0) * k))
        for an, r in ((0, a), (180, a), (90, b), (270, b), (48, .8 * D * (1 - taper)), (132, .8 * D * (1 - taper)), (228, .86 * D), (312, .86 * D)):
            q = math.radians(an + g.uniform(-13, 13)); s.side.append((math.cos(q), math.sin(q), r * g.uniform(.88, 1.12)))
        s.thorns = []
        if thorn:
            x, y, L, r = thorn; x *= a; y *= b
            foot = s.c + np.array([x, y, -x * x / (2 * s.Ru) - y * y / (2 * s.Rv)], F) @ s.R
            s.thorns = [Thorn(foot, s.R[2] + s.R[1] * .30, s.R[1], L, r, seed + 70)]
    def uv(s, P): q = (P - s.c) @ s.R.T; return q[:, 0], q[:, 1], q[:, 2]
    def edge(s, u, v): return smax_all([u * x + v * y - r for x, y, r in s.side], .04)
    def sdf(s, P, m):
        u, v, w = s.uv(P); d = smax(smax_all([u * x + v * y + w * z + q for x, y, z, q in s.top], .02), s.edge(u, v), .03)
        d = smax(d, (-u * u / (2 * s.Ru) - v * v / (2 * s.Rv) - s.t - w) * .8, .04)
        for h in s.thorns: d = smin(d, h.sdf(P), .035)
        return d
    def rings(s, P):   # it grew outward from its middle, ring by ring: coarse, fine, how much the fine ones show
        u, v, _ = s.uv(P); e = s.edge(u, v); return -e / .085, -e / .031, 1
    def frame(s): return s.c, s.R[2], s.R[1], s.b * 1.8   # middle, out, towards the free edge, length

class Rib:   # a long plate laid round the body from the spine to the chest, like a finger of a closed fist
    L = 2.4
    def __init__(s, n, side, y0, y1, W, tip, h, seed, root=160, cut=None, thorns=()):
        g = np.random.default_rng(seed); s.n, s.side, s.y0, s.y1, s.W, s.tip, s.h, s.root, s.cut = n, side, y0, y1, W, tip, h, root, cut
        s.c, s.rad, s.thorns = np.array([0, (y0 + y1) / 2, .1], F), 1.75, []
        s.kx, s.kc, s.kw = np.linspace(-.2, 1.2, 12), g.uniform(-.05, .05, 12), g.uniform(-.075, .05, 12)
        for t, q, L, r in thorns:   # they lean back along the plate, away from the chest
            a = (tip + (root - tip) * t) * side; y = float(s.mid(t)) - q * W; c, w = on(a, y, 0, .1); b = on(a + 4 * side, y, 0, .1)[0] - c
            s.thorns.append(Thorn(c + w * h * .55, w + nrm(b) * .55 + np.array([0, .22, 0], F), nrm(b), L, r, seed + int(t * 100)))
    def tq(s, P):   # along it (0 the tip, 1 the root), down across it, its half width there
        y = P[:, 1]; dx, dz = P[:, 0] - np.interp(y, AX[:, 0], AX[:, 1]), np.interp(y, AX[:, 0], AX[:, 2]) - P[:, 2]
        th = np.degrees(np.arctan2(dx, dz)) * s.side; t = (np.where(th < -90, th + 360, th) - s.tip) / (s.root - s.tip)
        W = s.W * (1 - (1 - np.clip(t / .42, 0, 1)) ** 2 * .72) + np.interp(t, s.kx, s.kw) * np.clip(t * 4, 0, 1)
        return t.astype(F), (s.mid(t) - y).astype(F), W.astype(F)
    def mid(s, t): return s.y0 + (s.y1 - s.y0) * np.clip(t, 0, 1) ** 1.05 + np.interp(t, s.kx, s.kc)
    def sdf(s, P, m):
        t, q, W = s.tq(P)
        h = np.interp(q / np.maximum(W, .05), [-1.3, -1, -.2, .45, 1, 1.3], [-.35, -.15, .55, 1.12, .80, .70])      # thickest near its lower rim
        h = s.h * h * (.55 + .45 * np.clip(t * 3.5, 0, 1))
        d = smax((m - h.astype(F)) * .9, smax(smax((np.abs(q) - W) * .9, -t * s.L, .05), (t - 1) * s.L, .05), .035)
        for x in s.thorns: d = smin(d, x.sdf(P), .035)
        return d
    def across(s, P, i):   # where it breaks in two
        return ((s.tq(P)[0] - s.cut) * s.L + .06 * vn(P, 3.7, 400 + i) + .02 * vn(P, 12, 420 + i)).astype(F)
    def rings(s, P):   # the fine ones cross the others, so only at its rims, or it looks woven
        t, q, W = s.tq(P); return t * s.L / .115 + .25 * q / .115, q / .034, ss(.5, .95, np.abs(q) / np.maximum(W, .05))
    def frame(s, lo=0., hi=1., tip=False):
        t = (lo + hi) / 2; p = []
        for k in (t, t - .03): a = math.radians((s.tip + (s.root - s.tip) * k) * s.side); y = float(s.mid(k)); p.append((y, a))
        y, a = p[0]; c, n = on(math.degrees(a), y, 0, .1); d = on(math.degrees(p[1][1]), p[1][0], 0, .1)[0] - c
        down = nrm(np.cross(n, d) * -s.side); f = nrm(nrm(d) * .85 + down * .5) if tip else down
        return c, n, nrm(f - n * (f @ n)), (hi - lo) * s.L * .9 if tip else s.W * 2

class Rock:   # a boulder: the block between a dozen planes
    def __init__(s, c, r, seed):
        g = np.random.default_rng(seed); o = np.linalg.qr(g.normal(size=(3, 3)))[0]; N = unit(np.concatenate([g.normal(size=(8, 3)), o, -o]))
        s.c, s.N, s.r, s.rad = np.asarray(c, F), N.astype(F), (r * g.uniform(.62, 1, 14)).astype(F), r * 1.5
    def sdf(s, P): q = (P - s.c) @ s.N.T - s.r; return smax_all([q[:, i] for i in range(14)], .02)

PL = [
    # plates down the back, over the head and before the face; then the ribs, right and left, from the head down
    Slab("D1", (180, .60, 0), .56, .44, seed=1, out=.10),
    Slab("D2", (184, 1.08, 0), .58, .46, seed=2, tilt=16, out=.13, thorn=(.05, .1, .34, .13)),
    Slab("D3", (176, 1.58, 0), .56, .46, seed=3, tilt=17, out=.14, thorn=(-.08, .1, .46, .16)),
    Slab("D4", (181, 2.06, 8), .52, .46, seed=4, tilt=17, out=.13, Ru=.55, thorn=(.06, .05, .60, .19)),
    Slab("D5", (175, 2.2, 36), .46, .42, seed=5, tilt=17, Ru=.42, thorn=(-.05, .1, .62, .18)),
    Slab("D6", (184, 2.5, 56), .36, .40, down=(0, -1, .6), seed=6, tilt=16, out=.08, Ru=.26, z0=-.06, thorn=(.08, .15, .42, .13)),
    Slab("H1", (2, 2.60, 62), .33, .38, down=(0, -.5, -1), seed=8, tilt=13, out=.07, Ru=.25, z0=-.20),
    Slab("H2", (6, 2.50, 4), .34, .42, seed=9, out=.07, Ru=.30, z0=-.3),
    Slab("H3", (2, 1.98, 0), .31, .46, tilt=12, taper=.42, seed=7, Ru=.30, t=.26, out=.06, z0=-.3),
    Rib("RZ", 1, 2.16, 2.86, .25, 34, .13, 40, 150, thorns=((.42, .3, .30, .11),)),
    Rib("LZ", -1, 2.10, 2.82, .25, 30, .13, 50, 150, thorns=((.52, .25, .38, .13),)),
    Rib("RA", 1, 1.62, 2.42, .27, 12, .21, 41, cut=.50, thorns=((.30, .3, .34, .13), (.72, .1, .60, .18))),
    Rib("RB", 1, 1.08, 2.00, .31, -13, .18, 42, cut=.44, thorns=((.27, .35, .26, .11), (.70, .3, .40, .14))),
    Rib("RC", 1, .62, 1.54, .31, 4, .18, 43, cut=.54, thorns=((.36, .35, .26, .11), (.78, .3, .30, .12))),
    Rib("RD", 1, .26, 1.06, .28, 22, .17, 44, thorns=((.55, .3, .17, .08),)),
    Rib("LA", -1, 1.52, 2.36, .29, 5, .21, 51, cut=.46, thorns=((.24, .3, .30, .12), (.66, .05, .70, .20))),
    Rib("LB", -1, .96, 1.86, .32, 2, .18, 52, cut=.55, thorns=((.38, .3, .36, .14), (.78, .25, .30, .11))),
    Rib("LC", -1, .46, 1.38, .32, -12, .18, 53, cut=.45, thorns=((.66, .3, .34, .13),)),
    Rib("LD", -1, .12, .88, .27, 30, .17, 54, thorns=((.42, .3, .16, .08),)),
]
NP = len(PL); RK = []; _g = np.random.default_rng(12)
for i in range(40):   # rubble: every third a big block leaning on the body
    a, big = i * 2.39996, i % 3 == 0; q = _g.uniform(.26, .44) if big else _g.uniform(.10, .25)
    r = _g.uniform(1.10, 1.45) if big else _g.uniform(1.30, 1.90)
    RK.append(Rock((r * math.sin(a), _g.uniform(.02, .20) if big else _g.uniform(-.04, .08), -r * math.cos(a) * .97), q, 100 + i))
# the pieces the shell breaks into: a plate, or the tip half (1) or root half (-1) of a rib; the last is the foot, which never moves
PIECES = [(i, k) for i, p in enumerate(PL) for k in ((1, -1) if p.cut else (0,))] + [(NP, 0)]
NAME = [("foot" if i == NP else PL[i].n) + {0: "", 1: "f", -1: "b"}[k] for i, k in PIECES]
print("shape", len(PIECES), "pieces", flush=True)


def solid(P, near, fine=True):
    """the whole shut cocoon at P: its distance, each plate's own distance (the last: the foot's), the mass, the point as the shape sees it.
    near: the plates and boulders that can matter here. fine: with the chips a triangle can't hold"""
    Q = (P + np.stack([vn(P, 3.1, 40 + i) * .028 + vn(P, 8.3, 50 + i) * .010 for i in range(3)], 1)).astype(F); m = mass(Q)
    d = m - .045 * facet(Q, 2.0, 60); S = np.full((len(P), NP + 1), 9, F)
    for i in near[0]:
        p = PL[i]; a = np.nonzero(((Q - p.c) ** 2).sum(1) < (p.rad + .45) ** 2)[0]
        if len(a): S[a, i] = p.sdf(Q[a], m[a]); d[a] = smin(d[a], S[a, i], .03)
    f = smax(ell(Q, *FOOT), Q[:, 1] - .5, .05)
    for i in near[1]:
        a = np.nonzero(((Q - RK[i].c) ** 2).sum(1) < (RK[i].rad + .3) ** 2)[0]
        if len(a): r = RK[i].sdf(Q[a]); d[a] = smin(d[a], r, .03); f[a] = np.minimum(f[a], r)
    S[:, NP] = f
    if fine:
        r = .35 + .65 * ss(-.15, .45, fbm(P, 1.7, 2, 75))
        d = d - .030 * facet(P, 4.6, 61) * (.4 + .6 * r) - r * (.020 * facet(P, 9.5, 63) + .009 * facet(P, 21., 64))
    return d, S, m, Q
def owner(P, S, near, d):   # the plates' distances with a ragged edge to them (smooth deep in the joint, where nobody looks): the smallest owns the point
    L = S.copy(); a = 1 - .8 * ss(.04, .16, -d)
    for i in list(near[0]) + [NP]: L[:, i] += a * (.03 * vn(P, 4.3, 200 + i) + .012 * vn(P, 13., 300 + i))
    return L
def hollow(m, P): return smax(m + SHELL, FLOOR - P[:, 1], .12)   # below 0: the room inside the shell
def border(P, S, Q, near, piece, d):   # below 0 inside this piece's share of the shell, 0 where it breaks from the next
    i, k = piece; L = owner(P, S, near, d); own = L[:, i].copy(); L[:, i] = 9; w = (own - L.min(1)) * .5
    return smax(w, k * PL[i].across(Q, i), .01) if k else w
def piece_at(P, near, piece, fine=True):   # the piece's distance, and the three it is made of: outside, joint, hollow
    b, S, m, Q = solid(P, near, fine); w = border(P, S, Q, near, piece, b); h = -hollow(m, P)
    return smax(smax(b, w, .018), h, .018), b, w, h
ALL = (range(NP), range(len(RK)))
def veil_at(P):   # the skin of light inside, stages 1-4
    m = mass(P); return smax(m + SHELL + .09 + .03 * vn(P, 3.0, 90) + .012 * vn(P, 9., 91), FLOOR + .10 - P[:, 1], .15)
VEINS = [(HEART + np.array(a, F) * .8, np.array(b, F), r) for a, b, r in (   # the heart's end, the shell's end, how thick
    ((.20, .05, .1), (.74, 1.02, .15), .075), ((-.22, 0, .08), (-.78, .92, .05), .08), ((.05, -.25, .15), (.22, .42, .55), .085),
    ((-.08, -.25, .1), (-.30, .40, .45), .08), ((.10, -.3, -.05), (.42, .40, -.42), .07), ((-.12, -.3, -.05), (-.36, .42, -.50), .07),
    ((.02, .05, .22), (.06, 1.30, 1.00), .075))]
def heart_at(P):   # the yornheart as the open shell shows it: two lobes and a point, hewn like crystal, held by stone veins
    q = (P + np.stack([vn(P, 5., 95 + i) for i in range(3)], 1) * .02).astype(F) - HEART; q = q @ (turn((0, 0, 1), -20) @ turn((0, 1, 0), 38))
    d = smin(ell(q, (-.13, .07, 0), (.23, .27, .22)), ell(q, (.15, .04, .02), (.21, .25, .21)), .07)
    d = smin(d, ell(q, (.01, -.20, 0), (.16, .30, .16)), .10) - .055 * facet(P, 4.2, 96)
    bent = (P + np.stack([vn(P, 3.5, 98 + i) for i in range(3)], 1) * .06).astype(F); v = np.full(len(P), 9, F)
    for a, b, r in VEINS: v = np.minimum(v, cone(bent, a, b, r * .75, r * 1.25))
    v = v - .022 * facet(P, 7., 97); return smin(d, v, .05), d, v


# ---------------- meshes
def mesh_of(f, lo, hi, h, tris, name, keep=None):
    """the surface f = 0 in the box, thinned to about that many triangles. keep(P): 1 where they are well spent, 0 where few will do"""
    lo = np.asarray(lo, F); n = [int(math.ceil((b - a) / h)) + 1 for a, b in zip(lo, hi)]
    G = np.stack(np.meshgrid(*[lo[i] + np.arange(n[i], dtype=F) * F(h) for i in range(3)], indexing="ij"), -1).reshape(-1, 3)
    g = openvdb.FloatGrid(background=1.); g.copyFromArray(par(f, G).reshape(n).astype(F)); v, _, q = g.convertToPolygons(isovalue=0., adaptivity=0.)
    v = (v * h + lo).astype(F)
    me = bpy.data.meshes.new(name); me.from_pydata(v.tolist(), [], q.tolist()); ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob); bpy.context.view_layer.objects.active = ob; ob.select_set(True)
    # the biggest part stays, crumbs of a pixel or two go
    bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="SELECT"); bpy.ops.mesh.separate(type="LOOSE")
    bpy.ops.object.mode_set(mode="OBJECT")
    parts = sorted(bpy.context.selected_objects, key=lambda o: -len(o.data.vertices)); ob = parts[0]
    for o in parts[1:]: bpy.data.objects.remove(o)
    ob.name = name; bpy.context.view_layer.objects.active = ob; ob.select_set(True); me = ob.data
    if keep is not None:
        v = np.empty(len(me.vertices) * 3, F); me.vertices.foreach_get("co", v); k = np.clip(1.02 - keep(v.reshape(-1, 3)), .02, 1)
        vg = ob.vertex_groups.new(name="spare")
        for lv in np.unique((k * 4).round()): vg.add(np.nonzero((k * 4).round() == lv)[0].tolist(), max(.02, float(lv) / 4), "REPLACE")
    ob.modifiers.new("t", "TRIANGULATE"); bpy.ops.object.modifier_apply(modifier="t"); m = ob.modifiers.new("d", "DECIMATE")
    m.ratio = min(1., tris / max(len(me.polygons), 1)); m.use_collapse_triangulate = True
    if keep is not None: m.vertex_group = "spare"; m.vertex_group_factor = 8.
    bpy.ops.object.modifier_apply(modifier="d"); ob.select_set(False); return ob
def tri_arrays(ob):
    me = ob.data; v = np.empty(len(me.vertices) * 3, F); me.vertices.foreach_get("co", v); f = np.empty(len(me.polygons) * 3, np.int32)
    me.polygons.foreach_get("vertices", f); return v.reshape(-1, 3), f.reshape(-1, 3)


def build():
    """every part as one thinned mesh. Gives the parts [(name, piece number or 'veil'/'heart', near)], and for all of them together: corners,
    triangles, each triangle's part and kind (0 outside, 1 joint, 2 hollow)"""
    G = [np.arange(a, b, .055) for a, b in ((-2.2, 2.2), (-.3, 3.5), (-2.2, 2.2))]; G = np.stack(np.meshgrid(*G, indexing="ij"), -1).reshape(-1, 3).astype(F)
    G = G[np.abs(par(mass, G)) < .55]
    def look(P):
        d, S, m, Q = solid(P, ALL, False); L = owner(P, S, ALL, d); o = L.argmin(1); a = np.zeros(len(P), np.int8)
        for i, p in enumerate(PL):
            if p.cut: k = o == i; a[k] = np.where(p.across(Q[k], i) < 0, 1, -1)
        return d, hollow(m, P), o, a, S
    d, hw, o, a, S = par(look, G); inn = (d < .02) & (hw > -.05); parts, obs = [], []
    area = np.array([((o == i) & (a == k) & inn & (d > -.05)).sum() for i, k in PIECES], F)
    share = np.append(area[:-1] / area[:-1].sum() * TRIS["shell"], TRIS["foot"])
    for n, (i, k) in enumerate(PIECES):
        w = (o == i) & (a == k) & inn; P = G[w]; lo, hi = P.min(0) - .09, P.max(0) + .09; lo[1] = max(lo[1], -.26 if i == NP else -.12)
        near = ([j for j in range(NP) if j == i or S[w][:, j].min() < .22],
                [j for j, r in enumerate(RK) if (np.maximum(np.maximum(lo - r.c, r.c - hi), 0) < r.rad).all()])
        def f(Q, near=near, pc=(i, k)):
            v = piece_at(Q, near, pc, False)[0]; return smax(v, -.24 - Q[:, 1], .01) if pc[0] == NP else v
        def outside(Q, near=near, pc=(i, k)): return 1 - ss(.02, .09, -par(lambda q: piece_at(q, near, pc, False)[1], Q))
        parts.append((NAME[n], n, near)); obs.append(mesh_of(f, lo, hi, .024 if i == NP else .02, share[n], NAME[n], keep=outside))
    parts.append(("veil", "veil", None)); obs.append(mesh_of(veil_at, (-1.1, .2, -1.1), (1.1, 3.0, 1.3), .03, TRIS["veil"], "veil"))
    parts.append(("heart", "heart", None))
    obs.append(mesh_of(lambda P: heart_at(P)[0], (-1.0, .15, -1.0), (1.0, 2.0, 1.2), .018, TRIS["heart"], "heart"))
    V, T, W, C, off = [], [], [], [], 0
    for n, ob in enumerate(obs):
        v, t = tri_arrays(ob); c = v[t].mean(1); k = np.zeros(len(t), int)
        if n < len(PIECES):
            t, c = (t[c[:, 1] > -.225], c[c[:, 1] > -.225]) if PIECES[n][0] == NP else (t, c)      # the foot has no underside
            _, b, w, h = piece_at(c, parts[n][2], PIECES[n], False); k = np.abs(np.stack([b, w, h])).argmin(0)
            # nobody ever sees the ends that stay deep in the foot
            if NAME[n] not in FALLEN and PIECES[n][0] < NP:
                seen = piece_at(v, parts[n][2], PIECES[n], False)[1][t].max(1) > -SHELL - .05; t, k = t[seen], k[seen]
        assert np.einsum("ij,ij->i", v[t[:, 0]], np.cross(v[t[:, 1]], v[t[:, 2]])).sum() > 0 or n == len(PIECES) - 1, "inside out"
        V.append(v); T.append(t + off); W.append(np.full(len(t), n)); C.append(k); off += len(v)
        print("%-6s %5d triangles, kinds %s" % (parts[n][0], len(t), np.bincount(k, minlength=3)), flush=True); bpy.data.objects.remove(ob)
    return parts, np.concatenate(V), np.concatenate(T), np.concatenate(W), np.concatenate(C)


def charts(V, T, group):
    """which triangles unfold together: neighbours grow into one chart while no triangle of it turns more than 80 degrees from its middle,
    then the crumbs join a neighbour"""
    n = len(T); X = np.cross(V[T[:, 1]] - V[T[:, 0]], V[T[:, 2]] - V[T[:, 0]]).astype(float)
    N = X / np.maximum(np.linalg.norm(X, axis=1), 1e-12)[:, None]; edge = {}; nb = [dict() for _ in range(n)]
    for f, t in enumerate(T.tolist()):
        for i, j in ((0, 1), (1, 2), (2, 0)):
            k = (min(t[i], t[j]), max(t[i], t[j])); o = edge.setdefault(k, f)
            if o != f and group[o] == group[f]:
                l = float(np.linalg.norm(V[k[0]] - V[k[1]])); nb[f][o] = nb[f].get(o, 0) + l; nb[o][f] = nb[o].get(f, 0) + l
    mem, sm, ver = [[f] for f in range(n)], X.copy(), [0] * n      # each chart's triangles, its summed direction, how often it grew
    cost = lambda a, b: 1 - float(sm[a] @ sm[b]) / max(float(np.linalg.norm(sm[a]) * np.linalg.norm(sm[b])), 1e-12)
    def join(a, b):   # b goes into a
        mem[a] += mem[b]; mem[b] = []; sm[a] += sm[b]; ver[a] += 1; ver[b] = -1; nb[a].pop(b, None)
        for c, l in nb[b].items():
            if c != a: nb[a][c] = nb[a].get(c, 0) + l; nb[c][a] = nb[c].get(a, 0) + l; nb[c].pop(b, None)
        nb[b] = {}
    for lim, small in ((.17, 0), (-.25, 1)):
        Q = [(cost(a, b), a, b, ver[a], ver[b]) for a in range(n) if ver[a] >= 0 for b in nb[a] if a < b]; heapq.heapify(Q)
        while Q:
            _, a, b, va, vb = heapq.heappop(Q)
            if ver[a] != va or ver[b] != vb: continue
            if small and min(len(mem[a]), len(mem[b])) > 7: continue
            m = sm[a] + sm[b]
            if (N[mem[a] + mem[b]] @ (m / max(np.linalg.norm(m), 1e-12))).min() < lim: continue
            a, b = (a, b) if len(mem[a]) >= len(mem[b]) else (b, a); join(a, b)
            for c in nb[a]: heapq.heappush(Q, (cost(a, c), a, c, ver[a], ver[c]))
    ch = np.zeros(n, int)
    for c, m in enumerate(mem): ch[m] = c
    return ch
def covered(q, w, h):
    """which cells of a w x h grid the triangles q (n, 3 corners, x y in cells) cover: triangle, x, y and the three weights"""
    out = []
    for t, (a, b, c) in enumerate(q):
        x0, y0 = np.maximum(np.floor(np.min((a, b, c), 0)), 0).astype(int); x1, y1 = np.minimum(np.ceil(np.max((a, b, c), 0)), (w, h)).astype(int)
        d = (b[0] - a[0]) * (c[1] - a[1]) - (b[1] - a[1]) * (c[0] - a[0])
        if x1 <= x0 or y1 <= y0 or abs(d) < 1e-12: continue
        X, Y = np.meshgrid(np.arange(x0, x1) + .5, np.arange(y0, y1) + .5); u = ((X - a[0]) * (c[1] - a[1]) - (Y - a[1]) * (c[0] - a[0])) / d
        v = ((b[0] - a[0]) * (Y - a[1]) - (b[1] - a[1]) * (X - a[0])) / d; m = (u >= -1e-6) & (v >= -1e-6) & (u + v <= 1 + 1e-6)
        if m.any(): u, v = u[m], v[m]; out.append(np.stack([np.full(len(u), t), X[m] - .5, Y[m] - .5, 1 - u - v, u, v], 1))
    return np.concatenate(out) if out else np.zeros((0, 6))
def flat(q): a, b = q[:, 1] - q[:, 0], q[:, 2] - q[:, 0]; return np.abs(a[:, 0] * b[:, 1] - a[:, 1] * b[:, 0]) / 2   # what each triangle covers in the picture
def pack(U, ch, G=512):
    """lays the charts in the unit square as big as they go, two cells of G apart: each at the lowest free place, turned the way that keeps it lowest"""
    ids = [np.nonzero(ch == c)[0] for c in np.unique(ch)]; base = []
    for f in ids:   # turned to its tightest box first
        q = U[f].reshape(-1, 2).astype(float)
        turns = (q @ np.array([[math.cos(k), -math.sin(k)], [math.sin(k), math.cos(k)]]) for k in np.linspace(0, math.pi / 2, 31)[:-1])
        q = min(turns, key=lambda q: np.ptp(q, axis=0).prod()); base.append((q - q.min(0)).reshape(-1, 3, 2))
    order = np.argsort([-np.ptp(q.reshape(-1, 2), axis=0).max() for q in base])
    s = math.sqrt(.86 * G * G / sum(flat(q).sum() for q in base))
    while True:
        occ, put = np.zeros((G, G), F), {}
        for n in order:
            q = base[n] * s; w, h = (np.ceil(q.reshape(-1, 2).max(0)).astype(int) + 4).tolist(); m = np.zeros((h, w), F)
            c = covered((q + 1) * 4, w * 4, h * 4); m[(c[:, 2] / 4).astype(int), (c[:, 1] / 4).astype(int)] = 1; big = m
            for ax in (0, 1, 0, 1): big = np.maximum(big, np.roll(big, 1, ax))
            fo = np.fft.rfft2(occ); best = None
            for k in range(4):
                r = np.rot90(big, k); a, b = r.shape
                if a > G or b > G: continue
                hit = np.fft.irfft2(fo * np.conj(np.fft.rfft2(r, (G, G))), (G, G))[:G - a + 1, :G - b + 1] < .5
                if hit.any():
                    i, j = np.unravel_index(np.argmax(hit), hit.shape)
                    best = min(best, (i + a, j, k, i, r.shape)) if best else (i + a, j, k, i, r.shape)
            if best is None: break
            _, j, k, i, (a, b) = best; occ[i:i + a, j:j + b] += np.rot90(big, k); put[n] = (j, k, i, h, w)
        if len(put) == len(base): break
        s *= .97
    out = np.zeros_like(U)
    for n, (j, k, i, h, w) in put.items():
        x, y = (base[n] * s + 1)[..., 0], (base[n] * s + 1)[..., 1]
        for _ in range(k): x, y, h, w = y, w - x, w, h      # as np.rot90 turns the cells
        out[ids[n]] = np.stack([x + j, y + i], -1) / G
    return out
def unwrap(V, T, part, kind, nparts):
    """textures' places: atlas 0 (shell) holds the plates' outsides, atlas 1 (core) the foot, the joints, the hollow and what glows"""
    veil, heart, foot = nparts - 2, nparts - 1, nparts - 3; atlas = ((kind > 0) | (part >= foot)).astype(int)
    dens = np.where(part == veil, .6, np.where(part == heart, .9, np.array([1., .62, .6])[kind])); n = len(T)
    ch = charts(V, T, part * 4 + kind); me = bpy.data.meshes.new("all"); me.from_pydata(V.tolist(), [], T.tolist())
    ob = bpy.data.objects.new("all", me); bpy.context.scene.collection.objects.link(ob); bpy.context.view_layer.objects.active = ob; ob.select_set(True)
    me.uv_layers.new(name="uv"); bpy.context.scene.tool_settings.use_uv_select_sync = True; me.polygons.foreach_set("use_smooth", np.ones(n, bool))
    E = np.sort(np.stack([T, T[:, [1, 2, 0]]], 2).reshape(-1, 2), 1); key = E[:, 0].astype(np.int64) * len(V) + E[:, 1]
    fc = np.repeat(np.arange(n), 3); o = np.argsort(key, kind="stable"); k = np.nonzero(key[o][1:] == key[o][:-1])[0]; i, j = o[k], o[k + 1]
    ev = np.empty(len(me.edges) * 2, np.int32); me.edges.foreach_get("vertices", ev); ev = np.sort(ev.reshape(-1, 2), 1)
    me.edges.foreach_set("use_seam", np.isin(ev[:, 0].astype(np.int64) * len(V) + ev[:, 1], key[i[ch[fc[i]] != ch[fc[j]]]]))
    bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_mode(type="FACE"); bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.unwrap(method="MINIMUM_STRETCH", margin=.001); bpy.ops.uv.average_islands_scale(); bpy.ops.object.mode_set(mode="OBJECT")
    U = np.empty(n * 6, F); me.uv_layers[0].uv.foreach_get("vector", U); U = U.reshape(-1, 3, 2) * dens[:, None, None]
    for k in (0, 1): m = atlas == k; U[m] = pack(U[m], ch[m])
    me.uv_layers[0].uv.foreach_set("vector", U.astype(F).ravel()); me.set_sharp_from_angle(angle=math.radians(58)); me.calc_tangents(uvmap="uv")
    N, X, s = np.empty(n * 9, F), np.empty(n * 9, F), np.empty(n * 3, F); me.corner_normals.foreach_get("vector", N)
    me.loops.foreach_get("tangent", X); me.loops.foreach_get("bitangent_sign", s)
    real = np.linalg.norm(np.cross(V[T[:, 1]] - V[T[:, 0]], V[T[:, 2]] - V[T[:, 0]]), axis=1) / 2; ua = flat(U)
    for k, nm in ((0, "shell"), (1, "core")):
        m = atlas == k; o = m & (kind == 0) & (part <= foot); fine = TEX * math.sqrt(ua[o].sum() / real[o].sum())
        print("%s: %d charts, %.0f%% of the picture used, %.0f px a metre outside" % (nm, len(np.unique(ch[m])), 100 * ua[m].sum(), fine), flush=True)
    return atlas, U, N.reshape(-1, 3, 3), X.reshape(-1, 3, 3), s.reshape(-1, 3)


# ---------------- what the stone looks like
def lin(c): c = np.asarray(c, F); return np.where(c <= .04045, c / 12.92, ((c + .055) / 1.055) ** 2.4).astype(F)
def enc(c): c = np.clip(c, 0, 1); return np.where(c <= .0031308, c * 12.92, 1.055 * c ** (1 / 2.4) - .055).astype(F)
# how hot -> light, before the material's 2.5: nothing, the same rose but dim, what the game's filmic curve shows as the cocoons' #ff9ad0,
# paler, and at the hottest white enough to bloom
HOT, ROSE = np.array([(0, 0, 0), (.052, .017, .034), (.40, .085, .19), (.72, .30, .45), (1, .72, .85)], F), lin((1, .52, .74))
def glow(x): return np.stack([np.interp(x, (0, .3, .65, 1, 1.3), HOT[:, j]) for j in range(3)], 1).astype(F)
# stage             1     2     3     4     5
LIGHT = np.array([.16, .52, .80, 1.0, .24], F)      # how bright it stands inside
REACH = np.array([-1., .55, .95, 1.8, -1.], F)      # how far round the heart the hairline cracks have begun to glow, metres
PUSH = (0, .012, .035, .075, .11)                   # how far a piece is pushed out, metres
TILT = (0, 1.2, 4., 9., 14.)                        # how far it lifts, degrees
SIZE = (1, .992, .975, .945, .945)                  # how much it draws together
FALLEN = "D4 D5 D6 H1 H2 H3 RZ LZ RAf RAb LAf LAb RBf LBf".split()   # what lies on the ground when it has hatched

def layers(p, b):   # the shell grew coat by coat: where in its coat a point lies, and which
    x = np.clip(-b / SHELL, 0, 3) * 4.6 + .55 * fbm(p, 4.5, 2, 585) + .5; return x - np.floor(x), np.floor(x).astype(np.int64)
def veins(p, f, s):   # branching lines, thick and thin
    q = p + .06 * np.stack([vn(p, 4., s + j) for j in range(3)], 1).astype(F)
    return np.maximum(ss(.10, .01, np.abs(fbm(q, f, 2, s + 5))), .55 * ss(.11, .01, np.abs(fbm(q, f * 2.7, 2, s + 9))))
def stone(P, near, piece, n):
    """a piece down to its grain, as its pictures show it: the distance; outside, joint and hollow; how much of a hairline crack runs here, and how
    near and wide the next one is. n: the way it faces"""
    b, S, m, Q = solid(P, near); w = border(P, S, Q, near, piece, b); h = -hollow(m, P); top = np.maximum(np.maximum(b, w), h)
    crack, halo = np.zeros((2, len(P)), F)
    a = np.nonzero(b > top - .05)[0]
    if len(a):
        p = P[a]; e = cells(p + .05 * np.stack([vn(p, 5., 160 + j) for j in range(3)], 1).astype(F), 2.3, 163, n[a])[1] / 2.3
        v = ss(-.05, .45, vn(p, 1.9, 165)); c = ss(.009, .003, e / np.maximum(v, .05)) * (v > .2); g = .0045 * fbm(p, 30., 2, 170)
        if piece[0] < NP:
            x, y, z = PL[piece[0]].rings(Q[a]); x, y = x - np.floor(x), y - np.floor(y); s = .4 + .6 * ss(-.5, .3, vn(p, 2.3, 172))
            g = g + s * (.010 * np.minimum(x / .85, (1 - x) / .15) + .003 * z * np.minimum(y / .75, (1 - y) / .25))
        b[a] += .016 * c - g; crack[a] = c; halo[a] = ss(.05, 0, e) * ss(.1, .7, v)
    a = np.nonzero(w > top - .05)[0]
    if len(a):   # broken stone
        x = layers(P[a], b[a])[0]; w[a] -= .013 * np.minimum(x / .8, (1 - x) / .2) + .020 * facet(P[a], 8., 150) + .006 * facet(P[a], 19., 151)
    a = np.nonzero(h > top - .05)[0]
    if len(a):   # a rippled lining with veins in it
        h[a] -= .014 * vn(P[a], (4., 9., 4.), 155) + .007 * fbm(P[a], 13., 2, 156) + .012 * veins(P[a], 2.1, 620)
    return smax(smax(b, w, .010), h, .010), b, w, h, crack, halo
def settle(f, P, n, e=.0035):   # from the thinned mesh onto the real surface, and which way that faces
    h = np.zeros(len(P), F)
    for _ in range(3): h = np.clip(h - .85 * f(P + n * h[:, None]), -.07, .05)
    p = P + n * h[:, None]; N = grad(f, p, e); return p, unit(N + n * np.maximum(.2 - (N * n).sum(1), 0)[:, None] * 1.5).astype(F)
def lichen(p, f, s, cover):   # round crusts that grow outward and thin in the middle: how much is here, and how much of that is the living rim
    d, _, r, _ = cells(p, f, s); R = .16 + .34 * ((r * 7.7) % 1); q = d + .15 * vn(p, f * 3.3, s + 5) + .10 * vn(p, f * 9., s + 6)
    on = ss(R, R * .82, q) * (r < cover); return on, on * ss(R * .45, R * .85, q)

def paint_stone(P, n, near, piece):
    f = lambda p: stone(p, near, piece, n)[0]; p, N = settle(f, P, n); _, b, w, h, crack, halo = stone(p, near, piece, n)
    wall = ss(-.012, .006, w - np.maximum(b, h)); inner = ss(-.012, .006, h - np.maximum(b, w))
    edge = np.clip(1 + f(p - N * .016) / .016, 0, 1); cav = np.clip(1 - f(p + N * .016) / .016, 0, 1); ao = np.zeros(len(P), F)
    for r, k in ((.05, .35), (.12, .35), (.28, .30)): ao += k * np.clip(1 - solid(p + N * F(r), near, False)[0] / r, 0, 1)
    y, up, steep = p[:, 1], N[:, 1], 1 - np.abs(n[:, 1]); a1, a2, a3 = fbm(p, 1.1, 3, 500), fbm(p, 4., 3, 510), fbm(p, 23., 2, 520)
    tone = (hsh(*[np.array([v]) for v in (piece[0], piece[1] + 1, 5)], 77) * 2 - 1)[0]
    run = (p + .05 * np.stack([vn(p, 3.1, 505 + j) * (j != 1) for j in range(3)], 1)).astype(F) @ turn((0, 1, 0), 33)      # stains wander as they run down
    # the outside: grey-brown stone, stained by what ran down it, worn at the edges, with crusts of lichen, pale dust at the foot
    C = mix(np.tile(np.array([.375, .335, .295], F), (len(P), 1)), (.345, .345, .34), ss(-.35, .45, a1))
    C = mix(C, (.245, .21, .18), .6 * ss(0, .7, a2)); C *= (1 + .11 * tone + .16 * a3 + .07 * vn(p, 61., 530))[:, None]
    C = mix(C, (.14, .13, .118), .62 * steep * ss(.10, .6, fbm(run, (10., .7, 10.), 3, 535) + .25 * a1))
    C = mix(C, (.55, .53, .48), .42 * steep * ss(.28, .75, fbm(run, (17., .9, 17.), 2, 540)))
    C = mix(C, (.11, .095, .082), np.clip(.75 * ss(.12, .7, cav) + .55 * ss(.25, .85, ao), 0, .9))
    C = mix(C, (.55, .51, .45), .62 * ss(.10, .5, edge) * (.55 + .45 * ss(-.3, .4, a3))); C = mix(C, (.06, .05, .046), .9 * crack)
    old = ss(-.05, .30, fbm(p, 1.5, 3, 550)) * ss(-.7, .1, up) * ss(.12, .5, y) * (1 - .8 * ss(.2, .7, cav))
    C = mix(C, (.47, .48, .40), .55 * old * ss(.05, .6, fbm(run, (12., 1.5, 12.), 3, 555) + .3 * a3))
    for q, s, cover, c, rim in ((3.6, 560, .40, (.44, .45, .375), (.53, .54, .455)), (7.3, 570, .24, (.40, .325, .19), (.52, .43, .25)),
                                (5.2, 580, .25, (.13, .135, .115), (.20, .205, .18))):   # grey-green, ochre, black
        on, r = lichen(p, q, s, cover); g = old * (.75 + .5 * a3); C = mix(mix(C, c, .7 * on * g), rim, .6 * r * g)
    C = mix(C, (.52, .465, .405), np.clip(.8 * ss(.42, -.02, y + .14 * a2) * (.35 + .65 * ss(-.1, .6, up)), 0, 1)); rough = .90 + .06 * a3
    # the joint: a dark weathered lip, coat upon coat of broken stone, then the veined lining that grew on the inside
    dp = np.clip(-b / SHELL, 0, 1.2); x, i = layers(p, b); t = hsh(i, i * 0 + piece[0], i * 0, 590) * 2 - 1; vein = veins(p, 2.1, 620)
    crust = ss(.78, .86, dp + .10 * fbm(p, 7., 2, 595)); _, e, r, _ = cells(p, 8., 150)
    J = mix(np.tile(np.array([.255, .235, .225], F), (len(P), 1)), (.345, .325, .305), ss(-.3, .5, a2)) * (.82 + .36 * r + .14 * t + .16 * a3)[:, None]
    J = mix(J, (.12, .105, .10), .50 * ss(.74, .98, x) * ss(-.5, .1, a2)); J = mix(J, (.10, .088, .083), .6 * ss(.10, .01, e))
    J = mix(J, (.56, .51, .46), .5 * ss(.12, .5, edge)); J = mix(J, (.11, .095, .088), .85 * ss(.24, .04, dp + .10 * a3))
    I = mix(np.tile(np.array([.215, .175, .175], F), (len(P), 1)), (.35, .275, .285), ss(-.35, .45, fbm(p, (6., 13., 6.), 3, 597))) * (1 + .12 * a3)[:, None]
    I = mix(I, (.10, .075, .08), .7 * ss(.15, .7, cav)); I = mix(I, (.56, .37, .43), .8 * vein); J = mix(J, I, crust)
    C = C * (1 - wall - inner)[:, None] + J * wall[:, None] + I * inner[:, None]; shut = wall + inner
    ao = np.where(shut > .5, .30 + .35 * ss(0, .8, dp), ao); rough = rough * (1 - shut) + shut * (.88 - .30 * np.maximum(crust, inner))
    # its light: the lining's own, the hairline cracks near the heart, and what falls from both on the stone beside them
    far = np.linalg.norm(p - HEART, axis=1); warm = ss(1.95, .75, far) * ss(.10, .55, y)
    a = lin(C); a = .4 * a + .6 * a.mean(1, keepdims=True)      # half of it by the stone's brightness only: brown stone would turn the rose to wine
    lit = .25 + .75 * np.clip(1.3 * (N * (HEART - p)).sum(1) / far, 0, 1); E = np.zeros((len(P), 5, 3), F)
    for s, L in enumerate(LIGHT):
        if s == 4 and NAME[PIECES.index(piece)] in FALLEN: L = L * .1      # what fell off has gone cold
        own = shut * warm * np.maximum(crust, inner) * ((.34 + .16 * a2) * (s < 4) + .60 * vein)
        lit_up = L * (1 - shut) * ss(REACH[s], REACH[s] - .5, far - .75) * ss(.4, .8, y); x = L * own + lit_up * crack * (.30 + .65 * halo)
        if s == 0: x += .14 * np.exp(w / .006) * (1 - shut) * ss(1.45, .95, far)      # shut: a breath of it in the joints
        fall = shut * lit * (.66 if s == 4 else 2.2) * ss(.10, .8, dp) + (1 - shut) * .6 * np.exp(np.minimum(w, 0) / .035) * (s > 0)
        E[:, s] = glow(x) + a * ROSE * (L * L * warm * fall + .9 * lit_up * halo ** 2)[:, None]
    return np.concatenate([C, N, np.stack([1 - np.clip(ao, 0, .9), np.clip(rough, .3, 1)], 1), E.reshape(len(P), 15)], 1).astype(F)
def paint_veil(P, n, *_):   # the skin of light: hot veins in a duller net
    f = lambda p: veil_at(p) - .012 * veins(p, 2.6, 600) - .006 * fbm(p, 9., 2, 601); p, N = settle(f, P, n); net = veins(p, 2.6, 600)
    x = .60 + .42 * net + .20 * fbm(p, 2.6, 3, 607) + .18 * ss(1.1, .5, np.linalg.norm(p - HEART, axis=1))
    C = mix(np.tile(np.array([.46, .22, .30], F), (len(P), 1)), (.78, .52, .60), net)
    E = np.stack([glow(x * L) if s < 4 else 0 * C for s, L in enumerate(LIGHT)], 1)
    return np.concatenate([C, N, np.tile(np.array([.6, .5], F), (len(P), 1)), E.reshape(len(P), 15)], 1).astype(F)
def paint_heart(P, n, *_):
    """only the open shell shows it: a dark crystal with the last of the light between its facets, and the stone veins that fed it"""
    f = lambda p: heart_at(p)[0] - .005 * fbm(p, 14., 3, 610); p, N = settle(f, P, n); _, a, v = heart_at(p); gem = ss(.012, -.012, a - v)
    cav = np.clip(1 - f(p + N * .02) / .02, 0, 1); edge = np.clip(1 + f(p - N * .016) / .016, 0, 1)
    far = np.linalg.norm(p - HEART, axis=1); _, e, r, _ = cells(p, 4.2, 96)
    seam = ss(.13, .01, e + .05 * fbm(p, 11., 2, 611)) * (.35 + .65 * ss(-.35, .3, fbm(p, 2.9, 2, 614))); fine = veins(p, 5.5, 612)
    a3 = fbm(p, 21., 2, 613); dim = fbm(p, 3.2, 3, 618)
    S = mix(np.tile(np.array([.235, .215, .205], F), (len(P), 1)), (.38, .345, .325), ss(-.3, .5, fbm(p, 9., 3, 615))) * (1 + .22 * a3)[:, None]
    S = mix(S, (.56, .52, .48), .5 * ss(.1, .5, edge)); S = mix(S, (.08, .06, .06), .8 * ss(.15, .8, cav))
    G = mix(np.tile(np.array([.17, .075, .115], F), (len(P), 1)), (.37, .19, .27), np.clip(.55 * r + .45 * ss(-.3, .6, dim), 0, 1)) * (1 + .15 * a3)[:, None]
    G = mix(G, (.66, .44, .54), .55 * ss(.1, .5, edge) + .25 * fine); C = mix(S, G, gem)
    x = gem * (.08 + .11 * r + .08 * dim + .52 * seam + .18 * fine) * (.65 + .8 * np.exp(-(far / .24) ** 2))
    x += (1 - gem) * .34 * ss(.80, .25, far) * veins(p, 6., 616)
    E = np.zeros((len(P), 5, 3), F); E[:, 4] = glow(x)
    return np.concatenate([C, N, np.stack([1 - .7 * cav * (1 - gem), .88 - gem * (.50 + .12 * a3)], 1), E.reshape(len(P), 15)], 1).astype(F)


# ---------------- pictures
def png(name, a):   # rows from the top, 0..1, as they are
    h, w = a.shape[:2]; im = bpy.data.images.new(name, w, h, alpha=False); im.colorspace_settings.name = "Non-Color"
    im.pixels.foreach_set(np.concatenate([a[::-1], np.ones((h, w, 1), F)], 2).astype(F).ravel()); im.filepath_raw = os.path.join(OUT, name + ".png")
    im.file_format = "PNG"; im.save(); bpy.data.images.remove(im)
def bake(k, parts, V, T, part, atlas, U, N, X, sgn):
    """the pictures of one atlas, every texel worked out where it lies on the stone (SS x SS of them for each that is kept)"""
    R = TEX * SS; f = np.nonzero(atlas == k)[0]; q = U[f] * R; q[..., 1] = R - q[..., 1]; C = covered(q, R, R); t = f[C[:, 0].astype(int)]
    at = C[:, 2].astype(int) * R + C[:, 1].astype(int); W = C[:, 3:].astype(F)
    P, n, x = (np.einsum("ni,nij->nj", W, a[t] if a is not V else V[T[t]]).astype(F) for a in (V, N, X)); n, x = unit(n).astype(F), unit(x).astype(F)
    y = np.cross(n, x) * sgn[t, 0][:, None]; out = np.zeros((len(P), 23), F)
    for i in np.unique(part[t]):
        m = np.nonzero(part[t] == i)[0]; _, pc, near = parts[i]; g = {"veil": paint_veil, "heart": paint_heart}.get(pc, paint_stone); t1 = time.time()
        out[m] = par(lambda J: g(P[J], n[J], near, PIECES[pc] if pc not in ("veil", "heart") else None), m, 20000)
        print("  painted %-5s %7d points, %.0f s" % (parts[i][0], len(m), time.time() - t1), flush=True)
    M = out[:, 3:6].copy(); out[:, 3:6] = np.stack([(M * x).sum(1), (M * y).sum(1), (M * n).sum(1)], 1); out[:, :3] = lin(out[:, :3])
    S = np.zeros((TEX * TEX, 23)); a = (at // R // SS) * TEX + at % R // SS; c = np.bincount(a, minlength=TEX * TEX).astype(float)
    for j in range(23): S[:, j] = np.bincount(a, out[:, j], TEX * TEX)
    S = (S / np.maximum(c, 1)[:, None]).reshape(TEX, TEX, 23); c = (c > 0).reshape(TEX, TEX); mean = S[c].mean(0); mean[8:] = 0
    for _ in range(max(4, TEX // 100)):   # colours run on past the edge of each chart, so no seam shows
        z, w = np.zeros_like(S), np.zeros_like(c, float)
        for d, ax in ((1, 0), (-1, 0), (1, 1), (-1, 1)): cc = np.roll(c, d, ax); z += np.roll(S, d, ax) * cc[..., None]; w += cc
        g = ~c & (w > 0); S[g] = z[g] / w[g][:, None]; c = c | g
    S[~c] = mean; M = S[..., 3:6]; M = M / np.maximum(np.linalg.norm(M, axis=2, keepdims=True), 1e-6); nm = "cocoon_" + ("shell", "core")[k]
    png(nm + "_albedo", enc(S[..., :3])); png(nm + "_normal", M * .5 + .5); png(nm + "_orm", np.stack([S[..., 6], S[..., 7], 0 * S[..., 6]], 2))
    for s in range(5): png("cocoon_stage%d_%s_emission" % (s + 1, ("shell", "core")[k]), enc(S[..., 8 + 3 * s:11 + 3 * s]))


# ---------------- the stages
def poses(stage, V, T, part):
    """where each piece stands in a stage: name -> (turn, move, size), a corner v goes to turn @ v * size + move"""
    g = np.random.default_rng(31); out = {}; s = stage - 1
    for n, (i, k) in enumerate(PIECES[:-1]):
        p = PL[i]; c, w, f, L = p.frame(*{0: (), 1: (0, p.cut, True), -1: (p.cut, 1)}[k]) if p.cut else p.frame()
        k = g.uniform(.75, 1.25) * (.45 + .55 * ss(1.9, .8, np.linalg.norm(c - HEART))); R = turn(np.cross(f, w), TILT[s] * k); hinge = c - f * L / 2
        out[NAME[n]] = (R * SIZE[s], hinge + w * PUSH[s] * k + R @ (c * (1 - SIZE[s]) - hinge)) if s else (np.eye(3, dtype=F), np.zeros(3, F))
    if stage < 5: return out
    G = g.normal(size=(1500, 3)); G = unit(G).astype(F); put = []
    for n in sorted(map(NAME.index, FALLEN), key=lambda n: (-np.ptp(V[np.unique(T[part == n])], axis=0).max(), n)):   # the biggest first
        v = V[np.unique(T[part == n])]; c = v.mean(0); q = (v - c) * SIZE[s]; w = grad(mass, c[None])[0]; best = None
        side = g.random() < .62      # most lie with the outside up
        # it comes to rest where its middle lies lowest
        high = (q @ G.T).max(0) + 9 * ((G @ w > -.25) if side else (G @ w < .25)); u = G[high.argmin()]
        R = turn(np.cross(u, (0, -1, 0)), math.degrees(math.acos(np.clip(-u[1], -1, 1)))) if abs(u[1]) < .9999 else np.eye(3, dtype=F)
        th = math.atan2(c[0] - .05, -c[2] + .1); R = turn((0, 1, 0), g.uniform(0, 360)) @ R; q = q @ R.T
        rad = np.linalg.norm(q[:, [0, 2]], axis=1).max()
        for r in np.arange(1.95, 3.3, .1):
            for d in (0, .2, -.2, .4, -.4, .65, -.65, .9, -.9):
                o = np.array([math.sin(th + d) * r, -q[:, 1].min() - .05, -math.cos(th + d) * r], F)
                if best is None and all(np.hypot(*(o - b)[[0, 2]]) > .72 * (rad + e) for b, e in put):
                    if solid((q + o).astype(F), ((), range(len(RK))), False)[1][:, NP].min() > -.05: best = o
        assert best is not None, "no room for " + NAME[n]
        put.append((best, rad)); out[NAME[n]] = (R * SIZE[s], best - R @ c * SIZE[s])
    return out
def glb(stage, parts, V, T, part, atlas, U, N, X, sgn):
    """one stage as a file: a mesh with two materials, and an empty called core where its light belongs"""
    pose = poses(stage, V, T, part); P, n, x = V.copy(), N.copy(), X.copy(); drop = "veil" if stage == 5 else "heart"; use = np.ones(len(T), bool)
    BIN, views, acc, prim = b"", [], [], []; name = "cocoon_stage%d" % stage
    for i, (nm, _, _) in enumerate(parts):
        m = part == i
        if nm in pose:
            # each corner once for all its triangles: worked out twice it can differ in the last bit, and light shines through the gap
            R, t = pose[nm]; c = np.unique(T[m]); P[c] = P[c] @ R.T + t; Q = R / np.cbrt(np.linalg.det(R)); n[m] = n[m] @ Q.T; x[m] = x[m] @ Q.T
        if nm == drop: use[m] = False
    v = P[T]; uv = U.copy(); uv[..., 1] = 1 - uv[..., 1]
    def add(a, typ, target):
        nonlocal BIN; a = np.ascontiguousarray(a); views.append(dict(buffer=0, byteOffset=len(BIN), byteLength=a.nbytes, target=target))
        BIN += a.tobytes() + b"\0" * (-a.nbytes % 4)
        acc.append(dict(bufferView=len(views) - 1, componentType=5126 if a.dtype == F else 5123, count=a.size if typ == "SCALAR" else len(a), type=typ))
        return len(acc) - 1
    for k in (0, 1):
        m = use & (atlas == k)
        C = [a[m].reshape(len(v[m]) * 3, -1) for a in (v, n, x, sgn, uv)]; C = np.concatenate([C[0], unit(C[1]), unit(C[2]), C[3], C[4]], 1).astype(F)
        _, first, idx = np.unique(np.round(C[:, [0, 1, 2, 3, 4, 5, 10, 11]] * 20000).astype(np.int64), axis=0, return_index=True, return_inverse=True)
        C = C[first]; assert len(C) < 65536
        at = dict(POSITION=add(C[:, :3], "VEC3", 34962), NORMAL=add(C[:, 3:6], "VEC3", 34962), TANGENT=add(C[:, 6:10], "VEC4", 34962),
                  TEXCOORD_0=add(C[:, 10:], "VEC2", 34962))
        acc[at["POSITION"]].update(min=C[:, :3].min(0).tolist(), max=C[:, :3].max(0).tolist())
        prim.append(dict(attributes=at, indices=add(idx.reshape(-1).astype(np.uint16), "SCALAR", 34963), material=k))
    pics = [f % a for a in ("shell", "core") for f in ("cocoon_%s_albedo", "cocoon_%s_normal", "cocoon_%s_orm", name + "_%s_emission")]
    tex = lambda i: dict(index=i)
    mats = [dict(name="cocoon_" + a, emissiveFactor=[1, 1, 1], emissiveTexture=tex(o + 3), normalTexture=tex(o + 1), occlusionTexture=tex(o + 2),
                 pbrMetallicRoughness=dict(baseColorTexture=tex(o), metallicRoughnessTexture=tex(o + 2)),
                 extensions=dict(KHR_materials_emissive_strength=dict(emissiveStrength=2.5))) for a, o in (("shell", 0), ("core", 4))]
    J = dict(asset=dict(version="2.0", generator="yorn_cocoon.py"), extensionsUsed=["KHR_materials_emissive_strength"],
             scene=0, scenes=[dict(name=name, nodes=[0, 1])], nodes=[dict(mesh=0, name="cocoon"), dict(name="core", translation=HEART.tolist())],
             meshes=[dict(name=name, primitives=prim)], materials=mats, textures=[dict(sampler=0, source=i) for i in range(8)],
             images=[dict(uri=p + ".png", mimeType="image/png", name=p) for p in pics], samplers=[dict(magFilter=9729, minFilter=9987)],
             buffers=[dict(byteLength=len(BIN))], bufferViews=views, accessors=acc)
    j = json.dumps(J, separators=(",", ":")).encode(); j += b" " * (-len(j) % 4)
    with open(os.path.join(OUT, name + ".glb"), "wb") as f:
        f.write(struct.pack("<4sII", b"glTF", 2, 28 + len(j) + len(BIN)) + struct.pack("<I4s", len(j), b"JSON") + j)
        f.write(struct.pack("<I4s", len(BIN), b"BIN\0") + BIN)
    p = v[use]; lo, hi = p.min((0, 1)), p.max((0, 1))
    print("%s: %d triangles, %.2f m high, x %.2f..%.2f, z %.2f..%.2f" % (name, use.sum(), hi[1], lo[0], hi[0], lo[2], hi[2]), flush=True)
    return use.sum(), p[part[use] == len(PIECES) - 1]


if __name__ == "__main__":
    t0 = time.time(); os.makedirs(OUT, exist_ok=True); bpy.ops.wm.read_factory_settings(use_empty=True)
    parts, V, T, part, kind = build(); print("built %.0f s" % (time.time() - t0), len(T), "triangles in all", flush=True)
    atlas, U, N, X, sgn = unwrap(V, T, part, kind, len(parts)); print("unwrapped %.0f s" % (time.time() - t0), flush=True)
    for k in (0, 1): bake(k, parts, V, T, part, atlas, U, N, X, sgn); print("painted %.0f s" % (time.time() - t0), flush=True)
    done = [glb(s, parts, V, T, part, atlas, U, N, X, sgn) for s in range(1, 6)]
    assert max(n for n, _ in done) <= 9000 and all(np.array_equal(f, done[0][1]) for _, f in done), "too heavy, or the foot moved"
    assert 0 <= U.min() and U.max() <= 1 and all(np.isfinite(a).all() for a in (V, U, N, X)), "a corner went astray"
    print("cocoons OK, %.0f s" % (time.time() - t0))
