"""The pictures behind the monsters' attacks (owner, 23 Dec 2026: "fix some of the enemy effects when they attack, it is
ugly and doesn't match"): moving smoke and fire worked out as small clouds in three dimensions, lit from above and seen
through, laid out frame by frame on a sheet; liquid splashes, lightning, a wailing face; and the marks attacks leave or
threaten on the ground. All drawn by code, our own.
  python3 tools/art_kit/scripts/attack_fx_art.py [names...]     (numpy, scipy, pillow; about 5 minutes for all)
Written to assets/textures/fx (FX_OUT overrides). PREVIEW=<dir> also writes each sheet as the game colours it.

What the channels mean (scripts/fx/attack_fx.gdshader, ground_mark.gdshader colour them, so one sheet serves every element):
  sheets: R = how much it covers, G = the light on it (already times R), B = its heat, or glow (already times R)
  marks:  R = how much it covers, G = light and dark in it, B = where it glows, A = when it shows (0 first .. 1 last)"""
import os, sys, time
import numpy as np
from scipy import ndimage as ndi
from PIL import Image

REPO = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../.."))
OUT = os.environ.get("FX_OUT", os.path.join(REPO, "assets/textures/fx"))
PRE = os.environ.get("PREVIEW", "")
F = np.float32


def ss(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


# ------------------------------------------------------------------ noise that tiles, in 3 and 2 dimensions

def noise(shape, seed, kmin=2.0, kmax=64.0, slope=1.7):
    """fractal noise, mean 0, spread 1, wrapping at its edges: bigger lumps stronger (slope), none longer than 1/kmin"""
    g = np.random.default_rng(seed)
    ax = [np.fft.fftfreq(n) * n for n in shape[:-1]] + [np.fft.rfftfreq(shape[-1]) * shape[-1]]
    k = np.sqrt(sum(a ** 2 for a in np.meshgrid(*ax, indexing="ij"))) + 1e-6
    amp = k ** (-slope) * np.exp(-(kmin / k) ** 4) * np.exp(-(k / kmax) ** 2)
    f = np.fft.irfftn(np.fft.rfftn(g.standard_normal(shape)) * amp, s=shape, axes=range(len(shape)))
    return ((f - f.mean()) / (f.std() + 1e-9)).astype(F)


_N3 = {}
def n3(seed, **kw):
    key = (seed, tuple(sorted(kw.items())))
    if key not in _N3: _N3[key] = noise((96, 96, 96), seed, **kw)
    return _N3[key]


def at3(f, x, y, z):
    """a 3D noise read at points given in its own tile (1 = once round)"""
    n = f.shape[0]
    return ndi.map_coordinates(f, [np.mod(x, 1.0) * n, np.mod(y, 1.0) * n, np.mod(z, 1.0) * n], order=1, mode="grid-wrap").astype(F)


# ------------------------------------------------------------------ clouds: density and heat in a box, looked at along z

class Box:
    """x across, y up, z toward the eye, each -1..1 (y: y0..y0+2)"""
    def __init__(s, w, d, y0=-1.0):
        s.w, s.d = w, d
        a = (np.arange(w) + 0.5) / w * 2 - 1
        b = (np.arange(d) + 0.5) / d * 2 - 1
        s.y, s.x, s.z = np.meshgrid((a[::-1] + 1.0 + y0).astype(F), a.astype(F), b.astype(F), indexing="ij")   # rows go down


def look(B, dens, heat, sigma, shade=0.9, glow=0.35):
    """how the cloud looks from the front: cover, light on it, heat that shows (the last two already times the cover)"""
    dz = 2.0 / B.d
    # light comes from above and a little from the front: what lies over a point shades it
    over = np.cumsum(dens, axis=0) * (2.0 / B.w)
    front = np.cumsum(dens[:, :, ::-1], axis=2)[:, :, ::-1] * dz
    lit = np.exp(-shade * sigma * 0.16 * (over * 0.75 + front * 0.35))
    # hot gas lights the smoke round it
    warm = ndi.zoom(ndi.gaussian_filter(heat[::2, ::2, ::2] * dens[::2, ::2, ::2], 3.0), 2, order=1)[:B.w, :B.w, :B.d] if heat is not None else 0.0
    a = 1.0 - np.exp(-sigma * dens * dz)
    T = np.cumprod((1.0 - a)[:, :, ::-1], axis=2)[:, :, ::-1]                 # what is left of what lies behind, from the front
    T = np.concatenate([T[:, :, 1:], np.ones_like(T[:, :, :1])], axis=2)
    W = T * a
    cover = W.sum(2)
    light = (W * lit).sum(2)
    hot = (W * (heat + glow * warm)).sum(2) if heat is not None else np.zeros_like(cover)
    return cover, light, hot


def down(img, n):
    """from the working size to the frame's size"""
    k = img.shape[0] // n
    return img if k == 1 else img.reshape(n, k, n, k).mean((1, 3))


def edge_fade(n, w=0.06):
    """nothing touches the frame's edge (a hard edge there would show as a cut square)"""
    a = np.minimum(np.arange(n) + 0.5, n - np.arange(n) - 0.5) / n
    f = ss(0.0, w, a)
    return np.outer(f, f).astype(F)


def sheet(name, frames, cols, n):
    """lay the frames out in rows and save"""
    rows = (len(frames) + cols - 1) // cols
    S = np.zeros((rows * n, cols * n, 3), F)
    E = edge_fade(n)
    for i, (r, g, b) in enumerate(frames):
        y, x = divmod(i, cols)
        S[y * n:(y + 1) * n, x * n:(x + 1) * n] = np.stack([r * E, g * E, b * E], 2)
    save(name, S)
    return S


def save(name, S):
    os.makedirs(OUT, exist_ok=True)
    Image.fromarray((np.clip(S, 0, 1) * 255 + 0.5).astype(np.uint8)).save(os.path.join(OUT, name + ".png"), optimize=True)
    print("wrote", name, S.shape, flush=True)


def ramp(h, c0, c1, c2):
    """what the shader does with the heat: dark, mid and hot colours"""
    h = np.clip(h, 0, 1)[..., None]
    a = np.asarray(c0, F) * ss(0.0, 0.35, h)
    b = np.asarray(c1, F); c = np.asarray(c2, F)
    return a + (b - a) * ss(0.15, 0.6, h) + (c - b) * ss(0.55, 1.0, h)


FIRE = ((0.32, 0.03, 0.0), (1.5, 0.42, 0.05), (2.6, 1.9, 0.9))
FROST = ((0.02, 0.07, 0.16), (0.25, 0.62, 0.95), (1.7, 2.0, 2.2))
VOID = ((0.07, 0.01, 0.13), (0.42, 0.1, 0.8), (1.5, 0.9, 2.2))
VENOM = ((0.05, 0.1, 0.01), (0.42, 0.75, 0.08), (1.6, 1.9, 0.6))


def preview(name, S, tint=(0.34, 0.31, 0.28), fire=FIRE, bg=(0.045, 0.04, 0.036), tag=""):
    if not PRE: return
    os.makedirs(PRE, exist_ok=True)
    r, g, b = S[..., 0:1], S[..., 1:2], S[..., 2]
    col = np.asarray(tint, F) * g + ramp(b, *fire)
    img = np.asarray(bg, F) * (1 - r) + col
    img = img / (1 + img * 0.25)
    Image.fromarray((np.clip(img, 0, 1) ** (1 / 2.2) * 255).astype(np.uint8)).save(os.path.join(PRE, name + tag + ".jpg"), quality=90)


# ------------------------------------------------------------------ the sheets

def puffs(B, P, R, k):
    """one smooth body out of many balls (its signed distance), worked out at half size: it has no fine detail yet"""
    x, y, z = B.x[::2, ::2, ::2], B.y[::2, ::2, ::2], B.z[::2, ::2, ::2]
    S = np.zeros(x.shape, F)
    for p, r in zip(P, R):
        S += np.exp(np.clip(-k * (np.sqrt((x - p[0]) ** 2 + (y - p[1]) ** 2 + (z - p[2]) ** 2) - r), -30, 14)).astype(F)
    return ndi.zoom(-np.log(S + 1e-9) / k, 2, order=1)[:B.w, :B.w, :B.d]


def blast(name="blast", frames=36, cols=6, n=256, seed=11):
    """a burst of burning gas that rolls up into smoke: bombs, meteors, fireballs; recoloured for the other elements"""
    B = Box(128, 80, -0.8)
    g = np.random.default_rng(seed)
    M = 26
    d = g.standard_normal((M, 3)); d /= np.linalg.norm(d, axis=1)[:, None]
    d[:, 1] = np.abs(d[:, 1]) * 1.05 - 0.18
    d /= np.linalg.norm(d, axis=1)[:, None]
    jet = np.arange(M) >= 17                                          # a few thin fingers thrown further out
    far = np.where(jet, g.uniform(0.5, 0.74, M), g.uniform(0.08, 0.4, M)); size = np.where(jet, g.uniform(0.05, 0.1, M), g.uniform(0.13, 0.27, M))
    late = g.uniform(0.0, 0.08, M); up = g.uniform(0.5, 1.5, M)
    A, C = n3(1, kmin=2, slope=1.9), n3(2, kmin=3, slope=1.5)
    out = []
    for i in range(frames):
        t = (i + 0.35) / frames
        grow = 1 - np.exp(-9.0 * np.maximum(t - late, 0.0))
        P = d * (far * grow)[:, None]; P[:, 1] += -0.38 + 0.42 * t ** 1.3 * up
        R = size * (0.25 + 0.9 * grow) * (1 + np.where(jet, 0.9, 0.42) * t)
        P2 = P[jet] * np.array([0.55, 0.55, 0.55]) + np.array([0, -0.38 * 0.45, 0])        # the fingers stay joined to the body
        sd = puffs(B, np.concatenate([P, P2]), np.concatenate([R, R[jet] * 0.8]), 15.0)
        q = 0.36 / (0.4 + 0.6 * (1 - np.exp(-7 * t)))                # the lumps ride outward with the gas
        yy = B.y - 0.34 * t
        a = at3(A, B.x * q + 0.3, yy * q + 0.1 - t * 0.05, B.z * q)
        c = at3(C, B.x * q * 2.0, yy * q * 2.0 - t * 0.12, B.z * q * 2.0 + 0.4)
        crease = np.exp(-(a / 0.22) ** 2)                             # |noise|: rounded billows with sharp creases between
        sd = sd + 0.085 - (0.1 * np.abs(a) + 0.032 * c) * (0.6 + 0.8 * t)
        deep = np.clip(-sd / 0.16, 0, 1)
        dens = np.clip(-sd / 0.045, 0, 1) * (1 - ss(0.38, 1.0, t)) ** 1.5
        dens *= 1 - ss(-0.7, 1.1, c + a * 0.7) * ss(0.3, 0.9, t)     # it tears into rags as it thins
        thr = -0.55 + 2.05 * t ** 0.66                                 # hot at first, then only deep down and in the creases
        heat = ss(thr, thr + 0.75, 0.62 * deep + 0.55 * crease - 0.28 * (B.y - 0.3 * t) + 0.1 * c)
        heat = heat * (1.15 - 0.45 * t) * ss(0.9, 0.55, t)
        cover, light, hot = look(B, dens, heat, 36.0)
        out.append([ndi.zoom(v, n / v.shape[0], order=1) for v in (cover, light, hot)])
    S = sheet(name, out, cols, n)
    preview(name, S, (0.15, 0.135, 0.12)); preview(name, S, (0.42, 0.5, 0.56), FROST, tag="_frost")
    preview(name, S, (0.035, 0.02, 0.05), VOID, tag="_void"); preview(name, S, (0.12, 0.17, 0.05), VENOM, tag="_venom")


def smoke(name="smoke", frames=16, cols=4, n=256, seed=5):
    """one puff: it swells, rolls and tears to nothing. Dust, spores, frost breath, soot, darkness"""
    B = Box(112, 64)
    g = np.random.default_rng(seed)
    M = 9
    d = g.standard_normal((M, 3)); d /= np.linalg.norm(d, axis=1)[:, None]
    far = g.uniform(0.1, 0.34, M); size = g.uniform(0.16, 0.3, M)
    A, C = n3(7, kmin=2, slope=1.8), n3(8, kmin=3, slope=1.45)
    out = []
    for i in range(frames):
        t = (i + 0.5) / frames
        e = 0.5 + 0.5 * (1 - np.exp(-3.2 * t))
        sd = puffs(B, d * (far * e * 1.25)[:, None], size * e * 1.35, 11.0)
        q = 0.4 / e
        a = at3(A, B.x * q, B.y * q - t * 0.1, B.z * q + 0.2); c = at3(C, B.x * q * 2.1 + 0.5, B.y * q * 2.1 - t * 0.2, B.z * q * 2.1)
        sd = sd + 0.06 - (0.12 * np.abs(a) + 0.028 * c) * (0.8 + 0.5 * t)
        dens = np.clip(-sd / 0.3, 0, 1) ** 1.3 * (1 - ss(0.25, 1.0, t)) ** 1.2 * ss(0.0, 0.06, t + 0.03)
        dens *= 1 - 0.95 * ss(-0.5, 1.2, c + a * 0.6) * ss(0.1, 0.85, t)
        cover, light, _ = look(B, dens, None, 13.0, shade=1.5)
        out.append([ndi.zoom(v, n / v.shape[0], order=1) for v in (cover, light, cover * 0)])
    S = sheet(name, out, cols, n)
    preview(name, S, (0.42, 0.38, 0.33))


def flame(name="flame", frames=16, cols=4, n=256, seed=21):
    """a tongue of fire: it leaps, stretches and breaks up into licks. Fire breath, burning ground, burning things"""
    B = Box(128, 64)
    A, C = n3(12, kmin=2, slope=1.8), n3(13, kmin=3, slope=1.5)
    out = []
    for i in range(frames):
        t = (i + 0.5) / frames
        up = (B.y + 0.82) / 1.7                                        # 0 at its foot, 1 at its tip
        flow = t * 0.62
        w1 = at3(A, B.x * 0.3 + 0.2, B.y * 0.22 - flow, B.z * 0.3); w2 = at3(A, B.x * 0.3 + 0.7, B.y * 0.22 - flow, B.z * 0.3 + 0.5)
        c = at3(C, B.x * 0.7, B.y * 0.4 - flow * 1.9, B.z * 0.7)
        amp = 0.05 + 0.2 * np.clip(up, 0, 1)
        x = B.x + w1 * amp; z = B.z + w2 * amp
        tall = 0.5 + 0.62 * ss(0.0, 0.4, t)
        u = np.clip(up / tall, -0.2, 1.6)
        r = 0.36 * (0.55 + 0.45 * ss(0, 0.35, t)) * np.sqrt(np.clip(u + 0.12, 0, 1)) * np.clip(1.08 - u, 0, 1) ** 0.75 * 1.5
        sd = np.sqrt(x * x + z * z) - r
        sd += 0.05 * c * (0.5 + u) + 0.3 * ss(0.45, 1.15, t) * (0.62 + 0.55 * w1 + 0.25 * c - 0.35 * (u - 0.4))
        sd += 0.5 * ss(0.05, -0.14, up)
        dens = np.clip(-sd / 0.09, 0, 1) * (1 - ss(0.7, 1.0, t))
        heat = np.clip(-sd / 0.2, 0, 1) * (1.15 - 0.5 * np.clip(u, 0, 1)) * (1 - 0.35 * t) + 0.16
        cover, light, hot = look(B, dens, heat, 9.0, glow=0.2)
        out.append([ndi.zoom(v, n / v.shape[0], order=1) for v in (cover * 0.55, light * 0.0, hot)])
    S = sheet(name, out, cols, n)
    preview(name, S, (0.05, 0.05, 0.05)); preview(name, S, (0, 0, 0), VOID, tag="_void")


def wail(name="wail", frames=16, cols=4, n=256):
    """a drawn, hollow face in the mist, its mouth opening as it screams, shredding away behind it"""
    x0, y0, r, a = polar(n); y0 = -y0
    A, C, D = noise((n, n), 31, kmin=2, slope=1.7), noise((n, n), 32, kmin=5, slope=1.35), noise((n, n), 33, kmin=2, slope=1.7)
    def read(f, u, v): return ndi.map_coordinates(f, [np.mod(v, 1) * n, np.mod(u, 1) * n], order=1, mode="grid-wrap")
    def egg(x, y, cx, cy, rx, ry): return np.sqrt(((x - cx) / rx) ** 2 + ((y - cy) / ry) ** 2)
    out = []
    for i in range(frames):
        t = (i + 0.5) / frames; gape = ss(0.0, 0.5, t); gone = ss(0.55, 1.0, t)
        far = ss(0.25, 0.95, np.hypot(x0, y0 * 0.8 - 0.05))                 # the further from the face, the more the mist pulls it about
        u, v = x0 * 0.35, y0 * 0.35
        w1, w2 = read(A, u + 0.3, v - t * 0.22), read(D, u + 0.6, v - t * 0.22); c = read(C, x0 * 0.55, y0 * 0.28 - t * 0.6)
        x = x0 + w1 * (0.014 + 0.2 * far + 0.05 * gone); y = y0 + w2 * (0.014 + 0.14 * far + 0.05 * gone) - 0.1
        jaw = 0.13 * gape
        wide = 0.33 - 0.12 * ss(0.05, -0.55, y) + 0.03 * ss(0.1, 0.35, y)
        d = np.sqrt((x / wide) ** 2 + (np.where(y > 0, y / 0.46, y / (0.5 + jaw))) ** 2)     # the head
        h = np.sqrt(np.clip(1 - np.clip(d, 0, 1) ** 2, 0, 1)) * 0.3
        s = np.abs(x)
        tilt = (s - 0.13) * 0.45                                            # eyes that slope down outward
        eye = egg(s, y + tilt, 0.135, 0.075, 0.088, 0.066 + 0.02 * gape)
        mouth = egg(x, y, 0, -0.235 - jaw * 0.75, 0.066 + 0.03 * gape, 0.04 + 0.155 * gape)
        nose = egg(s, y, 0.02, -0.05, 0.022, 0.05)
        hole = np.maximum(np.maximum(ss(1.25, 0.72, eye), ss(1.2, 0.75, mouth)), ss(1.3, 0.6, nose) * 0.8)
        h = h + 0.05 * np.exp(-((y - 0.17 + s * 0.35) / 0.045) ** 2) * ss(0.3, 0.1, s) + 0.035 * np.exp(-(egg(s, y, 0.19, -0.06, 0.07, 0.05)) ** 2) - 0.05 * np.exp(-(egg(s, y, 0.16, -0.22, 0.06, 0.13)) ** 2) - 0.11 * hole
        lit = relief(ndi.gaussian_filter(h, 2.0), 0.0)
        gy, gx = np.gradient(ndi.gaussian_filter(h, 2.0)); lit = np.clip(0.56 - (gx * 0.5 + gy * 1.0) * n / 256 * 24, 0.03, 1)
        head = ss(1.06, 0.8, d + 0.05 * c)
        mist = ss(1.0, 0.1, np.hypot(x * 0.95, np.where(y > 0.1, (y - 0.1) * 0.95, (y - 0.1) * 0.72))) * ss(-0.9, 1.3, c + 0.6 * w1) * 0.75     # it streams off all round, longest below
        body = np.maximum(head * np.clip(0.92 + 0.12 * c, 0, 1), mist)
        k = ss(0.0, 0.12, t) * (1 - gone) ** 1.1
        body = body * (1 - 0.9 * ss(-0.6, 1.0, c) * ss(0.35, 1.0, t)) * k
        cover = np.clip(body, 0, 1) * (1 - 0.15 * hole * head)
        light = np.where(head > 0.3, lit, 0.5 + 0.1 * c) * (1 - 0.97 * hole)
        out.append((cover * 0.92, cover * np.clip(light, 0, 1), cover * (0.1 * (1 - hole) + 0.5 * np.exp(-((eye - 0.25) / 0.22) ** 2) * head)))
    S = sheet(name, out, cols, n)
    preview(name, S, (0.5, 0.56, 0.6), FROST); preview(name, S, (0.12, 0.08, 0.17), VOID, tag="_void")


def splash(name="splash", frames=16, cols=4, n=256, seed=3):
    """something wet bursting: a crown thrown up from where it struck, drops flying, all falling back. Venom, acid, blood, water"""
    g = np.random.default_rng(seed)
    N = 170
    ang = g.uniform(0.1, np.pi - 0.1, N); v = g.uniform(0.45, 1.25, N) * (0.7 + 0.5 * np.sin(ang))
    vx = np.cos(ang) * v * 1.7; vy = np.sin(ang) * v * 1.95; r0 = g.uniform(0.006, 0.03, N) ** 1.0 * (1.3 - 0.6 * np.clip(v, 0, 1.2)); lag = g.uniform(0, 0.06, N)
    yy, xx = np.mgrid[0:n, 0:n].astype(F); X = (xx + 0.5) / n * 2 - 1; Y = 1 - (yy + 0.5) / n * 2
    A = noise((n, n), seed + 9, kmin=3, slope=1.4)
    out = []
    for i in range(frames):
        t = (i + 0.6) / frames; f = np.zeros((n, n), F)
        for j in range(N):
            a = max(0.0, t - lag[j]) * 1.12
            px = vx[j] * a * 0.66 + 0.06 * np.cos(ang[j]); py = -0.68 + vy[j] * a - 2.2 * a * a
            ux, uy = vx[j] * 0.66, vy[j] - 4.4 * a
            sp = np.hypot(ux, uy) + 1e-6; st = 1 + min(2.4, sp * 1.5) * (1 - t * 0.5)
            r = r0[j] * (1.25 - 0.55 * t) * (0 if py < -0.74 else 1)
            if r <= 0: continue
            x0 = int(max(0, (px - 4 * r * st + 1) / 2 * n)); x1 = int(min(n, (px + 4 * r * st + 1) / 2 * n + 1))
            y0 = int(max(0, (1 - py - 4 * r * st) / 2 * n)); y1 = int(min(n, (1 - py + 4 * r * st) / 2 * n + 1))
            if x1 <= x0 or y1 <= y0: continue
            dx, dy = X[y0:y1, x0:x1] - px, Y[y0:y1, x0:x1] - py
            al = (dx * ux + dy * uy) / sp; ac = (dx * uy - dy * ux) / sp
            f[y0:y1, x0:x1] += np.exp(-((al / st) ** 2 + ac ** 2) / (2 * r * r))
        rim = ss(0.0, 0.1, t) * (1 - ss(0.3, 0.55, t))                    # the crown: a thin sheet standing round the spot
        w = 0.13 + 0.62 * t; h = 0.5 * np.sin(np.pi * np.clip(t * 1.7, 0, 1)) + 0.02
        fing = 0.5 + 0.5 * np.sin(X / w * 11 + A[n // 2] * 1.5)
        top = -0.72 + h * (0.35 + 0.65 * fing) * (0.55 + 0.6 * np.abs(X / w))
        wall = ss(0.03, -0.01, Y - top) * ss(-0.77, -0.73, Y) * (np.abs(X) < w * 1.12) * ss(-0.72 + 1.6 * h, -0.72, Y)
        f += rim * wall * (0.28 + 0.5 * ss(-0.3, 1.0, A) + 0.6 * ss(0.045, 0.0, np.abs(Y - top)) + 0.7 * ss(0.8, 1.05, np.abs(X / w)))
        cover = ss(0.42, 0.62, f)
        gy, gx = np.gradient(ndi.gaussian_filter(np.clip(f, 0, 1.6), 1.6)); s = 26.0 * n / 256
        nz = 1 / np.sqrt(1 + (gx * s) ** 2 + (gy * s) ** 2); nx, ny = -gx * s * nz, gy * s * nz
        lit = np.clip(0.3 + 0.55 * (nx * -0.35 + ny * 0.75 + nz * 0.55), 0.05, 1)
        spec = np.clip(nx * -0.3 + ny * 0.62 + nz * 0.72, 0, 1) ** 24
        fade = 1 - ss(0.8, 1.0, t)
        out.append((cover * fade, cover * lit * fade, cover * fade * np.clip(0.22 + 0.9 * spec, 0, 1)))
    S = sheet(name, out, cols, n)
    preview(name, S, (0.2, 0.3, 0.05), VENOM); preview(name, S, (0.3, 0.02, 0.015), ((0, 0, 0), (0.1, 0.03, 0.03), (0.9, 0.7, 0.7)), tag="_blood")


# ------------------------------------------------------------------ drawn things: lightning and marks on the ground

def strokes(size, L, blur=0.6):
    """lines [(x0, y0, x1, y1, width, value)] in 0..1 drawn at twice the size: how much ink, and each spot's value
    (the nearest stroke's, the lowest on top)"""
    k = 2 * size
    ink = Image.new("L", (k, k), 0); val = Image.new("F", (k, k), -1.0)
    from PIL import ImageDraw
    di, dv = ImageDraw.Draw(ink), ImageDraw.Draw(val)
    for x0, y0, x1, y1, w, v in sorted(L, key=lambda q: -q[5]):
        c = [(x0 * k, y0 * k), (x1 * k, y1 * k)]; ww = max(1, int(round(w * k)))
        di.line(c, fill=255, width=ww); dv.line(c, fill=float(v), width=ww + 2)
        if ww > 3:
            r = ww / 2
            di.ellipse([x1 * k - r, y1 * k - r, x1 * k + r, y1 * k + r], fill=255); dv.ellipse([x1 * k - r, y1 * k - r, x1 * k + r, y1 * k + r], fill=float(v))
    a = np.asarray(ink, F) / 255.0; v = np.asarray(val, F)
    near = ndi.distance_transform_edt(v < 0, return_distances=False, return_indices=True)
    v = v[tuple(near)]
    return down(ndi.gaussian_filter(a, blur * 2), size), down(ndi.gaussian_filter(v, 2.0), size)


def grow(g, x, y, a, w, reach, L, order=0.0, wander=0.32, fork=0.16, step=0.02, turn=0.7, thin=0.97, wmin=0.0012):
    """a line that wanders outward and forks, as a crack or an ice fern does"""
    d0 = np.hypot(x - 0.5, y - 0.5)
    while w > wmin:
        s = step * g.uniform(0.6, 1.4); a += g.normal(0, wander)
        X, Y = x + np.cos(a) * s, y + np.sin(a) * s
        r = np.hypot(X - 0.5, Y - 0.5)
        if r > reach: break
        L.append((x, y, X, Y, w, min(1.0, order + r / reach * 0.9)))
        x, y = X, Y; w *= thin
        if g.random() < fork:
            grow(g, x, y, a + g.choice([-1, 1]) * g.uniform(turn * 0.7, turn * 1.4), w * g.uniform(0.45, 0.75), reach * g.uniform(0.75, 1.0), L, order, wander, fork * 0.8, step, turn, thin * 0.985, wmin)
    return L


def polar(n):
    y, x = (np.mgrid[0:n, 0:n] + 0.5) / n * 2 - 1
    return x.astype(F), y.astype(F), np.hypot(x, y).astype(F), np.arctan2(y, x).astype(F)


def relief(h, k):
    """light from the upper left over a height"""
    gy, gx = np.gradient(h); return np.clip(0.5 - (gx + gy) * k, 0, 1)


def m_crack(n):
    """a floor broken by a blow: plates that shrink toward the middle, the cracks between them widest there"""
    g = np.random.default_rng(43); x, y, r, a = polar(n)
    N = noise((n, n), 4, kmin=5, slope=1.2); wx, wy = x + 0.012 * N, y + 0.012 * noise((n, n), 6, kmin=5, slope=1.2)
    P = [(0.0, 0.0)]
    for ring, m in ((0.09, 5), (0.2, 8), (0.36, 10), (0.56, 12), (0.8, 13), (1.08, 14)):
        a0 = g.uniform(0, 6.28)
        for i in range(m):
            b, q = a0 + (i + g.uniform(-0.36, 0.36)) / m * 2 * np.pi, ring * g.uniform(0.8, 1.2); P.append((np.cos(b) * q, np.sin(b) * q))
    f1 = np.full((n, n), 9.0, F); f2 = np.full((n, n), 9.0, F); who = np.zeros((n, n), int)
    for i, (px, py) in enumerate(P):
        d = np.hypot(wx - px, wy - py); c = d < f1
        f2 = np.where(c, f1, np.minimum(f2, d)); who = np.where(c, i, who); f1 = np.where(c, d, f1)
    gap = f2 - f1
    reach = 0.78 + 0.2 * g.random(len(P))[who]                          # some plates' cracks run further than others
    w = 0.05 * ss(1.0, 0.0, r / reach) ** 1.2 + 0.004
    ink = ss(w, w * 0.45, gap) * ss(reach + 0.02, reach - 0.12, r)
    hair = ss(0.05, 0.0, np.abs(noise((n, n), 8, kmin=6, slope=1.25))) * ss(0.85, 0.2, r) * 0.45   # hairlines over the plates
    ink = np.maximum(ink, hair)
    tilt = g.uniform(-1, 1, (len(P), 2))[who]; lit = (tilt[..., 0] * x + tilt[..., 1] * y) * 0.9 * ss(1.0, 0.25, r)   # each plate leans its own way
    plate = ss(0.96, 0.5, r + 0.05 * N) * 0.5
    soft = ndi.gaussian_filter(ink, 4)
    cover = np.clip(ink * 1.05 + soft * 0.35 + plate, 0, 1)
    edge = relief(ndi.gaussian_filter(np.minimum(gap / (w * 1.6), 1), 1.0), 1.5) - 0.5
    light = np.clip((0.5 + lit * 0.6 + edge * 0.8 + 0.06 * N) * (1 - ink * 0.96), 0, 1)
    return cover, light, np.clip(ink * 1.1 * ss(0.95, 0.25, r) + soft * 0.3 * ss(0.7, 0.0, r), 0, 1), np.clip(r, 0, 1)


def m_scorch(n):
    x, y, r, a = polar(n); N, M = noise((n, n), 51, kmin=3, slope=1.5), noise((n, n), 52, kmin=14, slope=0.9)
    ray = ndi.map_coordinates(noise((512,), 53, kmin=5, slope=0.9), [np.mod(a / (2 * np.pi), 1) * 512], order=1, mode="grid-wrap")
    d = r + 0.09 * N - 0.11 * ray * ss(0.15, 0.8, r)
    cover = ss(0.96, 0.42, d) * np.clip(0.95 + 0.08 * N, 0, 1)
    light = np.clip(0.18 + 0.1 * M + 0.35 * ss(0.4, 0.85, d), 0, 1)
    vein = np.exp(-(noise((n, n), 54, kmin=5, slope=1.25) / 0.075) ** 2)    # what still burns: thin lines along its lumps
    glow = vein * ss(-0.1, 1.3, M + N) * ss(0.8, 0.25, r) * 0.9 + 0.1 * ss(0.35, 0.0, d)
    return np.clip(cover, 0, 1), light, glow, np.clip(r, 0, 1)


def m_rune(n):
    g = np.random.default_rng(66); L = []
    P = lambda a, r: (0.5 + np.cos(a) * r, 0.5 + np.sin(a) * r)
    def ring(r, w, v0, v1, m=160, a0=-np.pi / 2):
        for i in range(m):
            p, q = P(a0 + i / m * 2 * np.pi, r), P(a0 + (i + 1) / m * 2 * np.pi, r); L.append((*p, *q, w, v0 + (v1 - v0) * i / m))
    ring(0.462, 0.0075, 0.0, 0.45); ring(0.445, 0.003, 0.05, 0.5); ring(0.352, 0.005, 0.15, 0.6); ring(0.12, 0.0045, 0.6, 0.85)
    def glyph(cx, cy, turn, s, v):
        """a sign of a stave and a few strokes: our own"""
        c, d = np.cos(turn), np.sin(turn)
        def at(u, w): return (cx + (u * c - w * d) * s, cy + (u * d + w * c) * s)
        for u0, w0, u1, w1 in [(0, -1, 0, 1)] * (g.random() < 0.85) + [(g.choice([-.6, 0, .6]), g.uniform(-1, 1), g.choice([-.6, 0, .6]), g.uniform(-1, 1)) for _ in range(g.integers(2, 4))]:
            L.append((*at(u0, w0), *at(u1, w1), 0.0045, v))
    m = 22
    for i in range(m):
        a = -np.pi / 2 + (i + 0.5) / m * 2 * np.pi; glyph(*P(a, 0.398), a + np.pi / 2, 0.028, 0.2 + 0.55 * i / m)
    k = 7
    for i in range(k):                                                   # a seven-pointed star, drawn in one line
        a, b = -np.pi / 2 + i * 3 / k * 2 * np.pi, -np.pi / 2 + (i + 1) * 3 / k * 2 * np.pi
        p, q = np.array(P(a, 0.35)), np.array(P(b, 0.35))
        for j in range(12): L.append((*(p + (q - p) * j / 12), *(p + (q - p) * (j + 1) / 12), 0.0042, 0.35 + 0.5 * (i + j / 12) / k))
    for i in range(k):
        a = -np.pi / 2 + i / k * 2 * np.pi; c = P(a, 0.215); glyph(*c, a, 0.03, 0.7 + 0.2 * i / k)
    glyph(0.5, 0.5, 0.3, 0.075, 0.92)
    ink, v = strokes(n, L, 0.45)
    N = noise((n, n), 67, kmin=8, slope=1.1)
    ink = ink * ss(-2.4, -0.6, N)                                          # worn away here and there
    soft = ndi.gaussian_filter(ink, 4)
    return np.clip(ink * 0.95 + soft * 0.35, 0, 1), np.clip(relief(ndi.gaussian_filter(ink, 1.1), -2.6) * (1 - 0.8 * ink), 0, 1), np.clip(ink * 1.15 + soft * 0.4, 0, 1), v


def m_frost(n):
    g = np.random.default_rng(71); L = []
    def fern(x, y, a, w, l, depth):
        m = max(3, int(l / 0.012))
        for i in range(m):
            a += g.normal(0, 0.035); X, Y = x + np.cos(a) * l / m, y + np.sin(a) * l / m
            if np.hypot(X - 0.5, Y - 0.5) > 0.485: return
            L.append((x, y, X, Y, w * (1 - 0.75 * i / m), min(1.0, np.hypot(X - 0.5, Y - 0.5) / 0.485 * 0.95))); x, y = X, Y
            if depth > 0 and i % 2 == 1:
                for s in (-1, 1): fern(x, y, a + s * np.pi / 3 + g.normal(0, 0.05), w * 0.55, l * 0.4 * (1 - i / m) * g.uniform(0.6, 1.1) + 0.012, depth - 1)
    for i in range(11): fern(0.5, 0.5, i / 11 * 2 * np.pi + g.normal(0, 0.13), 0.006, g.uniform(0.34, 0.5), 2)
    ink, v = strokes(n, L, 0.4)
    x, y, r, a = polar(n); N, M = noise((n, n), 72, kmin=4, slope=1.4), noise((n, n), 73, kmin=20, slope=0.8)
    film = ss(0.98, 0.35, r + 0.12 * N) * (0.42 + 0.12 * M)
    cover = np.clip(film + ink * 0.75, 0, 1)
    return cover, np.clip(0.62 + 0.1 * M + 0.4 * ink, 0, 1), np.clip(ink * 0.8 + ss(1.6, 2.4, M) * film, 0, 1), np.clip(np.where(ink > 0.05, v, r * 0.95), 0, 1)


def m_pool(n):
    x, y, r, a = polar(n); g = np.random.default_rng(81); N = noise((n, n), 82, kmin=3, slope=1.7)
    f = 0.86 - r + 0.075 * N
    for i in range(9):                                                   # runs and spots round the edge
        b = g.uniform(0, 6.28); q = g.uniform(0.76, 0.92); f = np.maximum(f, g.uniform(0.03, 0.09) - np.hypot(x - np.cos(b) * q, y - np.sin(b) * q))
    cover = ss(0.0, 0.03, f)
    h = np.clip(f / 0.09, 0, 1) ** 0.5 * 5
    rim = np.zeros((n, n), F)
    for i in range(46):                                                  # bubbles
        b, q, s = g.uniform(0, 6.28), 0.74 * np.sqrt(g.random()), g.uniform(0.012, 0.055)
        d = np.hypot(x - np.cos(b) * q, y - np.sin(b) * q) / s
        h = np.where(d < 1, h + np.sqrt(np.clip(1 - d * d, 0, 1)) * s * 60, h); rim = np.maximum(rim, np.exp(-((d - 1) / 0.13) ** 2))
    li = relief(ndi.gaussian_filter(h, 0.9), 0.55)
    deep = ss(0.0, 0.6, f + 0.12 * noise((n, n), 83, kmin=4, slope=1.5))
    light = np.clip(0.12 + li * 0.7 - 0.2 * deep + 0.06 * N, 0, 1)
    glow = np.clip(rim * 0.3 * cover * (0.4 + li) + ss(0.05, 0.0, f) * cover * 0.45 + np.clip(li - 0.7, 0, 1) * 2.6 * cover, 0, 1)
    return cover * 0.92, light, glow, np.clip(r, 0, 1)


def m_void(n):
    x, y, r, a = polar(n); f1, f2 = noise((512, 512), 91, kmin=2, slope=1.6), noise((512, 512), 92, kmin=4, slope=1.3)
    tw = a / (2 * np.pi) + 0.55 * np.log(r + 0.16)                         # it winds inward
    u = np.mod(tw, 1) * 512; w = np.mod(r * 0.55, 1) * 512
    A = ndi.map_coordinates(f1, [w, np.mod(u * 2, 512)], order=1, mode="grid-wrap"); C = ndi.map_coordinates(f2, [w * 1.7, np.mod(u * 3, 512)], order=1, mode="grid-wrap")
    d = r + 0.05 * A
    cover = ss(0.98, 0.62, d) * np.clip(0.9 + 0.1 * C, 0, 1)
    thread = np.exp(-(A / 0.16) ** 2) * ss(-1.0, 1.2, C)
    glow = thread * ss(0.98, 0.72, d) * ss(0.05, 0.4, r) + 0.75 * np.exp(-((d - 0.88) / 0.035) ** 2)
    return cover, np.clip(0.1 + 0.1 * A, 0, 1), np.clip(glow, 0, 1), np.clip(1 - r * 0.9, 0, 1)


def m_web(n):
    g = np.random.default_rng(101); L = []; K = 15
    A = np.sort(np.arange(K) / K * 2 * np.pi + g.normal(0, 0.09, K)); R = g.uniform(0.4, 0.49, K)
    P = lambda a, r: np.array([0.5 + np.cos(a) * r, 0.5 + np.sin(a) * r])
    for a, r in zip(A, R):
        for j in range(20): L.append((*P(a, r * j / 20), *P(a, r * (j + 1) / 20), 0.0036, (j + 1) / 20 * r / 0.49))
    for s in range(1, 13):
        r = 0.028 + 0.034 * s
        for i in range(K):
            if g.random() < 0.05 + 0.018 * s: continue                   # torn
            a, b = A[i], A[(i + 1) % K] + (2 * np.pi if i == K - 1 else 0)
            ra, rb = r + g.normal(0, 0.004), r + 0.034 / K + g.normal(0, 0.004)
            if ra > R[i] or rb > R[(i + 1) % K]: continue
            pts = [P(a + (b - a) * q, (ra + (rb - ra) * q) * (1 - 0.13 * np.sin(np.pi * q))) for q in np.linspace(0, 1, 7)]
            for p, q in zip(pts, pts[1:]): L.append((*p, *q, 0.0026, min(1.0, r / 0.49)))
    ink, v = strokes(n, L, 0.45)
    soft = ndi.gaussian_filter(ink, 3)
    return np.clip(ink * 0.95 + soft * 0.3, 0, 1), np.clip(0.55 + 0.45 * ink, 0, 1), ink * 0.3, v


def m_splat(n):
    x, y, r, a = polar(n); g = np.random.default_rng(111); N = noise((n, n), 112, kmin=3, slope=1.6)
    f = 0.36 - r + 0.05 * N
    for i in range(26):                                                  # runs thrown outward, each ending in a drop
        b = g.uniform(0, 6.28); l = g.uniform(0.35, 0.93); w = g.uniform(0.012, 0.04)
        al = x * np.cos(b) + y * np.sin(b); ac = np.abs(-x * np.sin(b) + y * np.cos(b))
        f = np.maximum(f, np.where((al > 0) & (al < l), w * (1 - 0.75 * al / l) - ac, -1)); f = np.maximum(f, w * g.uniform(0.7, 1.3) - np.hypot(al - l, ac))
    for i in range(60):
        b, q = g.uniform(0, 6.28), g.uniform(0.35, 0.95); f = np.maximum(f, g.uniform(0.004, 0.02) - np.hypot(x - np.cos(b) * q, y - np.sin(b) * q))
    cover = ss(0.0, 0.014, f); h = np.clip(f / 0.05, 0, 1) ** 0.5
    li = relief(ndi.gaussian_filter(h, 1.2), 2.6)
    return cover * 0.94, np.clip(0.16 + li * 0.62, 0, 1), np.clip(li - 0.72, 0, 1) * 2.6 * cover, np.clip(r, 0, 1)


MARKS = [m_crack, m_scorch, m_rune, m_frost, m_pool, m_void, m_web, m_splat]     # 4 to a row; attack_fx.gd MARK has the same order


def marks(name="marks", n=512, cols=4):
    E = edge_fade(n, 0.012)
    S = np.zeros((len(MARKS) // cols * n, cols * n, 4), F)
    for i, m in enumerate(MARKS):
        y, x = divmod(i, cols); r, l, gl, v = m(n)
        S[y * n:(y + 1) * n, x * n:(x + 1) * n] = np.stack([r * E, l, gl * E, v], 2)
    save(name, S)
    if PRE:
        ground = 0.085 * (1 + 0.12 * noise(S.shape[:2], 5, kmin=20, slope=0.9))[..., None] * np.array([1.0, 0.93, 0.84])
        cols_ = [((0.05, 0.045, 0.04), FIRE), ((0.02, 0.018, 0.016), FIRE), ((0.04, 0.03, 0.05), VOID), ((0.5, 0.6, 0.68), FROST), ((0.2, 0.3, 0.05), VENOM), ((0.02, 0.01, 0.03), VOID),
                 ((0.5, 0.48, 0.44), FROST), ((0.2, 0.012, 0.01), ((0, 0, 0), (0.2, 0.05, 0.05), (0.8, 0.6, 0.6)))]
        img = ground.copy()
        for i, (t, f) in enumerate(cols_):
            y, x = divmod(i, cols); q = np.s_[y * n:(y + 1) * n, x * n:(x + 1) * n]
            c = S[q]; img[q] = ground[q] * (1 - c[..., 0:1]) + np.asarray(t, F) * 2 * c[..., 1:2] * c[..., 0:1] + ramp(c[..., 2] * 0.8, *f)
        Image.fromarray((np.clip(img / (1 + 0.25 * img), 0, 1) ** (1 / 2.2) * 255).astype(np.uint8)).save(os.path.join(PRE, name + ".jpg"), quality=90)


def bolts(name="bolts", w=1024, h=128, rows=8, seed=121):
    """eight strokes of lightning, each from the middle of the strip's left end to the middle of its right end"""
    from PIL import ImageDraw
    g = np.random.default_rng(seed); S = np.zeros((h * rows, w, 3), F)
    def path(p, q, amp, depth):
        if depth == 0: return [p, q]
        m = (p + q) / 2 + np.array([0, 1.0]) * g.normal(0, amp); return path(p, m, amp * 0.56, depth - 1)[:-1] + path(m, q, amp * 0.56, depth - 1)
    for r in range(rows):
        im = Image.new("L", (w * 2, h * 2), 0); d = ImageDraw.Draw(im)
        P = path(np.array([0.0, h]), np.array([w * 2.0, h]), h * 0.34, 7)
        P = [np.array([p[0], np.clip(p[1], 24, 2 * h - 24)]) for p in P]
        d.line([tuple(p) for p in P], fill=255, width=5)
        for _ in range(6):                                                 # forks that run out
            i = g.integers(6, len(P) - 26); s = P[i]; e = s + np.array([g.uniform(120, 330), g.choice([-1, 1]) * g.uniform(36, 90)]); e[1] = np.clip(e[1], 14, 2 * h - 14)
            q = path(s, e, 14, 5)
            for j in range(len(q) - 1): d.line([tuple(q[j]), tuple(q[j + 1])], fill=int(215 * (1 - j / len(q))), width=3)
        a = np.asarray(im, F).reshape(h, 2, w, 2).mean((1, 3)) / 255
        b = np.clip(ndi.gaussian_filter(a, 0.7) * 1.25, 0, 1) + 0.9 * ndi.gaussian_filter(a, 2.6) + 1.5 * ndi.gaussian_filter(a, 9)
        S[r * h:(r + 1) * h, :, 2] = b * ss(0, 0.16, np.minimum(np.arange(h) + .5, h - np.arange(h) - .5) / h)[:, None]
    save(name, S); preview(name, S, (0, 0, 0), ((0.03, 0.05, 0.2), (0.35, 0.5, 1.3), (2.2, 2.3, 2.6)))


def flow(name="flow", n=256):
    """noise that tiles, for beams, streams and rings of sound: R = clouds, G = threads, B = grain"""
    a, b, c = noise((n, n), 131, kmin=2, slope=1.6), noise((n, n), 132, kmin=3, slope=1.5), noise((n, n), 133, kmin=24, slope=0.6)
    save(name, np.stack([np.clip(0.5 + a * 0.2, 0, 1), np.exp(-(b / 0.2) ** 2), np.clip(0.5 + c * 0.2, 0, 1)], 2))


ALL = {"blast": blast, "smoke": smoke, "flame": flame, "wail": wail, "splash": splash, "marks": marks, "bolts": bolts, "flow": flow}

if __name__ == "__main__":
    want = [a for a in sys.argv[1:] if a in ALL] or list(ALL)
    for w in want:
        t0 = time.time(); ALL[w](); print(w, "%.0f s" % (time.time() - t0), flush=True)
