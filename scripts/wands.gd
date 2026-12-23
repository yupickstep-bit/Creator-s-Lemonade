class_name Wands
extends RefCounted
## Wands and wand gemstones (port of BATCH 4, v123): gems leave weapons and become gemstones. Each gemstone teaches
## one spell, in three strengths by rarity (Common/Uncommon, Rare/Epic, Legendary and up). A wand holds 1 to 5 of
## them; while you hold it, keys 1-5 cast them with mana. Eight wand woods, Willow to Worldtree.
## The Wand Shop in Aldmoor sells wands and gems up to Epic, and its magic anvil sets gems and crafts wands
## from 3 wand-wood and 1 spell core of one rarity (both drop from monsters everywhere).

const RGEM := {"ember": ["Ruby", "#ff3a3a"], "frost": ["Sapphire", "#3a7aff"], "storm": ["Topaz", "#ffd84a"], "venom": ["Emerald", "#3ad86a"],
	"leech": ["Garnet", "#a8203a"], "might": ["Onyx", "#6a4a8a"], "keen": ["Diamond", "#f0f8ff"], "fortune": ["Citrine", "#ffb820"],
	"scale": ["Amethyst", "#b05cff"], "twin": ["Opal", "#ffd0f0"], "haste": ["Aquamarine", "#7ae8e8"], "vast": ["Jade", "#3aa86a"],
	"stonecall": ["Quarrystone", "#b8a07a"], "woodsplit": ["Heartwood Gem", "#7ab84a"], "earthshape": ["Earthheart", "#c87a3a"]}   # the gatherer gems (Part 44)
## each gem's three spells: name, pattern, element ("" none, "*" any), damage ×, mana, cooldown
const RSPL := {
	"ember": [["Firebolt", "bolt", "fire", 1.2, 10, 0.9], ["Flame Wave", "nova", "fire", 1.6, 24, 3], ["Meteor", "meteor", "fire", 2.4, 40, 5]],
	"frost": [["Ice Shard", "bolt", "frost", 1.1, 10, 0.9], ["Frost Nova", "nova", "frost", 1.4, 22, 3], ["Blizzard", "meteor", "frost", 2.2, 40, 5]],
	"storm": [["Spark", "chain", "shock", 1.1, 12, 1.2], ["Chain Lightning", "chain", "shock", 1.7, 24, 2.5], ["Thunder Beam", "beam", "shock", 2.0, 30, 2]],
	"venom": [["Venom Dart", "bolt", "poison", 1.0, 9, 0.8], ["Toxic Flask", "flask", "poison", 1.5, 20, 2.5], ["Plague Aura", "aura", "poison", 1.3, 30, 4]],
	"leech": [["Drain", "siphon", "void", 1.0, 12, 1], ["Blood Siphon", "siphon", "void", 1.6, 22, 2], ["Crimson Nova", "nova", "void", 1.9, 34, 4]],
	"might": [["Shadow Bolt", "bolt", "void", 1.3, 12, 1], ["Void Beam", "beam", "void", 1.8, 26, 2.5], ["Black Star", "meteor", "void", 2.6, 44, 6]],
	"keen": [["Holy Light", "beam", "holy", 1.0, 12, 1], ["Heal", "heal", "holy", 0, 30, 6], ["Divine Nova", "nova", "holy", 2.0, 36, 4]],
	"fortune": [["Gold Bolt", "bolt", "holy", 1.1, 10, 0.9], ["Midas Beam", "beam", "holy", 1.6, 24, 2], ["Gold Storm", "meteor", "holy", 2.3, 40, 5]],
	"scale": [["Arcane Missile", "bolt", "", 1.2, 9, 0.7], ["Arcane Aura", "aura", "", 1.4, 24, 3], ["Arcane Storm", "meteor", "", 2.4, 40, 5]],
	"twin": [["Wild Magic", "bolt", "*", 1.3, 12, 0.9], ["Prism Beam", "beam", "*", 1.8, 26, 2.5], ["Chaos Nova", "nova", "*", 2.2, 36, 4]],
	"haste": [["Gust", "beam", "shock", 0.9, 8, 0.6], ["Cyclone", "aura", "shock", 1.4, 22, 3], ["Tempest", "chain", "shock", 2.1, 34, 4]],
	"vast": [["Thorn Bolt", "bolt", "poison", 1.1, 10, 0.9], ["Earthquake", "nova", "", 1.8, 28, 3.5], ["Overgrowth", "aura", "poison", 1.7, 32, 4]],
	"stonecall": [["Stonecall", "gather", "", 0, 8, 1.2], ["Stonecall", "gather", "", 0, 8, 1.0], ["Stonecall", "gather", "", 0, 8, 0.8]],
	"woodsplit": [["Woodsplitter", "gather", "", 0, 8, 1.2], ["Woodsplitter", "gather", "", 0, 8, 1.0], ["Woodsplitter", "gather", "", 0, 8, 0.8]],
	"earthshape": [["Earthshaper", "gather", "", 0, 30, 4], ["Earthshaper", "gather", "", 0, 30, 3.5], ["Earthshaper", "gather", "", 0, 30, 3]]}
## the eight woods: name, rarity, damage ×
const RWANDS := [["Willow Wand", 0, 0.9], ["Yew Wand", 1, 0.95], ["Ironwood Wand", 2, 1.0], ["Moonwood Wand", 3, 1.05],
	["Starwood Wand", 4, 1.1], ["Dreamwood Wand", 5, 1.15], ["Godwood Wand", 6, 1.22], ["Worldtree Wand", 7, 1.3]]
const WOODS := ["Willow Twig", "Yew Branch", "Ironwood Rod", "Moonwood Bough", "Starwood Limb", "Dreamwood Heart", "Godwood Splinter", "Worldtree Heartwood"]
const CORES := ["Spark Dust", "Mana Pearl", "Spirit Ember", "Arcane Heart", "Phoenix Core", "Void Core", "Divine Core", "World Core"]
const WOODC := ["#8a6a40", "#6a4a28", "#4a4a52", "#9ab0d8", "#f0e0a0", "#c08ae8", "#fff4d0", "#ff5a3a"]
const COREC := ["#c8d8ff", "#e8f0ff", "#ff9a5a", "#b05cff", "#ff6a2a", "#4a2a6a", "#fff0a0", "#ff3a2a"]
const GEMP := [500, 3000, 40000, 150000]   # (the first two of each were 2500, 10000 and 3000, 12000: a Common wand took all 5000 coins a beginner has)
const WANDP := [900, 5000, 45000, 160000]
const ELS := ["fire", "frost", "shock", "poison", "void", "holy"]

static var cds := {}       # "<wand id>:<slot>" -> time it is ready again
static var _stock: Array = []
static var _stock_t := -1
static var _gic := {}


# ---------------------------------------------------------------- the data

## gem names and colours become the gemstones', and the eight wands join the weapon list (run once, from DB)
static func setup_db() -> void:
	for k in RGEM:
		if DB.IT.SHK.has(k): DB.IT.SHK[k].n = RGEM[k][0]; DB.IT.SHK[k].c = RGEM[k][1]
	for k in ["stonecall", "woodsplit", "earthshape"]:   # the gatherer gems never drop as weapon shards
		if not DB.IT.SHK.has(k): DB.IT.SHK[k] = {"n": RGEM[k][0], "c": RGEM[k][1], "v": 0.0, "w": 0}
	var no := 0
	for w in DB.WEAPONS: no = maxi(no, int(w.get("no", 0)))
	var pic := 0
	for w in DB.WEAPONS:
		if w.pat == "bolt": pic = int(w.get("pic", 0)); break
	for W in RWANDS:
		if DB.WEAPONS.any(func(x): return x.name == W[0]): continue
		no += 1
		DB.WEAPONS.append({"name": W[0], "pat": "bolt", "elems": [], "traits": [], "rar": mini(5, W[1]), "mult": W[2], "pic": pic, "no": no, "wand": true, "wr": W[1]})


## the 16 wand-making materials (8 woods, 8 spell cores), added to the Pouch's list
static func setup_mats(craft) -> void:
	var D: Dictionary = DB_MSH.get_mats()
	D.MSHAPE["wwood"] = "log"; D.MSHAPE["wcore"] = "gem"
	for t in 8:
		for line in ["wwood", "wcore"]:
			var id := "arcana.%s.%d" % [line, t]
			if craft.MATI.has(id): continue
			var m := {"id": id, "n": (WOODS if line == "wwood" else CORES)[t], "b": "arcana", "line": line, "role": "wand", "t": t, "rar": t, "lv": 1 + t * 15,
				"c": (WOODC if line == "wwood" else COREC)[t], "pats": [], "mods": [], "fx": [], "el": null, "no": craft.MATS.size() + 1}
			craft.MATS.append(m); craft.MATI[id] = m


static func tier(r: int) -> int: return 2 if r >= 4 else (1 if r >= 2 else 0)


static func gem_name(it: Dictionary) -> String:
	var r := int(it.get("rar", 0))
	return (DB.RN[mini(9, r)] + " " if r > 0 else "") + (RGEM[it.sk][0] if RGEM.has(it.get("sk", "")) else "Gem")


static func spell_of(gem: Dictionary) -> Array:
	return RSPL.get(gem.get("sk", ""), RSPL.scale)[tier(int(gem.get("rar", 0)))]


static func is_wand(it) -> bool:
	if not (it is Dictionary) or it.get("cat", "") != "atk": return false
	if it.get("wand", false): return true
	for W in RWANDS:
		if W[0] == it.get("name", ""): return true
	return false


static func slots(w: Dictionary) -> int:
	return [1, 2, 3, 4, 5, 5, 5, 5][clampi(int(w.get("rar", 0)), 0, 7)]


static func make_wand(r: int, floor_n := 1) -> Dictionary:
	r = clampi(r, 0, 7)
	var it: Dictionary = DB.make_weapon(DB.weapon_by_name(RWANDS[r][0]), floor_n, r)
	it.wand = true; it.name = RWANDS[r][0]; it.sock = []
	it.wid = str(Time.get_ticks_usec()) + str(randi() % 100000)
	return it


static func make_gem(sk: String, r: int) -> Dictionary:
	var g := {"cat": "shd", "sk": sk, "rar": r, "name": ""}
	g.name = gem_name(g)
	return g


static func wid(w: Dictionary) -> String:
	if not w.has("wid"): w.wid = str(Time.get_ticks_usec()) + str(randi() % 100000)
	return w.wid


# ---------------------------------------------------------------- casting: keys 1 to 5

## the wand you hold: right hand first, then left
static func held(p) -> Dictionary:
	var r = p.right() if p.has_method("right") else null
	if is_wand(r): return {"w": r, "h": 0}
	if is_wand(p.lhand): return {"w": p.lhand, "h": 1}
	return {}


static func now() -> float: return Time.get_ticks_msec() / 1000.0


static func cd_left(w: Dictionary, slot: int) -> float:
	return max(0.0, float(cds.get(wid(w) + ":" + str(slot), 0.0)) - now())


static func mana_cost(g, gem: Dictionary) -> float:
	return float(spell_of(gem)[4]) * (1.0 + int(gem.rar) * 0.15) * (1.0 - Skills.skill(g, "arc") * 0.0025)


## cast the spell in a slot of the wand you hold (rCast). Returns false when you hold no wand (the key picks a hotbar slot then).
static func cast(g, slot: int) -> bool:
	var p = g.player
	var H := held(p)
	if H.is_empty(): return false
	if g.powers.flag("ghost"): g.say_now("A ghost can't cast.", Color("#c890ff")); return true
	var w: Dictionary = H.w
	var S: Array = w.get("sock", [])
	if slot >= S.size():
		g.say_now("Slot %d of your wand has no gem." % (slot + 1), Color("#c890ff")); return true
	var gem: Dictionary = S[slot]
	var sp := spell_of(gem)
	if cd_left(w, slot) > 0.0: return true
	var cost := mana_cost(g, gem)
	if sp[1] == "gather" and gem.sk == "earthshape" and int(gem.rar) < 3: g.say_now("Earthshaper needs an Epic or rarer gem.", Color("#c890ff")); return true
	if p.mana < cost:
		if p.tired_t <= 0.0: p.tired_t = 1.5; g.say_now("Not enough mana for %s." % sp[0], Color("#7ab4ff")); Sfx.play("hurt", -20.0, 1.6)
		return true
	p.mana -= cost
	Skills.mag_grow(g, cost)
	cds[wid(w) + ":" + str(slot)] = now() + float(sp[5]) * (1.0 - min(0.5, Skills.skill(g, "arc") * 0.002 + Skills.skill(g, "dex") * 0.001))
	p.swing = 0.3
	if sp[1] == "gather":   # Stonecall, Woodsplitter, Earthshaper: gathering at range (bSpellGather)
		if not g.base.spell_gather(gem.sk, Base.gem_tier(int(gem.rar)), gem.sk == "earthshape"): p.mana += cost; cds.erase(wid(w) + ":" + str(slot))
		return true
	if sp[1] == "heal":
		var h: float = p.max_hp * (0.18 + int(gem.rar) * 0.03) * (1.0 + Skills.skill(g, "fth") * 0.01)
		p.mend(h)
		g.fx_ring(Vector3(p.x, 0.05, p.z), 1.4, Color("#fff4b0")); Sfx.play("coin", -6.0, 0.6)
		g.say("%s: +%d health" % [sp[0], roundi(h)], Color("#fff4b0"))
		return true
	var el: String = ELS.pick_random() if sp[2] == "*" else str(sp[2])
	var it := {"cat": "atk", "name": sp[0], "pat": sp[1], "elems": [el] if el != "" else [], "traits": ["big"] if int(gem.rar) >= 5 else [],
		"dmg": float(w.dmg) * float(sp[3]) * (1.0 + int(gem.rar) * 0.25), "cd": float(sp[5]), "crit": 0.0, "rar": int(gem.rar), "ench": [], "sock": [], "mod": "", "spell": true}
	g.player_fire(it)
	return true


# ---------------------------------------------------------------- the shop

static func price_mul(g) -> float:
	return (1.0 + 0.02 * max(0, int(g.prog.get("cleared", 0)))) * Skills.cha_f(g)


## the hour's stock: four wands, Common to Epic, with gems already set (rWStock)
static func stock(g) -> Array:
	var hour := int(Time.get_unix_time_from_system() / 3600.0)
	if _stock_t == hour and not _stock.is_empty(): return _stock
	_stock_t = hour
	_stock = range(4).map(func(r): return for_sale(g, r))
	return _stock


## one wand for the shelf, its gems set, and what it costs before price_mul
static func for_sale(g, r: int) -> Dictionary:
	var w := make_wand(r, maxi(1, g.best_floor))
	var p: float = WANDP[r]
	for i in slots(w):
		var gr := clampi(r - (1 if randf() < 0.5 else 0), 0, 3)
		var gm := make_gem(RGEM.keys().filter(func(q): return not q in ["stonecall", "woodsplit", "earthshape"]).pick_random(), gr)
		w.sock.append(gm); p += GEMP[gr] * 0.8
	return {"w": w, "p": roundi(p / 100.0) * 100}


## cheaper than buying one, for the first woods too (it was 1500 x 2.2 for each step)
static func craft_cost(g, r: int) -> int:
	return roundi(600.0 * pow(2.5, r) * price_mul(g))


## all your wands: hotbar, left hand, pack
static func my_wands(p) -> Array:
	var L: Array = []
	for it in p.hot + [p.lhand] + p.bag:
		if is_wand(it) and not L.has(it): L.append(it)
	return L


## wand-wood and spell cores drop from monsters everywhere, 5% of kills, better from stronger ones (rWandMatDrop)
static func mat_drop(g, e) -> void:
	if e == null or e.minion or randf() > 0.05 * e.worth: return
	var lv := Skills.mon_level(g, e)
	var t := clampi(floori(lv / 16.0) + (1 if randf() < 0.25 else 0) - (1 if randf() < 0.25 else 0), 0, 7)
	var id := "arcana.%s.%d" % ["wwood" if randf() < 0.65 else "wcore", t]
	if g.craft.add_mat(id) > 0:
		g.got("%s (%s)" % [g.craft.MATI[id].n, DB.RN[t]], Color(g.craft.MATI[id].c))


## old saves: gems come out of weapons into the pack and are renamed as gemstones
static func migrate(p) -> int:
	var moved := 0
	var all: Array = p.bag + p.hot + [p.lhand] + p.sack.map(func(c): return c.it)
	for it in all:
		if not (it is Dictionary): continue
		if it.get("cat", "") == "shd": it.name = gem_name(it)
		if it.get("cat", "") == "atk":
			for W in RWANDS:
				if W[0] == it.name: it.wand = true
			if not is_wand(it) and not it.get("sock", []).is_empty():
				for gm in it.sock:
					gm.name = gem_name(gm); p.bag.append(gm); moved += 1
				it.sock = []
	return moved


# ---------------------------------------------------------------- pictures

## the art pack's cut gem; else a cut stone in its own colour, brighter and more sparkling the rarer it is
static func gem_icon(it: Dictionary) -> Texture2D:
	var k := "%s:%d" % [it.get("sk", ""), int(it.get("rar", 0))]
	if _gic.has(k): return _gic[k]
	var pk := ItemArt.gem_icon(str(it.get("sk", "")))   # the art pack's cut stone (Batch 5)
	if pk != null: _gic[k] = pk; return pk
	var col := Color(RGEM.get(it.get("sk", ""), ["", "#b05cff"])[1])
	var r := int(it.get("rar", 0))
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	var cx := 32.0; var cy := 34.0
	if r >= 3:
		for y in 64:
			for x in 64:
				var d := Vector2(x - cx, y - cy).length()
				if d < 30.0: img.set_pixel(x, y, Color(col.r, col.g, col.b, 0.66 * (1.0 - d / 30.0)))
	var P := [Vector2(cx, cy - 22), Vector2(cx + 18, cy - 8), Vector2(cx + 12, cy + 16), Vector2(cx - 12, cy + 16), Vector2(cx - 18, cy - 8)]
	var C0 := Vector2(cx, cy - 2)
	var shade := [0.18, 0.05, -0.12, -0.2, 0.1]
	for y in 64:
		for x in 64:
			var q := Vector2(x + 0.5, y + 0.5)
			for i in 5:
				if Geometry2D.point_is_inside_triangle(q, P[i], P[(i + 1) % 5], C0):
					var c := col.lightened(shade[i]) if shade[i] > 0 else col.darkened(-shade[i])
					img.set_pixel(x, y, c); break
			if Geometry2D.point_is_inside_triangle(q, Vector2(cx - 6, cy - 10), Vector2(cx + 4, cy - 14), Vector2(cx, cy - 4)):
				img.set_pixel(x, y, Color(1, 1, 1, 0.8))
	for i in 5:   # dark outline
		var a: Vector2 = P[i]; var b: Vector2 = P[(i + 1) % 5]
		for s in 40:
			var q2 := a.lerp(b, s / 40.0)
			img.set_pixel(clampi(int(q2.x), 0, 63), clampi(int(q2.y), 0, 63), Color(0, 0, 0, 0.55))
	for s in mini(5, r):   # sparkles
		var a2 := s * 1.3 + 0.4
		var sx := int(cx + cos(a2) * 24); var sy := int(cy + sin(a2) * 22)
		for d in range(-4, 4):
			img.set_pixel(clampi(sx, 0, 63), clampi(sy + d, 0, 63), Color.WHITE)
			img.set_pixel(clampi(sx + d, 0, 63), clampi(sy, 0, 63), Color.WHITE)
	var t := ImageTexture.create_from_image(img)
	_gic[k] = t
	return t
