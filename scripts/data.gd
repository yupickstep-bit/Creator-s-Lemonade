extends Node
## Game data ported from the JavaScript version (index.html): rarities, elements,
## weapon patterns, the monster bodies and how the 100+ monsters are built from them,
## bosses, biomes and the difficulty curve. Names and numbers are kept identical.

const RN := ["Common", "Uncommon", "Rare", "Epic", "Legendary", "Mythic", "Satanic", "Divine", "Mythical", "Special"]
const RC := ["#c9c4d4", "#5fd35f", "#4aa8ff", "#c46bff", "#ffb52e", "#ff4d6d", "#ff2a1a", "#fff3a0", "#40f0ff", "#ff6af0"]

const EL := {
	"fire": {"n": "Ember", "c": "#ff6a2a", "d": "Burns for 3s"},
	"frost": {"n": "Frost", "c": "#7fd8ff", "d": "Slows foes by half"},
	"poison": {"n": "Venom", "c": "#8be04e", "d": "Stacking poison"},
	"shock": {"n": "Storm", "c": "#ffe14d", "d": "Arcs to a nearby foe"},
	"holy": {"n": "Holy", "c": "#fff3b0", "d": "Heals you on hit"},
	"void": {"n": "Void", "c": "#b07cff", "d": "20% chance to hit twice as hard"},
}

## attack patterns: base damage and cooldown (seconds)
const PATS := {
	"slash": {"n": "Blade", "dmg": 16, "cd": 0.8},
	"orbit": {"n": "Orbiter", "dmg": 7, "cd": 0.3},
	"spear": {"n": "Lance", "dmg": 22, "cd": 1.1},
	"scatter": {"n": "Scatter", "dmg": 6, "cd": 1.0},
	"bolt": {"n": "Staff", "dmg": 11, "cd": 0.6},
	"nova": {"n": "Tome", "dmg": 20, "cd": 2.0},
	"chain": {"n": "Rod", "dmg": 10, "cd": 1.3},
	"meteor": {"n": "Meteor", "dmg": 30, "cd": 2.4},
	"whip": {"n": "Lash", "dmg": 13, "cd": 0.75},
	"dagger": {"n": "Dagger", "dmg": 8, "cd": 0.35, "crit": 0.15},
	"hammer": {"n": "Maul", "dmg": 34, "cd": 1.8},
	"bow": {"n": "Bow", "dmg": 18, "cd": 0.9, "crit": 0.08},
	"boomerang": {"n": "Glaive", "dmg": 12, "cd": 1.2},
	"shuriken": {"n": "Throwing Star", "dmg": 7, "cd": 0.9},
	"beam": {"n": "Beam", "dmg": 9, "cd": 0.5},
	"flask": {"n": "Flask", "dmg": 7, "cd": 2.0},
	"aura": {"n": "Aura", "dmg": 5, "cd": 0.45},
	"siphon": {"n": "Siphon", "dmg": 9, "cd": 0.7},
	"fist": {"n": "Fists", "dmg": 7, "cd": 0.42},
}

const BODY := {
	"slime": {"n": "Slime", "c": "#5fbf6a", "hp": 28, "s": 0.55, "shot": "single", "rate": 2.2, "dmg": 8},
	"bat": {"n": "Bat", "c": "#9b6bd6", "hp": 16, "s": 0.6, "fly": true, "shot": "single", "rate": 1.7, "dmg": 6},
	"shroom": {"n": "Sporecap", "c": "#d9674e", "hp": 34, "s": 0.95, "shot": "spread", "rate": 2.6, "dmg": 7},
	"skull": {"n": "Skull", "c": "#e8e2cf", "hp": 30, "s": 0.7, "fly": true, "shot": "burst", "rate": 2.5, "dmg": 6},
	"eye": {"n": "Gazer", "c": "#f0e6e0", "hp": 40, "s": 0.9, "fly": true, "shot": "homing", "rate": 2.8, "dmg": 10},
	"wisp": {"n": "Wisp", "c": "#7fe0ff", "hp": 24, "s": 0.65, "fly": true, "shot": "burst", "rate": 2.1, "dmg": 6},
	"ghost": {"n": "Shade", "c": "#cfd6ff", "hp": 44, "s": 1.0, "fly": true, "shot": "spread", "rate": 2.4, "dmg": 9},
	"spider": {"n": "Crawler", "c": "#5a4660", "hp": 50, "s": 0.95, "shot": "spread", "rate": 2.2, "dmg": 8},
	"imp": {"n": "Imp", "c": "#d6453a", "hp": 48, "s": 0.85, "shot": "burst", "rate": 2.3, "dmg": 8},
	"worm": {"n": "Burrower", "c": "#c99a6b", "hp": 80, "s": 1.3, "shot": "ring", "rate": 3.4, "dmg": 9},
	"cultist": {"n": "Cultist", "c": "#5b3a7a", "hp": 60, "s": 1.1, "shot": "homing", "rate": 2.3, "dmg": 11},
	"golem": {"n": "Golem", "c": "#8a8f9a", "hp": 160, "s": 1.5, "shot": "ring", "rate": 3.0, "dmg": 12},
	"knight": {"n": "Knight", "c": "#b23a48", "hp": 70, "s": 1.0, "shot": "single", "rate": 2.0, "dmg": 12, "minF": 3},
}
const WEAK := {
	"goblin": {"n": "Goblin", "c": "#6e9a3e", "hp": 20, "s": 0.8, "shot": "single", "rate": 2.6, "dmg": 5, "minF": 1},
	"gnome": {"n": "Gnome", "c": "#4a6ab0", "hp": 14, "s": 0.62, "shot": "single", "rate": 2.2, "dmg": 4, "minF": 1},
	"kobold": {"n": "Kobold", "c": "#c8743a", "hp": 18, "s": 0.75, "shot": "spread", "rate": 2.9, "dmg": 4, "minF": 1},
	"rat": {"n": "Giant Rat", "c": "#7a7068", "hp": 10, "s": 0.55, "shot": "single", "rate": 3.0, "dmg": 3, "minF": 1},
	"beetle": {"n": "Cave Beetle", "c": "#3e4a5e", "hp": 26, "s": 0.6, "shot": "single", "rate": 3.0, "dmg": 4, "minF": 1},
}
## movement style and speed (tiles per second): the defaults; data/monster_speed.json "bodies" is read over them at
## start (_load_speed), so tune the numbers there
const AI_DEF := {
	"knight": ["charger", 2.2], "slime": ["hop", 2.4], "bat": ["swoop", 3.6], "spider": ["skitter", 3.0],
	"worm": ["burrow", 2.6], "golem": ["brute", 1.15], "imp": ["skirmish", 2.6], "shroom": ["creep", 1.0],
	"skull": ["orbit", 2.6], "eye": ["hover", 1.8], "wisp": ["blink", 2.0], "ghost": ["phase", 1.6],
	"cultist": ["kite", 2.2], "dragon": ["flyer", 2.0], "orc": ["chase", 2.4], "minotaur": ["charger", 2.0],
	"lich": ["blink", 1.8], "troll": ["brute", 1.4], "spiderq": ["skitter", 2.6], "dknight": ["charger", 2.0],
	"demon": ["blink", 1.8], "tyrant": ["brute", 1.5],
	"goblin": ["juke", 2.9], "gnome": ["flee", 2.5], "kobold": ["flank", 2.6], "rat": ["scurry", 3.4], "beetle": ["roll", 2.1],
}
var AI: Dictionary = AI_DEF.duplicate(true)
var SPEED: Dictionary = {}     # data/monster_speed.json: bodies, elder_k, boss_k, moves (bursts), fauna
var MT: Dictionary = {}        # data/monsters.json "_tune": named bosses, contact damage, attack rates, the gnome's stash


## monster and wildlife speeds from data/monster_speed.json (a missing file or body keeps the defaults above)
func _load_speed() -> void:
	var f := FileAccess.open("res://data/monster_speed.json", FileAccess.READ)
	if f == null: return
	var d = JSON.parse_string(f.get_as_text())
	if not (d is Dictionary): return
	SPEED = d
	var B: Dictionary = SPEED.get("bodies", {})
	for b in B:
		var row = B[b]
		if row is Array and (row as Array).size() >= 2: AI[b] = [str(row[0]), float(row[1])]


## the Depths' fight numbers from data/monsters.json "_tune" (a missing file or key keeps the defaults)
func _load_tune() -> void:
	var f := FileAccess.open("res://data/monsters.json", FileAccess.READ)
	var d = JSON.parse_string(f.get_as_text()) if f != null else null
	if d is Dictionary and d.get("_tune") is Dictionary: MT = d._tune


func mt(k: String, def: Variant) -> Variant:
	return MT.get(k, def)


## a body's contact damage, times its dmg (monsters.json _tune.touch)
func touch_k(body: String) -> float:
	var T: Dictionary = MT.get("touch", {})
	return float(T.get("k", 1.2)) * float((T.get("bodies", {}) as Dictionary).get(body, 1.0))


## the n-th named boss's multiplier (n from 0): its own value, else the last one
func boss_k(key: String, n: int, def: float) -> float:
	var L: Array = (MT.get("named_boss", {}) as Dictionary).get(key, [])
	return float(L[clampi(n, 0, L.size() - 1)]) if not L.is_empty() else def


## the health of a Depths boss as it stands on its floor. kind: "lord", "named" or "colossus" (monsters.json _tune.boss_hp:
## points of [floor, health]). Between two points it grows by the same factor every floor, so it never falls; below the
## last one it goes on as the monsters' own does (diff)
func boss_hp(kind: String, floor_n: int) -> float:
	var L: Array = (MT["boss_hp"] as Dictionary)[kind]
	var i := 1
	while i < L.size() - 1 and floor_n > int(L[i][0]): i += 1
	var a: Array = L[i - 1]; var b: Array = L[i]
	if floor_n > int(b[0]): return float(b[1]) * diff(floor_n) / diff(int(b[0]))
	return float(a[1]) * pow(float(b[1]) / float(a[1]), (floor_n - float(a[0])) / (float(b[0]) - float(a[0])))


## a burst-move number (charge_v, leap_v, roll_v, zig_fwd, zig_side, under_k, hop_k), or a top-level one (elder_k, boss_k)
func mv(k: String, def: float) -> float:
	var M: Dictionary = SPEED.get("moves", {})
	if M.has(k): return float(M[k])
	return float(SPEED.get(k, def))


## a wild animal's speed: fauna_v("flee", "deer", 6.5)
func fauna_v(group: String, k: String, def: float) -> float:
	var F: Dictionary = SPEED.get("fauna", {})
	return float((F.get(group, {}) as Dictionary).get(k, def))
## each body's attacks, used in turn (port of KIT). Bosses cycle through their list.
const KIT := {
	"slime": ["acid"], "bat": ["screech"], "shroom": ["spores"], "skull": ["bone"], "eye": ["laser"], "wisp": ["spiral"],
	"ghost": ["wail"], "spider": ["web"], "imp": ["fireball"], "worm": ["fissure"], "cultist": ["runes"], "golem": ["boulder"],
	"knight": ["charge", "slash"], "goblin": ["dagger"], "gnome": ["mine"], "kobold": ["sling"], "rat": ["pounce"], "beetle": ["roll"],
	"dragon": ["flame", "fireballs", "flame", "ring"], "orc": ["axe", "slam", "axe", "warcry"], "minotaur": ["charge", "stomp", "charge", "spread5"],
	"lich": ["raise", "spiral", "runes", "ring"], "troll": ["boulder", "quake", "boulder", "slam"], "spiderq": ["web3", "brood", "spores", "spread5"],
	"dknight": ["slash", "charge", "runes", "slash"], "demon": ["flame", "meteors", "hellfire", "ring"], "tyrant": ["flame", "quake", "meteors", "slam", "raise"],
}

const VARS := [
	{"p": "", "el": ""}, {"p": "Ember", "el": "fire"}, {"p": "Rime", "el": "frost"}, {"p": "Bog", "el": "poison"},
	{"p": "Storm", "el": "shock"}, {"p": "Umbral", "el": "void"}, {"p": "Radiant", "el": "holy"}, {"p": "Elder", "el": "", "elder": true},
]
const UPG := {"single": "spread", "spread": "burst", "burst": "ring", "homing": "ring", "ring": "ring"}
const BOSS_DEFS := [
	{"name": "Cinderwing the Dragon", "body": "dragon", "c": "#8e1a1a", "el": "fire"},
	{"name": "Gorrak the Orc Warlord", "body": "orc", "c": "#5e8a3a", "el": ""},
	{"name": "Bloodhorn the Minotaur", "body": "minotaur", "c": "#6e4a2c", "el": ""},
	{"name": "Morvane the Lich King", "body": "lich", "c": "#3a2050", "el": "void"},
	{"name": "Mossjaw the Cave Troll", "body": "troll", "c": "#6a7c84", "el": "poison"},
	{"name": "Queen Vexthra", "body": "spiderq", "c": "#3a2a44", "el": "poison"},
	{"name": "Sir Malgrave the Death Knight", "body": "dknight", "c": "#2e2c38", "el": "void"},
	{"name": "Azgoroth the Demon Lord", "body": "demon", "c": "#8a1a1c", "el": "fire"},
]
const GFIRST := ["Grak", "Vorn", "Mire", "Skarn", "Ulth", "Brog", "Zeth", "Krull"]

const BIOMES := [
	{"n": "the Dungeon", "wall": "#ffffff", "floor": "#ffffff", "ceil": "#ffffff", "fog": "#0a0806", "hemi": "#8a7458"},
	{"n": "the Crypt", "wall": "#aab4c8", "floor": "#98a2b4", "ceil": "#9098a8", "fog": "#07080e", "hemi": "#6878a0", "el": "void", "bodies": ["skull", "ghost", "wisp", "cultist"]},
	{"n": "the Lava Caves", "wall": "#d88a70", "floor": "#c87058", "ceil": "#a05040", "fog": "#1a0603", "hemi": "#b0502a", "el": "fire", "bodies": ["imp", "worm", "golem"]},
	{"n": "the Flooded Ruins", "wall": "#8cb8a4", "floor": "#7aa894", "ceil": "#6a9484", "fog": "#03100b", "hemi": "#4a8a6a", "el": "poison", "bodies": ["slime", "shroom", "spider", "beetle"]},
	{"n": "the Ice Cavern", "wall": "#c4dcf4", "floor": "#d4e6f6", "ceil": "#b0c8e0", "fog": "#0a1220", "hemi": "#90b4dc", "el": "frost", "bodies": ["wisp", "golem", "ghost"]},
]

## stacking effects from trinkets (PROC): short name, colour, max stacks, seconds
const PROC := {
	"burn": {"s": "Bu", "n": "Burn", "c": "#ff7a3a", "cap": 10, "t": 4.0},
	"poison": {"s": "Po", "n": "Poison", "c": "#8be04e", "cap": 15, "t": 7.0},
	"bleed": {"s": "Bl", "n": "Bleed", "c": "#e04050", "cap": 10, "t": 5.0},
	"slow": {"s": "Ch", "n": "Chill", "c": "#9fe4ff", "cap": 6, "t": 3.0},
	"shock": {"s": "St", "n": "Static", "c": "#ffe14d", "cap": 5, "t": 6.0},
	"freeze": {"s": "Fr", "n": "Frost", "c": "#bfeaff", "cap": 4, "t": 4.0},
	"weaken": {"s": "Ex", "n": "Expose", "c": "#ffb0e0", "cap": 8, "t": 5.0},
	"sap": {"s": "Sa", "n": "Sap", "c": "#c9a0ff", "cap": 8, "t": 5.0},
}
## which effect kinds bosses shrug off, and which are shortened on them
const BOSSIMM := ["charm", "berserk", "flee", "exile", "sleep", "suspend", "levit", "insane", "panic"]
const NOCTL := ["stun", "freeze", "root", "slow", "knock", "pull", "stagger", "levit", "cripple", "sleep", "rate", "suspend", "rand", "charm", "flee", "berserk", "taunt", "insane", "halluc", "panic", "inacc", "single", "nightmare", "madness", "blind", "deaf", "silence", "exhaust", "fumble", "disarm", "exile"]
const CTL := ["stun", "freeze", "root", "slow", "cripple", "rate", "rand", "taunt", "nightmare", "disarm", "silence", "exhaust"]
const DOTM := ["dot", "grow", "move", "corrode", "frost", "chain", "disease", "necro", "leech", "soul", "insane", "nightmare"]

var IT: Dictionary = {}        # armor, trinkets, tribes, modifiers, gems, abilities (items.json)
var FXD: Dictionary = {}       # the named effects (enchantments), port of FXD
var FXK: Array = []
var MONS: Array = []
var BOSSES: Array = []
var WEAPONS: Array = []


func _ready() -> void:
	_load_speed()
	_load_tune()
	_build_mons()
	var f := FileAccess.open("res://data/weapons.json", FileAccess.READ)
	if f:
		WEAPONS = JSON.parse_string(f.get_as_text())
		_add_two_handed()
	var f2 := FileAccess.open("res://data/effects.json", FileAccess.READ)
	if f2:
		var all: Dictionary = JSON.parse_string(f2.get_as_text())
		# the JS game removes the I and S groups at load; only D, M and W are used
		for k in all:
			if all[k].cat in ["D", "M", "W"]:
				var F: Dictionary = all[k]
				var c := Color(F.c)
				F.tint = c.lerp(Color.WHITE, 0.45)
				FXD[k] = F
		FXK = FXD.keys()
	var f3 := FileAccess.open("res://data/items.json", FileAccess.READ)
	if f3:
		IT = JSON.parse_string(f3.get_as_text())
	_ready_gear()
	Wands.setup_db()   # gemstones and the eight wand woods (BATCH 4)
	Forge.setup_db()   # forged armor's kinds (v126)


func _add_body(b: String, bi: int) -> void:
	var B: Dictionary = BODY[b] if BODY.has(b) else WEAK[b]
	for vi in VARS.size():
		var v: Dictionary = VARS[vi]
		var elder: bool = v.get("elder", false)
		var el: String = v["el"]
		var base_min: int = B["minF"] if B.has("minF") else 1 + int(floor(bi * 0.8))
		var extra: int = 0 if vi == 0 else (1 + (vi - 1) % 3 if vi < 7 else 4)
		MONS.append({
			"body": b, "name": (v["p"] + " " if v["p"] != "" else "") + B["n"], "el": el, "elder": elder,
			"c": EL[el]["c"] if el != "" else ("#3c3346" if elder else B["c"]),
			"acc": "#ffcf4d" if elder else ("#ffffff" if el != "" else "#ff4d4d"),
			"hp": B["hp"] * (2.6 if elder else (1.15 if el != "" else 1.0)),
			"s": B["s"] * (1.25 if elder else 1.0), "fly": B.get("fly", false),
			"shot": UPG[B["shot"]] if elder else B["shot"],
			"rate": B["rate"] * (0.8 if elder else 1.0), "dmg": B["dmg"] * (1.3 if elder else 1.0),
			"minF": base_min + extra, "boss": false,
		})


func _build_mons() -> void:
	var bi := 0
	for b in BODY.keys():
		if b == "knight":
			continue
		_add_body(b, bi)
		bi += 1
	for i in BOSS_DEFS.size():
		var d: Dictionary = BOSS_DEFS[i].duplicate()
		d.merge({"boss": true, "acc": "#ffdf6b", "hp": 900.0 * (1 + i * 0.6), "s": 2.6, "shot": "boss", "rate": 1.5, "dmg": 14.0, "minF": 5 * (i + 1), "fly": d["body"] == "dragon", "elder": false})
		BOSSES.append(d)
	MONS.append_array(BOSSES.slice(0, 4))
	_add_body("knight", 0)
	MONS.append_array(BOSSES.slice(4))
	for b in WEAK.keys():
		_add_body(b, 0)
	for i in MONS.size():
		MONS[i]["no"] = i + 1


func _ready_gear() -> void:
	# each monster carries 3 weapons, an armor and a trinket it can drop (same seed as the JS game's rng(no*977+5))
	var arm_keys := ["plate", "robe", "spiked", "boots"]
	var trk_keys := ["ring", "amulet", "charm"]
	for m in MONS:
		var r := RandomNumberGenerator.new(); r.seed = int(m.no) * 977 + 5
		var el: String = m.get("el", "")
		var pool := WEAPONS.filter(func(w): return (el in w.elems) if el != "" else w.elems.is_empty())
		if pool.size() < 3: pool = WEAPONS
		var ws: Array = []
		var guard := 0
		while ws.size() < 3 and guard < 60:
			guard += 1
			var w: Dictionary = pool[r.randi() % pool.size()]
			if not int(w.no) in ws: ws.append(int(w.no))
		m.gear_w = ws; m.gear_a = arm_keys[r.randi() % 4]; m.gear_t = trk_keys[r.randi() % 3]


## how much tougher monsters get each floor (same curve as the JS game)
func diff(floor_n: int) -> float:
	var L: float = max(0, floor_n - 1)
	return pow(1.0 + 0.12 * L, 1.35) * (1.0 + 0.02 * L)


func diffd(floor_n: int) -> float:
	return pow(diff(floor_n), 0.8)


func biome_of(floor_n: int) -> Dictionary:
	return BIOMES[int(floor((max(1, floor_n) - 1) / 10.0)) % BIOMES.size()]


func make_guardian(floor_n: int) -> Dictionary:
	var keys: Array = BODY.keys() + WEAK.keys()
	var body: String = keys.pick_random()
	var els: Array = [""] + EL.keys()
	var el: String = els.pick_random()
	var B: Dictionary = BODY[body] if BODY.has(body) else WEAK[body]
	var col: String = EL[el]["c"] if el != "" else B["c"]
	return {"no": 2000 + floor_n, "name": GFIRST.pick_random() + " the " + B["n"] + " Lord", "body": body, "el": el,
		"c": col, "acc": "#ffdf6b", "boss": true, "guardian": true, "hp": 520.0, "s": 2.1, "shot": "boss",
		"rate": 1.6, "dmg": 12.0, "fly": B.get("fly", false), "elder": false}


## a rarity roll: luck and depth make rarer items likelier (port of rollRar)
func roll_rar(luck: float, floor_n: int, min_r: int = 0) -> int:
	var r := 1.0 - (1.0 - randf()) / (1.0 + luck * 0.4 + floor_n * 0.012)
	var v := 5 if r > 0.9985 else (4 if r > 0.992 else (3 if r > 0.96 else (2 if r > 0.87 else (1 if r > 0.62 else 0))))
	return maxi(min_r, v)


func _weighted(T: Dictionary, skip: String = "") -> String:
	var ks := T.keys().filter(func(k): return k != skip)
	var tot := 0.0
	for k in ks: tot += float(T[k].w)
	var r := randf() * tot
	for k in ks:
		r -= float(T[k].w)
		if r <= 0.0: return k
	return ks[0]


func roll_mod(cat: String, cur: String = "") -> String:
	return _weighted(IT.AMODS if cat == "atk" else IT.GMODS, cur)


func mod_of(it: Dictionary) -> Dictionary:
	if not it.has("mod") or it.mod == "": return {}
	return (IT.AMODS if it.cat == "atk" else IT.GMODS).get(it.mod, {})


## a name with more to come after it: "Mother Silt, the Tidewarden, has fallen!" (one with a comma in it takes another behind it)
func said(n: String) -> String: return n + "," if "," in n else n


## the item's full name, modifier first ("Sharp Iron Sword")
func full_name(it: Dictionary) -> String:
	var m := mod_of(it)
	return (m.n + " " if not m.is_empty() else "") + it.name


## a weapon from the list of 265, ready to equip (the weapon half of makeItem)
func make_weapon(w: Dictionary, floor_n: int, rar: int = -1) -> Dictionary:
	if rar < 0: rar = int(w.rar)
	var pat: String = w["pat"]
	var P: Dictionary = PATS.get(pat, PATS["bolt"])
	var m := (1.0 + (floor_n - 1) * 0.12) * (1.0 + rar * 0.35)
	var traits: Array = w.get("traits", []).duplicate()
	for k in range(int(w.rar), rar):
		if traits.size() >= 4: break
		var t: String = IT.TR.keys().pick_random()
		if not t in traits: traits.append(t)
	var it := {"cat": "atk", "name": w["name"], "pat": pat, "elems": w.get("elems", []).duplicate(), "traits": traits, "rar": rar, "two": w.get("two", false), "wand": w.get("wand", false),
		"dmg": roundf(P["dmg"] * float(w.get("mult", 1.0)) * m), "cd": P["cd"], "crit": P.get("crit", 0.0), "ench": [], "sock": [], "mod": ""}
	if floor_n > 0 and randf() < 0.65: it.mod = roll_mod("atk")
	if rar >= 2 and randf() < (0.5 if rar >= 4 else 0.25) and not FXK.is_empty(): it.ench = [FXK.pick_random()]
	return it


func weapon_by_name(n: String) -> Dictionary:
	for w in WEAPONS:
		if w["name"] == n:
			return w
	return WEAPONS[0]


## a random weapon of a given rarity
# ---------------------------------------------------------------- worn gear, two-handed weapons, bare hands (WORN GEAR, BATCH 1)

## the original's eleven two-handed weapons (RTWO): big, heavy, and they take both hands
const RTWO := [["Greatsword", "slash", 1, 1.34], ["Warmaul", "hammer", 1, 1.42], ["Greataxe", "slash", 2, 1.4], ["Halberd", "spear", 2, 1.32],
	["Zweihander", "slash", 3, 1.46], ["Great Scythe", "slash", 3, 1.44], ["Titan Maul", "hammer", 4, 1.55], ["Dragon Cleaver", "slash", 4, 1.52],
	["Executioner Greataxe", "slash", 5, 1.62], ["Worldbreaker Maul", "hammer", 5, 1.7], ["Moonreaver Scythe", "slash", 5, 1.6]]

func _add_two_handed() -> void:
	var no := 0
	for w in WEAPONS: no = maxi(no, int(w.no))
	for r in RTWO:
		if WEAPONS.any(func(w): return w.name == r[0]): continue
		var like: Array = WEAPONS.filter(func(w): return w.pat == r[1])
		no += 1
		WEAPONS.append({"name": r[0], "pat": r[1], "elems": [], "traits": ["big"] if r[2] >= 4 else [], "rar": r[2], "mult": r[3],
			"pic": like[0].pic if not like.is_empty() else 0, "no": no, "two": true, "icon": like[0].no if not like.is_empty() else 0})


func is_two(it) -> bool:
	if not (it is Dictionary) or it.get("cat", "") != "atk": return false
	if it.get("two", false): return true
	for r in RTWO:
		if it.get("name", "") == r[0]: return true
	return false


## your bare hands: a quick punch in front of you (rspFistDmg), stronger as you go deeper
func make_fist(level: int) -> Dictionary:
	return {"cat": "atk", "name": "Bare hands", "pat": "fist", "elems": [], "traits": [], "rar": 0, "fist": true,
		"dmg": 7.0 * pow(1.0 + 0.04 * max(0, level - 1), 1.2), "cd": 0.42, "crit": 0.0, "ench": [], "sock": [], "mod": ""}


## worn gear: which slot an item goes in (wrSlot). head, chest, legs, feet, off (a shield), ring, trk
const WRCAP := {"head": 1, "chest": 1, "legs": 1, "feet": 1, "off": 1, "ring": 2, "trk": 3}
const WRNM := {"head": "Head", "chest": "Chest", "legs": "Legs", "feet": "Feet", "off": "Off hand", "ring": "Ring", "trk": "Trinket"}
const WRFEET := ["boots", "ironboots", "windboots", "sandals", "spurred", "frostboots", "emberboots", "shadeboots", "stormboots", "bloodboots", "gildboots", "pilgrim"]

func wr_slot(it) -> String:
	if not (it is Dictionary): return ""
	var b: String = str(it.get("bases", [""])[0]) if not it.get("bases", []).is_empty() else ""
	match it.get("cat", ""):
		"trk": return "ring" if IT.TRKS.get(b, {}).get("ring", 0) else "trk"
		"arm":
			if IT.ARMS.get(b, {}).has("slot"): return IT.ARMS[b].slot
			if b in WRFEET: return "feet"
			if b == "greaves": return "legs"
			if b == "kshield": return "off"
			return "chest"
	return ""


## early on, drops lean toward the armour pieces you're missing: lean() returns [missing slots, how many worn]
var lean := Callable()

func lean_base() -> String:
	if not lean.is_valid(): return ""
	var r: Array = lean.call()
	var miss: Array = r[0]; var worn: int = r[1]; var early: bool = r[2]
	if not early or miss.is_empty() or randf() >= (0.55 if worn < 2 else 0.4): return ""
	var sl: String = miss.pick_random()
	var L: Array = IT.ARMS.keys().filter(func(k): return not IT.ARMS[k].get("special", false) and wr_slot({"cat": "arm", "bases": [k]}) == sl)
	return L.pick_random() if not L.is_empty() else ""


func roll_weapon(floor_n: int, rar: int) -> Dictionary:
	var pool := WEAPONS.filter(func(w): return int(w["rar"]) == rar)
	if pool.is_empty(): pool = WEAPONS.filter(func(w): return int(w["rar"]) == mini(5, rar))
	return make_weapon(pool.pick_random(), floor_n, rar)


## armor or a trinket (the gear half of makeItem)
func make_gear(cat: String, rar: int, floor_n: int, base: String = "", owner: String = "") -> Dictionary:
	var B: Dictionary = IT.ARMS if cat == "arm" else IT.TRKS
	if base == "": base = B.keys().filter(func(k): return not B[k].get("special", false)).pick_random()
	var m := (1.0 + (floor_n - 1) * 0.12) * (1.0 + rar * 0.35)
	var st := {}
	for k in B[base].s: st[k] = float(B[base].s[k]) * m
	var it := {"cat": cat, "bases": [base], "s": st, "rar": rar, "mod": ""}
	if B[base].has("tribe"): it.tribe = B[base].tribe
	it.name = (owner + " " + B[base].n) if owner != "" else ((RN[rar] + " " if rar > 0 else "") + B[base].n)
	if randf() < 0.65: it.mod = roll_mod(cat)
	return it


## any item: 3 in 5 weapons, else armor or a trinket
func make_item(rar: int, floor_n: int, cat: String = "") -> Dictionary:
	if cat == "":
		var lb := lean_base()
		if lb != "": return make_gear("arm", mini(7, rar), floor_n, lb)
		cat = ["atk", "atk", "atk", "arm", "trk"].pick_random()
	rar = mini(7, rar)
	if cat == "atk": return roll_weapon(floor_n, rar)
	return make_gear(cat, rar, floor_n)


## what a monster drops from its own kit: a weapon like its own, or its armor or trinket (gearDrop)
func gear_drop(m: Dictionary, luck: float, floor_n: int) -> Dictionary:
	var rar := roll_rar(luck, floor_n)
	var k := randf()
	if k < 0.6:
		var gw: Array = m.get("gear_w", [])
		var pats: Array = gw.map(func(n): return WEAPONS[n - 1].pat)
		var pool := WEAPONS.filter(func(w): return int(w.rar) == rar and w.pat in pats)
		if pool.is_empty(): pool = WEAPONS.filter(func(w): return int(w.rar) == rar)
		return make_weapon(pool.pick_random(), floor_n, rar)
	return make_gear("arm" if k < 0.8 else "trk", rar, floor_n, m.get("gear_a", "") if k < 0.8 else m.get("gear_t", ""), m.name)


## a gemstone: it teaches a spell when set into a wand (makeShard)
func make_gem(rar: int) -> Dictionary:
	var sk := _weighted(IT.SHK)
	return Wands.make_gem(sk, rar)


## which tribe an item belongs to (its own, or picked from its name)
func tribe_of(it: Dictionary) -> String:
	if it.has("tribe"): return it.tribe
	var key: String = ("w" + it.name) if it.cat == "atk" else ("g" + ",".join(it.get("bases", [])))
	var tk: Array = IT.TRIBES.keys()
	return tk[abs(key.hash()) % tk.size()]


## sockets: 1, plus 1 at Epic and 1 at Mythic (stand-in until the crafted wands of the crafting port)
func sock_cap(w: Dictionary) -> int:
	if w.get("cat", "") != "atk": return 0
	if w.get("wand", false): return [1, 2, 3, 4, 5, 5, 5, 5][clampi(int(w.rar), 0, 7)]   # rWandSlots
	return 1 + (1 if w.rar >= 3 else 0) + (1 if w.rar >= 5 else 0)
