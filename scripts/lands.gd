class_name Lands
extends RefCounted
## The eleven new lands (port of the original's v126 stage 7: RLAND, RLMAT, RLSPLIT, rLandLv, RLEG, RLR, RLLORE,
## rlEnter, rlFloor, rlProps, the dream from your own bed, the legendary blueprints):
## - Seven lands rise out of the uncharted sea at the world's western and southern edges: Thunderreach and the
##   Shattered Hour in the north-west, the Verdant Expanse and Ashenfall in the west, the Drowned Kingdom (which
##   keeps the open sea beside it) in the south-west, and the Eternal Battlefield and the Unwritten Expanse in the
##   south. Each has its own ground, trees, weather, monsters, music, materials and kinds of place.
## - Four more lie below or beyond: the Hollow Below (under the Hollow Mountain and the hollow gates), the
##   Worldroot Depths (under root hollows in the Verdant Expanse), the Infinite Archive (behind archive doors) and
##   the Dreaming Lands (in a deep sleep in your own bed). Their floors go on as deep as you dare.
## - Eight legendary places, one of each, each with its guardian and a legendary blueprint for the Forge.
## The land shapes, levels and biomes live in wild.gd; the structures and legendary places in structs.gd.

static var D := {}      # data/lands.json: RLAND, RLMAT, RLEG, RLLORE
const SURFACE := ["thunder", "hour", "verdant", "ashen", "battle", "unwritten", "drowned"]
const REALMS := ["hollow", "worldroot", "archive", "dream"]
## the realms' look: wall, floor, ceiling, fog, light, rough rock, props (RLR)
const RLR := {"hollow": ["#9a8aa8", "#6a6070", "#4a4058", "#07060a", "#8a7aa8", true, "hollow"], "worldroot": ["#7a6a48", "#5a4a30", "#3a2a18", "#050804", "#6a9a4a", true, "root"],
	"archive": ["#a08a6a", "#6a4a2a", "#4a3420", "#0a0705", "#c0a070", false, "books"], "dream": ["#d0b8f0", "#b8c8f0", "#f0d0e8", "#2a2040", "#d8b0ff", false, "dream"]}
## the legendary blueprints (RFGBP's legendary half); each is found at the bottom (or top) of its place
const LEGBP := [
	{"id": "starblade", "n": "Starfall Blade", "ty": "Sword", "pat": "slash", "dmg": 1.7, "spd": 1.0, "req": 18, "leg": "L_star", "runes": true},
	{"id": "gravecleaver", "n": "Gravewarden Cleaver", "ty": "Great axe", "pat": "slash", "dmg": 2.25, "spd": 0.62, "two": true, "req": 20, "leg": "L_grave"},
	{"id": "ashcrown", "n": "Crown of the Burned King", "ty": "Helmet", "arm": "helm", "cls": "H", "req": 18, "mult": 1.6, "leg": "L_throne"},
	{"id": "chimeaegis", "n": "Cathedral Aegis", "ty": "Shield", "arm": "shield", "style": "tower", "cls": "T", "req": 18, "mult": 1.7, "leg": "L_cathedral"},
	{"id": "colossusmaul", "n": "Colossus Maul", "ty": "Warhammer", "pat": "hammer", "dmg": 2.35, "spd": 0.58, "two": true, "req": 20, "leg": "L_colossus"},
	{"id": "astrolabe", "n": "Astrolabe Staff", "ty": "Staff", "pat": "bolt", "dmg": 1.7, "spd": 1.0, "req": 18, "magic": true, "runes": true, "leg": "L_observ"},
	{"id": "tidehalberd", "n": "Tidebreaker", "ty": "Polearm", "pat": "spear", "dmg": 2.0, "spd": 0.78, "two": true, "req": 18, "leg": "L_seafort"},
	{"id": "mountainplate", "n": "Heart of the Mountain", "ty": "Chestpiece", "arm": "chest", "cls": "H", "req": 22, "mult": 1.75, "leg": "L_mountain"}]


static func data() -> Dictionary:
	if D.is_empty():
		var f := FileAccess.open("res://data/lands.json", FileAccess.READ)
		if f: D = JSON.parse_string(f.get_as_text())
	return D


static func L(k: String) -> Dictionary: return data().RLAND.get(k, {})


## their materials join the crafting tables (RLMAT, registered the way the original does)
static func add_mats(craft) -> void:
	var RM: Dictionary = data().RLMAT
	for b in RM:
		var RL: Dictionary = L(b)
		if not craft.WBASE.has(b): craft.WBASE[b] = {"lv": RL.lv, "off": RL.off, "n": RL.n}
		if craft.MATS.any(func(m): return m.b == b): continue
		for row in RM[b]:
			var line: String = row[0]; var role: String = row[1]; var names: PackedStringArray = str(row[2]).split(","); var o: Dictionary = row[3]
			for t in names.size():
				var id := "%s.%s.%d" % [b, line, t]
				if craft.MATI.has(id): continue
				var rar: int = int(o.rar[t]) if o.has("rar") else mini(5, t + int(RL.off))
				var m := {"id": id, "n": names[t], "b": b, "line": line, "role": role, "t": t, "rar": rar, "lv": int(RL.lv) + t * 5 + (8 if rar >= 6 else 0), "c": o.c,
					"pats": o.get("pats", []), "mods": (o.mods.slice(0, 1 + (t >> 1)) if o.has("mods") else []), "fx": ([o.fx[t]] if o.has("fx") else []),
					"el": (o.el[t] if o.has("el") else null), "no": craft.MATS.size() + 1}
				if line == "trophy":
					m.pats = [o.pats[t]] if o.has("pats") else []
					m.mods = [o.mods[t]] if o.has("mods") else []
				craft.MATS.append(m); craft.MATI[id] = m


## music and journal pages for each land
static func setup(g) -> void:
	for b in LEGBP:
		if not Forge.BP.any(func(x): return x.id == b.id): Forge.BP.append(b)
	for k in data().RLAND:
		var RL: Dictionary = L(k)
		Music.TRK[k] = Music.land_songs(k, RL.mus)
		g.quests.JR["land_" + k] = ["Lands", RL.n, RL.j]
		if k in REALMS: g.quests.JR["realm_" + k] = ["Lands", RL.n, RL.j]


static func leg(id: String) -> Dictionary: return data().RLEG.get(id, {})


static func has_bp(g, legid: String) -> bool: return (g.prog.get("rflegBP", {}) as Dictionary).has(legid)


static func realm_lore(realm: String) -> String:
	if Divinity.is_dv(realm): return Divinity.lore(realm)
	var A: Array = data().RLLORE.get(realm, data().RLLORE.hollow)
	return A.pick_random()
