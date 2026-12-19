"""Batch 2d: textures for the sky, water and weather (Godot pack). All drawn by code.
sky/stars.png (4096x2048 equirect: stars + Milky Way), sky/moon.png (1024, alpha), sky/clouds.png (1024 tileable: R big shapes, G detail),
water/normal_a.png, water/normal_b.png (1024 tileable wave normals), water/foam.png, weather/{rain,snow,ash,ember,leaf_dust}.png"""
import os, sys, numpy as np, cv2
from PIL import Image
sys.path.insert(0, "/home/claude/scripts")
import texlib as T
P = "/home/claude/godot_pack/assets/textures"
def save(rel, arr):
    os.makedirs(os.path.dirname(f"{P}/{rel}"), exist_ok=True); Image.fromarray(arr).save(f"{P}/{rel}"); print("wrote", rel, flush=True)
u8 = lambda x: (np.clip(x, 0, 1) * 255 + .5).astype(np.uint8)
rng = np.random.default_rng(5)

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

# ---- water normals: sums of directional waves, tileable ----
def waves(seed, k):
    r2 = np.random.default_rng(seed); hgt = np.zeros((N, N), np.float32); yy2, xx2 = np.mgrid[0:N, 0:N] / N * 2 * np.pi
    for i in range(24):
        fx, fy = r2.integers(-k, k + 1), r2.integers(-k, k + 1)
        if fx == 0 and fy == 0: continue
        amp = 1 / (fx * fx + fy * fy) ** 0.75; hgt += amp * np.sin(fx * xx2 + fy * yy2 + r2.uniform(0, 6.28))
    return T.norm01(hgt)
for nm, seed, k, s in (("normal_a", 31, 6, 6), ("normal_b", 32, 14, 3)):
    nn = T.normal_from_h(waves(seed, k), s); save(f"water/{nm}.png", u8(nn * 0.5 + 0.5))
foam = np.clip((T.tnoise(10, n=N, seed=33) - 0.45) * 3, 0, 1) * np.clip((T.tnoise(30, n=N, seed=34) - 0.35) * 3, 0, 1)
save("water/foam.png", u8(foam))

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
