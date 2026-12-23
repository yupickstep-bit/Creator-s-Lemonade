"""Make the weapon icons readable in a small slot: the pack's icons are hair-thin, dark renders (2-4% of the picture).
Each is turned to the slot's diagonal, long shafts are cut to their striking end, thin ones widened, dark ones lifted,
and a pale rim is drawn round it.
  python3 icon_bolden.py <folder of original *_256.png> <out folder> [name ...]     writes name_256.png and name.png (128)
Run it on the ORIGINAL icons only (assets/icons/weapons as of commit 90f3fc0d), never on its own output.
  python3 icon_bolden.py --cloth <original _256.png> <out folder> <dark rgb> <light rgb>     a cloth so dark that its folds were lost
(the Shadow Cloak, 6 of 255 bright: --cloth assets/icons/mythic/cloak_256.png of commit 16923327 with 0.05,0.04,0.11 0.34,0.27,0.56)"""
import sys, os, glob, math
import numpy as np
from PIL import Image, ImageFilter

N = 256; PAD = 10; SS = 2


def bolden(im):
    a = np.array(im.convert("RGBA")).astype(np.float32) / 255.0
    al = a[..., 3]; ys, xs = np.where(al > 0.12)
    if len(xs) < 20: return im
    P = np.stack([xs, ys], 1).astype(np.float64); c = P.mean(0); w, v = np.linalg.eigh(np.cov((P - c).T))
    ax = v[:, 1]                       # the long axis, pointing up the picture
    if ax[1] > 0: ax = -ax
    horiz = abs(ax[0]) > 0.92          # guns and cannons lie flat: they stay so
    pr = np.array([-ax[1], ax[0]])
    u = (P - c) @ ax; q = (P - c) @ pr
    u0, u1, q0, q1 = u.min(), u.max(), q.min(), q.max(); L = u1 - u0
    fill = len(xs) / (L * L)           # how much of its own square it covers
    half = [np.ptp(q[(u >= u0 + L * i / 20) & (u < u0 + L * (i + 1) / 20)]) if ((u >= u0 + L * i / 20) & (u < u0 + L * (i + 1) / 20)).any() else 0.0 for i in range(20)]
    hilt = int(np.argmax(half)) < 9    # widest near the bottom: a blade with its guard, nothing to cut away
    thin = fill < 0.075 and not horiz and not hilt
    if thin and fill < 0.035: u0 = u1 - L * 0.62      # a long shaft: keep the head and the upper part of the shaft
    elif thin and fill < 0.055: u0 = u1 - L * 0.8
    L = u1 - u0
    wide = min(2.6 if hilt else 2.0, max(1.0, math.sqrt(0.13 / max(fill, 1e-3)))) if not horiz else min(1.4, max(1.0, math.sqrt(0.13 / max(fill, 1e-3))))
    W = (q1 - q0) * wide
    # where the axis lies in the new picture: the slot's diagonal, or flat for a gun
    d = np.array([1.0, 0.0]) * (1 if ax[0] > 0 else -1) if horiz else np.array([1.0, -1.0]) / math.sqrt(2)
    e = np.array([-d[1], d[0]])
    corners = [d * s * L / 2 + e * t * W / 2 for s in (-1, 1) for t in (-1, 1)]
    ext = max(max(abs(k[0]) for k in corners), max(abs(k[1]) for k in corners))
    if not horiz: ext = max(ext * 0.92, L / 2 / math.sqrt(2) * 1.0)
    k = (N / 2 - PAD) / ext
    M = N * SS
    yy, xx = np.mgrid[0:M, 0:M]; X = (xx + 0.5) / SS - N / 2; Y = (yy + 0.5) / SS - N / 2
    U = (X * d[0] + Y * d[1]) / k + (u0 + u1) / 2; Q = (X * e[0] + Y * e[1]) / k / wide + (q0 + q1) / 2
    sx = c[0] + U * ax[0] + Q * pr[0]; sy = c[1] + U * ax[1] + Q * pr[1]
    keep = np.clip((U - u0) * 1.0 + 0.5, 0, 1)      # the cut end of a shaft
    pm = a.copy(); pm[..., :3] *= al[..., None]
    x0 = np.clip(np.floor(sx).astype(int), 0, 254); y0 = np.clip(np.floor(sy).astype(int), 0, 254)
    fx = np.clip(sx - x0, 0, 1)[..., None]; fy = np.clip(sy - y0, 0, 1)[..., None]
    o = (pm[y0, x0] * (1 - fx) + pm[y0, x0 + 1] * fx) * (1 - fy) + (pm[y0 + 1, x0] * (1 - fx) + pm[y0 + 1, x0 + 1] * fx) * fy
    o *= keep[..., None]
    o = o.reshape(N, SS, N, SS, 4).mean((1, 3))
    A = o[..., 3]; rgb = o[..., :3] / np.maximum(A, 1e-4)[..., None]
    lum = rgb @ np.array([0.3, 0.59, 0.11]); hi = np.percentile(lum[A > 0.5], 80) if (A > 0.5).any() else 0.5
    g = min(1.0, max(0.5, math.log(0.62) / math.log(min(0.95, max(0.02, hi)))))   # lift it until its brighter part reads
    nl = np.power(np.clip(lum, 0, 1), g); rgb = np.clip(rgb * (nl / np.maximum(lum, 1e-3))[..., None], 0, 1) * 0.94 + nl[..., None] * 0.06
    A = np.clip(A * 1.25, 0, 1)
    rim = np.array(Image.fromarray((A * 255).astype(np.uint8)).filter(ImageFilter.MaxFilter(5)).filter(ImageFilter.GaussianBlur(1.0))).astype(np.float32) / 255.0 * 0.6
    oa = A + rim * (1 - A); rc = np.array([0.80, 0.74, 0.62])
    out = np.zeros_like(o); out[..., 3] = oa
    out[..., :3] = (rgb * A[..., None] + rc * (rim * (1 - A))[..., None]) / np.maximum(oa, 1e-4)[..., None]
    return Image.fromarray((np.clip(out, 0, 1) * 255 + 0.5).astype(np.uint8), "RGBA")


def blur(x, r):
    k = np.exp(-0.5 * (np.arange(-int(3 * r + 1), int(3 * r + 2)) / r) ** 2); k /= k.sum()
    for ax in (0, 1): x = np.apply_along_axis(lambda v: np.convolve(v, k, "same"), ax, x)
    return x


def cloth(im, lo, hi):
    """the folds that are in it, spread from the colour lo to hi; what is not cloth (a clasp) keeps its own; the pale rim"""
    a = np.array(im.convert("RGBA")).astype(np.float32) / 255.0; A = a[..., 3]
    s = blur(a[..., :3] @ np.array([0.3, 0.59, 0.11]) * A, 1.8) / np.maximum(blur(A, 1.8), 1e-3)
    own = a[..., :3].max(-1) > 0.16; p = np.percentile(s[(A > 0.5) & ~own], [3, 90])
    t = np.clip((s - p[0]) / (p[1] - p[0]), 0, 1)[..., None]
    k = np.clip(blur(own.astype(np.float32), 0.7) * 1.3, 0, 1)[..., None]
    rgb = (np.array(lo) * (1 - t) + np.array(hi) * t) * (1 - k) + np.clip(a[..., :3] * 1.5, 0, 1) * k
    rim = np.array(Image.fromarray((A * 255).astype(np.uint8)).filter(ImageFilter.MaxFilter(5)).filter(ImageFilter.GaussianBlur(1.0))).astype(np.float32) / 255.0 * 0.6 * (1 - A)
    o = np.dstack([(rgb * A[..., None] + np.array([0.80, 0.74, 0.62]) * rim[..., None]) / np.maximum(A + rim, 1e-4)[..., None], A + rim])
    return Image.fromarray((np.clip(o, 0, 1) * 255 + 0.5).astype(np.uint8), "RGBA")


if __name__ == "__main__":
    if sys.argv[1] == "--cloth":
        f, dst = sys.argv[2:4]; n = os.path.basename(f)[:-8]
        im = cloth(Image.open(f), *[[float(v) for v in c.split(",")] for c in sys.argv[4:6]]); im.save(f"{dst}/{n}_256.png", optimize=True)
        im.resize((128, 128), Image.LANCZOS).save(f"{dst}/{n}.png", optimize=True); sys.exit()
    src, dst, only = sys.argv[1], sys.argv[2], sys.argv[3:]
    os.makedirs(dst, exist_ok=True)
    for f in sorted(glob.glob(src + "/*_256.png")):
        n = os.path.basename(f)[:-8]
        if only and n not in only: continue
        im = bolden(Image.open(f)); im.save(f"{dst}/{n}_256.png", optimize=True)
        im.resize((128, 128), Image.LANCZOS).save(f"{dst}/{n}.png", optimize=True)
