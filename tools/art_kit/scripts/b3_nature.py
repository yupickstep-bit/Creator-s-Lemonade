"""Batch 3: landscape (blender.js ground, rock, lawn, tuft, leaf) and nature.js (bark, cactus, crystal, water)."""
import sys, math
sys.path.insert(0, "/home/claude/scripts")
from texlib import *
from PIL import Image

def gray_to(x, mean, sd):
    """remap a grey detail map to the original's brightness, so the game's tints stay right"""
    z = (x - x.mean()) / (x.std() + 1e-6)
    return np.clip((mean + z * sd) / 255.0, 0, 1)

def srgb_to_lin(x): return np.clip(x, 0, 1) ** 2.2

def ground():
    a = ph("forest_ground_04"); b = ph("burned_ground_01")
    m = smooth(0.5, 0.7, tnoise(3, 4, seed=301))
    g = lum(a["col"]) ** (1 / 2.2) * (1 - m) + lum(b["col"]) ** (1 / 2.2) * m
    h = a["h"] * (1 - m) + b["h"] * m
    c = gray_to(g, 196, 22)
    col = srgb_to_lin(np.dstack([c] * 3))
    nrm = a["nrm"] * (1 - m[..., None]) + b["nrm"] * m[..., None]
    r = a["rough"] * (1 - m) + b["rough"] * m
    return write_world("ground", col, h, r, nstr=7, ndetail=nrm, dk=0.6, ao=a["ao"] * (1 - m) + b["ao"] * m)

def rock():
    a = ph("rock_face_04"); b = ph("lichen_rock")
    m = smooth(0.55, 0.75, tnoise(4, 4, seed=311))
    g = lum(a["col"]) ** (1 / 2.2) * (1 - m) + lum(b["col"]) ** (1 / 2.2) * m
    h = a["h"] * (1 - m) + b["h"] * m
    c = gray_to(g, 190, 26)
    col = srgb_to_lin(np.dstack([c] * 3))
    nrm = a["nrm"] * (1 - m[..., None]) + b["nrm"] * m[..., None]
    return write_world("rock", col, h, a["rough"], nstr=9, ndetail=nrm, dk=0.6, ao=a["ao"])

def lawn():
    a = ph("sparse_grass"); b = ph("withered_grass")
    m = smooth(0.55, 0.75, tnoise(7, 4, seed=321) * 0.6 + tnoise(20, 3, seed=322) * 0.4) * 0.55
    ca = grade(a["col"], sat=1.1, dark=0.9, tint=(0.78, 1.0, 0.62))
    cb = grade(b["col"], sat=0.55, dark=0.3, tint=(1.0, 0.95, 0.8))
    col = mix(ca, cb, m)
    col = col * ((58 / 255) ** 2.2 / np.mean(lum(col))) * 1.6
    h = a["h"] * (1 - m) + b["h"] * m
    nrm = a["nrm"] * (1 - m[..., None]) + b["nrm"] * m[..., None]
    return write_world("lawn", col, h, a["rough"] * (1 - m) + b["rough"] * m, nstr=6, ndetail=nrm, dk=0.6)

# ---------------- drawn with cairo ----------------
def _cairo(n):
    import cairocffi as cairo
    s = cairo.ImageSurface(cairo.FORMAT_ARGB32, n, n); return cairo, s, cairo.Context(s)

def _arr(s, n):
    a = np.frombuffer(s.get_data(), np.uint8).reshape(n, n, 4).astype(np.float32) / 255
    al = a[..., 3:4]; rgb = np.where(al > 0, a[..., [2, 1, 0]] / np.maximum(al, 1e-6), 0)   # un-premultiply
    return rgb, al[..., 0]

def tuft():
    """grass tuft cutout: tapered curved blades, dark olive to dead straw, darker at the base"""
    n = R; cairo, s, cx = _cairo(n); g = np.random.default_rng(331)
    for i in range(150):
        x0 = g.uniform(0.02, 0.98) * n; hgt = g.uniform(0.35, 0.92) * n; w = g.uniform(5, 13)
        lean = g.normal(0, 0.18) * hgt; dead = g.random() < 0.3
        base = np.array([0.10, 0.12, 0.04]) if not dead else np.array([0.22, 0.18, 0.09])
        tip = np.array([0.24, 0.27, 0.10]) if not dead else np.array([0.42, 0.35, 0.2])
        k = g.uniform(1.4, 2.0); base *= k; tip *= k
        x1 = x0 + lean; y1 = n - hgt; mx = x0 + lean * 0.3; my = n - hgt * 0.55
        grad = cairo.LinearGradient(0, n, 0, y1)
        grad.add_color_stop_rgb(0, *(base * 0.5)); grad.add_color_stop_rgb(1, *tip)
        cx.set_source(grad)
        cx.move_to(x0 - w, n); cx.curve_to(mx - w * 0.7, my, x1 - w * 0.15, y1 + hgt * 0.2, x1, y1)
        cx.curve_to(x1 + w * 0.15, y1 + hgt * 0.2, mx + w * 0.7, my, x0 + w, n); cx.close_path(); cx.fill()
        cx.set_source_rgba(1, 1, 0.8, 0.06); cx.set_line_width(1.2)
        cx.move_to(x0, n); cx.curve_to(mx, my, x1, y1 + hgt * 0.2, x1, y1); cx.stroke()
    rgb, al = _arr(s, n)
    col = srgb_to_lin(rgb)
    h = blur(al, 2) * (0.5 + 0.5 * np.linspace(0, 1, n, dtype=np.float32)[::-1, None])
    return write_world("tuft", col, h, np.full((n, n), 0.75, np.float32), nstr=6, alpha=al)

def leaf():
    """grey leaf canopy (tinted by the trees' own colours): layered oak and ragged leaves, dark gaps"""
    n = R; cairo, s, cx = _cairo(n); g = np.random.default_rng(341)
    cx.set_source_rgb(0.16, 0.16, 0.16); cx.paint()
    def one(x, y, sz, ang, v):
        cx.save(); cx.translate(x, y); cx.rotate(ang); cx.scale(sz, sz)
        cx.move_to(0, -1)
        lobes = g.integers(2, 4)
        for i in range(lobes):                          # wavy oak-like edge, right side
            t0 = -1 + 2 * i / lobes; t1 = -1 + 2 * (i + 1) / lobes; wdt = 0.45 * math.sin(math.pi * (i + 0.5) / lobes) + 0.05
            cx.curve_to(wdt * 1.3, t0 + 0.1, wdt * 1.2, t1 - 0.2, wdt * 0.6, t1)
        for i in reversed(range(lobes)):
            t0 = -1 + 2 * i / lobes; t1 = -1 + 2 * (i + 1) / lobes; wdt = 0.45 * math.sin(math.pi * (i + 0.5) / lobes) + 0.05
            cx.curve_to(-wdt * 1.2, t1 - 0.2, -wdt * 1.3, t0 + 0.1, -wdt * 0.6 if i else 0, t0)
        cx.close_path()
        grad = cairo.LinearGradient(-0.5, -1, 0.5, 1)
        grad.add_color_stop_rgb(0, v * 1.15, v * 1.15, v * 1.15); grad.add_color_stop_rgb(1, v * 0.75, v * 0.75, v * 0.75)
        cx.set_source(grad); cx.fill_preserve()
        cx.set_source_rgba(0, 0, 0, 0.6); cx.set_line_width(0.06); cx.stroke()
        cx.set_source_rgba(0, 0, 0, 0.3); cx.set_line_width(0.035); cx.move_to(0, 1); cx.line_to(0, -0.9); cx.stroke()
        cx.restore()
    for layer in range(2):
        for i in range(170):
            x, y = g.uniform(0, n), g.uniform(0, n); sz = g.uniform(48, 84); ang = g.uniform(0, 6.283)
            v = g.uniform(0.55, 1.0) * (0.8 + 0.15 * layer)
            for dx in (-n, 0, n):          # draw wrapped copies so the canopy tiles
                for dy in (-n, 0, n):
                    if -60 < x + dx < n + 60 and -60 < y + dy < n + 60: one(x + dx, y + dy, sz, ang, v)
    rgb, al = _arr(s, n)
    gr = rgb.mean(2)
    c = gray_to(gr, 185, 40)
    h = blur(gr, 1.5)
    return write_world("leaf", srgb_to_lin(np.dstack([c] * 3)), h, np.full((n, n), 0.7, np.float32), nstr=8)

# ---------------- nature.js: c, n, l at 1024 ----------------
def write_nature(key, c_srgb, h, l_srgb, nstr):
    d = f"{NEW}/nature/{key}"
    write_world  # (same helpers)
    from texlib import _webp
    _webp(f"{d}/c.webp", np.clip(c_srgb, 0, 1), 90)
    _webp(f"{d}/n.webp", normal_from_h(h, nstr) * 0.5 + 0.5, 95)
    _webp(f"{d}/l.webp", np.clip(l_srgb, 0, 1), 90)
    return d

def baked_light(h, albedo, k=6.0, ao=None, sun=(-0.5, 0.6, 0.62)):
    """the trees use only the l map (no normal map), so bake the relief into it: a soft top-left sun plus occlusion"""
    nn = normal_from_h(h, k)
    sv = np.array(sun, np.float32); sv /= np.linalg.norm(sv)
    lam = np.clip(nn @ sv, 0, 1)
    occ = np.clip(1 - np.maximum(blur(h, 6) - h, 0) * 3, 0.35, 1)
    if ao is not None: occ = occ * (0.5 + 0.5 * ao)
    f = (0.35 + 0.85 * lam) * occ
    return albedo * (f[..., None] if np.ndim(albedo) == 3 else f)

def bark():
    """oak bark: deep vertical furrows between corky plates, lichen flecks. Relief baked into l."""
    s = ph("jolcham_oak_bark_01")
    g = lum(s["col"]) ** (1 / 2.2)
    alb = gray_to(g, 120, 30)
    lit = baked_light(s["h"], alb, 9, s["ao"])
    l = gray_to(lit, 96, 42)
    return write_nature("bark", np.dstack([alb] * 3), s["h"], np.dstack([l] * 3), 9)

def cactus():
    """skin for the ribbed model: 10 ribs across u with crests at u = k/10 (where the model's ribs are),
    fine vertical striations, areoles with spine clusters along each crest, dust in the grooves"""
    n = R; yy, xx = np.mgrid[0:n, 0:n].astype(np.float32)
    ribs = 10; u = xx / n * ribs
    crest = 0.5 + 0.5 * np.cos(2 * np.pi * u)
    stri = tnoise(6, 2, seed=354); stri = cv2.resize(cv2.resize(tnoise(120, 2, seed=355), (n, 8)), (n, n), interpolation=cv2.INTER_CUBIC)
    det = tnoise(70, 3, seed=351)
    sp = np.zeros((n, n), np.float32); pad = np.zeros((n, n), np.float32); g = np.random.default_rng(352)
    rows = 9
    for r in range(ribs):
        for k in range(rows):
            cx_ = r / ribs * n; cy_ = ((k + 0.5 * (r % 2)) / rows * n) % n
            px = (xx - cx_ + n / 2) % n - n / 2; py = (yy - cy_ + n / 2) % n - n / 2
            d = np.sqrt(px ** 2 + py ** 2)
            pad = np.maximum(pad, smooth(11, 6, d))
            for a in g.uniform(0, 6.283, 7):
                ex, ey = math.cos(a), math.sin(a) * 1.4; L = g.uniform(16, 30); nrm_ = math.hypot(ex, ey); ex /= nrm_; ey /= nrm_
                t = np.clip(px * ex + py * ey, 0, L); dd = np.sqrt((px - t * ex) ** 2 + (py - t * ey) ** 2)
                sp = np.maximum(sp, smooth(1.5, 0.3, dd) * (t > 2) * (1 - t / L * 0.4))
    dust = (1 - crest) * 0.6 + 0.4 * tnoise(5, 3, seed=353)
    alb = gray_to(0.55 * crest + 0.25 * stri + 0.2 * det, 178, 26) * (1 - 0.2 * dust)
    alb = mix(alb, 0.75 * np.ones_like(alb), pad * 0.8)            # pale felted areoles
    alb = np.maximum(alb, sp * 0.95)                                 # pale spines
    h = 0.6 * crest + 0.08 * det + 0.1 * pad + 0.25 * sp
    l = baked_light(h, alb, 5)
    l = gray_to(l, 164, 34)
    return write_nature("cactus", np.dstack([alb] * 3), h, np.dstack([l] * 3), 8)

def crystal():
    """inner structure for the faceted spires: straight internal fracture planes, a bright core down each facet,
    cloudy veils. l = surface (tinted per spire in game), g = what glows from inside (brightest toward the tips)."""
    n = R; yy, xx = np.mgrid[0:n, 0:n].astype(np.float32) / n
    g = np.random.default_rng(362); frac = np.zeros((n, n), np.float32)
    for i in range(26):                       # straight fracture lines, wrapped so the tile repeats
        a_ = g.uniform(0, np.pi); c0 = g.uniform(0, 1, 2); w = g.uniform(0.0015, 0.004); L = g.uniform(0.15, 0.5)
        dx, dy = np.cos(a_), np.sin(a_)
        px = (xx - c0[0] + 0.5) % 1 - 0.5; py = (yy - c0[1] + 0.5) % 1 - 0.5
        t = np.clip(px * dx + py * dy, -L / 2, L / 2); d = np.sqrt((px - t * dx) ** 2 + (py - t * dy) ** 2)
        frac = np.maximum(frac, smooth(w * 2.5, w * 0.3, d) * g.uniform(0.4, 1))
    veil = tnoise(4, 4, seed=364)
    core = np.exp(-((((xx * 6) % 1) - 0.5) / 0.3) ** 2)
    l = 0.6 + 0.22 * core + 0.16 * veil + 0.25 * frac
    l = gray_to(l, 214, 24)
    up_ = np.clip(1 - yy, 0, 1)                # v runs up the spire (image top = tip)
    glow = np.clip(0.2 + 0.55 * core * (0.6 + 0.4 * veil) + 0.5 * up_ ** 2 + 0.7 * frac, 0, 1)
    d = write_nature("crystal", np.dstack([l] * 3), l, np.dstack([l] * 3), 10)
    from texlib import _webp
    _webp(f"{d}/g.webp", np.dstack([glow] * 3), 90)
    return d

def water():
    """8 looping frames, 256 px: murky dark-teal water. Ripples are directional waves whose phase
    advances a whole number of cycles over the loop, warped by tileable noise; crests catch light."""
    n = 256; F = 8; out = []
    yy, xx = np.mgrid[0:n, 0:n].astype(np.float32) / n
    warp = (tnoise(2, 2, n=n, seed=371) - 0.5) * 0.45; warp2 = (tnoise(3, 2, n=n, seed=372) - 0.5) * 0.35
    waves = [(4, 4, 1), (5, 3, 1), (3, 6, 2), (9, 7, 2), (-3, 5, 1)]      # (kx, ky, cycles per loop): integers keep it tiling
    murk = tnoise(4, 4, n=n, seed=373); scum = smooth(0.74, 0.86, tnoise(7, 3, n=n, seed=374))
    from texlib import _webp
    for f in range(F):
        t = f / F * 2 * math.pi
        h = np.zeros((n, n), np.float32)
        for i, (kx, ky, cyc) in enumerate(waves):
            ph_ = 2 * math.pi * (kx * xx + ky * yy) + (warp if i % 2 else warp2) * 2 * math.pi - cyc * t
            h += np.sin(ph_) / (1 + 0.35 * i)
        h = h / 2.4
        crest = smooth(0.35, 0.9, h) ** 1.3
        col = np.array([0.014, 0.042, 0.046], np.float32) * (0.75 + 0.5 * murk)[..., None]
        col = col * (0.8 + 0.25 * h)[..., None] + np.array([0.05, 0.085, 0.08], np.float32) * crest[..., None]
        col = mix(col, np.array([0.025, 0.03, 0.012], np.float32), scum * 0.35)
        p = f"{NEW}/nature/water/{f}.webp"; _webp(p, np.clip(col, 0, 1) ** (1 / 2.2), 92); out.append(p)
    return out

def needlecard():
    """a fir spray: a bending twig with side shoots, dense short needles on all of them"""
    n = 512; cairo, s_, cx = _cairo(n); g = np.random.default_rng(411); cx.set_line_cap(cairo.LINE_CAP_ROUND)
    def shoot(x0, y0, ang, L, depth):
        pts = []
        for i in range(24):
            t = i / 23; a = ang + 0.25 * math.sin(t * 2.5) * (1 if depth else 0.6)
            pts.append((x0 + math.cos(a) * L * t, y0 + math.sin(a) * L * t))
        cx.set_source_rgba(0.3, 0.25, 0.18, 1); cx.set_line_width(3.5 if depth == 0 else 2)
        cx.move_to(*pts[0]); [cx.line_to(*p_) for p_ in pts[1:]]; cx.stroke()
        for i in range(1, 24):
            px, py = pts[i]; t = i / 23
            for sd in (-1, 1):
                for k in range(3):
                    na = ang + sd * g.uniform(0.5, 1.25); nl = g.uniform(20, 32) * (1 - 0.35 * t)
                    v = g.uniform(0.55, 0.85); cx.set_source_rgba(0.5 * v, 0.62 * v, 0.52 * v, 1); cx.set_line_width(2.2)
                    cx.move_to(px, py); cx.line_to(px + math.cos(na) * nl, py + math.sin(na) * nl); cx.stroke()
        if depth == 0:
            for i in range(3, 22, 3):
                px, py = pts[i]; sd = -1 if (i // 3) % 2 else 1
                shoot(px, py, ang + sd * g.uniform(0.6, 0.9), L * 0.38 * (1 - i / 30), 1)
    shoot(n * 0.5, n * 0.97, -math.pi / 2, n * 0.9, 0)
    rgb, al = _arr(s_, n)
    return rgb, np.where(al > 0.5, 1.0, al)

def leafcard():
    """a cluster of individual leaves on a twig, cut out by alpha. Light grey-green so each tree's own colour tints it;
    a few leaves yellowed or browned. Midribs and side veins, darker toward the stem."""
    n = 512; cairo, s_, cx = _cairo(n); g = np.random.default_rng(401)
    cx.set_line_cap(cairo.LINE_CAP_ROUND)
    # twig
    cx.set_source_rgba(0.28, 0.22, 0.16, 1); cx.set_line_width(5); cx.move_to(n * 0.5, n * 0.98); cx.curve_to(n * 0.47, n * 0.7, n * 0.55, n * 0.45, n * 0.5, n * 0.18); cx.stroke()
    leaves = []
    for i in range(16):
        t = i / 15
        bx = n * (0.5 + 0.03 * math.sin(t * 6)); by = n * (0.95 - 0.78 * t)
        side = -1 if i % 2 else 1
        ang = -math.pi / 2 + side * g.uniform(0.5, 1.15) + g.normal(0, 0.1)
        L = g.uniform(120, 175) * (1 - 0.3 * t); W = L * g.uniform(0.4, 0.52)
        leaves.append((bx, by, ang, L, W))
    for (bx, by, ang, L, W) in leaves:
        dead = g.random() < 0.07
        v = g.uniform(0.75, 0.95)
        base = (0.62 * v, 0.68 * v, 0.5 * v) if not dead else (0.75 * v, 0.6 * v, 0.32 * v)
        cx.save(); cx.translate(bx, by); cx.rotate(ang)
        # stalk
        cx.set_source_rgba(0.3, 0.28, 0.18, 1); cx.set_line_width(2.5); cx.move_to(0, 0); cx.line_to(L * 0.12, 0); cx.stroke()
        cx.translate(L * 0.12, 0)
        cx.move_to(0, 0)
        cx.curve_to(L * 0.25, -W * 0.65, L * 0.7, -W * 0.55, L, 0)
        cx.curve_to(L * 0.7, W * 0.55, L * 0.25, W * 0.65, 0, 0)
        cx.close_path()
        grad = cairo.LinearGradient(0, 0, L, 0)
        grad.add_color_stop_rgb(0, base[0] * 0.7, base[1] * 0.7, base[2] * 0.7); grad.add_color_stop_rgb(1, *base)
        cx.set_source(grad); cx.fill_preserve()
        cx.set_source_rgba(0, 0, 0, 0.35); cx.set_line_width(1.2); cx.stroke()
        cx.set_source_rgba(1, 1, 0.9, 0.22); cx.set_line_width(1.6); cx.move_to(0, 0); cx.line_to(L * 0.95, 0); cx.stroke()
        cx.set_line_width(0.9)
        for k in range(1, 6):
            x0 = L * k / 6.5
            for sd in (-1, 1):
                cx.move_to(x0, 0); cx.line_to(x0 + L * 0.12, sd * W * 0.32 * (1 - k / 7)); 
            cx.stroke()
        cx.restore()
    rgb, al = _arr(s_, n)
    al = np.where(al > 0.5, 1.0, al)
    nrgb, nal = needlecard()
    rgb = np.concatenate([rgb, nrgb], 1); al = np.concatenate([al, nal], 1)    # atlas: leaves | needles
    from texlib import _webp
    d = f"{NEW}/nature/leafcard"
    _webp(f"{d}/c.webp", np.dstack([np.clip(rgb, 0, 1), al]), 92)
    return d

if __name__ == "__main__":
    for k in sys.argv[1:]: print(k, globals()[k]())
