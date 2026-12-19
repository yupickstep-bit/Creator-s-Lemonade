"""Shared tools for rebuilding the game's textures.
All filters wrap at the edges so every map tiles. Arrays are float32 in [0,1].
Colour work is done in linear space; files are written sRGB like the originals."""
import os, json, urllib.request
import numpy as np, cv2

ROOT = "/home/claude"
CACHE = f"{ROOT}/cache"
NEW = f"{ROOT}/tex_new"
ORIG = f"{ROOT}/tex_orig"
R = 1024                      # High tier
W = cv2.BORDER_WRAP
rng = np.random.default_rng(1234)

# ---------------- io ----------------
def _get(url, dst):
    if not os.path.exists(dst):
        os.makedirs(os.path.dirname(dst), exist_ok=True)
        import subprocess
        subprocess.run(["curl", "-sfL", "--retry", "2", "-o", dst + ".part", url], check=True); os.replace(dst + ".part", dst)
    return dst

def _read(p, gray=False):
    i = cv2.imread(p, cv2.IMREAD_UNCHANGED)
    if i is None: raise IOError(p)
    sc = 65535.0 if i.dtype == np.uint16 else 255.0
    i = i.astype(np.float32) / sc
    if i.ndim == 3:
        if i.shape[2] == 4: i = i[..., [2, 1, 0, 3]]
        elif i.shape[2] == 3: i = i[..., ::-1]
        if gray: i = i[..., :3].mean(axis=2)
    return np.ascontiguousarray(i)

def fit(a, n=R):
    if a.shape[0] == n and a.shape[1] == n: return a
    interp = cv2.INTER_AREA if a.shape[0] > n else cv2.INTER_CUBIC
    return cv2.resize(a, (n, n), interpolation=interp)

def ph(asset, res="2k", n=R):
    """Poly Haven texture set -> dict(col lin rgb, rough, h, nrm(-1..1), ao) at n x n."""
    meta_p = f"{CACHE}/{asset}/files.json"
    if not os.path.exists(meta_p):
        os.makedirs(os.path.dirname(meta_p), exist_ok=True)
        _get(f"https://api.polyhaven.com/files/{asset}", meta_p)
    F = json.load(open(meta_p))
    def one(*keys):
        for k in keys:
            if k in F and res in F[k]:
                d = F[k][res]; f = d.get("png") or d.get("jpg")
                if f: return _get(f["url"], f"{CACHE}/{asset}/{k}_{res}.{f['url'].rsplit('.',1)[1]}")
        return None
    out = {}
    p = one("Diffuse", "diff"); out["col"] = fit(_read(p), n)[..., :3] ** 2.2
    p = one("Rough", "rough")
    if p: out["rough"] = fit(_read(p, True), n)
    else:
        a = one("arm"); out["rough"] = fit(_read(a), n)[..., 1] if a else np.full((n, n), .8, np.float32)
    p = one("Displacement", "disp"); out["h"] = norm01(fit(_read(p, True), n)) if p else None
    p = one("nor_gl"); out["nrm"] = fit(_read(p), n)[..., :3] * 2 - 1 if p else None
    p = one("AO", "ao"); out["ao"] = fit(_read(p, True), n) if p else None
    if out["h"] is None: out["h"] = norm01(blur(lum(out["col"]), 2))
    if out["ao"] is None: out["ao"] = np.ones((n, n), np.float32)
    return out

def orig(path, gray=False):
    return _read(f"{ORIG}/{path}", gray)

# ---------------- maths ----------------
def norm01(x):
    lo, hi = np.percentile(x, 0.5), np.percentile(x, 99.5)
    return np.clip((x - lo) / (hi - lo + 1e-8), 0, 1).astype(np.float32)

def lum(c): return (c @ np.array([0.2126, 0.7152, 0.0722], np.float32)).astype(np.float32)

def smooth(e0, e1, x):
    t = np.clip((x - e0) / (e1 - e0), 0, 1); return t * t * (3 - 2 * t)

def _wb(x, s):
    p = int(s * 3) + 1
    big = cv2.copyMakeBorder(x, p, p, p, p, W)
    return cv2.GaussianBlur(big, (0, 0), s)[p:-p, p:-p]

def blur(x, s):
    if s <= 0: return x
    if s > 8:
        h, w = x.shape[:2]
        sm = _wb(cv2.resize(x, (w // 4, h // 4), interpolation=cv2.INTER_AREA), s / 4)
        sm = cv2.copyMakeBorder(sm, 2, 2, 2, 2, W)
        return cv2.resize(sm, (w + 16, h + 16), interpolation=cv2.INTER_CUBIC)[8:-8, 8:-8]
    return _wb(x, s)

def tnoise(scale, octaves=4, n=R, seed=None, gain=0.5):
    """periodic fBm, `scale` = blobs across the tile at the first octave"""
    g = np.random.default_rng(seed) if seed is not None else rng
    out = np.zeros((n, n), np.float32); amp, tot = 1.0, 0.0
    f = np.sqrt(np.fft.fftfreq(n)[:, None] ** 2 + np.fft.fftfreq(n)[None, :] ** 2) * n
    for o in range(octaves):
        c = scale * 2 ** o
        layer = np.real(np.fft.ifft2(np.fft.fft2(g.standard_normal((n, n))) * np.exp(-(f / c) ** 2))).astype(np.float32)
        layer /= layer.std() + 1e-8; out += amp * layer; tot += amp; amp *= gain
    return norm01(out / tot)

def grade(col, sat=0.7, dark=0.85, tint=(0.95, 0.96, 1.0)):
    """dark-fantasy grade in linear space: less saturated, darker, a cold cast"""
    l = lum(col)[..., None]
    return np.clip((l + (col - l) * sat) * dark * np.array(tint, np.float32), 0, 1)

def mix(a, b, m):
    m = m[..., None] if (np.ndim(m) == 2 and (np.ndim(a) in (1, 3) or np.ndim(b) in (1, 3))) else m
    return a * (1 - m) + b * m

def rep(a, k):
    """repeat a tileable map k x k times inside the same tile (k integer: smaller features)"""
    if k == 1: return a
    n = a.shape[0]
    return np.ascontiguousarray(cv2.resize(np.tile(a, (k, k) + (1,) * (a.ndim - 2)), (n, n), interpolation=cv2.INTER_AREA))

def shift(a, dx, dy): return np.roll(np.roll(a, dy, 0), dx, 1)

# ---------------- maps ----------------
def normal_from_h(h, strength, detail=None, dk=1.0):
    """OpenGL convention (verified on the game's own maps): R = -dh/dx, G = +dh/dy(image down)."""
    n = h.shape[0]
    hx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * 0.5 * n / 1024
    hy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * 0.5 * n / 1024
    nx, ny = -hx * strength, hy * strength
    if detail is not None:
        nx = nx + detail[..., 0] * dk; ny = ny + detail[..., 1] * dk
    nz = np.ones_like(nx)
    l = np.sqrt(nx * nx + ny * ny + nz * nz)
    return np.dstack([nx / l, ny / l, nz / l]).astype(np.float32)

def cavity(h, s1=3, s2=18):
    """0 in crevices, 1 on open surfaces"""
    d = h - (blur(h, s1) * 0.5 + blur(h, s2) * 0.5)
    return np.clip(1 + d * 4, 0, 1)

def light_map(h, ao=None, k=1.0):
    """the game's l map: 200 = neutral, lower darkens (f = 1 + k*(L/200 - 1))."""
    occ = 1 - (1 - np.clip(1 - np.maximum(blur(h, 10) - h, 0) * 1.6 * k, 0, 1)) * 0.6
    if ao is not None: occ = occ * (0.55 + 0.45 * ao)
    L = 212 * (0.5 + 0.5 * occ) + 25 * smooth(0.02, 0.12, h - blur(h, 6))
    return np.clip(L / 255, 0.3, 0.95)

def spec_map(rough, metal=None, k=1.0):
    s = ((1 - rough) ** 1.5 * 0.52 + 0.025) * k
    if metal is not None: s = s + metal * 0.35
    return np.clip(s, 0, 1)

# ---------------- write ----------------
def _webp(path, img, q):
    from PIL import Image
    os.makedirs(os.path.dirname(path), exist_ok=True)
    a = np.clip(img * 255 + 0.5, 0, 255).astype(np.uint8)
    mode = "L" if a.ndim == 2 else ("RGBA" if a.shape[2] == 4 else "RGB")
    Image.fromarray(a, mode).save(path, "WEBP", quality=q, method=4, exact=(mode == "RGBA"))

def write_world(key, col_lin, h, rough, nstr=6.0, ndetail=None, dk=0.6, ao=None, metal=None,
                alpha=None, glow=None, lk=1.0, sk=1.0):
    """Writes blender/tex/<key>/{c,n,l,s[,g]}.webp in the game's format.
    c, n at 1024; l, s at 512 (the game resamples every map to the tier size)."""
    d = f"{NEW}/blender/tex/{key}"
    c = np.clip(col_lin, 0, 1) ** (1 / 2.2)
    if alpha is not None: c = np.dstack([c, alpha])
    _webp(f"{d}/c.webp", c, 90)
    n = normal_from_h(h, nstr, ndetail, dk)
    _webp(f"{d}/n.webp", n * 0.5 + 0.5, 95)
    L = light_map(h, ao, lk); S = spec_map(rough, metal, sk)
    g3 = lambda x: np.dstack([fit(x, 512)] * 3)
    _webp(f"{d}/l.webp", g3(L), 92); _webp(f"{d}/s.webp", g3(S), 92)
    if glow is not None: _webp(f"{d}/g.webp", glow ** (1 / 2.2), 90)
    return d

# ---------------- layout helpers ----------------
def up(a, n=R):
    return cv2.resize(a, (n, n), interpolation=cv2.INTER_CUBIC)

def mask_from(x, thr, soft=0.04, invert=False, n=R, pre_blur=1.0):
    """threshold an original-layout channel into a clean, antialiased 1024 mask"""
    m = up(blur(x.astype(np.float32), pre_blur) if pre_blur else x, n)
    m = smooth(thr - soft, thr + soft, m)
    return 1 - m if invert else m

def bevel(mask, px):
    """0 at the mask edge rising to 1 at `px` pixels inside (wraps at the tile edges)"""
    p = int(px * 2) + 2
    big = cv2.copyMakeBorder((mask > 0.5).astype(np.uint8), p, p, p, p, W)
    d = cv2.distanceTransform(big, cv2.DIST_L2, 5)[p:-p, p:-p]
    return smooth(0, px, d).astype(np.float32)

def rot90(a, k=1): return np.ascontiguousarray(np.rot90(a, k))

def wdilate(m, px):
    if px <= 1: return m
    p = px + 1; big = cv2.copyMakeBorder(m, p, p, p, p, W)
    return cv2.dilate(big, np.ones((px, px), np.uint8))[p:-p, p:-p]

def wrap_labels(solid):
    """connected regions of a boolean map, with regions that cross the tile edge kept as one"""
    n_l, lab = cv2.connectedComponents(solid.astype(np.uint8), connectivity=4)
    par = list(range(n_l))
    def f(a):
        while par[a] != a: par[a] = par[par[a]]; a = par[a]
        return a
    for a, b in ((lab[:, 0], lab[:, -1]), (lab[0, :], lab[-1, :])):
        for x, y in zip(a, b):
            if x and y:
                rx, ry = f(x), f(y)
                if rx != ry: par[max(rx, ry)] = min(rx, ry)
    root = np.array([f(i) for i in range(n_l)])
    return root[lab]

def planks(gap_src, thr, grain, seed=0, gap_px=3, bev=5, vary=0.22, gap_mask=None):
    """build plank boards from an original layout's dark gap lines.
    grain: scan dict with col/h/rough/nrm. Each board gets its own slice of the grain and its own tone."""
    g = np.random.default_rng(seed)
    if gap_mask is None:
        gap = mask_from(lum(gap_src), thr, 0.015, invert=True, pre_blur=0.6)
        gap = wdilate((gap > 0.5).astype(np.uint8), gap_px)
    else:
        gap = (gap_mask > 0.5).astype(np.uint8)
    solid = gap == 0
    lab = wrap_labels(solid); ids = np.unique(lab[solid])
    n = R; yy, xx = np.mgrid[0:n, 0:n]
    ox = np.zeros(lab.max() + 1, np.int32); oy = np.zeros_like(ox); tone = np.ones(lab.max() + 1, np.float32)
    for i in ids: ox[i], oy[i] = g.integers(0, n, 2); tone[i] = 1 + g.uniform(-vary, vary)
    sx = (xx + ox[lab]) % n; sy = (yy + oy[lab]) % n
    col = grain["col"][sy, sx] * tone[lab][..., None]
    h_g = grain["h"][sy, sx]; r = grain["rough"][sy, sx]; nrm = grain["nrm"][sy, sx]
    bv = bevel(solid.astype(np.float32), bev)
    h = (0.35 + 0.45 * bv + 0.2 * h_g) * solid
    col = col * (0.35 + 0.65 * smooth(0, 0.6, bv))[..., None] * solid[..., None] + np.array([0.01, 0.008, 0.006], np.float32) * (1 - solid[..., None])
    return dict(col=col.astype(np.float32), h=h.astype(np.float32), rough=np.where(solid, r, 0.95).astype(np.float32), nrm=nrm, solid=solid.astype(np.float32), lab=lab)


def tile_grid(cols, rows, stagger=0.5, seed=0, n=R):
    """per-pixel cell id and local coords for a staggered tile grid (rows from top)."""
    g = np.random.default_rng(seed)
    yy, xx = np.mgrid[0:n, 0:n].astype(np.float32)
    ry = yy / n * rows; row = np.floor(ry).astype(np.int32); v = ry - row
    off = (row % 2) * stagger
    rx = (xx / n * cols - off) % cols; col = np.floor(rx).astype(np.int32); u = rx - col
    cid = row * cols + col
    rnd = g.random((rows * cols, 4)).astype(np.float32)
    return dict(u=u, v=v, cid=cid, row=row, col=col, rnd=rnd)

def sample_scan(scan, G, key, n=R):
    """scan pixels sampled per cell with a random offset (each tile shows a different bit of stone)"""
    yy, xx = np.mgrid[0:n, 0:n]
    ox = (G["rnd"][G["cid"], 0] * n).astype(np.int32); oy = (G["rnd"][G["cid"], 1] * n).astype(np.int32)
    return scan[key][(yy + oy) % n, (xx + ox) % n]
