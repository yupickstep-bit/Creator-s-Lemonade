extends Node3D
class_name Base
## Gathering, building materials and ARK-style base building (port of the original's PART B and r_base2.js):
## - B1 building materials in the Build Stash (no slot limit, never in your pack): 27 kinds, raw and refined
## - B2 tools: Hatchet, Pickaxe, Sickle and Shovel in six tiers (Flint to Arcane) that wear out; a tool belt
## - B4 resource nodes: trees, rocks and ore veins (copper, coal, iron, crystal and each land's own), bushes,
##   pebbles and fallen logs, tall grass and earth; hold attack to gather; everything grows back in time
## - B5 base building: 28 pieces (foundations, walls, doors, gates, roofs, stairs, fences, lights, signs and the
##   stations) in six tiers, placed on the tile grid in the open world; walls and closed doors are solid
## - the Build page (B): the stash, tools, refining, tiers and pieces, and travel to your bed
## - the stations do something: Storage Chest (27 items), Crafting Table (the forge), Anvil (repairs), Garden Plot
##   (Flax, Reeds, Saplings), Trophy Stand (shows a weapon), Bed (Well Rested, and you wake here if you die out there)
## - B3 gatherer gems for wands: Stonecall, Woodsplitter and Earthshaper (3 by 3, Epic and rarer, only as loot)
## - what you gather falls to the ground and flies to you; Gathering and Building levels on the Level Up page
## Everything lives in prog.base (the world's), with safe defaults, so old saves start with an empty stash and
## the free Flint Hatchet and Flint Pickaxe.

const BMAT := {"fiber": ["Fiber", "#b8c070"], "thatch": ["Thatch", "#d0b058"], "wood": ["Wood", "#9a6a3a"], "hardwood": ["Hardwood", "#5a3a20"], "stone": ["Stone", "#a09a90"],
	"flint": ["Flint", "#6a6a74"], "clay": ["Clay", "#c0704a"], "sand": ["Sand", "#e6d29a"], "copper": ["Copper Ore", "#d0844a"], "iron": ["Iron Ore", "#a8806e"], "coal": ["Coal", "#3a3a40"],
	"crystal": ["Crystal", "#9ae0ff"], "oak": ["Oak Timber", "#a8743e"], "willow": ["Willow Heartwood", "#7a6a38"], "ice": ["Glacial Ice", "#c8f0ff"], "sandstone": ["Sandstone Block", "#e0b878"],
	"obsidian": ["Obsidian", "#4a2a5a"], "chasm": ["Chasmstone", "#7a6a9a"], "skymarble": ["Skymarble", "#f4f4ff"], "dragonbone": ["Dragonbone", "#ece0c4"],
	"planks": ["Planks", "#c08a52"], "brick": ["Stone Bricks", "#9a948a"], "ingotI": ["Iron Ingot", "#c0c4cc"], "ingotC": ["Copper Ingot", "#e0905a"], "glass": ["Glass", "#c8f0f0"],
	"cement": ["Cement", "#b0b0a8"], "arcane": ["Arcane Brick", "#a67aff"]}
const BSIG := {"plains": "oak", "forest": "willow", "frost": "ice", "desert": "sandstone", "hell": "obsidian", "shattered": "chasm", "divine": "skymarble", "wyrm": "dragonbone"}
const HARD := ["plains", "forest", "frost", "desert", "hell", "shattered", "divine", "wyrm"]
const HELP := "{key:lemon} rotate · [ ] piece · {key:talk} tier · hold right click: take down · {key:use} door · {key:build} or Esc: leave"
const BTOOL := {"hatchet": "Hatchet", "pick": "Pickaxe", "sickle": "Sickle", "shovel": "Shovel"}
const BTIER := ["Flint", "Copper", "Iron", "Steel", "Mythril", "Arcane"]
const BDUR := [120, 220, 360, 520, 750, 1100]
## what a gathered thing looks like on the ground: a model of assets/models/nature, or [box, texture set, brightness]; any other is a lump of rock
const DROPM := {"wood": "log_dead", "hardwood": "log_dead", "oak": "log_dead", "willow": "log_mossy", "fiber": "flax_stage2", "thatch": "flax_stage2",
	"crystal": "crystal_small", "ice": "crystal_small", "glass": "crystal_small", "arcane": "crystal_small", "obsidian": "crystal_small",
	"planks": [Vector3(0.4, 0.06, 0.15), "world/planks", 1.6], "brick": [Vector3(0.28, 0.13, 0.14), "world/town_stone", 1.5],
	"ingotI": [Vector3(0.3, 0.09, 0.13), "world/iron", 1.5], "ingotC": [Vector3(0.3, 0.09, 0.13), "world/iron", 1.5]}
## the furniture kit's model for a station: [piece, size, what lies on it] (Low keeps the boxes of geo)
const KITS := {"workbench": ["workbench", Vector3(1.0, 0.9, 0.62), "smith"], "craft": ["table", Vector3(0.98, 0.78, 0.94), "arms"], "chest": ["chest", Vector3(0.86, 0.55, 0.52), ""],
	"anvil": ["anvil", Vector3(0.63, 0.76, 0.4), ""], "bed": ["bed", Vector3(0.9, 0.55, 1.9), ""], "stonecutter": ["stones", Vector3(0.94, 0.56, 0.62), ""], "smelter": ["forge", Vector3(1.28, 2.1, 1.01), ""]}
## refined materials: [station, inputs, count, mana]
const REFINE := {"planks": ["workbench", {"wood": 1}, 2, 0], "brick": ["stonecutter", {"stone": 2}, 1, 0], "ingotI": ["smelter", {"iron": 2, "coal": 1}, 1, 0],
	"ingotC": ["smelter", {"copper": 2, "coal": 1}, 1, 0], "glass": ["smelter", {"sand": 2, "coal": 1}, 1, 0], "cement": ["stonecutter", {"clay": 1, "stone": 1}, 1, 0],
	"arcane": ["stonecutter", {"stone": 2, "crystal": 1}, 1, 20], "thatch": ["hand", {"fiber": 3}, 1, 0]}
const TOOLR := [["hand", {"flint": 2, "wood": 2, "fiber": 3}], ["workbench", {"ingotC": 3, "planks": 2}], ["workbench", {"ingotI": 3, "planks": 2}],
	["workbench", {"ingotI": 4, "coal": 3, "hardwood": 2}], ["workbench", {"ingotI": 4, "crystal": 4, "hardwood": 2}], ["workbench", {"arcane": 4, "crystal": 4, "hardwood": 2}]]
## a wall at each tier; every other piece costs a multiple of it
const WALL := {"thatch": {"thatch": 6, "wood": 2}, "wood": {"planks": 10}, "stone": {"brick": 12}, "metal": {"ingotI": 8, "brick": 4}, "arcane": {"arcane": 6, "crystal": 1}, "sig": {"SIG": 8, "planks": 4}}
const TIERLV := {"thatch": 0, "wood": 1, "stone": 10, "metal": 25, "sig": 35, "arcane": 45}
const STATIONS := {"workbench": {"wood": 12, "flint": 4}, "smelter": {"stone": 30, "clay": 10}, "stonecutter": {"stone": 20, "planks": 8}, "chest": {"planks": 16},
	"bed": {"planks": 10, "fiber": 12}, "trophy": {"planks": 6, "brick": 4}, "garden": {"wood": 6, "clay": 6}, "craft": {"planks": 14}, "anvil": {"ingotI": 10, "brick": 6}}
const TIERS := ["thatch", "wood", "stone", "metal", "sig", "arcane"]
const TIERN := {"thatch": "Thatch", "wood": "Wood", "stone": "Stone", "metal": "Metal", "sig": "Land", "arcane": "Arcane"}
## pieces: [name, kind, cost multiple, blocks, needs a foundation or pillar, width]
const PIECE := {"foundation": ["Foundation", "f", 1.5, 0, 0, 1], "floor": ["Floor", "f", 1.0, 0, 0, 1], "wall": ["Wall", "w", 1.0, 1, 1, 1], "half": ["Half Wall", "w", 0.6, 1, 1, 1],
	"doorway": ["Doorway", "o", 0.8, 0, 1, 1], "door": ["Door", "d", 0.6, 1, 1, 1], "window": ["Window Wall", "w", 1.0, 1, 1, 1], "gateway": ["Gateway", "o", 2.4, 0, 1, 3],
	"gate": ["Gate", "d", 1.8, 1, 1, 3], "pillar": ["Pillar", "w", 0.5, 1, 0, 1], "ceiling": ["Ceiling", "c", 1.0, 0, 0, 1], "roof": ["Roof (flat)", "r", 1.0, 0, 0, 1],
	"sroof": ["Roof (sloped)", "r", 1.2, 0, 0, 1], "stairs": ["Stairs", "x", 1.0, 0, 0, 1], "fence": ["Fence", "w", 0.4, 1, 0, 1], "fgate": ["Fence Gate", "d", 0.4, 1, 0, 1],
	"torch": ["Torch", "x", 0.15, 0, 0, 1], "lantern": ["Lantern", "x", 0.25, 0, 0, 1], "sign": ["Sign", "x", 0.2, 0, 0, 1],
	"workbench": ["Workbench", "s", 0.0, 1, 0, 1], "smelter": ["Smelter", "s", 0.0, 1, 0, 1], "stonecutter": ["Stonecutter", "s", 0.0, 1, 0, 1], "craft": ["Crafting Table", "s", 0.0, 1, 0, 1],
	"anvil": ["Anvil", "s", 0.0, 1, 0, 1], "chest": ["Storage Chest", "s", 0.0, 1, 0, 1], "bed": ["Bed", "s", 0.0, 1, 0, 1], "garden": ["Garden Plot", "s", 0.0, 0, 0, 1], "trophy": ["Trophy Stand", "s", 0.0, 1, 0, 1]}
## nodes: [seconds at a Flint tool, tool, tier needed, name, hit points shown]
const NODE := {"tree": [5.0, "hatchet", 0, "Tree", 8], "rock": [5.5, "pick", 0, "Rock", 8], "bush": [0.8, "", 0, "Bush", 2], "peb": [0.8, "", 0, "Pebbles", 2],
	"log": [1.2, "", 0, "Fallen Log", 3], "grass": [1.2, "sickle", 0, "Tall grass", 2], "dig": [1.4, "shovel", 0, "Earth", 2]}
const OREREQ := {"copper": 0, "coal": 0, "iron": 1, "crystal": 3, "ice": 1, "sandstone": 1, "obsidian": 2, "chasm": 2, "skymarble": 3, "dragonbone": 4}
const ORECOL := {"copper": "#d8843a", "coal": "#18181c", "iron": "#c09a80", "crystal": "#8ae8ff", "ice": "#d8f8ff", "sandstone": "#f0c070", "obsidian": "#6a2a9a",
	"chasm": "#9a7ad0", "skymarble": "#ffffff", "dragonbone": "#f4e8c8"}
const CROP := {"flax": {"n": "Flax", "cost": {"fiber": 2}, "t": 360.0, "y": {"fiber": 8}, "c": "#7ab84a", "r": "#8ab0ff"},
	"reeds": {"n": "Reeds", "cost": {"fiber": 2}, "t": 480.0, "y": {"thatch": 5}, "c": "#8aa040", "r": "#d8b860"},
	"sapling": {"n": "Sapling", "cost": {"wood": 3}, "t": 900.0, "y": {"wood": 6, "hardwood": 2}, "c": "#4a8a3a", "r": "#3a7a2a"}}
const BST := {"chest": "open the chest", "craft": "use the crafting table", "anvil": "use the anvil", "garden": "tend the garden", "trophy": "use the trophy stand", "bed": "sleep"}
const REP := [{"flint": 1, "fiber": 2}, {"ingotC": 1}, {"ingotI": 1}, {"ingotI": 2, "coal": 1}, {"ingotI": 1, "crystal": 1}, {"arcane": 1, "crystal": 1}]
const LIMIT := 2500
const GEMS := ["stonecall", "woodsplit", "earthshape"]

static var solid := {}          # tile key (z * WSIZE + x) -> true: pieces that block
static var harv := {}           # tile key -> true: felled trees and broken rocks (grass until they grow back)
static var noprop := {}         # tile key -> true: gathered bushes, pebbles and logs

var g
var on := false                 # build mode
var pick := "foundation"
var tier := "thatch"
var rot := 0
var why := ""
var at := Vector2i(-1, -1)      # where the ghost stands
var hold := 0.0
var gat := {}                   # gathering: {key, t, p, frac, txt}
var ring := {}                  # what the HUD's ring shows
var _ghost: MeshInstance3D
var _gk := ""
var _gmat: StandardMaterial3D
var _geo := {}
var _mats := {}
var _grp := {}                  # group key -> MultiMeshInstance3D
var _dirty := true
var _at0 := Vector2(-1e9, -1e9)
var _drops: Array = []          # [the drop, its MeshInstance3D]
var _crops := {}
var _troph := {}
var _rg := 0.0
var _prog = null
var _road_k := ""
var _road := ""
var ui_k := ""                  # the station whose page is open ("x,z")
var ui := ""                    # build, chest, anvil, garden
var bpage := 0
var _rg2 := 0.0


# ---------------------------------------------------------------- the save block (bS, b2S)

func B() -> Dictionary:
	if not g.prog.has("base") or not (g.prog.base is Dictionary): g.prog.base = {}
	var b: Dictionary = g.prog.base
	for k in ["s", "t", "h", "x", "c", "gd", "tr"]:
		if not b.has(k) or not (b[k] is Dictionary): b[k] = {}
	for k in ["p", "d"]:
		if not b.has(k) or not (b[k] is Array): b[k] = []
	b.k = float(b.get("k", 0.0))
	b.x.g = float(b.x.get("g", 0.0)); b.x.b = float(b.x.get("b", 0.0))
	if not b.get("gift", false):
		b.gift = true
		for k in ["hatchet", "pick"]:
			if not b.t.has(k): b.t[k] = {"l": 0, "d": BDUR[0]}
	return b


static func lv(xp: float) -> int: return 1 + floori(sqrt(maxf(0.0, xp) / 15.0))
func glv() -> int: return lv(B().x.g)
func blv() -> int: return lv(B().x.b)
func have(k: String) -> int: return int(B().s.get(k, 0))

func has_all(cost: Dictionary, n := 1.0) -> bool:
	var s: Dictionary = B().s
	for k in cost:
		if int(s.get(k, 0)) < ceili(cost[k] * n): return false
	return true

func pay(cost: Dictionary, n := 1.0) -> void:
	var s: Dictionary = B().s
	for k in cost: s[k] = int(s.get(k, 0)) - ceili(cost[k] * n)

func give(k: String, n: int) -> void:
	if n <= 0: return
	var s: Dictionary = B().s
	s[k] = int(s.get(k, 0)) + n

static func cost_txt(cost: Dictionary, n := 1.0) -> String:
	var L: Array = []
	for k in cost: L.append("%d %s" % [ceili(cost[k] * n), BMAT[k][0] if BMAT.has(k) else k])
	return ", ".join(L)

func missing(cost: Dictionary, n := 1.0) -> String:
	var s: Dictionary = B().s
	for k in cost:
		var need := ceili(cost[k] * n); var h := int(s.get(k, 0))
		if h < need: return "Missing %d %s" % [need - h, BMAT[k][0]]
	return ""


## the shared maps the land reads (as fresh dictionaries, since chunks are made on worker threads)
func sync_static() -> void:
	var b := B()
	var hv := {}; var np := {}
	for key in b.h:
		var sk := str(key)
		if sk.begins_with("p"): np[int(sk.substr(1))] = true
		elif not sk.begins_with("g"): hv[int(sk)] = true
	harv = hv; noprop = np
	_resolid()
	_prog = g.prog


func _resolid() -> void:
	var so := {}
	for P in B().p:
		var D: Array = PIECE.get(P[0], [])
		if D.is_empty() or int(D[3]) == 0: continue
		if D[1] == "d" and int(P[6]) == 1: continue
		for t in tiles_of(P): so[t.y * Wild.WSIZE + t.x] = true
	solid = so


static func tiles_of(P: Array) -> Array:
	var w: int = PIECE[P[0]][5]
	if w == 1: return [Vector2i(int(P[2]), int(P[3]))]
	var ax: bool = int(P[4]) % 2 == 0
	return [-1, 0, 1].map(func(o): return Vector2i(int(P[2]) + o, int(P[3])) if ax else Vector2i(int(P[2]), int(P[3]) + o))


# ---------------------------------------------------------------- resource nodes (B4)

static func land(x: float, z: float) -> String: return Wild.land_at(x, z)

## which ore a rock tile carries, if any (bOre)
static func ore(x: int, z: int) -> String:
	if Wild.wh2(x, z, 517) < 0.45: return ""
	var l := land(x, z); var hd := HARD.find(l)
	var q := Wild.wh2(x, z, 523) + maxi(0, hd) * 0.035
	var sig: String = BSIG.get(l, "")
	if sig != "" and sig != "oak" and sig != "willow" and q > 0.86: return sig
	if q > 0.76: return "crystal"
	if q > 0.5: return "iron"
	if q > 0.26: return "coal"
	return "copper"


## the small things on the grass (the same rule the land draws them by)
static func prop(x: int, z: int) -> String:
	var h3 := Wild.wh2(x, z, 313)
	var B0: Dictionary = Wild.WBIO.get(land(x, z), Wild.WBIO.plains)
	if B0.has("tuft") and Wild.wh2(x, z, 77) < 0.1: return ""
	if h3 < 0.009: return "bush"
	if h3 < 0.014: return "peb"
	if h3 < 0.0165 and not B0.get("lava", false): return "log"
	return ""


func kind_at(x: int, z: int) -> String:
	if g.wild == null: return ""
	var t: int = g.wild.tile(x, z)
	if t == Wild.T_TREE: return "tree"
	if t == Wild.T_ROCK:
		var o := ore(x, z)
		return o if o != "" else "rock"
	if t == Wild.T_GRASS and not noprop.has(z * Wild.WSIZE + x): return prop(x, z)
	return ""


static func node_of(k: String) -> Array:
	if NODE.has(k): return NODE[k]
	var req: int = OREREQ.get(k, 0)
	return [7.0 + req * 1.5, "pick", req, BMAT[k][0] + " vein", 10 + req * 2]


func fwd() -> Vector2:
	var p = g.player
	return Vector2(-sin(p.yaw), -cos(p.yaw))


## what you're aiming at in reach (bAim)
func aim() -> Dictionary:
	var p = g.player; var f := fwd()
	var d := 0.5
	while d <= 2.7:
		var x := floori(p.x + f.x * d); var z := floori(p.z + f.y * d)
		var k := kind_at(x, z)
		if k != "": return {"x": x, "z": z, "k": k}
		d += 0.25
	if p.pitch < -0.25:
		var d2: float = minf(2.0, 0.9 + (p.pitch + 1.2) * 0.8)
		var x2 := floori(p.x + f.x * d2); var z2 := floori(p.z + f.y * d2)
		if g.wild.tile(x2, z2) == Wild.T_GRASS and not B().h.has("g%d" % (z2 * Wild.WSIZE + x2)):
			var T: Dictionary = B().t
			return {"x": x2, "z": z2, "k": "dig" if T.has("shovel") and not T.has("sickle") else "grass"}
	return {}


func yields(k: String, x: int, z: int, tr: int) -> Dictionary:
	var l := land(x, z); var plus := floori(glv() / 10.0); var out := {}
	var add := func(m: String, n: int) -> void:
		if n > 0: out[m] = int(out.get(m, 0)) + n
	match k:
		"tree":
			add.call("wood", 3 + randi() % 3 + tr + plus)
			if tr >= 2 and randf() < 0.5: add.call("hardwood", 1 + (1 if randf() < 0.3 else 0))
			if BSIG.get(l, "") == "oak" and tr >= 1 and randf() < 0.35: add.call("oak", 1)
			if BSIG.get(l, "") == "willow" and tr >= 1 and randf() < 0.35: add.call("willow", 1)
			if randf() < 0.4: add.call("fiber", 1)
		"rock":
			add.call("stone", 3 + randi() % 3 + tr + plus)
			if randf() < 0.35: add.call("flint", 1)
		"bush":
			add.call("fiber", 2 + randi() % 2)
			if randf() < 0.5: add.call("wood", 1)
		"peb": add.call("flint", 1 + (1 if randf() < 0.4 else 0)); add.call("stone", 1)
		"log": add.call("wood", 2 + randi() % 2 + plus)
		"grass":
			add.call("fiber", 2 + randi() % 2 + plus)
			if randf() < 0.4: add.call("thatch", 1)
		"dig":
			if l == "desert" or l == "shattered": add.call("sand", 2 + randi() % 2 + plus)
			else:
				add.call("clay", 1 + randi() % 2 + plus)
				if randf() < 0.25: add.call("sand", 1)
		_:
			add.call(k, 1 + (1 if randf() < 0.4 else 0) + floori(tr / 2.0) + plus); add.call("stone", 1 + randi() % 2)
	return out


static func regrow_s(k: String) -> float:
	if k == "tree": return 1440.0
	if k == "rock": return 2400.0
	if k in ["bush", "peb", "log", "grass", "dig"]: return 480.0
	return 3360.0


## take a node: its yield falls to the ground, and it grows back on the base clock (bHarvest, b2Drop)
func harvest(t: Dictionary, tr: int, mult := 1.0) -> void:
	var b := B(); var key: int = int(t.z) * Wild.WSIZE + int(t.x)
	var y := yields(t.k, t.x, t.z, tr)
	for m in y: drop(m, maxi(1, roundi(y[m] * mult)) if mult != 1.0 else int(y[m]), t.x + 0.5, t.z + 0.5)
	var until: float = b.k + regrow_s(t.k)
	if t.k in ["bush", "peb", "log"]: b.h["p%d" % key] = until; var np := noprop.duplicate(); np[key] = true; noprop = np
	elif t.k in ["grass", "dig"]: b.h["g%d" % key] = until
	else: b.h[str(key)] = until; var hv := harv.duplicate(); hv[key] = true; harv = hv
	b.x.g = float(b.x.g) + (6.0 if t.k in ["rock", "tree"] else (2.0 if NODE.has(t.k) else 10.0))
	Sfx.play("hit" if t.k in ["tree", "log", "bush"] else "coin", -10.0, 0.8)
	if not (t.k in ["grass", "dig"]) and g.wild: g.wild.rebuild(int(t.x), int(t.z))
	g.quests.life_add("gathered")


## hold attack on a node in reach (bGatherTick)
func gather_tick(dt: float, holding: bool) -> void:
	ring = {}
	if not holding or on or not g.in_wild or g.in_cave or Wild.deep or g.over or g.dying >= 0.0:
		gat = {}; return
	var t := aim()
	if t.is_empty(): gat = {}; return
	var b := B(); var N := node_of(t.k)
	var tool = b.t.get(N[1]) if N[1] != "" else null
	if N[1] != "" and tool == null: ring = {"f": 0.0, "txt": "You need a %s (Build page: %s)" % [BTOOL[N[1]], Final.key_name("build")]}; return
	if tool != null and int(tool.l) < int(N[2]): ring = {"f": 0.0, "txt": "Needs a %s %s or better" % [BTIER[N[2]], BTOOL[N[1]]]}; return
	var key := "%d,%d%s" % [t.x, t.z, t.k]
	if gat.get("key", "") != key: gat = {"key": key, "t": t, "p": 0.0}
	var tr: int = int(tool.l) if tool != null else 0
	gat.p = float(gat.p) + dt * (1.0 + 0.35 * tr) * (1.0 + 0.02 * glv())
	var fr: float = minf(1.0, gat.p / float(N[0]))
	ring = {"f": fr, "txt": "%s · %d/%d" % [N[3], maxi(1, ceili(N[4] * (1.0 - fr))), N[4]], "tool": N[1]}
	if fr >= 1.0:
		gat = {}
		harvest(t, tr)
		if tool != null:
			tool.d = int(tool.d) - 1
			if int(tool.d) <= 0:
				b.t.erase(N[1]); g.say("Your %s %s broke. Make a new one on the Build page ({key:build})." % [BTIER[tr], BTOOL[N[1]]], Color("#ff9a7a")); Sfx.play("hurt", -10.0, 1.4)
		g.save_now()


## regrowth: a world clock that runs only while you play (bRegrowTick)
func regrow_tick(dt: float) -> void:
	var b := B(); b.k = float(b.k) + dt
	_rg -= dt
	if _rg > 0.0: return
	_rg = 3.0
	var dirty := false
	for key in b.h.keys():
		if float(b.h[key]) > float(b.k): continue
		b.h.erase(key); dirty = true
		var sk := str(key)
		if sk.begins_with("g"): continue
		var tk: int = int(sk.substr(1)) if sk.begins_with("p") else int(sk)
		var x: int = tk % Wild.WSIZE; var z: int = tk / Wild.WSIZE
		if not sk.begins_with("p") and pieces_at(x, z).size() > 0: b.h[key] = float(b.k) + 600.0; continue   # something is built there: try again later
		sync_static()
		if g.wild and g.in_wild: g.wild.rebuild(x, z)
	if dirty: sync_static()


# ---------------------------------------------------------------- pickups: what you gather falls to the ground and flies to you

func drop(m: String, n: int, x: float, z: float) -> void:
	if n <= 0: return
	var b := B()
	if not g.in_wild or g.in_cave: give(m, n); return
	for d in b.d:
		if d[0] == m and absf(float(d[2]) - x) < 0.7 and absf(float(d[3]) - z) < 0.7: d[1] = int(d[1]) + n; d[4] = float(b.k) + 300.0; return
	var a := randf() * TAU; var r := 0.15 + randf() * 0.35
	b.d.append([m, n, snappedf(x + cos(a) * r, 0.01), snappedf(z + sin(a) * r, 0.01), float(b.k) + 300.0])
	if b.d.size() > 160: b.d.pop_front()


func _drop_node(m: String) -> MeshInstance3D:
	var c := Color(BMAT[m][1]); var how: Variant = DROPM.get(m, "rock_a"); var s := MeshInstance3D.new()
	if how is Array:
		var bm := BoxMesh.new(); bm.size = how[0]; s.mesh = bm; s.material_override = HouseKit.mat(how[1], c * float(how[2])); return s
	s.mesh = WorldArt.model(how)
	if how == "rock_a": s.material_override = HouseKit.mat("lands/frozen_rock", c * 2.2)
	elif how == "crystal_small": s.material_override = WorldArt.crystal_mat(c)
	if s.mesh != null: s.scale = Vector3.ONE * (0.42 / s.mesh.get_aabb().get_longest_axis_size())
	return s


func drop_tick(dt: float) -> void:
	var b := B(); var p = g.player
	var outside: bool = not g.in_wild or g.in_cave or Wild.deep
	var got := false
	for i in range(b.d.size() - 1, -1, -1):
		var d: Array = b.d[i]
		if outside: continue
		if float(d[4]) < float(b.k): b.d.remove_at(i); continue
		var dx: float = p.x - float(d[2]); var dz: float = p.z - float(d[3]); var r := Vector2(dx, dz).length()
		if r < 0.9 and not g.over:
			give(d[0], int(d[1])); g.pop_num(Vector3(float(d[2]), 1.1, float(d[3])), "+%d %s" % [int(d[1]), BMAT[d[0]][0]], Color(BMAT[d[0]][1]))
			b.d.remove_at(i); got = true; continue
		if r < 3.5:
			var k := minf(r, dt * (4.0 + 6.0 * (3.5 - r)))
			d[2] = float(d[2]) + dx / r * k; d[3] = float(d[3]) + dz / r * k
	var old := _drops; _drops = []   # told apart by which array it is, not by what is in it (as a dictionary's key it was a new drop, and a new box left hanging, every step it slid to you)
	if not outside:
		for d in b.d:
			if absf(float(d[2]) - p.x) > 50.0 or absf(float(d[3]) - p.z) > 50.0: continue
			var at := old.find_custom(func(q): return is_same(q[0], d))
			var s: MeshInstance3D = old.pop_at(at)[1] if at >= 0 else null
			if s == null:
				s = _drop_node(d[0]); add_child(s)
			_drops.append([d, s])
			s.position = Vector3(float(d[2]), Wild.gy(float(d[2]), float(d[3])) + 0.3 + sin(g.time * 3.3 + float(d[2]) * 3.0) * 0.06, float(d[3]))
			s.rotation.y += dt * 2.0
	for q in old: q[1].queue_free()
	if got: Sfx.play("coin", -16.0, 1.3)


# ---------------------------------------------------------------- base building (B5)

static func mx(x: float, y: float, z: float, rx := 0.0) -> Transform3D:
	return Transform3D(Basis.from_euler(Vector3(rx, 0, 0)), Vector3(x, y, z))

static func bx(w: float, h: float, d: float, x: float, y: float, z: float) -> Array:
	var m := BoxMesh.new(); m.size = Vector3(w, h, d); return [m, mx(x, y, z)]


## a piece's shape (bGeo), merged into one mesh
func geo(t: String, open := false) -> Mesh:
	var key := t + ("o" if open else "") + Art.tier()
	if _geo.has(key): return _geo[key]
	if KITS.has(t) and Interiors.tier_n() > 0: _geo[key] = _kit_mesh(t); return _geo[key]
	const H := 2.6
	var L: Array = []
	match t:
		"foundation": L = [bx(1, 0.32, 1, 0, 0.16, 0)]
		"floor": L = [bx(1, 0.1, 1, 0, 0.37, 0)]
		"wall": L = [bx(1, H, 0.3, 0, H / 2 + 0.3, 0)]
		"half": L = [bx(1, 1.2, 0.3, 0, 0.9, 0)]
		"doorway": L = [bx(0.24, H, 0.3, -0.38, H / 2 + 0.3, 0), bx(0.24, H, 0.3, 0.38, H / 2 + 0.3, 0), bx(1, 0.5, 0.3, 0, H + 0.05, 0)]
		"door": L = [bx(0.08, 2.1, 0.9, -0.46, 1.35, 0.45)] if open else [bx(0.86, 2.1, 0.12, 0, 1.35, 0), bx(0.9, 0.08, 0.14, 0, 1.85, 0), bx(0.9, 0.08, 0.14, 0, 0.85, 0)]
		"window": L = [bx(1, 1, 0.3, 0, 0.8, 0), bx(1, 0.7, 0.3, 0, H - 0.05, 0), bx(0.3, 0.9, 0.3, -0.35, 1.75, 0), bx(0.3, 0.9, 0.3, 0.35, 1.75, 0)]
		"gateway": L = [bx(0.4, H + 0.6, 0.5, -1.3, (H + 0.6) / 2 + 0.3, 0), bx(0.4, H + 0.6, 0.5, 1.3, (H + 0.6) / 2 + 0.3, 0), bx(3, 0.6, 0.5, 0, H + 0.6, 0)]
		"gate": L = [bx(0.1, 2.6, 1.1, -1.05, 1.6, 0.55), bx(0.1, 2.6, 1.1, 1.05, 1.6, 0.55)] if open else [bx(2.2, 2.6, 0.15, 0, 1.6, 0), bx(2.2, 0.12, 0.2, 0, 2.4, 0), bx(2.2, 0.12, 0.2, 0, 1.0, 0)]
		"pillar": L = [bx(0.4, H + 0.3, 0.4, 0, (H + 0.3) / 2 + 0.3, 0)]
		"ceiling": L = [bx(1, 0.16, 1, 0, H + 0.38, 0)]
		"roof": L = [bx(1.08, 0.2, 1.08, 0, H + 0.5, 0)]
		"sroof": var m := BoxMesh.new(); m.size = Vector3(1.1, 0.16, 1.45); L = [[m, mx(0, H + 0.9, 0, 0.78)]]
		"stairs": for i in 4: L.append(bx(1, 0.32 * (i + 1), 0.25, 0, 0.16 * (i + 1) + 0.3, 0.375 - i * 0.25))
		"fence": L = [bx(0.12, 1, 0.12, -0.44, 0.5, 0), bx(0.12, 1, 0.12, 0.44, 0.5, 0), bx(1, 0.1, 0.06, 0, 0.75, 0), bx(1, 0.1, 0.06, 0, 0.4, 0)]
		"fgate": L = [bx(0.06, 0.8, 0.9, -0.45, 0.55, 0.45)] if open else [bx(0.9, 0.1, 0.06, 0, 0.75, 0), bx(0.9, 0.1, 0.06, 0, 0.4, 0), bx(0.1, 0.8, 0.06, -0.4, 0.55, 0), bx(0.1, 0.8, 0.06, 0.4, 0.55, 0)]
		"torch": L = [bx(0.08, 1.3, 0.08, 0, 0.65, 0), bx(0.16, 0.2, 0.16, 0, 1.35, 0)]
		"lantern": L = [bx(0.08, 1.8, 0.08, 0, 0.9, 0), bx(0.5, 0.06, 0.06, 0.22, 1.8, 0)]
		"sign": L = [bx(0.1, 1.2, 0.1, 0, 0.6, 0), bx(0.9, 0.45, 0.06, 0, 1.25, 0)]
		"workbench": L = [bx(1, 0.1, 0.6, 0, 0.85, 0), bx(0.1, 0.8, 0.1, -0.42, 0.4, -0.22), bx(0.1, 0.8, 0.1, 0.42, 0.4, -0.22), bx(0.1, 0.8, 0.1, -0.42, 0.4, 0.22), bx(0.1, 0.8, 0.1, 0.42, 0.4, 0.22), bx(0.3, 0.2, 0.2, 0.2, 0.98, 0)]
		"smelter": L = [bx(0.9, 1.1, 0.9, 0, 0.55, 0), bx(0.6, 0.6, 0.6, 0, 1.4, 0), bx(0.3, 0.7, 0.3, 0, 2, 0)]
		"stonecutter": L = [bx(0.9, 0.8, 0.6, 0, 0.4, 0), bx(0.06, 0.5, 0.5, 0, 1.05, 0)]
		"craft": L = [bx(1, 0.12, 1, 0, 0.9, 0), bx(0.8, 0.84, 0.8, 0, 0.42, 0)]
		"anvil": L = [bx(0.4, 0.5, 0.4, 0, 0.25, 0), bx(0.7, 0.22, 0.3, 0, 0.6, 0), bx(0.25, 0.12, 0.2, 0.42, 0.64, 0)]
		"chest": L = [bx(0.8, 0.5, 0.55, 0, 0.25, 0), bx(0.82, 0.12, 0.57, 0, 0.56, 0)]
		"bed": L = [bx(0.9, 0.35, 1.9, 0, 0.18, 0.45), bx(0.8, 0.15, 0.4, 0, 0.42, -0.3), bx(0.9, 0.6, 0.1, 0, 0.3, -0.5)]
		"garden": L = [bx(1, 0.18, 1, 0, 0.09, 0)]
		"trophy": L = [bx(0.5, 0.2, 0.5, 0, 0.1, 0), bx(0.1, 1.4, 0.1, 0, 0.8, 0), bx(0.6, 0.5, 0.06, 0, 1.4, 0)]
		_: L = [bx(1, 1, 1, 0, 0.5, 0)]
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for q in L: st.append_from(q[0], 0, q[1])
	var mesh := st.commit()
	if t == "garden":   # dug earth inside its frame
		var e := SurfaceTool.new(); e.begin(Mesh.PRIMITIVE_TRIANGLES); var q := bx(0.86, 0.06, 0.86, 0, 0.17, 0); e.append_from(q[0], 0, q[1]); e.commit(mesh)
		mesh.surface_set_material(0, tier_mat("station_wood", "")); mesh.surface_set_material(1, HouseKit.mat("world/dirt", Color(1.15, 1.0, 0.86), true))
	_geo[key] = mesh
	return mesh


## a station's furniture model as one mesh that brings its own materials
func _kit_mesh(t: String) -> Mesh:
	var xf := Transform3D(Basis(), Vector3(0, -HomeKit.FLOOR, 0.45 if t == "bed" else 0.0))
	if t == "smelter": xf.basis = Basis.from_scale(Vector3(0.74, 0.95, 0.9))   # onto its one tile
	var n := Node3D.new(); Interiors.furniture(n, [{"k": KITS[t][0], "size": KITS[t][1], "xf": xf, "top": KITS[t][2]}])
	var out := ArrayMesh.new()
	for c in n.get_children():
		if not (c is MeshInstance3D): continue   # its flame
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, c.mesh.surface_get_arrays(0)); out.surface_set_material(out.get_surface_count() - 1, c.material_override)
	n.free()
	return out


## each tier's look; Land pieces take their land's own stone or wood (bTierMat)
func tier_mat(tr: String, ld: String) -> StandardMaterial3D:
	var key := ("sig_" + ld if tr == "sig" else tr) + "|" + Art.tier()
	if _mats.has(key): return _mats[key]
	var c: Color = Color({"thatch": "#e8c878", "wood": "#a8743e", "stone": "#b8b2a6", "metal": "#c8d0d8", "arcane": "#c8b0ff", "station_wood": "#8a5a32", "station_stone": "#7a7670"}.get(tr,
		{"plains": "#d8a060", "forest": "#8a7050", "frost": "#d8f0ff", "desert": "#f0d098", "hell": "#7a4a8a", "shattered": "#b0a0e0", "divine": "#ffffff", "wyrm": "#f0e4c8"}.get(ld, "#a8743e")))
	# the pack's own surfaces under a worn tint; the flat colours below are only the fallback
	var SETS := {"thatch": ["world/thatch", Color(2.1, 1.75, 1.15)], "arcane": ["world/ice", Color(1.15, 0.8, 1.3)], "wood": ["world/planks", "#c8b8a0"], "station_wood": ["world/planks", "#9a8a78"],
		"stone": ["world/town_stone", "#c8c4bc"], "station_stone": ["world/town_stone", "#9a968e"], "metal": ["world/iron", "#c8ccd0"]}
	var LANDS := {"plains": ["world/town_stone", "#d0b890"], "forest": ["world/old_timber", "#b8a888"], "frost": ["world/ice", "#d0e0ec"], "desert": ["lands/sandstone_cliff", "#e0d0b0"],
		"hell": ["world/lava_rock", "#b098b8"], "shattered": ["world/quarry_rock", "#b0a8d0"], "divine": ["world/marble", "#d8d0bc"], "wyrm": ["world/marble", "#c8bca0"]}
	var P = SETS.get(tr, LANDS.get(ld) if tr == "sig" else null)
	if P != null:
		var pm := Art.pack_material(P[0], Color(P[1]), true, true)
		if pm != null:
			if tr == "arcane":   # a faint light in the stone, brightest in its veins
				pm.emission_enabled = true; pm.emission = Color("#8a5ae0"); pm.emission_texture = pm.albedo_texture; pm.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY; pm.emission_energy_multiplier = 0.35
			_mats[key] = pm; return pm
	var m := StandardMaterial3D.new(); m.albedo_color = c; m.roughness = 0.85
	if tr == "metal": m.metallic = 0.5; m.roughness = 0.45
	if tr == "arcane": m.emission_enabled = true; m.emission = c * 0.25
	var tex: Texture2D = null
	var surf: String = {"thatch": "roof", "wood": "wood", "stone": "castle", "station_wood": "wood", "station_stone": "castle"}.get(tr, "")
	if surf != "" and ResourceLoader.exists("res://art/surf/%s_c.png" % surf): tex = load("res://art/surf/%s_c.png" % surf)
	if tex: m.albedo_texture = tex; m.uv1_triplanar = true; m.uv1_scale = Vector3(0.9, 0.9, 0.9)
	_mats[key] = m
	return m


func pieces_at(x: int, z: int) -> Array:
	var L: Array = []
	for P in B().p:
		if int(P[2]) == x and int(P[3]) == z: L.append(P)
		elif int(PIECE[P[0]][5]) > 1:
			for t in tiles_of(P):
				if t.x == x and t.y == z: L.append(P); break
	return L


## draw the pieces near you, one MultiMesh for each shape and look
func redraw() -> void:
	for k in _grp: _grp[k].queue_free()
	_grp = {}
	_dirty = false
	if not g.in_wild or g.in_cave or Wild.deep: return
	var p = g.player; _at0 = Vector2(p.x, p.z)
	var G := {}
	for P in B().p:
		if absf(float(P[2]) - p.x) > 160.0 or absf(float(P[3]) - p.z) > 160.0: continue
		var D: Array = PIECE[P[0]]
		var open: bool = D[1] == "d" and int(P[6]) == 1
		var ld := land(P[2], P[3]) if P[1] == "sig" else ""
		var key := "%s|%s|%s|%s" % [P[0], P[1], ld, "o" if open else ""]
		if not G.has(key): G[key] = []
		G[key].append(P)
	for key in G:
		var parts: PackedStringArray = key.split("|")
		var t: String = parts[0]
		var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = geo(t, parts[3] == "o")
		var L: Array = G[key]; mm.instance_count = L.size()
		for i in L.size():
			var P: Array = L[i]
			mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, int(P[4]) * PI / 2.0), Vector3(float(P[2]) + 0.5, Wild.gy(float(P[2]) + 0.5, float(P[3]) + 0.5), float(P[3]) + 0.5)))
		var mi := MultiMeshInstance3D.new(); mi.multimesh = mm
		if mm.mesh.surface_get_material(0) == null: mi.material_override = tier_mat(("station_stone" if t in ["smelter", "stonecutter", "anvil"] else "station_wood") if PIECE[t][1] == "s" else parts[1], parts[2])
		add_child(mi); _grp[key] = mi
	# torches and lanterns give a little light; signs show their words
	for P in B().p:
		if absf(float(P[2]) - p.x) > 60.0 or absf(float(P[3]) - p.z) > 60.0: continue
		var y0 := Wild.gy(float(P[2]) + 0.5, float(P[3]) + 0.5)
		if P[0] in ["torch", "lantern"]:
			var l := OmniLight3D.new(); l.light_color = Color("#ffa040"); l.light_energy = 1.2; l.omni_range = 5.0
			var a := int(P[4]) * PI / 2.0
			l.position = Vector3(float(P[2]) + 0.5 + (cos(a) * 0.42 if P[0] == "lantern" else 0.0), y0 + 1.5, float(P[3]) + 0.5 - (sin(a) * 0.42 if P[0] == "lantern" else 0.0))
			if P[0] == "lantern": HouseKit.lantern(l, Vector3(0, 0.05, 0))
			else: l.add_child(Dungeon.flame(0.3))
			add_child(l); _grp["light%d_%d" % [P[2], P[3]]] = l
		elif P[0] == "sign" and str(P[6]) != "" and str(P[6]) != "0":
			var sn := Node3D.new(); sn.position = Vector3(float(P[2]) + 0.5, y0 + 1.25, float(P[3]) + 0.5); sn.rotation.y = int(P[4]) * PI / 2.0   # painted on both faces of its board
			for side in [0.0, PI]:
				var lb := Label3D.new(); lb.font = UIFont.body(); lb.text = str(P[6]).left(24); lb.modulate = Color("#f6cf4e"); lb.outline_size = 6; lb.font_size = 40; lb.double_sided = false
				lb.pixel_size = minf(0.004, 0.84 / (lb.text.length() * 0.62 * 40.0)); lb.rotation.y = side; lb.position.z = 0.034 * cos(side); sn.add_child(lb)
			add_child(sn); _grp["sign%d_%d" % [P[2], P[3]]] = sn


func cost(t: String, tr: String, x: int, z: int) -> Dictionary:
	var D: Array = PIECE[t]
	if D[1] == "s": return STATIONS.get(t, {})
	var base: Dictionary = WALL[tr]; var c := {}
	var cut := 1.0 - minf(0.3, (blv() - 1) * 0.01)
	for k in base:
		var kk: String = BSIG.get(land(x, z), "stone") if k == "SIG" else k
		c[kk] = maxi(1, ceili(base[k] * D[2] * cut))
	return c


## where can this piece go? "" if it can (bCheck)
func check(t: String, tr: String, x: int, z: int, r: int) -> String:
	if not g.in_wild or g.in_cave or Wild.deep: return "Build out in the open world"
	var b := B(); var D: Array = PIECE[t]
	if b.p.size() >= LIMIT: return "Your base has reached %d pieces" % LIMIT
	if D[1] != "s" and blv() < int(TIERLV[tr]): return "%s pieces need Building %d" % [TIERN[tr], TIERLV[tr]]
	var tl := tiles_of([t, tr, x, z, r, 0, 0])
	for q in tl:
		var v: int = g.wild.tile(q.x, q.y)
		if v in [Wild.T_WATER, Wild.T_LAVA, Wild.T_CHASM, Wild.T_BRIDGE]: return "Not on water, lava or a chasm"
		if v in [Wild.T_KING, Wild.T_KOPEN, Wild.T_PLAZA, Wild.T_HWALL, Wild.T_HFLOOR]: return "Not inside a kingdom or town"
		if v == Wild.T_PATH: return "Too close to the road"
		if v != Wild.T_GRASS and v != Wild.T_FLOWER: return "Clear this spot first"
		var here := pieces_at(q.x, q.y)
		var ks: Array = here.map(func(P): return PIECE[P[0]][1])
		if D[1] == "f" and "f" in ks: return "There is already a floor here"
		if D[1] in ["w", "o", "d", "s", "x"] and ks.any(func(k): return k in ["w", "o", "d", "s", "x"]): return "Something already stands here"
		if D[1] == "c" and "c" in ks: return "There is already a ceiling here"
		if D[1] == "r" and "r" in ks: return "There is already a roof here"
		if int(D[3]) and Vector2(q.x + 0.5 - g.player.x, q.y + 0.5 - g.player.z).length() < 0.84: return "You are standing there"
	var rk := "%d,%d" % [x, z]
	if _road_k != rk:
		_road_k = rk; _road = ""
		for dz in range(-12, 13):
			for dx in range(-12, 13):
				var v2: int = g.wild.tile(x + dx, z + dz)
				if v2 == Wild.T_PATH or v2 == Wild.T_BRIDGE: _road = "Too close to the road"; break
				if v2 in [Wild.T_KING, Wild.T_KOPEN, Wild.T_PLAZA]: _road = "Too close to a kingdom"; break
			if _road != "": break
	if _road != "": return _road
	if int(D[4]):
		var has := func(tx: int, tz: int) -> bool: return pieces_at(tx, tz).any(func(P): return PIECE[P[0]][1] == "f" or P[0] == "pillar")
		for q in tl:
			if not (has.call(q.x, q.y) or has.call(q.x + 1, q.y) or has.call(q.x - 1, q.y) or has.call(q.x, q.y + 1) or has.call(q.x, q.y - 1)): return "Needs a foundation or pillar"
	if D[1] in ["c", "r"]:
		var ok := false
		for o in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			if pieces_at(x + o.x, z + o.y).any(func(P): return PIECE[P[0]][1] in ["w", "o", "d"]): ok = true; break
		if not ok: return "Needs a wall or pillar to rest on"
	return missing(cost(t, tr, x, z))


func place_at(x: int, z: int, sign_text := "") -> String:
	var w := check(pick, tier, x, z, rot)
	if w != "": Sfx.play("hurt", -16.0, 1.5); return w
	var b := B(); var c := cost(pick, tier, x, z)
	pay(c)
	var D: Array = PIECE[pick]
	var P := [pick, "wood" if D[1] == "s" else tier, x, z, rot, roundi(100.0 * (1 + TIERS.find(tier))), sign_text if pick == "sign" else 0]
	b.p.append(P)
	if pick == "bed": b.bed = {"x": x, "z": z}
	b.x.b = float(b.x.b) + (20.0 if D[1] == "s" else 10.0 * (1 + TIERS.find(tier)))
	_resolid(); _dirty = true
	Sfx.play("coin", -8.0, 0.8)
	g.quests.life_add("built")
	g.save_now()
	return ""


## what you're looking at in reach: the pieces on that tile (bAimPiece)
func aim_piece() -> Dictionary:
	var p = g.player; var f := fwd()
	var d := 0.6
	while d <= 3.0:
		var x := floori(p.x + f.x * d); var z := floori(p.z + f.y * d)
		var L := pieces_at(x, z)
		if not L.is_empty(): return {"x": x, "z": z, "L": L}
		d += 0.3
	return {}


## take a piece down: half its cost back (bDemolish)
func demolish() -> String:
	var t := aim_piece()
	if t.is_empty(): return ""
	var b := B(); var P: Array = t.L[t.L.size() - 1]; var k := "%d,%d" % [P[2], P[3]]
	if P[0] == "chest" and not (b.c.get(k, []) as Array).is_empty(): return "Empty the chest first."
	if P[0] == "trophy" and b.tr.has(k): return "Take the weapon off the stand first."
	if P[0] == "garden": b.gd.erase(k)
	var c := cost(P[0], P[1], P[2], P[3])
	for m in c: drop(m, floori(c[m] * 0.5), float(P[2]) + 0.5, float(P[3]) + 0.5)
	b.p.erase(P)
	if P[0] == "bed" and b.has("bed") and b.bed is Dictionary and int(b.bed.x) == int(P[2]) and int(b.bed.z) == int(P[3]): b.erase("bed"); b.erase("bedOn")
	_resolid(); _dirty = true
	g.save_now()
	return "%s taken down: half its cost back." % PIECE[P[0]][0]


func toggle_door() -> bool:
	var t := aim_piece()
	if t.is_empty(): return false
	for P in t.L:
		if PIECE[P[0]][1] == "d":
			P[6] = 0 if int(P[6]) == 1 else 1
			_resolid(); _dirty = true; Sfx.play("stairs", -12.0, 1.3); g.save_now()
			return true
	return false


func set_on(v: bool) -> void:
	if v and (not g.in_wild or g.in_cave or Wild.deep): g.say("You can only build out in the open world.", Color("#ff9a7a")); return
	on = v
	if on: g.say("Build mode: look where it goes and click. " + HELP, Color("#9fe4ff"))
	elif _ghost: _ghost.visible = false


func _ghost_tick(dt: float) -> void:
	if not on or not g.in_wild or g.in_cave or g.dying >= 0.0:
		if _ghost: _ghost.visible = false
		if on and (not g.in_wild or g.in_cave): on = false
		return
	var p = g.player; var f := fwd()
	var d := clampf(2.2 + (p.pitch + 0.2) * 3.0, 1.6, 4.2)
	var x := floori(p.x + f.x * d); var z := floori(p.z + f.y * d)
	var gk := "%s%d" % [pick, rot]
	if _ghost == null:
		_ghost = MeshInstance3D.new(); _gmat = StandardMaterial3D.new(); _gmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; _gmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_gmat.albedo_color = Color(0.25, 1, 0.38, 0.42); _gmat.no_depth_test = false; _ghost.material_override = _gmat; _ghost.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(_ghost)
	if _gk != gk: _ghost.mesh = geo(pick); _gk = gk
	_ghost.visible = true
	_ghost.position = Vector3(x + 0.5, Wild.gy(x + 0.5, z + 0.5), z + 0.5); _ghost.rotation.y = rot * PI / 2.0
	if at != Vector2i(x, z) or hold == 0.0: at = Vector2i(x, z); why = check(pick, tier, x, z, rot)
	_gmat.albedo_color = Color(1, 0.25, 0.25, 0.42) if why != "" else Color(0.25, 1, 0.38, 0.42)
	if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
		hold += dt
		if hold > 1.1:
			hold = 0.0; var m := demolish()
			if m != "": g.say(m, Color("#e8dcc0"))
	else: hold = 0.0


func _unhandled_input(e: InputEvent) -> void:
	if g == null or g.in_title or g.over or g.dying >= 0.0 or g.stations.visible or g.inv.visible: return
	if e is InputEventKey and e.pressed and not e.echo:
		if e.physical_keycode == KEY_B:
			if on: set_on(false)
			else: open_page()
			get_viewport().set_input_as_handled(); return
		if not on: return
		match e.physical_keycode:
			KEY_ESCAPE: set_on(false)
			KEY_R: rot = (rot + 1) % 4
			KEY_BRACKETRIGHT, KEY_BRACKETLEFT:
				var ks: Array = PIECE.keys(); var i := ks.find(pick)
				pick = ks[(i + (1 if e.physical_keycode == KEY_BRACKETRIGHT else ks.size() - 1)) % ks.size()]
			KEY_T: tier = TIERS[(TIERS.find(tier) + 1) % TIERS.size()]
			KEY_G: toggle_door()
			_: return
		at = Vector2i(-1, -1)
		get_viewport().set_input_as_handled()
	elif on and e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		if at.x >= 0:
			var w := place_at(at.x, at.y, "Your base" if pick == "sign" else "")
			if w != "": g.say(w, Color("#ff9a7a"))
			at = Vector2i(-1, -1)
		get_viewport().set_input_as_handled()


# ---------------------------------------------------------------- the stations (r_base2.js)

func station_aim() -> Array:
	if not g.in_wild or g.in_cave: return []
	var t := aim_piece()
	if t.is_empty(): return []
	for P in t.L:
		if BST.has(P[0]): return P
	return []


func near_station():
	if on: return null
	var P := station_aim()
	if P.is_empty():
		var t := aim_piece()
		if not t.is_empty() and t.L.any(func(q): return PIECE[q[0]][1] == "d"): return {"key": "bdoor", "n": "open or close the door"}
		return null
	return {"key": "bst", "P": P, "n": prompt(P)}


func prompt(P: Array) -> String:
	var b := B(); var k := "%d,%d" % [P[2], P[3]]
	match P[0]:
		"garden":
			var gd = b.gd.get(k)
			if gd == null: return "plant something"
			return ("harvest the " + CROP[gd.c].n) if ripe(gd) else "%s growing: %s" % [CROP[gd.c].n, left_txt(gd)]
		"trophy":
			if b.tr.has(k): return "take back the " + str(b.tr[k].get("name", "weapon"))
			var w = g.player.hot[g.player.hsel] if g.player.hsel < g.player.hot.size() else null
			return ("display your " + str(w.name)) if w != null and not w.get("fist", false) else "hold a weapon to display it"
		"chest": return "%s (%d/27)" % [BST.chest, (b.c.get(k, []) as Array).size()]
		"bed": return Aldmoor.bed_does(g)
	return BST[P[0]]


func use(s: Dictionary) -> void:
	if s.key == "bdoor": toggle_door(); return
	var P: Array = s.P; var k := "%d,%d" % [P[2], P[3]]
	match P[0]:
		"chest": ui_k = k; ui = "chest"; g.stations.open("base")
		"anvil": ui_k = k; ui = "anvil"; g.stations.open("base")
		"craft": g.forge_ui.open()
		"garden": garden(P)
		"trophy": trophy(P)
		"bed": sleep(P)


func grow(gd: Dictionary) -> float: return clampf((float(B().k) - float(gd.t)) / float(CROP.get(gd.c, CROP.flax).t), 0.0, 1.0)
func ripe(gd: Dictionary) -> bool: return grow(gd) >= 1.0
func left_txt(gd: Dictionary) -> String:
	var s := maxi(0, ceili(float(CROP.get(gd.c, CROP.flax).t) * (1.0 - grow(gd))))
	return ("%d min left" % ceili(s / 60.0)) if s >= 60 else ("%d s left" % s)


func garden(P: Array) -> void:
	var b := B(); var k := "%d,%d" % [P[2], P[3]]; var gd = b.gd.get(k)
	if gd != null and ripe(gd):
		var C: Dictionary = CROP.get(gd.c, CROP.flax)
		for m in C.y: drop(m, int(C.y[m]), float(P[2]) + 0.5, float(P[3]) + 0.5)
		b.gd.erase(k); b.x.g = float(b.x.g) + 8.0
		Sfx.play("coin", -8.0); g.say("You harvest the %s." % C.n, Color("#9ae07a")); _crop_sync(true); g.save_now(); return
	if gd != null: g.say("%s is still growing: %s." % [CROP[gd.c].n, left_txt(gd)], Color("#c8e0a8")); return
	ui_k = k; ui = "garden"; g.stations.open("base")


func plant(c: String) -> void:
	var b := B(); var C: Dictionary = CROP[c]
	if not has_all(C.cost): g.stations.say(missing(C.cost)); return
	pay(C.cost); b.gd[ui_k] = {"c": c, "t": float(b.k)}
	g.say("You plant %s." % C.n, Color("#9ae07a")); Sfx.play("chest", -12.0, 1.4)
	g.stations.close(); _crop_sync(true); g.save_now()


func trophy(P: Array) -> void:
	var b := B(); var k := "%d,%d" % [P[2], P[3]]; var p = g.player
	if b.tr.has(k):
		var it: Dictionary = b.tr[k]; b.tr.erase(k)
		if p.bag.size() < p.BAGMAX: p.bag.append(it)
		else: g.add_pickup("item", p.x, p.z, {"it": it})
		g.say("You take the %s back." % it.get("name", "weapon"), Color("#e8dcc0"))
	else:
		var w = p.hot[p.hsel] if p.hsel < p.hot.size() else null
		if w == null or w.get("fist", false): g.say("Hold a weapon to put it on display.", Color("#e8dcc0")); return
		if w.get("lock", false): g.say("That weapon is locked.", Color("#ff9a7a")); return
		p.hot[p.hsel] = null; b.tr[k] = w
		g.say("The %s is on display." % w.get("name", "weapon"), Color("#ffd860"))
	p.recompute(); Sfx.play("chest", -10.0); _troph_sync(true); g.save_now()


## the bed: Well Rested, and you wake here if you die in the wilds (b2Bed)
func sleep(P: Array) -> void:
	var b := B(); b.bed = {"x": int(P[2]), "z": int(P[3])}; b.bedOn = true
	g.say(Aldmoor.sleep(g) + " If you die in the wilds, you wake here.", Color("#c8d8ff"))
	g.save_now()


func bed_ok() -> bool:
	var b := B()
	if not b.get("bedOn", false) or not (b.get("bed") is Dictionary): return false
	return b.p.any(func(P): return P[0] == "bed" and int(P[2]) == int(b.bed.x) and int(P[3]) == int(b.bed.z))


func bed_at() -> Vector2: return Vector2(float(B().bed.x) + 0.5, float(B().bed.z) + 1.6)


func _crop_sync(force := false) -> void:
	var b := B(); var p = g.player; var seen := {}
	var out: bool = not g.in_wild or g.in_cave or Wild.deep
	if not out:
		for k in b.gd:
			var gd: Dictionary = b.gd[k]; var xy: PackedStringArray = str(k).split(",")
			var x := int(xy[0]); var z := int(xy[1])
			if absf(x - p.x) > 60.0 or absf(z - p.z) > 60.0: continue
			seen[k] = true
			var pr := grow(gd); var st := 4 if pr >= 1.0 else floori(pr * 4.0)
			var o = _crops.get(k)
			if o == null or o.st != st or o.c != gd.c or force:
				if o != null: o.n.queue_free()
				var n := _crop_mesh(gd.c, pr); n.position = Vector3(x + 0.5, Wild.gy(x + 0.5, z + 0.5) + 0.18, z + 0.5); n.scale = Vector3.ONE * (0.75 + 0.25 * minf(1.0, pr))
				add_child(n); _crops[k] = {"n": n, "st": st, "c": gd.c}
	for k in _crops.keys():
		if not seen.has(k): _crops[k].n.queue_free(); _crops.erase(k)


## what grows in a plot: the wild crops' own models, a tuft at first, fuller, then ripe
func _crop_mesh(c: String, pr: float) -> Node3D:
	var n := Node3D.new(); var kind := c if CROP.has(c) else "flax"; var one := kind == "sapling"
	for i in 1 if one else 4:
		var s := MeshInstance3D.new(); s.mesh = WorldArt.model("%s_stage%d" % [kind, 3 if pr >= 1.0 else (2 if pr >= 0.25 else 1)]); s.scale = Vector3.ONE * (0.7 if one else 0.62); s.rotation.y = i * 1.7
		if not one: s.position = Vector3((i % 2 - 0.5) * 0.44, 0, (i / 2 - 0.5) * 0.44)
		n.add_child(s)
	return n


func _troph_sync(force := false) -> void:
	var b := B(); var p = g.player; var seen := {}
	var out: bool = not g.in_wild or g.in_cave or Wild.deep
	if not out:
		for k in b.tr:
			var xy: PackedStringArray = str(k).split(","); var x := int(xy[0]); var z := int(xy[1])
			if absf(x - p.x) > 60.0 or absf(z - p.z) > 60.0: continue
			seen[k] = true
			var o = _troph.get(k)
			if o == null or o.it != b.tr[k] or force:
				if o != null: o.n.queue_free()
				var n := ItemArt.display_model(b.tr[k], 0.95) if b.tr[k] is Dictionary else null
				if n == null:   # no model of its own: a plain blade
					n = Node3D.new(); var mi := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = Vector3(0.08, 0.9, 0.08); mi.mesh = bm; mi.material_override = HouseKit.mat("world/iron", Color(1.5, 1.5, 1.6)); n.add_child(mi)
				n.position = Vector3(x + 0.5, Wild.gy(x + 0.5, z + 0.5) + 1.85, z + 0.5); add_child(n)
				_troph[k] = {"n": n, "it": b.tr[k]}
	for k in _troph.keys():
		if not seen.has(k): _troph[k].n.queue_free(); _troph.erase(k)


# ---------------------------------------------------------------- the gatherer gems (B3)

static func gem_tier(r: int) -> int: return [0, 0, 1, 2, 3, 4, 5, 5, 5, 5][clampi(r, 0, 9)]


## Stonecall breaks rocks and ore, Woodsplitter fells trees, Earthshaper clears 3 by 3 (bSpellGather). Yields 20% less.
func spell_gather(kind: String, tr: int, earth: bool) -> bool:
	if not g.in_wild or g.in_cave or Wild.deep: g.say("Gathering magic works out in the open world.", Color("#c890ff")); return false
	var p = g.player; var f := fwd()
	var want := func(k: String) -> bool:
		if kind == "woodsplit": return k == "tree"
		if kind == "stonecall": return k == "rock" or OREREQ.has(k)
		return k in ["tree", "rock", "bush", "peb", "log"] or OREREQ.has(k)
	var hit := {}
	var d := 1.0
	while d <= 8.0 and hit.is_empty():
		var x := floori(p.x + f.x * d); var z := floori(p.z + f.y * d); var k := kind_at(x, z)
		if k != "" and want.call(k): hit = {"x": x, "z": z, "k": k}
		d += 0.35
	if hit.is_empty(): g.say("Nothing to gather there.", Color("#c890ff")); return false
	var tl: Array = []
	if earth:
		for a in [-1, 0, 1]:
			for c in [-1, 0, 1]: tl.append(Vector2i(hit.x + a, hit.z + c))
	else: tl = [Vector2i(hit.x, hit.z)]
	var n := 0; var blocked := ""
	for q in tl:
		var k2 := kind_at(q.x, q.y)
		if k2 == "" or not want.call(k2): continue
		if int(node_of(k2)[2]) > tr: blocked = "Needs a %s gem or rarer" % BTIER[node_of(k2)[2]]; continue
		harvest({"x": q.x, "z": q.y, "k": k2}, tr, 0.8); n += 1
	if n > 0:
		g.fx_ring(Vector3(hit.x + 0.5, 0.05, hit.z + 0.5), 1.8 if earth else 0.9, Color(Wands.RGEM[kind][1]))
		return true
	if blocked != "": g.say(blocked, Color("#c890ff"))
	return false


## Earthshaper is found only as loot: sometimes from a boss out in the wilds
func on_kill(e) -> void:
	if not g.in_wild or e == null or not e.m.get("boss", false): return
	if randf() < 0.08:
		var gm := Wands.make_gem("earthshape", 3 + (1 if randf() < 0.3 else 0) + (1 if randf() < 0.1 else 0))
		g.add_pickup("item", e.x + 0.6, e.z, {"it": gm})


# ---------------------------------------------------------------- the Build page and the stations' pages (stations.gd mode "base")

func open_page() -> void:
	ui = "build"; bpage = 0; g.stations.open("base")


func near_kind(t: String) -> bool:
	if t == "hand": return true
	var p = g.player
	return B().p.any(func(P): return P[0] == t and absf(float(P[2]) + 0.5 - p.x) < 5.0 and absf(float(P[3]) + 0.5 - p.z) < 5.0)


func draw(s0, R: Rect2, x: float, y: float) -> void:
	match ui:
		"chest": _draw_chest(s0, R, x, y)
		"anvil": _draw_anvil(s0, R, x, y)
		"garden": _draw_garden(s0, R, x, y)
		_: _draw_build(s0, R, x, y)


func _draw_build(s0, R: Rect2, x: float, y: float) -> void:
	var b := B(); var W := R.size.x - 48
	y = s0.title(R, x, y, "Build", 24, Color("#ffe8b0"), "Gathering %d (+%d%% speed%s) · Building %d (costs -%d%%; Wood 1, Stone 10, Metal 25, Land 35, Arcane 45) · %d pieces of %d" % [glv(), (glv() - 1) * 2, (", +%d yield" % floori(glv() / 10.0)) if glv() >= 10 else "", blv(), mini(30, blv() - 1), b.p.size(), LIMIT], 13, Color("#a8a2b4"))
	for i in 3: s0._btn(Rect2(x + i * 150, y + 14, 140, 26), ["Stash and tools", "Refine", "Pieces"][i], "bdtab", i, true, bpage == i)
	y += 52
	match bpage:
		0:
			s0._txt(Vector2(x, y + 14), "Build Stash", 16, Color("#f6cf4e")); y += 24
			var cx := x; var any := false
			for k in BMAT:
				if have(k) <= 0: continue
				any = true
				var lab := "%s %d" % [BMAT[k][0], have(k)]; var w: float = s0.font.get_string_size(lab, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x + 26
				if cx + w > x + W: cx = x; y += 24
				UIKit.card(s0, Rect2(cx, y, w, 20), Color(1, 1, 1, 0.05)); s0.draw_rect(Rect2(cx + 4, y + 5, 10, 10), Color(BMAT[k][1]))
				s0._txt(Vector2(cx + 18, y + 15), lab, 13, Color("#efe6d6")); cx += w + 6
			if not any: s0._txt(Vector2(x, y + 15), "Empty. Hold attack on bushes, pebbles, logs, trees and rocks in the wilds to gather.", 13, Color("#a8a2b4"))
			y += 40
			s0._txt(Vector2(x, y), "Tools", 16, Color("#f6cf4e")); y += 10
			var i := 0
			for k in BTOOL:
				var cur: int = int(b.t[k].l) if b.t.has(k) else -1
				var r := Rect2(x + (i % 2) * (W / 2), y + (i / 2) * 64, W / 2 - 8, 58)
				UIKit.card(s0, r, Color(1, 1, 1, 0.04))
				s0._txt(r.position + Vector2(8, 18), ("%s %s · %d/%d" % [BTIER[cur], BTOOL[k], int(b.t[k].d), BDUR[cur]]) if cur >= 0 else "No " + BTOOL[k], 14, Color("#efe6d6") if cur >= 0 else Color("#7a7488"))
				if cur < 5:
					var TR: Array = TOOLR[cur + 1]
					s0._btn(Rect2(r.position.x + 8, r.position.y + 26, 250, 26), "Make %s %s" % [BTIER[cur + 1], BTOOL[k]], "bdtool", k, has_all(TR[1]) and near_kind(TR[0]))
					s0._txt(r.position + Vector2(268, 44), "%s · %s" % [cost_txt(TR[1]), "by hand" if TR[0] == "hand" else "at a " + TR[0]], 11, Color("#a8a2b4"))
				i += 1
			y += 140
			s0._txt(Vector2(x, y), "Your base", 16, Color("#f6cf4e")); y += 8
			s0._txt(Vector2(x, y + 14), ("Your bed is at %d, %d." % [b.bed.x, b.bed.z]) if b.get("bed") is Dictionary else "Build a Bed out in the wilds, sleep in it, and you can travel back to it from here.", 13, Color("#c8c2d4"))
			if b.get("bed") is Dictionary: s0._btn(Rect2(x, y + 24, 220, 28), "Travel to your bed", "bdgo", null, bed_ok())
			s0._txt(Vector2(x, y + 72), "Hold attack on a node to gather (bushes, pebbles and logs by hand; trees need a Hatchet, rocks a Pickaxe; look down at grass with a Sickle or Shovel). {key:build} opens this page; choose a piece to build it.", 12, Color("#8a8498"))
		1:
			s0._txt(Vector2(x, y + 14), "Refine and repair, by hand or near a Workbench, Smelter or Stonecutter you have built", 13, Color("#a8a2b4")); y += 26
			var i2 := 0
			for k in REFINE:
				var Rf: Array = REFINE[k]
				var r2 := Rect2(x + (i2 % 3) * (W / 3), y + (i2 / 3) * 58, W / 3 - 8, 52)
				s0._btn(Rect2(r2.position.x, r2.position.y, r2.size.x, 26), "%s%s" % [("%d " % Rf[2]) if int(Rf[2]) > 1 else "", BMAT[k][0]], "bdref", k, has_all(Rf[1]) and near_kind(Rf[0]) and g.player.mana >= float(Rf[3]))
				s0._txt(r2.position + Vector2(4, 44), "%s%s · %s" % [cost_txt(Rf[1]), (" + %d mana" % Rf[3]) if int(Rf[3]) > 0 else "", "by hand" if Rf[0] == "hand" else Rf[0]], 11, Color("#a8a2b4"))
				i2 += 1
			y += 3 * 58 + 10
			for k in b.t:
				var T: Dictionary = b.t[k]
				if int(T.d) >= BDUR[int(T.l)]: continue
				var c: Dictionary = REP[int(T.l)]
				s0._btn(Rect2(x, y, 420, 26), "Repair %s %s (%s)" % [BTIER[int(T.l)], BTOOL[k], cost_txt(c)], "bdfix", k, has_all(c) and (int(T.l) == 0 or near_kind("anvil")))
				y += 32
		2:
			var tx := x
			for t in TIERS:
				var ok := blv() >= int(TIERLV[t])
				s0._btn(Rect2(tx, y + 4, 110, 24), TIERN[t] + ("" if ok else " (%d)" % TIERLV[t]), "bdtier", t, ok, tier == t); tx += 116
			y += 40
			var px := floori(g.player.x); var pz := floori(g.player.z)
			var i3 := 0
			for k in PIECE:
				var r3 := Rect2(x + (i3 % 5) * (W / 5), y + (i3 / 5) * 52, W / 5 - 6, 46)
				s0._btn(Rect2(r3.position.x, r3.position.y, r3.size.x, 26), PIECE[k][0], "bdpick", k, true, pick == k)
				s0._txt(r3.position + Vector2(2, 40), cost_txt(cost(k, tier, px, pz)), 10, Color("#a8a2b4"))
				i3 += 1


func _draw_chest(s0, R: Rect2, x: float, y: float) -> void:
	var b := B(); var C: Array = b.c.get(ui_k, []); var p = g.player
	s0._txt(Vector2(x, y), "Storage Chest", 24, Color("#ffe8b0"))
	s0._txt(Vector2(x, y + 26), "Your pack: click an item to put it in", 13, Color("#a8a2b4"))
	s0._txt(Vector2(x + 560, y + 26), "The chest (%d/27): click an item to take it" % C.size(), 13, Color("#a8a2b4"))
	for i in p.bag.size():
		var r := Rect2(x + (i % 9) * 58, y + 36 + (i / 9) * 58, 54, 54)
		ItemDraw.slot(s0, p.bag[i], r); s0.buttons.append({"rect": r, "act": "bdput", "arg": i, "on": true})
	for i in range(C.size(), 27): UIKit.well(s0, Rect2(x + 560 + (i % 9) * 58, y + 36 + (i / 9) * 58, 54, 54), 0.6)   # the room left in it
	for i in C.size():
		var r2 := Rect2(x + 560 + (i % 9) * 58, y + 36 + (i / 9) * 58, 54, 54)
		ItemDraw.slot(s0, C[i], r2); s0.buttons.append({"rect": r2, "act": "bdtake", "arg": i, "on": true})
	s0._txt(Vector2(x, y + 60 + 58 * maxi(3, ceili(p.bag.size() / 9.0))), "Things in a chest stay safe when you die. A chest with things in it can't be taken down.", 12, Color("#8a8498"))


func _draw_anvil(s0, R: Rect2, x: float, y: float) -> void:
	var b := B()
	s0._txt(Vector2(x, y), "Anvil", 24, Color("#ffe8b0")); y += 30
	s0._txt(Vector2(x, y), "Tools wear out as you gather. Repairing brings them back to full.", 13, Color("#a8a2b4")); y += 14
	if b.t.is_empty(): s0._txt(Vector2(x, y + 16), "You have no tools yet.", 14, Color("#a8a2b4")); y += 30
	for k in b.t:
		var T: Dictionary = b.t[k]; var mx2: int = BDUR[int(T.l)]; var c: Dictionary = REP[int(T.l)]
		s0._txt(Vector2(x, y + 20), "%s %s  %d/%d" % [BTIER[int(T.l)], BTOOL[k], int(T.d), mx2], 15, Color("#efe6d6"))
		s0._btn(Rect2(x + 330, y + 2, 320, 26), "Full" if int(T.d) >= mx2 else "Repair: " + cost_txt(c), "bdfix", k, int(T.d) < mx2 and has_all(c))
		y += 34
	s0._btn(Rect2(x, y + 14, 320, 28), "Repair weapons and armour (the forge)", "bdforge")


func _draw_garden(s0, R: Rect2, x: float, y: float) -> void:
	s0._txt(Vector2(x, y), "Garden Plot", 24, Color("#ffe8b0")); y += 30
	s0._txt(Vector2(x, y), "Plant one crop. It grows while you play, wherever you are.", 13, Color("#a8a2b4")); y += 16
	for c in CROP:
		var C: Dictionary = CROP[c]
		s0._txt(Vector2(x, y + 20), "%s · plant: %s · grows in %d min · gives %s" % [C.n, cost_txt(C.cost), roundi(C.t / 60.0), cost_txt(C.y)], 14, Color("#efe6d6"))
		s0._btn(Rect2(x + 660, y + 2, 120, 26), "Plant", "bdplant", c, has_all(C.cost))
		y += 34


func act(s0, a: String, arg) -> void:
	var b := B(); var p = g.player
	match a:
		"bdtab": bpage = int(arg)
		"bdtool":
			var cur: int = int(b.t[arg].l) if b.t.has(arg) else -1
			if cur >= 5: return
			var TR: Array = TOOLR[cur + 1]
			if not has_all(TR[1]) or not near_kind(TR[0]): s0.say(missing(TR[1]) if not has_all(TR[1]) else "Build a %s and stand near it." % TR[0]); return
			pay(TR[1]); b.t[arg] = {"l": cur + 1, "d": BDUR[cur + 1]}
			s0.say("%s %s ready. Hold attack on a node to use it." % [BTIER[cur + 1], BTOOL[arg]], Color("#9ae07a")); Sfx.play("stairs", -6.0)
		"bdfix":
			var T: Dictionary = b.t.get(arg, {})
			if T.is_empty(): return
			var c: Dictionary = REP[int(T.l)]
			if not has_all(c): s0.say(missing(c)); return
			pay(c); T.d = BDUR[int(T.l)]; s0.say("%s %s repaired." % [BTIER[int(T.l)], BTOOL[arg]], Color("#9ae07a")); Sfx.play("hit", -8.0)
		"bdref":
			var Rf: Array = REFINE[arg]
			if not has_all(Rf[1]) or not near_kind(Rf[0]): s0.say(missing(Rf[1]) if not has_all(Rf[1]) else "Build a %s and stand near it." % Rf[0]); return
			if p.mana < float(Rf[3]): s0.say("Not enough mana."); return
			p.mana -= float(Rf[3]); pay(Rf[1]); give(arg, int(Rf[2])); Sfx.play("coin", -12.0, 1.2)
		"bdtier": tier = arg
		"bdpick":
			pick = arg
			if g.in_wild and not g.in_cave: s0.close(); set_on(true)
			else: s0.say("Choose where to build it out in the open world.", Color("#9fe4ff"))
		"bdgo":
			if not bed_ok(): return
			s0.close()
			if not g.in_wild: g.enter_wild(bed_at())
			else: p.x = bed_at().x; p.z = bed_at().y
			g.say("You travel back to your bed.", Color("#c8d8ff"))
		"bdput":
			var C: Array = b.c.get(ui_k, []); b.c[ui_k] = C
			var it = p.bag[arg] if int(arg) < p.bag.size() else null
			if it == null: return
			if it.get("lock", false): s0.say("That item is locked."); return
			if C.size() >= 27: s0.say("The chest is full."); return
			p.bag.remove_at(arg); C.append(it)
		"bdtake":
			var C2: Array = b.c.get(ui_k, [])
			if int(arg) >= C2.size(): return
			if p.bag.size() >= p.BAGMAX: s0.say("Your pack is full."); return
			p.bag.append(C2[arg]); C2.remove_at(arg)
		"bdplant": plant(arg)
		"bdforge": s0.close(); g.forge_ui.open()
	g.save_now()


# ---------------------------------------------------------------- the HUD: the gathering ring, the ghost's label, the tool belt

func draw_hud(h, V: Vector2) -> void:
	if not g.in_wild or g.in_cave: return
	var c := V / 2.0
	if not ring.is_empty():
		h.draw_arc(c, 26, 0, TAU, 40, Color(0, 0, 0, 0.5), 7.0)
		if float(ring.f) > 0.0: h.draw_arc(c, 26, -PI / 2, -PI / 2 + TAU * float(ring.f), 40, Color("#f6cf4e"), 5.0)
		h._txt(c + Vector2(0, 54), str(ring.txt), 14, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, 0)
	if on and not h.click:   # (that card's own words lie there)
		var D: Array = PIECE[pick]
		var t1 := "%s%s · %s" % ["" if D[1] == "s" else TIERN[tier] + " ", D[0], cost_txt(cost(pick, tier, at.x, at.y)) if at.x >= 0 else ""]
		var y: float = V.y - 32.0 - h._up   # above the chosen slot's name, the EXP that floats up and, on a narrow page, your gear
		UIKit.panel(h, Rect2(c.x - 330, y - 170, 660, 62), "plate", false, float(UIKit.C().get("plate_alpha", 0.85)))   # the game's smoky plate (task #30)
		h._txt(Vector2(c.x, y - 150), t1, 15, Color("#ffcf6a"), HORIZONTAL_ALIGNMENT_CENTER, 0)
		h._txt(Vector2(c.x, y - 132), why if why != "" else "Click to place", 14, Color("#ff8a7a") if why != "" else Color("#8aff9a"), HORIZONTAL_ALIGNMENT_CENTER, 0)
		h._txt(Vector2(c.x, y - 114), Final.keys(HELP), 11, Color("#a8b8d0"), HORIZONTAL_ALIGNMENT_CENTER, 0)
	# the tool belt, on the stack at the bottom left (beside the hotbar it lay under the weapon cards)
	var b := B(); var ks: Array = ["hatchet", "pick", "sickle", "shovel"].filter(func(k): return b.t.has(k))
	if ks.is_empty() or (on and V.x < 1110.0): return   # (there the building plate reaches over it)
	var x0 := 24.0; var tip: Rect2 = g.hints.plate_rect(V)
	var y0: float = (minf(h._fx_y, tip.position.y) if tip.has_area() and tip.position.x < x0 + ks.size() * 47.0 else h._fx_y) - 52.0   # over a wide tip on a small screen
	h._fx_y = y0
	for i in ks.size():
		var k: String = ks[i]; var T: Dictionary = b.t[k]
		var r := Rect2(x0 + i * 47, y0, 44, 44)
		UIKit.card(h, r, Color(0.05, 0.04, 0.03, 0.72))
		h.draw_rect(r, Color("#ffd36a") if ring.get("tool", "") == k else Color("#5a4a38"), false, 2.0)
		h._txt(r.position + Vector2(4, 11), BTIER[int(T.l)][0], 9, Color("#d8c8a8"))
		var ti := ItemArt.tool_icon(k)   # the art pack's tool icon (Batch 5), tinted by the tool's tier
		if ti != null: h.draw_texture_rect(ItemArt.soft(ti), r.grow(-5), false, Color(["#c8c8d0", "#f0b080", "#e0e4ea", "#ffffff", "#c8f0ff", "#e0c8ff"][int(T.l)]))
		else: h._txt(r.get_center() + Vector2(0, 6), {"hatchet": "🪓", "pick": "⛏", "sickle": "☾", "shovel": "⚒"}[k], 18, Color(["#8a8a94", "#d0844a", "#b8bcc4", "#d8dee6", "#9ae0ff", "#b890ff"][int(T.l)]), HORIZONTAL_ALIGNMENT_CENTER, 0)
		var f: float = clampf(float(T.d) / BDUR[int(T.l)], 0.0, 1.0)
		h.draw_rect(Rect2(r.position.x + 3, r.end.y - 6, 38, 3), Color("#222222"))
		h.draw_rect(Rect2(r.position.x + 3, r.end.y - 6, 38 * f, 3), Color("#7ad86a") if f > 0.5 else (Color("#e0c050") if f > 0.2 else Color("#e0604a")))


# ---------------------------------------------------------------- every frame

func tick(dt: float) -> void:
	if g.prog != _prog: sync_static(); _dirty = true; on = false
	regrow_tick(dt)
	drop_tick(dt)
	var holding: bool = (g.player.pad_fire or (Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT))) and not g.stations.visible
	gather_tick(dt, holding)
	_ghost_tick(dt)
	var p = g.player
	var out: bool = not g.in_wild or g.in_cave or Wild.deep
	if out:
		if not _grp.is_empty(): for k in _grp: _grp[k].queue_free()
		if not _grp.is_empty(): _grp = {}
		_dirty = true
	elif _dirty or Vector2(p.x, p.z).distance_to(_at0) > 50.0: redraw(); _crop_sync(true); _troph_sync(true)
	_rg2 -= dt
	if _rg2 <= 0.0: _rg2 = 1.0; _crop_sync(); _troph_sync()
	for k in _troph: _troph[k].n.rotation.y += dt * 0.6
