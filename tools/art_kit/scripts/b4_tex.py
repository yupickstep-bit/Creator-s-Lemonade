"""Batch 4 surface sets for animals (tintable greys, like the people sets): short coat, long hair (mane/tail),
hoof/horn keratin, scales, feathers base, leathery skin. assets/textures/creatures/<set>/"""
import sys, numpy as np, cv2
sys.path.insert(0, "/home/claude/scripts")
import texlib as T
from godot_tex import write_set
from b2a_world import N

def streaks(n, count, lmin, lmax, wid, seed, ang=0.0, jitter=0.25):
    rng = np.random.default_rng(seed); h = np.zeros((n, n), np.float32)
    for _ in range(count):
        x0 = rng.uniform(0, n); y0 = rng.uniform(0, n); L = rng.uniform(lmin, lmax); a = ang + rng.normal(0, jitter)
        dx, dy = np.sin(a) * L, np.cos(a) * L; b = float(rng.uniform(0.3, 1))
        for ox in (0, -n, n):
            for oy in (0, -n, n):
                cv2.line(h, (int(x0 + ox), int(y0 + oy)), (int(x0 + dx + ox), int(y0 + dy + oy)), b, wid, cv2.LINE_AA)
    return np.clip(cv2.GaussianBlur(h, (0, 0), 0.6), 0, 1)

def coat():
    n = N; h = streaks(n, 60000, 10, 26, 1, 1) * 0.6 + 0.4 * T.tnoise(30, n=n, seed=2)
    col = np.dstack([0.42 + 0.16 * h] * 3) * (0.93 + 0.14 * T.tnoise(6, n=n, seed=3)[..., None])
    write_set("creatures/coat_short", col, T.normal_from_h(h, 2.5), np.clip(0.55 - 0.15 * h, 0, 1), np.clip(0.8 + 0.2 * h, 0, 1), uv_metres=0.25,
              notes="Short animal coat (horses, deer, cattle, short-haired dogs). Grey around 0.5: tint with the coat colour.")
def long_hair():
    n = N; h = streaks(n, 9000, 120, 420, 2, 4, jitter=0.08)
    col = np.dstack([0.3 + 0.35 * h] * 3)
    write_set("creatures/hair_long", col, T.normal_from_h(h, 4), np.clip(0.5 - 0.25 * h, 0, 1), np.clip(0.55 + 0.45 * h, 0, 1), uv_metres=0.3,
              notes="Long coarse hair: manes, tails, feathering, shaggy fur. Strands run along V. Tint.")
def fur():
    n = N; h = streaks(n, 30000, 20, 60, 2, 5, jitter=0.4) * 0.7 + 0.3 * T.tnoise(14, n=n, seed=6)
    col = np.dstack([0.35 + 0.3 * h] * 3)
    write_set("creatures/fur", col, T.normal_from_h(h, 5), np.clip(0.7 - 0.2 * h, 0, 1), np.clip(0.55 + 0.45 * h, 0, 1), uv_metres=0.3,
              notes="Thick fur (wolves, bears, foxes). Tint.")
def keratin():
    n = N; h = 0.6 * streaks(n, 2500, 300, 700, 3, 7, jitter=0.03) + 0.4 * T.tnoise(10, n=n, seed=8)
    col = np.dstack([0.32 + 0.3 * h] * 3)
    write_set("creatures/keratin", col, T.normal_from_h(h, 3), np.clip(0.45 - 0.15 * h, 0, 1), np.clip(0.7 + 0.3 * h, 0, 1), uv_metres=0.15,
              notes="Hoof, horn, claw and beak. Tint (dark grey to bone).")
def scales():
    n = N; yy, xx = np.mgrid[0:n, 0:n].astype(np.float32); cell = n / 40
    row = (yy // (cell * 0.75)).astype(int); off = (row % 2) * cell / 2
    gx = ((xx + off) % cell) / cell - 0.5; gy = (yy % (cell * 0.75)) / (cell * 0.75)
    h = np.clip(1 - np.hypot(gx, (gy - 0.2) * 0.9) / 0.6, 0, 1) ** 0.6 * (0.6 + 0.4 * gy)
    h = h * (0.8 + 0.4 * T.tnoise(8, n=n, seed=9))
    col = np.dstack([0.35 + 0.3 * h] * 3)
    write_set("creatures/scales", col, T.normal_from_h(h, 7), np.clip(0.4 + 0.3 * (1 - h), 0, 1), np.clip(0.45 + 0.55 * h, 0, 1), uv_metres=0.35,
              notes="Reptile and dragon scales. Tint; dragons layer a second, larger scale set on the back.")
def hide():
    n = N; h = 0.5 * T.tnoise(40, n=n, seed=10) + 0.3 * T.tnoise(120, n=n, seed=11) + 0.2 * T.tnoise(8, n=n, seed=12)
    h = T.norm01(h); cr = np.abs(cv2.Laplacian(cv2.GaussianBlur(h, (0, 0), 2), cv2.CV_32F)); cr = np.clip(cr / cr.max() * 4, 0, 1)
    col = np.dstack([0.38 + 0.22 * h - 0.1 * cr] * 3)
    write_set("creatures/hide", col, T.normal_from_h(h - cr * 0.3, 4), np.clip(0.55 + 0.2 * cr, 0, 1), np.clip(0.75 + 0.25 * h - 0.3 * cr, 0, 1), uv_metres=0.4,
              notes="Leathery, wrinkled skin: muzzles, wing membranes, trolls, giants, wyverns. Tint.")
if __name__ == "__main__":
    for f in (coat, long_hair, fur, keratin, scales, hide): f(); print(f.__name__, flush=True)
