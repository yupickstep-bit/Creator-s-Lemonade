"""Batch 2d: textures for the sky, water and weather (Godot pack). All drawn by code.
sky/stars.png (4096x2048 equirect: stars + Milky Way), sky/moon.png (1024, alpha), sky/clouds.png (1024 tileable: R big shapes, G detail),
water/normal_a.png, water/normal_b.png (1024 tileable wave normals), water/foam.png, water/caustics.png, weather/{rain,snow,ash,ember,leaf_dust}.png

Water only (task 49 retexture), written straight into the game:
  python3 tools/art_kit/scripts/b2d_sky.py water        (needs numpy, opencv-python-headless, pillow)
ART_OUT overrides where the textures go. Default: the game's assets/textures for the water batch only;
the full batch (no argument) goes to /home/claude/godot_pack/assets/textures unless ART_OUT is set, so it never
rewrites the game's sky, moon, clouds and weather by accident."""
import os, sys, numpy as np, cv2
from PIL import Image
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); sys.path.insert(0, "/home/claude/scripts")
import texlib as T
_REPO_TEX = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../../assets/textures"))
# only the water batch writes into the game by default; the full batch (sky, moon, clouds, weather too) needs ART_OUT
_WATER_ONLY = "water" in sys.argv[1:]
P = os.environ.get("ART_OUT", _REPO_TEX if (_WATER_ONLY and os.path.isdir(_REPO_TEX)) else "/home/claude/godot_pack/assets/textures")
def save(rel, arr):
    os.makedirs(os.path.dirname(f"{P}/{rel}"), exist_ok=True); Image.fromarray(arr).save(f"{P}/{rel}"); print("wrote", rel, flush=True)
u8 = lambda x: (np.clip(x, 0, 1) * 255 + .5).astype(np.uint8)
rng = np.random.default_rng(5)

# ---- water (task 49): wind ripples, fine ripples, lacy foam and bed caustics; all tile seamlessly ----
def _spectrum(n, seed, kmin, kmax, wind, spread, slope=3.6):
    """a height field from filtered noise in frequency space (periodic, so it tiles): a band of wavelengths,
    leaning along the wind (spread 0 = only along it, 1 = every way)"""
    g = np.random.default_rng(seed)
    fy, fx = np.meshgrid(np.fft.fftfreq(n) * n, np.fft.fftfreq(n) * n, indexing="ij")
    k = np.hypot(fx, fy) + 1e-6
    band = np.exp(-(kmin / k) ** 2) * np.exp(-(k / kmax) ** 2) / k ** (slope / 2)
    wd = np.array(wind, np.float32); wd /= np.linalg.norm(wd)
    cosw = (fx * wd[0] + fy * wd[1]) / k
    band *= spread + (1 - spread) * cosw ** 2
    band[0, 0] = 0
    h = np.real(np.fft.ifft2(np.fft.fft2(g.standard_normal((n, n))) * band)).astype(np.float32)
    return h / (h.std() + 1e-8)

def _worley(n, pts, seed, jitter=1.0):
    """tileable cell noise: F1 and F2 (distances to the nearest two points, in tile units) and the nearest cell id"""
    g = np.random.default_rng(seed)
    c = int(np.ceil(np.sqrt(pts)))
    gx, gy = np.meshgrid(np.arange(c), np.arange(c)); P0 = np.stack([gx.ravel(), gy.ravel()], 1).astype(np.float32)
    P0 = (P0 + 0.5 + (g.uniform(-0.5, 0.5, P0.shape) * jitter)) / c
    yy, xx = (np.mgrid[0:n, 0:n] + .5) / n
    f1 = np.full((n, n), 9.0, np.float32); f2 = np.full((n, n), 9.0, np.float32); idc = np.zeros((n, n), np.int32)
    for i, (px, py) in enumerate(P0):
        dx = np.abs(xx - px); dx = np.minimum(dx, 1 - dx); dy = np.abs(yy - py); dy = np.minimum(dy, 1 - dy)
        d = np.sqrt(dx * dx + dy * dy).astype(np.float32)
        closer = d < f1
        f2 = np.where(closer, f1, np.minimum(f2, d)); idc = np.where(closer, i, idc); f1 = np.where(closer, d, f1)
    return f1, f2, idc, c

def _warp(a, wx, wy, px):
    """move a map by two noise fields (px pixels at most), wrapping at the edges"""
    n = a.shape[0]
    yy, xx = np.mgrid[0:n, 0:n].astype(np.float32)
    mx = (xx + (wx - 0.5) * 2 * px) % n; my = (yy + (wy - 0.5) * 2 * px) % n
    return cv2.remap(a, mx, my, cv2.INTER_LINEAR, borderMode=cv2.BORDER_WRAP)

def water():
    n = 1024
    # normal_a: the wind's ripples, a few metres long, leaning one way (the shader turns and scrolls two copies)
    ha = _spectrum(n, 131, 3.0, 22.0, (1.0, 0.35), 0.35)
    ha = ha - 0.18 * np.abs(_spectrum(n, 132, 6.0, 40.0, (0.8, 0.6), 0.5))   # sharper troughs, rounder crests
    na = T.normal_from_h(T.norm01(ha), 16.0)
    save("water/normal_a.png", u8(na * 0.5 + 0.5))
    # normal_b: fine cat's-paw ripples, every way, with gusty patches
    hb = _spectrum(n, 141, 14.0, 70.0, (0.6, 1.0), 0.75, slope=3.0)
    gust = T.tnoise(3, n=n, seed=142)
    hb = hb * (0.45 + 0.9 * gust)
    nb = T.normal_from_h(T.norm01(hb), 2.6)
    save("water/normal_b.png", u8(nb * 0.5 + 0.5))
    # foam: lacy bubble walls (cell edges) in drifting patches, with loose specks; white = foam
    f1, f2, _, c = _worley(n, 900, 151)
    edge = np.clip(1 - (f2 - f1) * c / 0.16, 0, 1) ** 1.6                  # thin walls between bubbles
    f1b, f2b, _, cb = _worley(n, 3600, 152)
    small = np.clip(1 - (f2b - f1b) * cb / 0.22, 0, 1) ** 1.3
    patch = T.smooth(0.38, 0.72, T.tnoise(5, n=n, seed=153))
    lace = np.clip(edge * 0.85 + small * 0.55, 0, 1)
    lace = _warp(lace, T.tnoise(9, n=n, seed=154), T.tnoise(9, n=n, seed=155), 10)
    specks = (np.random.default_rng(156).uniform(0, 1, (n, n)) > 0.9965).astype(np.float32)
    specks = T.blur(specks, 1.1) * 6
    foam = np.clip(lace * (0.25 + 0.75 * patch) + specks * patch + patch * 0.12, 0, 1)
    save("water/foam.png", u8(foam))
    # caustics: the bright net sunlight draws on a shallow bed (thin, warped cell edges; the shader takes the
    # smaller of two drifting copies, so the net shimmers)
    wid = 0.07 + 0.09 * T.tnoise(3, n=n, seed=164)                        # lines thicken and thin along the net
    g1, g2, _, cc = _worley(n, 144, 161, jitter=0.9)
    net = np.clip(1 - (g2 - g1) * cc / wid, 0, 1) ** 2.0
    h1, h2, _, ch = _worley(n, 400, 165, jitter=1.0)
    net2 = np.clip(1 - (h2 - h1) * ch / (wid * 0.8), 0, 1) ** 2.0
    net = np.maximum(net, net2 * (0.25 + 0.4 * T.tnoise(5, n=n, seed=166)))   # a fainter, finer net between
    net = _warp(net, T.tnoise(4, n=n, seed=162), T.tnoise(4, n=n, seed=163), 26)
    net = np.clip(T.blur(net, 1.0) * 1.2 + T.blur(net, 5) * 0.3, 0, 1)
    save("water/caustics.png", u8(net))

if __name__ == "__main__" and "water" in sys.argv[1:]:
    water(); sys.exit(0)


# ---- stars + Milky Way (equirectangular: x = longitude, y = latitude) ----
W, H = 4096, 2048
img = np.zeros((H, W, 3), np.float32)
lat = (0.5 - (np.arange(H) + .5) / H) * np.pi; lon = ((np.arange(W) + .5) / W) * 2 * np.pi
LON, LAT = np.meshgrid(lon, lat); X, Y, Z = np.cos(LAT) * np.cos(LON), np.sin(LAT), np.cos(LAT) * np.sin(LON)
# band along a tilted great circle
nrm = np.array([0.35, 0.5, 0.79]); nrm /= np.linalg.norm(nrm); d = X * nrm[0] + Y * nrm[1] + Z * nrm[2]
band = np.exp(-(d / 0.16) ** 2)
noise = T.tnoise(6, n=1024, seed=3); noise = cv2.resize(np.tile(noise, (1, 2)), (W, H))
dust = cv2.resize(np.tile(T.tnoise(14, n=1024, seed=4), (1, 2)), (W, H))
glow = band ** 1.5 * (0.15 + 0.85 * noise ** 2.2) * (1 - 0.85 * np.clip((dust - 0.5) * 4, 0, 1))   # mottled, with dark dust lanes
img += glow[..., None] * np.array([0.085, 0.08, 0.09]) * 1.6
# stars: many faint, few bright, denser in the band; colour by temperature
n = 26000
ys = rng.uniform(-1, 1, n); xs = rng.uniform(0, 2 * np.pi, n)
keep = rng.uniform(0, 1, n) < 0.35 + 0.65 * np.exp(-((np.cos(np.arcsin(ys)) * np.cos(xs) * nrm[0] + ys * nrm[1] + np.cos(np.arcsin(ys)) * np.sin(xs) * nrm[2]) / 0.25) ** 2)
ys, xs = ys[keep], xs[keep]
px = (xs / (2 * np.pi) * W).astype(int) % W; py = ((0.5 - np.arcsin(ys) / np.pi) * H).astype(int).clip(0, H - 1)
mag = rng.power(6, len(px)) ** 4
temp = rng.choice([np.array([0.7, 0.8, 1.0]), np.array([1.0, 1.0, 1.0]), np.array([1.0, 0.9, 0.75]), np.array([1.0, 0.75, 0.6])], len(px), p=[0.25, 0.45, 0.2, 0.1])
for x, y, m, c in zip(px, py, mag, temp):
    r = 1 if m < 0.35 else 2
    cv2.circle(img, (int(x), int(y)), r - 1 if r > 1 else 0, (c * (0.25 + 1.6 * m)).tolist(), -1, cv2.LINE_AA)
img = img + cv2.GaussianBlur(img, (0, 0), 2) * 0.6
save("sky/stars.png", u8(img ** (1 / 2.2)))

# ---- moon: craters and maria on a disc, alpha outside ----
N = 1024; yy, xx = (np.mgrid[0:N, 0:N] + .5) / N * 2 - 1; r = np.hypot(xx, yy); inside = r < 0.97
h = T.tnoise(5, n=N, seed=8) * 0.4 + T.tnoise(24, n=N, seed=9) * 0.15
for _ in range(220):
    cx, cy, cr = rng.uniform(-1, 1), rng.uniform(-1, 1), rng.power(0.35) * 0.09 + 0.006
    dd = np.hypot(xx - cx, yy - cy) / cr
    h += np.where(dd < 1, -(1 - dd ** 2) * 0.22, np.where(dd < 1.35, (1.35 - dd) * 0.18, 0)) * min(1.0, cr * 12)
maria = np.clip((T.tnoise(3, n=N, seed=12) - 0.55) * 4, 0, 1)
alb = 0.66 - maria * 0.34 + (T.tnoise(30, n=N, seed=13) - 0.5) * 0.08
nn = T.normal_from_h(cv2.GaussianBlur(h.astype(np.float32), (0, 0), 1.6), 30); z = np.sqrt(np.clip(1 - r ** 2, 0, 1))
lam = np.clip(nn[..., 0] * -0.55 + nn[..., 1] * 0.25 + nn[..., 2] * 0.8, 0, 1) * (0.45 + 0.55 * z)
col = np.dstack([alb * lam * 1.0, alb * lam * 0.98, alb * lam * 0.94])
a = np.clip((0.97 - r) * 120, 0, 1)
save("sky/moon.png", np.dstack([u8(col ** (1 / 2.2)), u8(a)]))

# ---- clouds: tileable; R big billows, G fine detail ----
big = T.tnoise(4, n=N, seed=21, gain=0.55); fine = T.tnoise(16, n=N, seed=22)
save("sky/clouds.png", np.dstack([u8(big), u8(fine), u8(T.tnoise(8, n=N, seed=23))]))

water()

# ---- weather particle sprites (128 px, white with alpha; tinted in Godot) ----
S = 128; yy, xx = (np.mgrid[0:S, 0:S] + .5) / S * 2 - 1
def sprite(nm, a): save(f"weather/{nm}.png", np.dstack([u8(np.ones((S, S))), u8(np.ones((S, S))), u8(np.ones((S, S))), u8(a)]))
sprite("rain", np.exp(-(xx / 0.06) ** 2) * np.clip(1 - np.abs(yy), 0, 1) ** 0.5)
fl = np.zeros((S, S), np.float32)
for k in range(6):
    a = k * np.pi / 3; cv2.line(fl, (64, 64), (int(64 + np.cos(a) * 52), int(64 + np.sin(a) * 52)), 1.0, 5, cv2.LINE_AA)
    for t in (0.45, 0.7):
        bx, by = 64 + np.cos(a) * 52 * t, 64 + np.sin(a) * 52 * t
        for s_ in (-1, 1): cv2.line(fl, (int(bx), int(by)), (int(bx + np.cos(a + s_ * 0.8) * 14), int(by + np.sin(a + s_ * 0.8) * 14)), 1.0, 3, cv2.LINE_AA)
sprite("snow", np.clip(cv2.GaussianBlur(fl, (0, 0), 1.2) + np.exp(-(xx ** 2 + yy ** 2) / 0.05) * 0.6, 0, 1))
sprite("ash", np.clip(np.exp(-(xx ** 2 / 0.25 + yy ** 2 / 0.12)) * (0.6 + 0.4 * T.tnoise(4, n=S, seed=40)), 0, 1))
sprite("ember", np.exp(-(xx ** 2 + yy ** 2) / 0.04) + np.exp(-(xx ** 2 + yy ** 2) / 0.3) * 0.35)
sprite("dust", np.clip(np.exp(-(xx ** 2 + yy ** 2) / 0.5) * (0.5 + 0.5 * T.tnoise(4, n=S, seed=41)), 0, 1) * 0.7)
