"""The clean pale marble of Lefisha's hall (scripts/lef_lounge.gd): world/marble is broken rock, this is cut and polished.
   python3 tools/art_kit/scripts/white_marble.py      (numpy and PIL; made here, Dec 2026)
Writes assets/textures/world/white_marble: a colour picture for each quality (polished, so no normal or orm map)."""
import os, json
import numpy as np
from PIL import Image
from mega_tex import N, fbm, warp, blur, s01, lerp, C

OUT = "assets/textures/world/white_marble"


def slow(seed, lo, hi, sy=1.0):
	"""a smooth noise, drawn out along the slope of the stone (a whole-tile shear, so it still tiles)"""
	a = fbm(2.0, lo, hi, sx=1.0, sy=sy, seed=seed); ys, xs = np.mgrid[0:N, 0:N]
	return a[(ys + xs) % N, xs]


def veins(seed, lo, hi, wide, k, keep):
	"""thin wandering lines where a slow noise crosses zero, fading in and out along their length"""
	a = warp(slow(seed, lo, hi, 0.45), fbm(2.4, 3, 14, seed=seed + 1), fbm(2.4, 3, 14, seed=seed + 2), k)
	gx = (np.roll(a, -1, 1) - np.roll(a, 1, 1)) / 2; gy = (np.roll(a, -1, 0) - np.roll(a, 1, 0)) / 2
	d = blur(np.abs(a) / (blur(np.hypot(gx, gy), 3) + 0.002), 1)            # about how many pixels away the line is
	w = wide * (0.5 + 0.5 * s01(fbm(2.4, 3, 12, seed=seed + 4), -1.0, 1.5))
	return (1.0 - np.clip(d / w, 0, 1)) ** 1.6 * s01(fbm(2.8, 2, 8, seed=seed + 3), keep, keep + 1.2)


cloud = s01(slow(400, 1.5, 7, 0.6) + 0.35 * fbm(2.2, 6, 40, seed=402), -1.8, 1.6); fine = fbm(1.0, 40, seed=401)
col = lerp(C("#dcd2c6"), C("#f4ede3"), cloud)
for seed, lo, hi, wide, k, keep, c, how in ((410, 1.5, 5, 70, 16, -0.6, "#bfb0a2", 0.55), (420, 2, 7, 9, 20, -0.4, "#8f7f72", 0.7), (430, 4, 12, 4, 18, 0.0, "#a58f76", 0.55), (440, 6, 16, 3, 14, 0.3, "#9c8a7c", 0.4)):
	col = lerp(col, C(c), veins(seed, lo, hi, wide, k, keep) * how)
col *= (1.0 + 0.008 * fine)[..., None]
im = Image.fromarray((np.clip(col, 0, 1) ** (1 / 2.2) * 255 + 0.5).astype(np.uint8))
for tier, px, ext in (("high", 1024, "webp"), ("medium", 512, "webp"), ("low", 256, "png")):
	os.makedirs(f"{OUT}/{tier}", exist_ok=True)
	im.resize((px, px), Image.LANCZOS).save(f"{OUT}/{tier}/albedo.{ext}", **({"quality": 90} if ext == "webp" else {}))
json.dump({"uv_metres": 3.0, "triplanar": False, "alpha_scissor": False, "notes": "Polished pale marble (Lefisha's hall). Made here: tools/art_kit/scripts/white_marble.py.", "low_roughness": 0.32}, open(f"{OUT}/set.json", "w"), indent=1)
print("mean", [round(float(v)) for v in np.asarray(im).reshape(-1, 3).mean(0)])
