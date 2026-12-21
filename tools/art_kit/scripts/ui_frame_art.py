"""UI frames that fit the game (task #30): the painted boxes every menu, button and HUD plate wears.

Grim and torchlit: dark worn oak with iron corner straps and rivets, a recessed inset, a dark aged vellum page,
iron-bound plank buttons (an ember-brass edge for the chosen one, soot for the ones you can't press) and a smoky
leather plate for HUD text. Made here with numpy, scipy and Pillow only (no downloads, no copied art), drawn at 4x
and shrunk so edges stay soft. Every box is a nine-patch: the grain runs along each side, so stretching a side
along its length keeps it looking right, and the middles are smooth and dark so light text reads on them.
Run:
    python3 tools/art_kit/scripts/ui_frame_art.py <out_dir> [<sheet.png>]
<out_dir> is normally assets/ui/frame/. The nine-patch margins are in data/ui_look.json ("tex"). Writes:
    panel_wood.png   128, margin 20: a dark oak frame, iron corner straps and rivets, a near-black stained middle
    panel_inset.png  64, margin 10: a darker recessed section with a sunken lip
    parchment.png    128, margin 16: a dark aged vellum page with burnt, ragged edges (light text reads on it)
    button.png / button_hover.png / button_hot.png / button_off.png   96x36, margin 8: iron-bound planks
    plate.png        64, margin 16: smoky leather that fades out at its edges, for HUD prompts and messages
"""
import math, os, sys
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
from scipy import ndimage

OUT = sys.argv[1] if len(sys.argv) > 1 else "assets/ui/frame"
SHEET = sys.argv[2] if len(sys.argv) > 2 else ""
os.makedirs(OUT, exist_ok=True)
K = 4


def save(img, name):
    img.save(os.path.join(OUT, name))
    print("wrote", name, img.size)


def noise(h, w, sigma, seed, sx=1.0, sy=1.0):
    """smooth noise 0..1, stretched by (sx, sy) so it can run along a direction like wood grain"""
    r = np.random.default_rng(seed).random((h, w))
    a = ndimage.gaussian_filter(r, (sigma * sy, sigma * sx), mode="wrap")
    return (a - a.min()) / max(1e-6, a.max() - a.min())


def edge_dist(h, w):
    yy, xx = np.mgrid[0:h, 0:w]
    return yy, xx, np.minimum(np.minimum(xx, yy), np.minimum(w - 1 - xx, h - 1 - yy)).astype(np.float32)


def grain(h, w, seed, tone, along_x=True, rough=1.0):
    """oak: long streaks along one axis, a few darker rings, cracks and wear"""
    sx, sy = (14.0, 0.6) if along_x else (0.6, 14.0)
    f = 0.55 * noise(h, w, 2.0 * K, seed, sx, sy) + 0.3 * noise(h, w, 0.8 * K, seed + 1, sx, sy) + 0.15 * noise(h, w, 6 * K, seed + 2)
    streak = np.sin(f * 38.0) * 0.5 + 0.5
    v = 0.62 + 0.38 * f + 0.12 * (streak - 0.5) * rough
    a = np.array(tone, np.float32)[None, None, :] * v[..., None]
    return a


def nine_mask(h, w, m):
    """which side each pixel of the border belongs to, so each side's grain runs along it"""
    yy, xx, e = edge_dist(h, w)
    dx = np.minimum(xx, w - 1 - xx); dy = np.minimum(yy, h - 1 - yy)
    return dx < dy, e   # True: a left/right side (vertical grain)


def rivet(d, x, y, r):
    d.ellipse([x - r, y - r, x + r, y + r], fill=(92, 86, 78, 255), outline=(12, 10, 8, 255), width=max(1, K // 2))
    d.ellipse([x - r * 0.45 - r * 0.2, y - r * 0.45 - r * 0.2, x + r * 0.1, y + r * 0.1], fill=(150, 140, 124, 255))


# ------------------------------------------------------------------ panels

def panel_wood(S=128, M=20):
    W = S * K; m = M * K
    side, e = nine_mask(W, W, m)
    a = np.where(side[..., None], grain(W, W, 3, (78, 54, 34), False), grain(W, W, 4, (78, 54, 34), True))
    # the middle: near-black stained wood, very soft, so it stretches and text reads
    mid = 0.75 + 0.25 * noise(W, W, 18 * K, 7)
    inner = np.array((20, 15, 12), np.float32)[None, None, :] * mid[..., None]
    a = np.where((e >= m)[..., None], inner, a)
    # a bevel: light on the outer lip, a dark iron rim, a sunken shadow into the middle
    a[e < 1.2 * K] = [18, 14, 11]
    lip = (e >= 1.2 * K) & (e < 2.6 * K); a[lip] *= 1.25
    band = (e >= m - 3 * K) & (e < m); a[band] = a[band] * 0.35 + np.array([30, 28, 27]) * 0.65   # iron inner rim
    a[(e >= m - 3 * K) & (e < m - 2.2 * K)] *= 1.5
    sh = (e >= m) & (e < m + 4 * K)
    t = ((e - m) / (4 * K))[sh]
    a[sh] *= (0.45 + 0.55 * t)[:, None]
    # wear: scuffs and dark knots on the wood
    wear = noise(W, W, 3 * K, 9)
    a[(e < m - 3 * K) & (wear > 0.82)] *= 0.7
    im = Image.fromarray(np.clip(a, 0, 255).astype(np.uint8), "RGB").convert("RGBA")
    d = ImageDraw.Draw(im)
    # iron corner straps with rivets
    L = 30 * K; T = 8 * K
    for cx, cy in ((0, 0), (W, 0), (0, W), (W, W)):
        sx = 1 if cx == 0 else -1; sy = 1 if cy == 0 else -1
        for pts in ([(cx, cy), (cx + sx * L, cy), (cx + sx * L, cy + sy * T), (cx, cy + sy * T)],
                    [(cx, cy), (cx + sx * T, cy), (cx + sx * T, cy + sy * L), (cx, cy + sy * L)]):
            d.polygon(pts, fill=(44, 42, 40, 255), outline=(10, 9, 8, 255))
        d.line([(cx + sx * 1.5 * K, cy + sy * 1.5 * K), (cx + sx * (L - 2 * K), cy + sy * 1.5 * K)], fill=(84, 80, 74, 255), width=K)
        for rx, ry in ((4, 4), (20, 4), (4, 20)):
            rivet(d, cx + sx * rx * K, cy + sy * ry * K, 2.0 * K)
    out = im.resize((S, S), Image.LANCZOS)
    return out


def panel_inset(S=64, M=10):
    W = S * K; m = M * K
    _, _, e = edge_dist(W, W)
    a = np.array((14, 11, 9), np.float32)[None, None, :] * (0.8 + 0.3 * noise(W, W, 6 * K, 21))[..., None]
    # sunken: dark top/left lip, a faint warm catch-light on the bottom/right edge
    yy, xx = np.mgrid[0:W, 0:W]
    a[(e < 2 * K)] = [8, 6, 5]
    low = (e < 2 * K) & ((yy > W - 2 * K) | (xx > W - 2 * K)); a[low] = [70, 54, 38]
    sh = (e >= 2 * K) & (e < m)
    t = ((e - 2 * K) / (m - 2 * K))[sh]
    a[sh] *= (0.5 + 0.5 * t)[:, None]
    alpha = np.full((W, W), 235, np.uint8)
    im = Image.fromarray(np.dstack([np.clip(a, 0, 255).astype(np.uint8), alpha]), "RGBA")
    return im.resize((S, S), Image.LANCZOS)


def parchment(S=128, M=16):
    W = S * K; m = M * K
    _, _, e = edge_dist(W, W)
    f = 0.5 * noise(W, W, 16 * K, 31) + 0.3 * noise(W, W, 4 * K, 32) + 0.2 * noise(W, W, 1 * K, 33)
    a = np.array((58, 44, 30), np.float32)[None, None, :] * (0.7 + 0.5 * f[..., None])
    # stains and a darker burnt rim
    st = noise(W, W, 10 * K, 34); a[st > 0.86] *= 0.88
    rag = (noise(W, W, 1.5 * K, 35) - 0.5) * 5 * K
    burn = np.clip(1.0 - (e + rag) / (m * 0.9), 0, 1)
    a *= (1.0 - 0.8 * burn ** 1.4)[..., None]
    a += (np.array((60, 22, 4), np.float32) * (burn * (1 - burn) * 1.6)[..., None])   # ember glow at the char line
    alpha = np.where(e + rag * 0.6 > 1.5 * K, 245, 0).astype(np.uint8)
    im = Image.fromarray(np.dstack([np.clip(a, 0, 255).astype(np.uint8), alpha]), "RGBA")
    return im.resize((S, S), Image.LANCZOS)


def plate(S=64, M=16):
    W = S * K; m = M * K
    _, _, e = edge_dist(W, W)
    a = np.array((22, 16, 12), np.float32)[None, None, :] * (0.75 + 0.45 * noise(W, W, 2 * K, 41))[..., None]
    t = np.clip(e / m, 0, 1)
    alpha = (200 * (t ** 0.8)).astype(np.float32)
    alpha *= 0.85 + 0.15 * noise(W, W, 3 * K, 42)
    # a thin worn stitch line just inside the fade
    seam = (np.abs(e - 0.55 * m) < 0.35 * K) & ((np.add.outer(np.arange(W), np.arange(W)) // (4 * K)) % 2 == 0)
    a[seam] = [96, 72, 44]; alpha[seam] = np.maximum(alpha[seam], 150)
    im = Image.fromarray(np.dstack([np.clip(a, 0, 255).astype(np.uint8), np.clip(alpha, 0, 255).astype(np.uint8)]), "RGBA")
    return im.resize((S, S), Image.LANCZOS)


# ------------------------------------------------------------------ buttons

def button(kind, w=96, h=36, M=8):
    W, H = w * K, h * K; m = M * K
    tone = {"normal": (64, 46, 30), "hover": (92, 66, 40), "hot": (96, 58, 22), "off": (34, 30, 27)}[kind]
    a = grain(H, W, 51, tone, True, 0.7 if kind != "off" else 0.3)
    yy, xx, e = edge_dist(H, W)
    # planks: one seam across the middle
    a[np.abs(yy - H * 0.5) < 0.5 * K] *= 0.55
    # light from above: top half a touch lighter
    a *= (1.08 - 0.22 * (yy / H))[..., None]
    rim = {"normal": (24, 22, 21), "hover": (54, 50, 46), "hot": (112, 76, 32), "off": (20, 19, 18)}[kind]
    a[e < 2.2 * K] = rim
    if kind == "hot":   # an ember-brass edge with a warm inner glow
        a[(e >= 2.2 * K) & (e < 3.2 * K)] = [200, 146, 66]
        glow = np.clip(1.0 - (e - 3.2 * K) / (6 * K), 0, 1)[..., None]
        a += np.array((70, 30, 0), np.float32) * glow * 0.45
    elif kind == "hover":
        a[(e >= 2.2 * K) & (e < 3.0 * K)] = [150, 128, 96]
    else:
        a[(e >= 2.2 * K) & (e < 3.0 * K)] *= 1.4
    if kind == "off":   # soot: dull and grey
        g = a.mean(axis=2, keepdims=True); a = a * 0.4 + g * 0.6
    a[e < 0.8 * K] = [8, 7, 6]
    im = Image.fromarray(np.clip(a, 0, 255).astype(np.uint8), "RGB").convert("RGBA")
    d = ImageDraw.Draw(im)
    rc = (130, 120, 106) if kind != "off" else (70, 68, 64)
    for x in (4.5 * K, W - 4.5 * K):
        for y in (H * 0.27, H * 0.73):
            r = 1.4 * K
            d.ellipse([x - r, y - r, x + r, y + r], fill=rc + (255,), outline=(10, 9, 8, 255), width=max(1, K // 2))
    return im.resize((w, h), Image.LANCZOS)


def main():
    made = {}
    for name, fn in (("panel_wood.png", panel_wood), ("panel_inset.png", panel_inset), ("parchment.png", parchment), ("plate.png", plate)):
        made[name] = fn(); save(made[name], name)
    for k in ("normal", "hover", "hot", "off"):
        n = "button.png" if k == "normal" else "button_%s.png" % k
        made[n] = button(k); save(made[n], n)
    if SHEET:
        sh = Image.new("RGB", (900, 420), (40, 36, 30))
        x = 10
        for n in ("panel_wood.png", "parchment.png", "panel_inset.png", "plate.png"):
            sh.paste(made[n], (x, 10), made[n]); x += made[n].size[0] + 20
        x = 10
        for n in ("button.png", "button_hover.png", "button_hot.png", "button_off.png"):
            b = made[n]; sh.paste(b, (x, 180), b); sh.paste(b.resize((192, 72), Image.LANCZOS), (x, 230), b.resize((192, 72), Image.LANCZOS)); x += 210
        sh.save(SHEET); print("sheet", SHEET)


if __name__ == "__main__":
    main()
