"""Banners (aldmoor, dungeon) and the sign board, written to tex_new/deco/."""
import sys
sys.path.insert(0, "/home/claude/scripts")
from texlib import *
from PIL import Image

def periodic_noise(h, w, scale, seed, octaves=4):
    """noise for non-square images: crop a square periodic field"""
    n = max(h, w); f = tnoise(scale, octaves, n=n, seed=seed)
    return f[:h, :w]

def weave(h, w, threads=170, seed=0):
    """plain-weave relief: over-under threads with per-thread thickness noise"""
    g = np.random.default_rng(seed)
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    k = threads / w
    tx = xx * k; ty = yy * k
    cx = np.floor(tx); cy = np.floor(ty); fx = tx - cx; fy = ty - cy
    warp = np.sin(np.pi * fx) ** 0.6; weft = np.sin(np.pi * fy) ** 0.6
    over = ((cx + cy) % 2).astype(np.float32)
    jit_x = g.uniform(0.85, 1.15, int(w * k) + 2).astype(np.float32)[cx.astype(int)]
    jit_y = g.uniform(0.85, 1.15, int(h * k) + 2).astype(np.float32)[cy.astype(int)]
    return np.clip(over * warp * jit_x + (1 - over) * weft * jit_y, 0, 1)

def cloth_shade(h, w, seed, folds=5):
    """soft hanging folds: vertical waves, wider toward the bottom, plus noise"""
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    ph_ = np.random.default_rng(seed).uniform(0, 6.28, 3)
    u = xx / w; v = yy / h
    f = (np.sin(u * 6.283 * folds + ph_[0] + 0.8 * np.sin(v * 3 + ph_[1])) * (0.4 + 0.6 * v)
         + 0.4 * np.sin(u * 6.283 * folds * 2.3 + ph_[2]) * v)
    return 0.78 + 0.2 * f / 1.4

def fray_alpha(a, seed, amount=1.0, holes=0.0):
    """ragged edges and moth holes on a cloth alpha"""
    h, w = a.shape
    n1 = periodic_noise(h, w, 90, seed, 3); n2 = periodic_noise(h, w, 25, seed + 1, 3)
    edge_d = cv2.distanceTransform((a > 0.5).astype(np.uint8), cv2.DIST_L2, 5)
    rag = edge_d < (2 + 9 * amount * (n1 * 0.7 + n2 * 0.5))
    out = (a > 0.5) & ~(rag & (n1 > 0.55))
    if holes:
        hole = (periodic_noise(h, w, 30, seed + 2, 3) > 1 - 0.06 * holes) & (edge_d > 14)
        out &= ~hole
    return blur(out.astype(np.float32), 0.7)

def banner(name, cloth_c, emb_c, band_c, emb_sel, band_sel, holes, fray, seed):
    o = np.array(Image.open(f"{ORIG}/deco/{name}.webp").convert("RGBA")).astype(np.float32) / 255
    H, Wd = o.shape[0] * 2, o.shape[1] * 2
    oc = cv2.resize(o, (Wd, H), interpolation=cv2.INTER_CUBIC)
    rgb = oc[..., :3]; a = cv2.resize(o[..., 3], (Wd, H), interpolation=cv2.INTER_LINEAR)
    hsv = cv2.cvtColor((rgb * 255).astype(np.uint8), cv2.COLOR_RGB2HSV).astype(np.float32)
    yy, xx = np.mgrid[0:H, 0:Wd]
    top = (yy < H * 0.047).astype(np.float32)                     # the hanging rod / sleeve
    band = band_sel(rgb, hsv, xx, yy, Wd, H).astype(np.float32) * (1 - top)
    emb = emb_sel(rgb, hsv, xx, yy, Wd, H).astype(np.float32) * (1 - top) * (1 - band)
    band = blur(band, 1.2); emb = blur(emb, 1.2)
    wv = weave(H, Wd, 190, seed); sh = cloth_shade(H, Wd, seed)
    fade = periodic_noise(H, Wd, 4, seed + 5, 4); stain = periodic_noise(H, Wd, 9, seed + 6, 4)
    grime = np.clip((yy / H) ** 2 * 0.8 + 0.5 * smooth(0.6, 0.85, stain), 0, 1)
    def tex(c, k=1.0):
        c = np.array(c, np.float32)
        return c * (0.7 + 0.3 * wv)[..., None] * (0.75 + 0.5 * fade)[..., None] * k
    emb_wv = weave(H, Wd, 260, seed + 9)            # embroidery: finer, glossier thread
    col = tex(cloth_c)
    col = mix(col, np.array(emb_c, np.float32) * (0.6 + 0.4 * emb_wv)[..., None] * (0.8 + 0.4 * fade)[..., None], emb)
    col = mix(col, tex(band_c, 0.9), band)
    rod = np.array([0.03, 0.022, 0.016], np.float32) * (0.7 + 0.5 * periodic_noise(H, Wd, 40, seed + 3, 2))[..., None]
    col = mix(col, rod, top)
    col = col * sh[..., None] * (1 - 0.55 * grime)[..., None]
    col = mix(col, col * np.array([0.5, 0.42, 0.32], np.float32), smooth(0.65, 0.9, stain) * 0.7)
    al = fray_alpha(a, seed, fray, holes) * np.where(top > 0, (a > 0.5), 1)
    out = np.dstack([np.clip(col, 0, 1) ** (1 / 2.2), al])
    p = f"{NEW}/deco/{name}.webp"; os.makedirs(os.path.dirname(p), exist_ok=True)
    Image.fromarray((out * 255 + 0.5).astype(np.uint8), "RGBA").save(p, "WEBP", quality=90, exact=True)
    return p

def aldmoor():
    return banner("aldmoor",
        cloth_c=(0.018, 0.03, 0.075), emb_c=(0.30, 0.19, 0.05), band_c=(0.22, 0.14, 0.04),
        emb_sel=lambda rgb, hsv, xx, yy, W, H: (hsv[..., 0] > 12) & (hsv[..., 0] < 40) & (hsv[..., 1] > 90) & (xx > W * 0.12) & (xx < W * 0.88),
        band_sel=lambda rgb, hsv, xx, yy, W, H: (hsv[..., 0] > 12) & (hsv[..., 0] < 40) & (hsv[..., 1] > 60) & ((xx < W * 0.1) | (xx > W * 0.9)),
        holes=0.12, fray=0.8, seed=101)

def dungeon():
    return banner("dungeon",
        cloth_c=(0.085, 0.012, 0.01), emb_c=(0.36, 0.33, 0.26), band_c=(0.16, 0.1, 0.03),
        emb_sel=lambda rgb, hsv, xx, yy, W, H: (hsv[..., 1] < 70) & (hsv[..., 2] > 140) & (xx > W * 0.1) & (xx < W * 0.9),
        band_sel=lambda rgb, hsv, xx, yy, W, H: (hsv[..., 0] > 12) & (hsv[..., 0] < 40) & (hsv[..., 1] > 60) & ((xx < W * 0.1) | (xx > W * 0.9)),
        holes=0.45, fray=1.4, seed=111)

def board():
    """carved sign board: horizontal-grain old plank, darker toward worn edges, four nails"""
    W_, H_ = 512, 128
    s = ph("rough_wood")
    grain = rot90(s["col"])[:H_ * 2:2, :W_ * 2:2] if False else cv2.resize(rot90(s["col"]), (W_, W_))[:H_, :]
    gh = cv2.resize(rot90(s["h"]), (W_, W_))[:H_, :]
    col = grade(grain, sat=0.85, dark=0.55, tint=(1.0, 0.85, 0.68))
    yy, xx = np.mgrid[0:H_, 0:W_].astype(np.float32)
    d = np.minimum(np.minimum(xx, W_ - 1 - xx), np.minimum(yy, H_ - 1 - yy))
    edge = smooth(0, 9, d)
    col = col * (0.35 + 0.65 * edge)[..., None] * (0.85 + 0.3 * gh)[..., None]
    for cx, cy in ((14, 14), (W_ - 15, 14), (14, H_ - 15), (W_ - 15, H_ - 15)):
        r = np.sqrt((xx - cx) ** 2 + (yy - cy) ** 2)
        nail = smooth(5.5, 4.0, r); hl = smooth(3, 0, np.sqrt((xx - cx + 1.5) ** 2 + (yy - cy + 1.5) ** 2))
        stainr = smooth(14, 4, r) * 0.5
        col = mix(col, col * np.array([0.6, 0.4, 0.3], np.float32), stainr)
        col = mix(col, np.array([0.02, 0.02, 0.022], np.float32) + 0.08 * hl[..., None], nail)
    p = f"{NEW}/deco/board.webp"; os.makedirs(os.path.dirname(p), exist_ok=True)
    Image.fromarray((np.clip(col, 0, 1) ** (1 / 2.2) * 255 + 0.5).astype(np.uint8), "RGB").save(p, "WEBP", quality=90)
    return p

if __name__ == "__main__":
    for k in sys.argv[1:]: print(globals()[k]())
