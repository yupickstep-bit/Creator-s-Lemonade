class_name Chars
extends RefCounted
## Characters (port of BATCH 3, v122, with its later Part A and #67 changes): up to five characters, each with
## their own saves in every world (the world itself, its slain Titans, opened ruins and kingdoms' relations, is
## shared). Characters are 16 to 100; a year passes every 2 hours of play. Elders (60+) are a little slower and
## frailer. The Tears of Immortality stop your ageing. A Hardcore character who dies is gone for good.
## Made in Lefisha's Lounge: a name, an age (3 starting skill points a year to 24, then 1 a year to 60), a look,
## starting skills and Hardcore. Character 1 keeps the old save names, so old saves become your first character.

const PATH := "user://chars.json"
const MAX := 5
const STAGE := {"teen": "Teen", "young": "Young adult", "adult": "Adult", "elder": "Elder"}
const SKINS := ["#f0c8a8", "#e0b090", "#d0a07a", "#c8906a", "#b07a54", "#8a5a3a", "#6b4632", "#4a3020"]
const HAIRS := ["#1a120c", "#2a1a10", "#4a3020", "#6a4020", "#8a5a2a", "#b08040", "#e8d090", "#8a8a8a", "#d0d0d4", "#7a2a14"]
const BUILDS := {"slim": 0.88, "average": 1.0, "broad": 1.1, "heavy": 1.2}
## Your body's shape, set with sliders in Lefisha's Lounge (look only: it changes nothing about how you fight or
## move). Each is 0..1 and lives in look.shape; [key, name, what the two ends are, default]. A look with no
## shape (every character made before the sliders) takes its old build instead: see shape_of.
const SHAPE := [["ht", "Height", "short · tall", 0.5], ["wt", "Weight", "lean · heavy", 0.5], ["mus", "Muscle", "soft · strong", 0.0],
	["sho", "Shoulders", "narrow · wide", 0.5], ["arm", "Arms", "thin · thick", 0.5], ["leg", "Legs", "thin · thick", 0.5],
	["chest", "Chest", "small · large", 0.5], ["butt", "Rear", "small · large", 0.5], ["head", "Head", "small · large", 0.5],
	["fw", "Face", "narrow · broad", 0.5], ["fs", "Features", "sharp · soft", 0.0], ["nose", "Nose", "small · large", 0.0], ["lips", "Lips", "thin · full", 0.0]]
const BUILD_SHAPE := {"slim": {"wt": 0.2}, "average": {}, "broad": {"mus": 0.6}, "heavy": {"wt": 0.85}}
const HAIRSTYLES := ["hair_short", "hair_cropped", "hair_long", "hair_ponytail", "hair_braid", "hair_bun", "hair_flowing", "hair_wild", "hair_mohawk"]
const BEARDS := ["beard_short", "beard_full", "beard_goatee", "beard_braided", "moustache"]


## every slider's value for a look: what was set, else what its build means, else the middle
static func shape_of(look: Dictionary) -> Dictionary:
	var S = look.get("shape")
	var B: Dictionary = BUILD_SHAPE.get(str(look.get("build", "average")), {})
	var o := {}
	for d in SHAPE:
		var v = S.get(d[0]) if S is Dictionary else null
		o[d[0]] = clampf(float(v), 0.0, 1.0) if (v is float or v is int) else float(B.get(d[0], d[3]))
	return o
## the keys of a slot's progress that belong to the world, not to whoever plays in it
const WORLD_KEYS := ["giants", "ruins", "dip", "brdb", "trn", "vast", "rgod", "rgnest", "ran", "rwish", "orr", "prep", "prtask", "yorn", "base", "gate"]   # gate: the open ranked gates (scripts/gates.gd); brdb: the breeds on record

static var list: Array = []
static var cur := 1
static var _loaded := false
static var dirty := false
static var _save_t := 0.0


static func knight() -> Dictionary:
	return {"id": 1, "name": "Sir Knight", "age": 25.0, "imm": false, "hard": false, "dead": false,
		"look": {"skin": "#c8906a", "hair": "#2a1a10", "build": "average", "beard": true, "hairOn": true}, "pts0": {}, "mp": 0.0, "created": Time.get_unix_time_from_system(), "legacy": true}


static func load_all(force := false) -> void:
	if _loaded and not force: return
	_loaded = true
	list = []; cur = 1
	var v = Saves._read(PATH, null)
	if v is Dictionary:
		for c in v.get("list", []):
			if c is Dictionary and c.has("id"): list.append(_fix(c))
		cur = int(v.get("cur", 1))
	if list.is_empty(): list = [knight()]; save()
	if not list.any(func(c): return int(c.id) == cur): cur = int(list[0].id)


static func _fix(c: Dictionary) -> Dictionary:
	c.id = int(c.id); c.age = clampf(float(c.get("age", 18)), 16.0, 100.0)
	for k in ["imm", "hard", "dead", "legacy", "chosen", "tearsUsed"]: c[k] = bool(c.get(k, false))
	if not (c.get("look") is Dictionary): c.look = knight().look
	if not (c.get("pts0") is Dictionary): c.pts0 = {}
	c.mp = float(c.get("mp", 0.0)); c.name = str(c.get("name", "Nameless"))
	return c


static func save() -> void:
	if Saves._write(PATH, {"list": list, "cur": cur}): dirty = false


static func me() -> Dictionary:
	load_all()
	for c in list:
		if int(c.id) == cur: return c
	return list[0]


## character 1 keeps the old file names; the others add their number
static func sfx(id := -1) -> String:
	load_all()
	var i := cur if id < 0 else id
	return "" if i <= 1 else "_c%d" % i


static func pick(id: int) -> void:
	load_all(); cur = id; save()


# ---------------------------------------------------------------- ages

static func stage(a: float) -> String:
	return "teen" if a < 18.0 else ("young" if a < 30.0 else ("adult" if a < 60.0 else "elder"))


## starting skill points for an age: 3 a year from 16 to 24, then 1 a year to 60 (rAgePts)
static func age_pts(a: int) -> int:
	return maxi(0, 3 * mini(8, a - 16) + maxi(0, mini(a, 60) - 24))


## an elder is a little frailer and slower (rAgeF): up to 35% at 95
static func age_f(a: float) -> Dictionary:
	if stage(a) == "elder":
		var k := minf(0.35, (a - 60.0) * 0.01)
		return {"hp": 1.0 - k * 0.6, "spd": 1.0 - k}
	return {"hp": 1.0, "spd": 1.0}


## after every other stat: age shapes your health and speed
static func stats(t: Dictionary) -> void:
	var c := me()
	var f := age_f(float(c.age))
	t.hp = (100.0 + t.hp) * f.hp - 100.0
	t.spd = (1.0 + t.spd) * f.spd - 1.0
	if stage(float(c.age)) == "elder": t.stamR = float(t.get("stamR", 1.0)) * f.spd


## time passes while you play: a year every 2 hours, nobody past 100, the immortal never
static func tick(dt: float, g) -> void:
	var c := me()
	if c.dead: return
	if not c.imm and float(c.age) < 100.0:
		var before := floori(float(c.age))
		c.age = minf(100.0, float(c.age) + dt / 7200.0)
		var now := floori(float(c.age))
		if now > before: birthday(g, now)
	_save_t -= dt
	if _save_t <= 0.0 or dirty: _save_t = 10.0; save()


static func birthday(g, y: int) -> void:
	var t := "Another year older."
	if y == 18: t = "You are a young adult now."
	elif y == 30: t = "You are an adult now."
	elif y == 60: t = "You are an elder now. Age slows you a little."
	elif y >= 100: t = "You will not grow any older."
	elif y > 60: t = "Your joints ache a little more each year."
	g.say("Happy birthday! You are %d. %s" % [y, t], Color("#ffd870"))
	Sfx.play("stairs", -6.0, 1.3)
	g.player.recompute()
	dirty = true


static func drink_tears() -> void:
	var c := me(); c.imm = true; c.tearsUsed = true; save()


# ---------------------------------------------------------------- making and losing characters

## make a character in Lefisha's Lounge; it becomes the one you play
static func create(name: String, age: int, look: Dictionary, pts0: Dictionary, hard: bool) -> Dictionary:
	load_all()
	if list.size() >= MAX: return {}
	var id := 1
	for c in list: id = maxi(id, int(c.id) + 1)
	var used := 0
	for k in pts0: used += int(pts0[k])
	var c := {"id": id, "name": name.strip_edges().substr(0, 22), "age": float(clampi(age, 16, 100)), "imm": false, "hard": hard, "dead": false,
		"look": look.duplicate(true), "pts0": pts0.duplicate(), "ptsFree": maxi(0, age_pts(age) - used), "mp": 0.0, "created": Time.get_unix_time_from_system(), "chosen": true}
	list.append(c); cur = id; save()
	return c


## the characters of a restored backup (Final.restore): {their number there: their number here}, 0 for a Hardcore one who has
## fallen since. Whoever isn't on this computer joins the list, under a new number if theirs is taken; null when they don't fit
static func take_in(L: Array) -> Variant:
	load_all()
	var num := {}; var all := list.map(_fix)
	for o in L:
		var c := _fix(o); var was: int = c.id
		var k := all.find_custom(func(h): return (h.legacy and c.legacy) or (h.name == c.name and int(h.get("created", 0)) == int(c.get("created", 0))))
		if k < 0:
			if all.any(func(h): return int(h.id) == was): c.id = all.reduce(func(m, h): return maxi(m, int(h.id)), 1) + 1
			all.append(c); k = all.size() - 1
		elif not all[k].chosen: c.id = all[k].id; all[k] = c   # the knight nobody has played here yet: theirs is the real one
		num[was] = 0 if all[k].dead else int(all[k].id)
	if all.size() > MAX: return null
	list = all; save()
	return num


## forget a character and every save they had
static func remove(id: int) -> void:
	load_all()
	for n in range(1, Saves.NSLOT + 1):
		for p in [Saves.run_path(n, id), Saves.prog_path(n, id)]: Saves.forget(p)
	list = list.filter(func(c): return int(c.id) != id)
	if list.is_empty(): list = [knight()]
	if not list.any(func(c): return int(c.id) == cur): cur = int(list[0].id)
	save()


## a Hardcore character has fallen: they are gone, and so are their saves (rHardDeath)
static func hard_death(where: String) -> bool:
	var c := me()
	if not c.hard: return false
	c.dead = true; c.diedAt = Time.get_unix_time_from_system(); c.diedWhere = where
	for n in range(1, Saves.NSLOT + 1):
		for p in [Saves.run_path(n), Saves.prog_path(n)]: Saves.forget(p)
	save()
	return true


## a new character starts with the points they chose in the lounge (once, when their skills are first made)
static func start_skills(K: Dictionary) -> void:
	var c := me()
	if c.get("legacy", false) or c.get("pts0", {}).is_empty() and int(c.get("ptsFree", 0)) == 0: return
	for k in c.pts0: K.a[k] = int(K.a.get(k, 0)) + int(c.pts0[k])
	K.pts = int(K.pts) + int(c.get("ptsFree", 0))


## your body's look for the figure (and third person later): skin, hair, beard, build; elders go grey
static func body_look() -> Dictionary:
	var c := me()
	var L: Dictionary = c.look.duplicate()
	if stage(float(c.age)) == "elder": L.hair = "#c8c8c8"
	if stage(float(c.age)) == "teen": L.beard = false
	return L
