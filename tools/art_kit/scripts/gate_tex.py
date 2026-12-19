"""Gate dungeon pack: seamless 1024 textures for the six gate themes (walls x3, floor + damaged floor, ceiling),
each with colour, normal, roughness and (where it glows) emissive; plus Potato 512 colour and a shared detail tile.
Everything is procedural and tileable (periodic noise, wrapped Voronoi, periodic block layouts).
python3 gate_tex.py [theme ...]  -> godot_pack/assets/textures/gate/<theme>/<surface>/"""
import sys, os, json, numpy as np, cv2
N = 1024
OUT = "/home/claude/godot_pack/assets/textures/gate"
rng0 = np.random.default_rng

# ---------------- tileable building blocks ----------------
def pnoise(n, scale, seed, octaves=5, gain=0.5):
    """periodic fractal noise via spectral filtering (inherently tileable), -1..1"""
    r = rng0(seed); acc = np.zeros((n, n), np.float32); a = 1.0; f = scale
    fy = np.fft.fftfreq(n)[:, None] * n; fx = np.fft.fftfreq(n)[None, :] * n; rad = np.sqrt(fx * fx + fy * fy)
    for o in range(octaves):
        w = r.standard_normal((n, n)).astype(np.float32)
        band = np.exp(-((rad - f) ** 2) / (2 * (f * 0.6) ** 2))
        x = np.real(np.fft.ifft2(np.fft.fft2(w) * band)).astype(np.float32)
        acc += a * x / (x.std() + 1e-6); a *= gain; f *= 2.0
    return acc / np.abs(acc).max()

def voronoi(n, cells, seed, jitter=1.0):
    """wrapped Voronoi on a jittered grid (checks the 3x3 neighbouring cells): F1, F2-F1 (edges) in cell units and the cell id"""
    r = rng0(seed); J = (r.random((cells, cells, 2)) - 0.5) * jitter + 0.5
    y, x = np.mgrid[0:n, 0:n].astype(np.float32) * (cells / n); iy = np.floor(y).astype(np.int32); ix = np.floor(x).astype(np.int32)
    d1 = np.full((n, n), 9.0, np.float32); d2 = np.full((n, n), 9.0, np.float32); idv = np.zeros((n, n), np.int32)
    for oy in (-1, 0, 1):
        for ox in (-1, 0, 1):
            cy = iy + oy; cx = ix + ox; wy = cy % cells; wx = cx % cells
            py = cy + J[wy, wx, 0]; px = cx + J[wy, wx, 1]
            d = np.sqrt((y - py) ** 2 + (x - px) ** 2)
            m = d < d1; d2 = np.where(m, d1, np.minimum(d2, d)); idv = np.where(m, wy * cells + wx, idv); d1 = np.minimum(d1, d)
    return d1, d2 - d1, idv

def blocks(n, rows, cols_per_row, seed, mortar=0.012, bevel=0.02, offset=0.5, jitter=0.25):
    """periodic ashlar / brick layout: height (0 mortar .. 1 face), block id, distance to edge (uv units)"""
    r = rng0(seed); y, x = np.mgrid[0:n, 0:n] / n
    row = np.floor(y * rows).astype(int) % rows; yr = y * rows - np.floor(y * rows)
    H = np.zeros((n, n), np.float32); ID = np.zeros((n, n), np.int32); E = np.zeros((n, n), np.float32)
    for rr in range(rows):
        cpr = cols_per_row if np.isscalar(cols_per_row) else cols_per_row[rr % len(cols_per_row)]
        cuts = np.sort(((np.arange(cpr) + (r.random(cpr) - 0.5) * jitter) / cpr + (rr % 2) * offset / cpr) % 1.0)
        m = row == rr; xs = x[m]
        k = np.searchsorted(cuts, xs, side="right") - 1
        left = cuts[k % cpr]; right = np.where(k + 1 < cpr, cuts[(k + 1) % cpr], cuts[0] + 1.0)
        xl = np.where(xs >= left, xs - left, xs + 1 - left); w = (right - left) % 1.0; w = np.where(w <= 0, 1.0, w)
        ex = np.minimum(xl, w - xl); ey = np.minimum(yr[m], 1 - yr[m]) / rows
        e = np.minimum(ex, ey); E[m] = e; ID[m] = rr * 64 + (k % cpr)
    # chipped, uneven edges and a slightly tilted, bumpy face per stone
    chip = pnoise(n, 28, seed + 7, 3) * 0.6 + pnoise(n, 90, seed + 8, 2) * 0.4
    E2 = E + chip * bevel * 0.45
    H = np.clip((E2 - mortar) / bevel, 0, 1); H = H * H * (3 - 2 * H)
    per = (np.sin(ID * 12.9898 + seed) * 43758.5453) % 1; per2 = (np.sin(ID * 78.233 + seed) * 12543.13) % 1
    face = 0.82 + 0.12 * per + 0.05 * (per2 - 0.5) * (y * 7 % 1) + 0.06 * pnoise(n, 14, seed + 9, 3)
    H = H * face
    return H, ID, E2

def norm_from_h(h, strength):
    gx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * 0.5 * strength; gy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * 0.5 * strength
    nz = np.ones_like(h); L = np.sqrt(gx * gx + gy * gy + 1)
    return np.stack([-gx / L, gy / L, nz / L], -1)      # OpenGL-style (+Y up) as Godot expects

def blur(a, s): return cv2.GaussianBlur(a, (0, 0), s, borderType=cv2.BORDER_WRAP) if False else wrapblur(a, s)
def wrapblur(a, s):
    p = int(s * 3) + 1; b = np.pad(a, ((p, p), (p, p)) + (((0, 0),) if a.ndim == 3 else ()), mode="wrap")
    return cv2.GaussianBlur(b, (0, 0), s)[p:-p, p:-p]

def ao_from_h(h, r=12):
    return np.clip(1 - (wrapblur(h, r) - h) * 2.2, 0, 1)

def pal(c): return np.array(c, np.float32)

def vblur(a, s):
    """blur along y only (wrapping): vertical streaks"""
    p = int(s * 3) + 1; b = np.pad(a, ((p, p), (0, 0)), mode="wrap"); return cv2.GaussianBlur(b, (1, 0), sigmaX=0.1, sigmaY=s)[p:-p]

def stone(H, ID, E, seed, c_a, c_b, c_mortar, stain=(0.06, 0.05, 0.045), wear=(0.5, 0.5, 0.5)):
    """painterly stone colour: per-stone tone, large stains, worn lighter edges, dark recessed mortar, cavity grime"""
    per = (np.sin(ID * 12.9898 + seed) * 43758.5453) % 1; g = pnoise(N, 4, seed + 1, 3); f = pnoise(N, 70, seed + 2, 3)
    col = lerp(pal(c_a), pal(c_b), np.clip(per * 0.8 + 0.25 * g, 0, 1))
    col *= (0.7 + 0.6 * per)[..., None] * (0.85 + 0.15 * f)[..., None]
    st = np.clip(pnoise(N, 5, seed + 3, 4) * 1.8 - 0.1, 0, 1); col = lerp(col, pal(stain), st * 0.75)
    edge = np.clip(1 - (E - 0.006) / 0.012, 0, 1) * (H > 0.25) * np.clip(pnoise(N, 40, seed + 4, 2) + 0.4, 0, 1)
    col = lerp(col, pal(wear), edge * 0.35)
    mort = np.clip(1 - H * 3, 0, 1); col = lerp(col, pal(c_mortar) * (0.8 + 0.4 * (f[..., None] + 1) / 2), mort)
    return col, mort, st

def lerp(a, b, t): return a * (1 - t[..., None]) + b * t[..., None]

def save(d, name, col, h, rough, emis=None, nstr=6.0, detail=None):
    os.makedirs(f"{d}/{name}", exist_ok=True)
    nrm = norm_from_h(h, nstr * N / 1024)
    ao = ao_from_h(h); col = col * (0.55 + 0.45 * ao[..., None])
    c8 = (np.clip(col, 0, 1) ** (1 / 2.2) * 255).astype(np.uint8)
    cv2.imwrite(f"{d}/{name}/albedo.png", cv2.cvtColor(c8, cv2.COLOR_RGB2BGR))
    cv2.imwrite(f"{d}/{name}/normal.png", cv2.cvtColor(((nrm * 0.5 + 0.5) * 255).astype(np.uint8), cv2.COLOR_RGB2BGR))
    cv2.imwrite(f"{d}/{name}/roughness.png", (np.clip(rough, 0, 1) * 255).astype(np.uint8))
    cv2.imwrite(f"{d}/{name}/ao.png", (ao * 255).astype(np.uint8))
    cv2.imwrite(f"{d}/{name}/potato_512.png", cv2.resize(cv2.cvtColor(c8, cv2.COLOR_RGB2BGR), (512, 512), interpolation=cv2.INTER_AREA))
    if emis is not None:
        e8 = (np.clip(emis, 0, 1) ** (1 / 2.2) * 255).astype(np.uint8); cv2.imwrite(f"{d}/{name}/emissive.png", cv2.cvtColor(e8, cv2.COLOR_RGB2BGR))
    print("  ", name, flush=True)

# ---------------- themes ----------------
def drowned(d):
    g = pnoise(N, 6, 1); f = pnoise(N, 40, 2, 4)
    for v, (rows, cols, seed) in enumerate(((6, 4, 10), (8, (3, 5), 11), (5, (2, 3), 12))):
        H, ID, E = blocks(N, rows, cols, seed, mortar=0.006, bevel=0.022)
        h = H + 0.05 * f * H + 0.03 * g
        col, mort, st = stone(H, ID, E, seed, (0.24, 0.27, 0.29), (0.15, 0.18, 0.2), (0.04, 0.05, 0.045), stain=(0.08, 0.1, 0.09), wear=(0.42, 0.45, 0.46))
        # slime: dripping streaks from the mortar lines and stains, wet and dark green
        src = np.clip((1 - H) * 1.5 + np.clip(pnoise(N, 10, 20 + v, 3), 0, 1), 0, 1) * (pnoise(N, 3, 21 + v, 2) > -0.2)
        drip = np.clip(vblur(src * (pnoise(N, 60, 22 + v, 2) > 0.0), 40) * 3.5, 0, 1)
        slime = np.clip(drip * 1.1 + mort * 0.7, 0, 1) * (0.6 + 0.4 * (pnoise(N, 30, 23 + v, 2) + 1) / 2)
        col = lerp(col, pal([0.05, 0.08, 0.04]), np.clip(slime * 1.3, 0, 1) * 0.85); h = h + 0.04 * slime
        # barnacle clusters: little cones with a dark hole
        vo, ed, _ = voronoi(N, 55, 30 + v); cl = np.clip((pnoise(N, 3, 31 + v, 3) - 0.1) * 4, 0, 1)
        cone = np.clip(1 - vo / 0.42, 0, 1); hole = np.clip(1 - vo / 0.12, 0, 1); barn = cone * cl
        h = h + 0.22 * barn * (1 - hole * 0.9)
        col = lerp(col, pal([0.5, 0.49, 0.44]) * (0.75 + 0.25 * (1 - vo))[..., None], np.clip(barn * 2, 0, 1)); col = lerp(col, pal([0.05, 0.05, 0.05]), hole * cl)
        rough = np.clip(0.62 - 0.45 * slime + 0.2 * barn + 0.08 * f, 0.06, 1)
        save(d, f"wall_{v + 1}", col, h, rough, nstr=9)
    for dmg in (0, 1):
        H, ID, E = blocks(N, 4, (3, 4), 40, mortar=0.008, bevel=0.016, jitter=0.4)
        h = H + 0.05 * f + 0.05 * g
        col, mort, st = stone(H, ID, E, 40, (0.23, 0.26, 0.28), (0.14, 0.16, 0.18), (0.03, 0.04, 0.035), wear=(0.4, 0.42, 0.43))
        if dmg:
            vo, ed, _ = voronoi(N, 14, 41); crack = np.clip(1 - ed / 0.035, 0, 1) * (pnoise(N, 5, 42) > -0.1); h = h - 0.4 * crack
            rub = np.clip(1 - voronoi(N, 60, 45)[0] / 0.3, 0, 1) * (pnoise(N, 4, 46, 2) > 0.35); h = h + 0.2 * rub; col = lerp(col, pal([0.3, 0.32, 0.33]), rub)
        level = 0.78 + 0.3 * pnoise(N, 2, 43, 2)                       # standing water fills the low parts
        water = np.clip((level - h) * 12, 0, 1)
        col = lerp(col, pal([0.03, 0.045, 0.05]), water * 0.8); h = np.maximum(h, level * water + h * (1 - water))
        rough = np.clip(0.62 * (1 - water) + 0.03 * water + 0.08 * f, 0.02, 1)
        save(d, "floor" + ("_damaged" if dmg else ""), col, h, rough, nstr=8)
    h = 0.5 * g + 0.3 * f + 0.2 * pnoise(N, 16, 51, 3)
    col = lerp(pal([0.18, 0.21, 0.22]), pal([0.1, 0.12, 0.13]), np.clip(0.5 + 0.5 * f, 0, 1))
    drip = np.clip(1 - voronoi(N, 30, 50)[0] / 0.25, 0, 1); h += 0.3 * drip; col = lerp(col, pal([0.26, 0.3, 0.27]), drip * 0.6)
    save(d, "ceiling", col, h, np.clip(0.45 - 0.3 * drip + 0.1 * f, 0.1, 1), nstr=7)

def foundry(d):
    g = pnoise(N, 5, 101); f = pnoise(N, 50, 102, 4)
    for v, (rows, cols, seed) in enumerate(((16, 6, 110), (16, 6, 111), (12, 5, 112))):
        H, ID, E = blocks(N, rows, cols, seed, mortar=0.004, bevel=0.006, jitter=0.08)
        per = (np.sin(ID * 12.9898) * 43758.5453) % 1
        h = H * (0.8 + 0.1 * per) + 0.06 * f + 0.05 * g
        col = lerp(pal([0.09, 0.07, 0.06]), pal([0.22, 0.12, 0.08]), np.clip(per * 0.6 + 0.2 * g, 0, 1))
        soot = np.clip(0.5 + 0.8 * pnoise(N, 4, 120 + v, 3), 0, 1); col = lerp(col, pal([0.025, 0.022, 0.02]), soot * 0.8)
        emis = None
        if v >= 1:
            vo, ed, _ = voronoi(N, 9 if v == 1 else 6, 130 + v); crack = np.clip(1 - ed / (0.03 if v == 1 else 0.05), 0, 1) ** 2 * (pnoise(N, 3, 131 + v, 2) > -0.1)
            h -= 0.35 * crack; glow = crack * (0.7 + 0.3 * pnoise(N, 30, 132 + v, 2))
            emis = pal([1.0, 0.35, 0.05])[None, None] * glow[..., None]; col = lerp(col, pal([0.4, 0.12, 0.02]), crack)
        rough = np.clip(0.75 + 0.15 * f - 0.2 * soot * 0, 0.3, 1)
        save(d, f"wall_{v + 1}", col, h, rough, emis, nstr=7)
    for dmg in (0, 1):
        # iron grate plates over a slag channel, flagstones around
        H, ID, E = blocks(N, 4, 4, 140, mortar=0.006, bevel=0.01, jitter=0.0, offset=0)
        y, x = np.mgrid[0:N, 0:N] / N; grate_zone = ((ID % 64) % 2 == 0) & ((ID // 64) % 2 == 0)
        bars = (np.abs(((x * 32) % 1) - 0.5) > 0.32) | (np.abs(((y * 32) % 1) - 0.5) > 0.32)
        h = H * (0.7 + 0.06 * f) + 0.04 * g
        col = lerp(pal([0.12, 0.1, 0.09]), pal([0.07, 0.06, 0.055]), np.clip(0.5 + 0.5 * g, 0, 1))
        iron = grate_zone & bars & (H > 0.1); hole = grate_zone & ~bars & (H > 0.1)
        h = np.where(iron, 0.9 + 0.03 * f, np.where(hole, 0.1, h))
        col = np.where(iron[..., None], pal([0.16, 0.15, 0.14]) * (0.7 + 0.3 * (f[..., None] + 1) / 2), col)
        rust = np.clip(pnoise(N, 12, 141, 3) * 1.5, 0, 1) * iron; col = lerp(col, pal([0.3, 0.12, 0.05]), rust * 0.7)
        emis = pal([1.0, 0.3, 0.04])[None, None] * (hole * (0.5 + 0.5 * pnoise(N, 8, 142, 2)))[..., None]
        if dmg: vo, ed, _ = voronoi(N, 10, 143); crack = np.clip(1 - ed / 0.035, 0, 1) * ~grate_zone; h -= 0.4 * crack; emis = emis + pal([0.9, 0.25, 0.03])[None, None] * crack[..., None] * 0.6
        rough = np.where(iron, 0.45 + 0.2 * rust, 0.8)
        save(d, "floor" + ("_damaged" if dmg else ""), col, h, rough, emis, nstr=7)
    h = 0.5 * g + 0.25 * f; col = lerp(pal([0.05, 0.045, 0.04]), pal([0.1, 0.07, 0.05]), np.clip(0.5 + 0.5 * f, 0, 1))
    save(d, "ceiling", col, h, np.clip(0.85 + 0.1 * f, 0, 1), nstr=5)

def rime(d):
    g = pnoise(N, 6, 201); f = pnoise(N, 45, 202, 4)
    for v, (rows, cols, seed) in enumerate(((6, 4, 210), (7, (3, 4), 211), (5, 3, 212))):
        H, ID, E = blocks(N, rows, cols, seed, mortar=0.006, bevel=0.025)
        per = (np.sin(ID * 12.9898) * 43758.5453) % 1; h = H * (0.75 + 0.15 * per) + 0.07 * g + 0.05 * f
        col = lerp(pal([0.55, 0.6, 0.65]), pal([0.4, 0.45, 0.5]), np.clip(0.5 + 0.5 * g + 0.3 * per - 0.15, 0, 1))
        rimem = np.clip(1 - E / 0.03, 0, 1) * (0.6 + 0.4 * (f > 0)); col = lerp(col, pal([0.88, 0.92, 0.96]), rimem * 0.85); h += 0.12 * rimem * (f > 0)
        ice = np.clip(pnoise(N, 3, 220 + v, 3) * 2.0 - 0.2 * v, 0, 1); h = h * (1 - ice * 0.6) + ice * 0.85
        col = lerp(col, pal([0.55, 0.7, 0.82]), ice * 0.65)
        rough = np.clip(0.6 - 0.5 * ice + 0.15 * rimem + 0.1 * f, 0.05, 1)
        save(d, f"wall_{v + 1}", col, h, rough, nstr=7)
    for dmg in (0, 1):
        H, ID, E = blocks(N, 4, (3, 4), 240, mortar=0.008, bevel=0.02, jitter=0.35)
        h = H * 0.75 + 0.06 * f; col = lerp(pal([0.6, 0.64, 0.68]), pal([0.45, 0.5, 0.55]), np.clip(0.5 + 0.5 * g, 0, 1))
        ice = np.clip(pnoise(N, 2.5, 241, 3) * 2 - 0.1, 0, 1); h = h * (1 - ice) + 0.8 * ice; col = lerp(col, pal([0.62, 0.76, 0.86]), ice * 0.7)
        if dmg: vo, ed, _ = voronoi(N, 16, 242); crack = np.clip(1 - ed / 0.03, 0, 1); h -= 0.3 * crack; col = lerp(col, pal([0.25, 0.35, 0.45]), crack * 0.8)
        save(d, "floor" + ("_damaged" if dmg else ""), col, h, np.clip(0.6 - 0.55 * ice + 0.1 * f, 0.03, 1), nstr=6)
    h = 0.5 * g + 0.3 * f; icicle = np.clip(1 - voronoi(N, 26, 250)[0] / 0.3, 0, 1); h += 0.3 * icicle
    col = lerp(pal([0.5, 0.55, 0.6]), pal([0.8, 0.88, 0.95]), icicle); save(d, "ceiling", col, h, np.clip(0.5 - 0.4 * icicle, 0.05, 1), nstr=6)

def roots(d):
    g = pnoise(N, 5, 301); f = pnoise(N, 60, 302, 4)
    def rootmap(seed, cnt, thick):
        r = rng0(seed); m = np.zeros((N, N), np.float32)
        for i in range(cnt):
            p = r.random(2) * N; a = r.random() * 2 * np.pi; w = thick * (0.5 + r.random())
            for s in range(220):
                a += r.normal(0, 0.12); p = p + 4 * np.array([np.cos(a), np.sin(a)]); w *= 0.997
                for oy in (-N, 0, N):
                    for ox in (-N, 0, N): cv2.circle(m, (int(p[0] + ox), int(p[1] + oy)), max(1, int(w)), 1.0, -1, cv2.LINE_AA)
                p %= N
        return wrapblur(m, 1.5)
    for v in range(3):
        earth = 0.5 + 0.4 * g + 0.2 * f + 0.15 * pnoise(N, 20, 310 + v, 3)
        rm = rootmap(320 + v, 10 + v * 4, 10 - v * 2); h = earth * 0.6 + rm * 0.55
        col = lerp(pal([0.2, 0.14, 0.09]), pal([0.12, 0.08, 0.05]), np.clip(0.5 + 0.5 * g, 0, 1))
        stones = np.clip(1 - voronoi(N, 40, 330 + v)[0] / 0.3, 0, 1) * (pnoise(N, 10, 331 + v, 2) > 0.3); h += 0.2 * stones; col = lerp(col, pal([0.3, 0.28, 0.25]), stones)
        col = lerp(col, pal([0.24, 0.17, 0.11]) * (0.8 + 0.2 * f[..., None]), np.clip(rm * 1.3, 0, 1))
        fung = np.clip(1 - voronoi(N, 60, 340 + v)[0] / 0.4, 0, 1) ** 2 * (pnoise(N, 6, 341 + v, 2) > 0.35)
        h += 0.15 * fung; col = lerp(col, pal([0.4, 0.75, 0.6]), fung)
        emis = pal([0.25, 1.0, 0.7])[None, None] * fung[..., None] * 0.9
        save(d, f"wall_{v + 1}", col, h, np.clip(0.9 - 0.25 * rm - 0.4 * fung, 0.2, 1), emis, nstr=8)
    for dmg in (0, 1):
        earth = 0.5 + 0.3 * g + 0.25 * f; rm = rootmap(350 + dmg, 6, 7); h = earth * 0.5 + rm * 0.4
        col = lerp(pal([0.18, 0.13, 0.08]), pal([0.1, 0.07, 0.045]), np.clip(0.5 + 0.5 * g, 0, 1)); col = lerp(col, pal([0.22, 0.16, 0.1]), np.clip(rm * 1.3, 0, 1))
        if dmg: hole = np.clip((pnoise(N, 2, 351, 2) - 0.4) * 4, 0, 1); h -= 0.4 * hole; col = lerp(col, pal([0.04, 0.03, 0.02]), hole)
        save(d, "floor" + ("_damaged" if dmg else ""), col, h, np.clip(0.92 - 0.2 * rm, 0, 1), nstr=7)
    rm = rootmap(360, 18, 8); h = 0.4 * g + rm * 0.6; col = lerp(pal([0.14, 0.1, 0.07]), pal([0.22, 0.16, 0.1]), np.clip(rm, 0, 1))
    fung = np.clip(1 - voronoi(N, 50, 361)[0] / 0.4, 0, 1) ** 2 * (pnoise(N, 5, 362, 2) > 0.3)
    save(d, "ceiling", lerp(col, pal([0.4, 0.75, 0.6]), fung), h + 0.15 * fung, np.clip(0.9 - 0.4 * fung, 0, 1), pal([0.25, 1.0, 0.7])[None, None] * fung[..., None], nstr=7)

def dome(h, cx, cy, rx, ry, amp, mode="max"):
    """add an ellipsoidal dome (or dent) into the height map, wrapping"""
    x0, x1 = int(cx - rx) - 2, int(cx + rx) + 3; y0, y1 = int(cy - ry) - 2, int(cy + ry) + 3
    yy, xx = np.mgrid[y0:y1, x0:x1]; d = ((xx - cx) / rx) ** 2 + ((yy - cy) / ry) ** 2
    v = np.sqrt(np.clip(1 - d, 0, 1)) * amp; iy = yy % N; ix = xx % N
    if mode == "max": h[iy, ix] = np.maximum(h[iy, ix], v)
    else: h[iy, ix] = np.where(d < 1, np.minimum(h[iy, ix], h[iy, ix] + v), h[iy, ix])

def skull(h, cx, cy, R, r):
    dome(h, cx, cy - R * 0.1, R, R * 1.05, 1.0)                                   # cranium
    dome(h, cx, cy + R * 0.55, R * 0.62, R * 0.5, 0.8)                            # maxilla / jaw
    for sx in (-1, 1):
        dome(h, cx + sx * R * 0.68, cy + R * 0.25, R * 0.3, R * 0.22, 0.85)       # cheekbones
        dome(h, cx + sx * R * 0.36, cy + R * 0.12, R * 0.27, R * 0.3, -0.75, "sub")   # eye sockets
    dome(h, cx, cy + R * 0.48, R * 0.11, R * 0.17, -0.6, "sub")                   # nose cavity
    for t in range(-3, 4): dome(h, cx + t * R * 0.13, cy + R * 0.8, R * 0.06, R * 0.11, 0.85)   # teeth
    dome(h, cx + (r.random() - 0.5) * R, cy - R * 0.4, R * 0.5, R * 0.05, -0.15, "sub")    # a crack

def skull_niches(seed, rows=2, cols=3):
    """niches packed with skulls and the round ends of long bones (height and bone mask), periodic"""
    global r
    h = np.zeros((N, N), np.float32); r = rng0(seed); ch, cw = N // rows, N // cols
    for i in range(rows):
        for j in range(cols):
            x0, y0 = j * cw, i * ch
            for k in range(240):         # bone ends filling the niche
                bx = x0 + cw * (0.12 + 0.76 * r.random()); by = y0 + ch * (0.12 + 0.76 * r.random()); R = min(ch, cw) * (0.035 + 0.025 * r.random())
                dome(h, bx, by, R, R, 0.55 + 0.1 * r.random()); dome(h, bx, by, R * 0.45, R * 0.45, -0.2, "sub")
            nsk = 3 if (i + j) % 2 == 0 else 2
            for k in range(nsk):         # a row of skulls in front
                R = min(ch, cw) * (0.13 + 0.03 * r.random()); sx = x0 + cw * (0.5 + (k - (nsk - 1) / 2) * 0.3); sy = y0 + ch * (0.55 + 0.08 * (r.random() - 0.5))
                skull(h, sx, sy, R, r)
    bone = (h > 0.03).astype(np.float32)
    return wrapblur(h, 1.2), bone

def ossuary(d):
    g = pnoise(N, 5, 401); f = pnoise(N, 50, 402, 4)
    for v in range(3):
        H, ID, E = blocks(N, 2, 3, 410 + v, mortar=0.035, bevel=0.03, jitter=0.0, offset=0)    # the niche frame grid
        niche = H > 0.5; bh, bone = skull_niches(420 + v, 2, 3)
        h = np.where(niche, 0.15 + 0.75 * bh, 0.9 + 0.05 * f) + 0.04 * g
        col = np.where(niche[..., None], lerp(pal([0.05, 0.04, 0.035]), pal([0.62, 0.56, 0.44]), bone * (0.75 + 0.25 * (f + 1) / 2)), lerp(pal([0.32, 0.29, 0.25]), pal([0.22, 0.2, 0.17]), np.clip(0.5 + 0.5 * g, 0, 1)))
        dust = np.clip(0.4 + 0.6 * pnoise(N, 8, 430 + v, 3), 0, 1); col = lerp(col, pal([0.45, 0.42, 0.37]), dust * 0.25)
        save(d, f"wall_{v + 1}", col, h, np.clip(0.8 - 0.25 * bone + 0.1 * f, 0, 1), nstr=9)
    for dmg in (0, 1):
        H, ID, E = blocks(N, 5, (4, 5), 440, mortar=0.006, bevel=0.012, jitter=0.4)
        per = (np.sin(ID * 78.233) * 43758.5453) % 1; h = H * (0.75 + 0.2 * per) + 0.05 * f
        col = lerp(pal([0.36, 0.33, 0.28]), pal([0.24, 0.22, 0.19]), np.clip(0.5 + 0.5 * g + 0.3 * per, 0, 1))
        dust = np.clip(0.5 + 0.6 * pnoise(N, 4, 441, 3), 0, 1) * (1 - H * 0.3); col = lerp(col, pal([0.5, 0.47, 0.42]), dust * 0.5)
        if dmg:
            vo, ed, _ = voronoi(N, 12, 442); crack = np.clip(1 - ed / 0.035, 0, 1); h -= 0.35 * crack
            frag = np.clip(1 - voronoi(N, 70, 443)[0] / 0.2, 0, 1) * (pnoise(N, 4, 444, 2) > 0.3); h += 0.15 * frag; col = lerp(col, pal([0.6, 0.55, 0.45]), frag)
        save(d, "floor" + ("_damaged" if dmg else ""), col, h, np.clip(0.85 + 0.1 * f, 0, 1), nstr=7)
    bh, bone = skull_niches(450, 3, 4); h = 0.5 * g + 0.5 * bh; col = lerp(pal([0.2, 0.18, 0.15]), pal([0.58, 0.52, 0.42]), bone)
    save(d, "ceiling", col, h, np.clip(0.8 - 0.2 * bone, 0, 1), nstr=7)

def riftbreach(d):
    g = pnoise(N, 4, 501); f = pnoise(N, 40, 502, 4)
    for v in range(3):
        vo, ed, cid = voronoi(N, 4 + v, 510 + v, jitter=0.9)
        facet = (np.sin(cid * 12.9898) * 43758.5453) % 1
        tilt = np.stack([np.cos(cid * 3.1), np.sin(cid * 5.7)], -1) * 0.3
        y, x = np.mgrid[0:N, 0:N] / N
        h = 0.6 + 0.25 * facet + (tilt[..., 0] * np.sin(x * 2 * np.pi) + tilt[..., 1] * np.sin(y * 2 * np.pi)) * 0.15
        crack = np.clip(1 - ed / 0.03, 0, 1) ** 1.5
        sub = voronoi(N, 12 + 4 * v, 515 + v, jitter=0.9)[1]; fine = np.clip(1 - sub / 0.02, 0, 1) ** 2 * (pnoise(N, 4, 516 + v, 2) > 0.1)
        glowmask = np.clip(pnoise(N, 3, 517 + v, 3) * 2.5, 0, 1)
        h -= 0.55 * crack + 0.2 * fine; crack = crack * glowmask + fine * 0.3
        col = lerp(pal([0.025, 0.02, 0.035]), pal([0.08, 0.06, 0.1]), facet * 0.7 + 0.2 * (g + 1) / 2)
        bleed = wrapblur(crack, 6) * 1.2; col = lerp(col, pal([0.35, 0.1, 0.55]), np.clip(bleed * 0.6, 0, 1))
        emis = pal([0.75, 0.25, 1.0])[None, None] * np.clip(crack * 1.2 + bleed * 0.35, 0, 1)[..., None]
        save(d, f"wall_{v + 1}", col, h, np.clip(0.06 + 0.1 * crack + 0.05 * (f + 1), 0.02, 1), emis, nstr=10)
    for dmg in (0, 1):
        vo, ed, cid = voronoi(N, 5, 540 + dmg, jitter=0.9); facet = (np.sin(cid * 78.2) * 43758.5) % 1
        crack = np.clip(1 - ed / (0.025 + 0.02 * dmg), 0, 1) ** 1.5 * np.clip(pnoise(N, 3, 545 + dmg, 3) * 2.5 + 0.3 * dmg, 0, 1); h = 0.7 + 0.15 * facet - 0.6 * crack + 0.03 * f
        col = lerp(pal([0.03, 0.025, 0.04]), pal([0.1, 0.08, 0.12]), facet * 0.6); bleed = wrapblur(crack, 5)
        emis = pal([0.7, 0.2, 1.0])[None, None] * np.clip(crack + bleed * 0.3, 0, 1)[..., None] * (1.0 + 0.5 * dmg)
        save(d, "floor" + ("_damaged" if dmg else ""), lerp(col, pal([0.3, 0.08, 0.5]), np.clip(bleed * 0.5, 0, 1)), h, np.clip(0.08 + 0.15 * crack, 0, 1), emis, nstr=9)
    vo, ed, cid = voronoi(N, 6, 560, jitter=0.9); crack = np.clip(1 - ed / 0.05, 0, 1) ** 1.5; facet = (np.sin(cid * 12.9) * 43758.5) % 1
    save(d, "ceiling", lerp(pal([0.02, 0.018, 0.03]), pal([0.07, 0.05, 0.09]), facet), 0.6 + 0.2 * facet - 0.5 * crack, np.clip(0.1 + 0.2 * crack, 0, 1), pal([0.7, 0.2, 1.0])[None, None] * crack[..., None], nstr=9)

THEMES = {"drowned_crypt": drowned, "ember_foundry": foundry, "rimefrost_hollow": rime, "rootwarren": roots, "bone_ossuary": ossuary, "riftbreach": riftbreach}

def detail_tile():
    os.makedirs(f"{OUT}/_detail", exist_ok=True)
    h = 0.6 * pnoise(512, 60, 901, 3) + 0.4 * pnoise(512, 200, 902, 2); n = norm_from_h(h, 3.0)
    cv2.imwrite(f"{OUT}/_detail/detail_normal.png", cv2.cvtColor(((n * 0.5 + 0.5) * 255).astype(np.uint8), cv2.COLOR_RGB2BGR))

if __name__ == "__main__":
    names = sys.argv[1:] or list(THEMES)
    detail_tile()
    for t in names:
        print(t, flush=True); d = f"{OUT}/{t}"; os.makedirs(d, exist_ok=True); THEMES[t](d)
