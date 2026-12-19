"""Batch 2b for Godot: ground, path and cliff materials for every land, the land table (lands.json) and
weathering decals. Usage: python3 b2b_lands.py [sets|decals|table|all]"""
import sys, os, json, numpy as np, cv2
sys.path.insert(0, "/home/claude/scripts")
import texlib as T
from godot_tex import write_set, PACK
from b2a_world import scan, N

# name: (Poly Haven asset, grade, uv metres, notes, extra)  extra: glow colour for luminous specks, or None
S = {
 "meadow_grass":   ("leafy_grass", {"sat": 0.72, "dark": 0.8}, 3, "Lush meadow (Grassy Plains)", None),
 "sparse_grass":   ("sparse_grass", {"sat": 0.68, "dark": 0.82}, 3, "Thin grass over earth", None),
 "withered_grass": ("withered_grass", {"sat": 0.55, "dark": 0.8}, 3, "Dead grass (Shattered Plains, Battlefield)", None),
 "grass_path":     ("grass_path_2", {"sat": 0.65, "dark": 0.8}, 3, "Worn track through grass", None),
 "forest_leaves":  ("leaves_forest_ground", {"sat": 0.65, "dark": 0.72}, 3, "Leaf litter (Whispering Forest)", None),
 "forest_moss":    ("forest_ground_06", {"sat": 0.7, "dark": 0.72}, 3, "Mossy woodland floor", None),
 "winter_leaves":  ("winter_leaves", {"sat": 0.45, "dark": 0.85, "tint": (0.95, 0.97, 1.03)}, 3, "Frosted leaves (Frostreach edges)", None),
 "snow_ground":    ("snow_03", {"sat": 0.35, "dark": 0.95, "tint": (0.96, 0.98, 1.04)}, 4, "Deep snow (Frostreach)", None),
 "packed_snow":    ("snow_floor", {"sat": 0.35, "dark": 0.9, "tint": (0.95, 0.97, 1.03)}, 3, "Trodden snow paths", None),
 "frozen_rock":    ("rock_face_03", {"sat": 0.35, "dark": 0.85, "tint": (0.9, 0.95, 1.08)}, 6, "Frost-bitten cliffs", None),
 "burned_ground":  ("burned_ground_01", {"sat": 0.6, "dark": 0.7}, 3, "Burned earth (Burning Wastes, Ashenfall)", None),
 "ash_flats":      ("dry_mud_field_001", {"sat": 0.1, "dark": 0.45, "tint": (1.0, 0.97, 0.95)}, 4, "Grey ash with dying embers (Burning Wastes)", (1.0, 0.35, 0.08)),
 "volcanic_rock":  ("rock_face_04", {"sat": 0.5, "dark": 0.45, "tint": (1.08, 0.92, 0.88)}, 6, "Black volcanic cliffs", None),
 "cracked_earth":  ("mud_cracked_dry_03", {"sat": 0.55, "dark": 0.82}, 3, "Cracked dry plateau (Shattered Plains)", None),
 "red_earth":      ("cracked_red_ground", {"sat": 0.6, "dark": 0.75}, 3, "Red cracked ground (Wyrmreach edge)", None),
 "desert_sand":    ("sand_02", {"sat": 0.75, "dark": 0.95, "tint": (1.04, 0.98, 0.9)}, 4, "Dune sand (Sunscorch Desert)", None),
 "red_sand":       ("red_sand", {"sat": 0.7, "dark": 0.85}, 4, "Red desert sand", None),
 "sandstone_cliff":("sandstone_cracks", {"sat": 0.7, "dark": 0.85}, 6, "Sandstone cliffs and mesas", None),
 "celestial_stone":("marble_cliff_01", {"sat": 0.25, "dark": 1.05, "tint": (1.04, 1.0, 0.92)}, 6, "Pale gold-veined stone (Celestial Heights)", None),
 "celestial_grass":("sparse_grass", {"sat": 0.3, "dark": 1.0, "tint": (0.95, 1.02, 0.95)}, 3, "Silver grass with drifting light motes (Celestial Heights)", (1.0, 0.92, 0.6)),
 "wyrm_scorch":    ("rock_ground_02", {"sat": 0.5, "dark": 0.55, "tint": (1.1, 0.9, 0.85)}, 4, "Dragon-scorched stony ground (Wyrmreach)", None),
 "storm_slate":    ("slate_floor_03", {"sat": 0.3, "dark": 0.7, "tint": (0.92, 0.96, 1.08)}, 3, "Wet blue slate shelves (Thunderreach)", None),
 "marsh_mud":      ("mud_forest", {"sat": 0.65, "dark": 0.7}, 3, "Swamp mud (Verdant Expanse, Drowned Kingdom)", None),
 "black_sand":     ("damp_beach_sand", {"sat": 0.2, "dark": 0.35}, 3, "Wet black sand (Drowned Kingdom shores)", None),
 "battle_mud":     ("muddy_tracks", {"sat": 0.5, "dark": 0.68}, 3, "Churned battlefield mud (Eternal Battlefield)", None),
 "roots":          ("roots", {"sat": 0.6, "dark": 0.72}, 3, "Tangled roots (Worldroot Depths)", None),
 "lichen_rock":    ("lichen_rock", {"sat": 0.6, "dark": 0.7}, 5, "Lichen-covered rock (Hollow Below)", None),
 "dream_moss":     ("forest_ground_05", {"sat": 0.9, "dark": 0.6, "tint": (0.85, 0.92, 1.15)}, 3, "Violet-teal moss with glowing spores (Dreaming Lands)", (0.55, 0.9, 1.0)),
 "blank_stone":    ("rock_ground", {"sat": 0.05, "dark": 1.0}, 4, "Colourless, half-written stone (Unwritten Expanse)", None),
 "archive_floor":  ("patterned_slate_tiles", {"sat": 0.45, "dark": 0.8, "tint": (1.05, 1.0, 0.9)}, 3, "Worn tiled floor (Infinite Archive)", None),
 "hour_sand":      ("coast_sand_05", {"sat": 0.6, "dark": 0.95, "tint": (1.08, 1.0, 0.82)}, 3, "Golden time-sand (Shattered Hour)", (1.0, 0.85, 0.5)),
 "pale_rocks":     ("rocks_ground_03", {"sat": 0.2, "dark": 0.95, "tint": (0.98, 0.98, 1.0)}, 4, "Hazed pale stony ground (Orrin's Silence)", None),
 "rock_ground":    ("rocks_ground_01", {"sat": 0.6, "dark": 0.8}, 4, "General stony ground", None),
 "pebbles":        ("pebble_ground_01", {"sat": 0.6, "dark": 0.8}, 2, "Pebbly riverbanks and shores", None),
}

RAMP = {"celestial_grass": ((0.30, 0.33, 0.27), (0.80, 0.82, 0.70)), "dream_moss": ((0.05, 0.03, 0.10), (0.30, 0.42, 0.55)),
        "hour_sand": ((0.30, 0.20, 0.08), (0.92, 0.74, 0.42)), "black_sand": ((0.004, 0.004, 0.005), (0.06, 0.055, 0.05))}

def build(name):
    asset, g, uvm, note, glow = S[name]
    col, nrm, rough, ao, h = scan(asset, **g)
    if name in RAMP:   # strong recolour: map brightness onto a two-colour ramp, keeping the scan's detail
        l = T.norm01(T.lum(col)); a, b = (np.array(c, np.float32) for c in RAMP[name]); col = a + (b - a) * l[..., None]
    em = None
    if glow:   # sparse glowing specks that sit in the crevices
        rng = np.random.default_rng(abs(hash(name)) % 2 ** 32); sp = np.zeros((N, N), np.float32)
        for _ in range(900): cv2.circle(sp, (int(rng.uniform(0, N)), int(rng.uniform(0, N))), int(rng.uniform(1, 4)), float(rng.uniform(0.4, 1)), -1, cv2.LINE_AA)
        sp = cv2.GaussianBlur(sp, (0, 0), 1.5) * np.clip(1.3 - T.norm01(h) * 1.2, 0, 1)
        em = np.array(glow, np.float32) * (sp * 2.5)[..., None]
    write_set(f"lands/{name}", col, nrm, rough, ao, emission=em, uv_metres=uvm, triplanar=True, notes=f"{note}. Source: Poly Haven '{asset}' (CC0), graded.", emission_energy=2.5)
    print("done", name, flush=True)

# ---------- weathering decals: albedo with alpha + normal, used with Godot Decal nodes ----------
def decals():
    out = f"{PACK}/decals"; os.makedirs(out, exist_ok=True); n = 1024
    from PIL import Image
    def blob(seed, scale=3, thr=0.55, soft=0.12):
        m = T.tnoise(scale, n=n, seed=seed); yy, xx = np.mgrid[0:n, 0:n] / n - 0.5; fall = np.clip(1 - np.hypot(xx, yy) * 2.1, 0, 1)
        return np.clip((m * fall ** 0.6 - (thr - 0.5) - 0.25) / soft, 0, 1)
    def save(name, rgb_lin, a, h, note):
        d = f"{out}/{name}"; os.makedirs(d, exist_ok=True)
        rgb = (np.clip(rgb_lin, 0, 1) ** (1 / 2.2) * 255).astype(np.uint8); A = (np.clip(a, 0, 1) * 255).astype(np.uint8)
        Image.fromarray(np.dstack([rgb, A])).save(f"{d}/albedo.png")
        nn = T.normal_from_h(h, 6); Image.fromarray(((nn * 0.5 + 0.5) * 255).astype(np.uint8)).save(f"{d}/normal.png")
        json.dump({"notes": note}, open(f"{d}/decal.json", "w"), indent=1); print("decal", name, flush=True)
    m = blob(1); d = T.ph("mossy_rock", "1k", n=n); save("moss", T.grade(d["col"], 0.85, 0.75) * np.array([0.7, 1.0, 0.55], np.float32), m * 0.95, d["h"] * m, "Moss creeping over stone; project onto walls and ruins")
    m = blob(2, 2, 0.5, 0.25); save("wet", np.full((n, n, 3), 0.02, np.float32), m * 0.45, np.zeros((n, n), np.float32), "Wet patch: darkens; set the decal's roughness low (Decal > Parameters > modulate) for a shine")
    m = blob(3, 3, 0.5, 0.1); d = T.ph("snow_02", "1k", n=n); save("snow", T.grade(d["col"], 0.3, 1.0), m, d["h"] * m, "Snow settled on ledges; project from above")
    m = blob(4, 2, 0.52, 0.2); save("scorch", np.full((n, n, 3), 0.01, np.float32) + T.tnoise(6, n=n, seed=4)[..., None] * 0.03, m * 0.9, np.zeros((n, n), np.float32), "Burn mark: fire spells, dragon breath, lava edges")
    m = blob(5, 4, 0.55, 0.1); d = T.ph("rusty_metal_02", "1k", n=n); save("rust", T.grade(d["col"], 0.9, 0.8), m * np.clip(T.lum(d["col"]) * 3, 0, 1), d["h"] * m, "Rust streaks on iron")
    m = blob(6, 3, 0.5, 0.2); save("dirt", np.array([0.08, 0.06, 0.04], np.float32) * (0.7 + 0.6 * T.tnoise(8, n=n, seed=6))[..., None], m * 0.7, np.zeros((n, n), np.float32), "Grime gathering at the foot of walls")
    h = np.zeros((n, n), np.float32); rng = np.random.default_rng(7)
    def crack(x, y, a, L, w, depth):
        for _ in range(int(L)):
            nx_, ny_ = x + np.cos(a) * 4, y + np.sin(a) * 4; cv2.line(h, (int(x), int(y)), (int(nx_), int(ny_)), 1.0, max(1, int(w)), cv2.LINE_AA)
            x, y = nx_, ny_; a += rng.normal(0, 0.08); w *= 0.993
            if depth < 3 and rng.random() < 0.025: crack(x, y, a + rng.choice([-1, 1]) * rng.uniform(0.5, 1.1), L * 0.4, w * 0.7, depth + 1)
    for k in range(3): crack(n / 2, n / 2, k * 2.1 + rng.uniform(0, 1), 110, 5, 0)
    hb = cv2.GaussianBlur(h, (0, 0), 1.2); save("cracks", np.full((n, n, 3), 0.015, np.float32), np.clip(hb * 1.5, 0, 1), 1 - hb, "Cracks in stone and plaster (damaged and collapsed places)")

# ---------- the land table ----------
def table():
    W = "world/"; L = "lands/"
    lands = {
     # id: (name, ground, ground2, path, cliff, fog, sun, ambient, trees, notes)
     "plains":   ("Grassy Plains", L + "meadow_grass", L + "sparse_grass", L + "grass_path", W + "cliff_rock", "#8a9aa8", "#fff1dc", "#6f7a86", ["oak", "big_oak"], "Rolling meadows, the starting land"),
     "forest":   ("Whispering Forest", L + "forest_leaves", L + "forest_moss", W + "dirt", L + "lichen_rock", "#4a5a52", "#f0e6cc", "#4a5650", ["oak", "pine", "big_oak"], "Dense, misty, dim under the canopy"),
     "frost":    ("Frostreach", L + "snow_ground", L + "winter_leaves", L + "packed_snow", L + "frozen_rock", "#b8c8d8", "#e8f0ff", "#8090a8", ["pine", "dead"], "Snow, ice, cold light"),
     "hell":     ("The Burning Wastes", L + "ash_flats", L + "burned_ground", W + "lava_rock", L + "volcanic_rock", "#4a2018", "#ffb07a", "#5a3028", ["dead"], "Ash plains, lava rivers, glowing cracks"),
     "divine":   ("Celestial Heights", L + "celestial_grass", W + "marble", W + "marble_tiles", L + "celestial_stone", "#e8e0d0", "#fff8e0", "#b0a890", ["big_oak"], "Bright, pale gold, light motes in the air"),
     "desert":   ("Sunscorch Desert", L + "desert_sand", L + "red_sand", W + "flagstone", L + "sandstone_cliff", "#d8b890", "#fff0d0", "#a08060", ["cactus"], "Dunes, mesas, heat haze"),
     "shattered":("The Shattered Plains", L + "cracked_earth", L + "withered_grass", L + "rock_ground", W + "quarry_rock", "#9a9080", "#ffe8c8", "#7a7060", ["dead"], "Plateaus split by chasms, highstorms"),
     "wyrm":     ("The Wyrmreach", L + "wyrm_scorch", L + "red_earth", L + "rock_ground", L + "volcanic_rock", "#5a3a3a", "#ffd0a0", "#5a4040", ["dead", "pine"], "Dragon country: scorched stone and bone"),
     "thunder":  ("Thunderreach", L + "storm_slate", L + "withered_grass", L + "rock_ground", W + "cliff_rock", "#5a6878", "#d8e4ff", "#4a5668", ["pine", "dead"], "Storm-lashed slate shelves, lightning"),
     "hour":     ("The Shattered Hour", L + "hour_sand", L + "cracked_earth", W + "marble_tiles", L + "celestial_stone", "#c8b080", "#fff0c0", "#8a7a5a", ["dead"], "Golden time-sand, frozen moments, clock ruins"),
     "verdant":  ("The Verdant Expanse", L + "forest_moss", L + "marsh_mud", W + "dirt", L + "lichen_rock", "#3a5a40", "#f0f0c8", "#3a4a38", ["big_oak", "oak"], "Overgrown jungle-swamp"),
     "ashen":    ("Ashenfall", L + "ash_flats", L + "burned_ground", W + "gravel", L + "volcanic_rock", "#6a6460", "#e0d0c0", "#504a48", ["dead"], "Falling ash, burned forests"),
     "battle":   ("The Eternal Battlefield", L + "battle_mud", L + "withered_grass", W + "dirt", W + "quarry_rock", "#6a6058", "#e8d8c0", "#504840", ["dead"], "Mud, broken weapons, banners"),
     "unwritten":("The Unwritten Expanse", L + "blank_stone", L + "pale_rocks", W + "flagstone", L + "pale_rocks", "#d8d8d8", "#ffffff", "#a0a0a0", ["dead"], "A land not yet finished: colour fades in near you"),
     "drowned":  ("The Drowned Kingdom", L + "black_sand", L + "marsh_mud", L + "pebbles", W + "damp_brick", "#2a3a40", "#c8d8e0", "#2a3438", ["dead"], "Sunken ruins, black shores, the open sea"),
     "hollow":   ("The Hollow Below", L + "lichen_rock", W + "cave_rock", W + "gravel", W + "cave_rock", "#1a2020", "#a0c0b0", "#202828", [], "A world under the world"),
     "worldroot":("The Worldroot Depths", L + "roots", L + "forest_moss", W + "dirt", L + "lichen_rock", "#1a2418", "#c0d0a0", "#1e2a1c", [], "Among the roots of the world tree"),
     "archive":  ("The Infinite Archive", L + "archive_floor", W + "floorboards", W + "marble_tiles", W + "castle_stone", "#3a3028", "#ffe0b0", "#3a3028", [], "Endless halls of shelves"),
     "dream":    ("The Dreaming Lands", L + "dream_moss", L + "celestial_grass", W + "marble_tiles", L + "celestial_stone", "#5a4a7a", "#e0d0ff", "#4a3a6a", ["big_oak"], "Soft violet light, glowing spores"),
     "orr_plain":("Orrin's Silence: Footfall Plain", L + "pale_rocks", L + "withered_grass", L + "rock_ground", W + "quarry_rock", "#b0aca4", "#f0ece0", "#8a8680", [], "Giant footprints make the lakes"),
     "orr_court":("Orrin's Silence: Standing Court", L + "pale_rocks", W + "flagstone", W + "flagstone", W + "castle_stone", "#b0aca4", "#f0ece0", "#8a8680", [], "The Hollow Stair"),
     "orr_ribs": ("Orrin's Silence: Ribfields", L + "pale_rocks", L + "cracked_earth", L + "rock_ground", W + "quarry_rock", "#a8a49c", "#f0ece0", "#86827c", [], "Ribs of a fallen giant"),
     "orr_sea":  ("Orrin's Silence: Leaning Sea", L + "black_sand", L + "pebbles", L + "rock_ground", W + "cliff_rock", "#90a0a8", "#e8f0f0", "#708088", [], "A sea that leans"),
     "sea":      ("The open sea", L + "black_sand", L + "pebbles", L + "pebbles", W + "cliff_rock", "#5a7080", "#f0f0e8", "#506070", [], "Shores and sea bed"),
    }
    out = {}
    for k, (nm, g, g2, pth, cl, fog, sun, amb, trees, note) in lands.items():
        out[k] = {"name": nm, "ground": g, "ground2": g2, "path": pth, "cliff": cl, "fog": fog, "sun": sun, "ambient": amb, "trees": trees, "notes": note}
    dungeons = {"dungeon": ("the Dungeon", W + "dungeon_wall", W + "dungeon_floor", W + "dungeon_ceiling", "#0a0806"), "crypt": ("the Crypt", W + "crypt_wall", W + "flagstone", W + "dungeon_ceiling", "#08080a"),
                "lava": ("the Lava Caves", L + "volcanic_rock", W + "lava_rock", L + "volcanic_rock", "#200806"), "flooded": ("the Flooded Ruins", W + "damp_brick", W + "mossy_ruins", W + "dungeon_ceiling", "#061014"),
                "ice": ("the Ice Cavern", W + "ice", L + "packed_snow", L + "frozen_rock", "#0a1420")}
    caves = {k: {"wall": {"hell": L + "volcanic_rock", "frost": L + "frozen_rock", "desert": L + "sandstone_cliff", "divine": L + "celestial_stone", "wyrm": L + "volcanic_rock", "forest": L + "lichen_rock"}.get(k, W + "cave_rock"),
                 "floor": W + "gravel"} for k in ["plains", "forest", "frost", "hell", "divine", "wyrm", "desert"]}
    json.dump({"lands": out, "dungeons": {k: {"name": a, "wall": b, "floor": c, "ceiling": d, "fog": e} for k, (a, b, c, d, e) in dungeons.items()}, "caves": caves},
              open("/home/claude/godot_pack/data/lands.json", "w"), indent=1)
    print("table", len(out), "lands")

if __name__ == "__main__":
    what = sys.argv[1] if len(sys.argv) > 1 else "all"
    if what in ("sets", "all"):
        for nm in (sys.argv[2:] or S):
            try: build(nm)
            except Exception as e: print("FAILED", nm, repr(e)[:300], flush=True)
    if what in ("decals", "all"): decals()
    if what in ("table", "all"): table()
