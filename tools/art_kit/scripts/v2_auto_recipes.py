"""Build b4v2/auto_recipes.json: paint and detail recipes for every creature from the game data (coats, sets, eyes)."""
import json
G = "/home/claude/godot_pack/data/"
def hx(h): h = h.lstrip("#"); return [int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)]
def mul(c, k): return [min(1, x * k) for x in c]
def mix(a, b, t): return [x * (1 - t) + y * t for x, y in zip(a, b)]
KIND = {"creatures/fur": ("fur", 0.004), "creatures/hair_long": ("fur", 0.004), "creatures/coat_short": ("fur", 0.0014), "creatures/scales": ("scales", 0),
        "creatures/hide": ("hide", 0), "creatures/keratin": ("chitin", 0), "people/skin": ("hide", 0), "people/bone": ("bone", 0), "world/cave_rock": ("hide", 0),
        "world/castle_stone": ("hide", 0), "people/burlap": ("hide", 0)}
out = {}
def add(cid, sets, tints, eye, extra=None):
    c0, c1, c2 = (hx(t) for t in (tints + tints * 3)[:3])
    kind, fur = KIND.get(sets[0], ("hide", 0))
    r = dict(detail=kind, fur=fur, long=0.006 if "hair_long" in sets[1] or "fur" in sets[1] else 0.0, coat=c0, belly=mix(c0, [0.85, 0.8, 0.7], 0.35),
             saddle=mul(c0, 0.55), saddle_amt=0.45, long_col=c1, keratin=c2, eye=hx(eye), rough=0.8 if kind == "fur" else 0.55)
    if kind == "scales": r.update(scale_freq=110, scale_amp=0.0022, rough=0.45)
    if extra: r.update(extra)
    out[cid] = r
A = json.load(open(G + "animals.json"))
for k, v in A.items():
    add(k, v["sets"], list(v["coats"].values())[0], v.get("eye", "#140c08"), {"detail": "feathers", "fur": 0} if v.get("bird") else None)
M = json.load(open(G + "monsters.json"))
for k, v in M.items():
    if k.startswith("_"): continue
    add(k, v["sets"], list(v["coats"].values())[0], v["eye"])
# mount horse (coats in mounts.json)
try:
    MH = json.load(open(G + "mounts.json")); hv = MH.get("mount_horse", MH)
    coats = hv.get("coats", {}); c = list(coats.values())[0] if coats else ["#4a2c18", "#1a1410", "#2a2420"]
    add("mount_horse", ["creatures/coat_short", "creatures/hair_long", "creatures/keratin"], c if isinstance(c, list) else [c], "#140c08")
except Exception as e: print("mounts", e)
# dragons: palettes from their design briefs
DR = {"dr_great": ("#3a3e44", "#6a5a48", "#d8ccaa", "#ffb020"), "dragon": ("#5a1a14", "#8a5a30", "#d8ccaa", "#ffb020"), "dr_wyvern": ("#4a3a28", "#7a5a3a", "#cfc4a0", "#e0a020"),
      "dr_drake": ("#3a4a3a", "#7a7a5a", "#d0c8a8", "#e0c040"), "dr_hydra": ("#2e3e2a", "#6a6a48", "#c8c0a0", "#e0d040"), "dr_hydra5": ("#2a3628", "#5e5e40", "#c8c0a0", "#ff6020"),
      "w_fire": ("#6a1410", "#c87a20", "#2a1a14", "#ffa020"), "w_ice": ("#a8c4d8", "#e8f0f4", "#d0e8f8", "#40c0ff"), "w_storm": ("#1e2240", "#d8c030", "#c8c0b0", "#ffe040"),
      "w_earth": ("#4a3a28", "#5a6a38", "#8a7a5a", "#e0a020"), "w_venom": ("#2a5a20", "#d8c830", "#5a2a6a", "#c0ff40"), "w_shadow": ("#1e1428", "#3a2a4a", "#5a4a6a", "#c040ff"),
      "w_tide": ("#1a5a5a", "#d8e0d0", "#a8c8b8", "#40e0ff"), "w_wind": ("#d8d8d8", "#f0f0f0", "#a8b8c8", "#60b0ff"), "w_crystal": ("#8a7aa8", "#c8b8e0", "#e0d0ff", "#e080ff"),
      "w_magma": ("#1a1614", "#ff6a10", "#2a2420", "#ff8020"), "w_bone": ("#8a8270", "#4a4038", "#d8ccaa", "#40e0d0"), "w_sun": ("#c8a040", "#f0e0b0", "#f8f0d0", "#ffffff"),
      "w_god_space": ("#1a2048", "#4a3a8a", "#c8c8f0", "#a080ff"), "w_god_time": ("#8a6a30", "#c8a050", "#e0d0a0", "#ffd060"), "w_god_wealth": ("#c8a030", "#e8d080", "#f0e0a0", "#40ff80"),
      "w_god_ruler": ("#4a1a5a", "#c8a040", "#e0d0a0", "#ff4040"), "mount_dragon": ("#6a1a14", "#9a6a3a", "#d8ccaa", "#ffb020"), "mount_drake": ("#a8c0d0", "#e0ecf4", "#d0e0f0", "#40c0ff")}
DR.update({"gb_thornmaw": ("#3a2e24", "#5a4a38", "#2a3a20", "#ff6020"), "gb_glasswing": ("#6a8aa8", "#bfe8ff", "#e0f4ff", "#80e0ff")})
for k, (a, b, c, e) in DR.items():
    add(k, ["creatures/scales", "creatures/hide", "creatures/keratin"], [a, b, c], e, {"saddle_amt": 0.6})
out["gb_glasswing"].update(glow=[0.25, 0.6, 0.85], rough=0.2)
out["gb_thornmaw"].update(scale_freq=60, scale_amp=0.004)
out["gb_hollow_matriarch"] = dict(detail="chitin", fur=0, long=0, coat=hx("#2a1418"), belly=hx("#4a2a20"), saddle=hx("#140a0c"), saddle_amt=0.5, long_col=hx("#5a1a30"), keratin=hx("#d8ccb0"), eye=hx("#ff3020"), rough=0.4, glow=[0.6, 0.1, 0.2])
out["gb_riftcaller"] = dict(detail="hide", fur=0, long=0, coat=hx("#1a1620"), belly=hx("#241e2c"), saddle=hx("#0c0a10"), saddle_amt=0.3, long_col=hx("#2a2236"), keratin=hx("#c8c0d0"), eye=hx("#ff40ff"), rough=0.85, glow=[0.8, 0.2, 1.0])
out["gb_ashen_strider"] = dict(detail="hide", fur=0, long=0, coat=hx("#5a5652"), belly=hx("#6a6560"), saddle=hx("#3a3634"), saddle_amt=0.5, long_col=hx("#2a2624"), keratin=hx("#ff7a30"), eye=hx("#ffa040"), rough=0.9, glow=[1.0, 0.4, 0.1])
json.dump(out, open("/home/claude/b4v2/auto_recipes.json", "w"), indent=1); print(len(out), "recipes")
