"""21 gate material icons (128 px), same painter as the other material icons: grey shape render + tint, halo, sparkle, outline.
-> assets/icons/materials/gate.<line>.<n>.png, index.json updated, data/item_art_gate.json (material:<id> -> path)."""
import json, os, cv2, numpy as np
D = "/home/claude/b4v2/icons"; G = "/home/claude/godot_pack"; OUT = f"{G}/assets/icons/materials"
RANK = ["#9a9aa4", "#3fbf5a", "#3a7bff", "#a24cff", "#ffc23a", "#ff3030"]            # E D C B A S
ORE = ["#5a6cff", "#2fbf6a", "#d8b8ff"]                                               # Runestone, Adamant, Starmetal
ITEMS = [(f"gate.gemheart.{i}", "gem", RANK[i], i, True) for i in range(6)] + [(f"gate.soul.{i}", "mote", RANK[i], i, True) for i in range(6)] + \
        [(f"gate.ore.{i}", "nugget", ORE[i], i + 2, i > 0) for i in range(3)] + \
        [("gate.shell.0", "shell", "#6fb8a8", 1, False), ("gate.frostiron.0", "ingot", "#a0c8e0", 2, True), ("gate.crystal.0", "shard", "#f0304a", 3, True),
         ("gate.amber.0", "blob", "#e8a030", 2, True), ("gate.fbone.0", "bone", "#d8ceb0", 1, False), ("gate.obsidian.0", "shard", "#2a2430", 2, False)]
def hx(h): h = h.lstrip("#"); return np.array([int(h[i:i + 2], 16) for i in (4, 2, 0)], np.float32) / 255
idx = json.load(open(f"{OUT}/index.json")); art = {}; tiles = []
for sid, n, colh, t, glowy in ITEMS:
    im = cv2.imread(f"{D}/{n}.png", cv2.IMREAD_UNCHANGED).astype(np.float32) / 255; s = cv2.resize(im, (112, 112), interpolation=cv2.INTER_AREA)
    lum = s[..., :3].mean(-1); a = s[..., 3]; c = hx(colh)
    col = (lum[..., None] * 1.25) * c[None, None] * (0.85 + 0.05 * t)
    if sid.startswith("gate.gemheart"):                                    # cut stone: darker facets, bright table, inner fire
        col = (lum[..., None] ** 1.6) * c[None, None] * 1.15 + (np.clip(lum - 0.88, 0, 1) * 2.0)[..., None]; gem = True
    if sid == "gate.obsidian.0": col = (lum[..., None] ** 3.0) * np.array([0.26, 0.17, 0.22], np.float32) + (np.clip(lum - 0.97, 0, 1) * 9.0)[..., None] * np.array([1.0, 0.8, 0.9], np.float32)   # glassy violet sheen
    if sid.startswith("gate.ore"):                                         # dark rock with veins of the ore colour
        rng = np.random.default_rng(t); nz = cv2.GaussianBlur(rng.normal(0, 1, (112, 112)).astype(np.float32), (0, 0), 3); vein = np.clip(1 - np.abs(nz) * 26, 0, 1)
        rock = lum[..., None] * np.array([0.36, 0.36, 0.38], np.float32); col = rock * (1 - vein[..., None]) + (c * 1.5)[None, None] * vein[..., None]
    if not sid.startswith('gate.gemheart') and sid != 'gate.obsidian.0': col = col + (np.clip(lum - 0.85, 0, 1) * 1.2)[..., None]
    img = np.zeros((128, 128, 4), np.float32); img[8:120, 8:120, :3] = np.clip(col, 0, 1); img[8:120, 8:120, 3] = a
    if glowy:
        halo = cv2.GaussianBlur(img[..., 3], (0, 0), 5) * (0.4 + 0.08 * t); g = np.zeros_like(img); g[..., :3] = np.clip(c * 1.2, 0, 1); g[..., 3] = np.clip(halo, 0, 1)
        A = img[..., 3:4]; img[..., :3] = img[..., :3] * A + g[..., :3] * (1 - A); img[..., 3] = np.clip(np.maximum(img[..., 3], g[..., 3]), 0, 1)
    if t >= 3:
        rng = np.random.default_rng(abs(hash(sid)) % 2**32 if False else sum(map(ord, sid)))
        for k in range(t - 2):
            y, x = rng.integers(28, 100, 2)
            if img[int(y), int(x), 3] < 0.9: continue
            for L in (7, 4): cv2.line(img, (int(x) - L, int(y)), (int(x) + L, int(y)), (1, 1, 1, 1), 1, cv2.LINE_AA); cv2.line(img, (int(x), int(y) - L), (int(x), int(y) + L), (1, 1, 1, 1), 1, cv2.LINE_AA)
    solid = (img[..., 3] > 0.3).astype(np.uint8) if not glowy else (np.pad(a, 8) > 0.3).astype(np.uint8)
    edge = cv2.dilate(solid, np.ones((3, 3), np.uint8)) - solid; img[edge > 0] = [0.05, 0.04, 0.04, 0.9]
    cv2.imwrite(f"{OUT}/{sid}.png", (np.clip(img, 0, 1) * 255).astype(np.uint8)); idx[sid] = f"res://assets/icons/materials/{sid}.png"; art["material:" + sid] = idx[sid]
    bg = np.full((128, 128, 3), 0.1, np.float32); tiles.append(img[..., :3] * img[..., 3:4] + bg * (1 - img[..., 3:4]))
json.dump(idx, open(f"{OUT}/index.json", "w"), indent=0); json.dump(art, open(f"{G}/data/item_art_gate.json", "w"), indent=1)
while len(tiles) % 7: tiles.append(np.full((128, 128, 3), 0.1, np.float32))
sheet = np.concatenate([np.concatenate(tiles[i:i + 7], 1) for i in range(0, len(tiles), 7)], 0)
cv2.imwrite("/home/claude/out/Gate_material_icons.png", cv2.resize((sheet * 255).clip(0, 255).astype(np.uint8), None, fx=1.5, fy=1.5, interpolation=cv2.INTER_CUBIC)); print(len(ITEMS))
