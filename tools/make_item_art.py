#!/usr/bin/env python3
"""Builds data/item_art.json: which art-pack model and icon draws each of the game's own items.

The game keeps its old item ids (weapon names, armour/trinket bases, gem keys, material ids, blueprint ids). This
table maps each of them to a key of data/items_catalog.json (the pack's catalogue), and each catalogue key to the
icon PNG that exists in assets/icons/. scripts/items/item_art.gd (class ItemArt) reads it at run time.
Run from the project root:  python3 tools/make_item_art.py
"""
import json
import os
import re

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


def jload(p):
    with open(os.path.join(ROOT, p), encoding="utf-8") as f:
        return json.load(f)


cat = jload("data/items_catalog.json")["items"]
W = jload("data/weapons.json")
IT = jload("data/items.json")
MATS = jload("data/mats.json")["MATS"]
blades = jload("data/blades.json")

ICON_DIRS = {"material": ["materials"], "armour": ["armour"], "anelse_blade": ["anelse"], "weapon": ["weapons"],
             "held_kind": ["weapons"], "forge_blueprint": ["weapons"], "wand": ["wands"], "gem": ["gems"], "ring": ["rings"],
             "trinket": ["trinkets"], "movement_gear": ["gear"], "tool": ["tools", "weapons"], "other": ["misc"], "mythic": ["mythic"]}

icons = {}
models = {}
for k, v in cat.items():
    for d in ICON_DIRS.get(v["cat"], []):
        p = "assets/icons/%s/%s.png" % (d, v["old_id"])
        if os.path.exists(os.path.join(ROOT, p)):
            icons[k] = "res://" + p
            break
    ms = [v.get("model", ""), v.get("model_alt", "")]
    if any(isinstance(m, str) and m.endswith(".glb") and os.path.exists(os.path.join(ROOT, m)) for m in ms):
        models[k] = True
    elif isinstance(v.get("recipe"), dict):
        models[k] = True

# loot weapons by name, the eight wands, and the eleven two-handed weapons the port adds (RTWO)
atk = {}
for w in W:
    key = "weapon:w%d" % w["no"]
    assert cat[key]["name"] == w["name"], key
    atk[w["name"]] = key
for k, v in cat.items():
    if v["cat"] == "wand":
        atk[v["name"]] = k
rtwo = {"Greatsword": "held:great", "Warmaul": "held:maul", "Greataxe": "held:bigaxe", "Halberd": "held:halberd",
        "Zweihander": "held:great", "Great Scythe": "held:scythe", "Titan Maul": "held:maul", "Dragon Cleaver": "held:bigaxe",
        "Executioner Greataxe": "held:bigaxe", "Worldbreaker Maul": "held:maul", "Moonreaver Scythe": "held:scythe"}
for n, k in rtwo.items():
    atk.setdefault(n, k)

# any other weapon (renamed, made up) goes by how it fires
atk_pat = {"slash": "held:sword", "dagger": "held:dagger", "whip": "held:whip", "boomerang": "held:boomer", "hammer": "held:mace",
           "spear": "held:spear", "shuriken": "held:chakram", "bow": "held:bow", "scatter": "held:shotgun", "bolt": "held:staff",
           "beam": "held:rod", "chain": "held:rod", "meteor": "held:cannon", "nova": "held:orb", "aura": "held:scepter",
           "orbit": "held:chakram", "siphon": "held:scepter", "flask": "held:orb"}

# forge blueprints: weapons are forge:<id>; armour pieces are the forged armour models (by name)
forge_src = open(os.path.join(ROOT, "scripts/forge.gd"), encoding="utf-8").read()
names = {v["name"]: k for k, v in cat.items() if v["cat"] == "armour" and v["old_id"].startswith("f_")}
forge_bp = {}
for bid, bn in re.findall(r'"id": "([a-z_]+)", "n": "([^"]+)"', forge_src):
    if "forge:" + bid in cat:
        forge_bp[bid] = "forge:" + bid
    elif bn in names:
        forge_bp[bid] = names[bn]
for k, v in cat.items():
    if v["cat"] == "forge_blueprint":
        forge_bp.setdefault(v["old_id"], k)
# forged armour without a blueprint (old saves): its base, by weight class
forged_base = {"fhelm_L": "armour:f_leathercap", "fhelm_M": "armour:f_mailcoif", "fhelm_H": "armour:f_platehelm",
               "fchest_L": "armour:f_jerkin", "fchest_M": "armour:f_hauberk", "fchest_H": "armour:f_breastplate",
               "flegs_L": "armour:f_leathlegs", "flegs_M": "armour:f_mailchausses", "flegs_H": "armour:f_plategreaves",
               "fboots_L": "armour:f_leathboots", "fboots_M": "armour:f_mailboots", "fboots_H": "armour:f_sabatons",
               "fshield_S": "armour:f_buckler", "fshield_M": "armour:f_roundshield", "fshield_T": "armour:f_towershield"}

arm = {b: "armour:" + b for b in IT["ARMS"] if "armour:" + b in cat}
arm.update(forged_base)

trk = {}
for b in IT["TRKS"]:
    for c in ("ring", "trinket", "movement_gear"):
        hit = [k for k, v in cat.items() if v["cat"] == c and v["old_id"] == b]
        if hit:
            trk[b] = hit[0]
            break

myth = {v["old_id"]: k for k, v in cat.items() if v["cat"] == "mythic"}
gem = {v["old_id"]: k for k, v in cat.items() if v["cat"] == "gem"}
blade = {b["id"]: "anelse:" + b["id"] for b in blades if "anelse:" + b["id"] in cat}

mat = {}
for k, v in cat.items():
    if v["cat"] == "material" and "." in v["old_id"] and k != "material:" + v["old_id"]:
        mat[v["old_id"]] = k
woods = ["Willow Twig", "Yew Branch", "Ironwood Rod", "Moonwood Bough", "Starwood Limb", "Dreamwood Heart", "Godwood Splinter", "Worldtree Heartwood"]
cores = ["Spark Dust", "Mana Pearl", "Spirit Ember", "Arcane Heart", "Phoenix Core", "Void Core", "Divine Core", "World Core"]
by_name = {v["old_id"]: k for k, v in cat.items() if v["cat"] == "material"}
for t in range(8):
    mat["arcana.wwood.%d" % t] = by_name[woods[t]]
    mat["arcana.wcore.%d" % t] = by_name[cores[t]]

tool = {k.split(":")[1]: k for k, v in cat.items() if v["cat"] == "tool"}
gear = {v["old_id"]: k for k, v in cat.items() if v["cat"] == "movement_gear"}

# the style each material gives a forged part (Iron, Runed, Bone, Obsidian, Gilded)
mat_style = {}
for k, v in cat.items():
    if v["cat"] == "material" and v.get("part_style"):
        mat_style[k] = v["part_style"]

out = {
    "about": "Which art-pack model and icon draws each of the game's items. Built by tools/make_item_art.py from "
             "data/items_catalog.json; read by scripts/items/item_art.gd. Keys on the left are the game's own ids "
             "(weapon names, armour/trinket bases, gem keys, material ids, forge blueprint ids); values are catalogue keys.",
    "atk_name": atk, "atk_pat": atk_pat, "myth": myth, "blade": blade, "forge_bp": forge_bp, "arm": arm, "trk": trk,
    "gem": gem, "tool": tool, "gear": gear, "mat": mat, "mat_prefix": "material:", "potion": "misc:potions", "coin": "misc:coins",
    "mat_style": mat_style,
    "icons": icons,
    "has_model": sorted(models.keys()),
    "view": {"_": "first-person and world display: metres of the longest side, per held kind (default 'any')",
             "length": {"any": 0.62, "dagger": 0.36, "claw": 0.3, "sword": 0.72, "saber": 0.72, "great": 0.86, "axe": 0.62, "bigaxe": 0.8,
                        "mace": 0.6, "mstar": 0.62, "club": 0.6, "whammer": 0.7, "maul": 0.8, "spear": 1.3, "pike": 1.3, "lance": 1.3,
                        "partisan": 1.3, "halberd": 1.3, "trident": 1.3, "scythe": 1.0, "staff": 0.86, "rod": 0.66, "scepter": 0.6,
                        "crozier": 0.86, "wand": 0.42, "orb": 0.3, "crystal": 0.34, "prism": 0.5, "bow": 0.78, "longbow": 0.86,
                        "xbow": 0.62, "pistol": 0.44, "blaster": 0.46, "rifle": 0.8, "shotgun": 0.72, "cannon": 0.8, "chakram": 0.3,
                        "boomer": 0.5, "sickle": 0.46, "flail": 0.6, "nunchaku": 0.5, "whip": 0.6, "shield": 0.36},
             "drop": {"_": "dropped loot and racks: metres of the longest side, by catalogue group", "any": 0.55,
                      "armour": 0.5, "gem": 0.16, "ring": 0.14, "trinket": 0.24, "mythic": 0.3, "other": 0.3, "movement_gear": 0.3}},
}
with open(os.path.join(ROOT, "data/item_art.json"), "w", encoding="utf-8") as f:
    json.dump(out, f, indent=1, ensure_ascii=False)
    f.write("\n")
miss_icons = [k for k in cat if k not in icons]
print("icons %d / %d; models %d; atk %d; arm %d; trk %d; mat aliases %d; missing icons: %s" % (
    len(icons), len(cat), len(models), len(atk), len(arm), len(trk), len(mat), miss_icons))
