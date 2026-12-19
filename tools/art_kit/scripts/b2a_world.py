"""Batch 2a for Godot: the world's surface materials (every texture slot and material preset the game uses).
CC0 scans from Poly Haven, graded to the dark-fantasy palette, some built up by code. Usage: python3 b2a_world.py [name ...]"""
import sys, numpy as np, cv2
sys.path.insert(0, "/home/claude/scripts")
import texlib as T
from godot_tex import write_set
N = 2048
T.R = N

def scan(asset, sat=0.72, dark=0.86, tint=(0.96, 0.96, 1.0), rough_k=1.0, rough_add=0.0):
    d = T.ph(asset, "2k", n=N)
    col = T.grade(d["col"], sat, dark, tint)
    nrm = d["nrm"] if d["nrm"] is not None else T.normal_from_h(d["h"], 8)
    rough = np.clip(d["rough"] * rough_k + rough_add, 0.02, 1)
    return col, nrm, rough, d["ao"], d["h"]

# name: (folder, Poly Haven asset, grade kwargs, uv metres, game slot / preset, notes)
R = {
 "town_stone":     ("world/town_stone", "castle_wall_varriation", {"dark": 0.85}, 3.0, "stone, townStone", "Town walls: worn ashlar blocks"),
 "castle_stone":   ("world/castle_stone", "castle_brick_07", {"dark": 0.8}, 3.0, "castle, castleStone, grimCastle", "Castle walls: big weathered blocks"),
 "brick":          ("world/brick", "brick_wall_04", {"sat": 0.6}, 2.0, "brick", "Plain old brick"),
 "damp_brick":     ("world/damp_brick", "brick_moss_001", {"sat": 0.6, "dark": 0.78}, 2.0, "dampBrick", "Wet mossy brick for cellars and sewers"),
 "dungeon_wall":   ("world/dungeon_wall", "castle_brick_broken_06", {"dark": 0.72, "tint": (0.94, 0.94, 1.0)}, 3.0, "dwall, dungeonWall, grimWall", "Forgeborn Depths walls"),
 "crypt_wall":     ("world/crypt_wall", "rabdentse_ruins_wall", {"sat": 0.5, "dark": 0.7}, 3.0, "cryptWall", "Crypt walls"),
 "rubble_wall":    ("world/rubble_wall", "broken_wall", {"dark": 0.8}, 3.0, "rubbleWall", "Collapsed / rubble walls"),
 "mossy_ruins":    ("world/mossy_ruins", "mossy_stone_wall", {"sat": 0.75, "dark": 0.8}, 3.0, "mossyRuins", "Ruins out in the lands"),
 "dungeon_floor":  ("world/dungeon_floor", "cobblestone_floor_08", {"dark": 0.72}, 2.5, "dfloor", "Forgeborn Depths floors"),
 "dungeon_ceiling":("world/dungeon_ceiling", "medieval_blocks_05", {"dark": 0.6}, 3.0, "dceil", "Forgeborn Depths ceilings"),
 "castle_floor":   ("world/castle_floor", "monastery_stone_floor", {"dark": 0.82}, 3.0, "cfloor", "Castle and hall floors"),
 "marble_tiles":   ("world/marble_tiles", "grey_cartago_03", {"sat": 0.45}, 2.0, "marbleTiles", "Polished stone tiles (chapel, palace)"),
 "marble":         ("world/marble", "marble_rock_01", {"sat": 0.4, "dark": 0.95}, 3.0, "marble", "White marble (Celestial Heights, statues)"),
 "black_marble":   ("world/black_marble", "marble_rock_02", {"sat": 0.3, "dark": 0.25}, 3.0, "blackMarble", "Black marble (throne rooms, the Sanctum)"),
 "cobblestone":    ("world/cobblestone", "cobblestone_floor_04", {"dark": 0.82}, 2.5, "cobblestone, grimCobble", "Streets"),
 "flagstone":      ("world/flagstone", "stone_floor", {"dark": 0.82}, 3.0, "flagstone, grimFlagstone", "Large paving slabs"),
 "plaza":          ("world/plaza", "cobblestone_square", {"dark": 0.85}, 3.0, "plaza", "Aldmoor's square"),
 "clay_roof":      ("world/clay_roof", "clay_roof_tiles_02", {"sat": 0.62, "dark": 0.78}, 2.5, "roof, clayRoof, grimClayRoof", "Clay roof tiles"),
 "slate_roof":     ("world/slate_roof", "roof_slates_02", {"dark": 0.8}, 2.5, "slate, slateRoof, grimSlate", "Slate roofs"),
 "violet_slate":   ("world/violet_slate", "roof_slates_03", {"sat": 0.5, "dark": 0.7, "tint": (0.92, 0.86, 1.08)}, 2.5, "violet, violetSlate, grimViolet", "Violet slate (Aldmoor's noble roofs)"),
 "thatch":         ("world/thatch", "thatch_roof_angled", {"sat": 0.6, "dark": 0.8}, 2.5, "thatch (building tier)", "Thatch roofs"),
 "planks":         ("world/planks", "wood_planks", {"sat": 0.6, "dark": 0.8}, 2.0, "wood, planks", "Plank walls"),
 "dark_planks":    ("world/dark_planks", "dark_wooden_planks", {"sat": 0.6, "dark": 0.8}, 2.0, "darkPlanks", "Dark plank walls and doors"),
 "floorboards":    ("world/floorboards", "raw_wooden_floor_01", {"sat": 0.6, "dark": 0.78}, 2.5, "floorboards", "Interior floors"),
 "old_timber":     ("world/old_timber", "raw_plank_wall", {"sat": 0.55, "dark": 0.74}, 2.5, "oldTimber, grimLadder", "Old weathered timber, beams"),
 "plaster":        ("world/plaster", "worn_plaster_wall", {"sat": 0.55, "dark": 0.85}, 3.0, "plaster, grimPlaster", "Plaster walls"),
  "rusted_iron":    ("world/rusted_iron", "rusty_metal_02", {"sat": 0.7, "dark": 0.8}, 1.5, "rustedIron, trim", "Rusted iron (metal)"),
 "cave_rock":      ("world/cave_rock", "dark_rock", {"dark": 1.25}, 4.0, "caveRock, caveStone", "Cave walls"),
 "cliff_rock":     ("world/cliff_rock", "cliff_side", {"dark": 0.85}, 6.0, "rock", "Cliffs and boulders (use triplanar)"),
 "quarry_rock":    ("world/quarry_rock", "quarry_wall", {"dark": 0.8}, 5.0, "caveStone", "Quarries, mines"),
 "sand":           ("world/sand", "sand_01", {"sat": 0.7, "dark": 0.9}, 3.0, "sand", "Sand"),
 "snow":           ("world/snow", "snow_02", {"sat": 0.4, "dark": 0.95, "tint": (0.96, 0.98, 1.04)}, 3.0, "snow", "Snow"),
 "dirt":           ("world/dirt", "brown_mud_02", {"sat": 0.65, "dark": 0.8}, 3.0, "dirt", "Dirt paths and fields"),
 "mud_floor":      ("world/mud_floor", "brown_mud_dry", {"sat": 0.6, "dark": 0.78}, 3.0, "mudFloor", "Packed earth floors"),
 "grass_ground":   ("world/grass_ground", "forrest_ground_01", {"sat": 0.68, "dark": 0.8}, 3.0, "ground, grass, lawn, grimGrass", "Base ground under grass"),
 "forest_floor":   ("world/forest_floor", "forest_floor", {"sat": 0.65, "dark": 0.78}, 3.0, "overworld", "Leaf litter for woods"),
 "gravel":         ("world/gravel", "gravel_floor", {"dark": 0.82}, 2.0, "paths", "Gravel"),
}

def special(name):
    if name in ("gold", "bronze", "iron"):
        # hand-hammered metal: overlapping round dents, a few scratches, darker in the hollows
        rng = np.random.default_rng({"gold": 1, "bronze": 2, "iron": 3}[name])
        h = np.zeros((N, N), np.float32); yy, xx = np.mgrid[0:N, 0:N].astype(np.float32)
        for _ in range(420):
            cx, cy, r = rng.uniform(0, N), rng.uniform(0, N), rng.uniform(40, 110)
            for ox in (-N, 0, N):
                for oy in (-N, 0, N):
                    x0, y0 = int(max(0, cx + ox - r)), int(max(0, cy + oy - r)); x1, y1 = int(min(N, cx + ox + r)), int(min(N, cy + oy + r))
                    if x1 <= x0 or y1 <= y0: continue
                    d2 = ((xx[y0:y1, x0:x1] - cx - ox) ** 2 + (yy[y0:y1, x0:x1] - cy - oy) ** 2) / (r * r)
                    h[y0:y1, x0:x1] = np.minimum(h[y0:y1, x0:x1], np.where(d2 < 1, -(1 - d2) * r / 110, 0))
        h = T.norm01(T.blur(h, 2) + 0.15 * T.tnoise(8, n=N))
        sc = np.zeros((N, N), np.float32)
        for _ in range(90):
            x0, y0 = rng.uniform(0, N, 2); a = rng.uniform(0, np.pi); L = rng.uniform(60, 400)
            cv2.line(sc, (int(x0), int(y0)), (int(x0 + np.cos(a) * L), int(y0 + np.sin(a) * L)), float(rng.uniform(0.3, 1)), 1, cv2.LINE_AA)
        h = np.clip(h - sc * 0.05, 0, 1); nrm = T.normal_from_h(h, 5)
        base = {"gold": [1.0, 0.71, 0.29], "bronze": [0.68, 0.42, 0.22], "iron": [0.34, 0.33, 0.32]}[name]
        grime = T.tnoise(4, n=N); hollow = np.clip(1 - T.cavity(h, 3, 24), 0, 1)
        col = np.array(base, np.float32) * (0.8 + 0.3 * grime[..., None]) * (1 - 0.5 * hollow[..., None])
        rough = np.clip((0.32 if name != "iron" else 0.45) + 0.25 * grime + 0.3 * hollow + sc * 0.15, 0, 1)
        ao = np.clip(1 - hollow * 0.6, 0, 1)
        return col, nrm, rough, ao, np.clip(1 - hollow * 0.5, 0, 1), None, 1.2, {"gold": "gold", "bronze": "bronze", "iron": "iron"}[name], "Hand-hammered " + name + " (metal)"
    if name == "lava_rock":
        col, nrm, rough, ao, h = scan("dark_rock_02", 0.6, 1.0)
        cr = np.clip(1 - T.norm01(h) * 3.0, 0, 1) ** 2
        em = np.array([1.0, 0.32, 0.06], np.float32) * (cr * 3.0)[..., None]
        return col * (1 - cr[..., None] * 0.6), nrm, rough, ao, None, em, 4.0, "lavaRock", "Lava rock with glowing cracks (Burning Wastes, Lava Caves)"
    if name == "ice":
        col, nrm, rough, ao, h = scan("dark_rock", 0.2, 1.0)
        crack = np.clip(1 - T.cavity(h, 2, 14), 0, 1); deep = T.tnoise(3, n=N)
        col = np.array([0.42, 0.62, 0.74], np.float32) * (0.55 + 0.45 * deep[..., None]) + np.array([0.75, 0.88, 0.95], np.float32) * (crack[..., None] * 0.9)
        nrm = nrm * np.array([0.35, 0.35, 1], np.float32)
        return np.clip(col, 0, 1), nrm, np.clip(0.06 + 0.4 * crack, 0, 1), np.clip(1 - crack * 0.3, 0, 1), None, None, 3.0, "ice", "Ice (Frostreach, Ice Cavern)"
    if name == "timber_plaster":
        pc, pn, pr, pa, ph_ = scan("worn_plaster_wall", 0.55, 0.88)
        wc, wn, wr, wa, wh = scan("dark_wooden_planks", 0.55, 0.62)
        yy, xx = np.mgrid[0:N, 0:N].astype(np.float32) / N
        b = 0.055
        beam = ((np.abs(xx - 0.0) < b) | (np.abs(xx - 1.0) < b) | (np.abs(yy - 0.0) < b) | (np.abs(yy - 1.0) < b) | (np.abs(yy - 0.5) < b * 0.8)
                | (np.abs((xx - yy)) < b * 0.9) & (yy < 0.5) | (np.abs((xx + yy) - 1.0) < b * 0.9) & (yy >= 0.5)).astype(np.float32)
        beam = cv2.GaussianBlur(beam, (0, 0), 2)
        wc2 = T.rot90(wc) if False else wc
        col = T.mix(pc, wc2, beam); nrm = T.mix(pn, wn, beam); rough = T.mix(pr, wr, beam)
        ao = np.clip(pa * (1 - 0.45 * np.clip(cv2.GaussianBlur(beam, (0, 0), 10) - beam, 0, 1) * 3), 0, 1) * T.mix(np.ones_like(beam), wa, beam)
        return col, nrm, rough, ao, None, None, 3.0, "timberPlaster, grimTimberPlaster", "Timber-framed plaster (Aldmoor houses). One frame per tile: set the uv so a tile covers one wall bay."
    raise KeyError(name)
SPECIAL = {"iron": "world/iron", "gold": "world/gold", "bronze": "world/bronze", "lava_rock": "world/lava_rock", "ice": "world/ice", "timber_plaster": "world/timber_plaster"}

def build(name):
    if name in R:
        rel, asset, g, uvm, slot, note = R[name]
        col, nrm, rough, ao, h = scan(asset, **g)
        metal = np.clip(1 - rough * 1.4, 0, 1) if name == "rusted_iron" else None
        write_set(rel, col, nrm, rough, ao, metal=metal, uv_metres=uvm, triplanar=name in ("cliff_rock", "cave_rock", "quarry_rock"),
                  notes=f"{note}. Game slot/preset: {slot}. Source: Poly Haven '{asset}' (CC0), graded.")
    else:
        col, nrm, rough, ao, metal, em, uvm, slot, note = special(name)
        write_set(SPECIAL[name], col, nrm, rough, ao, metal=metal, emission=em, uv_metres=uvm, notes=f"{note}. Game slot/preset: {slot}. Built from CC0 scans.")
    print("done", name, flush=True)

if __name__ == "__main__":
    for nm in (sys.argv[1:] or list(R) + list(SPECIAL)):
        try: build(nm)
        except Exception as e: print("FAILED", nm, repr(e)[:300], flush=True)
