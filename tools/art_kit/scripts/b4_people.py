"""Batch 4: the 19 character surface tiles (chars.js t/*). Format, from the game's shader:
R = height (bump), G = roughness, B = colour variation (0.5 = unchanged, x2 multiplier), A = 1.
Each tile repeats every SURF[name].s metres, triplanar. 512 px (High); the game makes 256 for Full."""
import sys, math
sys.path.insert(0, "/home/claude/scripts")
from texlib import *
from PIL import Image
N = 512

def tn(scale, oct_=4, seed=0, gain=0.5): return tnoise(scale, oct_, n=N, seed=seed, gain=gain)
def wb(x, s): return blur(x, s)
def grid(): return np.mgrid[0:N, 0:N].astype(np.float32) / N

def vor(cells, seed, jitter=0.9):
    """periodic Voronoi: distance to nearest and second-nearest point, cell id"""
    g = np.random.default_rng(seed); yy, xx = grid()
    pts = []
    for j in range(cells):
        for i in range(cells):
            pts.append(((i + 0.5 + (g.random() - 0.5) * jitter) / cells, (j + 0.5 + (g.random() - 0.5) * jitter) / cells))
    d1 = np.full((N, N), 9.0, np.float32); d2 = np.full((N, N), 9.0, np.float32); idx = np.zeros((N, N), np.int32)
    for k, (px, py) in enumerate(pts):
        dx = (xx - px + 0.5) % 1 - 0.5; dy = (yy - py + 0.5) % 1 - 0.5; d = np.sqrt(dx * dx + dy * dy)
        c = d < d1; d2 = np.where(c, d1, np.minimum(d2, d)); idx = np.where(c, k, idx); d1 = np.minimum(d1, d)
    return d1 * cells, d2 * cells, idx

def ao_from(h, s=4, k=2.5): return np.clip(1 - np.maximum(wb(h, s) - h, 0) * k, 0, 1)

def out(name, h, rough, var):
    """var: multiplicative tone, 1 = unchanged -> B = var / 2"""
    img = np.dstack([norm01(h), np.clip(rough, 0, 1), np.clip(var * 0.5, 0, 1), np.ones_like(h)])
    p = f"{NEW}/chars/t/{name}.webp"; os.makedirs(os.path.dirname(p), exist_ok=True)
    Image.fromarray((img * 255 + 0.5).astype(np.uint8), "RGBA").save(p, "WEBP", quality=92, exact=True)
    return p

def weave_h(threads, seed, twill=False, gap=0.0, slub=0.25):
    yy, xx = grid()
    tx, ty = xx * threads, yy * threads; cx, cy = np.floor(tx), np.floor(ty); fx, fy = tx - cx, ty - cy
    g = np.random.default_rng(seed)
    jx = (1 + slub * (g.random(threads) - 0.5) * 2).astype(np.float32)[cx.astype(int) % threads]
    jy = (1 + slub * (g.random(threads) - 0.5) * 2).astype(np.float32)[cy.astype(int) % threads]
    prof = lambda f, j: np.clip(np.sin(np.pi * np.clip((f - gap / 2) / (1 - gap), 0, 1)), 0, 1) ** (0.7 / j)
    over = (((cx + cy) % 2) if not twill else (((cx - cy) % 4) < 2)).astype(np.float32)
    warp = prof(fx, jx) * (0.6 + 0.4 * np.cos(np.pi * (fy - 0.5)) * over + 0.0)
    weft = prof(fy, jy) * (0.6 + 0.4 * np.cos(np.pi * (fx - 0.5)) * (1 - over))
    h = np.where(over > 0.5, np.maximum(warp, weft * 0.7), np.maximum(weft, warp * 0.7))
    return h.astype(np.float32)

# ---------------- cloth ----------------
def linen():
    h = weave_h(96, 1, slub=0.35) * 0.8 + 0.2 * tn(8, 3, 2)
    dirt = tn(3, 4, 3)
    return out("linen", h, 0.86 + 0.08 * dirt, 0.86 + 0.2 * ao_from(h, 2) + 0.12 * (tn(30, 2, 4) - 0.5) - 0.14 * smooth(0.6, 0.85, dirt))

def twill():
    h = weave_h(56, 5, twill=True, slub=0.2) * 0.85 + 0.15 * tn(10, 3, 6)
    return out("twill", h, 0.82 + 0.1 * tn(4, 3, 7), 0.85 + 0.22 * ao_from(h, 2) - 0.1 * smooth(0.6, 0.85, tn(3, 4, 8)))

def wool():
    h = weave_h(36, 9, slub=0.45) * 0.65 + 0.35 * tn(60, 3, 10)            # coarse weave, felted fuzz
    pill = smooth(0.78, 0.9, tn(40, 2, 11)) * 0.4; h = h + pill
    return out("wool", h, 0.93 + 0.05 * tn(20, 2, 12), 0.82 + 0.25 * ao_from(h, 3) + 0.1 * (tn(5, 3, 13) - 0.5))

def burlap():
    h = weave_h(26, 14, gap=0.28, slub=0.5) + 0.25 * tn(80, 2, 15)
    holes = h < 0.08
    return out("burlap", h, 0.96 * np.ones_like(h), np.where(holes, 0.45, 0.85 + 0.25 * ao_from(h, 2)) - 0.1 * smooth(0.55, 0.85, tn(3, 4, 16)))

def gamb():
    """quilted gambeson: diamond cushions 4 across, stitched seams, fine weave"""
    yy, xx = grid(); k = 4
    u = (xx + yy) * k; v = (xx - yy) * k
    fu = u - np.floor(u); fv = v - np.floor(v)
    cush = (np.sin(np.pi * fu) * np.sin(np.pi * fv)) ** 0.5
    seam = np.minimum(np.minimum(fu, 1 - fu), np.minimum(fv, 1 - fv))
    stitch = smooth(0.012, 0.0, seam) * (np.sin((u + v) * 80) > 0)
    h = 0.75 * cush + 0.12 * weave_h(120, 17) - 0.1 * stitch
    dirt = tn(3, 4, 18)
    return out("gamb", h, 0.9 + 0.05 * dirt, 0.78 + 0.3 * ao_from(h, 6, 2) - 0.15 * smooth(0.55, 0.85, dirt) - 0.15 * stitch)

# ---------------- leather, hide, skin, bone ----------------
def leather_tile(name, seed, dark):
    d1, d2, _ = vor(34, seed)
    grain = smooth(0.0, 0.25, d2 - d1)                                  # pebbled grain, cell edges low
    creases = smooth(0.92, 0.99, 1 - np.abs(tn(6, 3, seed + 1) - 0.5) * 2) * 0.6
    scuff = smooth(0.62, 0.8, tn(4, 4, seed + 2))
    h = 0.4 * grain + 0.3 * tn(14, 3, seed + 3) - 0.5 * creases
    rough = 0.55 + 0.15 * (1 - grain) + 0.25 * scuff
    var = (0.95 - 0.1 * dark) + 0.12 * grain - 0.35 * creases + 0.18 * scuff - 0.15 * smooth(0.6, 0.9, tn(3, 4, seed + 4))
    return out(name, h, rough, var)

def leather(): return leather_tile("leather", 21, 0)
def dleather(): return leather_tile("dleather", 31, 1)

def hide():
    """thick creature hide: deep folds and bumps, scars"""
    folds = 1 - np.abs(tn(4, 4, 41) - 0.5) * 2
    d1, d2, _ = vor(14, 42); bumps = 1 - smooth(0, 0.6, d1)
    scar = smooth(0.95, 0.99, 1 - np.abs(tn(3, 2, 43) - 0.5) * 2)
    h = 0.5 * smooth(0.5, 1, folds) + 0.35 * bumps + 0.15 * tn(40, 3, 44) - 0.3 * scar
    return out("hide", h, 0.7 + 0.2 * tn(8, 3, 45), 0.8 + 0.3 * ao_from(h, 5, 2) + 0.2 * scar - 0.12 * smooth(0.55, 0.85, tn(3, 4, 46)))

def skin():
    """pores, fine criss-cross wrinkles, subtle blotches and veins (grim and weathered)"""
    d1, _, _ = vor(40, 51)
    pores = smooth(0.12, 0.0, d1)
    wr1 = smooth(0.9, 0.98, 1 - np.abs(tn(10, 3, 52) - 0.5) * 2); wr2 = smooth(0.9, 0.98, 1 - np.abs(tn(14, 3, 53) - 0.5) * 2)
    h = 0.6 - 0.35 * pores - 0.25 * (wr1 + wr2) + 0.15 * tn(30, 3, 54)
    blotch = tn(3, 4, 55); vein = smooth(0.94, 0.99, 1 - np.abs(tn(4, 3, 56) - 0.5) * 2)
    return out("skin", h, 0.5 + 0.15 * tn(6, 3, 57) + 0.15 * pores, 0.88 + 0.2 * (blotch - 0.5) - 0.12 * vein - 0.1 * pores)

def bone():
    """old bone: smooth with porous pits, hairline cracks, yellow-brown staining"""
    d1, _, _ = vor(26, 61); pits = smooth(0.1, 0.0, d1) * smooth(0.4, 0.7, tn(6, 3, 62))
    crack = smooth(0.985, 0.998, 1 - np.abs(tn(5, 3, 63) - 0.5) * 2) * 0.6
    h = 0.6 + 0.2 * tn(5, 4, 64) - 0.4 * pits - 0.4 * crack
    stain = tn(3, 4, 65)
    return out("bone", h, 0.55 + 0.25 * stain + 0.2 * pits, 0.95 - 0.25 * smooth(0.45, 0.85, stain) - 0.3 * crack - 0.25 * pits)

# ---------------- hair and fur ----------------
def strands(seed, density, length, width, clump_scale, wk=1.0):
    """streaks: white noise smeared along y (wrapped), bent sideways by a clump field"""
    g = np.random.default_rng(seed)
    w = g.random((N, N)).astype(np.float32)
    p = int(length * 3) + 2
    big = cv2.copyMakeBorder(w, p, p, 2, 2, cv2.BORDER_WRAP)
    sm = cv2.GaussianBlur(big, (0, 0), sigmaX=density, sigmaY=length)[p:-p, 2:-2]
    sm = norm01(sm)
    clump = tn(clump_scale, 3, seed + 1)
    warp = ((clump - 0.5) * 30 + (tn(clump_scale * 3, 2, seed + 2) - 0.5) * 8) * wk
    xi = ((np.arange(N)[None, :] + warp).astype(np.int32)) % N
    s_ = sm[np.arange(N)[:, None], xi]
    h = smooth(0.35, 0.8, s_) ** width
    return rot90(h), rot90(clump)          # strands run along x, like the originals

def hair():
    h, clump = strands(71, 0.7, 30, 1.0, 4, wk=0.45)
    return out("hair", h * 0.8 + 0.2 * clump, 0.5 + 0.2 * (1 - h), 0.72 + 0.4 * h + 0.15 * (clump - 0.5))

def fur():
    h, clump = strands(81, 1.0, 14, 0.8, 7)
    matted = smooth(0.6, 0.85, tn(4, 3, 82))
    return out("fur", h * 0.7 + 0.3 * clump + 0.2 * matted, 0.85 + 0.1 * matted, 0.7 + 0.45 * h * (1 - 0.4 * matted) + 0.12 * (clump - 0.5))

# ---------------- metal ----------------
def mail_tile(name, seed, rust):
    """riveted 4-in-1 mail: 8 rings across, rows offset by half a ring, each ring a raised torus that tilts"""
    yy, xx = grid(); k = 8
    h = np.zeros((N, N), np.float32); gaps = np.ones((N, N), np.float32)
    for row in range(k * 2):
        oy = (row + 0.5) / (k * 2); ox = (row % 2) * 0.5 / k
        for col in range(k):
            cx_ = (col + 0.5) / k + ox
            dx = (xx - cx_ + 0.5) % 1 - 0.5; dy = (yy - oy + 0.5) % 1 - 0.5
            r = np.sqrt(dx * dx + (dy * 1.35) ** 2) * k
            ring = np.clip(1 - ((r - 0.4) / 0.11) ** 2, 0, 1)
            tilt = 0.6 + 0.4 * (dy * k * 2 + 0.5)
            h = np.maximum(h, np.sqrt(ring) * np.clip(tilt, 0.2, 1))
    hole = h < 0.05
    rusty = smooth(0.5, 0.75, tn(4, 4, seed)) * rust
    rough = np.where(hole, 0.9, 0.32 + 0.15 * tn(20, 2, seed + 1) + 0.5 * rusty)
    var = np.where(hole, 0.2, 0.78 + 0.35 * h - 0.35 * rusty + 0.1 * (tn(6, 3, seed + 2) - 0.5))
    return out(name, h + 0.15 * rusty * tn(60, 2, seed + 3), rough, var)

def mail(): return mail_tile("mail", 91, 0.25)
def rmail(): return mail_tile("rmail", 101, 1.0)

def plate_tile(name, seed, rust, gilt):
    dents = tn(5, 3, seed); ham = tn(40, 2, seed + 1)
    yy, xx = grid(); g = np.random.default_rng(seed + 2); scr = np.zeros((N, N), np.float32)
    for i in range(70):
        a = g.uniform(0, np.pi); c0 = g.uniform(0, 1, 2); L = g.uniform(0.05, 0.3)
        dx, dy = np.cos(a), np.sin(a); px = (xx - c0[0] + 0.5) % 1 - 0.5; py = (yy - c0[1] + 0.5) % 1 - 0.5
        t = np.clip(px * dx + py * dy, -L / 2, L / 2); d = np.sqrt((px - t * dx) ** 2 + (py - t * dy) ** 2)
        scr = np.maximum(scr, smooth(0.0025, 0.0, d) * g.uniform(0.3, 1))
    pits = smooth(0.8, 0.92, tn(90, 1, seed + 3)) * rust
    rusty = smooth(0.45, 0.7, tn(3, 4, seed + 4) * 0.7 + tn(16, 3, seed + 5) * 0.3) * rust
    h = 0.5 + 0.25 * dents + 0.06 * ham - 0.15 * scr - 0.3 * pits + 0.1 * rusty * tn(50, 2, seed + 6)
    rough = 0.26 + 0.12 * ham + 0.25 * scr * 0 + 0.55 * rusty + 0.2 * pits
    var = 0.9 + 0.12 * (dents - 0.5) + 0.25 * scr - 0.45 * rusty - 0.2 * pits
    if gilt:   # engraved scrollwork, darker in the grooves, gold rubbed off on the high points
        sc = 1 - np.abs(np.sin((xx * 6 + 0.35 * np.sin(yy * 2 * np.pi * 3)) * 2 * np.pi) * np.sin((yy * 6 + 0.35 * np.sin(xx * 2 * np.pi * 3)) * 2 * np.pi))
        eng = smooth(0.93, 0.99, sc)
        h = h - 0.25 * eng; var = var - 0.35 * eng + 0.1 * smooth(0.6, 0.8, dents); rough = rough + 0.2 * eng
    return out(name, h, rough, var)

def plate(): return plate_tile("plate", 111, 0.15, False)
def rplate(): return plate_tile("rplate", 121, 1.0, False)
def gplate(): return plate_tile("gplate", 131, 0.05, True)

# ---------------- creature armour ----------------
def scales():
    """overlapping scales: 6 across, rows every half scale, each row drawn over the one above,
    so each scale shows a rounded lower edge with a keel and a shadowed rim"""
    yy, xx = grid(); k = 6; rows = 12
    h = np.zeros((N, N), np.float32); rim = np.zeros((N, N), np.float32)
    for row in range(rows + 1):
        oy = row / rows; ox = (row % 2) * 0.5 / k
        for col in range(k):
            cx_ = (col + 0.5) / k + ox
            dx = ((xx - cx_ + 0.5) % 1 - 0.5) * k; dy = ((yy - oy + 0.5) % 1 - 0.5) * k
            r = np.sqrt(dx * dx + dy * dy)
            inside = r < 0.6
            dome = (0.45 + 0.55 * np.clip((0.6 - dy) / 1.2, 0, 1)) * np.sqrt(np.clip(1 - (r / 0.6) ** 2, 0, 1)) * 0.8 + 0.15 * np.exp(-(dx / 0.05) ** 2)
            h = np.where(inside, dome, h); rim = np.where(inside, smooth(0.52, 0.6, r), rim)
    return out("scales", h + 0.06 * tn(60, 2, 141), 0.55 + 0.3 * (1 - h), 0.65 + 0.5 * h - 0.3 * rim)

def chitin():
    """segmented plates: wide bands with ridged seams, glossy, pitted"""
    yy, xx = grid(); k = 4
    fy = (yy * k + 0.15 * np.sin(xx * 2 * np.pi)) % 1
    band = np.sin(np.pi * fy) ** 0.4
    seam = smooth(0.06, 0.0, np.minimum(fy, 1 - fy))
    pits = smooth(0.84, 0.94, tn(70, 1, 151)) * 0.6
    h = 0.6 * band + 0.1 * tn(8, 3, 152) - 0.4 * seam - 0.2 * pits
    return out("chitin", h, 0.22 + 0.15 * tn(10, 3, 153) + 0.4 * seam + 0.2 * pits, 0.85 + 0.2 * band - 0.4 * seam - 0.15 * pits)

ALL = ["skin", "hair", "linen", "wool", "twill", "burlap", "gamb", "leather", "dleather", "mail", "rmail",
       "plate", "rplate", "gplate", "fur", "bone", "hide", "scales", "chitin"]

if __name__ == "__main__":
    for k in (sys.argv[1:] or ALL): print(k, globals()[k]())
