"""The eleven marks under Aldmoor's chapel: a round worn stone with eleven runes cut into it in a ring.

Paints our own textures (no source images): albedo, normal map and a glow mask for the eleventh rune
(the one at angle 0, +x on the disc, which glows once the Divine Remnant is taken).
Run: python3 tools/art_kit/scripts/rune_ring.py <out_dir>   (writes rune_ring_albedo.png, _normal.png, _glow.png)
"""
import math
import os
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

N = 1024
OUT = sys.argv[1] if len(sys.argv) > 1 else "assets/textures/world/rune_ring"
rng = np.random.default_rng(1111)


def noise(size, octaves):
    """value noise: smooth random fields added over several scales"""
    acc = np.zeros((size, size), np.float32)
    amp, tot = 1.0, 0.0
    for o in range(octaves):
        cells = 4 * (2 ** o)
        g = rng.random((cells + 1, cells + 1)).astype(np.float32)
        im = Image.fromarray((g * 255).astype(np.uint8)).resize((size, size), Image.BICUBIC)
        acc += np.asarray(im, np.float32) / 255.0 * amp
        tot += amp
        amp *= 0.55
    return acc / tot


yy, xx = np.mgrid[0:N, 0:N].astype(np.float32)
cx = cy = (N - 1) / 2
r = np.hypot(xx - cx, yy - cy) / (N / 2)          # 0 at the middle, 1 at the disc's edge

# ---- height: a slightly domed stone, worn hollow where feet stood, with cracks
h = 0.55 + 0.12 * noise(N, 6) - 0.05 * r ** 2
h -= 0.04 * np.exp(-((r - 0.3) ** 2) / 0.02)       # the worn path round the middle

cr = Image.new("L", (N, N), 0)
d = ImageDraw.Draw(cr)
for _ in range(9):                                  # cracks wander in from the edge
    a = rng.random() * math.tau
    p = np.array([cx + math.cos(a) * N * 0.49, cy + math.sin(a) * N * 0.49])
    ang = a + math.pi + rng.normal(0, 0.5)
    for _ in range(int(rng.integers(6, 16))):
        ang += rng.normal(0, 0.45)
        q = p + np.array([math.cos(ang), math.sin(ang)]) * rng.uniform(14, 34)
        d.line([tuple(p), tuple(q)], fill=255, width=int(rng.integers(2, 4)))
        p = q
crack = np.asarray(cr.filter(ImageFilter.GaussianBlur(1.2)), np.float32) / 255.0
h -= 0.12 * crack

# ---- the carving: two grooves round the ring, eleven runes between them
cut = Image.new("L", (N, N), 0)
d = ImageDraw.Draw(cut)
for rad, w in ((0.92, 9), (0.60, 7), (0.19, 6)):
    R = rad * N / 2
    d.ellipse([cx - R, cy - R, cx + R, cy + R], outline=255, width=w)
glow = Image.new("L", (N, N), 0)
dg = ImageDraw.Draw(glow)

# runes are drawn on a little 3x5 grid of points, each from 3-5 strokes; no two are alike
GRID = [(x, y) for y in range(5) for x in range(3)]
seen = set()


def rune_strokes(k):
    rr = np.random.default_rng(50 + k)
    while True:
        S = [((1, 0), (1, 4))]                       # every rune has a stave down the middle...
        for _ in range(int(rr.integers(2, 5))):      # ...and a few twigs off it
            a = GRID[int(rr.integers(len(GRID)))]
            b = GRID[int(rr.integers(len(GRID)))]
            if a != b and abs(a[0] - b[0]) <= 2 and abs(a[1] - b[1]) <= 2:
                S.append((a, b))
        key = tuple(sorted(S))
        if key not in seen and len(S) >= 3:
            seen.add(key)
            return S


Rm = 0.745 * N / 2                                    # the ring the runes stand on
for k in range(11):
    a = k / 11 * math.tau
    ux, uy = math.cos(a), math.sin(a)                # outward
    tx, ty = -uy, ux                                 # along the ring
    ox, oy = cx + ux * Rm, cy + uy * Rm
    sc = 34.0
    is_last = k == 0                                 # the eleventh mark, the deep one
    for (p, q) in rune_strokes(k):
        def at(g):
            gx, gy = (g[0] - 1) * sc, (g[1] - 2) * sc
            return (ox + tx * gx + ux * gy, oy + ty * gx + uy * gy)
        w = 14 if is_last else 12
        d.line([at(p), at(q)], fill=255, width=w)
        d.ellipse([at(p)[0] - w / 2, at(p)[1] - w / 2, at(p)[0] + w / 2, at(p)[1] + w / 2], fill=255)
        d.ellipse([at(q)[0] - w / 2, at(q)[1] - w / 2, at(q)[0] + w / 2, at(q)[1] + w / 2], fill=255)
        if is_last:
            dg.line([at(p), at(q)], fill=255, width=w - 3)

cutf = np.asarray(cut.filter(ImageFilter.GaussianBlur(2.2)), np.float32) / 255.0
wear = 0.65 + 0.35 * noise(N, 4)                     # the cuts are worn shallower in places
h -= 0.22 * cutf * wear

# ---- normal map from the height
gy_, gx_ = np.gradient(h)
s = 9.0
nx, ny, nz = -gx_ * s * N / 256, -gy_ * s * N / 256, np.ones_like(h)
L = np.sqrt(nx * nx + ny * ny + nz * nz)
nrm = np.stack([nx / L, -ny / L, nz / L], -1) * 0.5 + 0.5   # OpenGL style (+y up), as Godot wants
Image.fromarray((nrm * 255).astype(np.uint8)).save(os.path.join(OUT, "rune_ring_normal.png")) if os.makedirs(OUT, exist_ok=True) is None else None

# ---- colour: grey stone, darker in the cuts, lichen and dirt in the low places
base = np.array([0.50, 0.49, 0.46], np.float32)
tone = 0.82 + 0.3 * noise(N, 7)
col = base[None, None, :] * tone[..., None]
low = np.clip((0.55 - h) * 4.0, 0, 1)
dirt = np.array([0.24, 0.21, 0.17], np.float32)
col = col * (1 - 0.65 * cutf[..., None]) + dirt * 0.65 * cutf[..., None] * 0.6
moss = np.clip(noise(N, 5) * 2.2 - 1.15, 0, 1) * np.clip(low + crack, 0, 1)
col = col * (1 - moss[..., None] * 0.6) + np.array([0.24, 0.30, 0.16]) * moss[..., None] * 0.6
col *= (0.85 + 0.15 * (1 - crack))[..., None]
col *= np.clip(1.06 - 0.12 * r ** 3, 0, 1)[..., None]   # a little darker at the rim
alpha = np.clip((1.0 - r) * 80, 0, 1)                    # round, with a soft edge
img = np.concatenate([np.clip(col, 0, 1), alpha[..., None]], -1)
Image.fromarray((img * 255).astype(np.uint8), "RGBA").save(os.path.join(OUT, "rune_ring_albedo.png"))
gl = np.asarray(glow.filter(ImageFilter.GaussianBlur(3)), np.float32) / 255.0
Image.fromarray((np.clip(gl * 1.4, 0, 1) * 255).astype(np.uint8)).convert("RGB").save(os.path.join(OUT, "rune_ring_glow.png"))
print("RUNE RING DONE", OUT)
