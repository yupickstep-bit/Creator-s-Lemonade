"""Batch 5: creature hides (chars.js h/*), weapon atlas (hand.js c+n), sky (clouds, moon), fx (flame, smoke)."""
import sys, math
sys.path.insert(0, "/home/claude/scripts")
from texlib import *
from texlib import _webp
from b3_nature import gray_to, baked_light
from PIL import Image

def load_rgba(p): return np.array(Image.open(p).convert("RGBA")).astype(np.float32) / 255
def save_rgba(p, a, q=90):
    os.makedirs(os.path.dirname(p), exist_ok=True)
    Image.fromarray((np.clip(a, 0, 1) * 255 + 0.5).astype(np.uint8), "RGBA").save(p, "WEBP", quality=q, exact=True)

def tn_n(n, scale, oct_=4, seed=0): return tnoise(scale, oct_, n=n, seed=seed)

# ---------------- creature hides: c (colour), n (normal), l (lit colour for Lambert on low settings) ----------------
def hide_out(key, col_lin, h, nstr, mean_c):
    c = np.clip(col_lin, 0, 1) ** (1 / 2.2)
    c = c * (mean_c / 255) / c.mean()
    d = f"{NEW}/chars/h/{key}"
    _webp(f"{d}/c.webp", np.clip(c, 0, 1), 90)
    _webp(f"{d}/n.webp", normal_from_h(h, nstr) * 0.5 + 0.5, 94)
    l = baked_light(h, c, 6)
    _webp(f"{d}/l.webp", np.clip(l * (mean_c / 255) / max(l.mean(), 1e-3), 0, 1), 90)
    return d

def strider():
    """long-legged striders: shaggy dark hide with tiger-ish banding, matted fur tufts, old scars"""
    s = ph("brown_leather") if False else None
    yy, xx = np.mgrid[0:R, 0:R].astype(np.float32) / R
    band = smooth(0.4, 0.7, 0.5 + 0.5 * np.sin((xx * 7 + (tnoise(2, 2, seed=501) - 0.5) * 0.7) * 2 * np.pi))
    g = np.random.default_rng(502); w = g.random((R, R)).astype(np.float32)
    big = cv2.copyMakeBorder(w, 40, 40, 2, 2, cv2.BORDER_WRAP)
    hairs = norm01(cv2.GaussianBlur(big, (0, 0), sigmaX=0.8, sigmaY=12)[40:-40, 2:-2])
    clump = tnoise(14, 3, seed=503)
    scar = smooth(0.985, 0.997, 1 - np.abs(tnoise(4, 2, seed=504) - 0.5) * 2)
    base = mix(np.array([0.075, 0.065, 0.05], np.float32), np.array([0.035, 0.03, 0.025], np.float32), band * 0.55)
    col = base * (0.35 + 0.9 * hairs ** 1.3)[..., None] * (0.8 + 0.4 * clump)[..., None]
    col = mix(col, np.array([0.16, 0.1, 0.085], np.float32), scar * 0.8)
    h = 0.5 * hairs + 0.35 * clump - 0.3 * scar
    return hide_out("strider", col, h, 8, 92)

def whale():
    """sky whales: thick grey-blue leathery skin, deep wrinkles, barnacle clusters, pale scars"""
    wr = 1 - np.abs(tnoise(5, 4, seed=511) - 0.5) * 2; wr2 = 1 - np.abs(tnoise(12, 3, seed=512) - 0.5) * 2
    g = np.random.default_rng(513); yy, xx = np.mgrid[0:R, 0:R].astype(np.float32)
    bar = np.zeros((R, R), np.float32); cluster = smooth(0.62, 0.8, tnoise(4, 3, seed=514))
    for i in range(700):
        cx_, cy_ = g.uniform(0, R, 2)
        if cluster[int(cy_), int(cx_)] < 0.3: continue
        r = g.uniform(3, 9); d = np.sqrt(((xx - cx_ + R / 2) % R - R / 2) ** 2 + ((yy - cy_ + R / 2) % R - R / 2) ** 2)
        m = d < r + 1
        if m.any(): bar = np.maximum(bar, np.where(m, np.clip(1 - (d / r) ** 2, 0, 1) ** 0.5 * (1 - 0.6 * smooth(r * 0.35, 0, d)), 0))
    scar = smooth(0.988, 0.998, 1 - np.abs(tnoise(3, 2, seed=515) - 0.5) * 2)
    base = np.array([0.075, 0.09, 0.11], np.float32) * (0.75 + 0.5 * tnoise(3, 4, seed=516))[..., None]
    col = base * (0.7 + 0.35 * smooth(0.6, 1, wr))[..., None]
    col = mix(col, np.array([0.17, 0.165, 0.15], np.float32) * (0.6 + 0.4 * bar)[..., None], smooth(0.05, 0.3, bar))
    col = mix(col, np.array([0.2, 0.2, 0.21], np.float32), scar * 0.7)
    h = 0.35 * smooth(0.6, 1, wr) + 0.15 * wr2 + 0.6 * bar - 0.2 * scar
    return hide_out("whale", col, h, 8, 128)

def back():
    """stonebacks: rocky shell plates in a Voronoi pattern, cracked, lichen and moss in the seams"""
    s = ph("rock_face_03")
    n = R; g = np.random.default_rng(521); yy, xx = np.mgrid[0:n, 0:n].astype(np.float32) / n
    pts = g.uniform(0, 1, (22, 2)); d1 = np.full((n, n), 9.0, np.float32); d2 = d1.copy()
    for px, py in pts:
        d = np.sqrt(((xx - px + 0.5) % 1 - 0.5) ** 2 + ((yy - py + 0.5) % 1 - 0.5) ** 2)
        c = d < d1; d2 = np.where(c, d1, np.minimum(d2, d)); d1 = np.minimum(d1, d)
    seam = smooth(0.02, 0.0, d2 - d1)
    plate = smooth(0.0, 0.08, d2 - d1)
    surf = norm01(lum(s["col"]))
    col = np.array([0.12, 0.12, 0.105], np.float32) * (0.55 + 0.8 * surf)[..., None] * (0.55 + 0.45 * plate)[..., None]
    moss = np.clip(blur(seam, 4) * 2, 0, 1) * smooth(0.4, 0.65, tnoise(8, 3, seed=522))
    lich = smooth(0.7, 0.85, tnoise(20, 3, seed=523)) * 0.6
    col = mix(col, np.array([0.035, 0.05, 0.018], np.float32), moss)
    col = mix(col, np.array([0.16, 0.16, 0.11], np.float32), lich * plate)
    h = 0.6 * plate + 0.25 * s["h"] - 0.3 * seam
    return hide_out("back", col, h, 9, 100)

# ---------------- weapons: 3x2 atlas of 512 cells, RGB = detail (x the weapon's own colours), A = shine ----------------
def weapons():
    C = 512; tn = lambda sc, o, sd: tnoise(sc, o, n=C, seed=sd)
    yy, xx = np.mgrid[0:C, 0:C].astype(np.float32) / C
    def scratches(seed, count, along=None):
        g = np.random.default_rng(seed); out = np.zeros((C, C), np.float32)
        for i in range(count):
            a = g.uniform(0, np.pi) if along is None else along + g.normal(0, 0.08)
            c0 = g.uniform(0, 1, 2); L = g.uniform(0.04, 0.35); dx, dy = np.cos(a), np.sin(a)
            px = (xx - c0[0] + 0.5) % 1 - 0.5; py = (yy - c0[1] + 0.5) % 1 - 0.5
            t = np.clip(px * dx + py * dy, -L / 2, L / 2); d = np.sqrt((px - t * dx) ** 2 + (py - t * dy) ** 2)
            out = np.maximum(out, smooth(0.003, 0.0, d) * g.uniform(0.3, 1))
        return out
    def streaks(seed, sx, sy):
        w = np.random.default_rng(seed).random((C, C)).astype(np.float32); p = int(max(sx, sy) * 3) + 2
        big = cv2.copyMakeBorder(w, p, p, p, p, cv2.BORDER_WRAP)
        return norm01(cv2.GaussianBlur(big, (0, 0), sigmaX=sx, sigmaY=sy)[p:-p, p:-p])
    cells, hs = [], []
    # 0 blade: lengthwise brushed steel, scratches, a few pits and rust specks
    br = streaks(601, 0.6, 30); scr = scratches(602, 120); pit = smooth(0.9, 0.97, tn(160, 1, 603)) * 0.6; rust = smooth(0.86, 0.95, tn(24, 3, 604)) * 0.5
    v = gray_to(0.75 * br + 0.25 * tn(6, 3, 605), 206, 14) + 0.12 * scr - 0.25 * pit - 0.2 * rust
    a = np.clip(0.68 + 0.1 * br + 0.1 * scr - 0.4 * pit - 0.45 * rust, 0, 1)
    cells.append((v, a)); hs.append(0.3 * br - 0.4 * pit - 0.2 * scr)
    # 1 forged iron: hammer dimples, mottled scale, dull
    dimp = 1 - tn(26, 2, 611); mott = tn(5, 4, 612)
    v = gray_to(0.5 * dimp + 0.5 * mott, 196, 22); a = np.clip(0.28 + 0.15 * dimp - 0.1 * mott, 0, 1)
    cells.append((v, a)); hs.append(0.6 * dimp + 0.2 * mott)
    # 2 gilded trim: engraved interlace, tarnish in the grooves, rubbed bright on the high points
    sc1 = np.sin((xx * 4 + 0.25 * np.sin(yy * 2 * np.pi * 2)) * 2 * np.pi); sc2 = np.sin((yy * 4 + 0.25 * np.sin(xx * 2 * np.pi * 2)) * 2 * np.pi)
    eng = smooth(0.9, 0.98, 1 - np.abs(sc1 * sc2)); eng = np.maximum(eng, smooth(0.94, 0.99, 1 - np.abs(np.sin((xx + yy) * 8 * np.pi))) * 0.5)
    tarn = tn(4, 4, 621)
    v = gray_to(0.6 - 0.5 * eng + 0.2 * tarn, 190, 26); a = np.clip(0.62 - 0.45 * eng - 0.2 * smooth(0.6, 0.9, tarn), 0, 1)
    cells.append((v, a)); hs.append(0.5 - 0.6 * eng)
    # 3 wood: lengthwise grain with dents and grip polish
    s = ph("rough_wood"); wg = cv2.resize(lum(s["col"]) ** (1 / 2.2), (C, C)); wh = cv2.resize(s["h"], (C, C))
    dent = smooth(0.85, 0.95, tn(40, 2, 631))
    v = gray_to(wg, 192, 26) - 0.12 * dent; a = np.clip(0.22 + 0.12 * tn(3, 3, 632) - 0.1 * dent, 0, 1)
    cells.append((v, a)); hs.append(0.7 * wh - 0.3 * dent)
    # 4 grip: diagonal leather wrap, 6 strips, stitched edges, darker in the gaps, worn shiny
    u = (xx + yy) * 6; f = u - np.floor(u)
    strip = np.sin(np.pi * f) ** 0.5; gap = smooth(0.06, 0.0, np.minimum(f, 1 - f))
    stitch = smooth(0.13, 0.1, np.abs(f - 0.12)) * (np.sin((xx - yy) * 80 * np.pi) > 0.3) + smooth(0.13, 0.1, np.abs(f - 0.88)) * (np.sin((xx - yy) * 80 * np.pi) > 0.3)
    grain = tn(60, 2, 641)
    v = gray_to(0.6 * strip + 0.25 * grain, 186, 26) - 0.35 * gap - 0.15 * stitch
    a = np.clip(0.2 + 0.2 * strip * tn(3, 3, 642) - 0.15 * gap, 0, 1)
    cells.append((v, a)); hs.append(0.7 * strip + 0.1 * grain - 0.4 * gap - 0.1 * stitch)
    # 5 gem: facets with bright edges and internal flaws
    g = np.random.default_rng(651); pts = g.uniform(0, 1, (16, 2)); d1 = np.full((C, C), 9.0, np.float32); d2 = d1.copy(); idx = np.zeros((C, C), np.int32)
    for i, (px, py) in enumerate(pts):
        d = np.sqrt(((xx - px + 0.5) % 1 - 0.5) ** 2 + ((yy - py + 0.5) % 1 - 0.5) ** 2); c = d < d1
        d2 = np.where(c, d1, np.minimum(d2, d)); idx = np.where(c, i, idx); d1 = np.minimum(d1, d)
    fb = g.uniform(0.6, 1, 16).astype(np.float32)[idx]; edge = smooth(0.012, 0.0, d2 - d1)
    flaw = smooth(0.9, 0.97, 1 - np.abs(tn(10, 3, 652) - 0.5) * 2)
    v = gray_to(fb + 0.5 * edge - 0.2 * flaw, 228, 16); a = np.clip(0.85 + 0.1 * edge - 0.2 * flaw, 0, 1)
    cells.append((v, a)); hs.append(fb * 0.4 + 0.3 * edge)
    atlas = np.zeros((1024, 1536, 4), np.float32); natl = np.zeros((1024, 1536, 3), np.float32)
    for k, ((v, a), h) in enumerate(zip(cells, hs)):
        i, j = k % 3, k // 3
        atlas[j * C:(j + 1) * C, i * C:(i + 1) * C] = np.dstack([v, v, v, a])
        R_ = C
        nn = normal_from_h(cv2.resize(h.astype(np.float32), (C, C)), 6 * 1024 / C)
        natl[j * C:(j + 1) * C, i * C:(i + 1) * C] = nn * 0.5 + 0.5
    save_rgba(f"{NEW}/hand/c.webp", atlas, 92); _webp(f"{NEW}/hand/n.webp", natl, 94)
    return f"{NEW}/hand"

# ---------------- sky and effects: keep the rendered shapes, change the mood ----------------
def sky():
    for i in range(6):
        a = load_rgba(f"{ORIG}/sky/cloud/{i}.webp"); h, w = a.shape[:2]
        rgb, al = a[..., :3], a[..., 3]
        l = lum(rgb ** 2.2)
        yy = np.linspace(0, 1, h, dtype=np.float32)[:, None] * np.ones((1, w), np.float32)
        # vertical position inside the cloud: undersides go dark slate, tops stay a cold pale grey
        top = np.argmax(al > 0.1, axis=0).astype(np.float32) / h; bot = (h - np.argmax(al[::-1] > 0.1, axis=0)).astype(np.float32) / h
        rel = np.clip((yy - top[None, :]) / np.maximum(bot - top, 0.05)[None, :], 0, 1)
        shade = 0.95 - 0.7 * rel ** 1.4
        cold = np.array([0.72, 0.76, 0.84], np.float32)
        out = (l * 1.15)[..., None] * shade[..., None] * cold
        out = np.clip(out, 0, 1) ** (1 / 2.2)
        save_rgba(f"{NEW}/sky/cloud/{i}.webp", np.dstack([out, np.clip(al * 1.08, 0, 1)]))
    m = load_rgba(f"{ORIG}/sky/moon.webp"); rgb = m[..., :3] ** 2.2; l = lum(rgb)
    l = np.clip((l - 0.08) * 1.25, 0, 1) ** 1.15
    out = l[..., None] * np.array([0.9, 0.92, 0.88], np.float32)
    save_rgba(f"{NEW}/sky/moon.webp", np.dstack([np.clip(out, 0, 1) ** (1 / 2.2), m[..., 3]]))
    return f"{NEW}/sky"

def fx():
    f = load_rgba(f"{ORIG}/fx/flame.webp"); rgb, al = f[..., :3] ** 2.2, f[..., 3]
    heat = lum(rgb) / max(lum(rgb).max(), 1e-3)
    ramp = np.dstack([np.clip(heat * 2.2, 0, 1), np.clip(heat * 1.25 - 0.15, 0, 1) ** 1.3, np.clip(heat * 1.3 - 0.55, 0, 1) ** 1.6])
    ramp = ramp * np.array([1.0, 0.75, 0.55], np.float32)
    save_rgba(f"{NEW}/fx/flame.webp", np.dstack([np.clip(ramp, 0, 1) ** (1 / 2.2), al]))
    for i in range(4):
        s = load_rgba(f"{ORIG}/fx/smoke/{i}.webp"); l = lum(s[..., :3] ** 2.2)
        out = (l * 0.55)[..., None] * np.array([0.95, 0.92, 0.88], np.float32)
        save_rgba(f"{NEW}/fx/smoke/{i}.webp", np.dstack([np.clip(out, 0, 1) ** (1 / 2.2), np.clip(s[..., 3] * 1.1, 0, 1)]))
    return f"{NEW}/fx"

def sun():
    """sun sprite, 512: a granulated disc with limb darkening, streaky corona rays, a wide warm glow.
    Same layout as the game's own gradient (disc to ~0.14 of the half-width, glow to the edge)."""
    n = 512; h = n / 2; yy, xx = np.mgrid[0:n, 0:n].astype(np.float32)
    r = np.sqrt((xx - h + 0.5) ** 2 + (yy - h + 0.5) ** 2) / h; th = np.arctan2(yy - h, xx - h)
    gran = tnoise(60, 3, n=n, seed=701); spots = smooth(0.82, 0.9, tnoise(10, 3, n=n, seed=702)) * 0.35
    R0 = 0.14
    mu = np.sqrt(np.clip(1 - (r / R0) ** 2, 0, 1)); limb = 0.55 + 0.45 * mu ** 0.6
    disc = smooth(R0 + 0.006, R0 - 0.006, r)
    dc = np.dstack([np.full_like(r, 1.0), 0.93 + 0.05 * mu, 0.78 + 0.18 * mu]) * (limb * (0.88 + 0.16 * gran) * (1 - spots))[..., None]
    rays = np.zeros_like(r); g = np.random.default_rng(703)
    for k in range(48):
        a = g.uniform(-np.pi, np.pi); w = g.uniform(0.01, 0.04); L = g.uniform(0.35, 0.8)
        da = np.angle(np.exp(1j * (th - a)))
        rays += np.exp(-(da / w) ** 2) * np.exp(-np.maximum(r - R0, 0) / (L * 0.4)) * g.uniform(0.3, 1)
    corona = np.clip(rays * 0.24, 0, 1) * smooth(R0 - 0.01, R0 + 0.02, r)
    glow = np.exp(-np.maximum(r - R0, 0) / 0.05) * 0.85 + np.exp(-np.maximum(r - R0, 0) / 0.22) * 0.4 + np.exp(-np.maximum(r - R0, 0) / 0.5) * 0.22
    glow = glow * smooth(1.0, 0.85, r) * (1 - disc)
    halo_c = np.array([1.0, 0.82, 0.55], np.float32)
    rgb = dc * disc[..., None] + halo_c * (glow + corona * 0.9)[..., None]
    a = np.clip(disc + glow * 0.9 + corona * 0.7, 0, 1)
    rgb = np.clip(rgb / np.maximum(a, 1e-3)[..., None], 0, 1)
    save_rgba(f"{NEW}/sky/sun.webp", np.dstack([rgb, a]), 92)
    return f"{NEW}/sky/sun.webp"

if __name__ == "__main__":
    for k in sys.argv[1:]: print(k, globals()[k]())
