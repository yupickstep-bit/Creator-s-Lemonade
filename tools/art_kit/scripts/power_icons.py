"""The icons of the 71 powers (owner, 23 Dec 2026: "An original icon for each of the 71 powers, made with our art kit by
one script, clear at small size and with a colour for each group").

One emblem each, on nothing: a solid modelled here out of soft shapes (Clay: fists, skulls, beasts) or a flat shape with a
worked edge (blades, bolts, flames), painted by light from the upper left in its group's colour (data/powers.json "groups"),
with a dark line round it so it stands off any ground. No AI, no outside art, nothing traced.
Run:  python3 tools/art_kit/scripts/power_icons.py [id ...]        (numpy, scipy, pillow; all of them: about 10 minutes)
      SHEET=<dir> also writes contact sheets there (128, 44 and 24 px on the menu's wood, and grey); JOBS=<n> at once (2);
      PW_OUT=<dir> writes elsewhere; SS=2 is a quick draft.
Writes assets/ui/powers/<id>.png (128x128) for every id in data/powers.json, _secret.png and _exp.png."""
import json, math, multiprocessing, os, sys
import numpy as np
from scipy import ndimage as ndi
from PIL import Image

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", ".."))
OUT = os.environ.get("PW_OUT", os.path.join(ROOT, "assets", "ui", "powers"))
S = int(os.environ.get("SS", 4))          # drawn this many times bigger, then shrunk
EDGE = 34                                 # and with this much room round the tile: done() fits what was drawn into it
W = (128 + 2 * EDGE) * S
F = np.float32
Y, X = np.meshgrid((np.arange(W, dtype=F) + .5) / S - EDGE, (np.arange(W, dtype=F) + .5) / S - EDGE, indexing="ij")   # tile units, y down


def ss(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def unit(v):
    v = np.asarray(v, F)
    return v / np.linalg.norm(v)


def hexc(h):
    h = h.lstrip("#")
    return np.array([int(h[i:i + 2], 16) for i in (0, 2, 4)], F) / 255


def blur(a, r):
    return ndi.gaussian_filter(a, r * S if a.ndim == 2 else (r * S, r * S, 0), truncate=3)


_N = {}
def noise(size, seed=0, oct=3):
    """soft lumps about `size` tile units across, mean 0, about -1..1"""
    k = (size, seed, oct)
    if k not in _N:
        g = np.random.default_rng(seed); m = 2 * (128 + 2 * EDGE); a = np.zeros((m, m), F); w = 1.0      # always worked out at two to the unit: the same lumps at every SS
        for o in range(oct):
            a += ndi.gaussian_filter(g.standard_normal((m, m)).astype(F), size * .8 / 2 ** o, mode="wrap") * w * size / 2 ** o; w *= .5
        _N[k] = np.asarray(Image.fromarray(a / (a.std() * 2)).resize((W, W), Image.BICUBIC), F)
    return _N[k]


# ---------------------------------------------------------------- colours: from the deepest shade to the highlight

RAMP = {
    "fists": "#1c0a06 #6a2c0e #c8701e #ffb04a #ffe6ae", "elements": "#061024 #113c6a #2888d0 #5ac8ff #dcf6ff",
    "body": "#22060a #70141c #bc3238 #ee6460 #ffc8b8", "speed": "#0e0822 #36236c #6c4ec2 #a88aff #eae0ff",
    "hunter": "#07160a #1a4820 #3c8a3c #7ad06a #dcffc4", "missions": "#241606 #70501a #c49c3c #ffe08a #fffce4",
    "fire": "#3a0804 #a42408 #f0680e #ffb430 #fff8c8", "ice": "#0a2240 #2468a0 #6cbce8 #c4f0ff #ffffff",
    "venom": "#0a2006 #2a6a10 #68be20 #bcf050 #f8ffc4", "gold": "#2c1404 #80500c #d69622 #ffdc64 #fffce0",
    "blood": "#1c0406 #640a10 #b41a20 #f04440 #ffb8a8", "iron": "#0c0c12 #30303a #686a78 #a6aabb #f2f6ff",
    "bone": "#281c12 #78624a #bea884 #eee2c4 #fffef4", "stone": "#15110d #473d33 #83766a #bcae9a #f2ead8",
    "night": "#06040c #14102a #2a1f48 #4c3c76 #9c8ad4", "leather": "#160a06 #42240f #7c4a22 #b87c40 #ecc088",
    "wood": "#150b05 #40240f #7a4a20 #b07a3c #e6bc7c", "white": "#2a2834 #7a7888 #bcbccc #ecedf8 #ffffff",
    "sea": "#04141e #0c4458 #1a86a0 #56ccd8 #e4ffff", "lemon": "#3a2a04 #a07a08 #e2b818 #ffe840 #fffdc8",
}
RAMP = {k: np.stack([hexc(h) for h in v.split()]) for k, v in RAMP.items()}
AT = np.array([0, .28, .56, .86, 1.0])


def ramp(name, i):
    """i 0..1 -> colour. name may be "a>b:.4", a mixed with .4 of b"""
    if ">" in name:
        a, b = name.split(">"); b, t = b.split(":")
        r = RAMP[a] * (1 - float(t)) + RAMP[b] * float(t)
    else: r = RAMP[name]
    i = np.clip(i, 0, 1)
    return np.stack([np.interp(i, AT, r[:, c]) for c in range(3)], -1).astype(F)


# ---------------------------------------------------------------- flat shapes: signed distances in tile units, inside is negative

def pts(p):
    return np.asarray(p, F).reshape(-1, 2)


def near(p, r):
    """the part of the picture within r of the points: distances are worked out only there, and are 99 elsewhere"""
    lo = np.clip(((p.min(0) - r + EDGE) * S).astype(int), 0, W); hi = np.clip(((p.max(0) + r + EDGE) * S).astype(int) + 1, 0, W)
    return slice(lo[1], hi[1]), slice(lo[0], hi[0])


def curve(p, n=10, closed=False):
    """a smooth line through the points (Catmull-Rom)"""
    p = pts(p); m = len(p); out = []
    for i in range(m if closed else m - 1):
        a, b, c, d = (p[(i - 1) % m], p[i], p[(i + 1) % m], p[(i + 2) % m]) if closed else (p[max(i - 1, 0)], p[i], p[i + 1], p[min(i + 2, m - 1)])
        for t in np.arange(n) / n:
            out.append(.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3))
    if not closed: out.append(p[-1])
    return np.array(out, F)


def poly(p):
    """a closed outline with straight sides"""
    p = pts(p); box = near(p, 40); x, y = X[box], Y[box]; out = np.full((W, W), 99, F); d = np.full(x.shape, 1e9, F); s = np.ones(x.shape, F)
    for i in range(len(p)):
        a, b = p[i], p[i - 1]; e = b - a
        wx, wy = x - a[0], y - a[1]; t = np.clip((wx * e[0] + wy * e[1]) / max(1e-9, float(e @ e)), 0, 1)
        d = np.minimum(d, (wx - e[0] * t) ** 2 + (wy - e[1] * t) ** 2)
        c1 = y >= a[1]; c2 = y < b[1]; c3 = e[0] * wy > e[1] * wx
        s = np.where((c1 & c2 & c3) | (~c1 & ~c2 & ~c3), -s, s)
    out[box] = s * np.sqrt(d); return out


def blob(p, n=8):
    """a closed outline through the points, round"""
    return poly(curve(p, n, True))


def disc(x, y, r, ry=None):
    if ry is None: return np.hypot(X - x, Y - y) - r
    k = np.hypot((X - x) / r, (Y - y) / ry); return (k - 1) * min(r, ry) if min(r, ry) / max(r, ry) > .8 else k * (k - 1) / np.maximum(np.hypot((X - x) / r ** 2, (Y - y) / ry ** 2), 1e-6)


def slant(ra, rb, l):
    """how far along a rod that narrows the nearest of its circles lies ahead, per unit off its middle"""
    g = max(-.98, min(.98, (ra - rb) / l)); return g / math.sqrt(1 - g * g)


def line(a, b, ra, rb=None):
    """a rod from a to b, ra thick at a and rb at b"""
    return stroke([a, b], [ra, ra if rb is None else rb], straight=True)


def stroke(p, w, n=6, straight=False):
    """a brush stroke through the points; w its half-width there"""
    q = pts(p) if straight else curve(p, n); ws = np.interp(np.linspace(0, len(p) - 1, len(q)), np.arange(len(p)), w)
    box = near(q, max(w) + 16); x, y = X[box], Y[box]; d = np.full((W, W), 99, F); m = d[box]
    for (a, b, ra, rb) in zip(q, q[1:], ws, ws[1:]):
        e = b - a; l = max(1e-4, float(np.hypot(*e))); e = e / l; u = (x - a[0]) * e[0] + (y - a[1]) * e[1]; v = np.abs((x - a[0]) * e[1] - (y - a[1]) * e[0])
        t = np.clip((u - v * slant(ra, rb, l)) / l, 0, 1); np.minimum(m, np.hypot(u - t * l, v) - (ra + (rb - ra) * t), out=m)
    return d


def join(*d): return np.minimum.reduce(d)
def both(*d): return np.maximum.reduce(d)
def cut(a, *b): return np.maximum.reduce([a] + [-x for x in b])
def melt(a, b, k):
    h = np.clip(.5 + .5 * (b - a) / k, 0, 1); return b + (a - b) * h - k * h * (1 - h)


def turned(p, deg, at=(0, 0), k=1.0, flip=False):
    """points scaled, mirrored and turned about 0,0, then moved to `at`"""
    p = pts(p).copy()
    if flip: p[:, 0] *= -1
    a = math.radians(deg); c, s = math.cos(a), math.sin(a)
    return p @ np.array([[c, s], [-s, c]], F) * k + np.asarray(at, F)


class Form:
    """what the painter paints: how much of each pixel is covered, how high it stands, which way it faces, its part number"""
    def __init__(s, a, z, n=None, m=None):
        s.a = a.astype(F); s.z = z.astype(F); s.m = m
        if n is None:
            gy, gx = np.gradient(ndi.gaussian_filter(z, S * .22), 1.0 / S)
            n = np.stack([-gx, -gy, np.ones_like(gx)], -1); n /= np.linalg.norm(n, axis=-1, keepdims=True)
        s.n = n.astype(F)


def cover(d): return np.clip(.5 - d * S, 0, 1)


def flat(d, bevel=4.0, high=None, how="chisel", base=0.0):
    """a flat shape with a worked edge: chisel (two slopes meeting in a ridge), round, or soft (a pillow)"""
    high = bevel if high is None else high; t = np.clip(-d / bevel, 0, 1)
    z = t if how == "chisel" else np.sqrt(1 - (1 - t) ** 2) if how == "round" else blur(ss(0, 1, t), bevel * .25)
    return Form(cover(d), z * high + base)


# ---------------------------------------------------------------- Clay: solids made of soft shapes

def rot(x=0, y=0, z=0):
    """degrees: turned about x, then y, then z (x right, y down, z to the eye)"""
    a, b, c = np.radians([x, y, z])
    A = np.array([[1, 0, 0], [0, np.cos(a), -np.sin(a)], [0, np.sin(a), np.cos(a)]])
    B = np.array([[np.cos(b), 0, np.sin(b)], [0, 1, 0], [-np.sin(b), 0, np.cos(b)]])
    C = np.array([[np.cos(c), -np.sin(c), 0], [np.sin(c), np.cos(c), 0], [0, 0, 1]])
    return (C @ B @ A).astype(F)


class Clay:
    """soft shapes melted together (k: how far they melt), each with a part number m; look() sees it straight from the front"""
    def __init__(s): s.ops = []

    def _add(s, f, c, r, k, m, cut): s.ops.append((f, np.asarray(c, F), float(r), float(k), m, cut)); return s

    def ball(s, c, r, k=1.5, m=0, cut=False, R=None):
        """a ball, or an egg when r has three numbers"""
        c = np.asarray(c, F); r3 = np.broadcast_to(np.asarray(r, F), (3,))
        def f(P):
            q = P - c
            if R is not None: q = q @ R
            q = q / r3; k0 = np.sqrt((q * q).sum(-1)); q = q / r3; return k0 * (k0 - 1) / np.maximum(np.sqrt((q * q).sum(-1)), 1e-6)
        return s._add(f, c, r3.max(), k, m, cut)

    def rod(s, a, b, ra, rb=None, k=1.5, m=0, cut=False):
        """a rod with round ends, ra thick at a and rb at b: the skin stretched over two balls"""
        a = np.asarray(a, F); b = np.asarray(b, F); rb = ra if rb is None else rb; e = b - a; l = max(1e-4, float(np.linalg.norm(e))); g = slant(ra, rb, l)
        def f(P):
            q = P - a; y = q @ e / l; x2 = np.maximum((q * q).sum(-1) - y * y, 0); t = np.clip((y - np.sqrt(x2) * g) / l, 0, 1); return np.sqrt(x2 + (y - t * l) ** 2) - (ra + (rb - ra) * t)
        return s._add(f, (a + b) / 2, l / 2 + max(ra, rb), k, m, cut)

    def path(s, p, r, k=1.5, m=0, n=5, cut=False):
        """a bent rod through the points, r its thickness at each"""
        p = np.asarray(p, float); q = []
        for i in range(len(p) - 1):
            a, b, c, d = p[max(i - 1, 0)], p[i], p[i + 1], p[min(i + 2, len(p) - 1)]
            for t in np.arange(n) / n: q.append(.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3))
        q.append(p[-1]); w = np.interp(np.linspace(0, len(p) - 1, len(q)), np.arange(len(p)), r)
        for i in range(len(q) - 1): s.rod(q[i], q[i + 1], float(w[i]), float(w[i + 1]), k if i == 0 else 0, m, cut)   # its own joints don't melt, or it swells at each
        return s

    def box(s, c, h, r=1.0, k=1.5, m=0, cut=False, R=None):
        """a box of half-size h with rounded edges r"""
        c = np.asarray(c, F); h = np.asarray(h, F); r = min(r, float(h.min()))
        def f(P):
            q = P - c
            if R is not None: q = q @ R
            q = np.abs(q) - (h - r); o = np.maximum(q, 0); return np.sqrt((o * o).sum(-1)) + np.minimum(q.max(-1), 0) - r
        return s._add(f, c, np.linalg.norm(h), k, m, cut)

    def cyl(s, c, r, h, e=1.0, k=1.0, m=0, cut=False, R=None):
        """an upright drum, radius r, half its height h, edges rounded by e"""
        c = np.asarray(c, F)
        def f(P):
            q = P - c
            if R is not None: q = q @ R
            a = np.hypot(q[:, 0], q[:, 2]) - (r - e); b = np.abs(q[:, 1]) - (h - e); return np.minimum(np.maximum(a, b), 0) + np.hypot(np.maximum(a, 0), np.maximum(b, 0)) - e
        return s._add(f, c, math.hypot(r, h), k, m, cut)

    def bar(s, a, b, w, t, r=1.0, k=1.5, m=0, up=(0, 0, 1), cut=False):
        """a box from a to b, w half its width, t half its thickness along `up`"""
        a = np.asarray(a, F); b = np.asarray(b, F); y = b - a; L = float(np.linalg.norm(y)); y = y / L
        z = np.asarray(up, F); z = unit(z - y * float(z @ y)); x = np.cross(y, z)
        return s.box((a + b) / 2, (w, L / 2, t), r, k, m, cut, np.stack([x, y, z], 1))

    def dist(s, P, ops):
        d = np.full(len(P), 1e6, F); m = np.zeros(len(P), np.int16)
        for f, _, _, k, mm, cu in ops:
            v = f(P).astype(F)
            if cu:
                k = max(k, 1e-3); h = np.clip(.5 - .5 * (d + v) / k, 0, 1); d = d + (-v - d) * h + k * h * (1 - h)
                if mm: m = np.where(h > .5, mm, m)
            else:
                m = np.where(v < d, mm, m)
                if k > 0: h = np.clip(.5 + .5 * (v - d) / k, 0, 1); d = v + (d - v) * h - k * h * (1 - h)
                else: d = np.minimum(d, v)
        return d, m

    def look(s, at=(64, 64), k=1.0, R=None, T=32):
        """the solid scaled by k, turned by R, its 0,0,0 at `at` in the tile -> a Form"""
        R = np.eye(3, dtype=F) if R is None else R; at = np.array([at[0], at[1], 0], F)
        C = [(o, (R @ o[1]) * k + at, o[2] * k) for o in s.ops]
        top = max(c[2] + r for o, c, r in C if not o[5]) + 1; low = min(c[2] - r for o, c, r in C if not o[5]) - 1
        A = np.zeros((W, W), F); Z = np.full((W, W), low, F); N = np.zeros((W, W, 3), F); N[..., 2] = 1; M = np.zeros((W, W), np.int16)
        for y0 in range(0, W, T):
            for x0 in range(0, W, T):
                xs = X[y0:y0 + T, x0:x0 + T]; wide = xs.shape[1]; xs = xs.ravel(); ys = Y[y0:y0 + T, x0:x0 + T].ravel()
                cx, cy, hw = (x0 + T / 2) / S - EDGE, (y0 + T / 2) / S - EDGE, T / 2 / S
                ops = [o for o, c, r in C if abs(c[0] - cx) < r + hw + o[3] * k + .3 and abs(c[1] - cy) < r + hw + o[3] * k + .3]
                if not any(not o[5] for o in ops): continue
                P = np.stack([xs, ys, np.full(len(xs), top, F)], 1); live = np.arange(len(xs)); hit = np.zeros(len(xs), bool); mm = np.zeros(len(xs), np.int16)
                for step in range(70):
                    d, m = s.dist((P[live] - at) @ R / k, ops); d = d * k
                    ok = d < .06; hit[live[ok]] = True; mm[live[ok]] = m[ok]
                    P[live, 2] -= np.minimum(d * .92, 14); live = live[~ok & (P[live, 2] > low)]
                    if len(live) == 0: break
                h = np.where(hit)[0]
                if len(h) == 0: continue
                Q = P[h]; e = .12; n = np.zeros((len(h), 3), F)
                for v in ((1, -1, -1), (-1, -1, 1), (-1, 1, -1), (1, 1, 1)):
                    v = np.array(v, F); n += v * s.dist((Q + v * e - at) @ R / k, ops)[0][:, None]
                n /= np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-9)
                yi, xi = y0 + h // wide, x0 + h % wide
                A[yi, xi] = 1; Z[yi, xi] = Q[:, 2]; N[yi, xi] = n; M[yi, xi] = mm[h]
        return Form(A, Z, N, M)


def moved(f, at=(0, 0), k=1.0, deg=0.0, flip=False, about=(64, 64)):
    """a Form drawn again elsewhere: mirrored, scaled and turned about a point of the tile, then moved by `at`"""
    a = math.radians(deg); c, s = math.cos(a), math.sin(a)
    x, y = (X - about[0] - at[0]) / k, (Y - about[1] - at[1]) / k
    u, v = x * c + y * s, -x * s + y * c
    if flip: u = -u
    co = [(v + about[1] + EDGE) * S - .5, (u + about[0] + EDGE) * S - .5]
    g = lambda q, o=1, cv=0.0: ndi.map_coordinates(q, co, order=o, cval=cv, prefilter=False)
    n = np.stack([g(f.n[..., i]) for i in range(3)], -1)
    if flip: n[..., 0] *= -1
    nx = n[..., 0] * c - n[..., 1] * s; ny = n[..., 0] * s + n[..., 1] * c; n = np.stack([nx, ny, n[..., 2] + 1e-4], -1)
    n /= np.linalg.norm(n, axis=-1, keepdims=True)
    return Form(g(f.a), g(f.z, 0, float(f.z.min())) * k, n, None if f.m is None else g(f.m, 0))


# ---------------------------------------------------------------- the painter

L = unit((-.52, -.62, .60)); HALF = unit(L + np.array([0, 0, 1], F)); BACK = unit((.74, .60, -.12))
INK = hexc("#140b08")


class Pic:
    def __init__(s, group):
        s.g = group; s.rgb = np.zeros((W, W, 3), F); s.a = np.zeros((W, W), F); s.z = np.zeros((W, W), F)

    def over(s, col, a):
        """lay a colour on with coverage a"""
        a = np.clip(a, 0, 1).astype(F); s.rgb = s.rgb * (1 - a[..., None]) + np.asarray(col, F) * a[..., None]; s.a = s.a * (1 - a) + a

    def glow(s, d, col, r, k=1.0):
        """light round a shape, added to what is painted already (it shows only on the emblem, or where that already is)"""
        g = np.clip(1 - np.maximum(d, 0) / r, 0, 1) ** 2 * k * s.a
        s.rgb = np.clip(s.rgb + hexc(col) * g[..., None] * (1 - s.rgb * .5), 0, 1)

    def drop(s, a, dx=1.6, dy=2.2, r=1.4, k=.55):
        """the shade a thing throws on what lies under it"""
        q = blur(ndi.shift(a, (dy * S, dx * S), order=0), r) * k; s.rgb *= 1 - q[..., None] * .9

    def put(s, f, mat, ink=1.0, tone=0.0, gloss=.4, shine=30, metal=.4, rim=None, rimk=.55, tex=0.0, grain=5.0, seed=1, edge=.5, drop=True, line=None, amb=.17, key=.84, fade=None, crease=2.2, lit=1.0):
        """paint a Form. mat: a ramp's name, or {part number: name}. ink: the dark line round it. tone lifts or lowers its light.
        gloss, shine: how strong and tight its highlight is. metal: how much it mirrors. rim: the ramp its lower right edge is lit by.
        tex: how uneven its surface is. edge: how much worn edges catch light. fade: a picture 0..1 that thins it out"""
        yy, xx = np.where(f.a > .02)
        if len(yy) == 0: return
        box = near(np.array([[xx.min(), yy.min()], [xx.max(), yy.max()]]) / S - EDGE, 20)          # only what lies round it is painted
        full, s = s, object.__new__(Pic); s.g, s.rgb, s.a, s.z = full.g, full.rgb[box], full.a[box], full.z[box]
        f = Form(f.a[box], f.z[box], f.n[box], None if f.m is None else f.m[box]); fade = None if fade is None else np.broadcast_to(fade, full.a.shape)[box]
        a, z, n = f.a, f.z, f.n; on = a > .02; wh = a.shape
        if fade is not None: a = a * fade
        if drop: s.drop(a)
        if ink > 0:
            out = ndi.distance_transform_edt(f.a < .5).astype(F) / S
            q = 1 - ss(ink - .45, ink + .25, out)
            s.over(INK if line is None else hexc(line), q * (1 if fade is None else fade))
        # light on it: what it faces, what stands in its way, what lies deep
        zf = np.where(on, z, z[on].min()); lam = np.clip(n @ L, 0, 1)
        occ = np.zeros(wh, F)
        for t in (1.2, 2.2, 3.5, 5, 7, 9.5, 12.5):
            sh = ndi.shift(zf, (-L[1] * t * S, -L[0] * t * S), order=0, mode="nearest"); occ = np.maximum(occ, sh - zf - L[2] * t / math.hypot(L[0], L[1]) * .9 - .4)
        shade = 1 - .8 * blur(ss(0, 2.2, occ), .35)
        wn = blur(on.astype(F), 2.2) + 1e-3; low = blur(zf * on, 2.2) / wn - zf; wn2 = blur(on.astype(F), 6) + 1e-3; low2 = blur(zf * on, 6) / wn2 - zf
        ao = 1 - .55 * ss(.2, 4, low) - .35 * ss(1, 10, low2); worn = ss(.3, 2.2, -low) * edge
        up = .5 - .5 * n[..., 1]
        i = (amb * (.55 + .7 * up)) * ao + key * lam * shade * lit + worn * .16 * (.4 + lam) + tone
        if metal > 0:
            r = 2 * n[..., 2:3] * n - np.array([0, 0, 1], F); q = r @ unit((-.42, -.8, .42))
            band = .10 + .62 * ss(.05, .8, q) + .34 * ss(.80, .97, q) + .30 * ss(-.25, -.75, q) * ss(-1.0, -.7, q) - .16 * ss(-.05, -.35, q) * ss(-.6, -.35, q)
            i = i * (1 - metal) + (band * (.45 + .55 * shade) * (.55 + .45 * ao) + worn * .14 + tone) * metal
        if tex > 0: i = i + noise(grain, seed)[box] * tex * .5 + noise(grain / 3, seed + 50)[box] * tex * .3
        spec = np.clip(n @ HALF, 0, 1) ** shine * gloss * shade
        i = np.clip(i, 0, 1)
        if isinstance(mat, dict):
            col = np.zeros(wh + (3,), F)
            for k, name in mat.items():
                q = f.m == k
                if q.any(): col[q] = ramp(name, i[q])
        else: col = ramp(mat, i)
        col = col + (1 - col) * np.clip(spec, 0, 1)[..., None]
        rc = RAMP[rim or s.g][3]; re = np.clip(n @ BACK, 0, 1) ** 1.6 * (1 - n[..., 2] * .55) * rimk * (.35 + .65 * ao)
        col = col + (rc - col * .4) * np.clip(re, 0, 1)[..., None]
        if crease:   # a dark line where a part stands in front of another
            hi = ndi.maximum_filter(zf, int(1.3 * S) | 1); q = ss(crease, crease * 2.4, hi - zf) * on; col = col * (1 - .72 * q[..., None]) + INK * .72 * q[..., None]
        s.over(np.clip(col, 0, 1), a); full.rgb[box] = s.rgb; full.a[box] = s.a; full.z[box] = np.where(a > .5, np.maximum(z, s.z), s.z)

    def done(s, name="", line=2.3, size=113.0):
        """the dark line round the whole emblem, then fitted to the tile's middle and shrunk to 128"""
        out = ndi.distance_transform_edt(s.a < .5).astype(F) / S; q = 1 - ss(line - .5, line + .4, out)
        a = s.a + q * (1 - s.a); rgb = s.rgb + INK * (q * (1 - s.a))[..., None]
        ys, xs = np.where(a > .3); x0, x1, y0, y1 = xs.min(), xs.max() + 1, ys.min(), ys.max() + 1
        assert min(x0, y0) > 0 and max(x1, y1) < W, name + " is drawn past the edge"
        k = max(x1 - x0, y1 - y0) * 128 / size / 2; cx, cy = (x0 + x1) / 2, (y0 + y1) / 2          # half of what the tile shows
        pad = int(max(0, k - min(cx, cy, W - cx, W - cy))) + 2; pm = np.pad(np.dstack([rgb, a]), ((pad, pad), (pad, pad), (0, 0)))
        box = (cx + pad - k, cy + pad - k, cx + pad + k, cy + pad + k)
        q = np.stack([np.asarray(Image.fromarray(pm[..., i]).resize((128, 128), Image.LANCZOS, box), F) for i in range(4)], -1)
        a = np.clip(q[..., 3], 0, 1); c = q[..., :3] / np.maximum(a, 1e-3)[..., None]
        soft = np.stack([ndi.gaussian_filter(c[..., i] * a, .9) for i in range(3)], -1) / np.maximum(ndi.gaussian_filter(a, .9), 1e-3)[..., None]
        c = np.clip(c + (c - soft) * .35, 0, 1); a = np.where(a < .02, 0, a)
        return Image.fromarray((np.dstack([c * (a > 0)[..., None], a]) * 255 + .5).astype(np.uint8), "RGBA")


# ---------------------------------------------------------------- parts many icons use

def fist(cuff=True, up=False):
    """a right fist: knuckles toward the eye, back of the hand up, thumb on the left, the arm running away from you.
    up: the thumb lies over the bent fingers, for a fist seen from its palm side. Parts 0 hand, 1 bracer, 2 its rims"""
    c = Clay()
    c.box((0, -3, -16), (16.5, 10.5, 17), 8, k=4)
    c.box((0, -7, -7), (18, 7.5, 9), 6, k=4)
    for x, r, dy in ((-14.6, 5.9, 0), (-4.9, 6.3, -1.4), (4.9, 6.1, -.5), (14.2, 5.2, 1.6)):
        c.ball((x, -10.5 + dy, 2), (r, r + 1, r + .6), k=1.6)
        c.bar((x, -9.5 + dy, 3), (x * .98, 8.5 + dy * .4, 7.5), r - .8, r * .9, 4.2, k=.8)
        c.bar((x * .98, 8.5 + dy * .4, 6.0), (x * .96, 11 + dy * .2, -9), r - .9, r * .8, 3.6, k=1.2, up=(0, 1, 0))
    t = ((-17, 4, -18), (-20.5, 12, -11), (-11, 18.5, -2.5), (5, 18.5, .5)) if up else ((-17, 4, -14), (-20.5, 10, -3), (-12, 15, 9.5), (3.5, 15.4, 13))
    c.rod(t[0], t[1], 7.4, 6.8, k=4); c.rod(t[1], t[2], 6.5, 6.0, k=1.0); c.rod(t[2], t[3], 5.9, 5.2, k=1.2)
    c.rod((0, -1, -30), (0, 0, -40), 12.5, 12.5, k=4)
    if cuff:
        A = rot(90); c.cyl((0, -1, -45), 15.5, 9.5, 2, k=.4, m=1, R=A)
        for z, r in ((-36, 17), (-54, 18.5)): c.cyl((0, -1, z), r, 2.6, 1.6, k=.3, m=2, R=A)
    return c


HAND = {0: "fists", 1: "iron", 2: "gold"}


def skull(jaw=True):
    """a skull, face to the eye, about 44 wide. Parts 0 bone, 1 the holes, 2 teeth"""
    c = Clay()
    c.ball((0, -10, 0), (22, 20, 22)); c.ball((0, 3, 7), (16.5, 13, 14), k=5)
    for x in (-1, 1): c.ball((x * 14.5, 4, 11), (6, 4.6, 6.5), k=3)
    c.rod((-15, -6, 16), (15, -6, 16), 3.6, k=5); c.box((0, 14, 11), (9.5, 7, 8.5), 4, k=3)
    for x in (-1, 1): c.ball((x * 8.6, .5, 22), (6.4, 6.6, 9), k=1.2, m=1, cut=True)
    c.ball((0, 9.5, 23), (2.6, 4.2, 6), k=.8, m=1, cut=True)
    for x in (-7.4, -4.4, -1.5, 1.5, 4.4, 7.4): c.box((x, 20.5, 17.6 - x * x * .04), (1.25, 3.4, 1.8), 1, k=.3, m=2)
    if jaw:
        for x in (-1, 1): c.rod((x * 14.5, 12, 1), (x * 10, 29, 8), 3.8, 4.2, k=2)
        c.box((0, 30.5, 11), (9.5, 4, 6), 3.6, k=3)
        for x in (-5.8, -2.9, 0, 2.9, 5.8): c.box((x, 26.4, 16.6 - x * x * .05), (1.2, 2.4, 1.6), 1, k=.3, m=2)
    return c


def palm(curl=1.0):
    """an open right hand held up, palm to the eye. Parts as the fist"""
    c = Clay()
    c.box((0, 5, 0), (15.5, 16, 6), 5.5, k=3); c.ball((9.5, 13, 4), (8, 10, 6), k=4); c.ball((-9, 13, 3), (7, 10, 5), k=4)
    for x, l, dx, r in ((-12.4, 21, -8, 4.1), (-4.4, 28, -3, 4.7), (4.2, 28, 2.5, 4.8), (12.2, 24, 7.5, 4.6)):
        c.rod((x, -6, 0), (x + dx * .45, -10 - l * .45, 2.0 * curl), r + .7, r + .2, k=1.6)
        c.rod((x + dx * .45, -10 - l * .45, 2.0 * curl), (x + dx * .8, -10 - l * .78, 6 * curl), r + .1, r - .3, k=.8)
        c.rod((x + dx * .8, -10 - l * .78, 6 * curl), (x + dx * .95, -10 - l * 1.05, 12 * curl), r - .3, r - .9, k=.8)
    c.rod((12, 14, 2), (22, 3, 5), 6.6, 5.6, k=3); c.rod((22, 3, 5), (28, -10, 10 * curl), 5.4, 4.4, k=1)
    c.rod((0, 18, -2), (0, 28, -3), 10.5, 10.5, k=4); c.cyl((0, 34, -3), 13, 7, 2, k=.4, m=1)
    for y, r in ((27, 14.4), (41, 15.6)): c.cyl((0, y, -3), r, 2.4, 1.5, k=.3, m=2)
    return c


def man(head, neck, hip, arms, legs, bulk=1.0, r=7.2):
    """a figure in armour: arms [shoulder, elbow, hand] and legs [hip, knee, ankle, toe], each point (x, y) or (x, y, z).
    Parts 0 the body, 1 the head, 2 plates (shoulders, bracers, knees, buckle), 3 belt and boots, 4 the cloth that hangs from the belt"""
    q = lambda a: np.array(tuple(a) + (0,) * (3 - len(a)), float); mid = lambda a, b, t: a + (b - a) * t
    c = Clay(); b = bulk; head, neck, hip = q(head), q(neck), q(hip); u = unit(neck - hip); x = unit((u[1], -u[0], 0)); f = unit(np.cross(x, u)); f = f * np.sign(f[2]); R = np.stack([x, u, f], 1)
    c.rod(mid(neck, hip, .30), hip, 7.4 * b, 6.2 * b, k=3); c.ball(mid(neck, hip, .30), (11 * b, 10.5 * b, 7.6 * b), k=4, R=R); c.ball(hip, (8 * b, 6.4 * b, 6.6 * b), k=3, R=R)
    c.rod(mid(neck, hip, .1), mid(neck, head, .6), 5.2 * b, 3.6 * b, k=2); c.ball(head, (r * .90, r, r * .95), k=.8, m=1); c.rod(head + (-r * .5, -r * .12, r * .55), head + (r * .5, -r * .12, r * .55), r * .36, k=1.2, m=1)
    c.box(hip + (f * 6 - u * 7) * b, (4.4 * b, 7.5 * b, 1.3 * b), 1.2, k=1, m=4, R=R); w = hip + (u * 1.6 + f * 4.2) * b; c.rod(w - x * 6 * b, w + x * 6 * b, 2.7 * b, k=.4, m=3); c.box(w + f * 2.6 * b, (2.5 * b, 2.3 * b, 1.4 * b), .8, k=0, m=2, R=R)
    for a in arms:
        a = [q(v) for v in a]; c.rod(mid(neck, hip, .14), a[0], 5.4 * b, 5 * b, k=3); c.rod(a[0], a[1], 4.7 * b, 3.7 * b, k=1.5); c.rod(a[1], a[2], 4.1 * b, 2.9 * b, k=1)
        c.ball(a[0] - (0, .8 * b, 0), (6.6 * b, 5.9 * b, 6.6 * b), k=.5, m=2); c.rod(mid(a[1], a[2], .25), mid(a[1], a[2], .82), 4.6 * b, 3.8 * b, k=.4, m=2); c.ball(a[2], 4.2 * b, k=.8)
    for a in legs:
        a = [q(v) for v in a]; c.rod(hip, a[0], 6 * b, 6.3 * b, k=3); c.rod(a[0], a[1], 6.3 * b, 4.7 * b, k=1.5); c.rod(a[1], a[2], 4.7 * b, 3.1 * b, k=1)
        c.ball(a[1], 5.3 * b, k=.4, m=2); c.rod(mid(a[1], a[2], .42), a[2], 4.7 * b, 3.9 * b, k=.4, m=3); c.rod(a[2], a[3], 4 * b, 3 * b, k=1, m=3)
    return c


def rocks(p, spots, mat="stone", **kw):
    """broken pieces flying: (x, y, size)"""
    c = Clay()
    for i, (x, y, r) in enumerate(spots):
        c.box((x - 64, y - 64, 0), (r, r * .78, r * .8), r * .22, k=0, R=rot(31 * i + 20, 47 * i + 30, 63 * i + 15))
    p.put(c.look(), mat, **{**dict(metal=0, gloss=.1, tex=.3), **kw})


def crack(p, lines, w=1.5, hot="#ffd878", glow="#ff8a1c", deep=1.2, where=None):
    """cracks that glow from inside: each a list of points, thinning to its end"""
    m = p.a if where is None else where
    for q in lines:
        d = stroke(q, np.linspace(w, w * .35, len(q)), straight=True); p.over(INK, cover(d - deep) * .85 * m); p.over(hexc(hot), cover(d) * m)
        if glow: p.glow(d, glow, 6, .55)


def flames(p, licks, name="fire", a=1.0, ink=1.3, steps=((1, .30, .50), (.62, .60, .80), (.30, .90, 1.0)), k=2.4, line=None):
    """fire, painted in tongues one inside the other. licks: (points from the root to the tip, half-width)"""
    for g, lo, hi in steps:
        d = None
        for q, w in licks:
            q = curve(q, 7); n = max(4, int(len(q) * (.42 + .58 * g))); q = q[:n]; t = np.linspace(0, 1, n)
            e = stroke(q, w * g * np.interp(t, [0, .22, .5, .78, 1], [.8, 1, .74, .36, .04]) + .15, straight=True); d = e if d is None else melt(d, e, k)
        if g == 1:
            q = 1 - ss(ink - .45, ink + .25, d); p.over(RAMP[name][0] * .55 if line is None else hexc(line), q * a); root = max(v[0][1] for v, _ in licks); top = min(v[-1][1] for v, _ in licks)
        i = lo + (hi - lo) * np.clip(ss(0, 7 * g, -d) * .6 + .5 * (Y - top) / max(1, root - top), 0, 1); p.over(ramp(name, i), cover(d) * a)


def bolt(p, q, name="elements", w=3.6, core=1.7, ink=1.2, glow=True, tone=.12):
    """lightning cut out like a jewel: q its outline"""
    d = poly(q); p.put(flat(d, w, w * 1.1), name, ink=ink, tone=tone, metal=.25, gloss=.5, edge=.8)
    if core: p.over((1, 1, 1), cover(d + core + .9) * .75); p.over((1, 1, 1), cover(d + core + 2.4))
    if glow: p.glow(d, "#%02x%02x%02x" % tuple(int(v * 255) for v in RAMP[name][3]), 9, .35)


def zig(a, b, w, n=3, amp=.55, tip=True):
    """the outline of a jagged bolt from a to b, w its half-width"""
    a, b = pts([a, b]); e = b - a; l = float(np.hypot(*e)); e = e / l; o = np.array([-e[1], e[0]], F); L1, R1 = [], []
    for i in range(n + 1):
        t = i / n; s0 = (1 if i % 2 else -1) * amp * w * 2 * (0 if i in (0, n) else 1); g = w * (1 - .75 * t if tip else 1)
        c = a + e * l * t + o * s0; k = e * w * .9 * (1 if i % 2 else -1) * (0 if i in (0, n) else 1); L1.append(c + o * g - k * .5); R1.append(c - o * g + k * .5)
    if tip: L1[-1] = R1[-1] = b
    return np.array(L1 + R1[::-1], F)


def shard(p, a, b, w, name="ice", tone=.04, **kw):
    """a cut crystal from its root a to its point b, w its half-width: one light side, one dark, a bright spine"""
    a, b = pts([a, b]); e = b - a; l = float(np.hypot(*e)); e = e / l; o = np.array([-e[1], e[0]], F)
    if o[0] * .52 + o[1] * .62 > 0: o = -o                                # o points at the light
    T, Sl, Sr, Bl, Br = b, a + e * l * .70 + o * w, a + e * l * .62 - o * w, a + o * w * .62, a - o * w * .66
    Ml, Mt = a + o * w * .12, a + e * l * .74 + o * w * .18
    f = facets([([T, Sl, Bl, Ml, Mt], (o[0] * .8, o[1] * .8, .62)), ([T, Mt, Ml, Br, Sr], (-o[0] * .75, -o[1] * .75, .66))])
    p.put(f, name, **{**dict(metal=.15, gloss=.35, tone=tone, crease=0, rim="elements", edge=0), **kw})
    p.over((1, 1, 1), cover(stroke([Ml, Mt, T], [.35, .7, .2], straight=True)) * .85)


def facets(l):
    """flat cut faces: (outline, which way it faces)"""
    a = np.zeros((W, W), F); n = np.zeros((W, W, 3), F); n[..., 2] = 1; U = None
    for q, v in l:
        d = poly(q); m = d < .3 / S; n[m] = unit(v); U = d if U is None else np.minimum(U, d)
    a = cover(U); return Form(a, ss(0, 2, -U) * 2, n)


def blade(p, at, deg, k=1.0, L=66, w=6.5, mat="iron", hilt="gold", grip="leather", guard=15, ink=1.1, leaf=0.0, curl=3.0, gem=None, **kw):
    """a sword or dagger, its guard at `at`, its point `deg` degrees round from straight up"""
    T = lambda q: turned(q, deg, at, k); m = {**dict(metal=.55, gloss=.5), **kw}
    p.put(flat(poly(T([(-2.6, 0), (2.6, 0), (2.3, 17), (-2.3, 17)])), 2.6 * k, how="round"), grip, ink=ink, metal=.1, gloss=.2)
    for y in (5, 9.5, 14): p.over(INK, cover(line(*T([(-2.6, y + 1), (2.6, y - 1)]), .45 * k)) * .8)
    c = T([(0, 20.5)])[0]; p.put(flat(disc(c[0], c[1], 4.6 * k), 4.6 * k, how="round"), hilt, ink=ink, metal=.6)
    b = [(0, -L), (w * .62, -L + w * 1.7), (w * (1 + leaf), -L * .42), (w * .92, -2), (-w * .92, -2), (-w * (1 + leaf), -L * .42), (-w * .62, -L + w * 1.7)]
    p.put(flat(poly(T(b)), w * k, w * k * .8), mat, ink=ink, **m)
    p.over(INK, cover(line(*T([(0, -6), (0, -L * .62)]), .55 * k, .2 * k)) * .55)
    g = [(-guard, -curl), (-guard * .5, 0), (0, 1), (guard * .5, 0), (guard, -curl)]
    p.put(flat(stroke(T(g), np.array([1.6, 2.5, 3.4, 2.5, 1.6]) * k), 2.8 * k, how="round"), hilt, ink=ink, metal=.6, gloss=.5)
    if gem: c = T([(0, .8)])[0]; p.put(flat(disc(c[0], c[1], 2.6 * k), 2.6 * k, how="round"), gem, ink=.6, gloss=.9, metal=0)


def star(x, y, r, inner=.28, n=4, deg=0):
    """a glint: a star with n points"""
    return poly([(x + math.sin(a) * q, y - math.cos(a) * q) for i in range(2 * n) for a, q in [(math.pi * i / n + math.radians(deg), r * (inner if i % 2 else 1))]])


def glint(p, x, y, r, col="#ffffff", glow="#ffd070", **kw):
    d = star(x, y, r, **kw); p.over(INK, (1 - ss(.7, 1.3, d)) * .9); p.over(hexc(col), cover(d)); p.glow(d, glow, r, .5)


def arc(x, y, r, a0, a1, n=14, ry=None):
    """points along an arc, degrees from the right, going down"""
    return [(x + r * math.cos(math.radians(a)), y + (ry or r) * math.sin(math.radians(a))) for a in np.linspace(a0, a1, n)]


def echo(p, f, name, a=.9, ink=.9, line=None):
    """a thing seen as a ghost: bright at its edges, thin in its middle"""
    e = np.clip(1 - f.n[..., 2], 0, 1) ** .8; q = np.clip(.30 + 1.1 * e, 0, 1) * f.a * a
    out = ndi.distance_transform_edt(f.a < .5).astype(F) / S; p.over(ramp(name, np.float32(0)) if line is None else hexc(line), (1 - ss(ink - .4, ink + .3, out)) * a * .9 * (1 - f.a) + f.a * a * .55)
    p.over(ramp(name, .5 + .5 * e), q)


GROUP = {r["id"]: r["g"] for r in json.load(open(os.path.join(ROOT, "data", "powers.json")))["powers"]}
ICONS = {}
def icon(f): ICONS[f.__name__] = f; return f



# ---------------------------------------------------------------- Fists

@icon
def stonebreaker(p):   # a stone fist, cracked and glowing from inside
    f = fist(False).look((67, 57), 2.12, rot(10, -16, 0)); p.put(f, "stone>fists:.14", metal=0, tex=.42, gloss=.12, rimk=1.0, tone=-.15, crease=1.6)
    q = [[(50, 30), (56, 42), (51, 52), (60, 63), (54, 76)], [(60, 63), (73, 60), (80, 70), (96, 66)], [(84, 30), (80, 42), (88, 52), (84, 62)], [(36, 86), (52, 82), (64, 91), (82, 86)]]; crack(p, q, 3.0, "#ffb040", "#ff7a10", 1.4)
    for l in q: d = stroke(l, np.linspace(1.5, .4, len(l)), straight=True); p.over(hexc("#fff2c0"), cover(d)); p.glow(d, "#ff8a18", 12, .45)
    rocks(p, [(14, 30, 6.5), (30, 12, 5), (108, 20, 6.5), (12, 106, 6), (108, 106, 7)], "stone>fists:.14", tone=-.08)


@icon
def second_fist(p):   # the blow and its double
    f = fist().look((66, 74), 1.36, rot(12, 34, 0)); echo(p, moved(f, (27, -34), 1.0), "fists>white:.62", a=1.0, ink=1.4); p.glow(1 - moved(f, (27, -34)).a * 99, "#ffb04a", 1, .22); p.put(moved(f, (-5, 7)), HAND)


@icon
def shockwave_punch(p):   # a fist throwing a wave ahead of it
    for r, t in ((69, 11), (52, 10), (36, 9)):
        d = both(cut(disc(46, 64, r), disc(46 - t * .62, 64, r - t * .38)), np.abs(np.arctan2(Y - 64, X - 46)) * r - r * (.95 - .003 * r)); p.put(flat(d, 4, 4.5), "fists", tone=.16, metal=.2, gloss=.6)
    p.put(fist().look((50, 62), 1.16, rot(12, 56, 0)), HAND)


@icon
def thousand_hands(p):   # so many arms that they stand round you like rays
    f = fist(False, True).look((64, 7), .72, rot(98, 0, 0))
    for i in (0, 2, 4, 6, 1, 3, 5, 7): p.put(moved(f, deg=i * 45, k=1.0 if i % 2 == 0 else .9), "fists>body:.28", tone=-.06, metal=.3, ink=1.5)
    p.put(fist(False).look((65, 62), 1.12, rot(10, -6, 0)), "fists", tone=.06, ink=2.0)


@icon
def worldpunch(p):   # the world, struck and splitting
    c = Clay(); c.ball((0, 0, 0), 36); f = c.look((78, 78)); f.m = ((noise(30, 11) + noise(11, 5) * .35) > .12).astype(np.int16)
    p.put(f, {0: "sea", 1: "fists>hunter:.45"}, tex=.15, gloss=.5, rimk=.8)
    crack(p, [[(58, 55), (70, 64), (68, 76), (84, 84), (88, 103)], [(70, 64), (88, 60), (96, 70), (111, 68)], [(60, 60), (52, 76), (58, 90), (54, 104)], [(68, 55), (82, 47), (90, 49)]], 2.0)
    d = star(56, 56, 31, .42, 9, 10); p.over(hexc("#ff9a28"), cover(both(d, disc(56, 56, 32)))); p.over(hexc("#fff2b8"), cover(d + 5))
    p.put(fist().look((47, 46), 1.0, rot(0, 0, 40) @ rot(12, 54, 0)), HAND, tone=.04)
    rocks(p, [(20, 78, 4.5), (31, 97, 3.5), (92, 27, 4.5), (110, 38, 3.5), (78, 18, 3.2)], "fists")


@icon
def long_reach(p):   # an arm that slides out of its sleeves
    c = fist(False); A = rot(90)
    for z0, z1, r in ((-31, -51, 12), (-51, -73, 17.5), (-73, -96, 23.5)):
        c.cyl((0, 0, (z0 + z1) / 2), r, (z0 - z1) / 2, 1, k=0, m=1, R=A); c.cyl((0, 0, z0 - 2), r + 3.4, 3.6, 1.7, k=0, m=2, R=A)
    c.cyl((0, 0, -98), 27, 4, 1.8, k=0, m=2, R=A)
    p.put(c.look((92, 37), 1.08, rot(0, 0, -42) @ rot(12, 72, 0)), {0: "fists", 1: "iron>fists:.35", 2: "gold"})
    for x, y, l in ((112, 68, 8), (99, 81, 14), (52, 17, 8), (28, 41, 14)): p.over(INK, cover(line((x, y), (x + l, y - l), 3.0))); p.over(hexc("#ffd890"), cover(line((x, y), (x + l, y - l), 1.7)))


@icon
def drumroll(p):   # two fists beating a war drum
    c = Clay()
    c.cyl((0, 16, 0), 33, 15, 3, k=0, m=0); c.cyl((0, 0, 0), 36.5, 3.4, 1.8, k=0, m=1); c.cyl((0, 31, 0), 34.5, 3.2, 1.6, k=0, m=1); c.cyl((0, -2.5, 0), 32.5, 1.6, 1, k=0, m=2)
    for i in range(10):
        q = lambda t, y: (34.5 * math.cos(math.radians(t)), y, 34.5 * math.sin(math.radians(t))); c.rod(q(i * 36, 2), q(i * 36 + 18, 29), 1.7, k=0, m=3); c.rod(q(i * 36 + 18, 29), q(i * 36 + 36, 2), 1.7, k=0, m=3)
    p.put(c.look((64, 74), 1.36, rot(-38, 0, 0)), {0: "body>wood:.35", 1: "fists", 2: "bone", 3: "bone"}, tex=.1)
    p.over(hexc("#c8701e"), cover(np.abs(disc(43, 70, 14, 7.5)) - .9)); p.over(hexc("#c8701e"), cover(np.abs(disc(43, 70, 21, 11)) - .8) * .7)
    f = fist().look((64, 64), .80, rot(-62, 0, 0)); p.put(moved(f, (-20, -10), deg=-12), HAND); p.put(moved(f, (24, -18), deg=14, flip=True), HAND)


@icon
def burning_knuckles(p):   # a raised fist alight
    flames(p, [([(38, 70), (20, 50), (27, 30), (15, 12)], 10), ([(50, 60), (40, 34), (52, 20), (43, 5)], 12), ([(66, 58), (72, 30), (64, 16), (74, 3)], 12), ([(84, 62), (96, 38), (88, 24), (101, 9)], 12), ([(92, 78), (112, 58), (106, 42), (115, 28)], 8), ([(34, 88), (16, 74), (18, 60), (9, 48)], 7)])
    p.put(fist(up=True).look((66, 58), 1.44, rot(98, 0, 0)), {0: "fists>fire:.2", 1: "iron", 2: "gold"}, tone=.02)
    flames(p, [([(46, 50), (40, 38), (46, 30), (41, 18)], 5), ([(66, 48), (62, 34), (68, 26), (64, 13)], 5.5), ([(86, 50), (90, 38), (85, 30), (91, 19)], 5)])


@icon
def frost_knuckles(p):   # ice grown out of the knuckles
    for a, b2, w in (((58, 40), (40, 6), 8), ((78, 38), (82, 5), 8.5), ((40, 52), (9, 28), 7.5), ((96, 46), (117, 16), 7), ((34, 70), (6, 62), 6)): shard(p, a, b2, w)
    f = fist().look((66, 66), 1.72, rot(14, -26, 0)); p.put(f, HAND)
    e = ss(12, -10, (Y - 66) + (X - 66) * .35 + noise(14, 3) * 7); p.put(f, "ice", ink=0, drop=False, fade=e * (f.m == 0), gloss=.7, tone=-.04)
    for a, b2, w in (((46, 52), (32, 28), 6), ((64, 48), (62, 20), 6.5), ((82, 52), (95, 28), 6)): shard(p, a, b2, w)


@icon
def rocket_punch(p):   # a fist that flies
    flames(p, [([(54, 74), (36, 90), (26, 102), (6, 122)], 17), ([(42, 66), (26, 72), (18, 84), (5, 92)], 10), ([(64, 86), (56, 102), (42, 110), (35, 122)], 10)], k=4)
    p.put(fist().look((88, 41), 1.24, rot(0, 0, -40) @ rot(10, 60, 0)), HAND)
    for q in (((22, 36), (46, 16)), ((86, 112), (110, 92)), ((14, 60), (27, 49))): p.over(INK, cover(line(*q, 1.0, 3.2))); p.over(hexc("#ffd890"), cover(line(*q, .3, 1.9)))


@icon
def sky_uppercut(p):   # straight up, under the chin
    d = cut(disc(68, 66, 51), disc(54, 69, 48)); d = both(d, -(Y - X * .15 - 6)); p.put(flat(d, 5, 5), "fists", tone=.14, gloss=.6, metal=.2)
    p.put(fist().look((58, 46), 1.30, rot(0, 0, -84) @ rot(10, 60, 0)), HAND)
    for x, y, r in ((22, 28, 10), (37, 13, 7), (101, 17, 9)): glint(p, x, y, r, "#fff0b0", n=5, inner=.42)


@icon
def bone_slam(p):   # a hand driving a skull into the ground
    g = [(0, 108), (14, 94), (28, 101), (38, 90), (64, 96), (90, 89), (101, 100), (115, 93), (128, 108), (114, 121), (92, 117), (70, 125), (42, 118), (14, 122)]
    p.put(flat(poly(g), 7, 6), "stone>fists:.45", metal=0, tex=.4, gloss=.1)
    crack(p, [[(40, 104), (28, 110), (12, 108)], [(88, 104), (102, 110), (118, 107)], [(58, 116), (52, 121)], [(74, 116), (82, 121)]], 2.4)
    p.put(skull(False).look((64, 85), 1.5, rot(-4, 0, 5)), {0: "bone", 1: "night", 2: "bone"}, metal=.1, ink=1.4)
    c = Clay(); c.box((0, -40, -4), (17, 12, 12), 8, k=4)
    for x, x1, y1, z1, r in ((-15, -23, -8, 24, 5.8), (-5, -8, -3, 31, 6.4), (6, 8.5, -3, 31, 6.3), (15.5, 23, -7, 25, 5.6)): c.rod((x, -38, 6), (x1, -24, z1 - 1), r, r - .2, k=1.5); c.rod((x1, -24, z1 - 1), (x1 * .95, y1, z1 + 1), r - .3, r - 1.2, k=.8)
    c.rod((-15, -38, -2), (-30, -29, 8), 6.8, 6.2, k=3); c.rod((-30, -29, 8), (-31, -11, 14), 6, 4.8, k=.8); c.rod((0, -46, -6), (0, -52, -8), 12.5, 12.5, k=4)
    c.cyl((0, -59, -7), 15.5, 7, 2, k=.4, m=1)
    for y, r in ((-52, 17), (-66, 18.5)): c.cyl((0, y, -7), r, 2.6, 1.6, k=.3, m=2)
    p.put(c.look((65, 70), 1.0, rot(0, 0, 5)), HAND, ink=1.4)
    rocks(p, [(8, 82, 5), (20, 66, 4), (120, 80, 5), (110, 64, 4)], "stone>fists:.45")


@icon
def meteor_drop(p):   # a fist falling like a burning star
    flames(p, [([(48, 82), (66, 56), (86, 40), (119, 8)], 25), ([(26, 74), (32, 44), (58, 26), (76, 6)], 15), ([(58, 104), (92, 94), (104, 68), (122, 50)], 15)], k=6)
    f = fist(False).look((50, 76), 1.28, rot(0, 0, 40) @ rot(-34, 0, 0)); p.put(f, "fists>stone:.3", metal=.2, tex=.25, tone=-.05)
    p.put(f, "fire", ink=0, drop=False, fade=ss(4, 26, (Y - 76) * .8 - (X - 50) * .62 + noise(12, 3) * 5) * .85, tone=.18)
    rocks(p, [(12, 94, 3.6), (20, 110, 4.6), (42, 117, 3.6)], "fire", tone=.1)


@icon
def catching_hands(p):   # an open hand: the shot comes in, turns round in the palm and goes back
    p.put(palm().look((55, 72), 1.3, rot(0, 0, -8)), HAND)
    q = [(122, 52), (98, 48), (70, 52), (50, 66), (57, 84), (78, 88), (98, 81)]; w = [.8, 2.5, 4.5, 6, 6, 5.2, 4.6]; h = [(96, 67), (123, 70), (106, 94)]
    d = join(stroke(q, w), poly(h)); p.put(flat(d, 5, 4, how="round"), "fire", tone=.24, metal=0, gloss=.5, rim="fire", ink=1.5); p.glow(d, "#ffb040", 10, .45)


# ---------------------------------------------------------------- Elements

def puff(l, k=2.0, z=0):
    """a cloud: balls (x, y, r) from the tile's middle"""
    c = Clay()
    for i, (x, y, r) in enumerate(l): c.ball((x, y, z + (i % 3) * 3), r, k=k)
    return c


@icon
def static_skin(p):   # ten sparks gathered in a ring, and the bolt they let go
    p.put(flat(np.abs(disc(64, 64, 46)) - 2.2, 2.2, how="round"), "iron>elements:.4", metal=.6)
    c = Clay()
    for i in range(10): a = math.radians(i * 36 - 90); c.ball((46 * math.cos(a), 46 * math.sin(a), 2), 8, k=0)
    p.put(c.look(), "elements", gloss=1.0, metal=.1, tone=.08)
    bolt(p, [(80, 24), (43, 69), (60, 70), (47, 106), (87, 55), (68, 55)], w=6, core=2.0)


@icon
def thunder_dash(p):   # a runner turned to lightning
    for q in ([(84, 26), (44, 14), (48, 24), (-22, 4), (30, 36), (24, 26), (74, 44)], [(72, 52), (34, 44), (38, 55), (-30, 52), (22, 68), (17, 57), (70, 70)], [(74, 80), (40, 82), (45, 91), (-20, 108), (34, 106), (28, 96), (78, 92)]): bolt(p, q, w=6, core=3.2, tone=.06)
    f = man((103, 27), (91, 40), (66, 70), [[(92, 50, 12), (116, 62, 16), (130, 44, 18)], [(80, 40, -10), (60, 36, -12), (48, 52, -10)]], [[(72, 76, 6), (100, 86, 10), (90, 112, 8), (105, 117, 8)], [(62, 76, -6), (44, 95, -8), (20, 92, -8), (14, 104, -8)]], bulk=1.42, r=12)
    p.put(f.look((0, 0)), {0: "elements>night:.16", 1: "elements>white:.35", 2: "elements>white:.55", 3: "elements>night:.45", 4: "elements>night:.3"}, tone=-.02, metal=.35, gloss=.8, rim="speed", rimk=.9, ink=1.9)
    for x in (107, 113): p.over((1, 1, 1), cover(disc(x, 27.5, 2.6, 1.6)))


@icon
def skyfall(p):   # bolts out of a clear sky, all landing at once
    p.put(flat(np.abs(disc(64, 101, 52, 15)) - 2.6, 2.6, how="round"), "elements", tone=-.05); p.put(flat(disc(64, 101, 30, 8.5), 8), "elements", tone=.05)
    bolt(p, [(26, 26), (12, 66), (22, 65), (17, 100), (38, 56), (28, 57), (40, 26)], w=4, core=1.4); bolt(p, [(92, 20), (84, 62), (94, 61), (104, 100), (111, 52), (101, 53), (107, 20)], w=4, core=1.4)
    bolt(p, [(54, 0), (38, 56), (56, 54), (58, 104), (90, 40), (70, 42), (84, 0)], w=6, core=2.2)
    for x, y, r in ((58, 104, 12), (17, 99, 8), (104, 99, 8)): p.over((1, 1, 1), cover(star(x, y, r, .4, 6, 15)))


@icon
def stormheart(p):   # a heart with the storm in it
    for q in (zig((30, 34), (-4, 10), 6, 3), zig((98, 34), (132, 10), 6, 3), zig((36, 84), (4, 106), 6, 3), zig((92, 84), (124, 106), 6, 3)): bolt(p, q, w=3.4, core=.9, glow=False)
    p.put(heart().look((64, 62), 1.34), "elements", gloss=1.0, shine=18, metal=.1, tone=-.10)
    bolt(p, [(74, 6), (42, 60), (61, 61), (47, 112), (89, 47), (69, 47), (86, 12)], "gold", w=6, core=2.4)


@icon
def venom_touch(p):   # a hooded snake, its fangs running
    c = Clay()
    for y, rx, r, z in ((52, 45, 11.5, 0), (37, 36, 11, -4)):
        q = [(rx * math.cos(t), y + 9 * math.sin(t), z + 12 * math.sin(t)) for t in np.linspace(-.35, 2 * math.pi - .35, 13)]; c.path(q, [r] * 13, k=0, n=3)
    c.path([(44, 50, 0), (56, 40, 2), (58, 26, 0)], [10, 6, .5], k=1); p.put(c.look((64, 66)), "elements>night:.25", tone=.02, tex=.1)
    q = [(64, 6), (88, 12), (107, 34), (103, 60), (84, 82), (76, 100), (52, 100), (44, 82), (25, 60), (21, 34), (40, 12)]; f = flat(blob(q, 7), 15, 11, "round"); f.z += 5 * np.exp(-((X - 64) / 17) ** 2) * f.a; p.put(Form(f.a, f.z), "elements", gloss=.5, tex=.06)
    for i in range(8): y = 47 + i * 6.8; w = 17 - i * .9; d = stroke([(64 - w, y - 3), (64, y + 2.4), (64 + w, y - 3)], [1.4, 3.3, 1.4]); p.over(INK, cover(d - .7) * .6 * cover(blob(q, 7))); p.over(ramp("venom", .52 + .3 * np.clip((64 - X) / 30, -1, 1) - i * .02), cover(d) * cover(blob(q, 7)))
    for x in (-1, 1): p.over(INK, cover(blob([(64 + x * 30, 28), (64 + x * 37, 40), (64 + x * 29, 54), (64 + x * 24, 42)], 6))); p.over(hexc("#c8f060"), cover(blob([(64 + x * 30, 31), (64 + x * 34.6, 40), (64 + x * 29, 50.5), (64 + x * 26, 42)], 6))); p.over(INK, cover(disc(64 + x * 30.4, 41, 2, 5)))
    c = Clay(); c.ball((0, -5, 10), (19, 10, 15)); c.ball((0, -1, 22), (12, 7.5, 11), k=5); c.path([(-15, 4, 8), (-11, 20, 17), (0, 27, 22), (11, 20, 17), (15, 4, 8)], [5.6, 5, 5.4, 5, 5.6], k=2); c.ball((0, 12, 20), (11, 10.5, 15), k=1.2, m=1, cut=True)
    for x in (-1, 1): c.rod((x * 5, -10, 24), (x * 17, -6, 15), 3.2, k=2); c.ball((x * 11.5, -4.6, 20.5), (4.4, 3.4, 3.6), k=.5, m=2); c.path([(x * 7, 4.5, 28), (x * 7.6, 13, 31), (x * 6, 24, 30)], [3.3, 2.6, .3], k=.4, m=3); c.ball((x * 3.4, -3, 32.5), (1.2, 1, 1), k=.4, m=4, cut=True)
    p.put(c.look((64, 26), 1.12), {0: "elements", 1: "blood>night:.4", 2: "gold", 3: "white", 4: "night"}, gloss=.6, tex=.06)
    for x in (-1, 1): p.over(INK, cover(disc(64 + x * 13.2, 20.8, 1.3, 3.4)))
    d = stroke([(64, 52), (63, 62), (65, 70)], [2, 1.8, 1.5]); d = join(d, stroke([(65, 69), (60, 78)], [1.4, .3]), stroke([(65, 69), (71, 77)], [1.4, .3])); p.over(INK, cover(d - 1)); p.over(hexc("#ff4a4a"), cover(d))
    for x, y, r in ((57, 66, 4.4), (71.5, 61, 4)): drop(p, x, y, r, "venom")


def drop(p, x, y, r, name, **kw):
    """a falling drop"""
    c = Clay(); c.rod((0, -1.9 * r, 0), (0, 0, 0), .2, r, k=0); p.put(c.look((x, y)), name, **{**dict(gloss=1.0, shine=16, metal=0, tone=.1, ink=1.1, rim=name if name in RAMP else None), **kw}); return c


def fur(path, r=5, n=None, seed=3):
    """a woolly edge along a line"""
    q = curve(path, 8); g = np.random.default_rng(seed); c = Clay(); l = np.concatenate([[0], np.cumsum(np.hypot(*np.diff(q, axis=0).T))]); n = n or int(l[-1] / (r * .8))
    for t in np.linspace(0, l[-1], n): c.ball((np.interp(t, l, q[:, 0]) + g.uniform(-1, 1), np.interp(t, l, q[:, 1]) + g.uniform(-1, 1), g.uniform(0, 3)), r * g.uniform(.8, 1.2), k=.4)
    return c.look((0, 0))


def flake(p, x, y, r, w=1.6, name="white"):
    """a snowflake"""
    d = None
    for i in range(6):
        a = math.radians(i * 60 + 30); q = lambda u, v: (x + r * (u * math.cos(a) - v * math.sin(a)), y + r * (u * math.sin(a) + v * math.cos(a)))
        for l in ((q(0, 0), q(1, 0)), (q(.55, 0), q(.85, .28)), (q(.55, 0), q(.85, -.28))): e = line(*l, w, w * .8); d = e if d is None else np.minimum(d, e)
    p.put(flat(d, w, how="round"), name, tone=.2, metal=0, ink=1.0)


@icon
def winter_coat(p):   # a fur-lined coat with frost at its heart
    for x in (-1, 1): p.put(flat(stroke([(64 + x * 24, 36), (64 + x * 41, 62), (64 + x * 47, 88)], [11, 12, 12.5]), 12, 9, "round"), "elements>night:.15", metal=.1, tex=.12); p.put(fur([(64 + x * 58, 90), (64 + x * 37, 94)], 6), "ice", metal=0, tone=.08)
    f = flat(blob([(64, 22), (90, 28), (93, 60), (102, 106), (82, 113), (46, 113), (26, 106), (35, 60), (38, 28)], 6), 18, 13, "round"); f.z += 2.2 * np.cos((X - 64) * .42 / (1 + (Y - 30) * .006)) * ss(50, 110, Y); f = Form(f.a, f.z)
    p.put(f, "elements>night:.10", metal=.1, tex=.12)
    for x in (-1, 1): p.over(INK, cover(stroke([(64 + x * 21, 74), (64 + x * 32, 72)], [1.6, 1.6])))
    p.put(fur([(26, 109), (46, 116), (82, 116), (102, 109)], 7), "ice", metal=0, tone=.08); p.put(fur([(64, 44), (65, 74), (64, 112)], 6.4), "ice", metal=0, tone=.08)
    p.put(fur([(64, 52), (46, 44), (38, 28), (50, 16), (78, 16), (90, 28), (82, 44), (64, 52)], 8, seed=5), "ice", metal=0, tone=.08)
    p.over(INK, cover(disc(64, 29, 13, 8))); flake(p, 64, 68, 19, 2.6)


@icon
def wildfire(p):   # what burned one is on its way to the next
    for s, dx in ((-1, 0), (1, 3)):
        flames(p, [([(64 + s * 45, 121), (64 + s * 56, 102), (64 + s * 46, 86), (64 + s * (59 + dx), 56 - dx * 3)], 13)], k=4)
        for x, y, r in ((41, 54 - dx, 4.6), (31, 36, 3.6), (49, 36, 3.2)): d = blob([(64 + s * x + 2, y - r * 2.4), (64 + s * x + r, y), (64 + s * x, y + r), (64 + s * x - r, y)], 5); p.over(hexc("#4a1002"), cover(d - 1.3)); p.over(ramp("fire", np.clip(.62 + (Y - y) / r * .16, 0, 1)), cover(d))
    flames(p, [([(50, 116), (34, 88), (46, 62), (33, 38)], 14), ([(62, 108), (54, 62), (68, 34), (57, -4)], 18), ([(76, 114), (94, 86), (82, 60), (95, 34)], 14), ([(64, 120), (64, 92), (64, 72), (64, 54)], 23)], k=5)
    p.put(skull().look((64, 88), .98), {0: "elements>bone:.35", 1: "night", 2: "bone>elements:.3"}, metal=.1, tone=-.02, rim="fire", rimk=1.0)
    for x in (55.6, 72.4): p.over(hexc("#d0f4ff"), cover(disc(x, 89, 3.6))); p.glow(disc(x, 89, 3), "#5ac8ff", 7, .8)


@icon
def brittle_bones(p):   # a frozen bone, snapped
    for a, b2, w in (((62, 46), (60, -8), 7.5), ((56, 48), (34, 2), 7), ((70, 46), (94, 0), 7), ((50, 52), (14, 22), 6.5), ((78, 50), (112, 20), 6.5)): shard(p, a, b2, w)
    for s in (-1, 1):
        c = Clay(); c.rod((s * 40, 42, 0), (s * 7, -13, 0), 10.5, 9.5, k=3); c.ball((s * 52, 42, 0), 13.5, k=4); c.ball((s * 38, 54, 2), 13, k=4); f = c.look((64, 66))
        j = poly([(64 + s * v, y) for v, y in ((-4, 30), (24, 36), (13, 48), (22, 52), (10, 58), (15, 66), (1, 72), (-14, 60))]); f.a = f.a * (1 - cover(j)); f.z = np.where(j < 0, f.z.min(), f.z)
        p.put(f, "bone>ice:.12", metal=.05, tex=.12, gloss=.5, rimk=.9); p.put(f, "ice", ink=0, drop=False, fade=ss(10, -14, (Y - 74) + noise(12, 4 + s) * 9), gloss=.9, tone=.02)
        shard(p, (64 + s * 27, 76), (64 + s * 47, 62), 5); shard(p, (64 + s * 25, 82), (64 + s * 18, 104), 5)
    rocks(p, [(64, 78, 6), (56, 96, 4), (71, 100, 5), (63, 116, 3.6)], "ice", tone=.02, tex=.1, gloss=.4); glint(p, 64, 50, 15, "#ffffff", "#9ae4ff")


@icon
def flame_roar(p):   # a lion's roar you can see: a cone of fire out of its open jaws
    O = (46, 76); V = lambda q: turned(pts(q), -20, O)                    # the head is thrown up, the fire with it
    flames(p, [(V(q), w) for q, w in (([(16, 6), (43, -4), (62, -17), (81, -35)], 14), ([(16, 8), (46, 4), (70, 1), (93, -7)], 17), ([(16, 9), (46, 14), (68, 19), (91, 25)], 17), ([(16, 10), (40, 23), (57, 38), (74, 57)], 14))], k=6)
    c = Clay(); o = np.array([-14, 0, -9.0]); c.ball(o, (27, 32, 14), k=1, m=5)
    for j, a in enumerate(np.linspace(-136, 122, 9)):                     # the mane: heavy wavy locks swept back, longest over the brow
        r = np.array([-math.cos(math.radians(a)), math.sin(math.radians(a)), 0]); d = unit(r * .85 + (-.55, .2, 0)); s = np.array([-d[1], d[0], 0]); l = (27, 22)[j % 2] + 7 * (a < -70); b = o + r * (22, 28, 0)
        c.path([o + r * (12, 15, 0) + (0, 0, 7), b + s * 3 + (0, 0, 5), b + d * l * .55 - s * 6 + (0, 0, 3), b + d * l + s * 3.6 + (0, 0, 1)], [13, 13, 8.5, .6], k=1.4, m=5 if j % 2 else 6)
    c.ball((0, -9, 3), (22, 20, 18), k=1.5); c.rod((10, -18, 1), (37, -26, 0), 13.5, 11, k=5); c.ball((37, -18, 4), (13, 10, 12), k=3); c.ball((48, -29, 0), (6.5, 6, 8.5), k=.8, m=2)          # brow, muzzle, nose
    c.rod((-2, 12, 0), (20, 42, 0), 12.5, 9.5, k=5); c.ball((23, 45, 0), (10.5, 9, 9), k=3); c.ball((1, 5, 11), (12, 13, 8), k=4); c.rod((4, 8, 0), (52, 14, 0), 3, 26, k=1.4, m=1, cut=True); c.path([(19, 51, 0), (13, 63, 0), (1, 69, 0)], [8.5, 6.5, .5], k=2, m=6)   # jaw, cheek, the open mouth, beard
    c.rod((3, -29, 12), (22, -28, 13), 6, 4, k=2); c.rod((-14, -27, 8), (-21, -40, 7), 10, 6.4, k=1.0); c.rod((-14.5, -29, 19), (-20, -38.5, 15), 5, 3, k=1, cut=True)
    for a, b, r in (((40, -12, 8), (43, 8, 9), 5.2), ((30, -9, 8), (31, 3, 8.5), 3.3), ((22, -5, 8), (23, 4, 8.5), 3.0), ((21, 37, 8), (26, 17, 9), 5.0), ((13, 28, 8), (16, 17, 8.5), 3.2)): c.rod(a, b, r, .4, k=.2, m=3)
    p.put(c.look(O, 1.0, rot(0, 0, -20)), {0: "elements", 1: "blood>night:.4", 2: "night", 3: "white", 5: "gold>leather:.45", 6: "gold>leather:.15"}, gloss=.45, tex=.06, metal=.2, rim="fire", rimk=.9, ink=1.8)
    d = poly(V([(8, -23.5), (25, -21.5), (20.5, -14), (11, -16)])); p.over(INK, cover(d - 1.8)); p.over(hexc("#fff0a8"), cover(d)); p.glow(d, "#ff7a10", 7, .8)


@icon
def frozen_fangs(p):   # ice spikes running along the ground, each taller than the last
    for a, b2, w in (((100, 112), (122, 58), 8), ((84, 112), (94, 4), 13), ((60, 112), (58, 28), 11), ((38, 112), (32, 54), 9), ((18, 112), (10, 78), 7), ((74, 113), (76, 60), 8), ((48, 113), (46, 78), 6.5), ((104, 113), (108, 84), 6.5)): shard(p, a, b2, w)
    rocks(p, [(12, 113, 6), (26, 115, 7), (42, 115, 7), (58, 116, 8), (75, 116, 8), (92, 116, 8), (108, 115, 7), (119, 113, 5)], "ice", tone=-.05, tex=.1, gloss=.4)


@icon
def blinding_dawn(p):   # the sun coming up too bright to look at
    C0 = np.array([64, 84.0])
    for k, n, off, a0, a1, w, t in ((8, "elements", 11.25, 50, 22, 6, .1), (9, "gold", 0, 64, 30, 8.4, .12)):
        for i in range(k): a = math.radians(180 + i * 22.5 + off); u = np.array([math.cos(a), math.sin(a)]); o = np.array([-u[1], u[0]]); p.put(flat(poly([C0 + u * 30 + o * w, C0 - u * u[1] * a1 + u * a0, C0 + u * 30 - o * w]), w * .8), n, tone=t, metal=.3)
    d = both(disc(64, 84, 36), Y - 84); r = np.hypot(X - 64, Y - 78); p.over(INK, cover(d - 1.4)); p.over(ramp("fire", np.clip(1.02 - ss(8, 38, r) * .56, 0, 1)), cover(d)); p.glow(disc(64, 78, 14), "#fff4c0", 20, .9)
    for y, w, h in ((88, 64, 5), (100, 48, 4.6), (111, 31, 4), (120.5, 16, 3.2)): p.put(flat(stroke([(64 - w, y), (64, y - 1.5), (64 + w, y)], [.6, h, .6]), 4, how="round"), "elements" if y > 88 else "gold", tone=.12, metal=.3)
    for r, k in ((44, .55), (34, 1)): p.over((1, 1, 1), cover(star(64, 66, r, .16)) * k)
    p.over((1, 1, 1), (1 - ss(4, 15, np.hypot(X - 64, Y - 66))))


@icon
def storm_cloud(p):   # a cloud with a temper
    bolt(p, [(56, 58), (38, 92), (54, 91), (46, 124), (82, 80), (65, 81), (78, 58)], w=6, core=2.2); bolt(p, [(92, 62), (86, 84), (94, 84), (92, 104), (108, 76), (99, 76), (106, 62)], w=4, core=1.2); bolt(p, [(24, 62), (18, 82), (25, 82), (22, 98), (37, 74), (29, 74), (36, 62)], w=4, core=1.2)
    p.put(puff([(-34, 6, 18), (-20, -12, 21), (4, -20, 25), (26, -8, 21), (40, 6, 17), (12, 6, 22), (-12, 8, 21)], 2.5).look((64, 50)), "night>elements:.5", tone=.06, metal=0, gloss=.15, tex=.18, rimk=1.0)


# ---------------------------------------------------------------- Body

def heart():
    """a full, round heart"""
    c = Clay()
    for x in (-1, 1): c.rod((x * 17, -12, 0), (x * 1.5, 33, 0), 21.5, 4, k=3)
    return c


@icon
def iron_blood(p):   # a drop of blood in an iron setting
    q = curve([(64, -4), (73, 20), (93, 48), (107, 78), (98, 110), (64, 125), (30, 110), (21, 78), (35, 48), (55, 20), (64, -4)], 8)[:-1]; d = poly(q)
    p.put(flat(d, 6, 6, "round"), "iron", metal=.8, gloss=.7, tone=.04); p.over(INK, cover(d + 9.5)); f = flat(d + 11, 26, 24, "round"); p.put(f, "blood", gloss=1.0, shine=16, metal=.05, tone=.12, ink=0)
    for x, y in ((64, 119.5), (37, 107.5), (91, 107.5), (26.5, 81), (101.5, 81), (37, 54), (91, 54), (53, 29), (75, 29)): p.put(flat(disc(x, y, 3.2), 3, how="round"), "body", tone=.18, gloss=.9, ink=.8)
    p.over((1, 1, 1), cover(stroke([(41, 88), (42, 74), (51, 58)], [.6, 3.2, .8])) * .85); p.over((1, 1, 1), cover(disc(43, 97, 2.2)) * .7)


@icon
def lifedrinker(p):   # a vampire's mouth
    p.put(flat(blob([(16, 58), (38, 38), (64, 46), (90, 38), (112, 58), (96, 88), (64, 100), (32, 88)]), 12, -6, "round"), "blood>night:.55", tone=-.1, metal=0, gloss=.1)
    c = Clay(); c.ball((0, 30, 0), (20, 9, 8)); p.put(c.look((64, 60)), "blood", gloss=.8)
    c = Clay()
    for x in range(-3, 4): c.box((x * 7.2, -6 + abs(x) * .6, 10 - abs(x)), (3.4, 7.5, 3), 2, k=0)
    for x in (-3, -2, -1, 0, 1, 2, 3): c.box((x * 6.4, 33 - abs(x) * 2.4, 8 - abs(x)), (3, 4.5, 3), 2, k=0)
    for x in (-1, 1): c.rod((x * 26, -10, 9), (x * 23, 24, 14), 6.4, .4, k=0); c.rod((x * 34, -8, 5), (x * 34, 2, 6), 4, 2, k=0)
    p.put(c.look((64, 58)), "bone", gloss=.7, tone=.08)
    c = Clay(); c.path([(-53, 0, 0), (-30, -23, 8), (0, -13, 12), (30, -23, 8), (53, 0, 0)], [3, 9.5, 8.5, 9.5, 3], k=1); c.path([(-53, 0, 0), (-34, 30, 8), (0, 45, 12), (34, 30, 8), (53, 0, 0)], [3, 8.5, 11, 8.5, 3], k=1)
    p.put(c.look((64, 58)), "body", gloss=.9, shine=20, metal=.1, tone=-.06); drop(p, 87, 96, 5, "blood", tone=.22); drop(p, 41, 90, 3.6, "blood", tone=.22)


@icon
def battle_rage(p):   # a war mask screaming, split by its own fury
    c = Clay(); c.ball((0, -8, 0), (31, 30, 20)); c.rod((0, 6, 0), (0, 28, 0), 25, 17, k=5)
    for x in (-1, 1):
        c.path([(x * 22, -26, 0), (x * 44, -32, -2), (x * 53, -52, 2), (x * 46, -68, 6)], [9, 8, 5.5, .5], k=1.5, m=3)
        c.rod((x * 4, -10, 20), (x * 26, -25, 12), 6, 5, k=2); c.ball((x * 13.5, -4, 21), (8, 5.4, 8), k=1, m=1, cut=True); c.ball((x * 13, -4, 16), (4.6, 3, 4), k=.3, m=4)
        c.path([(x * 26, 2, 10), (x * 18, 12, 18), (x * 7, 7, 22)], [4, 5, 3], k=2)
    c.rod((0, -8, 20), (0, 8, 26), 3.6, 5.4, k=2); c.ball((0, 28, 22), (17, 13, 16), k=1.2, m=1, cut=True)
    for x in (-10.5, -3.6, 3.6, 10.5): c.box((x, 19.5, 17), (3.1, 4.4, 2.5), 1.4, k=0, m=2); c.box((x * .9, 38, 15), (2.8, 3.8, 2.5), 1.4, k=0, m=2)
    for x in (-1, 1): c.rod((x * 15, 39, 14), (x * 17, 18, 20), 4.2, .4, k=0, m=2)
    p.put(c.look((64, 74)), {0: "body", 1: "night", 2: "bone", 3: "bone>body:.2", 4: "fire"}, gloss=.6, tone=-.03)
    for x in (-1, 1): p.over(hexc("#ffe870"), cover(disc(64 + x * 13, 70, 4.6, 2.8))); p.glow(disc(64 + x * 13, 70, 4), "#ff9020", 9, .7)
    crack(p, [[(70, 36), (74, 47), (69, 53), (80, 62)], [(74, 47), (84, 50)], [(88, 82), (82, 90), (86, 98)]], 1.8)


@icon
def giant_form(p):   # so big that trees stand round your ankles
    c = man((64, 14, 16), (64, 30), (64, 72), [[(31, 33), (9, 58, 8), (21, 88, 20)], [(97, 33), (119, 58, 8), (107, 88, 20)]], [[(52, 78), (45, 97, 6), (43, 112, 0), (35, 118, 10)], [(76, 78), (83, 97, 6), (85, 112, 0), (93, 118, 10)]], bulk=2.05, r=10)
    for x in (-1, 1): c.ball((64 + x * 12, 40, 12), (14, 8.5, 6), k=4); c.ball((64 + x * 43, 90, 22), 11.5, k=2)
    p.put(c.look((0, 0)), {0: "body>leather:.18", 1: "body>night:.15", 2: "iron>body:.45", 3: "leather>night:.3", 4: "blood>night:.3"}, gloss=.3, metal=.12, tex=.1)
    for x in (60, 68): p.over(hexc("#ffe890"), cover(disc(x, 15.4, 2.7, 1.7))); p.glow(disc(x, 15, 2.4), "#ffa030", 7, .8)
    for x, y, h in ((3, 122, 26), (17, 123, 17), (60, 123, 18), (71, 124, 13), (112, 123, 17), (126, 122, 25)):
        d = join(*[poly([(x, y - h * t), (x + h * w, y - h * (t - .42)), (x - h * w, y - h * (t - .42))]) for t, w in ((1.0, .22), (.8, .29), (.58, .36))]); p.put(flat(d, 4), "hunter>night:.35", tone=.1, metal=0)


@icon
def endless_breath(p):   # full lungs, lit by the breath in them
    c = Clay(); c.rod((0, -56, 0), (0, -24, 2), 7.4, 6.8, k=1, m=1)
    for i in range(5): c.cyl((0, -53 + i * 6.8, 0), 9, 2.0, 1.4, k=.6, m=1)
    for x in (-1, 1): c.rod((0, -24, 2), (x * 19, -9, 2), 6.4, 5.4, k=2, m=1); c.path([(x * 21, -28, 0), (x * 31, 2, 0), (x * 33, 34, 0)], [11, 20, 19], k=3); c.rod((x * 13, -14, 1), (x * 16, 38, 0), 6, 9, k=7)
    f = c.look((64, 66)); p.put(f, {0: "body", 1: "bone>body:.3"}, gloss=.6, tone=-.05, metal=.08, tex=.1)
    for x in (-1, 1):
        for q, w in (([(19, -4), (29, 10), (27, 26), (34, 44)], 3.2), ([(29, 10), (40, 16), (43, 30)], 2.4), ([(20, -3), (31, -8), (36, -18)], 2.4), ([(33, -6), (42, 0)], 1.8), ([(27, 26), (20, 34), (20, 44)], 2.2), ([(30, 34), (42, 40)], 1.6)):
            d = stroke([(64 + x * u, 66 + v) for u, v in q], np.linspace(w, .5, len(q))); p.over(hexc("#6a1018"), cover(d - .9) * (f.m == 0) * .8); p.over(hexc("#ffe0c8"), cover(d) * (f.m == 0)); p.glow(d, "#ff9080", 7, .35)


@icon
def spiked_hide(p):   # a hide nobody hits twice
    c = Clay()
    for i in range(11): a = math.radians(i * 360 / 11 - 90); c.rod((26 * math.cos(a), 26 * math.sin(a), 2), (57 * math.cos(a), 57 * math.sin(a), 8), 8.5, .3, k=0, m=1)
    c.ball((0, 0, 0), (36, 36, 22), k=1.5)
    for i in range(6): a = math.radians(i * 60 - 60); c.rod((17 * math.cos(a), 17 * math.sin(a), 16), (28 * math.cos(a), 28 * math.sin(a), 40), 7, .3, k=.6, m=1)
    c.rod((0, 0, 18), (-3, -4, 50), 8, .3, k=.6, m=1)
    p.put(c.look(), {0: "body>leather:.3", 1: "bone"}, tex=.25, gloss=.4, metal=.05)


@icon
def slow_mending(p):   # a torn heart being sewn up
    p.put(heart().look((62, 66), 1.22), "body", gloss=.9, shine=18, metal=.08, tone=-.06)
    q = [(47, 36), (56, 50), (48, 62), (60, 76), (56, 92)]; p.over(INK, cover(stroke(q, [1, 3.4, 3.8, 3.4, .8]))); p.over(hexc("#7a0c14"), cover(stroke(q, [.2, 1.8, 2.2, 1.8, .2])))
    for x, y, a in ((52, 43, -25), (52.5, 56, 28), (54, 69, -38), (58.5, 83, 10)):
        u, v = 9 * math.cos(math.radians(a)), 9 * math.sin(math.radians(a)); p.over(INK, cover(line((x - u, y - v), (x + u, y + v), 2.9))); p.over(hexc("#fff0d0"), cover(line((x - u, y - v), (x + u, y + v), 1.8)))
    t = [(59, 90), (72, 104), (92, 96), (86, 74), (97, 60)]; p.over(INK, cover(stroke(t, [2.6] * 5))); p.over(hexc("#fff0d0"), cover(stroke(t, [1.5] * 5)))
    n = cut(stroke([(93, 66), (108, 38), (117, 6)], [3.0, 3.9, .3]), line((96.5, 60), (99.5, 54), 1.5)); p.put(flat(n, 3.6, how="round"), "iron", metal=.8, tone=.15, ink=1.4)


@icon
def bedrock(p):   # stand like a tower
    c = Clay(); c.cyl((0, 6, 0), 27, 30, 2, k=0); c.cyl((0, -28, 0), 34, 7, 2, k=0); c.cyl((0, -20, 0), 30, 3, 1.5, k=0); c.cyl((0, 36, 0), 32, 6, 2, k=0)
    for i in range(8): a = math.radians(i * 45 + 22.5); c.box((30 * math.cos(a), -40, 30 * math.sin(a)), (7.5, 8, 5), 1.6, k=0, R=rot(0, 90 - math.degrees(a), 0))
    c.cyl((0, -36, 0), 26, 8, 1, k=0, cut=True)
    f = c.look((64, 62), 1.0, rot(-14, 0, 0)); yy = Y - 62 + ((X - 64) / 30) ** 2 * -5
    p.put(f, "stone>body:.22", metal=0, tex=.35, gloss=.08)
    for i, y in enumerate((-14, -3, 8, 19, 30)):
        on = f.a * (np.abs(X - 64) < 27) * (Y > 48); p.over(INK, cover(np.abs(yy - y) - .55) * on * .75)
        for x in range(-3, 4): u = math.asin(max(-1, min(1, (x + (i % 2) * .5) / 3.2))); p.over(INK, cover(np.abs(X - 64 - 27 * math.sin(u)) - .5) * on * (yy > y) * (yy < y + 11) * .7)
    d = poly([(60, 88), (60, 68), (64, 62), (68, 68), (68, 88)]); p.over(INK, cover(d - 1.6)); p.over(hexc("#ff7050"), cover(d)); p.over(hexc("#ffe0a0"), cover(d + 1.8)); p.glow(d, "#ff5040", 14, .5)
    c = Clay()
    for i, (x, y, r) in enumerate(((-44, 44, 13), (44, 44, 13), (-26, 50, 13), (26, 50, 13), (0, 53, 14), (-54, 52, 8), (54, 52, 8))): c.box((x, y, 24 - abs(x) * .3), (r, r * .7, r * .8), 3, k=0, R=rot(20 * i, 50 * i, 15 * i))
    p.put(c.look((64, 62)), "stone>body:.22", metal=0, tex=.4, gloss=.08, tone=-.04)


@icon
def overheal(p):   # more life than the heart can hold turns to a shield
    q = curve([(64, 4), (84, 13), (113, 16)], 8).tolist() + curve([(113, 16), (113, 58), (97, 97), (64, 125)], 8).tolist() + curve([(64, 125), (31, 97), (15, 58), (15, 16)], 8).tolist() + curve([(15, 16), (44, 13), (64, 4)], 8).tolist(); s0 = lambda k: poly([(64 + (x - 64) * k, 62 + (y - 62) * k) for x, y in q])
    p.put(flat(s0(1), 6, 6, "round"), "gold", metal=.8, gloss=.7, tone=.04); p.put(flat(s0(.83), 24, 10), "white>body:.10", metal=.45, gloss=.5, tone=-.02)
    for x, y in ((64, 11), (105, 23), (23, 23), (103, 62), (25, 62), (90, 95), (38, 95)): p.put(flat(disc(x, y, 3.0), 3, how="round"), "gold", metal=.6, tone=.15, ink=.7)
    p.put(heart().look((64, 63), 1.02), "body", gloss=1.0, shine=14, metal=.04, tone=.0, ink=1.4)
    p.over((1, 1, 1), cover(stroke([(38, 58), (38, 48), (45, 42)], [.6, 2.4, .8])) * .8)


@icon
def guardian_shell(p):   # a great shell, lit in its seams
    e = np.hypot((X - 64) / 47, (Y - 64) / 55); dome = np.sqrt(np.clip(1 - e * e, 0, 1)) * 30; sd = np.array([(64, 64), (64, 34), (64, 94), (39, 49), (89, 49), (39, 79), (89, 79), (44, 18), (84, 18), (44, 110), (84, 110)], F)
    q = np.sort(np.stack([np.hypot(X - x, (Y - y)) for x, y in sd]), 0); seam = (q[1] - q[0]) / 2; core = 1 - ss(.78, .80, e); ang = np.arctan2(Y - 64, X - 64); rim = np.abs(((ang * 18 / (2 * math.pi)) % 1) - .5) * 2 * math.pi / 18 * 48
    sm = np.where(core > .5, np.minimum(seam, (.79 - e) * 48), np.minimum(8.4 - rim, (e - .80) * 48)); z = dome + np.sqrt(1 - (1 - np.clip(sm / 6, 0, 1)) ** 2) * 6
    f = Form(cover(np.where(e < 1, -1, 1) * np.abs(1 - e) * 47), z, m=(sm < 1.3).astype(np.int16)); p.put(f, {0: "body", 1: "fire"}, gloss=.8, shine=16, metal=.2, tone=-.05, crease=0)
    p.over(hexc("#ffd070"), (1 - ss(.4, 1.5, sm)) * f.a); p.glow(sm * .8, "#ff7030", 5, .45)


# ---------------------------------------------------------------- Speed and Shadow

def wing(p, at, name, k=1.0, deg=0.0, flip=False):
    """a wing opened to the left, its root at `at`"""
    for l, a, w in ((60, 34, 7), (56, 21, 7), (50, 8, 6.6), (42, -6, 6.2), (33, -20, 5.6)):
        u = math.radians(a); q = turned([(0, 0), (-l * .45 * math.cos(u) + 4 * math.sin(u), -l * .45 * math.sin(u) - 5), (-l * math.cos(u), -l * math.sin(u))], deg, at, k, flip)
        p.put(flat(stroke(q, np.array([4, w, 2.2]) * k), 6 * k, 5 * k, "round"), name, tone=.08, metal=.15); p.over(INK, cover(stroke(q, [.8 * k, .7 * k, .1])) * .45)
    for l, a in ((30, 40), (28, 22), (24, 4)):
        u = math.radians(a); q = turned([(2, 0), (-l * .5 * math.cos(u), -l * .5 * math.sin(u) - 2), (-l * math.cos(u), -l * math.sin(u))], deg, at, k, flip); p.put(flat(stroke(q, np.array([5, 5.6, 3]) * k), 6 * k, 5 * k, "round"), name, tone=.18, metal=.15)


@icon
def fast_feet(p):   # a winged boot
    A = (74, 66); T = lambda q: turned(q, 16, A, 1.12)
    wing(p, T([(-13, -14)])[0], "speed>white:.6", 1.08, 20)
    leg = [(-19, -54), (17, -54), (15, -30), (14, -12), (25, 0), (42, 6), (53, 15), (54, 24), (30, 27), (4, 26), (-19, 27), (-22, 14), (-16, -4), (-18, -30)]
    p.put(flat(poly(T([(-23, 23), (2, 24), (12, 26), (56, 21), (57, 29), (48, 32), (10, 33), (4, 33), (3, 39), (-23, 39)])), 3.5, 3, "round"), "iron>leather:.35", metal=.4, tone=-.05)
    p.put(flat(blob(T(leg), 7), 15, 13, "round"), "speed>leather:.12", metal=.12, gloss=.5, tex=.08)
    p.put(flat(blob(T([(32, 6), (44, 5), (56, 15), (56, 25), (34, 27)]), 7), 8, 7, "round"), "iron>speed:.25", metal=.75, gloss=.7)
    for y0, x0, x1 in ((-26, -20, 17.5), (-2, -20, 21)): p.put(flat(stroke(T([(x0, y0 - 3), (0, y0 + 1), (x1, y0 - 2)]), [3.6, 4, 3.6]), 3.4, how="round"), "speed>night:.5", gloss=.5, ink=.9); c = T([(5, y0 + .5)])[0]; p.put(flat(np.abs(disc(c[0], c[1], 5)) - 2, 2, how="round"), "gold", metal=.7, tone=.1, ink=.9)
    p.put(flat(blob(T([(-24, -58), (0, -61), (23, -58), (24, -46), (12, -40), (0, -44), (-12, -39), (-23, -45)]), 6), 7, 6, "round"), "speed>white:.25", gloss=.4, tone=.03)


@icon
def momentum(p):   # a flail that swings faster with every round
    C0 = np.array([44, 84.0]); at = lambda a, r=60: (C0[0] + r * math.cos(math.radians(a)), C0[1] + r * math.sin(math.radians(a)))
    p.put(flat(stroke([at(a, 60 - .02 * max(0, -60 - a)) for a in np.linspace(-226, -40, 26)], np.linspace(.4, 17, 26), straight=True), 15, 8, "round"), "speed", tone=.10, metal=.15, gloss=.5)
    p.over(ramp("speed", 1.0), cover(stroke([at(a, 65) for a in np.linspace(-190, -52, 20)], np.linspace(.2, 3.4, 20), straight=True)) * .85); p.over(ramp("speed", .2), cover(stroke([at(a, 53) for a in np.linspace(-180, -52, 20)], np.linspace(.2, 2.6, 20), straight=True)) * .7)
    B = np.array(at(-38, 62)); u = (C0 - B) / np.linalg.norm(C0 - B); c = Clay()
    for i in range(4):
        m = B + u * (27 + i * 10.5); e = u * 5.2; o = np.array([-u[1], u[0]]) * 3.6; t = np.linspace(0, 2 * math.pi, 9)
        c.path([(*(m + e * math.cos(v) + (o * math.sin(v) if i % 2 == 0 else 0)), 0 if i % 2 == 0 else 3.6 * math.sin(v)) for v in t], [2.1] * 9, k=0, n=2)
    p.put(c.look((0, 0)), "iron>speed:.2", metal=.8, gloss=.7)
    p.put(flat(poly([(50, 77), (42, 70), (-2, 124), (8, 132)]), 6, how="round"), "leather", tex=.1); p.put(flat(stroke([(52, 84), (38, 72)], [4.2, 4.2]), 4, how="round"), "gold", metal=.6); p.put(flat(stroke([(12, 132), (-6, 117)], [4.6, 4.6]), 4, how="round"), "gold", metal=.6)
    c = Clay(); c.ball((0, 0, 0), 19, m=0)
    for v in ((1, 0, .1), (-1, 0, .1), (0, 1, .1), (0, -1, .1), (.7, .7, .1), (-.7, .7, .1), (.7, -.7, .1), (-.7, -.7, .1), (0, 0, 1), (.6, .15, .75), (-.6, -.1, .75), (.1, .62, .75), (-.1, -.62, .75)): v = unit(v); c.rod(v * 15, v * 31, 6.4, .4, k=.3, m=1)
    p.put(c.look(B), {0: "iron>speed:.35", 1: "iron>white:.4"}, metal=.7, gloss=.7, tone=.03, ink=1.4)


@icon
def blink_strike(p):   # a blade out of a tear in the air
    for i in range(8):
        a = i * 45 + 10; q = [(40 + r0 * .58 * math.cos(math.radians(a + d0)), 64 + r0 * math.sin(math.radians(a + d0))) for r0, d0 in ((44, -34), (53, 0), (62, 26))]; p.put(flat(stroke(q, [5, 5.8, .3]), 5, how="round"), "speed", tone=.05)
    e = disc(40, 64, 28, 48); p.put(flat(np.abs(e + 2) - 5, 5, how="round"), "speed>white:.25", tone=.12, gloss=.7); p.over(hexc("#0a0616"), cover(e + 5.5)); p.glow(np.abs(e + 5), "#8a5cff", 14, .8)
    g = Pic("speed"); q = [(24, 48), (92, 52), (138, 64), (92, 76), (24, 80)]; g.put(flat(poly(q), 16, 12), "iron>white:.3", ink=1.5, metal=.6, gloss=.7, tone=.05); g.put(flat(line((20, 64), (88, 64), 3.0, 1.4), 2.4, -2, "round"), "iron", ink=0, metal=.5, tone=-.10, drop=False)
    k = ((X > 40) | (e < -5.5)) * ss(20, 44, X); q = g.a * k; p.rgb = p.rgb * (1 - q[..., None]) + g.rgb * k[..., None]; p.a = np.maximum(p.a, q)
    p.glow(np.where(X > 40, 99, np.abs(e + 5)), "#a070ff", 12, .6); glint(p, 121, 58, 17, "#ffffff", "#c0a0ff")


@icon
def quick_soul(p):   # a soul on the turn: the wait runs out sooner
    p.put(flat(stroke(arc(64, 66, 47, -52, 212, 80), np.linspace(.6, 7.5, 80), straight=True), 7, how="round"), "speed>iron:.25", metal=.6, tone=.10)
    a = math.radians(214); p.put(flat(poly(turned([(0, -25), (17, 5), (0, 0), (-17, 5)], 214 + 180 - 4, (64 + 47 * math.cos(a), 66 + 47 * math.sin(a)))), 6), "speed>white:.3", tone=.15, metal=.4)
    flames(p, [([(64, 94), (50, 72), (62, 52), (52, 24)], 15), ([(68, 94), (80, 76), (74, 62), (84, 44)], 11), ([(64, 98), (62, 86), (64, 80), (64, 68)], 19)], "speed", k=5)
    for x in (57, 71): p.over(hexc("#1a0e3a"), cover(blob([(x - 4, 79), (x, 77), (x + 4, 80 + (x - 64) * -.15), (x + 1, 87), (x - 2, 86)])))


def helm():
    """a closed helmet, face to the eye. Parts 0 steel, 1 its slit and breath holes, 2 its bands"""
    c = Clay(); c.ball((0, -8, 0), (23, 25, 25)); c.cyl((0, 9, 0), 22.5, 17, 4, k=3); c.rod((0, 24, 4), (0, 31, 8), 20, 15, k=4); c.rod((0, -10, 16), (0, 26, 26), 10, 8, k=5)
    c.box((0, -4, 24), (19, 2.6, 14), 1.2, k=.6, m=1, cut=True); c.cyl((0, -10.5, 0), 25, 2.8, 1.4, k=.6, m=2); c.rod((0, -33, 6), (0, -10, 26), 2.6, 3, k=.6, m=2); c.rod((0, -10, 27.5), (0, 27, 34), 2.8, 2.2, k=.6, m=2)
    for x in (-1, 1):
        for i in range(3): c.rod((x * (8 + i * 3.6), 7 + i * 1.4, 20), (x * (8 + i * 3.6), 16 + i * .6, 40), 1.35, k=.3, m=1, cut=True)
    return c


@icon
def shadow_twin(p):   # you, and the shadow that strikes when you do
    f = helm().look((42, 80), 1.24, rot(2, -24, 0)); g = moved(f, (42, -36), 1.12, about=(42, 80))
    flames(p, [([(66, 40), (58, 18), (70, 6), (60, -14)], 13), ([(84, 26), (80, 4), (92, -8), (84, -26)], 13), ([(104, 40), (112, 18), (106, 4), (118, -14)], 12), ([(116, 62), (128, 44), (122, 32), (132, 16)], 9)], "night>speed:.62", k=6, line="#060310")
    p.put(g, {0: "night>speed:.24", 1: "night", 2: "speed>night:.35"}, tone=-.05, gloss=.3, metal=.3, rimk=1.6, rim="speed", ink=1.6)
    for x, w in ((66, 6), (86, 8)): d = blob([(x - w, 39.5), (x, 37.4), (x + w, 38.6), (x + w * .7, 43.4), (x - w * .7, 43.4)], 5); p.over(hexc("#f6eaff"), cover(d)); p.glow(d, "#b48aff", 13, 1.0)
    p.put(f, {0: "white>speed:.26", 1: "night", 2: "speed"}, tone=.0, gloss=.8, metal=.55, ink=1.8)


@icon
def time_break(p):   # an hourglass breaking, its sand hanging still
    c = Clay()
    for y in (-52, 52): c.cyl((0, y, 0), 34, 5.5, 2.2, k=0, m=1); c.cyl((0, y * .87, 0), 28, 3, 1.4, k=0, m=2)
    for x in (-1, 1): c.rod((x * 28, -46, -6), (x * 28, 46, -6), 3.4, k=0, m=1); c.ball((x * 28, 0, -6), 5.4, k=0, m=2)
    p.put(c.look((64, 64), 1.0, rot(-10, 0, 0)), {0: "speed", 1: "iron>speed:.55", 2: "gold"}, metal=.5, tone=.12)
    c = Clay(); c.ball((0, -24, 0), (21, 19, 19), k=0); c.ball((0, 24, 0), (21, 19, 19), k=0); c.rod((0, -14, 0), (0, 14, 0), 6, 6, k=7); g = c.look((64, 64)); hole = poly([(68, 36), (92, 22), (96, 52), (78, 56), (74, 47)]); g.a = g.a * (1 - cover(hole)); p.put(g, "speed>night:.30", gloss=1.0, shine=16, metal=0, tone=.07)
    for d in (both(disc(64, 40, 17, 15), 38 - Y), both(disc(64, 88, 17, 15), 82 - Y + np.abs(X - 64) * .35), line((64, 52), (64, 82), 1.7)): p.over(ramp("speed>white:.55", .55 + .35 * np.clip((70 - X) / 30, 0, 1)), cover(both(d, -hole)))
    for q in ([(74, 18), (86, 6), (90, 20)], [(94, 22), (110, 12), (108, 32)], [(98, 40), (118, 38), (106, 54)], [(88, 54), (100, 62), (86, 68)], [(80, 30), (92, 32), (84, 42)]): p.put(flat(poly(q), 4), "white>speed:.3", tone=.1, gloss=.8, metal=.2)
    for x, y in ((104, 72), (112, 62), (98, 84), (116, 22)): p.over(INK, cover(disc(x, y, 3))); p.over(hexc("#e8dcff"), cover(disc(x, y, 1.9)))
    p.over((1, 1, 1), cover(stroke([(48, 28), (45, 40), (49, 50)], [.4, 1.7, .4])) * .8); p.over((1, 1, 1), cover(stroke([(48, 78), (45, 88), (49, 98)], [.4, 1.7, .4])) * .8)


@icon
def backstabber(p):   # a dagger between the shoulders
    q = [(58, 8), (72, 18), (77, 36), (82, 46), (104, 58), (114, 84), (117, 122), (60, 126), (3, 122), (6, 84), (16, 58), (36, 46), (40, 34), (46, 18)]
    f = flat(blob(q, 7), 17, 15, "round"); d = ss(50, 84, Y); f.z += 3.0 * np.cos((X - 60) * .27) * d + 2.2 * np.cos((X - 60) * .55 + 1) * d * .4; h = blob([(58, 8), (72, 18), (77, 38), (70, 52), (58, 56), (46, 52), (39, 36), (46, 18)], 7); f.z += 9 * np.sqrt(1 - (1 - np.clip(-h / 14, 0, 1)) ** 2)
    f = Form(f.a, f.z); p.put(f, "speed>night:.30", metal=0, gloss=.25, tex=.12, tone=.02)
    p.put(flat(stroke([(38, 47), (48, 56), (59, 59), (70, 55), (80, 46)], [3, 4.6, 5, 4.6, 3]), 4.4, 4, "round"), "speed>night:.05", metal=0, gloss=.2, tone=.05)
    p.over(hexc("#2a0408"), cover(blob([(50, 82), (60, 76), (71, 82), (62, 91)], 6))); g = Pic("speed"); blade(g, (95, 30), 214, 1.32, L=54, w=8.6, guard=17, grip="blood", gem="blood", ink=1.3, leaf=.1); on = cover(Y - 82 - (X - 60) * .2) + (X > 74); g.a = g.a * np.clip(on, 0, 1); g.rgb = g.rgb * np.clip(on, 0, 1)[..., None]
    p.drop(g.a, 2, 3); p.rgb = p.rgb * (1 - g.a[..., None]) + g.rgb; p.a = np.maximum(p.a, g.a)
    for x, y1, w in ((60, 112, 4.6), (53, 98, 2.8), (67, 102, 3.2)): p.put(flat(stroke([(x, 84), (x - .6, (84 + y1) / 2), (x, y1)], [w * .8, w * .62, w]), 4, how="round"), "blood", tone=.15, gloss=.9, metal=0, ink=.9)


@icon
def perfect_timing(p):   # the hand strikes the one bright moment
    c = Clay(); c.cyl((0, 0, 0), 47, 6, 3, k=0, m=0, R=rot(90)); c.cyl((0, 0, 6), 38, 5, 1, k=0, m=1, R=rot(90), cut=True); c.cyl((0, -51, 0), 6.5, 6, 2, k=.5, m=0); c.path([(-9, -58, 0), (-7, -69, 0), (7, -69, 0), (9, -58, 0)], [2.6] * 4, k=0, m=0)
    p.put(c.look((62, 70)), {0: "speed>white:.30", 1: "night>speed:.30"}, metal=.55, tone=.06)
    d = both(disc(62, 70, 36), 15 - np.hypot(X - 62, Y - 70), np.abs(np.arctan2(Y - 70, X - 62) + math.radians(45)) * 30 - 13); p.put(flat(d, 3, 3), "speed>white:.35", tone=.15, ink=1.0); p.glow(d, "#c8a8ff", 12, .5)
    for i in range(12):
        a = math.radians(i * 30); u = np.array([math.cos(a), math.sin(a)]); q = np.array([62, 70.0]); p.over(hexc("#c8b8f0"), cover(line(q + u * 28, q + u * 33.5, 1.7)) * (0 if i in (10, 11) else 1))
    p.put(flat(poly(turned([(0, -40), (5.4, -6), (0, 12), (-5.4, -6)], 45, (62, 70))), 5), "iron", metal=.8, tone=.18); p.put(flat(disc(62, 70, 5.5), 5, how="round"), "gold", metal=.6)
    glint(p, 93, 39, 21, "#ffffff", "#c8a8ff", inner=.24)


@icon
def afterimage(p):   # you are gone; the you they strike at is only light
    a = man((38, 18), (36, 32), (34, 70), [[(20, 36), (8, 54, 8), (20, 70, 12)], [(52, 36), (66, 48, 10), (72, 30, 12)]], [[(28, 76), (20, 96, 6), (17, 116), (27, 121, 6)], [(42, 76), (50, 95, 4), (48, 116), (59, 121, 4)]], bulk=1.42, r=10.5)
    f = a.look((0, 0)); echo(p, f, "speed>white:.75", a=1.0, ink=1.6); p.glow(1 - f.a * 99, "#a88aff", 1, .28)
    c = man((112, 50, 8), (102, 60, 8), (80, 82, 8), [[(104, 66, 18), (122, 78, 22), (132, 64, 24)], [(92, 58, 0), (74, 56, -4), (64, 68, -2)]], [[(86, 88, 14), (108, 96, 18), (102, 116, 16), (114, 120, 16)], [(76, 86, 4), (60, 102, 2), (42, 106, 0), (38, 115, 0)]], bulk=1.25, r=10)
    p.put(c.look((0, 0)), {0: "speed>night:.12", 1: "speed>night:.3", 2: "iron>speed:.3", 3: "night", 4: "blood>speed:.3"}, tone=.03, gloss=.5, ink=1.5); p.over((1, 1, 1), cover(disc(118, 50, 2.6, 1.5)))


@icon
def vanishing_smoke(p):   # a hood with nothing in it but eyes, going up in smoke
    g = np.random.default_rng(8)
    def cloud(l, n, t, z=0, k=2.2):
        c = Clay()
        for x, y, r in l: c.ball((x, y, z + (y - 40) * .5), (r, r * .92, r), k=k)
        p.put(c.look((64, 64)), n, tone=t, metal=0, gloss=.08, tex=.12, grain=9, crease=3)
    cloud([(s * x + dx, y, r) for s, dx in ((-1, 0), (1, 3)) for x, y, r in ((42, 22, 15), (52, 10, 11), (36, 8, 12), (45, -5, 9 + dx))] + [(-39, -17, 5.5), (46, -22, 6), (41, -33, 3.6)], "speed>white:.15", -.08, k=3)
    c = Clay(); c.ball((0, -14, 0), (31, 35, 24)); c.rod((0, -48, -6), (7, -59, -10), 10, 2, k=6); c.rod((0, 6, 0), (0, 28, 0), 30, 34, k=6); c.ball((0, -8, 22), (19.5, 25, 20), k=2.5, m=1, cut=True); f = c.look((64, 64))
    p.put(f, {0: "speed>night:.35", 1: "night"}, metal=0, gloss=.3, tex=.08)
    for x in (-1, 1): d = blob([(64 + x * 4, 58.5), (64 + x * 14, 50.5), (64 + x * 15, 58), (64 + x * 9.5, 62)]); p.over(hexc("#f4eaff"), cover(d)); p.glow(d, "#b890ff", 10, .9)
    cloud([(-46, 34, 13), (45, 35, 14), (-30, 27, 11), (31, 28, 11), (-14, 34, 13), (15, 34, 12), (0, 42, 17), (-24, 46, 15), (24, 46, 15), (-41, 48, 11), (42, 49, 11), (-55, 42, 7), (56, 43, 7), (-10, 54, 11), (11, 54, 11)] + [(g.uniform(-46, 46), g.uniform(26, 50), g.uniform(4, 7.5)) for i in range(14)], "speed>white:.42", .02, 14)


@icon
def shadow_daggers(p):   # three daggers let go at once
    for a in (-30, 30, 0):
        u = math.radians(a); blade(p, (64 + 46 * math.sin(u), 126 - 46 * math.cos(u) + (6 if a else 0)), a, 1.3 if a == 0 else 1.18, L=70, w=7.6, mat="speed>white:%s" % (.45 if a == 0 else .18), hilt="iron>speed:.12", grip="speed>night:.5", guard=12, leaf=.16, tone=.10, gem="speed>white:.4", ink=1.4)


# ---------------------------------------------------------------- Hunter

@icon
def killers_eye(p):   # a hunter's eye with its mark in it
    up, lo = [(2, 70), (24, 42), (58, 27), (94, 36), (126, 58)], [(126, 58), (104, 84), (66, 98), (28, 90), (2, 70)]; q = curve(up, 10).tolist() + curve(lo, 10).tolist()
    p.put(flat(poly(q), 9, 7, "round"), "iron>hunter:.45", metal=.5, tone=.0, tex=.1); i = [(64 + (x - 64) * .80, 63 + (y - 63) * .72) for x, y in q]; e = poly(i)
    p.over(INK, cover(e - 1.4)); c = Clay(); c.ball((0, 0, 0), (54, 40, 26)); f = c.look((64, 63)); f.a = f.a * cover(e); p.put(f, "bone>hunter:.35", ink=0, metal=0, tone=-.08, gloss=.3)
    r = np.hypot(X - 64, Y - 62); a = np.arctan2(Y - 62, X - 64); on = cover(e); p.over(INK, cover(r - 25.5) * on)
    v = .45 + .28 * np.cos(a * 22 + np.sin(a * 7) * 2) * ss(24, 12, r) + .35 * ss(8, 22, r) - .55 * ss(19, 24.5, r) + .18 * np.clip((Y - 62) / 24, -1, 1); p.over(ramp("hunter", v), cover(r - 24) * on)
    s1 = blob([(64, 36), (69.5, 62), (64, 88), (58.5, 62)]); p.over(INK, cover(s1) * on); p.over((1, 1, 1), cover(disc(54, 51, 5.5, 4.2)) * on); p.over((1, 1, 1), cover(disc(73, 73, 2.4)) * on * .8)
    p.over(INK, ss(9, 0, Y - np.interp(X, [z[0] for z in curve(up, 10)], [63 + (z[1] - 63) * .72 for z in curve(up, 10)])) * on * .55)
    for u, w in (((64, 4), (64, 24)), ((64, 122), (64, 102)), ((14, 20), (28, 33)), ((114, 106), (100, 93))): p.put(flat(line(u, w, 3.6, 1.2), 3, how="round"), "blood>fire:.4", tone=.2, metal=.1)


@icon
def overflow(p):   # a cup that can't hold its power
    c = Clay(); c.cyl((0, 52, 0), 27, 4, 2.5, k=1); c.cyl((0, 46, 0), 19, 3, 2, k=1); c.rod((0, 46, 0), (0, 24, 0), 12, 5.4, k=4); c.ball((0, 30, 0), (10, 6.5, 10), k=1.2, m=1); c.rod((0, 12, 0), (0, -14, 0), 17, 40, k=3); c.box((0, -38, 0), (70, 20, 70), 1, k=.5, cut=True); c.cyl((0, -18, 0), 42, 4, 2.4, k=.4, m=1)
    for i in range(7): a = math.radians(i * 30); c.ball((33 * math.cos(a), -5, 33 * math.sin(a)), (5, 5, 5), k=.5, m=2)
    p.put(c.look((64, 68), 1.0, rot(-8, 0, 0)), {0: "gold>hunter:.12", 1: "gold", 2: "hunter"}, metal=.75, gloss=.7)
    d = disc(64, 47, 39, 9)
    for q, w in (([(28, 48), (20, 58), (21, 74), (20, 92)], (6, 6, 5.4, 7)), ([(100, 48), (108, 60), (107, 82), (108, 106)], (6, 6.4, 5.6, 7.4)), ([(50, 52), (49, 64), (50, 78)], (6, 5, 6.6)), ([(76, 53), (77, 62), (76, 68)], (5.4, 4.6, 5.6)), ([(46, 44), (38, 30), (22, 26)], (8, 4.5, 3)), ([(64, 42), (66, 22), (62, 6)], (12, 6, 3.4)), ([(82, 44), (92, 30), (107, 28)], (8, 4.4, 3))): d = melt(d, stroke(q, w), 4)
    d = join(d, disc(16, 22, 4.6), disc(112, 23, 4.2), disc(64, -4, 4.6), disc(43, 10, 3.6), disc(86, 11, 3.8), disc(20, 108, 3.8))
    p.put(flat(d, 8, 7, "round"), "hunter", tone=.16, gloss=1.0, shine=18, metal=.05, rim="venom"); p.over(hexc("#f0ffd0"), cover(blur(d, .8) + 4.6) * .75); p.glow(d, "#a0ff70", 9, .3)


@icon
def limit_break(p):   # a chain bursting
    p.put(flat(star(64, 64, 52, .42, 8, 22), 13, 8), "hunter", tone=.14, metal=.1, rim="venom"); p.over(hexc("#f4ffd8"), cover(star(64, 64, 31, .46, 8, 22)))
    def link(c, x, y, a, gap=0, z=0, side=False):
        u = math.radians(a); t = np.linspace(gap, 360 - gap, 17); q = [(21 * math.cos(math.radians(v)), (0 if side else 14.5) * math.sin(math.radians(v)), (14.5 if side else 0) * math.sin(math.radians(v))) for v in t]
        c.path([(x + m * math.cos(u) - n * math.sin(u), y + m * math.sin(u) + n * math.cos(u), z + o) for m, n, o in q], [7.4] * 17, k=0, n=3)
    c = Clay(); link(c, -26, 26, -45, 48); link(c, 26, -26, 135, 48); p.put(c.look((64, 64)), "iron>hunter:.15", metal=.85, gloss=.8, tone=.03)
    c = Clay(); link(c, -48, 48, -45, 0, 0, True); link(c, 48, -48, -45, 0, 0, True); p.put(c.look((64, 64)), "iron>hunter:.15", metal=.85, gloss=.8, tone=.03)
    rocks(p, [(40, 40, 6), (90, 86, 6), (62, 22, 4), (70, 108, 4), (106, 70, 4), (22, 60, 4)], "iron>hunter:.2", metal=.6, tex=0)
    for x, y in ((56, 72), (72, 56)): glint(p, x, y, 9, "#ffffff", "#b0ff80")


@icon
def lone_duel(p):   # two blades, nobody else
    blade(p, (34, 98), 39, 1.04, L=92, w=8.2, guard=18, mat="iron>speed:.2", hilt="iron", grip="night>speed:.4", ink=1.3, tone=.03); blade(p, (94, 98), -39, 1.04, L=92, w=8.2, guard=18, mat="hunter>white:.35", hilt="gold", grip="leather", ink=1.3, tone=.08)
    glint(p, 64, 60, 24, "#ffffff", "#b0ff80", inner=.22, n=4, deg=0); glint(p, 64, 60, 12, "#ffffff", "#b0ff80", inner=.35, n=4, deg=45)


@icon
def bigger_they_are(p):   # a crowned giant's skull, and the sword that did it
    c = Clay()
    for x in (-1, 1): c.path([(x * 18, -12, -4), (x * 42, -14, -2), (x * 56, -34, 4), (x * 47, -54, 10)], [10, 9, 6, .5], k=1)
    p.put(c.look((64, 74)), "bone>hunter:.5", tex=.15); p.put(skull().look((64, 78), 1.12), {0: "bone>hunter:.3", 1: "night", 2: "bone"}, metal=.1, tex=.08)
    for x in (54.4, 73.6): p.over(hexc("#c8ff80"), cover(disc(x, 79, 3.6))); p.glow(disc(x, 79, 3), "#7ad06a", 9, .8)
    k = [(40, 58), (36, 34), (48, 45), (55, 26), (64, 43), (73, 26), (80, 45), (92, 34), (88, 58), (64, 64)]; p.put(flat(poly(k), 5, 5, "round"), "gold", metal=.7, gloss=.7)
    for x, y in ((64, 54), (49, 52), (79, 52)): p.put(flat(disc(x, y, 3.2, 3.8), 3, how="round"), "blood", tone=.2, gloss=1, ink=.8)


@icon
def against_the_crowd(p):   # one against a wall of them
    L0 = ((0, -26, 20, -20), (-41, -2, 20, -6), (41, -2, 20, -6)); c = Clay()
    for x, y, r, z in L0:
        for h in (-1, 1): c.path([(x + h * r * .6, y - r * .55, z), (x + h * r * 1.12, y - r * .95, z + 2), (x + h * r * 1.0, y - r * 1.8, z + 5)], [6.4, 4.6, .3], k=.6, m=1)
        c.ball((x, y, z), (r, r * 1.05, r), k=0); c.rod((x - r * .5, y - r * .15, z + r * .7), (x + r * .5, y - r * .15, z + r * .7), r * .28, k=1.5); c.rod((x, y + r * .7, z - 5), (x, y + r * 2.7, z - 5), r * .5, r * 1.25, k=4)
    f = c.look((64, 58)); p.put(f, {0: "iron>hunter:.12", 1: "bone>hunter:.25"}, metal=.25, gloss=.4, rimk=1.2, tone=-.10, fade=1 - ss(84, 108, Y))
    for x, y, r, z in L0:
        for h in (-1, 1): d = poly([(64 + x + h * 2.6, 58 + y + 3.2), (64 + x + h * 13, 58 + y - 3.4), (64 + x + h * 11, 58 + y + 4.6)]); p.over(hexc("#ff7a30"), cover(d - .7)); p.over(hexc("#ffe070"), cover(d + .8)); p.glow(d, "#ff6a20", 8, .6)
    q = man((60, 48, 40), (60, 62, 38), (60, 90, 38), [[(76, 66, 42), (96, 60, 46), (98, 40, 48)], [(44, 66, 42), (28, 78, 46), (38, 92, 50)]], [[(52, 95, 40), (39, 108, 44), (36, 124, 40), (26, 127, 44)], [(68, 95, 40), (82, 108, 44), (86, 124, 40), (95, 127, 44)]], bulk=1.62, r=10.5)
    blade(p, (99, 37), 6, 1.1, L=60, w=9, guard=13, mat="white", ink=1.8, tone=.15); p.put(q.look((0, 0)), {0: "hunter", 1: "hunter>white:.4", 2: "iron>hunter:.3", 3: "leather", 4: "hunter>night:.4"}, tone=.10, gloss=.6, ink=1.9)


@icon
def last_word(p):   # the headsman's axe, done
    c = Clay(); c.cyl((0, 0, 0), 45, 17, 3, k=0); c.cyl((0, -15.5, 0), 41, 3, 1.5, k=0, m=1); f = c.look((64, 106), 1.0, rot(-24, 0, 0)); p.put(f, {0: "wood", 1: "wood>bone:.45"}, metal=0, tex=.25, gloss=.1)
    for r in (33, 25, 16, 7): p.over(hexc("#5a3216"), cover(np.abs(disc(64, 91.5, r, r * .42)) - .55) * .8)
    T = lambda q: turned(q, -38, (38, 47), 1.3)                                         # the axe: its edge down, its haft to the right, before it is turned
    p.put(flat(poly(T([(-12, -5.2), (58, -5.8), (62, -1), (58, 4.4), (-12, 4.2)])), 6, how="round"), "wood>leather:.4", metal=0, gloss=.3, tex=.15)
    for x in (38, 44, 50): p.put(flat(stroke(T([(x, -5.6), (x + 3.4, 4.6)]), [2.8, 2.8]), 2.6, how="round"), "hunter>night:.1", ink=.6, metal=0)
    a = [(-10, -10), (10, -10), (13, 6), (24, 22), (42, 27), (31, 42), (6, 49), (-26, 46), (-44, 31), (-24, 24), (-12, 8)]; d = poly(curve(T(a), 5, True))
    p.put(flat(d, 15, 10), "iron>white:.35", metal=.7, gloss=.7, tone=.08); p.over((1, 1, 1), cover(np.abs(d + 1.8) - .8) * cover(-poly(T([(-60, -20), (60, -20), (38, 25), (-38, 27)]))) * .75)
    p.put(flat(poly(T([(-12, -13), (12, -13), (11, 8.5), (-11, 8.5)])), 6, 6, "round"), "iron>hunter:.35", metal=.7, tone=-.02); p.put(flat(blob(T([(0, 12), (8.5, 22), (0, 34), (-8.5, 22)]), 6), 7, 6, "round"), "hunter", gloss=1.0, shine=16, tone=.12, metal=0, ink=1.2)
    w = both(poly([(0, 101), (36, 100), (62, 97), (92, 91), (112, 84), (112, 118), (0, 118)]), disc(64, 91.5, 41, 17.5)); p.over(ramp("wood>bone:.45", np.clip(.60 - (X - 64) * .004, 0, 1)), cover(w)); p.over(INK, cover(np.abs(stroke([(40, 100), (62, 97.4), (84, 93)], [0, 0, 0])) - 1.0))
    crack(p, [[(60, 98), (52, 106), (58, 115), (54, 124)], [(76, 95), (83, 105), (79, 114)]], 1.8, "#d8ff90", "#7ad06a")


@icon
def chain_reaction(p):   # one bursts, and sets off the next
    for x, y, r, a in ((106, 26, 30, 10), (20, 104, 30, 25)):
        p.put(flat(star(x, y, r, .52, 8, a), 8, 5), "fire>hunter:.25", tone=.08, metal=0, rim="fire"); p.over(hexc("#fff4a0"), cover(star(x, y, r * .62, .52, 8, a))); p.over((1, 1, 1), cover(disc(x, y, r * .2)))
    p.put(flat(star(63, 64, 60, .60, 10, 5), 12, 7), "hunter", tone=.12, metal=0, rim="venom"); p.over(hexc("#f0ffb0"), cover(star(63, 64, 44, .62, 10, 5)))
    parts = skull(False).look((63, 66), 1.38, rot(0, 0, -6)); cutl = [stroke(q, w, straight=True) for q, w in (([(54, 24), (62, 42), (52, 54), (60, 68), (54, 96)], [3.4, 2.6, 2.4, 2.2, 1.4]), ([(62, 42), (80, 50), (99, 42)], [2.6, 2.4, 3.4]), ([(52, 54), (36, 52), (24, 60)], [2.2, 2.2, 3.0]))]
    parts.a = parts.a * (1 - cover(join(*cutl))); p.put(parts, {0: "bone", 1: "night", 2: "bone"}, metal=.05, tone=.02, ink=1.2)
    for d in cutl: p.over(hexc("#fcffe0"), cover(d) * cover(disc(63, 60, 38))); p.glow(d, "#a8ff60", 7, .45)


@icon
def twin_cast(p):   # the same throw, twice
    u = unit((.70, -.72)); o = np.array([-u[1], u[0]])
    for at, dim in (((104, 62), .82), ((74, 26), 1.0)):
        at = np.array(at, F); q = lambda a, b: tuple(at + u * a + o * b); flames(p, [([q(0, -8), q(-26, -13), q(-42, -8), q(-62, -15)], 9), ([q(0, 8), q(-26, 13), q(-38, 8), q(-56, 16)], 9), ([q(8, 0), q(-22, 0), q(-50, 2), q(-84, 0)], 18)], "hunter", k=6)
        d = disc(at[0], at[1], 17); p.over(ramp("hunter", np.clip(1.02 - ss(-17, 1, d) * .62, 0, 1) * dim), cover(d)); p.over((1, 1, 1), cover(star(at[0], at[1], 24, .22, 4, 0)) * (1 if dim == 1 else .8)); p.over((1, 1, 1), cover(disc(at[0], at[1], 7)))


# ---------------------------------------------------------------- Missions

def wolfhead():
    """a wolf's head, face to the eye. Parts 0 fur, 1 mouth, 2 nose, 3 teeth, 4 eyes"""
    c = Clay(); c.ball((0, -8, 0), (22, 19, 17)); c.rod((0, 0, 10), (0, 17, 30), 11, 7, k=6)
    for x in (-1, 1):
        c.rod((x * 13, -20, -2), (x * 22, -47, 0), 9, .8, k=3); c.rod((x * 13.5, -22, 6), (x * 20, -40, 5), 4.5, .5, k=1, m=1, cut=True); c.rod((x * 16, 2, 2), (x * 29, 17, -4), 9, .6, k=4); c.rod((x * 12, 12, 2), (x * 20, 32, -4), 8, .5, k=4); c.rod((x * 21, -8, 0), (x * 33, 0, -6), 7, .6, k=4)
        c.rod((x * 4, -6, 19), (x * 16, -14, 14), 4, 3.4, k=2); c.ball((x * 9.5, -4.5, 19), (4.4, 2.6, 4), k=.6, m=4); c.rod((x * 5, 23, 31), (x * 4.6, 31, 32), 2.2, .3, k=.2, m=3)
    c.ball((0, 12.5, 37), (5, 3.6, 4), k=.4, m=2); c.rod((0, 20, 22), (0, 30, 24), 7, 5, k=2); c.rod((-6, 22, 30), (6, 22, 30), 2.2, k=.6, m=1, cut=True)
    return c


@icon
def wolf_pack(p):   # the leader, and two ghost wolves at its shoulder (not one on each side: at slot size those were its wings)
    w = wolfhead()
    for o, k, r in (((74, 24), 1.02, 5), ((30, 58), 1.1, -9)):
        echo(p, w.look(o, k, rot(0, 0, r)), "ice>white:.25", a=1.0, ink=2.0, line="#081426")
        for q in turned(pts([(-9.6, -4.5), (9.6, -4.5)]) * k, r, o): d = disc(*q, 3.9 * k, 2.5 * k); p.over(hexc("#ffffff"), cover(d)); p.glow(d, "#60c8ff", 9, .9)
    p.put(w.look((86, 84), 1.42), {0: "missions>white:.30", 1: "night", 2: "night", 3: "white", 4: "fire"}, gloss=.35, metal=.05, tone=.02, ink=2.6)
    for x in (72.4, 99.6): d = disc(x, 77.6, 4.5, 3.0); p.over(hexc("#fffbe0"), cover(d)); p.glow(d, "#ffa010", 10, .9)


@icon
def dragons_breath(p):   # a dragon's head and one straight beam of fire
    b = [(64, 60), (140, 98), (130, 105), (146, 123), (126, 119), (119, 137), (54, 82)]; p.put(flat(poly(b), 10, 7, "round"), "fire", tone=.12, metal=0, rim="fire", ink=1.6); p.over(hexc("#fff4c0"), cover(poly([(66, 67), (131, 102), (121, 106), (132, 117), (120, 115), (115, 126), (60, 76)]))); p.over((1, 1, 1), cover(poly([(68, 70), (122, 104), (115, 115), (63, 74.5)])))
    c = Clay(); c.ball((-14, -10, 0), (21, 18, 16)); c.rod((-4, -12, 0), (30, 4, 0), 13, 8, k=5); c.ball((34, 1, 4), (7, 6, 7), k=3); c.rod((-14, 6, 0), (18, 25, 0), 9.5, 6, k=5); c.path([(-22, -8, -4), (-36, 10, -6), (-34, 36, -6)], [16, 16.5, 19], k=6)
    c.path([(-20, -20, 8), (-38, -36, 10), (-56, -37, 8)], [8, 6.6, .5], k=1.5, m=1); c.path([(-28, -12, 12), (-46, -18, 14), (-58, -11, 12)], [6.6, 5, .5], k=1.5, m=1); c.rod((2, -22, 6), (-6, -36, 6), 5, .4, k=1.5, m=1); c.rod((14, -16, 6), (10, -28, 6), 4, .4, k=1.5, m=1); c.rod((36, -4, 4), (40, -14, 5), 3.6, .4, k=1, m=1)
    c.rod((-10, -17, 13), (10, -16, 12), 4.4, 3.4, k=2); c.ball((-1, -9.5, 13), (5, 3.4, 4), k=.4, m=2); c.ball((38, 0, 11), (2.4, 1.6, 2.4), k=.4, m=3, cut=True); c.rod((-14, 14, 8), (-25, 28, 8), 5, .4, k=1.5, m=1); c.rod((-46, 6, 0), (-58, 4, 0), 5.5, .4, k=1.5, m=1); c.rod((-46, 24, 0), (-58, 24, 0), 5.5, .4, k=1.5, m=1)
    for x, y, l in ((36, 8, 10), (27, 6.5, 8), (18, 4, 7)): c.rod((x, y, 6), (x - 1, y + l, 7), 2.8, .3, k=.2, m=4)
    for x, y, l in ((17, 20, 8), (8, 17, 7)): c.rod((x, y, 7), (x + 2, y - l, 8), 2.6, .3, k=.2, m=4)
    c.box((-30, 54, 0), (60, 14, 40), 1, k=.5, cut=True); p.put(c.look((56, 45), 1.36, rot(0, 0, 6)), {0: "missions>fire:.14", 1: "bone", 2: "fire", 3: "night", 4: "white"}, metal=.35, tex=.16, grain=3.4, gloss=.5, tone=.03); p.glow(poly(b), "#ffa030", 14, .5)
    p.over((1, 1, 1), cover(disc(56, 31.5, 3.0, 2.1)))


@icon
def stone_sentinels(p):   # two stone guards, shoulder to shoulder
    def heater(a, k): return blob([(a - 23 * k, 58), (a, 53.5), (a + 23 * k, 58), (a + 22 * k, 84), (a + 13 * k, 105), (a, 118), (a - 13 * k, 105), (a - 22 * k, 84)], 5)
    c = Clay()
    for s in (-1, 1): c.rod((s * 56, -58, 2), (s * 56, 56, 2), 3.2, k=0); c.rod((s * 56, -78, 2), (s * 56, -58, 2), .4, 7.5, k=.5, m=2); c.ball((s * 56, -56, 2), 5, k=.3)
    for s in (-1, 1):
        a = s * 29; c.rod((a - 18, -14, 0), (a + 18, -14, 0), 11.5, k=1.5); c.box((a, 16, -2), (17, 30, 9), 5, k=4); c.box((a, 48, 0), (18, 10, 11), 3, k=2)
        c.cyl((a, -34, 2), 13, 14, 4, k=1.5); c.ball((a, -46, 2), (12.6, 8, 12.6), k=1); c.box((a, -37, 14.5), (2.2, 14, 2.4), 1.2, k=.6, m=2); c.cyl((a, -41, 2), 14.4, 2.2, 1, k=.4, m=2); c.box((a, -34.6, 14), (9.5, 2.5, 5), 1, k=.4, m=1, cut=True)
    c.box((0, 58, 0), (62, 5.5, 15), 2.5, k=1); p.put(c.look((64, 64)), {0: "stone", 1: "night", 2: "missions"}, metal=.1, tex=.32, gloss=.12, tone=.0)
    for s in (-1, 1):
        a = 64 + s * 29
        for h in (-5, 5): d = disc(a + h, 29.4, 3.3, 1.9); p.over(hexc("#fff2a0"), cover(d)); p.glow(d, "#ffc030", 7, .8)
        p.put(flat(heater(a, 1), 5, 6, "round"), "missions", metal=.6, tone=.02, gloss=.5); p.put(flat(heater(a, 1) + 5, 12, 6, "round"), "stone", metal=.05, tex=.3, tone=.02)
        g = join(poly([(a, 64), (a + 8.5, 80), (a, 100), (a - 8.5, 80)])); g = cut(g, poly([(a, 71), (a + 4.4, 80), (a, 91), (a - 4.4, 80)])); g = join(g, disc(a, 80.5, 2.2)); p.over(INK, cover(g - 1.1)); p.over(hexc("#ffe27a"), cover(g)); p.glow(g, "#ffb020", 7, .5)


@icon
def tidal_wave(p):   # a wall of water about to fall
    q = [(2, 118), (8, 84), (22, 52), (46, 26), (76, 12), (104, 18), (120, 38), (122, 58), (112, 66), (108, 54), (96, 44), (82, 46), (74, 58), (74, 76), (86, 92), (106, 100), (128, 100), (128, 118)]
    d = poly(curve(q[:9], 7).tolist() + curve(q[8:], 7).tolist()); p.put(flat(d, 16, 10, "round"), "sea", gloss=.7, metal=.1, tone=-.05)
    for i, k in enumerate((.86, .70, .54)):
        w = [(64 + (x - 64) * k + (1 - k) * 22, 118 + (y - 118) * k) for x, y in curve(q[:7], 8)]; p.over(ramp("sea", .92 if i % 2 == 0 else .25), cover(stroke(w[4:-2], np.interp(np.linspace(0, 1, len(w) - 6), [0, .4, 1], [.4, 3.0 - i * .5, .5]), straight=True)) * cover(d + 2) * .85)
    p.put(fur([(24, 48), (46, 25), (76, 11), (104, 17), (121, 38), (122, 60), (111, 70)], 7.5, seed=9), "missions>white:.6", tone=.10, metal=0, gloss=.3); p.put(fur([(76, 108), (96, 112), (116, 108), (127, 112)], 7, seed=4), "missions>white:.6", tone=.10, metal=0, gloss=.3)
    for x, y, r in ((98, 78, 3.6), (110, 86, 2.8), (92, 64, 2.6), (118, 78, 2.4), (6, 62, 3), (30, 22, 3.2), (16, 40, 2.4)): p.put(flat(disc(x, y, r), r, how="round"), "missions>white:.6", tone=.2, metal=0, ink=.9)


@icon
def moonlit_blood(p):   # a crescent moon that bleeds
    d = cut(disc(56, 62, 52), disc(76, 52, 43)); p.put(flat(d, 15, 12, "round"), "missions>white:.35", tex=.15, grain=9, metal=.2, gloss=.6, tone=.04)
    for x, y, r in ((16, 66, 4.5), (30, 92, 5.5), (20, 44, 3.2), (46, 104, 3.6)): p.over(ramp("missions", .42), cover(disc(x, y, r)) * .55); p.over(ramp("missions", .95), cover(cut(disc(x, y, r), disc(x - 1, y - 1.2, r))) * .7)
    c = Clay(); c.rod((0, -38, 0), (0, 8, 0), .4, 22, k=0); p.put(c.look((82, 72)), "blood", gloss=1.0, shine=14, metal=.05, tone=.12, ink=1.5); drop(p, 100, 113, 5, "blood", tone=.2); drop(p, 60, 115, 3.8, "blood", tone=.2)


@icon
def mirror_skin(p):   # an arrow turned back by a polished shield
    c = Clay(); c.cyl((0, 0, 0), 49, 5, 3, k=0, R=rot(90)); c.cyl((0, 0, 6), 40, 5, 1, k=0, cut=True, R=rot(90)); c.ball((0, 0, 0), (40.5, 40.5, 14), k=0, m=1)
    for i in range(8): a = math.radians(i * 45 + 22.5); c.ball((44.5 * math.cos(a), 44.5 * math.sin(a), 5.5), 3, k=0, m=2)
    f = c.look((44, 64), 1.12, rot(0, 40, 0)); p.put(f, {0: "missions", 1: "white>elements:.22", 2: "gold"}, metal=.95, gloss=.9)
    q = (f.m == 1) * f.a
    for t, w in ((52, 5), (66, 2)): p.over((1, 1, 1), cover(np.abs(X * .72 + Y * .5 - t) - w) * q * .8)
    h = [(126, 116), (93, 109), (113, 86)]; d1 = stroke([(128, 4), (72, 60)], [2.4, 3.6], straight=True); d2 = join(stroke([(72, 60), (106, 100)], [3.8, 5], straight=True), poly(h))
    p.put(flat(poly([(133, -8), (136, 2), (118, 21), (108, 12)]), 5), "body", tone=.05, ink=1.2); p.put(flat(d1, 5, how="round"), "wood", tone=.12, metal=.1, ink=1.5); p.put(flat(d2, 5, how="round"), "gold", tone=.18, metal=.3, ink=1.6); p.glow(d2, "#ffe08a", 8, .4)
    glint(p, 71, 60, 24, "#ffffff", "#ffe08a", n=8, inner=.4)


@icon
def black_sun(p):   # a dead star that pulls everything in
    for i in range(10):
        a = i * 36; q = [(64 + r * math.cos(math.radians(a + t)), 64 + r * math.sin(math.radians(a + t))) for r, t in ((28, 40), (38, 26), (49, 8), (59 if i % 2 else 50, -16))]; p.put(flat(stroke(q, [7.5, 6.4, 4.2, .3]), 6), "missions" if i % 2 else "fire", tone=.10, metal=.3)
    r = np.hypot(X - 64, Y - 64); p.put(flat(np.abs(r - 29.5) - 4, 4, how="round"), "missions>white:.6", tone=.28, metal=.1); p.over(hexc("#fffdf0"), cover(np.abs(r - 29) - 1.4)); p.over(hexc("#040208"), cover(r - 27)); p.over(hexc("#5a3a9a"), ss(16, 27, r) * cover(r - 27) * ss(-.2, 1, ((X - 64) * .7 + (Y - 64) * .7) / 27) * .8)
    p.over(hexc("#2c2040"), cover(disc(55, 53, 9, 6)) * .55)
    for x, y, k in ((12, 22, 4.2), (116, 30, 3.8), (107, 112, 4.4), (18, 106, 3.6)): rocks(p, [(x, y, k)], "stone>missions:.3")


@icon
def riders_fury(p):   # a war horse at full gallop, its mane on fire
    flames(p, [([(58, 30), (40, 16), (24, 20), (4, 2)], 12), ([(48, 46), (28, 36), (14, 42), (-8, 28)], 13), ([(42, 64), (22, 60), (8, 68), (-12, 58)], 13), ([(38, 84), (18, 84), (6, 94), (-10, 90)], 12), ([(38, 102), (22, 106), (10, 116), (-2, 117)], 9)], k=3)
    c = Clay(); c.rod((-4, -30, 0), (32, 14, 0), 14, 9.5, k=5); c.ball((4, -14, 0), (17, 17, 14), k=5); c.ball((38, 20, 0), (11, 10, 10), k=5); c.ball((33, 28, 1), (8, 5, 8), k=3); c.path([(-6, -22, -2), (-22, 6, -4), (-26, 48, -4)], [17, 20, 27], k=6); c.rod((6, -4, 6), (-10, 44, 14), 5, 7, k=8)
    for z in (-7, 7): c.rod((-8, -40, z), (-13 + z * .5, -62, z + 1), 6.4, .6, k=2); c.rod((-7, -42, z + 4), (-12 + z * .5, -57, z + 5), 3, .4, k=.6, m=2, cut=True)
    c.ball((9, -21, 14), (5, 4, 4), k=.6, m=1); c.rod((3, -27, 13), (15, -24, 12), 2.6, k=2); c.ball((43, 16, 9), (3.4, 2.4, 4), k=.6, m=2, cut=True); c.rod((28, 27, 11), (46, 27.5, 8), 1.2, k=.4, m=2, cut=True); c.box((0, 78, 0), (70, 18, 40), 1, k=.5, cut=True)
    f = c.look((66, 66), 1.08); p.put(f, {0: "missions>wood:.32", 1: "fire", 2: "night"}, gloss=.5, metal=.2, tone=.02, tex=.08)
    p.over(INK, cover(disc(76, 43, 2.2, 3.4))); p.over((1, 1, 1), cover(disc(74.4, 41.6, 1.3)))
    for i, q in enumerate(([(85, 81), (80, 100), (58, 112), (36, 104)], [(103, 65), (97, 75), (85, 81)], [(52, 28), (62, 50), (72, 68), (85, 81)], [(80, 28), (66, 38), (58, 40)])):   # the rein back to your hand, then the bridle
        d = stroke(q, [3.2] * len(q)); on = 1 if i == 0 else f.a; p.over(INK, cover(d - 1.2) * on); t = np.clip(.52 + (64 - X) * .003 - (Y - 64) * .002, 0, 1); p.over(ramp("blood", t), cover(d) * on); p.over(hexc("#ff9a80"), cover(stroke([(x - .8, y - .9) for x, y in q], [.7] * len(q))) * on * .7)
    for x, y, r in ((85, 81, 5), (59, 41, 3.4), (97, 74, 2.6), (66, 57, 2.4)): p.put(flat(disc(x, y, r), r, how="round"), "gold", metal=.6, tone=.12, ink=1.0)


def coin(p, x, y, r, sq=.7, deg=0.0):
    """a gold coin with a star struck in it, tipped: sq is its height to its width"""
    e = lambda k, dy=0.0: poly(turned([(k * r * math.cos(t), k * r * sq * math.sin(t) + dy) for t in np.linspace(0, 2 * math.pi, 36, endpoint=False)], deg, (x, y)))
    p.put(flat(melt(e(1, r * .24), e(1), .5), 3, how="round"), "gold", metal=.6, tone=-.16); p.put(flat(e(1), 2.6, 2.6, "round"), "gold", metal=.6, gloss=.8, tone=.12, ink=.5); p.put(flat(e(.74), 1.6, -1.6, "round"), "gold", metal=.4, tone=.02, ink=0, drop=False)
    s0 = [(math.sin(a) * q, -math.cos(a) * q * sq) for i in range(10) for a, q in [(math.pi * i / 5, r * (.27 if i % 2 else .60))]]; p.put(flat(poly(turned(s0, deg, (x, y))), 2), "gold", metal=.3, tone=.22, ink=.6)


@icon
def golden_fist(p):   # a fist of gold, paying as it hits
    coin(p, 122, 22, 13, .82, 30); coin(p, 129, 58, 16, .78, -20)
    p.put(fist(False).look((60, 58), 1.9, rot(12, -8, 0)), "gold", metal=1.0, gloss=.9, shine=40, tone=.06, ink=1.5)
    coin(p, 113, 96, 20, .8, 14); coin(p, 72, 118, 17, .62, -8); glint(p, 36, 22, 15, "#ffffff", "#ffe08a")


@icon
def lemon_rush(p):   # a lemon going faster than a lemon should
    for q, w in (([(74, 30), (38, 28), (-6, 38)], 6.5), ([(56, 60), (24, 62), (-16, 70)], 8), ([(66, 94), (34, 100), (2, 108)], 6.5)): p.put(flat(stroke(q, [w, w * .8, .3]), 6, how="round"), "missions>white:.5", tone=.15, metal=0, gloss=.6)
    c = Clay(); c.ball((0, 0, 0), (39, 31, 31)); c.rod((26, 0, 0), (47, 0, 0), 15, 5, k=9); c.rod((-28, 0, 0), (-41, 0, 0), 11, 6, k=7); f = c.look((78, 64), 1.0, rot(0, 0, -20)); p.put(f, "lemon", tex=.07, grain=2.2, gloss=.9, shine=20, metal=.04, tone=.06, rim="lemon")
    p.put(flat(blob([(43, 77), (30, 66), (10, 66), (-2, 78), (14, 88), (32, 88)], 7), 9, 6), "hunter", tone=.06, gloss=.6); p.over(ramp("hunter", .2), cover(stroke([(42, 78), (24, 77), (6, 77)], [1.2, .9, .3])))
    p.put(flat(stroke([(45, 76), (37, 80)], [3.2, 3.8]), 3, how="round"), "wood", metal=0)
    for x, y, r in ((106, 18, 4.4), (124, 34, 3.4), (116, 100, 4.2), (98, 112, 3.2)): drop(p, x, y, r, "lemon", tone=.2)


@icon
def blade_storm(p):   # a whirlwind of swords
    ring = lambda i: (64 + (-3, 5, -4, 4, -2, 1)[i], (22, 42, 61, 79, 96, 111)[i], (54, 45, 36, 27, 18, 10)[i])
    for i in range(6): x, y, r = ring(i); p.put(flat(stroke(arc(x, y, r, 186, 354, 12, r * .30), np.r_[1, np.linspace(3, 5, 10), 1] * (.7 + r / 110)), 6, how="round"), "missions>night:.45", tone=-.04, metal=.1, ink=1.0)
    blade(p, (96, 6), 252, .84, L=66, w=9, guard=13, mat="iron", hilt="gold", grip="leather"); blade(p, (28, 62), 63, .78, L=62, w=9, guard=13, mat="iron", hilt="gold", grip="leather")
    for i in range(6):
        x, y, r = ring(i); w = np.r_[.4, np.linspace(2.4, 7.4, 9), 6, 4, 2, .4] * (.62 + r / 110); q = arc(x, y, r, 174, -8, 14, r * .34); p.put(flat(stroke(q, w), 7, how="round"), "missions>white:%.2f" % (.45 + .04 * i), tone=.08, metal=.15, gloss=.5, ink=1.0)
        p.over(ramp("missions", .34), cover(stroke([(a, b + 1.5) for a, b in q], w * .16)) * .8)
    blade(p, (22, 28), 98, .96, L=68, w=9.2, guard=14, mat="white", hilt="gold", grip="leather", tone=.05); blade(p, (101, 66), 262, .86, L=62, w=9.2, guard=13, mat="white", hilt="gold", grip="leather", tone=.05); blade(p, (43, 96), 108, .68, L=58, w=9.2, guard=13, mat="white", hilt="gold", grip="leather", tone=.05)


@icon
def living_weapon(p):   # a sword that has begun to look back
    for q, w in (([(52, 86), (26, 86), (6, 68), (11, 44)], 8.6), ([(76, 86), (102, 86), (122, 68), (117, 44)], 8.6), ([(54, 100), (36, 113), (16, 111), (0, 122)], 8), ([(74, 100), (92, 113), (112, 111), (128, 122)], 8)): p.put(flat(stroke(q, [w, w * .85, w * .55, .4]), 7, how="round"), "blood>missions:.2", tone=.08, gloss=.8, metal=.05)
    b = [(64, -27), (83, 2), (78, 20), (91, 38), (82, 56), (88, 78), (40, 78), (46, 56), (37, 38), (50, 20), (45, 2)]; p.put(flat(poly(b), 18, 11), "missions>white:.2", metal=.5, gloss=.7, tone=.10)
    for q in ([(64, 72), (60, 50), (68, 26), (63, -4)], [(61, 50), (75, 38)], [(66, 32), (54, 24)], [(63, 62), (50, 52)], [(66, 18), (75, 8)]): p.over(hexc("#5a0a10"), cover(stroke(q, np.linspace(4.4, 1.5, len(q))))); p.over(hexc("#ff4a38"), cover(stroke(q, np.linspace(2.7, .6, len(q)))))
    p.put(flat(poly([(55.5, 104), (72.5, 104), (71, 125), (57, 125)]), 6, how="round"), "leather", metal=0); p.put(flat(disc(64, 129, 9), 8, how="round"), "gold", metal=.6)
    c = Clay(); c.ball((0, 0, 0), (32, 22, 16)); p.put(c.look((64, 88)), "blood>missions:.35", gloss=.8, metal=.1, ink=1.4); e = both(disc(64, 68, 34), disc(64, 108, 34)); p.over(INK, cover(e - 1.6)); p.over(hexc("#fff6dc"), cover(e)); p.over(ramp("fire", .55 + .3 * ss(12, 2, np.hypot(X - 64, Y - 88))), cover(disc(64, 88, 11.8)) * cover(e)); p.over(INK, cover(np.abs(disc(64, 88, 11.8)) - .6) * cover(e)); p.over(INK, cover(disc(64, 88, 3.2, 10.2)) * cover(e)); p.over((1, 1, 1), cover(disc(59.4, 83, 2.8)) * cover(e))


@icon
def ghost_walk(p):   # a ghost no arrow can find
    c = Clay(); c.ball((0, -30, 0), (18, 20, 16)); c.rod((0, -44, -4), (6, -58, -9), 10, 1.5, k=6); c.rod((-22, -5, 0), (22, -5, 0), 11.5, k=7); c.path([(0, -8, 0), (-3, 24, 0), (-13, 44, 0), (-32, 54, 0), (-50, 44, 0)], [21, 18, 13, 7, .5], k=6)
    for s in (-1, 1):
        c.path([(s * 22, -6, 2), (s * 40, 2, 10), (s * 50, -16, 18)], [10.5, 8, 5], k=5); c.rod((s * 34, 2, 8), (s * 38, 30, 6), 8, .5, k=4); c.rod((s * 45, -6, 14), (s * 53, 16, 12), 5.5, .5, k=3)
        for t in (-1, 0, 1): c.rod((s * 50, -17, 18), (s * (52 + t * 5), -33 + abs(t) * 3, 22), 2.6, .3, k=.8)
    for s in (-1, 1): c.ball((s * 7.8, -31, 14), (5.6, 4.8, 7), k=1.2, m=1, cut=True, R=rot(0, 0, s * 24))
    c.ball((0, -17, 14), (4.6, 7.6, 7), k=1.2, m=1, cut=True); f = c.look((66, 62), 1.04); f.z += 1.6 * np.cos((X - 66) * .5) * ss(56, 90, Y) * f.a; f = Form(f.a, f.z, None, f.m)
    p.put(f, {0: "missions>white:.55", 1: "night"}, metal=0, gloss=.3, tone=.03, rimk=.9, fade=1 - .55 * ss(70, 116, Y))
    a = line((2, 84), (112, 70), 2.8); p.put(flat(a, 2.8, how="round"), "wood", metal=.1, ink=1.3, tone=.1, fade=1 - .75 * f.a)
    p.put(flat(poly([(136, 67), (108, 58), (113, 70), (111, 82)]), 5), "iron", metal=.7, tone=.1, ink=1.3); p.put(flat(poly([(-6, 75), (14, 73), (20, 82), (16, 93), (-4, 95), (4, 85)]), 4), "body", ink=1.3)


@icon
def titans_heart(p):   # a giant's heart: stone without, fire within
    c = Clay(); c.ball((-4, 10, 0), (35, 38, 26), R=rot(0, 0, -24)); c.ball((16, -8, 2), (22, 22, 20), k=6); c.ball((-24, -10, 2), (18, 20, 17), k=6)
    c.path([(-2, -20, 4), (-4, -44, 6), (12, -54, 4), (28, -44, 0), (30, -26, -4)], [11, 11, 10.5, 9.5, 9], k=3); c.rod((-20, -22, 4), (-28, -52, 4), 9, 8, k=3); c.rod((8, -52, 4), (6, -64, 4), 6, 5.4, k=2); c.rod((20, -50, 2), (24, -62, 2), 5.4, 5, k=2); c.rod((30, -4, 0), (48, -10, 0), 7.5, 6.5, k=3)
    for a, b2 in (((-28, -54, 4), 7), ((6, -66, 4), 3.6), ((24.5, -64, 2), 3.2)): c.ball(a, b2 * .9, k=.5, m=1, cut=True)
    p.put(c.look((62, 70)), {0: "stone>missions:.22", 1: "night"}, metal=.1, tex=.32, gloss=.15, tone=-.06)
    q = [[(50, 40), (56, 58), (44, 72), (54, 88), (46, 108)], [(56, 58), (72, 64), (82, 80), (74, 100)], [(72, 64), (88, 56), (100, 62)], [(44, 72), (32, 68), (24, 82)], [(82, 80), (95, 86)]]; crack(p, q, 3.6, "#ffb030", "#ff8a10", 1.4)
    for l in q: d = stroke(l, np.linspace(2.0, .5, len(l)), straight=True); p.over(hexc("#fff8d0"), cover(d) * p.a); p.glow(d, "#ff9a20", 13, .4)


@icon
def wild_card(p):   # a card that plays itself
    def card(a, name, tone=0, at=(64, 118)):
        q = turned([(-25, -98), (25, -98), (29, -94), (29, -22), (25, -18), (-25, -18), (-29, -22), (-29, -94)], a, at); p.put(flat(poly(q), 3, 3, "round"), name, metal=.5, gloss=.5, tone=tone); i = turned([(-23, -92), (23, -92), (23, -24), (-23, -24)], a, at); return poly(i)
    p.put(flat(card(-24, "gold", -.08), 3, -2), "elements>night:.3", metal=.1); p.put(flat(card(22, "gold", -.08), 3, -2), "body>night:.3", metal=.1)
    x, y = turned([(0, -66)], -24, (64, 118))[0]; bolt(p, turned([(8, -20), (-12, 4), (-2, 4), (-8, 22), (13, -5), (3, -5)], -24, (x - 6, y)), w=3, core=.8, glow=False); x, y = turned([(0, -66)], 22, (64, 118))[0]
    flames(p, [([(x + 7, y + 14), (x + 1, y), (x + 9, y - 10), (x + 6, y - 24)], 9), ([(x + 10, y + 12), (x + 17, y), (x + 13, y - 8), (x + 18, y - 16)], 6)])
    i = card(-1, "gold", .06); p.put(flat(i, 3, -2), "speed>night:.55", metal=.1, tone=-.02)
    for k in range(6):
        a = k * 60; q = [(63.5 + r * math.cos(math.radians(a + t)), 60 + r * math.sin(math.radians(a + t))) for r, t in ((4, 0), (13, 26), (22, 62))]; p.put(flat(stroke(q, [3.2, 4.4, .4]), 4, how="round"), ("fists", "elements", "body", "speed", "hunter", "missions")[k], tone=.14, ink=.9)
    p.put(flat(star(63.5, 60, 12, .45, 5), 5), "missions", tone=.25, ink=1.0, gloss=.8)


@icon
def _secret(p):   # nobody knows this one yet
    c = Clay(); c.cyl((0, 0, 0), 50, 7, 4, k=0, R=rot(90)); c.cyl((0, 0, 8), 40, 4, 1.5, k=.6, R=rot(90), cut=True)
    for i in range(8): a = math.radians(i * 45 + 22.5); c.ball((45 * math.cos(a), 45 * math.sin(a), 7), 3.6, k=.4, m=1)
    p.put(c.look(), {0: "iron>speed:.22", 1: "missions"}, metal=.4, tex=.25, gloss=.3, tone=.05)
    d = join(disc(64, 54, 12), poly([(58, 60), (70, 60), (77, 88), (51, 88)])); p.put(flat(d - 5, 4, 4, "round"), "missions>iron:.4", metal=.6, tone=.02); p.over(INK, cover(d - .8)); p.over(hexc("#0a0610"), cover(d)); g = ss(26, 0, np.hypot(X - 64, (Y - 60) * .8)); p.over(hexc("#ffe9a0"), cover(d + 1) * g * .85)


@icon
def _exp(p):   # the purse the powers are paid from
    for x, y, r, a in ((64, 20, 17, 0), (40, 30, 11, 20), (88, 30, 11, -15), (22, 14, 6, 10), (106, 16, 6, 30), (58, 2, 5, 0)): p.put(flat(star(x, y, r, .42, 4, a), r * .4), "missions>white:.35", tone=.22, metal=.1, gloss=.8)
    c = Clay(); c.ball((0, 26, 0), (42, 34, 28)); c.rod((0, 6, 0), (0, -14, 0), 25, 17, k=8); c.path([(-26, -30, 0), (0, -23, 14), (26, -30, 0)], [8, 9, 8], k=5); c.rod((-17, -14, 4), (17, -14, 4), 13, k=5)
    for i in range(9): x = (i - 4) * 6.4; c.rod((x, -12, 17 - abs(x) * .4), (x * 1.6, 14, 22 - abs(x) * .5), 1.8, .4, k=1.5, cut=True)
    c.path([(-24, -11, 6), (0, -8, 20), (24, -11, 6)], [3.4] * 3, k=.4, m=1); c.path([(10, -8, 20), (22, 6, 26), (19, 20, 28)], [2.4, 2.4, 3.4], k=.4, m=1); c.path([(12, -8, 20), (31, 0, 24), (34, 11, 24)], [2.4, 2.4, 3.4], k=.4, m=1)
    p.put(c.look((64, 68)), {0: "leather", 1: "gold"}, metal=.1, tex=.2, gloss=.35); p.put(flat(star(60, 96, 17, .42, 4), 7), "missions", tone=.15, metal=.4, gloss=.8, ink=1.2)


def draw(i):
    """one icon, written as a picture"""
    p = Pic(GROUP.get(i, "missions")); ICONS[i](p); p.done(i).save(os.path.join(OUT, i + ".png"), optimize=True); print("wrote", i, flush=True)


def sheets(ids, where):
    """contact sheets on the menu's dark wood: the page's size, the slots' size, smaller still, and grey (shape alone)"""
    os.makedirs(where, exist_ok=True)
    for name, s, n in (("128", 128, 11), ("44", 44, 15), ("24", 24, 15), ("grey", 64, 15)):
        g = s + s // 5; im = Image.new("RGB", (n * g, -(-len(ids) // n) * g), "#2a1d12")
        for k, i in enumerate(ids): q = Image.open(os.path.join(OUT, i + ".png")).resize((s, s), Image.LANCZOS); im.paste(q, (k % n * g + s // 10, k // n * g + s // 10), q)
        (im.convert("L") if name == "grey" else im).save(os.path.join(where, "powers_%s.png" % name))


def main():
    every = list(GROUP) + ["_secret", "_exp"]; ids = sys.argv[1:] or every
    assert set(ICONS) == set(every), "no icon: %s; no such power: %s" % (set(every) - set(ICONS), set(ICONS) - set(every))
    os.makedirs(OUT, exist_ok=True)
    with multiprocessing.Pool(int(os.environ.get("JOBS", 2)), maxtasksperchild=4) as pool: pool.map(draw, ids, 1)
    if os.environ.get("SHEET"): sheets(every, os.environ["SHEET"])


if __name__ == "__main__":
    main()
