"""Surfaces for the huge things (the Vast, the Colossus, the Chained King, Anelse, Orrin's Silence, the God Dragons' nests).
   python3 tools/art_kit/scripts/mega_tex.py [out_dir]          (numpy only; made here, Dec 2026)
Writes <out>/<set>/albedo.png (1024, sRGB), normal.png (1024, OpenGL: green up), rough.png (512, grey) and low.png
(256 albedo for Potato/Low), plus emission.png for the sets that glow (flesh, crack). Every map tiles: all noise is made
in frequency space or wraps at the edges. Sets:
  stone  weathered grey granite: cracks, lichen, rain streaks        sand   warm sandstone in strata (the Chained King)
  bone   old ivory: fibres, pits, brown stains                      iron   black iron, rust running down, hammer dents
  gold   tarnished gold, dark in the hollows                        steel  dull old steel with scratches (Oathcleaver)
  hide   grey hide, wrinkled and scarred (tinted per beast in game) flesh  the Colossus's woken flesh: dark, veins glowing
  crack  stone with glowing veins (the Colossus's next part)        earth  packed earth and pebbles
  moss   thick moss for heads and shoulders
The game reads them through scripts/mega_art.gd (local triplanar, scale per model in data/mega.json)."""
import sys, os, zlib, struct
import numpy as np

OUT = sys.argv[1] if len(sys.argv) > 1 else "assets/textures/mega"
N = 1024
rng = np.random.default_rng(1977)


def png(path, a):
	"""write an 8-bit PNG (grey, RGB or RGBA) from floats 0..1"""
	a = np.clip(a, 0, 1)
	a = (a * 255 + 0.5).astype(np.uint8)
	if a.ndim == 2: a = a[..., None]
	h, w, c = a.shape
	ct = {1: 0, 3: 2, 4: 6}[c]
	raw = b"".join(b"\x00" + a[y].tobytes() for y in range(h))
	def chunk(t, d): return struct.pack(">I", len(d)) + t + d + struct.pack(">I", zlib.crc32(t + d) & 0xffffffff)
	os.makedirs(os.path.dirname(path), exist_ok=True)
	with open(path, "wb") as f:
		f.write(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, ct, 0, 0, 0)) + chunk(b"IDAT", zlib.compress(raw, 7)) + chunk(b"IEND", b""))


def fbm(beta=2.0, lo=2.0, hi=None, sx=1.0, sy=1.0, seed=None):
	"""tileable noise with a 1/f^beta spectrum between frequencies lo..hi (cycles per tile); sx/sy stretch it"""
	r = np.random.default_rng(seed) if seed is not None else rng
	w = r.standard_normal((N, N))
	F = np.fft.fft2(w)
	fy = np.fft.fftfreq(N)[:, None] * N * sy; fx = np.fft.fftfreq(N)[None, :] * N * sx
	f = np.sqrt(fx * fx + fy * fy)
	amp = np.where(f < lo, 0.0, 1.0 / np.maximum(f, 1e-3) ** (beta / 2.0))
	if hi: amp *= np.exp(-(f / hi) ** 2)
	o = np.real(np.fft.ifft2(F * amp))
	return (o - o.mean()) / (o.std() + 1e-9)


def worley(n_pts, seed, sx=1.0, sy=1.0):
	"""tileable cell noise: (F1, F2-F1) in tile units"""
	r = np.random.default_rng(seed)
	P = r.random((n_pts, 2))
	ys, xs = np.mgrid[0:N, 0:N] / N
	f1 = np.full((N, N), 9.0); f2 = np.full((N, N), 9.0)
	for px, py in P:
		dx = np.abs(xs - px); dx = np.minimum(dx, 1 - dx) * sx
		dy = np.abs(ys - py); dy = np.minimum(dy, 1 - dy) * sy
		d = np.sqrt(dx * dx + dy * dy)
		f2 = np.where(d < f1, f1, np.minimum(f2, d)); f1 = np.minimum(f1, d)
	return f1, f2 - f1


def warp(a, u, v, k):
	"""move a by the fields u, v (in pixels * k), wrapping"""
	ys, xs = np.mgrid[0:N, 0:N]
	x = (xs + u * k).astype(np.int64) % N; y = (ys + v * k).astype(np.int64) % N
	return a[y, x]


def blur(a, r):
	"""a wrapping box blur, three passes (close to a gaussian)"""
	for _ in range(3):
		k = 2 * r + 1
		c = np.cumsum(np.pad(a, ((0, 0), (r + 1, r)), mode="wrap"), axis=1); a = (c[:, k:] - c[:, :-k]) / k
		c = np.cumsum(np.pad(a, ((r + 1, r), (0, 0)), mode="wrap"), axis=0); a = (c[k:, :] - c[:-k, :]) / k
	return a


def s01(x, a, b): t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)


def normal(h, k):
	dx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * k; dy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * k
	n = np.stack([-dx, dy, np.ones_like(h)], -1)          # OpenGL: +y up the picture
	n /= np.linalg.norm(n, axis=-1, keepdims=True)
	return n * 0.5 + 0.5


def lerp(a, b, t): return a + (b - a) * t[..., None]


def C(hexs): return np.array([int(hexs[i:i + 2], 16) / 255.0 for i in (1, 3, 5)], np.float32) ** 2.2


def save(name, col_lin, h, rough, nk=6.0, emis=None):
	d = os.path.join(OUT, name)
	srgb = np.clip(col_lin, 0, 1) ** (1 / 2.2)
	png(os.path.join(d, "albedo.png"), srgb)
	png(os.path.join(d, "normal.png"), normal(h, nk))
	r = rough.reshape(512, 2, 512, 2).mean(axis=(1, 3))
	png(os.path.join(d, "rough.png"), r)
	lo = srgb.reshape(256, 4, 256, 4, 3).mean(axis=(1, 3))
	png(os.path.join(d, "low.png"), lo)
	if emis is not None: png(os.path.join(d, "emission.png"), np.clip(emis, 0, 1) ** (1 / 2.2))
	print("wrote", name)


def stone_base(seed, c0="#6f6a62", c1="#8e897e", c2="#4d4943"):
	big = fbm(2.6, 1.5, seed=seed); mid = fbm(2.0, 6, seed=seed + 1); fine = fbm(1.2, 40, seed=seed + 2)
	f1, edge = worley(26, seed + 3)
	u = fbm(2.4, 2, seed=seed + 4); v = fbm(2.4, 2, seed=seed + 5)
	edge = warp(edge, u, v, 14.0)
	crack = 1.0 - s01(edge, 0.0, 0.012)                   # thin dark fissures between the blocks of rock
	h = big * 0.5 + mid * 0.35 + fine * 0.12 - crack * 1.4
	t = s01(big * 0.6 + mid * 0.4, -1.2, 1.2)
	col = lerp(C(c2), C(c1), t)
	col = lerp(col, C(c0), s01(fine, -0.5, 1.5) * 0.5)
	col *= (1.0 - 0.55 * crack)[..., None]
	# rain streaks: vertical darkening
	streak = s01(fbm(1.6, 3, sx=6.0, sy=0.4, seed=seed + 6), 0.3, 1.8)
	col *= (1.0 - 0.18 * streak)[..., None]
	return col, h, crack, big, mid


def make_stone():
	col, h, crack, big, mid = stone_base(10)
	lich = s01(fbm(2.2, 4, seed=20) + 0.4 * fbm(1.0, 30, seed=21), 1.1, 1.6)
	col = lerp(col, C("#8a8a5a"), lich * 0.55)
	rust = s01(fbm(2.0, 8, seed=22), 1.6, 2.2)
	col = lerp(col, C("#7a5838"), rust * 0.5)
	rough = np.clip(0.86 + 0.08 * fbm(1.5, 10, seed=23) - lich * 0.05, 0, 1)
	save("stone", col, h, rough, 7.0)
	return h, crack


def make_crack():
	col, h, crack, big, mid = stone_base(10)
	# glowing seams: the wider cell edges, warped so they read as veins under the stone
	f1, edge = worley(14, 31)
	u = fbm(2.4, 2, seed=32); v = fbm(2.4, 2, seed=33)
	edge = warp(edge, u, v, 22.0)
	vein = 1.0 - s01(edge, 0.0, 0.02)
	col = lerp(col, C("#2a1610"), vein * 0.8)
	h = h - vein * 1.2
	glow = vein ** 1.5
	emis = lerp(np.zeros_like(col), C("#ff6a20"), glow) + lerp(np.zeros_like(col), C("#ffd080"), vein ** 6 * 0.6)
	rough = np.clip(0.88 - vein * 0.2, 0, 1)
	save("crack", col, h, rough, 7.0, emis)


def make_flesh():
	f1, edge = worley(40, 41)
	u = fbm(2.2, 2, seed=42); v = fbm(2.2, 2, seed=43)
	edge = warp(edge, u, v, 18.0)
	vein = 1.0 - s01(edge, 0.0, 0.018)
	big = fbm(2.4, 2, seed=44); fine = fbm(1.4, 30, seed=45)
	sinew = fbm(2.0, 6, sx=0.3, sy=3.0, seed=46)          # long muscle grain
	h = big * 0.4 + sinew * 0.5 + fine * 0.1 + vein * 0.9
	col = lerp(C("#1c0c0a"), C("#4a1810"), s01(sinew + big * 0.5, -1.5, 1.5))
	col = lerp(col, C("#8a2410"), vein)
	emis = lerp(np.zeros_like(col), C("#ff3a10"), vein ** 1.3) + lerp(np.zeros_like(col), C("#ffa040"), vein ** 5 * 0.7)
	rough = np.clip(0.5 + 0.2 * fine - vein * 0.2, 0, 1)
	save("flesh", col, h, rough, 6.0, emis)


def make_sand():
	big = fbm(2.6, 1.5, seed=50); mid = fbm(1.8, 8, seed=51); fine = fbm(1.0, 60, seed=52)
	ys = np.mgrid[0:N, 0:N][0] / N
	band = np.sin((ys + big * 0.03) * 2 * np.pi * 9.0) + 0.5 * np.sin((ys + mid * 0.01) * 2 * np.pi * 23.0)
	f1, edge = worley(18, 53, sx=1.0, sy=1.6)
	crack = 1.0 - s01(warp(edge, fbm(2.4, 2, seed=54), fbm(2.4, 2, seed=55), 10.0), 0.0, 0.01)
	h = band * 0.25 + mid * 0.4 + fine * 0.15 - crack * 1.2
	col = lerp(C("#7a5a3a"), C("#b8946a"), s01(band * 0.5 + big * 0.4, -1.2, 1.2))
	col = lerp(col, C("#d8b88a"), s01(fine, 0.5, 2.0) * 0.4)
	col *= (1.0 - 0.5 * crack)[..., None]
	streak = s01(fbm(1.6, 3, sx=6.0, sy=0.4, seed=56), 0.4, 1.8)
	col *= (1.0 - 0.15 * streak)[..., None]
	rough = np.clip(0.9 + 0.05 * fine, 0, 1)
	save("sand", col, h, rough, 6.0)


def make_bone():
	fib = fbm(1.8, 4, sx=0.25, sy=4.0, seed=60)            # long fibres along the bone
	big = fbm(2.6, 2, seed=61); fine = fbm(1.2, 50, seed=62)
	pits = s01(fbm(1.0, 80, seed=63), 1.8, 2.6)
	f1, edge = worley(10, 64, sx=0.5, sy=2.0)
	crack = 1.0 - s01(warp(edge, fbm(2.4, 2, seed=65), fbm(2.4, 2, seed=66), 10.0), 0.0, 0.008)
	h = fib * 0.3 + big * 0.4 + fine * 0.08 - pits * 0.6 - crack * 1.0
	col = lerp(C("#a8987a"), C("#e2d8c0"), s01(big * 0.6 + fib * 0.3, -1.4, 1.4))
	stain = s01(fbm(2.2, 3, seed=67), 0.6, 1.8)
	col = lerp(col, C("#6a5438"), stain * 0.55)
	col *= (1.0 - 0.6 * pits - 0.5 * crack)[..., None]
	rough = np.clip(0.72 + 0.12 * fine + pits * 0.2, 0, 1)
	save("bone", col, h, rough, 5.0)


def make_iron():
	big = fbm(2.6, 2, seed=70); fine = fbm(1.2, 50, seed=71)
	f1, edge = worley(60, 72)
	dent = -(f1 * 30.0) ** 2 * 0.15                         # hammer dents
	rust = s01(fbm(2.2, 4, seed=73) + 0.5 * fbm(1.4, 20, seed=74), 0.2, 1.2)
	run = s01(fbm(1.6, 3, sx=8.0, sy=0.3, seed=75), 0.2, 1.6)  # rust running down
	rust = np.maximum(rust, run * 0.8)
	h = big * 0.2 + dent + fine * 0.1 + rust * 0.4
	col = lerp(C("#26241f"), C("#3a3631"), s01(big, -1, 1))
	col = lerp(col, lerp(C("#5a2c14"), C("#8a4a20"), s01(fine, -1, 1)), rust)
	rough = np.clip(0.55 + rust * 0.4 + 0.05 * fine, 0, 1)
	save("iron", col, h, rough, 5.0)


def make_gold():
	big = fbm(2.6, 2, seed=80); fine = fbm(1.2, 50, seed=81)
	f1, edge = worley(80, 82)
	dent = -(f1 * 36.0) ** 2 * 0.1
	tarn = s01(fbm(2.2, 4, seed=83), 0.4, 1.6)
	h = big * 0.2 + dent + fine * 0.05
	cav = s01(-h, 0.1, 0.8)
	col = lerp(C("#b8862a"), C("#e8c060"), s01(big, -1, 1))
	col = lerp(col, C("#4a3a1a"), np.maximum(tarn * 0.6, cav * 0.7))
	rough = np.clip(0.3 + tarn * 0.4 + cav * 0.2, 0, 1)
	save("gold", col, h, rough, 4.0)


def make_steel():
	big = fbm(2.6, 2, seed=90); fine = fbm(1.2, 60, seed=91)
	scr = np.zeros((N, N))
	r = np.random.default_rng(92)
	ys, xs = np.mgrid[0:N, 0:N]
	for _ in range(140):                                    # scratches along the blade
		x0 = r.random() * N; y0 = r.random() * N; a = r.normal(0, 0.18); L = r.random() * 260 + 40
		d = np.abs((xs - x0) * np.sin(a) - (ys - y0) * np.cos(a))
		t = (xs - x0) * np.cos(a) + (ys - y0) * np.sin(a)
		scr = np.maximum(scr, (d < 0.9) * (np.abs(t - L / 2) < L / 2) * r.random())
	pit = s01(fbm(1.0, 90, seed=93), 2.0, 2.8)
	h = big * 0.15 + fine * 0.05 - scr * 0.3 - pit * 0.4
	col = lerp(C("#6a6e70"), C("#9aa2a6"), s01(big, -1, 1))
	col = lerp(col, C("#c8d0d4"), scr * 0.6)
	col = lerp(col, C("#4a3a2a"), pit * 0.6)
	rough = np.clip(0.38 + 0.1 * fine - scr * 0.15 + pit * 0.4, 0, 1)
	save("steel", col, h, rough, 4.0)


def make_hide():
	big = fbm(2.6, 2, seed=100); mid = fbm(2.0, 8, seed=101); fine = fbm(1.2, 60, seed=102)
	wr = 1.0 - np.abs(fbm(2.0, 10, sx=0.5, sy=2.5, seed=103))   # ridged wrinkles
	f1, edge = worley(30, 104)
	scale = s01(edge, 0.0, 0.02)
	scar = s01(fbm(1.4, 6, sx=0.15, sy=5.0, seed=105), 2.0, 2.6)
	spots = s01(fbm(1.0, 40, seed=106), 1.6, 2.3)
	h = big * 0.3 + mid * 0.25 + wr * 0.6 + scale * 0.2 - scar * 0.5 + spots * 0.4
	col = lerp(C("#4a4c50"), C("#8a8c90"), s01(big * 0.6 + wr * 0.4, -0.8, 1.4))
	col = lerp(col, C("#c8c4b8"), spots * 0.6)
	col = lerp(col, C("#3a3236"), scar * 0.6)
	rough = np.clip(0.7 + 0.1 * fine - spots * 0.1, 0, 1)
	save("hide", col, h, rough, 5.0)


def make_earth():
	big = fbm(2.4, 2, seed=110); fine = fbm(1.0, 60, seed=111)
	f1, edge = worley(220, 112)
	peb = s01(0.018 - f1, 0.0, 0.01)
	h = big * 0.3 + fine * 0.2 + peb * 0.8
	col = lerp(C("#2e241a"), C("#5a4a36"), s01(big, -1.2, 1.2))
	col = lerp(col, C("#7a7266"), peb * 0.8)
	grass = s01(fbm(2.0, 6, seed=113), 0.8, 1.6) * s01(fine, -0.5, 1.0)
	col = lerp(col, C("#4a5230"), grass * 0.6)
	rough = np.clip(0.92 - peb * 0.2, 0, 1)
	save("earth", col, h, rough, 6.0)


def make_moss():
	big = fbm(2.4, 2, seed=120); fine = fbm(0.8, 90, seed=121); mid = fbm(1.8, 14, seed=122)
	h = big * 0.3 + mid * 0.4 + fine * 0.4
	col = lerp(C("#2a3418"), C("#5a6a2a"), s01(mid + big * 0.5, -1.4, 1.4))
	col = lerp(col, C("#8a8a40"), s01(fine, 1.0, 2.2) * 0.5)
	rough = np.clip(0.95 + 0.0 * fine, 0, 1)
	save("moss", col, h, rough, 8.0)


if __name__ == "__main__":
	make_stone(); make_crack(); make_flesh(); make_sand(); make_bone(); make_iron(); make_gold(); make_steel(); make_hide(); make_earth(); make_moss()
