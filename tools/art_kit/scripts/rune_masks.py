"""60 rune masks (assets/textures/items/rune_masks/<shape>.png, read on UV2): blade heads get a column of runes down
the middle of the blade plane, round parts a band of runes around the middle."""
import json, os, numpy as np, cv2
PK = "/home/claude/godot_pack"; OUT = f"{PK}/assets/textures/items/rune_masks"; os.makedirs(OUT, exist_ok=True)
W = json.load(open(f"{PK}/data/weapon_parts.json")); S = {}
for p in W["parts"]: S.setdefault(p["shape"], p)
N = 1024
def glyph(img, x0, y0, w, h, rng, th):
    cv2.line(img, (x0 + w // 2, y0), (x0 + w // 2, y0 + h), 255, th, cv2.LINE_AA)
    pts = [(x0 + rng.integers(0, 3) * w // 2, y0 + rng.integers(0, 4) * h // 3) for _ in range(rng.integers(2, 5))]
    for a, b in zip(pts[:-1], pts[1:]): cv2.line(img, a, b, 255, th, cv2.LINE_AA)
for shape, p in S.items():
    rng = np.random.default_rng(abs(hash(shape)) % 2 ** 31); img = np.zeros((N, N), np.uint8)
    planar = p["kind"] == "head" and p.get("families", [""])[0] in ("blade", "axe", "polearm") and shape not in ("mace_head", "morningstar_head", "maul_head")
    if planar:   # UV2: u across the blade, v along it (v=0 at the base)
        n = 9; gh = int(N * 0.58 / n)
        for i in range(n): glyph(img, int(N * 0.42), N - int(N * 0.12) - (i + 1) * gh, int(N * 0.16), int(gh * 0.8), rng, 10)
    else:        # UV2: u around, v along
        n = 12; gw = N // n
        for i in range(n): glyph(img, i * gw + gw // 6, int(N * 0.38), int(gw * 0.66), int(N * 0.24), rng, 12)
    cv2.imwrite(f"{OUT}/{shape}.png", cv2.GaussianBlur(img, (0, 0), 1.2))
print(len(S), "masks")
