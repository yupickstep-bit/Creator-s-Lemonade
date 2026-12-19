"""128px material icons for every material in data/items_catalog.json: grey shape render tinted by the material line,
richer per tier (deeper colour, sparkle, glow), on transparency. -> godot_pack/assets/icons/materials/<old_id>.png + index.json"""
import json, os, cv2, numpy as np
D = "/home/claude/b4v2/icons"; G = "/home/claude/godot_pack"; OUT = f"{G}/assets/icons/materials"; os.makedirs(OUT, exist_ok=True)
cat = json.load(open(f"{G}/data/items_catalog.json")); items = cat["items"]; items = list(items.values()) if isinstance(items, dict) else items
LINE = {"trophy": "#b89a6a", "ore": "#8a8a90", "wood": "#7a5432", "crystal": "#7ab8e8", "stone": "#8a8478", "relic": "#c8a860", "dust": "#c8c0a8", "wand": "#9a7a50",
        "feather": "#d8d0c0", "silk": "#e8e0f0", "fbone": "#d8ceb0", "bloom": "#e070a0", "venom": "#70c040", "carapace": "#3a5a48", "gel": "#60d0a0", "hide": "#8a6040",
        "amber": "#e8a030", "wisp": "#a0e0ff", "moss": "#5a8a3a", "shell": "#e0c8b0", "ash": "#5a5452", "soul": "#80d8ff", "banner": "#a02a2a", "herb": "#4a9a40",
        "antler": "#c8b090", "thorn": "#4a6a30", "ice": "#b8e8ff", "frostiron": "#a0c8e0", "fur": "#a08060", "fcrystal": "#80c8ff", "wherb": "#c0e0a0", "brim": "#e8c040",
        "obsidian": "#2a2430", "hbone": "#e0d8c0", "demon": "#c02a20", "lava": "#ff6a20", "marble": "#e8e4dc", "hgold": "#f0c840", "light": "#fff0b0", "wing": "#c0a8d8",
        "cactus": "#6a9a50", "sandstone": "#d0b080", "scarab": "#3a8a7a", "rose": "#d03050", "gemheart": "#e040c0", "chasmstone": "#4a4058", "voidash": "#3a2a50", "cloth": "#b0a080"}
GLOWY = {"crystal", "wisp", "soul", "light", "lava", "fcrystal", "gemheart", "demon", "voidash", "brim", "ice"}
def hx(h): h = h.lstrip("#"); return np.array([int(h[i:i + 2], 16) for i in (4, 2, 0)], np.float32) / 255   # BGR
shapes = {}
def shape(n):
    if n not in shapes:
        im = cv2.imread(f"{D}/{n}.png", cv2.IMREAD_UNCHANGED).astype(np.float32) / 255; shapes[n] = cv2.resize(im, (112, 112), interpolation=cv2.INTER_AREA)
    return shapes[n]
idx = {}
for it in items:
    if it["cat"] != "material": continue
    ic = it.get("icon") or {}; n = ic.get("shape") or "rock"
    if not os.path.exists(f"{D}/{n}.png"): n = "rock"
    s = shape(n); lum = s[..., :3].mean(-1); a = s[..., 3]
    t = int(it.get("tier", 1)); c = hx(LINE.get(it.get("line"), "#a0a0a0"))
    sat = 0.75 + 0.08 * t; c = np.clip(lum.mean() + (c - c.mean()) * sat * 1.3 + (c.mean() - 0.5) * 0.4, 0, 1) if False else c
    col = (lum[..., None] * 1.2) * c[None, None] * (0.8 + 0.06 * t)
    col = col + (np.clip(lum - 0.85, 0, 1) * 1.2)[..., None]                       # keep specular highlights white
    img = np.zeros((128, 128, 4), np.float32); img[8:120, 8:120, :3] = np.clip(col, 0, 1); img[8:120, 8:120, 3] = a
    if it.get("line") in GLOWY or t >= 4 or n == "mote":                                         # soft glow halo
        halo = cv2.GaussianBlur(img[..., 3], (0, 0), 5) * (0.35 + 0.1 * t)
        g = np.zeros_like(img); g[..., :3] = c * 1.2; g[..., 3] = np.clip(halo, 0, 1)
        A = img[..., 3:4]; img[..., :3] = img[..., :3] * A + g[..., :3] * (1 - A); img[..., 3] = np.clip(np.maximum(img[..., 3], g[..., 3]), 0, 1)
    if t >= 3:                                                                   # sparkles for richer tiers
        rng = np.random.default_rng(hash(it["old_id"]) % 2**32)
        for k in range(t - 2):
            y, x = rng.integers(20, 108, 2)
            if img[y, x, 3] > 0.5:
                for L in (7, 4):
                    cv2.line(img, (x - L, y), (x + L, y), (1, 1, 1, 1), 1, cv2.LINE_AA); cv2.line(img, (x, y - L), (x, y + L), (1, 1, 1, 1), 1, cv2.LINE_AA)
    # dark outline for readability on any background
    edge = cv2.dilate((img[..., 3] > 0.3).astype(np.uint8), np.ones((3, 3), np.uint8)) - (img[..., 3] > 0.3).astype(np.uint8)
    img[edge > 0] = [0.05, 0.04, 0.04, 0.9]
    fn = it["old_id"] + ".png"; cv2.imwrite(f"{OUT}/{fn}", (np.clip(img, 0, 1) * 255).astype(np.uint8)); idx[it["old_id"]] = "res://assets/icons/materials/" + fn
json.dump(idx, open(f"{OUT}/index.json", "w"), indent=0); print(len(idx), "icons")
