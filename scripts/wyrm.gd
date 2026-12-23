class_name Wyrm
extends Node3D
## The Wyrmreach (port of the JS game's RWY / RAN / RGOD / RGQ / RTS, Part 40):
##  · twelve kinds of dragon, young, adult and elder, that fill the far north (more and older the further north)
##  · Anelse, the stone angel, with the Last Light in her hands: pull it out and she wakes; beat her in ten
##    minutes and it's yours, run or fall and it goes back to her
##  · the four God Dragons in their nests: they talk; fight one for its fang (it never rises again), or bring
##    it 30 divine materials, do its ten tasks, and it gives you its gift:
##    Astraveth's Folded Star (Z steps 25 tiles through space), Chronavar's Patience (X slows time),
##    Aurumvex's Favour (15% of every coin you spend comes back), Regnathar's Crown-right (tame dragons)
##  · the Wyrmreach's own 25 materials, and the Chronicle's four God Dragon chapters

const RWY := {"fire": {"n": "Ember Dragon", "el": "fire", "c": "#c8401a", "c2": "#ffaa3a"}, "ice": {"n": "Rime Dragon", "el": "frost", "c": "#a8d8f0", "c2": "#dff4ff"},
	"storm": {"n": "Storm Dragon", "el": "shock", "c": "#2a3a7a", "c2": "#fff27a"}, "earth": {"n": "Earth Dragon", "el": "", "c": "#6a5a3a", "c2": "#5a6a3a"},
	"venom": {"n": "Venom Dragon", "el": "poison", "c": "#3a6a2a", "c2": "#7a3a9a"}, "shadow": {"n": "Shadow Dragon", "el": "void", "c": "#2a1a3a", "c2": "#a040ff"},
	"tide": {"n": "Tide Dragon", "el": "frost", "c": "#1a7a8a", "c2": "#3ac8c8"}, "wind": {"n": "Wind Dragon", "el": "shock", "c": "#e8ecf0", "c2": "#5ab0ff"},
	"crystal": {"n": "Crystal Dragon", "el": "holy", "c": "#b89ad8", "c2": "#ffb8ff"}, "magma": {"n": "Magma Dragon", "el": "fire", "c": "#2a1a14", "c2": "#ff7a1a"},
	"bone": {"n": "Bone Dragon", "el": "void", "c": "#d8ceb4", "c2": "#7affd0"}, "sun": {"n": "Sun Dragon", "el": "holy", "c": "#e8b030", "c2": "#fff8c0"}}
const RAGE := [{"n": "Young", "s": 1.6, "hp": 0.9, "dmg": 0.9}, {"n": "", "s": 2.5, "hp": 1.6, "dmg": 1.15}, {"n": "Elder", "s": 3.6, "hp": 3.2, "dmg": 1.45}]
const RGOD := {"space": {"n": "Astraveth", "t": "the Space Dragon", "col": "#9ab0ff", "at": [6650, 430], "el": "void", "kit": ["spiral", "homing3", "meteors", "laser", "ring"]},
	"time": {"n": "Chronavar", "t": "the Time Dragon", "col": "#7affe8", "at": [7300, 360], "el": "holy", "kit": ["runes", "spiral", "laser", "ring", "homing3"]},
	"wealth": {"n": "Aurumvex", "t": "the Wealth Dragon", "col": "#ffd84a", "at": [7850, 420], "el": "fire", "kit": ["fireballs", "spread5", "meteors", "flame", "ring"]},
	"ruler": {"n": "Regnathar", "t": "the Ruler Dragon", "col": "#c070ff", "at": [8150, 700], "el": "shock", "kit": ["flame", "hellfire", "meteors", "spiral", "raise"]}}
const RGQ := {
	"space": [{"k": "walk", "n": 3000, "d": "Walk 3,000 tiles of the Wyrmreach, so the distances learn your feet."}, {"k": "kill", "f": "w_shadow", "n": 12, "d": "Slay 12 Shadow Dragons. They eat my starlight."},
		{"k": "giant", "id": "eye", "d": "Find the Rift-Eye of the Shattered Plains and look into it."}, {"k": "mats", "n": 8, "r": 5, "d": "Bring me 8 materials of rarity Legendary or better."},
		{"k": "kill", "f": "night", "n": 30, "d": "Slay 30 monsters under the night sky."}, {"k": "visit", "x": 8250, "z": 260, "r": 160, "d": "Stand at the north-east edge of the world."},
		{"k": "visit", "x": 260, "z": 260, "r": 160, "d": "Stand at the north-west edge of the world."}, {"k": "ride", "n": 2000, "d": "Fly 2,000 tiles on a winged mount."},
		{"k": "titan", "id": "wraith", "d": "Defeat Nyx the Starless, who tries to put out the stars."}, {"k": "kill", "f": "wyrm", "n": 40, "d": "Slay 40 dragons of the Wyrmreach."}],
	"time": [{"k": "floor", "n": 40, "d": "Clear floor 40 of the Forgeborn Depths."}, {"k": "titan", "id": "clock", "d": "Defeat the Chronomancer, my foolish student."},
		{"k": "night", "n": 240, "d": "Keep watch for four minutes of a Wyrmreach night."}, {"k": "kill", "f": "w_bone", "n": 25, "d": "Slay 25 Bone Dragons. They should not be alive. Fix that."},
		{"k": "giant", "id": "walkers", "d": "Stand beneath one of the Wanderers."}, {"k": "poi", "p": "vking", "r": 900, "d": "Look upon the king who asked for forever."},
		{"k": "mats", "n": 10, "r": 5, "d": "Bring me 10 materials of rarity Legendary or better."}, {"k": "kill", "f": "elder", "n": 15, "d": "Slay 15 Elder Dragons."},
		{"k": "floor", "n": 70, "d": "Clear floor 70 of the Forgeborn Depths."}, {"k": "kill", "f": "wyrmland", "n": 60, "d": "Slay 60 monsters in the Wyrmreach."}],
	"wealth": [{"k": "coins", "n": 50000, "d": "Pay me 50,000 coins. A deposit."}, {"k": "kill", "f": "w_sun", "n": 20, "d": "Slay 20 Sun Dragons. Their gold is mine."},
		{"k": "titan", "id": "genie", "d": "Defeat Zahir of the Lamp, a thief of lamps."}, {"k": "poi", "p": "vking", "r": 900, "d": "Go and see what greed did to Vaseshamel."},
		{"k": "wish", "d": "Rub Yusoshi's lamp and spend at least one wish."}, {"k": "kill", "f": "alpha", "n": 25, "d": "Slay 25 Alpha monsters. Strength is a kind of wealth."},
		{"k": "mats", "n": 12, "r": 5, "d": "Bring me 12 materials of rarity Legendary or better."}, {"k": "coins", "n": 150000, "d": "Pay me 150,000 coins."},
		{"k": "kill", "f": "w_crystal", "n": 20, "d": "Slay 20 Crystal Dragons. I collect their scales."}, {"k": "coins", "n": 300000, "d": "Pay me 300,000 coins. The last instalment."}],
	"ruler": [{"k": "tame", "n": 2, "d": "Tame 2 creatures. Learn to be obeyed gently."}, {"k": "kill", "f": "elder", "n": 10, "d": "Slay 10 Elder Dragons who forgot to bow."},
		{"k": "titan", "id": "frostdragon", "d": "Defeat Glacivar the Frost Wyrm, a lesser wyrm with ambitions."}, {"k": "nests", "d": "Visit the nests of all four God Dragons."},
		{"k": "kill", "f": "w_magma", "n": 20, "d": "Slay 20 Magma Dragons."}, {"k": "anelse", "d": "Win the Last Light from Anelse."},
		{"k": "mats", "n": 15, "r": 5, "d": "Bring me 15 materials of rarity Legendary or better."}, {"k": "kill", "f": "alpha", "n": 20, "d": "Slay 20 Alpha monsters."},
		{"k": "titan", "id": "skelarmy", "d": "Defeat the Bone King, a false king."}, {"k": "kill", "f": "wyrm", "n": 80, "d": "Slay 80 dragons of the Wyrmreach."}]}
const RGLINE := {"space": ["I folded the stars to make room for your little world. And you have come to bother me.", "Serve me, and I will teach you to step through space itself.", "Raise your blade against me, and I will scatter you across a thousand skies.", "Then we have an accord. Bring me what I ask, and the distances will bend for you.", "So... even the sky can fall. Take the blade. I do not need it any more."],
	"time": ["I have watched this moment a thousand times. You always say the same thing.", "Work with me, and I will lend you a moment of my patience: time itself, slowed.", "Fight me, and you will fight every version of me that ever was.", "Good. This is one of the better endings.", "I did not see this one. How... wonderful."],
	"wealth": ["Ah, a customer. Everything has a price, knight. Even you.", "Help me, and every merchant in the land will lower their prices for you.", "Steal from me, and I will take everything you own, and then some.", "A fine bargain. I always win, but so, today, do you.", "My hoard... my beautiful hoard... take the blade, thief, and leave the gold."],
	"ruler": ["Bow. Every dragon in this land answers to me.", "Earn my favour, and dragons will answer to you as well.", "Challenge me, and you challenge the crown of every sky.", "Rise, then. You may command what I command.", "The crown... falls. Take my blade, and rule well, or not at all."]}
const RGGIFT := {"space": "Astraveth's Folded Star: press {key:step} to step 25 tiles forward through space (once a second, while you carry the Star).",
	"time": "Chronavar's Patience: press {key:slide} to slow time around you for 6 seconds (once every 45 seconds).",
	"wealth": "Aurumvex's Favour: 15% of every coin you spend comes back to you.",
	"ruler": "Regnathar's Crown-right: weaken a wild dragon below a third of its health, then press {key:use} beside it to tame it."}
const FANG := {"space": "Astraveth's Fang", "time": "Chronavar's Fang", "wealth": "Aurumvex's Fang", "ruler": "Regnathar's Fang"}
const RGOFFER := 30
const RGSC := 14.0            # how big a God Dragon is (the original's is 16)
const ANSC := 10.0

var g
static var pois: Array = []   # {k: anelse / gnest / vking, x, z, god, name}
var deco := {}                # poi key -> Node3D
var gods := {}                # god id -> the sleeping Enemy
var talked := {}
var fight := {}               # the God Dragon fight: {id, e, t, sp}
var an := {}                  # the Anelse fight: {e, t}
var roar := {}
var last_p := Vector2.INF
var ts := 0.0
var slow_on := 0.0; var slow_cd := 0.0; var zcd := 0.0
var coins_seen := -1
var rebate := 0
var tame_e = null             # a weakened dragon you can tame
var tint: ColorRect
var god_page := ""            # the God Dragon whose page is open
var sure := false


static func setup(craft) -> void:
	# the Wyrmreach's own materials (they had been lost in the original's music table: put back the same way)
	if not craft.WBASE.has("wyrm"): craft.WBASE["wyrm"] = {"lv": 88, "off": 2, "n": "The Wyrmreach"}
	if craft.MATS.any(func(m): return m.b == "wyrm"): return
	var f := FileAccess.open("res://data/wyrm.json", FileAccess.READ)
	if f == null: return
	var RM: Array = JSON.parse_string(f.get_as_text()).RLMAT
	for row in RM:
		var line: String = row[0]; var names: PackedStringArray = str(row[2]).split(","); var o: Dictionary = row[3]
		for t in names.size():
			var id := "wyrm.%s.%d" % [line, t]
			var rar: int = int(o.rar[t]) if o.has("rar") else mini(5, t + 2)
			var m := {"id": id, "n": names[t], "b": "wyrm", "line": line, "role": row[1], "t": t, "rar": rar, "lv": 88 + t * 5 + (8 if rar >= 6 else 0), "c": o.get("c", "#c8401a"),
				"pats": o.get("pats", []), "mods": (o.mods.slice(0, 1 + (t >> 1)) if o.has("mods") else []), "fx": ([o.fx[t]] if o.has("fx") else []),
				"el": (o.el[t] if o.has("el") else null), "no": craft.MATS.size() + 1}
			if line == "trophy":
				m.pats = [o.pats[t]] if o.has("pats") else []
				m.mods = [o.mods[t]] if o.has("mods") else []
			craft.MATS.append(m); craft.MATI[id] = m


func _ready() -> void:
	tint = ColorRect.new(); tint.color = Color(0.23, 1.0, 0.91, 0.0); tint.set_anchors_preset(Control.PRESET_FULL_RECT); tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var cl := CanvasLayer.new(); cl.layer = 1; add_child(cl); cl.add_child(tint)


# ---------------------------------------------------------------- the places (deterministic: laid out once)

static func _in_w(x: float, z: float) -> bool: return Wild.land_at(x, z) == "wyrm"


static func _spot(tx: float, tz: float, m: float) -> Vector2:
	var r := 0.0
	while r < 600.0:
		var a := 0.0
		while a < TAU:
			var x := roundf(tx + cos(a) * r); var z := roundf(tz + sin(a) * r)
			if z >= 120.0 and _in_w(x, z):
				var ok := true
				for q in 8:
					var b := q / 8.0 * TAU
					if not _in_w(x + cos(b) * m, z + sin(b) * m): ok = false; break
				if ok and not pois.any(func(p): return Vector2(p.x - x, p.z - z).length() < m + 40.0): return Vector2(x, z)
			a += maxf(0.15, 20.0 / maxf(r, 20.0))
		r += 20.0
	return Vector2(tx, tz)


static func ensure() -> void:
	if not pois.is_empty(): return
	var a := _spot(7000, 1250, 60)   # the port's Wyrmreach is the north-east land alone: the places move into it
	pois.append({"k": "anelse", "x": a.x, "z": a.y, "name": "Anelse's Nest"})
	for id in RGOD:
		var q := _spot(RGOD[id].at[0], RGOD[id].at[1], 90)
		pois.append({"k": "gnest", "god": id, "x": q.x, "z": q.y, "name": RGOD[id].n + "'s Nest"})
	pois.append(_king_spot())


## where Vaseshamel, the Chained King, sits in the desert (rKingPois; Part 41 builds him)
static func _king_spot() -> Dictionary:
	var inD := func(x: float, z: float) -> bool: return Wild.land_at(x, z) == "desert"
	var best := Vector2(4950, 2750); var bs := 1e18   # in the port's desert (one land west of the original's)
	var z := 2250
	while z <= 4150:
		var x := 4350
		while x <= 6250:
			var ok: bool = inD.call(x, z)
			if ok:
				for k in 12:
					var q := k / 12.0 * TAU
					if not inD.call(x + cos(q) * 330.0, z + sin(q) * 330.0): ok = false; break
			if ok:
				var md := 1e9
				for K in Realms.K.values():
					if K is Dictionary and K.has("x"): md = minf(md, Vector2(float(K.x) - x, float(K.z) - z).length() - 320.0)
				for T in Realms.towns: md = minf(md, Vector2(float(T.x) - x, float(T.z) - z).length())
				if md >= 400.0:
					var hd := absf(Vector2(x - 7300, z - 3200).length() - 650.0)
					var sc := Vector2(x - 4950, z - 2750).length() + (6000.0 if hd < 340.0 else 0.0)
					if sc < bs: bs = sc; best = Vector2(x, z)
			x += 50
		z += 50
	return {"k": "vking", "x": best.x, "z": best.y, "name": "The Chained King"}


## while the world is laid out: the nests flatten and clear the land around them (rPoiOps' plazas)
static func layout() -> void:
	pois = []
	ensure()
	for q in pois:
		if q.k == "vking": continue
		var r := 34 if q.k == "anelse" else 62
		Realms._clear(int(q.x), int(q.z), r)
		Realms.spots.append([q.x, q.z, float(r) - 6.0, float(r) + 50.0])


static func poi(k: String, god := "") -> Dictionary:
	ensure()
	for p in pois:
		if p.k == k and (god == "" or p.get("god", "") == god): return p
	return {}


# ---------------------------------------------------------------- saved state (the world's: shared by its characters)

func G() -> Dictionary:
	if not g.prog.has("rgod") or not (g.prog.rgod is Dictionary): g.prog.rgod = {}
	for id in RGOD:
		if not g.prog.rgod.has(id): g.prog.rgod[id] = {"met": 0, "dead": 0, "pact": 0, "q": 0, "c": 0.0, "gift": 0, "t0": 0}
	return g.prog.rgod
func nests() -> Dictionary:
	if not g.prog.has("rgnest") or not (g.prog.rgnest is Dictionary): g.prog.rgnest = {}
	return g.prog.rgnest
func anst() -> Dictionary:
	if not g.prog.has("ran") or not (g.prog.ran is Dictionary): g.prog.ran = {"won": 0}
	return g.prog.ran
func gift(id: String) -> bool: return int(G()[id].gift) == 1


# ---------------------------------------------------------------- the dragons

static func def(type: String, age: int) -> Dictionary:
	var T: Dictionary = RWY[type]; var A: Dictionary = RAGE[age]
	return {"no": 7000 + RWY.keys().find(type) * 3 + age, "name": ((A.n + " ") if A.n != "" else "") + T.n, "body": "dragon", "boss": false, "s": A.s,
		"hp": 90.0 * A.hp * 1.25, "dmg": 11.0 * A.dmg, "c": T.c, "acc": T.c2, "el": T.el, "elder": age == 2, "wyrm": type, "wage": age, "minF": 1, "fly": true,
		"shot": "spread", "rate": 2.4, "kit": ["flame", "fireballs"]}


## what spawns in the Wyrmreach: mostly dragons, older and more of them the further north you go (rWyrmMon)
static func wild_mon(lv: int):
	if randf() > 0.62: return null
	var t: String = RWY.keys()[randi() % 12]
	var r := randf(); var north := (lv - 80) / 40.0
	var age := 2 if r < 0.08 + north * 0.25 else (1 if r < 0.55 + north * 0.2 else 0)
	return def(t, age)


# ---------------------------------------------------------------- every frame

func tick(dt: float) -> void:
	zcd -= dt; slow_cd -= dt
	_slow_tick(dt)
	_wealth_tick()
	if not g.in_wild or g.in_cave or Wild.deep:
		for k in deco.keys(): deco[k].queue_free()
		deco = {}; gods = {}; tame_e = null
		return
	ensure()
	var p = g.player
	var P := Vector2(p.x, p.z)
	for q in pois:
		if q.k == "vking": continue
		var key: String = q.k + ":" + str(q.get("god", ""))
		var d := P.distance_to(Vector2(q.x, q.z))
		if not deco.has(key) and d < 400.0: deco[key] = _build(q)
		elif deco.has(key) and d > 500.0: deco[key].queue_free(); deco.erase(key)
	_gods_tick(dt, P)
	_an_tick(dt, P)
	_tasks_tick(dt, P)
	_tame_tick(P)


func _mat(c: Color, e := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new(); m.albedo_color = c; m.roughness = 0.9
	if e > 0.0: m.emission_enabled = true; m.emission = c; m.emission_energy_multiplier = e
	return m


func _mesh(par: Node3D, mesh: Mesh, p: Vector3, m: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new(); mi.mesh = mesh; mi.material_override = m; mi.position = p; mi.rotation = rot; par.add_child(mi); return mi


func _cone(r: float, h: float) -> CylinderMesh:
	var c := CylinderMesh.new(); c.top_radius = 0.0; c.bottom_radius = r; c.height = h; c.radial_segments = 6; return c


## a nest's ring of bone spikes and its god's things, or Anelse and her plaza
func _build(q: Dictionary) -> Node3D:
	var n := Node3D.new(); add_child(n)
	var y0: float = Wild.gy(q.x, q.z)
	n.position = Vector3(q.x + 0.5, y0, q.z + 0.5)
	if q.k == "gnest":
		var id: String = q.god
		var bc := Color("#d8b050") if id == "wealth" else (Color("#3a3a6a") if id == "space" else (Color("#a8946a") if id == "time" else Color("#5a3a6a")))
		var bone := _mat(bc)
		var gold := _mat(Color("#e8c040"), 0.3)
		var spike := MegaArt.mesh_of("nest_spike", "nest_spike")
		if spike != null:   # the new carved horn-spikes and painted bone and gold (MegaArt)
			bone = MegaArt.mat("bone", 0.15, bc.lightened(0.35))
			gold = MegaArt.mat("gold", 0.3); gold = gold.duplicate(); gold.emission_enabled = true; gold.emission = Color("#e8c040"); gold.emission_energy_multiplier = 0.15
			var sb := MegaArt.mat("bone", float(MegaArt.data().get("tiles", {}).get("nest_spike", 6.0)), bc.lightened(0.35))
			for i in 16:
				var a := i / 16.0 * TAU; var r := 50.0 + (i % 3) * 2.0; var h := 18.0 + (i * 7 % 11) * 2.2; var w := (2.2 + (i % 4) * 0.5) / 0.12
				var mi := MeshInstance3D.new(); mi.mesh = spike; mi.material_override = sb; n.add_child(mi)
				mi.transform = Transform3D(Basis(Vector3.UP, atan2(-cos(a), -sin(a))) * Basis(Vector3.RIGHT, 0.2) * Basis.from_scale(Vector3(w, h, w)), Vector3(cos(a) * r, -1.0, sin(a) * r))
		else:
			for i in 16:
				var a := i / 16.0 * TAU; var r := 50.0 + (i % 3) * 2.0; var h := 18.0 + (i * 7 % 11) * 2.2
				_mesh(n, _cone(2.2 + (i % 4) * 0.5, h), Vector3(cos(a) * r, h / 2.0 - 1.0, sin(a) * r), bone, Vector3(-sin(a) * 0.35, 0, cos(a) * 0.35))
		match id:
			"wealth":
				for i in 40:
					var a := i * 2.39; var r := 6.0 + (i % 9) * 4.2; var s := 2.0 + (i % 5) * 1.4
					var c := CylinderMesh.new(); c.top_radius = 0.0; c.bottom_radius = s * 1.6; c.height = s; c.radial_segments = 10
					_mesh(n, c, Vector3(cos(a) * r, s / 2.0 - 0.3, sin(a) * r), gold)
			"time":
				for i in 5:
					var t := TorusMesh.new(); t.inner_radius = 10.0 + i * 7.0 - 0.8; t.outer_radius = 10.0 + i * 7.0 + 0.8
					var ring := _mesh(n, t, Vector3(0, 12.0 + i * 3.0, 0), bone, Vector3(0.25 * i, i * 0.6, 0)); ring.set_meta("spin", (1.0 if i % 2 else -1.0) * (0.05 + i * 0.02))
			"space":
				for i in 14:
					var s2 := SphereMesh.new(); s2.radius = 2.0 + (i % 4) * 1.5; s2.height = s2.radius * 2.0; s2.radial_segments = 6; s2.rings = 3
					var a := i / 14.0 * TAU; var rr := 22.0 + (i % 3) * 6.0
					var rk := _mesh(n, s2, Vector3(cos(a) * rr, 14.0 + (i % 5) * 6.0, sin(a) * rr), bone); rk.set_meta("bob", i)
			"ruler":
				for i in 6:
					var a := i / 6.0 * TAU
					var c2 := CylinderMesh.new(); c2.top_radius = 2.2; c2.bottom_radius = 3.0; c2.height = 34.0; c2.radial_segments = 6
					_mesh(n, c2, Vector3(cos(a) * 36.0, 17.0, sin(a) * 36.0), bone)
					_mesh(n, _cone(2.6, 6.0), Vector3(cos(a) * 36.0, 37.0, sin(a) * 36.0), gold)
		Signs.posted(n, str(q.name), Vector3(0, Wild.gy(q.x + 0.5, q.z + 60.5) - y0, 60.0), 0.0, Color(RGOD[id].col))
	else:
		# Anelse: a tall stone angel, hands on the hilt of a sword of light
		var stone := _mat(Color("#cfc8bc")); var light := _mat(Color("#fff4d0"), 2.5)
		var k := ANSC / 10.0
		var ang := MegaArt.scene("anelse")
		var floor_m: Material = _mat(Color("#8a8278"))
		if ang != null: stone = MegaArt.mat("stone", 0.4, Color("#e8e2d8")); floor_m = MegaArt.mat("stone", 0.12, Color("#a8a096"))
		var plaza := CylinderMesh.new(); plaza.top_radius = 22.0; plaza.bottom_radius = 22.5; plaza.height = 0.3; plaza.radial_segments = 32
		_mesh(n, plaza, Vector3(0, 0.05, 0), floor_m)
		for i in 12:
			var a := i / 12.0 * TAU
			var bm := BoxMesh.new(); bm.size = Vector3(1.4, 2.0 + (i % 3) * 1.4, 1.4); _mesh(n, bm, Vector3(cos(a) * 24.0, bm.size.y / 2.0, sin(a) * 24.0), stone)
		if ang != null:   # the carved angel (MegaArt "anelse"), same size and hilt as the block build
			ang.name = "angel"; ang.scale = Vector3.ONE * k; n.add_child(ang)
			MegaArt.dress(ang, "anelse", {"stone": MegaArt.slot_mat("stone", "anelse").duplicate(), "glow": light}, true)
			var l2 := OmniLight3D.new(); l2.light_color = Color("#fff4d0"); l2.light_energy = 2.0; l2.omni_range = 12.0; l2.position = Vector3(0, 5.0, 2.4); ang.add_child(l2)
			Signs.posted(n, "Anelse's Nest", Vector3(0, Wild.gy(q.x + 0.5, q.z + 27.5) - y0, 27.0), 0.0, Color("#fff4d0"))
			return n
		var body := Node3D.new(); body.name = "angel"; n.add_child(body)
		var B := func(s: Vector3, p: Vector3, m: Material, r := Vector3.ZERO) -> void:
			var bm2 := BoxMesh.new(); bm2.size = s * k; _mesh(body, bm2, p * k, m, r)
		B.call(Vector3(2.4, 1.2, 1.6), Vector3(0, 0.6, 0), stone)
		B.call(Vector3(2.0, 5.0, 1.4), Vector3(0, 3.6, 0), stone)
		B.call(Vector3(2.8, 3.2, 1.6), Vector3(0, 7.6, 0), stone)
		B.call(Vector3(1.3, 1.5, 1.3), Vector3(0, 10.0, 0), stone)
		for s in [-1.0, 1.0]:
			B.call(Vector3(0.6, 3.2, 0.6), Vector3(s * 1.1, 7.2, 0.8), stone, Vector3(-0.5, 0, 0))
			B.call(Vector3(4.6, 7.0, 0.3), Vector3(s * 3.2, 9.0, -0.9), stone, Vector3(0, s * 0.35, s * -0.35))
		B.call(Vector3(0.25, 5.4, 0.12), Vector3(0, 3.0, 1.9), light)
		B.call(Vector3(1.4, 0.2, 0.25), Vector3(0, 5.8, 1.9), light)
		var l := OmniLight3D.new(); l.light_color = Color("#fff4d0"); l.light_energy = 2.0; l.omni_range = 12.0; l.position = Vector3(0, 5.0 * k, 2.4 * k); body.add_child(l)
		Signs.posted(n, "Anelse's Nest", Vector3(0, Wild.gy(q.x + 0.5, q.z + 27.5) - y0, 27.0), 0.0, Color("#fff4d0"))
	return n


# ---------------------------------------------------------------- the God Dragons

func nest_of(id: String) -> Dictionary: return poi("gnest", id)


func _god_def(id: String) -> Dictionary:
	var D: Dictionary = RGOD[id]
	return {"no": 7600 + RGOD.keys().find(id), "name": D.n + ", " + D.t, "body": "dragon", "boss": true, "s": RGSC, "hp": 9500.0, "c": D.col, "acc": D.col, "el": D.el,
		"shot": "boss", "rate": 1.1, "dmg": 32.0, "kit": D.kit, "minF": 1, "fly": true, "elder": false}


func _gods_tick(dt: float, P: Vector2) -> void:
	var GG := G()
	for id in RGOD:
		var N := nest_of(id); if N.is_empty(): continue
		var gs: Dictionary = GG[id]
		var d := P.distance_to(Vector2(N.x, N.z))
		var e = gods.get(id)
		if e != null and not is_instance_valid(e): gods.erase(id); e = null
		var want: bool = int(gs.dead) == 0 and not (not fight.is_empty() and fight.id == id) and d < 300.0
		if want and e == null:
			var f0: int = g.floor_n; g.floor_n = maxi(118, Wild.level_at(N.x, N.z) + 6)
			e = g.spawn(_god_def(id), N.x + 0.5, N.z + 0.5)
			g.floor_n = f0
			e.dormant = true; e.set_meta("rgodS", id); e.set_meta("lv", 118); gods[id] = e
		elif not want and e != null and fight.get("e") != e: g.enemies.erase(e); e.queue_free(); gods.erase(id); e = null
		if e != null and not e.dormant and fight.is_empty(): start_fight(id)   # you walked right up and woke it
		# it roars now and then; the ground shakes the closer you are
		roar[id] = float(roar.get(id, 8.0)) - dt
		if e != null and roar[id] <= 0.0 and d < 1400.0:
			roar[id] = 22.0 + randf() * 25.0
			var k := maxf(0.0, 1.0 - d / 1400.0); g.shake(0.2 + k * 0.9); Sfx.play("rumble", linear_to_db(0.3 + k * 0.7))
		var dk: String = "gnest:" + id
		if deco.has(dk):
			for o in deco[dk].get_children():
				if o.has_meta("spin"): o.rotation.z += float(o.get_meta("spin")) * dt
				if o.has_meta("bob"): o.position.y += sin(g.time * 0.8 + float(o.get_meta("bob"))) * dt * 0.6
		if d < 120.0 and not nests().has(id): nests()[id] = 1
		if int(gs.dead) == 0 and fight.is_empty() and d < 80.0 and not talked.get(id, false) and not g.stations.visible:
			talked[id] = true; meet(id)
		if d > 160.0: talked[id] = false
	if not fight.is_empty(): _fight_tick(dt)


## you come close: it speaks, and the Chronicle opens its chapter
func meet(id: String) -> void:
	var gs: Dictionary = G()[id]
	gs.met = 1
	g.vast.lore_open("g_" + id)
	say(id, 0)
	open_god(id)


func say(id: String, i: int) -> void:
	g.say(RGOD[id].n + ", " + RGOD[id].t + ": " + RGLINE[id][i], Color(RGOD[id].col))


func open_god(id: String) -> void:
	god_page = id; sure = false
	g.stations.open("rgod")


func offer_count() -> int:
	var n := 0
	for k in g.player.mats:
		var m = g.craft.MATI.get(k)
		if m and int(m.rar) >= 5 and m.b in ["divine", "wyrm"]: n += int(g.player.mats[k])
	return n


func mats_have(minr: int, lands = null) -> int:
	var n := 0
	for k in g.player.mats:
		var m = g.craft.MATI.get(k)
		if m and int(m.rar) >= minr and (lands == null or m.b in lands): n += int(g.player.mats[k])
	return n


func take_mats(n: int, minr: int, lands = null) -> void:
	var L: Array = g.player.mats.keys().map(func(k): return g.craft.MATI.get(k)).filter(func(m): return m != null and int(m.rar) >= minr and (lands == null or m.b in lands))
	L.sort_custom(func(a, b): return int(a.rar) < int(b.rar))
	for m in L:
		while n > 0 and int(g.player.mats.get(m.id, 0)) > 0:
			g.player.mats[m.id] = int(g.player.mats[m.id]) - 1; n -= 1
		if int(g.player.mats.get(m.id, 0)) <= 0: g.player.mats.erase(m.id)


## an accord: 30 divine materials, then ten tasks
func ally(id: String) -> String:
	var gs: Dictionary = G()[id]
	if int(gs.pact) or int(gs.gift): return ""
	if offer_count() < RGOFFER:
		say(id, 1)
		return "You need %d divine materials (rarity Legendary or better, from the Celestial Heights or the Wyrmreach). You have %d." % [RGOFFER, offer_count()]
	take_mats(RGOFFER, 5, ["divine", "wyrm"])
	gs.pact = 1; gs.q = 0; gs.c = 0.0; gs.t0 = Time.get_unix_time_from_system()
	say(id, 3); g.save_now()
	return "An accord with %s. Ten tasks: come back to its nest to see them." % RGOD[id].n


func start_fight(id: String) -> void:
	var N := nest_of(id)
	var e = gods.get(id)
	if e == null or not is_instance_valid(e):
		var f0: int = g.floor_n; g.floor_n = 118
		e = g.spawn(_god_def(id), N.x + 0.5, N.z + 0.5); g.floor_n = f0; gods[id] = e
	e.dormant = false; e.aggro = true; e.set_meta("rgod", id); e.set_meta("lv", 118)
	g.strikes.ask(e); boss_floor(e, 120.0)   # (the health its table gives it first: the floor has the last word)
	g.guard = e; g.boss_fight = true
	fight = {"id": id, "e": e, "t": 0.0, "sp": 6.0}
	g.shake(1.2); Sfx.play("rumble", 0.0)
	g.say(RGOD[id].n + " rises. The ground shakes.", Color(RGOD[id].col))


## a boss is always a real fight: never less health than this many of your strongest hits (rBossFloor)
func boss_floor(e, n: float) -> void:
	var b := 0.0
	for w in g.player.hot:
		if w is Dictionary: b = maxf(b, float(w.get("dmg", 0.0)))
	var m := b * (1.0 + float(g.player.st.get("dmg", 0.0))) * n
	if m > e.max_hp: e.hp = m; e.max_hp = m


func _fight_tick(dt: float) -> void:
	var F := fight; var e = F.e; var N := nest_of(F.id)
	F.t += dt
	var p = g.player
	var d := Vector2(N.x - p.x, N.z - p.z).length()
	if not is_instance_valid(e): fight = {}; return
	if g.over or d > 180.0:
		g.enemies.erase(e); e.queue_free(); gods.erase(F.id)
		for q in g.enemies.duplicate():
			if q.has_meta("rgodM"): g.enemies.erase(q); q.queue_free()
		if g.guard == e: g.guard = null; g.boss_fight = false
		fight = {}
		g.say(RGOD[F.id].n + " settles back into its nest, unhurt.", Color(RGOD[F.id].col))
		return
	if e.hp <= 0.0: return
	if randf() < dt / 3.5: g.shake(0.35)
	F.sp -= dt * g.powers.time_k(e)
	if F.sp <= 0.0:
		F.sp = {"ruler": 30.0, "wealth": 8.0, "space": 9.0, "time": 10.0}[F.id]   # (ruler: his dragons fight like the wild ones now, so between two calls there is time for him alone)
		match F.id:
			"space" when e.sk_on != 1:   # (with real attacks it folds the distance itself: data/foes/name_astraveth_the_space_dragon.json)
				var a := randf() * TAU; var r := 12.0 + randf() * 20.0
				var x: float = N.x + 0.5 + cos(a) * r; var z: float = N.z + 0.5 + sin(a) * r
				g.fx_ring(Vector3(e.x, 0.2, e.z), 4.0, Color("#9ab0ff"))
				if not g.dun.collide(x, z, e.wall_r()) and not g.wild.in_water(x, z): e.x = x; e.z = z   # never into rock or the sea
				g.fx_ring(Vector3(x, 0.2, z), 4.0, Color("#9ab0ff"))
				g.say("Astraveth folds the distance and is somewhere else.", Color("#9ab0ff"))
			"time" when e.sk_on != 1:   # (now whatever of its attacks touches you slows you; this one nobody could step out of)
				g.vast.give_fx("drag", 3.5); g.say("Chronavar slows the moment around you.", Color("#7affe8"))
			"wealth":
				var lost: int = mini(p.coins, roundi(p.coins * 0.02))
				if lost > 0: p.coins -= lost; coins_seen = p.coins; g.say("Aurumvex's gold-storm tears %d coins from your purse!" % lost, Color("#ffd84a"))
			"ruler":
				var more := 0 if g.enemies.any(func(q): return q.has_meta("rgodM")) else 2   # two at its side, and more only when both have fallen
				for k in more:
					var a2 := randf() * TAU
					var x2: float = N.x + 0.5 + cos(a2) * 14.0; var z2: float = N.z + 0.5 + sin(a2) * 14.0
					if g.wild.is_wall(x2, z2): continue
					var f0: int = g.floor_n; g.floor_n = 112
					var m = g.spawn(def(RWY.keys()[randi() % 12], 0), x2, z2)   # young ones: you see him over them, and they fall fast
					g.floor_n = f0
					m.minion = true; m.set_meta("rgodM", true); m.set_meta("lv", 112); m.aggro = true
					m.set_meta("horde", true)   # like a Titan's followers they strike by turns, and softer: the fight is with him
				if more > 0: g.say("Regnathar calls his dragons to him!", Color("#c070ff"))


func _god_down(e) -> void:
	var id: String = e.get_meta("rgod")
	var gs: Dictionary = G()[id]
	gs.dead = 1; gs.pact = 0
	fight = {}; gods.erase(id)
	for q in g.enemies:
		if q.has_meta("rgodM"): q.hp = 0.0
	var it: Dictionary = DB.make_item(7, 120, "atk")
	it.name = FANG[id]; it.fang = id
	g.add_pickup("item", e.x, e.z + 1.0, {"it": it})
	_boss_loot(e)
	say(id, 4)
	g.say(RGOD[id].n + " has fallen. Its fang lies on the ground: " + FANG[id] + ". It will never rise again.", Color("#ffcf9a"))
	g.quests.life_add("bosses")
	g.save_now()


## both kinds of boss: coins, six Wyrmreach materials and a Mythic weapon (rBossDown)
func _boss_loot(e) -> void:
	g.drop_coins(240.0 * 40.0, e.x, e.z)
	for k in 6:
		var m: Dictionary = g.craft.roll_mat(120.0, "wyrm"); g.craft.add_mat(m.id)
	g.add_pickup("item", e.x + 0.8, e.z, {"it": DB.make_item(6, 120, "atk")})
	g.shake(1.0); Sfx.play("stairs")


# ---------------------------------------------------------------- the ten tasks

func task(id: String) -> Dictionary:
	var gs: Dictionary = G()[id]
	if int(gs.q) >= 10: return {}
	return RGQ[id][int(gs.q)]


func task_text(id: String) -> String:
	var gs: Dictionary = G()[id]; var Q := task(id)
	if Q.is_empty(): return ""
	var c := float(gs.c)
	match Q.k:
		"kill", "tame": return "Progress: %d / %d" % [mini(int(c), Q.n), Q.n]
		"walk", "ride": return "Progress: %d / %d tiles" % [mini(int(c), Q.n), Q.n]
		"night": return "Progress: %d / %d seconds" % [mini(int(c), Q.n), Q.n]
		"mats": return "You have %d that would do. Give them here." % mats_have(int(Q.r))
		"coins": return "You have %d coins." % g.player.coins
		"floor": return "Deepest floor: %d" % int(g.best_floor)
	return "Not done yet."


func task_done(id: String) -> void:
	var gs: Dictionary = G()[id]
	gs.q = int(gs.q) + 1; gs.c = 0.0; gs.t0 = Time.get_unix_time_from_system()
	Sfx.play("chest")
	if int(gs.q) >= 10:
		gs.gift = 1; _give_gift(id); g.save_now(); return
	g.say(RGOD[id].n + ": task done. Next: " + RGQ[id][int(gs.q)].d, Color(RGOD[id].col))
	g.save_now()


func _give_gift(id: String) -> void:
	if id == "space":
		var it: Dictionary = DB.make_gear("trk", 7, 120)
		it.name = "Astraveth's Folded Star"; it.rstar = true; it.s["spd"] = float(it.s.get("spd", 0.0)) + 0.1
		g.player.bag.append(it)
	say(id, 3)
	g.say(RGOD[id].n + " gives you its gift. " + RGGIFT[id], Color("#ffcf9a"))


func give(id: String) -> String:
	var Q := task(id)
	if Q.is_empty(): return ""
	if Q.k == "mats":
		var have := mats_have(int(Q.r))
		if have < int(Q.n): return "Not enough yet: %d / %d." % [have, Q.n]
		take_mats(int(Q.n), int(Q.r)); task_done(id); return "Given."
	if Q.k == "coins":
		if g.player.coins < int(Q.n): return "Not enough coins yet."
		g.player.coins -= int(Q.n); coins_seen = g.player.coins; task_done(id); return "Paid."
	return ""


func _night() -> bool: return g.sky.tod > 0.55 or g.sky.tod < 0.02


func kill_match(f: String, e) -> bool:
	var m: Dictionary = e.m
	match f:
		"any": return true
		"wyrm": return m.has("wyrm")
		"elder": return m.has("wyrm") and int(m.get("wage", 0)) == 2
		"alpha": return e.has_meta("alpha") or (m.get("elder", false) and not m.has("wyrm"))   # the port's elder monsters stand in until alphas come
		"night": return _night()
		"wyrmland": return g.in_wild and Wild.land_at(e.x, e.z) == "wyrm"
	if f.begins_with("w_"): return str(m.get("wyrm", "")) == f.substr(2)
	return false


## every kill: the God Dragons' tasks, and the two kinds of boss
func on_kill(e) -> void:
	if e.has_meta("ranel"): _an_won(e)
	if e.has_meta("rgod"): _god_down(e)
	var GG := G()
	for id in GG:
		var gs: Dictionary = GG[id]
		if not int(gs.pact) or int(gs.gift): continue
		var Q := task(id)
		if not Q.is_empty() and Q.k == "kill" and kill_match(Q.f, e):
			gs.c = float(gs.c) + 1.0
			if gs.c >= Q.n: task_done(id)


func on_tame(n := 1) -> void:
	var GG := G()
	for id in GG:
		var gs: Dictionary = GG[id]; var Q := task(id) if int(gs.pact) and not int(gs.gift) else {}
		if not Q.is_empty() and Q.k == "tame":
			gs.c = float(gs.c) + n
			if gs.c >= Q.n: task_done(id)


var _tames := -1
func _tasks_tick(dt: float, P: Vector2) -> void:
	var mv := 0.0 if last_p == Vector2.INF else minf(30.0, P.distance_to(last_p))
	last_p = P
	var t: int = int(g.life.get("tames", 0))
	if _tames >= 0 and t > _tames: on_tame(t - _tames)
	_tames = t
	ts -= dt
	var inW := Wild.land_at(P.x, P.y) == "wyrm"
	var GG := G()
	var MT = g.mounts
	for id in GG:
		var gs: Dictionary = GG[id]
		if not int(gs.pact) or int(gs.gift): continue
		var Q := task(id)
		if Q.is_empty(): continue
		match Q.k:
			"walk": if inW and not MT.riding(): gs.c = float(gs.c) + mv
			"ride": if MT.riding() and MT.flyer(): gs.c = float(gs.c) + mv
			"night": if inW and _night(): gs.c = float(gs.c) + dt
		if Q.k in ["walk", "ride", "night"] and float(gs.c) >= float(Q.n): task_done(id); continue
		if ts > 0.0: continue
		check_task(id, P)
	if ts <= 0.0: ts = 1.0


## the tasks that are checked once a second: places, Titans, floors, giants, the lamp, Anelse, the nests
func check_task(id: String, P: Vector2) -> void:
	var gs: Dictionary = G()[id]; var Q := task(id)
	if Q.is_empty(): return
	var t0: float = float(gs.get("t0", 0))
	var ok := false
	match Q.k:
		"visit": ok = g.in_wild and P.distance_to(Vector2(Q.x, Q.z)) < float(Q.r)
		"poi":
			var K := poi(Q.p)
			ok = g.in_wild and not K.is_empty() and P.distance_to(Vector2(K.x, K.z)) < float(Q.r)
		"titan": ok = Realms.titan_at(g, Q.id) > t0
		"floor": ok = int(g.best_floor) >= int(Q.n)
		"giant": ok = g.vast.found(Q.id) or g.vast.meets(Q.id) > 0
		"wish": ok = (g.prog.get("rwish", {}) as Dictionary).get("used", []).size() > 0
		"anelse": ok = int(anst().won) == 1
		"nests": ok = RGOD.keys().all(func(k): return nests().has(k))
	if ok: task_done(id)


# ---------------------------------------------------------------- Anelse and the Last Light

func anelse_near():
	if not g.in_wild or Wild.deep or int(anst().won) or not an.is_empty(): return null
	var A := poi("anelse")
	var p = g.player
	if Vector2(A.x + 0.5 - p.x, A.z + 0.5 + ANSC * 0.33 - p.z).length() < 3.0: return {"n": "pull the Last Light from Anelse's hands"}
	return null


## what she is when she wakes
static func anelse_def() -> Dictionary:
	return {"no": 7590, "name": "Anelse, Angel of the Last Light", "body": "demon", "boss": true, "s": 5.0, "hp": 8000.0, "c": "#fff4d0", "acc": "#fff4d0", "el": "holy",
		"shot": "boss", "rate": 1.15, "dmg": 30.0, "kit": ["laser", "spiral", "runes", "meteors", "homing3"], "minF": 1, "fly": false, "elder": false, "voice": "wisp"}   # (chimes, deep ones)


## you pull the Last Light: it is yours, for now
func pull() -> void:
	var A := poi("anelse")
	g.say("Anelse: You reach for the blade I was made to guard.", Color("#fff4d0"))
	var it: Dictionary = DB.make_item(7, 120, "atk")
	it.name = "The Last Light"; it.an_bound = true; it.anelse = true
	g.player.bag.append(it)
	g.shake(1.0); Sfx.play("magic")
	g.say("You pull out the Last Light! Anelse wakes. Defeat her or the blade returns to her hands.", Color("#ffcf9a"))
	var f0: int = g.floor_n; g.floor_n = maxi(110, Wild.level_at(A.x, A.z) + 8)
	var e = g.spawn(anelse_def(), A.x + 0.5, A.z + 0.5)
	g.floor_n = f0
	e.set_meta("ranel", true); e.set_meta("lv", 110); e.aggro = true
	g.strikes.ask(e); boss_floor(e, 90.0)
	g.guard = e; g.boss_fight = true
	an = {"e": e, "t": 600.0}
	g.fx_ring(Vector3(A.x + 0.5, 0.2, A.z + 0.5), 6.0, Color("#fff4d0"))
	g.say("Anelse: Then prove you can carry it. Prove it to me.", Color("#fff4d0"))
	if deco.has("anelse:"): deco["anelse:"].get_node("angel").visible = false


func _an_tick(dt: float, P: Vector2) -> void:
	var A := poi("anelse")
	if deco.has("anelse:"): deco["anelse:"].get_node("angel").visible = an.is_empty() and not int(anst().won)
	if an.is_empty(): return
	an.t -= dt
	var e = an.e
	if not is_instance_valid(e) or e.hp <= 0.0: return
	var d := P.distance_to(Vector2(A.x, A.z))
	if g.over or d > 110.0 or an.t <= 0.0: an_lose("You fell." if g.over else ("You ran from the angel." if d > 110.0 else "Time ran out."))


func an_lose(why: String) -> void:
	var e = an.get("e")
	an = {}
	if e != null and is_instance_valid(e):
		g.enemies.erase(e); e.queue_free()
		if g.guard == e: g.guard = null; g.boss_fight = false
	unbind()
	g.say("Anelse: Not yet. The blade returns to my hand.", Color("#fff4d0"))
	g.say("The Last Light returns to Anelse. " + why + " The stone closes over her hands again.", Color("#c9c4d4"))


## the blade goes back to her: it is taken from wherever you put it
func unbind() -> void:
	var p = g.player
	var bad := func(it) -> bool: return it is Dictionary and it.get("an_bound", false)
	p.bag = p.bag.filter(func(it): return not bad.call(it))
	for i in p.hot.size():
		if bad.call(p.hot[i]): p.hot[i] = null
	p.sack = p.sack.filter(func(s): return not bad.call(s.it))
	for q in g.pickups.duplicate():
		if q.kind == "item" and bad.call(q.get("it")): g.pickups.erase(q); q.node.queue_free()
	p.sync_hands()
	g.save_now()


func _an_won(e) -> void:
	an = {}
	anst().won = 1
	var free := func(it) -> void:
		if it is Dictionary and it.get("an_bound", false): it.erase("an_bound")
	for it in g.player.bag: free.call(it)
	for it in g.player.hot: free.call(it)
	for s in g.player.sack: free.call(s.it)
	_boss_loot(e)
	g.say("Anelse: ...It is yours. Carry it against the things that are too large to be killed.", Color("#fff4d0"))
	g.say("Anelse kneels. The Last Light is yours to keep.", Color("#ffcf9a"))
	g.quests.life_add("bosses")
	g.save_now()


# ---------------------------------------------------------------- the gifts

func has_star() -> bool:
	var f := func(it) -> bool: return it is Dictionary and it.get("rstar", false)
	return g.player.bag.any(f) or g.player.sack.any(func(s): return f.call(s.it))


## X: Chronavar's Patience
func slow_time() -> bool:
	if not gift("time"): return false
	if slow_cd > 0.0: g.say("Chronavar's patience returns in %d s." % ceili(slow_cd), Color("#7affe8")); return true
	slow_on = 6.0; slow_cd = 45.0
	Sfx.play("magic"); Sfx.play("drone", -6.0, 1.3)
	g.say("Time slows around you.", Color("#7affe8"))
	return true


func _slow_tick(dt: float) -> void:
	tint.color.a = move_toward(tint.color.a, 0.16 if slow_on > 0.0 else 0.0, dt)
	if slow_on <= 0.0: return
	slow_on -= dt
	var p = g.player
	for e in g.enemies:
		if e.hp > 0.0 and Vector2(e.x - p.x, e.z - p.z).length() < 60.0: e.slow = maxf(e.slow, 0.3); e.cd += dt * 0.75
	for q in g.eshots:
		if not q.has("_rts"): q._rts = true; q.vel = q.vel * 0.3


## Z: Astraveth's Folded Star
func space_step() -> bool:
	if not gift("space"): return false
	if not has_star(): g.say("You need Astraveth's Folded Star in your pack to step through space.", Color("#9ab0ff")); return true
	if zcd > 0.0: return true
	var p = g.player
	var fx := -sin(p.yaw); var fz := -cos(p.yaw)
	var bx: float = p.x; var bz: float = p.z
	for i in range(1, 51):
		var x: float = p.x + fx * i * 0.5; var z: float = p.z + fz * i * 0.5
		var wall: bool = g.wild.is_wall(x, z) if g.in_wild else g.dun.is_wall(x, z)
		if not wall: bx = x; bz = z
	if Vector2(bx - p.x, bz - p.z).length() < 1.0: return true
	g.fx_ring(Vector3(p.x, 0.2, p.z), 1.6, Color("#9ab0ff"))
	p.x = bx; p.z = bz; zcd = 1.0
	g.fx_ring(Vector3(p.x, 0.2, p.z), 1.6, Color("#9ab0ff"))
	Sfx.play("dash", -2.0, 0.7)
	return true


## Aurumvex's Favour: 15% of every coin you spend comes back
func _wealth_tick() -> void:
	var c: int = g.player.coins
	if gift("wealth") and coins_seen >= 0 and c < coins_seen and not g.over and fight.is_empty():
		var back := roundi((coins_seen - c) * 0.15)
		if back > 0: g.player.coins += back; rebate += back
	coins_seen = g.player.coins


## Regnathar's Crown-right: a weakened wild dragon can be tamed
func _tame_tick(P: Vector2) -> void:
	tame_e = null
	if not gift("ruler") or g.mounts.riding(): return
	var bd := 5.0
	for e in g.enemies:
		if not e.m.has("wyrm") or e.hp <= 0.0 or e.hp > e.max_hp * 0.33 or e.has_meta("rgod"): continue
		var d := P.distance_to(Vector2(e.x, e.z))
		if d < bd: bd = d; tame_e = e


func tame_near():
	if tame_e == null or not is_instance_valid(tame_e): return null
	return {"n": "tame the weakened " + RWY[tame_e.m.wyrm].n}


func tame() -> void:
	var e = tame_e
	if e == null or not is_instance_valid(e) or e.hp <= 0.0: return
	var T: Dictionary = RWY[e.m.wyrm]; var age: int = int(e.m.get("wage", 0))
	g.enemies.erase(e); e.queue_free(); tame_e = null
	if g.guard == e: g.guard = null; g.boss_fight = false
	var c: Dictionary = Mounts.roll("dragon", {"name": ("Elder " if age == 2 else "") + T.n, "coat": T.c, "mane": T.c2, "spd": snappedf(2.4 + age * 0.35, 0.01),
		"jmp": snappedf(1.4 + age * 0.15, 0.01), "size": snappedf(1.0 + age * 0.2, 0.01), "wy": e.m.wyrm})
	var w: Dictionary = g.mounts.add(c, e.x, e.z)
	g.mounts.mount(w, true)
	g.say("You leap onto the %s's back! Keep your balance ({key:lean})." % T.n, Color("#ffe8a0"))


# ---------------------------------------------------------------- the God Dragon's page (in the stations window)

func draw_god(s, R: Rect2, x: float, y: float) -> void:
	var id := god_page; if id == "": return
	var D: Dictionary = RGOD[id]; var gs: Dictionary = G()[id]
	var W := minf(760.0, R.size.x - 80)
	s._txt(Vector2(x, y), D.n + ", " + D.t, 28, Color(D.col)); y += 36
	if int(gs.dead): s._wrap(Vector2(x, y), D.n + " is dead. Its nest is quiet.", 16, Color("#c9c4d4"), W); return
	if int(gs.gift):
		y = s._wrap(Vector2(x, y), D.n + " has given you its gift.", 16, Color(D.col), W) + 6
		y = s._wrap(Vector2(x, y), RGGIFT[id], 16, Color("#efe6d6"), W) + 10
	elif int(gs.pact):
		var Q := task(id)
		y = s._wrap(Vector2(x, y), "Task %d of 10: %s" % [int(gs.q) + 1, Q.d], 17, Color(D.col), W) + 6
		y = s._wrap(Vector2(x, y), task_text(id), 15, Color("#bfae94"), W) + 10
		if Q.k in ["mats", "coins"]: s._btn(Rect2(x, y, 140, 28), "Give it", "wygive", id); y += 38
	else:
		y = s._wrap(Vector2(x, y), D.n + " has been here for longer than the world has had a name. It is watching you.", 16, Color("#bfae94"), W) + 6
		y = s._wrap(Vector2(x, y), "“" + RGLINE[id][0] + "”", 16, Color("#efe6d6"), W) + 12
	var bx := x
	s._btn(Rect2(bx, y, 160, 28), "Hear its story", "wystory", id); bx += 170
	if not int(gs.pact) and not int(gs.gift):
		var lab := "Offer to serve it (%d divine materials: you have %d)" % [RGOFFER, offer_count()]
		var w: float = s.font.get_string_size(lab, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x + 24
		s._btn(Rect2(bx, y, w, 28), lab, "wyally", id); bx += w + 10
	if not int(gs.gift):
		var fl := ("Really fight %s? It never rises again." % D.n) if sure else "Fight it"
		var w2: float = s.font.get_string_size(fl, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x + 24
		s._btn(Rect2(bx, y, w2, 28), fl, "wyfight", id)
	y += 50
	s._wrap(Vector2(x, y), "Divine materials: anything of rarity Legendary or better from the Celestial Heights or the Wyrmreach. A God Dragon that is killed never rises again.", 12, Color("#8a7a6a"), W)


func act(s, a: String, arg) -> void:
	var id := str(arg)
	match a:
		"wystory":
			var i := (g.vast.D.RLORE as Array).map(func(c): return c.id).find("g_" + id)
			g.vast.open_book("forge", maxi(0, i))
		"wyally": s.msg = ally(id)
		"wygive": s.msg = give(id)
		"wyfight":
			if not sure: sure = true; say(id, 2); return
			s.close(); start_fight(id)


# ---------------------------------------------------------------- the world map

func map_marks(wm) -> void:
	ensure()
	for q in pois:
		if q.k == "vking": continue
		var c := Color("#fff4d0") if q.k == "anelse" else Color(RGOD[q.god].col)
		if q.k == "gnest" and int(G()[q.god].dead): c = Color("#6a6470")
		if not wm._sym(Vector2(q.x, q.z), "lair" if q.k == "gnest" else "titan", 16, c): wm._dot(Vector2(q.x, q.z), 5.0, c)
		wm._txt(wm.to_screen(Vector2(q.x, q.z)) + Vector2(0, -9), q.name, 11, c)
