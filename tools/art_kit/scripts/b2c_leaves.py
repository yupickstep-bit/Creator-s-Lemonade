"""Batch 2c: leaf, needle and grass card atlases for Godot, one per season (+ diseased), drawn leaf by leaf.
Atlas (2048 x 2048), four cells of 1024 x 1024:
  top-left: broadleaf cluster on a twig (oak / big oak / bushes)   top-right: pine needle spray
  bottom-left: small-leaf sprig (bushes, hedges, young trees)      bottom-right: grass and weed blades
Writes assets/textures/nature/leaves_<season>/ (high, medium WebP with alpha; low PNG) via godot_tex.write_set."""
import sys, math, numpy as np, cv2, cairocffi as cairo
sys.path.insert(0, "/home/claude/scripts")
import texlib as T
from godot_tex import write_set

C = 1024; N = 2 * C
SEASONS = {
 # base leaf colours (linear-ish rgb), spread, chance of a "turned" leaf and its colour, density, needle colour, grass colour, snow
 "summer":   dict(leaf=[(0.11, 0.2, 0.05), (0.16, 0.26, 0.07), (0.09, 0.16, 0.05)], turned=0.03, tc=(0.4, 0.32, 0.08), dens=1.0, needle=(0.06, 0.13, 0.06), grass=(0.16, 0.26, 0.07), snow=0, blossom=0),
 "spring":   dict(leaf=[(0.2, 0.36, 0.08), (0.26, 0.42, 0.1), (0.17, 0.3, 0.07)], turned=0.0, tc=(0.4, 0.32, 0.08), dens=0.8, needle=(0.1, 0.2, 0.07), grass=(0.22, 0.38, 0.08), snow=0, blossom=0.18),
 "autumn":   dict(leaf=[(0.55, 0.22, 0.03), (0.62, 0.38, 0.05), (0.42, 0.1, 0.03), (0.5, 0.45, 0.08)], turned=0.0, tc=(0.4, 0.32, 0.08), dens=0.75, needle=(0.07, 0.12, 0.05), grass=(0.42, 0.33, 0.12), snow=0, blossom=0),
 "winter":   dict(leaf=[(0.24, 0.16, 0.08)], turned=0.0, tc=(0.4, 0.32, 0.08), dens=0.06, needle=(0.05, 0.09, 0.05), grass=(0.34, 0.3, 0.2), snow=1, blossom=0),
 "diseased": dict(leaf=[(0.3, 0.3, 0.06), (0.22, 0.2, 0.05), (0.35, 0.24, 0.06)], turned=0.35, tc=(0.12, 0.08, 0.04), dens=0.55, needle=(0.22, 0.17, 0.06), grass=(0.3, 0.26, 0.1), snow=0, blossom=0, spots=1),
}

def leaf_path(ctx, L, W, lobes):
    """a leaf pointing up the +y axis from (0,0): lobed edge (oak) if lobes else smooth"""
    ctx.move_to(0, 0)
    pts = []
    n = 40
    for i in range(n + 1):
        t = i / n; w = W * math.sin(math.pi * t ** 0.8) * (1 - 0.15 * t)
        if lobes: w *= 0.72 + 0.28 * abs(math.sin(t * math.pi * lobes))
        pts.append((w, t * L))
    for x, y in pts: ctx.line_to(x, y)
    for x, y in reversed(pts): ctx.line_to(-x, y)
    ctx.close_path()

def draw(season, rng):
    S = SEASONS[season]
    col = np.zeros((N, N, 3), np.float32); alpha = np.zeros((N, N), np.float32); height = np.zeros((N, N), np.float32)
    surf = cairo.ImageSurface(cairo.FORMAT_ARGB32, N, N); ctx = cairo.Context(surf)
    hs = cairo.ImageSurface(cairo.FORMAT_ARGB32, N, N); hc = cairo.Context(hs)   # height: leaf body bright, edges dark
    def leafcol():
        c = np.array(S["leaf"][rng.integers(len(S["leaf"]))], np.float32) * rng.uniform(0.7, 1.2) * rng.uniform(0.93, 1.07, 3)
        if rng.random() < S["turned"]: c = np.array(S["tc"], np.float32) * rng.uniform(0.7, 1.2)
        return np.clip(c, 0, 1) ** (1 / 2.2)
    def put_leaf(x, y, ang, L, W, lobes, c):
        for cc, hh in ((ctx, None), (hc, 1)):
            cc.save(); cc.translate(x, y); cc.rotate(ang); leaf_path(cc, L, W, lobes)
            if hh is None:
                cc.set_source_rgb(*c); cc.fill_preserve(); cc.set_source_rgba(*(c * 0.6), 1); cc.set_line_width(1.2); cc.stroke()
                cc.move_to(0, 0); cc.line_to(0, L * 0.95); cc.set_source_rgba(*(np.clip(c * 1.25, 0, 1)), 0.45); cc.set_line_width(max(1, W * 0.06)); cc.stroke()
                for k in range(1, 6):   # veins
                    t = k / 6 * L; cc.move_to(0, t); cc.line_to(W * 0.55, t + L * 0.08); cc.move_to(0, t); cc.line_to(-W * 0.55, t + L * 0.08)
                cc.set_source_rgba(*(np.clip(c * 1.15, 0, 1)), 0.22); cc.set_line_width(max(0.8, W * 0.025)); cc.stroke()
                if S.get("spots") and rng.random() < 0.7:
                    for _ in range(rng.integers(2, 7)):
                        cc.arc(rng.uniform(-W * .4, W * .4), rng.uniform(L * .15, L * .85), rng.uniform(W * .05, W * .15), 0, 6.3)
                        cc.set_source_rgba(0.15, 0.09, 0.03, 0.85); cc.fill()
            else:
                g = cairo.LinearGradient(-W, 0, W, 0); g.add_color_stop_rgba(0, .3, .3, .3, 1); g.add_color_stop_rgba(.5, 1, 1, 1, 1); g.add_color_stop_rgba(1, .3, .3, .3, 1)
                cc.set_source(g); cc.fill()
            cc.restore()
    def twig(cc, pts, w, c):
        cc.move_to(*pts[0])
        for p in pts[1:]: cc.line_to(*p)
        cc.set_source_rgb(*c); cc.set_line_width(w); cc.set_line_cap(cairo.LINE_CAP_ROUND); cc.stroke()
    bark = (0.16, 0.11, 0.07)
    # ---- cell 1: broadleaf cluster (oak-like, lobed): side twigs, leaves along them, back ones darker ----
    ox, oy = 0, 0
    for cc in (ctx, hc): cc.save(); cc.rectangle(ox + 8, oy + 8, C - 16, C - 16); cc.clip()
    stem = [(ox + C * .5, oy + C * .98), (ox + C * .52, oy + C * .55), (ox + C * .48, oy + C * .12)]
    twig(ctx, stem, 11, bark); twig(hc, stem, 11, (.6, .6, .6))
    leaves = []
    for b in range(9):
        t = 0.12 + b * 0.09; y0 = oy + C * (0.92 - t * 0.85); s_ = 1 if b % 2 else -1; Lb = C * rng.uniform(0.32, 0.44)
        a0 = -math.pi / 2 + s_ * rng.uniform(0.9, 1.35)
        pts = [(ox + C * .5, y0)]
        for k in range(5): x, y = pts[-1]; pts.append((x + math.cos(a0) * Lb / 5, y + math.sin(a0) * Lb / 5 + k * 2))
        twig(ctx, pts, 5, bark); twig(hc, pts, 5, (.55, .55, .55))
        for (x, y) in pts[1:]:
            for _ in range(int(rng.integers(2, 5) * S["dens"] + 0.5)):
                leaves.append((x + rng.normal(0, 14), y + rng.normal(0, 14), a0 + math.pi / 2 + rng.normal(0, 0.7)))
    rng.shuffle(leaves)
    for i, (x, y, ang) in enumerate(leaves):
        L = rng.uniform(95, 150); c = leafcol() * (0.62 + 0.38 * i / max(1, len(leaves)))
        put_leaf(x, y, ang, L, L * 0.36, 3.5, np.clip(c, 0, 1))
    for cc in (ctx, hc): cc.restore()
    if S["blossom"]:
        for _ in range(int(60 * S["blossom"] * 5)):
            x, y = ox + C * .5 + rng.normal(0, C * .18), oy + C * rng.uniform(.1, .85)
            for k in range(5):
                a = k * 1.2566; ctx.arc(x + math.cos(a) * 9, y + math.sin(a) * 9, 8, 0, 6.3); ctx.set_source_rgb(0.98, 0.86, 0.9); ctx.fill()
                hc.arc(x + math.cos(a) * 9, y + math.sin(a) * 9, 8, 0, 6.3); hc.set_source_rgb(.9, .9, .9); hc.fill()
    # ---- cell 2: pine needle spray ----
    ox, oy = C, 0
    nc = np.clip(np.array(S["needle"], np.float32), 0, 1) ** (1 / 2.2)
    main = [(ox + C * .5, oy + C * .98), (ox + C * .5, oy + C * .04)]
    twig(ctx, main, 9, bark); twig(hc, main, 9, (.6, .6, .6))
    for side in range(16):
        t = (side + 0.5) / 16; y = oy + C * (0.93 - t * 0.85); s_ = 1 if side % 2 else -1; Lb = C * 0.42 * (1 - t * 0.55)
        bx = [(ox + C * .5, y)]
        for k in range(6): x_, y_ = bx[-1]; bx.append((x_ + s_ * Lb / 6, y_ - Lb / 6 * (0.3 - k * 0.12)))
        twig(ctx, bx, 4, bark); twig(hc, bx, 4, (.55, .55, .55))
        for k in range(40):
            u = k / 40; i0 = min(5, int(u * 6)); f = u * 6 - i0; px = bx[i0][0] + (bx[i0 + 1][0] - bx[i0][0]) * f; py = bx[i0][1] + (bx[i0 + 1][1] - bx[i0][1]) * f
            for d in (-1, 1):
                a = math.atan2(0.15, s_) + d * rng.uniform(0.9, 1.4) + 0.3; l = rng.uniform(40, 70) * (1 - u * 0.3)
                c = nc * rng.uniform(0.75, 1.2)
                if S["snow"] and rng.random() < 0.55: c = np.array([0.88, 0.9, 0.94])
                for cc, cl in ((ctx, c), (hc, (.85, .85, .85))):
                    cc.move_to(px, py); cc.line_to(px + math.cos(a) * l, py + math.sin(a) * l); cc.set_source_rgb(*np.clip(cl, 0, 1)); cc.set_line_width(3.2); cc.set_line_cap(cairo.LINE_CAP_ROUND); cc.stroke()
    # ---- cell 3: small-leaf sprig ----
    ox, oy = 0, C
    for b in range(5):
        a0 = -math.pi / 2 + (b - 2) * 0.3; pts = [(ox + C * .5, oy + C * .98)]
        for k in range(8): x, y = pts[-1]; pts.append((x + math.cos(a0) * 105 + rng.normal(0, 12), y + math.sin(a0) * 105))
        twig(ctx, pts, 5, bark); twig(hc, pts, 5, (.6, .6, .6))
        for (x, y) in pts[1:]:
            for _ in range(int(5 * S["dens"] + 0.5)):
                put_leaf(x + rng.normal(0, 10), y + rng.normal(0, 10), rng.uniform(0, 6.28), rng.uniform(45, 70), rng.uniform(18, 26), 0, leafcol())
    # ---- cell 4: grass and weed blades ----
    ox, oy = C, C
    gc = np.clip(np.array(S["grass"], np.float32), 0, 1) ** (1 / 2.2)
    for _ in range(140):
        x0 = ox + C * rng.uniform(0.15, 0.85); h = C * rng.uniform(0.45, 0.95); lean = rng.normal(0, 0.25) * h; w = rng.uniform(8, 16)
        c = np.clip(gc * rng.uniform(0.65, 1.25) * (np.array([1.5, 1.25, 0.8]) if rng.random() < 0.12 else 1), 0, 1)
        if S["snow"] and rng.random() < 0.3: c = np.array([0.8, 0.82, 0.86])
        for cc, cl in ((ctx, c), (hc, None)):
            cc.move_to(x0 - w / 2, oy + C); cc.curve_to(x0 - w / 2, oy + C - h * .5, x0 + lean * .6, oy + C - h * .8, x0 + lean, oy + C - h)
            cc.curve_to(x0 + lean * .6 + w * .2, oy + C - h * .8, x0 + w / 2, oy + C - h * .5, x0 + w / 2, oy + C); cc.close_path()
            if cl is None:
                g = cairo.LinearGradient(x0 - w / 2, 0, x0 + w / 2, 0); g.add_color_stop_rgba(0, .4, .4, .4, 1); g.add_color_stop_rgba(.5, 1, 1, 1, 1); g.add_color_stop_rgba(1, .4, .4, .4, 1); cc.set_source(g)
            else:
                g = cairo.LinearGradient(0, oy + C, 0, oy + C - h); g.add_color_stop_rgb(0, *(cl * 0.45)); g.add_color_stop_rgb(1, *np.clip(cl * 1.15, 0, 1)); cc.set_source(g)
            cc.fill()
    surf.flush(); hs.flush()
    a = np.ndarray((N, N, 4), np.uint8, surf.get_data()).astype(np.float32) / 255
    hb = np.ndarray((N, N, 4), np.uint8, hs.get_data()).astype(np.float32) / 255
    alpha = a[..., 3]; rgb = a[..., [2, 1, 0]] / np.maximum(alpha[..., None], 1e-3)
    h = hb[..., 2] * hb[..., 3]
    # fill transparent pixels with nearby colour so mipmaps do not darken the edges
    m = (alpha > 0.02).astype(np.uint8); fill = rgb.copy()
    for k in range(6):
        blurred = cv2.blur(fill * m[..., None], (9, 9)); cnt = cv2.blur(m.astype(np.float32), (9, 9))
        fill = np.where(m[..., None] > 0, fill, blurred / np.maximum(cnt[..., None], 1e-3)); m = (cnt > 0.01).astype(np.uint8) | m
    col_lin = np.clip(fill, 0, 1) ** 2.2
    nrm = T.normal_from_h(cv2.GaussianBlur(h, (0, 0), 1.2), 3)
    rough = np.full((N, N), 0.62, np.float32); ao = np.clip(0.55 + 0.45 * h, 0, 1)
    return col_lin, nrm, rough, ao, np.clip(alpha, 0, 1)

if __name__ == "__main__":
    for season in (sys.argv[1:] or SEASONS):
        rng = np.random.default_rng(7)
        col, nrm, rough, ao, alpha = draw(season, rng)
        write_set(f"nature/leaves_{season}", col, nrm, rough, ao, alpha=alpha, uv_metres=1,
                  notes=f"Leaf/needle/sprig/grass card atlas, {season}. Four 1024 cells: TL broadleaf, TR pine needles, BL small-leaf sprig, BR grass. Alpha scissor 0.5, two-sided.")
        print("done", season, flush=True)
