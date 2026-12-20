"""World map as a dark atlas (task #50): the 2D art the map and the minimap wear.

Made here with numpy, scipy and Pillow only (no downloads, no copied art). Everything is drawn at 4x and
shrunk, so ink edges stay soft. Run:
    python3 tools/art_kit/scripts/map_atlas_art.py <out_dir> [<sheet.png>]
<out_dir> is normally assets/ui/map/. Writes:
    parchment_tile.png   512, tiles seamlessly: worn dark parchment, stains, fibres, grain
    map_frame.png        256 nine-patch (margin 40): dark leather band, iron edge, burnt inner lip, corner plates
    minimap_frame.png    64 nine-patch (margin 11): brass-and-leather rim for the HUD minimap
    cartouche.png        512x112 title plaque: a dark scroll with inked borders and curled ends
    key_panel.png        128 nine-patch (margin 20): the legend's inked parchment panel
    compass.png          96, an inked compass rose with N
    sym_<id>_16.png / sym_<id>_24.png  small inked map symbols. Their fill is light parchment and their lines
                         near-black ink, so the game can tint a symbol with modulate and the ink stays dark.
"""
import math, os, sys
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
from scipy import ndimage

OUT = sys.argv[1] if len(sys.argv) > 1 else "assets/ui/map"
SHEET = sys.argv[2] if len(sys.argv) > 2 else ""
os.makedirs(OUT, exist_ok=True)
INK = (28, 19, 11)
FILL = (238, 226, 198)
HALO = (214, 196, 156)


def save(img, name):
    img.save(os.path.join(OUT, name))
    print("wrote", name, img.size)


def wrap_noise(n, sigma, seed):
    """seamless noise: blur white noise with wrap-around edges, then normalise to 0..1"""
    r = np.random.default_rng(seed).random((n, n))
    a = ndimage.gaussian_filter(r, sigma, mode="wrap")
    return (a - a.min()) / max(1e-6, a.max() - a.min())


# ------------------------------------------------------------------ parchment

def parchment(n=512, seed=11, tone=(112, 92, 64)):
    f = 0.42 * wrap_noise(n, 48, seed) + 0.3 * wrap_noise(n, 16, seed + 1) + 0.18 * wrap_noise(n, 5, seed + 2) + 0.1 * wrap_noise(n, 1.2, seed + 3)
    base = np.array(tone, np.float32)[None, None, :] * (0.78 + 0.42 * f[..., None])
    rng = np.random.default_rng(seed + 9)
    # stains: soft rings and blots that wrap
    stain = np.zeros((n, n), np.float32)
    yy, xx = np.mgrid[0:n, 0:n]
    for i in range(9):
        cx, cy, r = rng.random() * n, rng.random() * n, 20 + rng.random() * 70
        dx = np.minimum(abs(xx - cx), n - abs(xx - cx)); dy = np.minimum(abs(yy - cy), n - abs(yy - cy))
        d = np.sqrt(dx * dx + dy * dy) / r
        wob = 0.12 * (wrap_noise(n, 6, seed + 20 + i) - 0.5)
        d = d + wob
        blot = np.clip(1.0 - d, 0, 1) ** 1.6 * 0.35
        ring = np.exp(-((d - 1.0) / 0.05) ** 2) * 0.45      # tide line of a dried spill
        stain += blot + ring * (rng.random() > 0.35)
    base *= (1.0 - 0.28 * np.clip(stain, 0, 1.2))[..., None]
    # fibres: short faint dark and light strokes
    fib = Image.new("L", (n * 2, n * 2), 128); d = ImageDraw.Draw(fib)
    for i in range(900):
        x, y = rng.random() * n * 2, rng.random() * n * 2; a = rng.random() * math.pi; L = 6 + rng.random() * 26
        v = 128 + int((rng.random() - 0.5) * 70)
        d.line([(x, y), (x + math.cos(a) * L, y + math.sin(a) * L)], fill=v, width=1)
    fib = np.asarray(fib.resize((n, n), Image.LANCZOS), np.float32) / 128.0
    base *= (0.85 + 0.15 * fib)[..., None]
    grain = np.random.default_rng(seed + 5).normal(0, 4.0, (n, n, 1))
    base = np.clip(base + grain, 0, 255).astype(np.uint8)
    return Image.fromarray(base, "RGB")


# ------------------------------------------------------------------ frames

def leather(w, h, seed, tone=(46, 32, 22)):
    n = max(w, h)
    f = 0.6 * wrap_noise(n, 3, seed) + 0.4 * wrap_noise(n, 12, seed + 1)
    a = np.array(tone, np.float32)[None, None, :] * (0.7 + 0.6 * f[:h, :w, None])
    pores = np.random.default_rng(seed + 2).random((h, w)) > 0.985
    a[pores] *= 0.6
    return a


def map_frame(S=256, M=40, K=4):
    W = S * K; m = M * K
    a = leather(W, W, 31)
    yy, xx = np.mgrid[0:W, 0:W]
    edge = np.minimum(np.minimum(xx, yy), np.minimum(W - 1 - xx, W - 1 - yy)).astype(np.float32)
    alpha = np.where(edge < m, 255, 0).astype(np.float32)
    # iron rim on the outside, a stitched seam, a burnt inner lip that fades onto the map
    iron = (edge < 3.2 * K)
    a[iron] = a[iron] * 0.35 + np.array([70, 66, 62]) * 0.65
    a[(edge > 3.2 * K) & (edge < 4.6 * K)] *= 0.35
    seam = (abs(edge - 12 * K) < 0.6 * K) & (((xx + yy) // (5 * K)) % 2 == 0)
    a[seam] = a[seam] * 0.4 + np.array([150, 120, 80]) * 0.6
    lip = (edge >= m - 10 * K) & (edge < m)
    t = ((edge - (m - 10 * K)) / (10 * K))[lip]
    a[lip] *= (1.0 - 0.75 * t)[:, None]
    soot = np.clip(1.0 - (edge - (m - 10 * K)) / (10 * K), 0, 1)
    # inner transparent edge is ragged (burnt)
    rag = (wrap_noise(W, 2.5 * K, 33)[:W, :W] - 0.5) * 6 * K
    alpha = np.where(edge < m + rag * 0.5 - 2 * K, 255, 0).astype(np.float32)
    burn = (edge > m - 6 * K) & (alpha > 0)
    a[burn] *= 0.45
    # corner plates with rivets
    im = Image.fromarray(np.dstack([np.clip(a, 0, 255), alpha]).astype(np.uint8), "RGBA")
    d = ImageDraw.Draw(im)
    for cx, cy in ((0, 0), (W, 0), (0, W), (W, W)):
        sx = 1 if cx == 0 else -1; sy = 1 if cy == 0 else -1
        pts = [(cx, cy), (cx + sx * 36 * K, cy), (cx + sx * 36 * K, cy + sy * 10 * K), (cx + sx * 10 * K, cy + sy * 36 * K), (cx, cy + sy * 36 * K)]
        d.polygon(pts, fill=(58, 54, 50, 255), outline=(18, 16, 14, 255))
        for rx, ry in ((14, 7), (7, 14), (22, 7), (7, 22)):
            x, y = cx + sx * rx * K, cy + sy * ry * K; r = 2.2 * K
            d.ellipse([x - r, y - r, x + r, y + r], fill=(118, 110, 98, 255), outline=(14, 12, 10, 255))
    _ = soot
    return im.resize((S, S), Image.LANCZOS)


def minimap_frame(S=64, M=11, K=8):
    W = S * K; m = M * K
    a = leather(W, W, 41, (40, 28, 18))
    yy, xx = np.mgrid[0:W, 0:W]
    edge = np.minimum(np.minimum(xx, yy), np.minimum(W - 1 - xx, W - 1 - yy)).astype(np.float32)
    brass = (edge > 2 * K) & (edge < 7 * K)
    shade = 0.75 + 0.35 * np.sin((edge - 2 * K) / (5 * K) * math.pi)
    a[brass] = (np.array([150, 112, 58], np.float32)[None, :] * shade[brass][:, None])
    a[edge <= 2 * K] = [20, 14, 9]
    a[(edge >= 7 * K) & (edge < 8 * K)] = [16, 11, 7]
    inner = (edge >= m - 3 * K) & (edge < m)
    a[inner] = [24, 17, 10]
    alpha = np.where(edge < m, 255, 0).astype(np.uint8)
    im = Image.fromarray(np.dstack([np.clip(a, 0, 255).astype(np.uint8), alpha]), "RGBA")
    d = ImageDraw.Draw(im)
    for cx, cy in ((m * 0.55, m * 0.55), (W - m * 0.55, m * 0.55), (m * 0.55, W - m * 0.55), (W - m * 0.55, W - m * 0.55)):
        r = 3.2 * K
        d.ellipse([cx - r, cy - r, cx + r, cy + r], fill=(176, 138, 72, 255), outline=(20, 14, 8, 255), width=K)
    return im.resize((S, S), Image.LANCZOS)


def ink_border(d, box, K, w=1.6):
    x0, y0, x1, y1 = box
    d.rectangle(box, outline=INK + (255,), width=int(w * K))
    g = 4 * K
    d.rectangle((x0 + g, y0 + g, x1 - g, y1 - g), outline=INK + (200,), width=max(1, int(0.7 * K)))


def key_panel(S=128, M=20, K=4):
    W = S * K
    p = np.asarray(parchment(W, 51, (150, 126, 88)), np.float32)
    yy, xx = np.mgrid[0:W, 0:W]
    edge = np.minimum(np.minimum(xx, yy), np.minimum(W - 1 - xx, W - 1 - yy)).astype(np.float32)
    p *= (0.55 + 0.45 * np.clip(edge / (M * K), 0, 1))[..., None]
    im = Image.fromarray(np.dstack([np.clip(p, 0, 255).astype(np.uint8), np.full((W, W), 236, np.uint8)]), "RGBA")
    d = ImageDraw.Draw(im)
    ink_border(d, (5 * K, 5 * K, W - 5 * K, W - 5 * K), K)
    return im.resize((S, S), Image.LANCZOS)


def cartouche(w=512, h=112, K=4):
    W, H = w * K, h * K
    p = np.asarray(parchment(max(W, H), 61, (150, 126, 88)), np.float32)[:H, :W]
    im = Image.fromarray(np.clip(p, 0, 255).astype(np.uint8), "RGB").convert("RGBA")
    mask = Image.new("L", (W, H), 0); dm = ImageDraw.Draw(mask)
    c = 34 * K
    dm.rounded_rectangle((c, 10 * K, W - c, H - 10 * K), radius=10 * K, fill=255)
    for sx in (0, 1):   # rolled ends of the scroll
        x = c if sx == 0 else W - c
        dm.ellipse((x - 26 * K, 8 * K, x + 26 * K, H - 8 * K), fill=255)
    im.putalpha(mask)
    a = np.asarray(im, np.float32)
    yy, xx = np.mgrid[0:H, 0:W]
    for sx in (0, 1):
        x = c if sx == 0 else W - c
        dd = np.clip(1.0 - abs(xx - x) / (26 * K), 0, 1)
        roll = 0.55 + 0.45 * np.cos(np.clip((xx - x) / (26 * K), -1, 1) * math.pi * 1.5) ** 2
        a[..., :3] *= np.where(dd > 0, roll, 1.0)[..., None]
    mid = np.clip(1.0 - abs(yy - H / 2) / (H / 2), 0, 1)
    a[..., :3] *= (0.62 + 0.38 * mid)[..., None]
    im = Image.fromarray(np.clip(a, 0, 255).astype(np.uint8), "RGBA")
    d = ImageDraw.Draw(im)
    d.rounded_rectangle((c + 8 * K, 18 * K, W - c - 8 * K, H - 18 * K), radius=6 * K, outline=INK + (230,), width=int(1.6 * K))
    d.rounded_rectangle((c + 13 * K, 23 * K, W - c - 13 * K, H - 23 * K), radius=4 * K, outline=INK + (150,), width=int(0.8 * K))
    for sx in (0, 1):
        x = c if sx == 0 else W - c
        for k in range(3):
            r = (22 - k * 7) * K
            d.arc((x - r * 0.6, H / 2 - r, x + r * 0.6, H / 2 + r), 0, 360, fill=INK + (170,), width=int(1.0 * K))
    return im.resize((w, h), Image.LANCZOS)


def compass(S=96, K=4):
    W = S * K; c = W / 2
    im = Image.new("RGBA", (W, W), (0, 0, 0, 0)); d = ImageDraw.Draw(im)
    R = W * 0.44
    d.ellipse((c - R, c - R, c + R, c + R), fill=HALO + (150,), outline=INK + (255,), width=int(1.6 * K))
    d.ellipse((c - R * 0.82, c - R * 0.82, c + R * 0.82, c + R * 0.82), outline=INK + (180,), width=int(0.8 * K))
    for i in range(32):
        a = i / 32 * math.tau; r0 = R * (0.82 if i % 4 else 0.74)
        d.line([(c + math.cos(a) * r0, c + math.sin(a) * r0), (c + math.cos(a) * R, c + math.sin(a) * R)], fill=INK + (220,), width=max(1, int(0.8 * K)))
    for i in range(8):
        a = i / 8 * math.tau - math.pi / 2; L = R * (0.92 if i % 2 == 0 else 0.55); w = R * 0.14
        tip = (c + math.cos(a) * L, c + math.sin(a) * L)
        l = (c + math.cos(a - math.pi / 2) * w, c + math.sin(a - math.pi / 2) * w)
        r = (c + math.cos(a + math.pi / 2) * w, c + math.sin(a + math.pi / 2) * w)
        north = i == 0
        d.polygon([tip, l, (c, c)], fill=((150, 30, 22, 255) if north else INK + (255,)))
        d.polygon([tip, r, (c, c)], fill=(FILL + (255,)), outline=INK + (255,))
    d.ellipse((c - 3 * K, c - 3 * K, c + 3 * K, c + 3 * K), fill=INK + (255,))
    # an inked N above the north point
    nx, ny, nh = c, c - R * 1.02, R * 0.0
    _ = (nx, ny, nh)
    return im.resize((S, S), Image.LANCZOS)


# ------------------------------------------------------------------ symbols
# drawn on a 96 px canvas (unit u = 96/24 = 4 at the 24 px size), shrunk to 24 and 16 px

def _sym_canvas():
    W = 96
    return Image.new("RGBA", (W, W), (0, 0, 0, 0)), W


def _halo(im, r=5):
    a = im.split()[3]
    h = a.filter(ImageFilter.MaxFilter(2 * (r // 2) + 1)).filter(ImageFilter.GaussianBlur(2))
    base = Image.new("RGBA", im.size, HALO + (0,))
    base.putalpha(h.point(lambda v: int(v * 0.55)))
    return Image.alpha_composite(base, im)


def sym(id_):
    im, W = _sym_canvas(); d = ImageDraw.Draw(im); c = W / 2
    L = 5      # ink line width on the 96 canvas
    ink = INK + (255,); fill = FILL + (255,)
    if id_ == "kingdom":       # a crowned keep
        d.rectangle((26, 40, 70, 84), fill=fill, outline=ink, width=L)
        for x in (26, 41, 56):
            d.rectangle((x, 30, x + 14, 42), fill=fill, outline=ink, width=L)
        d.rectangle((42, 60, 54, 84), fill=ink)
        d.polygon([(30, 22), (36, 8), (42, 18), (48, 4), (54, 18), (60, 8), (66, 22)], fill=fill, outline=ink, width=4)
    elif id_ == "town":        # three houses
        for x0, y0, s in ((10, 46, 26), (38, 36, 30), (66, 48, 22)):
            d.polygon([(x0, y0 + s * 0.45), (x0 + s / 2, y0), (x0 + s, y0 + s * 0.45)], fill=ink)
            d.rectangle((x0 + 3, y0 + s * 0.45, x0 + s - 3, y0 + s * 1.2), fill=fill, outline=ink, width=4)
    elif id_ == "cave":        # a dark mouth in a hill
        d.chord((10, 26, 86, 110), 180, 360, fill=fill, outline=ink, width=L)
        d.chord((32, 50, 64, 100), 180, 360, fill=ink)
    elif id_ == "ruin":        # broken columns
        for x, h in ((20, 46), (42, 30), (64, 52)):
            d.rectangle((x, 84 - h, x + 12, 84), fill=fill, outline=ink, width=4)
            d.polygon([(x - 2, 84 - h), (x + 6, 84 - h - 6), (x + 14, 84 - h + 3)], fill=ink)
        d.line([(12, 86), (84, 86)], fill=ink, width=L)
    elif id_ == "warcamp":     # crossed blades over a tent
        d.polygon([(18, 84), (48, 40), (78, 84)], fill=fill, outline=ink, width=L)
        d.line([(16, 16), (78, 72)], fill=ink, width=7); d.line([(80, 16), (18, 72)], fill=ink, width=7)
        d.line([(14, 26), (26, 14)], fill=ink, width=6); d.line([(82, 26), (70, 14)], fill=ink, width=6)
    elif id_ == "lair":        # a skull
        d.ellipse((20, 14, 76, 66), fill=fill, outline=ink, width=L)
        d.rectangle((32, 56, 64, 80), fill=fill, outline=ink, width=L)
        d.ellipse((30, 32, 44, 48), fill=ink); d.ellipse((52, 32, 66, 48), fill=ink)
        d.polygon([(48, 50), (44, 58), (52, 58)], fill=ink)
        for x in (40, 48, 56): d.line([(x, 66), (x, 80)], fill=ink, width=3)
    elif id_ == "titan":       # a giant's footprint
        d.ellipse((28, 34, 70, 92), fill=fill, outline=ink, width=L)
        for i, (x, y, r) in enumerate(((26, 18, 8), (40, 10, 9), (54, 10, 9), (68, 18, 8))):
            d.ellipse((x - r, y - r, x + r, y + r), fill=fill, outline=ink, width=4)
    elif id_ in ("home", "home_own"):   # a house; yours is filled gold by the game's tint
        d.polygon([(12, 46), (48, 12), (84, 46)], fill=ink)
        d.rectangle((22, 44, 74, 86), fill=fill, outline=ink, width=L)
        d.rectangle((42, 60, 54, 86), fill=ink)
        if id_ == "home_own": d.rectangle((60, 16, 68, 34), fill=ink)
    elif id_ == "base":        # a palisade with a banner
        for x in range(18, 80, 12):
            d.polygon([(x, 88), (x, 46), (x + 5, 38), (x + 10, 46), (x + 10, 88)], fill=fill, outline=ink, width=3)
        d.line([(48, 40), (48, 6)], fill=ink, width=4)
        d.polygon([(50, 8), (76, 14), (50, 22)], fill=ink)
    elif id_ == "struct":      # a stone marker (tinted by its kind)
        d.polygon([(30, 86), (34, 26), (48, 12), (62, 26), (66, 86)], fill=fill, outline=ink, width=L)
        d.line([(40, 42), (56, 42)], fill=ink, width=3); d.line([(40, 56), (56, 56)], fill=ink, width=3)
    elif id_ == "waystone":    # a standing stone with a rune
        d.polygon([(32, 88), (30, 30), (40, 10), (58, 12), (66, 32), (64, 88)], fill=fill, outline=ink, width=L)
        d.line([(48, 26), (48, 70)], fill=ink, width=4); d.line([(48, 40), (38, 30)], fill=ink, width=4); d.line([(48, 50), (58, 40)], fill=ink, width=4)
        d.line([(20, 90), (76, 90)], fill=ink, width=L)
    elif id_ == "quest":       # an inked X with a seal
        d.ellipse((20, 20, 76, 76), fill=fill, outline=ink, width=L)
        d.line([(32, 32), (64, 64)], fill=(130, 24, 18, 255), width=9); d.line([(64, 32), (32, 64)], fill=(130, 24, 18, 255), width=9)
    elif id_ == "gate":        # a ring (the game tints it in the rank's colour)
        d.ellipse((12, 12, 84, 84), fill=(0, 0, 0, 0), outline=ink, width=14)
        d.ellipse((17, 17, 79, 79), fill=(0, 0, 0, 0), outline=fill, width=6)
    elif id_ == "dot":         # a plain inked point
        d.ellipse((24, 24, 72, 72), fill=fill, outline=ink, width=8)
    return _halo(im)


SYMS = ["kingdom", "town", "cave", "ruin", "warcamp", "lair", "titan", "home", "home_own", "base", "struct", "waystone", "quest", "gate", "dot"]


def main():
    made = {}
    made["parchment_tile.png"] = parchment(); save(made["parchment_tile.png"], "parchment_tile.png")
    made["map_frame.png"] = map_frame(); save(made["map_frame.png"], "map_frame.png")
    made["minimap_frame.png"] = minimap_frame(); save(made["minimap_frame.png"], "minimap_frame.png")
    made["key_panel.png"] = key_panel(); save(made["key_panel.png"], "key_panel.png")
    made["cartouche.png"] = cartouche(); save(made["cartouche.png"], "cartouche.png")
    made["compass.png"] = compass(); save(made["compass.png"], "compass.png")
    for s in SYMS:
        big = sym(s)
        for px in (16, 24):
            im = big.resize((px, px), Image.LANCZOS); save(im, "sym_%s_%d.png" % (s, px)); made["sym_%s_%d" % (s, px)] = im
    if SHEET:   # a contact sheet on the map's own parchment, to judge by eye
        sh = Image.new("RGB", (1100, 760), (20, 16, 12))
        pt = made["parchment_tile.png"]
        sh.paste(pt, (10, 10)); sh.paste(pt.resize((256, 256)), (530, 10))
        sh.paste(made["map_frame.png"], (800, 10), made["map_frame.png"])
        sh.paste(made["minimap_frame.png"], (800, 280), made["minimap_frame.png"])
        sh.paste(made["key_panel.png"], (940, 280), made["key_panel.png"])
        sh.paste(made["cartouche.png"], (10, 540), made["cartouche.png"])
        sh.paste(made["compass.png"], (540, 540), made["compass.png"])
        bg = pt.crop((0, 0, 460, 100)).resize((460, 100))
        sh.paste(bg, (530, 280))
        x = 540
        for s in SYMS:
            im = made["sym_%s_24" % s]; sh.paste(im, (x, 300), im)
            im2 = made["sym_%s_16" % s]; sh.paste(im2, (x + 4, 340), im2)
            big = im.resize((48, 48), Image.NEAREST); sh.paste(big, (x - 12 + 12, 380 - 8 + 8) if False else (x, 380), big) if x < 980 else None
            x += 28
        sh.save(SHEET); print("sheet", SHEET)


if __name__ == "__main__":
    main()
