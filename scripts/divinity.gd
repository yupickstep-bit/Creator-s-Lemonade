class_name Divinity
extends Node3D
## The Eleventh Divinity (port of the JS game's v127 stage E, Part 41). Eleven marks under the chapel of Aldmoor
## lead down to the Sanctum of Eleven. From there: ten divine domains (free Lefisha, then any seven of the other
## nine; each has two ward stones and a guardian before its prison), the Last Horizon (two frozen memories and
## its Guardian), the Origin Heart (deep in the Worldroot Depths), the Divine Covenant (hold the Sanctum through
## three waves) and Harishmal's return at full power. After that: Harishmal walks with you (five modes), the
## Haven of the Forsaken (ten levels, built with coins and divine shards), mantles, the Council of the Gods,
## the story of Harishmal and Lefisha, the other divine realms and their great foes, the Null King and the Final
## Covenant. Progress lives in prog.dv. Data: data/divinity.json (DVG, DVRM, DVHAV, DVREL, DVCN... from the original).

static var D := {}
var g
var boss := {}                # {e, tag}
var rit := {}                 # the ritual: {w, t}
var comp = null               # Harishmal, when he walks with you
var ccd := {}                 # his cooldowns
var csay := 20.0
var land := ""
var dream_t := 400.0
var tab := "statues"
var msg := ""


static func setup() -> void:
	if not D.is_empty(): return
	var f := FileAccess.open("res://data/divinity.json", FileAccess.READ)
	if f: D = JSON.parse_string(f.get_as_text())


static func gods() -> Array: return D.DVG.keys()


func _ready() -> void: setup()


## the Chronicle learns the rest (three locked chapters)
func add_lore() -> void:
	var RL: Array = g.vast.D.RLORE
	for c in D.RLORE:
		if not RL.any(func(q): return q.id == c.id):
			var c2: Dictionary = c.duplicate(); c2.lock = true; RL.append(c2)
	for k in D.DVG: g.quests.JR["land_dv_" + k] = ["Lands", D.DVG[k].dom, D.DVG[k].j]
	for k in D.DVRM: g.quests.JR["land_dv_" + k] = ["Lands", D.DVRM[k].n, D.DVRM[k].j]


# ---------------------------------------------------------------- the realms (registered like the other realms)

static func is_dv(realm: String) -> bool: return realm.begins_with("dv_")


static func _def(realm: String) -> Dictionary:
	var k := realm.substr(3)
	if D.DVG.has(k): var G: Dictionary = D.DVG[k]; return {"n": G.dom, "lv": G.lv, "th": G.th, "bodies": G.bodies, "mus": G.mus, "j": G.j, "god": k}
	if D.DVRM.has(k): var R: Dictionary = D.DVRM[k]; return {"n": R.n, "lv": R.lv, "th": R.th, "bodies": R.bodies, "mus": R.mus, "j": R.j, "r": k}
	return {}


static func RL(realm: String) -> Dictionary:
	var d := _def(realm)
	return {"n": d.n, "lv": int(d.lv), "mus": d.mus, "j": d.j}


static func _hex(v) -> String: return "#%06x" % int(v)


## [wall, floor, ceiling, fog, light, rough rock, props] as the realms' RLR
static func th(realm: String) -> Array:
	var t: Dictionary = _def(realm).th
	return [_hex(t.wall), _hex(t.floor), _hex(t.ceil), _hex(t.fog), _hex(t.hemi), t.has("rock"), t.get("props", "none") if t.get("props", "none") in ["hollow", "root", "books", "dream"] else "hollow"]


static func bodies(realm: String) -> Array: return _def(realm).bodies


static func name_of(realm: String) -> String: return str(_def(realm).get("n", realm))


static func lore(realm: String) -> String:
	var d := _def(realm)
	if d.has("god"):
		var G: Dictionary = D.DVG[d.god]
		return ["The mark of %s is cut into the wall, and under it, smaller: \"%s\"." % [G.n, G.t], "Someone has scratched eleven lines here, and crossed out one.", G.j].pick_random()
	return [d.j, "Eleven marks in a ring. One of them is deeper than the rest."].pick_random()


# ---------------------------------------------------------------- saved state

func S() -> Dictionary:
	if not g.prog.has("dv") or not (g.prog.dv is Dictionary): g.prog.dv = {}
	var o: Dictionary = g.prog.dv
	for k in ["free", "ess", "ward", "sb", "cn", "mem"]:
		if not (o.get(k) is Dictionary): o[k] = {}
	for k in ["rem", "heart", "hor", "guard", "risen", "nullk", "comp", "hav", "rel", "shards"]: o[k] = int(o.get(k, 0))
	if not o.has("mode"): o.mode = "guardian"
	return o


func free_n() -> int:
	var s := S(); return gods().filter(func(k): return s.free.has(k)).size()


## what to do next (dvGoal)
func goal() -> String:
	var s := S(); var n := free_n()
	if not s.rem: return ""
	if not s.free.has("lefisha"): return "Step through Lefisha's seal in the Sanctum of Eleven"
	if n < 8: return "Free seven more Gods (%d/7), through the seals in the Sanctum" % (n - 1)
	if not s.risen:
		if not s.hor: return "Recover the last memory at the Last Horizon"
		if not s.guard: return "Defeat the Guardian of the Last Horizon"
		if not s.heart: return "Find the Origin Heart, deep in the Worldroot Depths"
		return "Begin the Divine Covenant at the altar of the Sanctum"
	if not s.nullk: return "Build the Haven of the Forsaken (altar of the Sanctum)" if s.hav < 3 else "Face the Null King in the Null Dominion"
	if not s.has("end"): return "Raise the Haven to the Throne of Eleven" if s.hav < 10 else "Make the Final Covenant"
	return ""


## the passive gifts: freed Gods' boons, relics, the mantle, the Haven (dvPasCalc)
func pas() -> Dictionary:
	var s := S(); var R := {}
	var add := func(b: String) -> void:
		for part in b.split(","):
			var kv := part.split("+")
			if kv.size() == 2: R[kv[0]] = float(R.get(kv[0], 0.0)) + float(kv[1])
	for k in gods():
		if s.free.has(k): add.call(D.DVG[k].boon)
	for k in s.sb:
		if D.DVRELIC.has(k): add.call(D.DVRELIC[k][1])
	if s.has("mantle") and D.DVMANT.has(s.mantle): add.call(D.DVMANT[s.mantle][2])
	if s.rel >= 5: add.call("regen+1")
	if s.has("end"): add.call("luck+.05")
	return R


func stats(t: Dictionary) -> void:
	if not g.prog.has("dv"): return
	var R := pas()
	for k in R:
		if k in ["hp", "dr", "dodge", "xp", "potion"]: continue
		if t.has(k): t[k] += float(R[k])
func hp_pct() -> float: return float(pas().get("hp", 0.0)) if g.prog.has("dv") else 0.0
func dr() -> float: return float(pas().get("dr", 0.0)) if g.prog.has("dv") else 0.0
func dodge() -> float: return float(pas().get("dodge", 0.0)) if g.prog.has("dv") else 0.0


# ---------------------------------------------------------------- the eleven marks under the chapel

func town_marks(t) -> void:
	var sh: Vector2 = g.people.shrine if g.people else AldmoorMap.SPOT.shrine
	var at := sh + Vector2(-2.5, 1.5)
	for r in range(1, 9):
		var found := false
		for a in 12:
			var q := sh + Vector2(cos(a / 12.0 * TAU), sin(a / 12.0 * TAU)) * (r + 1.5)
			if not g.dun.is_wall(q.x, q.y) and not g.dun.is_wall(q.x + 0.7, q.y) and not g.dun.is_wall(q.x - 0.7, q.y) and not t.stations.any(func(s): return Vector2(s.x - q.x, s.z - q.y).length() < 1.8):
				at = q; found = true; break
		if found: break
	var n := Node3D.new(); n.position = Vector3(at.x, 0, at.y); t.add_child(n)
	# a round worn stone with the eleven runes cut into it (our own textures: tools/art_kit/scripts/rune_ring.py)
	const RR := "res://assets/textures/world/rune_ring/rune_ring_"
	if ResourceLoader.exists(RR + "albedo.png"):
		var st2 := MeshInstance3D.new(); var cm2 := CylinderMesh.new(); cm2.top_radius = 1.12; cm2.bottom_radius = 1.16; cm2.height = 0.1; cm2.radial_segments = 32
		st2.mesh = cm2; st2.position.y = 0.03; n.add_child(st2)
		var em: StandardMaterial3D = Art.pack_material("lands/blank_stone", Color("#9a9894"), true, false)
		st2.material_override = em if em != null else StandardMaterial3D.new()
		var top := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(2.24, 2.24); top.mesh = pm; top.position.y = 0.092   # a clear gap over the stone (it was 3 mm)
		var tm := StandardMaterial3D.new(); tm.albedo_texture = load(RR + "albedo.png"); tm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		tm.alpha_scissor_threshold = 0.5; tm.normal_enabled = true; tm.normal_texture = load(RR + "normal.png"); tm.normal_scale = 1.6; tm.roughness = 0.92
		if S().rem:   # the eleventh mark keeps its hairline of gold once the Remnant is taken
			tm.emission_enabled = true; tm.emission_texture = load(RR + "glow.png"); tm.emission = Color("#ffd860"); tm.emission_energy_multiplier = 2.5; tm.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY   # added, the whole stone glowed gold
		top.material_override = tm; n.add_child(top)
		t.stations.append({"key": "dv:marks", "n": "the eleven marks", "x": at.x, "z": at.y, "node": n})
		return
	var st := MeshInstance3D.new(); var cm := CylinderMesh.new(); cm.top_radius = 1.1; cm.bottom_radius = 1.1; cm.height = 0.12; cm.radial_segments = 22; st.mesh = cm
	var sm := StandardMaterial3D.new(); sm.albedo_color = Color("#8a8272"); st.material_override = sm; st.position.y = 0.06; n.add_child(st)
	for i in 11:
		var a2 := i / 11.0 * TAU
		var mk := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = Vector3(0.12, 0.03, 0.24); mk.mesh = bm
		var mm := StandardMaterial3D.new(); mm.albedo_color = Color("#ffd860") if i == 0 and S().rem else Color("#3a3428")
		if i == 0 and S().rem: mm.emission_enabled = true; mm.emission = Color("#ffd860")
		mk.material_override = mm; mk.position = Vector3(cos(a2) * 0.8, 0.13, sin(a2) * 0.8); mk.rotation.y = -a2; n.add_child(mk)
	t.stations.append({"key": "dv:marks", "n": "the eleven marks", "x": at.x, "z": at.y, "node": n})


func ready_() -> bool:
	return int(Skills.sk(g).get("L", 1)) >= 20 or Structs.list.any(func(q): return q.has("leg") and g.structs.dd().get(q.id, {}).get("ex", false)) \
		or g.structs.dd().values().filter(func(e): return e.get("ex", false)).size() >= 8


func use_town(st: Dictionary) -> void:
	var s := S()
	if s.rem: enter("sanctum"); return
	if not ready_():
		g.say("Eleven marks in a ring, worn almost smooth. The priests say they are a shepherd's tally. They are cold under your hand.", Color("#e8dcc0"))
		g.say("(You feel you are not ready to understand them yet. See more of the world, and come back.)", Color("#a89a86"))
		return
	g.say("Eleven marks in a ring. Ten are cold. The eleventh is warm, and when you touch it, a hairline of gold light runs round the edge.", Color("#fff0c0"))
	g.say("Something comes away in your hand: a splinter of light, no heavier than a breath. It is the last of someone. You hold the Divine Remnant. The stone slides aside. Stairs go down.", Color("#ffd860"))
	s.rem = 1
	g.vast.lore_open("eleven_s"); g.quests.life_add("dv_rem")
	g.save_now()
	enter("sanctum")


func enter(k: String) -> void:
	g.structs.enter_realm("dv_" + k, null)
	g.cave.dv = true


func enter_root() -> void:
	g.structs.enter_realm("worldroot", null)
	g.cave.dv = true


## leaving a divine realm by its stairs: you come back up into the chapel yard
func came_back() -> void:
	for s in g.town.stations:
		if s.key == "dv:marks": g.player.x = s.x + 1.6; g.player.z = s.z
	g.say("You climb back up into the chapel yard of Aldmoor.", Color("#e8dcc0"))


# ---------------------------------------------------------------- what each divine floor holds (dvFloor)

func _cell(r: Dictionary) -> Vector2: return g.dun.random_cell(r)


func _thing(key: String, at: Vector2, col: Color, label: String, extra := {}) -> void:
	var n := Node3D.new(); n.position = Vector3(at.x, 0, at.y); g.structs.add_child(n)
	var m := MeshInstance3D.new(); var pm := PrismMesh.new(); pm.size = Vector3(0.6, 1.2, 0.6); m.mesh = pm
	var mm := StandardMaterial3D.new(); mm.albedo_color = col; mm.emission_enabled = true; mm.emission = col; mm.emission_energy_multiplier = 1.5; m.material_override = mm; m.position.y = 1.0; n.add_child(m)
	var b := MeshInstance3D.new(); var cm := CylinderMesh.new(); cm.top_radius = 0.5; cm.bottom_radius = 0.6; cm.height = 0.3; b.mesh = cm
	var bm := StandardMaterial3D.new(); bm.albedo_color = Color("#6a6258"); b.material_override = bm; b.position.y = 0.15; n.add_child(b)
	var l := OmniLight3D.new(); l.light_color = col; l.light_energy = 1.2; l.omni_range = 5.0; l.position.y = 1.4; n.add_child(l)
	var o := {"key": key, "x": at.x, "z": at.y, "n": label, "node": n}; o.merge(extra, true)
	g.structs.inside.append(o)


func _no_deeper() -> void:
	for o in g.structs.inside.duplicate():
		if o.key == "deeper": o.node.queue_free(); g.structs.inside.erase(o)


func _clear_foes() -> void:
	for e in g.enemies: e.queue_free()
	g.enemies = []


func _boss(name: String, mul: float, r: Dictionary, lv: int, tag: Dictionary) -> void:
	var base: Dictionary = DB.MONS[0]
	for b in ["dknight", "golem", "knight"]:
		var L: Array = DB.MONS.filter(func(m): return m.body == b and not m.get("boss", false))
		if not L.is_empty(): base = L[0]; break
	var m: Dictionary = base.duplicate(); m.merge({"name": name, "s": float(base.get("s", 1.0)) * 1.7, "elder": true}, true)
	var f0: int = g.floor_n; g.floor_n = lv + 5
	var e = g.spawn(m, r.cx + 0.5, r.cz + 0.5)
	g.floor_n = f0
	e.hp *= mul; e.max_hp = e.hp; e.dmg *= 1.3; e.set_meta("dvboss", true); e.set_meta("lv", lv)
	boss = {"e": e, "tag": tag, "x": e.x, "z": e.z}


func on_floor() -> void:
	var c: Dictionary = g.cave; var s := S(); var d: int = int(c.depth)
	boss = {}
	var rooms: Array = g.dun.rooms
	var r0: Dictionary = rooms[0]
	var rest: Array = rooms.slice(1).filter(func(r): return r != g.dun.stairs)
	var far: Array = rest.duplicate()
	far.sort_custom(func(a, b): return Vector2(a.cx - r0.cx, a.cz - r0.cz).length() > Vector2(b.cx - r0.cx, b.cz - r0.cz).length())
	if c.realm == "worldroot":
		if free_n() >= 8 and not s.heart and d >= 2: _thing("dvheart", _cell(rooms.back()), Color("#ffe0a0"), "take the Origin Heart"); g.say("Something is beating, slowly, inside the oldest root.", Color("#ffe0a0"))
		return
	if not is_dv(c.realm): return
	var k: String = c.realm.substr(3)
	if k == "sanctum": _clear_foes(); _no_deeper(); _sanctum(r0); return
	if k == "garden":
		_clear_foes(); _no_deeper()
		for i in 3: g.add_chest(_cell(rest[i % rest.size()]).x, _cell(rest[i % rest.size()]).y, 1)
		g.say("The Garden of Eternity. Nothing here will hurt you.", Color("#e0ffc0")); return
	# foes get names of their own, and a rank
	var names: Array = D.DVG[k].foes if D.DVG.has(k) else D.DVRM[k].foes
	var bias: float = (gods().find(k) * 0.25 if D.DVG.has(k) else 3.0) + d * 1.2
	for e in g.enemies:
		if e.has_meta("dvboss"): continue
		var ti := clampi(floori(pow(randf(), 1.6) * (2.5 + bias)), 0, 8)
		var T: Array = D.DVTIER[ti]
		e.m = e.m.duplicate(); e.m.name = ((T[0] + " ") if T[0] != "" else "") + str(names.pick_random())
		e.hp *= float(T[1]); e.max_hp = e.hp; e.dmg *= float(T[2]); e.set_meta("dvT", ti)
	if D.DVG.has(k):
		var G: Dictionary = D.DVG[k]
		if d < 2:
			if not s.ward.has(k + str(d)): _thing("dvward", _cell(far[mini(1, far.size() - 1)]), Color(G.c), "touch the ward stone", {"god": k, "d": d})
		else:
			_no_deeper()
			if not s.free.has(k):
				_boss(G.guard, 10.0 + gods().find(k), far[0], int(c.lv) + d * 5, {"god": k})
				g.say(G.guard + " stands before the prison of " + G.n + ".", Color(G.c))
			else: g.say("The prison of " + G.n + " stands open and empty.", Color(G.c))
		return
	var R: Dictionary = D.DVRM[k]
	if k == "horizon" and d < 2 and not s.mem.has("h%d" % d): _thing("dvmem", _cell(far[mini(1, far.size() - 1)]), Color("#fff0c0"), "step into the memory", {"d": d})
	var bd: int = int(R.get("bd", 99))
	if d == bd:
		var tag: String = str(R.boss[2]) if R.boss.size() > 2 else k
		if not (s.guard if k == "horizon" else s.sb.has(tag)):
			_boss(R.boss[0], float(R.boss[1]), far[0], int(c.lv) + d * 5, {"end": k, "rel": tag}); g.say(R.boss[0] + " is here.", Color("#fff0c0"))
		if not R.has("sec") or not s.risen: _no_deeper()
	elif R.has("sec") and d == bd + 2:
		_no_deeper()
		if not s.sb.has(R.sec[2]): _boss(R.sec[0], float(R.sec[1]), far[0], int(c.lv) + d * 5, {"end": k, "rel": R.sec[2], "secret": true}); g.say("Something that should not be found is here: " + R.sec[0] + ".", Color("#ff9a8a"))
	elif d > bd + 2 or (d > bd and not R.has("sec")): _no_deeper()


## wards bar the way down until their stone is touched; the Horizon's way on is frozen until its memory is found
func block_deeper() -> bool:
	var c: Dictionary = g.cave
	if not is_dv(c.get("realm", "")): return false
	var k: String = c.realm.substr(3); var d: int = int(c.depth); var s := S()
	if D.DVG.has(k) and d < 2 and not s.ward.has(k + str(d)): g.say("A ward bars the stairs. Find the ward stone on this floor and touch it.", Color("#ff9a8a")); return true
	if k == "horizon" and d < 2 and not s.mem.has("h%d" % d): g.say("The way on is frozen. Find the memory on this floor first.", Color("#ff9a8a")); return true
	return false


func _take(o: Dictionary) -> void:
	if is_instance_valid(o.node): o.node.queue_free()
	g.structs.inside.erase(o)


func use(o: Dictionary) -> void:
	var s := S()
	match o.key:
		"dvward":
			s.ward[o.god + str(o.d)] = 1; _take(o)
			g.say("The ward breaks. The stairs further in are open.", Color(D.DVG[o.god].c)); Sfx.play("magic")
		"dvmem":
			var M: Array = D.DVMEM[mini(int(o.d), D.DVMEM.size() - 1)]
			s.mem["h%d" % int(o.d)] = 1
			if int(o.d) >= 1: s.hor = 1
			g.exped.write(M[0], M[1]); _take(o)
			g.say(M[1], Color("#fff0c0"))
			g.say("You have the last memory. The way to the Guardian is open." if int(o.d) >= 1 else "There is more of this, further in.", Color("#d8c8a0"))
		"dvheart":
			s.heart = 1; _take(o)
			g.say("The Origin Heart. Lefisha and Harishmal made this together, long before the quarrel. It fits in your two hands. It is beating in time with the Divine Remnant.", Color("#ffe0a0")); Sfx.play("chest")
		"dvprison": free_god(o.god, o)
		"dvaltar": tab = "statues"; msg = ""; g.stations.open("dvaltar")
	g.save_now()


func free_god(k: String, o = null) -> String:
	var s := S(); var G: Dictionary = D.DVG[k]
	if s.free.has(k): return ""
	if k != "lefisha" and not s.free.has("lefisha"): return "Lefisha must be freed first."
	if free_n() >= 8 and s.hav < 9: g.say("Eight are free. The other seals will not open until the Haven is ready for them.", Color("#ff9a8a")); return "full"
	for l in G.free: g.say(G.n + ": " + l, Color(G.c))
	s.free[k] = 1; s.ess[k] = 1
	if o != null: _take(o)
	g.quests.life_add("dv_free")
	Skills.give_xp(g, 4000.0 * (1.0 + Skills.sk(g).get("L", 1) * 0.15))
	g.add_pickup("item", g.player.x, g.player.z + 0.6, {"it": DB.make_item(7, maxi(g.floor_n, 100))})
	g.say("%s is free. You receive the %s. In the Sanctum, %s. %d of the Gods walk again." % [G.n, G.ess, G.fx, free_n()], Color("#ffd860"))
	Sfx.play("chest"); g.player.recompute()
	return "ok"


func on_kill(e) -> void:
	if g.in_cave and is_dv(g.cave.get("realm", "")) and randf() < 0.22 + int(e.get_meta("dvT", 0)) * 0.06: S().shards = int(S().shards) + 1
	if boss.is_empty() or boss.e != e: return
	var B := boss; boss = {}
	var s := S(); var t: Dictionary = B.tag
	s.shards = int(s.shards) + 5
	if t.has("god"):
		_thing("dvprison", Vector2(e.x, e.z), Color(D.DVG[t.god].c), "open the prison of " + D.DVG[t.god].n, {"god": t.god})
		g.say("The guardian falls. The prison of %s is cracked open. Press G beside it." % D.DVG[t.god].n, Color("#ffd860"))
	else:
		if t.end == "horizon" and not t.get("secret", false): s.guard = 1
		else: s.sb[t.rel] = 1
		if t.rel == "null":
			s.nullk = 1; g.vast.lore_open("dv_null")
			g.say("The Null King: \"...Oh,\" it says. \"It is not a trade.\" And then it is not there any more, and the dark is only dark.", Color("#c8c8d8"))
		g.add_pickup("item", e.x, e.z, {"it": DB.make_item(7, maxi(g.floor_n, 100))})
		if t.get("secret", false) or t.rel == "null": g.add_pickup("item", e.x + 0.6, e.z, {"it": DB.make_item(7, maxi(g.floor_n, 100))})
		var rel = D.DVRELIC.get(t.rel)
		g.say("%s is defeated. %s" % [e.m.name, ("You gain " + rel[0] + ".") if rel != null and s.sb.has(t.rel) else goal()], Color("#ffd860"))
		g.quests.life_add("dv_boss")
		g.player.recompute()
	g.save_now()


# ---------------------------------------------------------------- the Sanctum: eleven statues and an altar

func _sanctum(r0: Dictionary) -> void:
	var s := S(); var cx: float = r0.cx + 0.5; var cz: float = r0.cz + 0.5
	var R := maxf(2.2, minf(r0.w, r0.h) / 2.0 - 1.2)
	var all: Array = ["harishmal"] + gods()
	for i in all.size():
		var k: String = all[i]
		var a := i / 11.0 * TAU; var x := cx + cos(a) * R; var z := cz + sin(a) * R
		var on: bool = s.risen if k == "harishmal" else s.free.has(k)
		var col := Color("#ffe8a0") if k == "harishmal" else Color(D.DVG[k].c)
		var n := Node3D.new(); n.position = Vector3(x, 0, z); g.dun.add_child(n)   # they go with the floor
		var ped := MeshInstance3D.new(); var pc := CylinderMesh.new(); pc.top_radius = 0.5; pc.bottom_radius = 0.6; pc.height = 0.5; ped.mesh = pc; ped.position.y = 0.25
		var pm := StandardMaterial3D.new(); pm.albedo_color = Color("#5a5248"); ped.material_override = pm; n.add_child(ped)
		n.rotation.y = atan2(cx - x, cz - z)   # they face the altar
		var who: String = "Harishmal" if k == "harishmal" else ("lefisha" if k == "lefisha" else ("f" if str(D.DVG[k].fx).contains("her statue") else "m"))
		var f := Folk.make("robe", "#f0e8d0", "#ffe8a0", 1.0, hash(k), who); f.look = false; f.still = true; f.scale = Vector3.ONE; f.position.y = 0.5
		f.to_stone(col.lerp(Color("#b4b2ae"), 0.35) if on else Color("#b4b2ae")); n.add_child(f)   # carved stone, like Lefisha's at her shrine; a god who walks again has their colour
		if on:
			var gl := OmniLight3D.new(); gl.light_color = col; gl.light_energy = 0.8; gl.omni_range = 2.6; gl.position = Vector3(0, 1.6, 0.9); n.add_child(gl)
		Signs.board(n, "Harishmal" if k == "harishmal" else D.DVG[k].n, Vector3(0, 0.27, 0.62), 0.0, col if on else Color("#a89a86"), minf(0.95, (R - 0.62) * TAU / 11.0 * 0.78), 0.24)   # gaps between them in the smallest room too
	var al := Node3D.new(); al.position = Vector3(cx + 1.6, 0, cz); g.structs.add_child(al)
	var b := MeshInstance3D.new(); var bcm := CylinderMesh.new(); bcm.top_radius = 0.8; bcm.bottom_radius = 0.95; bcm.height = 0.8; b.mesh = bcm
	var bm := StandardMaterial3D.new(); bm.albedo_color = Color("#b8a878"); b.material_override = bm; b.position.y = 0.4; al.add_child(b)
	var orb := MeshInstance3D.new(); var om := SphereMesh.new(); om.radius = 0.28; om.height = 0.56; orb.mesh = om
	var orm := StandardMaterial3D.new(); orm.albedo_color = Color("#fff4c8") if s.risen else Color("#ffd860"); orm.emission_enabled = true; orm.emission = orm.albedo_color; orm.emission_energy_multiplier = 2.0
	orb.material_override = orm; orb.position.y = 1.15; al.add_child(orb)
	var l := OmniLight3D.new(); l.light_color = Color("#fff0c0"); l.light_energy = 1.6; l.omni_range = 9.0; l.position.y = 2.0; al.add_child(l)
	g.dun.map[int(cz) * g.dun.N + int(cx + 1.6)] = 1
	g.structs.inside.append({"key": "dvaltar", "x": cx + 1.6, "z": cz + 1.2, "n": "the Haven of the Forsaken" if s.risen else "the altar of Eleven", "node": al})
	if s.hav >= 1 and s.risen: g.player.hp = g.player.max_hp
	g.say("The Haven of the Forsaken. Harishmal looks up and smiles." if s.risen else "The Sanctum of Eleven. Eleven statues; one altar.", Color("#fff0c0"))


# ---------------------------------------------------------------- the Divine Covenant: hold the chamber, then he opens his eyes

func covenant_ready() -> bool:
	var s := S()
	return s.free.has("lefisha") and free_n() >= 8 and s.ess.size() >= 8 and s.heart and s.hor and s.guard


func ritual() -> bool:
	var s := S()
	if s.risen or not rit.is_empty(): return false
	if not covenant_ready(): g.say("The Covenant is not ready.", Color("#ff9a8a")); return false
	rit = {"w": 0, "t": 2.0}
	g.say("The Divine Covenant: Lefisha begins the ritual. Hold the chamber!", Color("#fff0c0")); Sfx.play("rumble", -4.0)
	return true


func _rit_tick(dt: float) -> void:
	if rit.is_empty(): return
	if not g.in_cave or g.cave.get("realm", "") != "dv_sanctum" or g.over: rit = {}; g.say("The ritual falters. Begin it again at the altar.", Color("#ff9a8a")); return
	var alive: int = g.enemies.filter(func(e): return e.has_meta("dvRit") and e.hp > 0.0).size()
	rit.t -= dt
	if alive == 0 and rit.t <= 0.0:
		if int(rit.w) >= 3: rit = {}; rise(); return
		rit.w = int(rit.w) + 1; rit.t = 3.0
		var ML: Array = DB.MONS.filter(func(m): return not m.get("boss", false) and m.body in ["ghost", "eye", "imp", "dknight", "knight"])
		if ML.is_empty(): ML = DB.MONS.filter(func(m): return not m.get("boss", false))
		var p = g.player
		for i in 4 + int(rit.w) * 2:
			var a := randf() * TAU; var r := 4.0 + randf() * 4.0
			var x: float = p.x + cos(a) * r; var z: float = p.z + sin(a) * r
			if g.dun.is_wall(x, z): continue
			var m: Dictionary = ML.pick_random().duplicate(); m.name = "Null Stalker"
			var f0: int = g.floor_n; g.floor_n = 140 + int(rit.w) * 6
			var e = g.spawn(m, x, z); g.floor_n = f0
			e.aggro = true; e.set_meta("dvRit", true)
		g.say("The Divine Covenant: wave %d of 3. Things are coming for the light." % rit.w, Color("#fff0c0"))
		g.fx_ring(Vector3(p.x, 0.1, p.z), 8.0, Color("#fff0c0"))


func rise() -> void:
	var s := S()
	if s.risen: return
	s.risen = 1; s.comp = 1
	if s.hav < 1: s.hav = 1
	g.quests.life_add("dv_risen"); g.vast.lore_open("dv_return")
	for l in ["Everything is white. Then, a voice: \"Lefisha?\"", "Harishmal opens his eyes. He knows the chamber. He knows the statues. Then he sees her.",
			"Harishmal: \"How long...?\"  Lefisha: \"Too long.\"", "Harishmal: \"Did we save them?\"  Lefisha: \"Yes. You did.\"",
			"He looks at you. \"Then... who is this?\" And she tells him: the kingdoms that rose and fell, the ten thousand years, and the one who opened eight doors.",
			"The chamber shakes. A voice from somewhere outside the world, very quiet, very interested: \"You came back. Why did you come back?\" The Null King has noticed."]:
		g.say(l, Color("#ffe8a0"))
	g.shake(0.6); Sfx.play("chest")
	g.save_now()


func final(k: String) -> void:
	var s := S()
	if s.hav < 10 or s.has("end"): return
	var T := {"guard": "The Gods remain, as wardens and not as kings. Shrines are rebuilt. Nobody is made to pray at them.",
		"among": "The Gods come down. Gorath opens a smithy. Nymara is seen at the harbour. Vaelthor is insufferable at the tavern, and beloved.",
		"leave": "They go, gently, one by one. Lefisha is the last. She leaves the door of the Lounge open behind her.",
		"ask": "The question is carried to every town in the six kingdoms. They argue about it for a year. Then they decide, and the Gods abide by it."}
	s.end = k
	g.say(T[k], Color("#fff0c0"))
	g.say("Life has value even when it is temporary. He knew that. Now so does everything else. You are remembered as the Twelfth.", Color("#ffe8a0"))
	var Ti: Array = g.prog.get("titles", []); if not "The Twelfth" in Ti: Ti.append("The Twelfth")
	g.prog.titles = Ti
	g.quests.life_add("dv_end")
	g.save_now()


# ---------------------------------------------------------------- Harishmal walks with you

func comp_on() -> bool:
	var s: Dictionary = g.prog.get("dv", {})
	return s.get("risen", 0) and s.get("comp", 0) and not g.over and (g.in_wild or g.in_cave) and not g.in_town


func _foes(r: float) -> Array:
	var p = g.player
	return g.enemies.filter(func(e): return e.hp > 0.0 and not e.dormant and e.aggro and Vector2(e.x - p.x, e.z - p.z).length() < r)


func smite(x: float, z: float, r: float, mul: float, col := Color("#ffe8a0")) -> void:
	var base := 10.0
	for w in g.player.hot:
		if w is Dictionary: base = maxf(base, float(w.get("dmg", 0.0)))
	base *= 1.0 + float(g.player.st.get("dmg", 0.0))
	for e in g.enemies.duplicate():
		if e.hp > 0.0 and Vector2(e.x - x, e.z - z).length() <= r + e.m.s * 0.3: g.hit(e, base * mul, g.ABIT, true)
	g.fx_ring(Vector3(x, 0.1, z), r, col)


func _comp_tick(dt: float) -> void:
	if not comp_on():
		if comp != null: comp.node.queue_free(); comp = null
		return
	var p = g.player
	if comp == null:
		var f := Folk.make("noble", "#f0e8d0", "#ffe8a0", 1.05, 1111, "Harishmal"); f.player_ref = p; add_child(f)
		var halo := MeshInstance3D.new(); var tm := TorusMesh.new(); tm.inner_radius = 0.5; tm.outer_radius = 0.62; halo.mesh = tm; halo.scale = Vector3(1, 0.1, 1)
		var hm := StandardMaterial3D.new(); hm.albedo_color = Color("#ffe8a0"); hm.emission_enabled = true; hm.emission = Color("#ffe8a0"); hm.emission_energy_multiplier = 2.0; halo.material_override = hm; halo.position.y = 0.06; f.add_child(halo)
		comp = {"node": f, "x": p.x - 1.0, "z": p.z - 1.0}
		g.say("Harishmal walks with you. Change how he fights at the Haven.", Color("#ffe8a0"))
	var tx: float = p.x + sin(p.yaw) * 1.6 + cos(p.yaw) * 1.1; var tz: float = p.z + cos(p.yaw) * 1.6 - sin(p.yaw) * 1.1
	var d := Vector2(tx - comp.x, tz - comp.z).length()
	if d > 18.0: comp.x = tx; comp.z = tz
	elif d > 0.3:
		var stp := minf(d, dt * (9.0 if d > 5.0 else 4.2))
		comp.x += (tx - comp.x) / d * stp; comp.z += (tz - comp.z) / d * stp
	var y: float = Wild.gy(comp.x, comp.z) if g.in_wild else 0.0
	comp.node.position = Vector3(comp.x, y, comp.z)
	comp.node.rotation.y = atan2(p.x - comp.x, p.z - comp.z)
	var s := S(); var mode: String = s.mode
	for k in ccd.keys(): ccd[k] = float(ccd[k]) - dt
	var foes := _foes(14.0); var mh: float = p.max_hp; var hurt: bool = p.hp < mh * 0.5
	var cast := func(k: String, cd: float, f: Callable, nm: String) -> void:
		if float(ccd.get(k, 0.0)) > 0.0: return
		ccd[k] = cd; f.call()
		if nm != "" and float(ccd.get("sayT", 0.0)) <= 0.0: ccd.sayT = 6.0; g.say("Harishmal: " + nm, Color("#ffe8a0"))
	if not foes.is_empty():
		if mode in ["guardian", "divine"] and hurt: cast.call("prot", 16.0, func(): p.hp = minf(mh, p.hp + mh * 0.15); g.fx_ring(Vector3(p.x, 0.1, p.z), 2.4, Color("#ffe8a0")), "Eternal Protection")
		if mode in ["support", "divine"] and p.hp < mh * 0.7: cast.call("mercy", 12.0, func(): p.hp = minf(mh, p.hp + mh * 0.12); g.fx_ring(Vector3(p.x, 0.1, p.z), 1.8, Color("#c8ffb0")), "Creation's Mercy")
		var t = foes[0]
		for e in foes:
			if Vector2(e.x - comp.x, e.z - comp.z).length() < Vector2(t.x - comp.x, t.z - comp.z).length(): t = e
		if mode in ["aggressive", "divine"]: cast.call("judge", 5.0 if mode == "divine" else 7.0, func(): smite(t.x, t.z, 3.2, 0.9), "Divine Judgment")
		if mode == "guardian": cast.call("judge", 11.0, func(): smite(t.x, t.z, 2.6, 0.6), "")
		if mode == "divine" and g.boss_fight:
			cast.call("desc", 14.0, func():
				for e in foes.slice(0, 3): smite(e.x, e.z, 2.4, 1.2, Color("#fff4c8")), "Heaven's Descent")
			if hurt: cast.call("legacy", 120.0, func(): smite(p.x, p.z, 9.0, 3.0, Color.WHITE); p.hp = mh; g.shake(0.6), "The Forsaken Legacy")
	if mode == "exploration" and g.in_wild: cast.call("find", 75.0, func(): g.exped.reveal({"x": p.x, "z": p.z}, 260.0, ""), "\"There is something over that way.\"")
	csay -= dt
	if csay <= 0.0 and foes.is_empty():
		csay = 45.0 if mode == "exploration" else 110.0
		var L := ""
		if g.in_cave and is_dv(g.cave.get("realm", "")) and D.DVG.has(g.cave.realm.substr(3)):
			var k2: String = g.cave.realm.substr(3)
			L = ("It is strange to see %s's house with the door open." if s.free.has(k2) else "%s is in here. I can hear the seal humming.") % D.DVG[k2].n
		elif g.in_wild:
			var ld := Wild.land_at(p.x, p.z)
			if ld != land: land = ld; L = str(D.DVLINES.get(ld, ""))
		if L != "": g.say("Harishmal: \"" + L + "\"", Color("#ffe8a0"))


# ---------------------------------------------------------------- the tick

func tick(dt: float) -> void:
	if not g.prog.has("dv"): return
	if not boss.is_empty() and not is_instance_valid(boss.e): boss = {}
	_rit_tick(dt)
	_comp_tick(dt)
	var s := S()
	if s.risen:
		dream_t -= dt
		if dream_t <= 0.0:
			dream_t = 600.0
			var L: Array = gods().filter(func(k): return not s.free.has(k))
			if not L.is_empty():
				var k: String = L.pick_random()
				g.say("A voice, half-heard. %s: \"%s\"" % [D.DVG[k].n, ["Do not forget that I am here.", "I can feel the others moving about. It is very quiet where I am.", "When you are ready. Not before."].pick_random()], Color(D.DVG[k].c))


# ---------------------------------------------------------------- the altar's page (dvPanel)

func draw(s0, R: Rect2, x: float, y: float) -> void:
	var s := S(); var n := free_n()
	var W := minf(820.0, R.size.x - 80)
	s0._txt(Vector2(x, y), "The Haven of the Forsaken" if s.risen else "The Sanctum of Eleven", 26, Color("#fff0c0")); y += 22
	s0._txt(Vector2(x, y), (goal() if goal() != "" else "The story is told. The Haven is yours.") + "  ·  Divine shards: %d" % s.shards, 13, Color("#c8b898")); y += 12
	var tabs := [["statues", "The Eleven"], ["cov", "The Covenant"]]
	if s.risen: tabs += [["haven", "The Haven"], ["harish", "Harishmal"], ["council", "The Council"]]
	var tx := x
	for t in tabs:
		var w: float = s0.font.get_string_size(t[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x + 22
		s0._btn(Rect2(tx, y, w, 26), t[1], "dvtab", t[0], true, tab == t[0]); tx += w + 6
	y += 34
	if msg != "": y = s0._wrap(Vector2(x, y + 4), msg, 14, Color("#fff0c0"), W) + 8
	match tab:
		"statues":
			s0._txt(Vector2(x, y + 14), "Harishmal, the Forsaken Protector: " + ("returned, at his full power." if s.risen else "dead. A remnant of him is in your keeping."), 15, Color("#ffe8a0")); y += 24
			for k in gods():
				var G: Dictionary = D.DVG[k]; var fr: bool = s.free.has(k)
				var can: bool = k == "lefisha" or s.free.has("lefisha"); var full: bool = n >= 8 and s.hav < 9 and not fr
				s0._txt(Vector2(x, y + 16), "%s, %s" % [G.n, G.t], 15, Color(G.c) if fr else Color("#cbb898"))
				s0._txt(Vector2(x + 300, y + 16), ("Free. " + G.ess + " held.") if fr else "Sealed in %s (about level %d)." % [G.dom, int(G.lv)], 12, Color("#a89a86"))
				var lab = ("Visit " + G.dom) if fr else ("Lefisha must be freed first" if not can else ("Eight are free" if full else "Step through the seal"))
				s0._btn(Rect2(R.end.x - 260, y, 220, 24), lab, "dvgo", k, fr or (can and not full))
				y += 28
		"cov":
			var ck := [[s.free.has("lefisha"), "Lefisha is free"], [n >= 8, "Eight Gods are free (%d/8)" % mini(8, n)], [s.ess.size() >= 8, "Eight Divine Essences are held"],
				[s.hor, "The last memory is recovered (the Last Horizon)"], [s.guard, "The Guardian of the Last Horizon is defeated"], [s.heart, "The Origin Heart is found (the Worldroot Depths, third depth or lower)"]]
			for c in ck:
				s0._txt(Vector2(x, y + 16), ("✔ " if c[0] else "○ ") + c[1], 15, Color("#7de07d") if c[0] else Color("#cbb898")); y += 24
			y += 8
			if s.risen: s0._txt(Vector2(x, y + 16), "Harishmal has returned. It cannot be done twice.", 15, Color("#ffe8a0"))
			else:
				s0._btn(Rect2(x, y, 220, 28), "Go to the Last Horizon", "dvhor", null, n >= 8)
				s0._btn(Rect2(x + 230, y, 240, 28), "Go to the Worldroot Depths", "dvroot", null, n >= 8)
				s0._btn(Rect2(x + 480, y, 240, 28), "Begin the Divine Covenant", "dvrit", null, covenant_ready())
				y += 40
				s0._wrap(Vector2(x, y), "When the ritual begins, things will come for the light. Hold the chamber until it is done.", 13, Color("#a89a86"), W)
		"haven":
			for i in D.DVHAV.size():
				var H: Array = D.DVHAV[i]; var have: bool = s.hav > i; var nxt: bool = s.hav == i
				s0._txt(Vector2(x, y + 15), "%d. %s" % [i + 1, H[0]], 14, Color("#fff0c0") if have else (Color("#cbb898") if nxt else Color("#6a6458")))
				s0._txt(Vector2(x + 260, y + 15), H[1], 12, Color("#a89a86"))
				if nxt:
					var lock: bool = i == 9 and not s.nullk
					s0._btn(Rect2(R.end.x - 260, y, 220, 22), "After the Null King" if lock else "Build (%d coins, %d shards)" % [2000 * (i + 1), 3 * (i + 1)], "dvup", null, not lock and g.player.coins >= 2000 * (i + 1) and s.shards >= 3 * (i + 1))
				y += 24
			y += 6; var bx := x
			if s.hav >= 2: s0._btn(Rect2(bx, y, 200, 26), "The Divine Crafting Chamber", "dvforge", null); bx += 210
			if s.hav >= 5: s0._btn(Rect2(bx, y, 220, 26), "Gather three potions", "dvpots", null, int(s.get("potDay", -1)) != g.people.day()); bx += 230
			if s.hav >= 10 and not s.has("end"):
				for k in ["guard", "among", "leave", "ask"]:
					s0._btn(Rect2(bx, y, 120, 26), {"guard": "Stay, and guard", "among": "Walk among us", "leave": "Go", "ask": "Ask everyone"}[k], "dvfinal", k); bx += 126
			y += 34
			if s.hav >= 7:
				var px := x
				for k in D.DVRM:
					if k in ["sanctum"] or (k == "garden" and s.rel < 5): continue
					s0._btn(Rect2(px, y, 150, 22), D.DVRM[k].n.left(20), "dvport", k); px += 156
					if px > x + W - 150: px = x; y += 26
				y += 30
			s0._txt(Vector2(x, y + 14), "Mantles: wear one; each has its own aura", 14, Color("#e8d8b0")); y += 20
			var mx := x
			for k in D.DVMANT:
				var M: Array = D.DVMANT[k]
				var ok: bool = {"harish": s.risen, "bloom": s.rel >= 5, "void": s.sb.has("watcher"), "eleven": gods().all(func(q): return s.free.has(q))}[k]
				s0._btn(Rect2(mx, y, 200, 24), M[0] if ok else "(locked) " + M[0], "dvmant", k, ok, s.get("mantle", "") == k); mx += 206
		"harish":
			y = s0._wrap(Vector2(x, y), "\"" + ["I keep expecting it all to be gone. And then someone sells me a pie.", "Tell me about your kings. No: tell me about your bakers. I want to know what you did with the time.", "I am exactly as strong as I was. That was never the difficult part."][int(g.time / 20.0) % 3] + "\"", 15, Color("#ffe8a0"), W) + 8
			s0._btn(Rect2(x, y, 260, 26), "Ask him to stay at the Haven" if s.comp else "Ask him to walk with you", "dvcomp", null); y += 34
			var bx2 := x
			for k in D.DVMODE:
				var ok2: bool = k == "guardian" or s.hav >= 6
				s0._btn(Rect2(bx2, y, 120, 24), D.DVMODE[k][0], "dvmode", k, ok2, s.mode == k); bx2 += 126
			y += 32
			y = s0._wrap(Vector2(x, y), D.DVMODE[s.mode][1] + ("" if s.hav >= 6 else " Build the Companion Quarters to unlock the other modes."), 13, Color("#a89a86"), W) + 12
			s0._txt(Vector2(x, y + 14), "Harishmal and Lefisha  %d/5" % mini(5, s.rel), 16, Color("#ffc8e8")); y += 24
			if s.rel < 5:
				var Q: Array = D.DVREL[s.rel]
				if s.hav < 8 and s.rel >= 2: s0._txt(Vector2(x, y + 14), "Build the Hall of Memories to go on.", 13, Color("#a89a86"))
				else:
					s0._txt(Vector2(x, y + 14), Q[0], 15, Color("#efe6d6")); y += 20
					for l in Q[1]: y = s0._wrap(Vector2(x, y + 2), l, 13, Color("#c9c4d4"), W)
					var obj: Dictionary = Q[2]
					if obj.has("pay"): s0._btn(Rect2(x, y + 6, 220, 26), "Give %d coins" % int(obj.pay), "dvrel", null, g.player.coins >= int(obj.pay))
					else:
						var have := rel_val(obj.c) - int(s.get("relb", 0))
						if not s.has("relb"): s0._btn(Rect2(x, y + 6, 120, 26), "I will", "dvrelgo", null)
						else: s0._btn(Rect2(x, y + 6, 260, 26), "Tell them (%d/%d)" % [mini(have, int(obj.n)), int(obj.n)], "dvrel", null, have >= int(obj.n))
			else: s0._txt(Vector2(x, y + 14), "They are home. The Garden of Eternity is open (Portal Network).", 13, Color("#a89a86"))
		"council":
			y = s0._wrap(Vector2(x, y), "The freed Gods gather in the Hall of Eleven. They will abide by what you decide; that was Harishmal's condition.", 13, Color("#a89a86"), W) + 6
			var fr: Array = gods().filter(func(k): return s.free.has(k)).slice(0, 3)
			for q in D.DVCN:
				s0._txt(Vector2(x, y + 15), q[1], 15, Color("#fff0c0")); y += 20
				for k in fr: y = s0._wrap(Vector2(x + 10, y + 2), D.DVG[k].n + ": \"" + D.DVG[k].cn[q[0]] + "\"", 12, Color(D.DVG[k].c), W - 10)
				var ox := x
				for o in q[2]:
					s0._btn(Rect2(ox, y + 4, 230, 24), o[1], "dvcn", q[0] + ":" + o[0], true, s.cn.get(q[0], "") == o[0]); ox += 236
				y += 36


func rel_val(c: String) -> int:
	match c:
		"writ": return (g.prog.get("rxWrit", {}) as Dictionary).size()
		"leg": return Structs.list.filter(func(q): return q.has("leg") and g.structs.dd().get(q.id, {}).get("ex", false)).size()
		"big": return int(g.life.get("bosses", 0))
	return 0


func act(s0, a: String, arg) -> void:
	var s := S(); msg = ""
	match a:
		"dvtab": tab = str(arg)
		"dvgo": s0.close(); enter(str(arg))
		"dvhor": s0.close(); enter("horizon")
		"dvroot": s0.close(); enter_root()
		"dvport": s0.close(); enter(str(arg))
		"dvrit": s0.close(); ritual()
		"dvup":
			var cc: int = 2000 * (s.hav + 1); var cs: int = 3 * (s.hav + 1)
			if s.hav < 10 and not (s.hav == 9 and not s.nullk) and g.player.coins >= cc and s.shards >= cs:
				g.player.coins -= cc; s.shards -= cs; s.hav += 1
				msg = "Built: %s. %s" % [D.DVHAV[s.hav - 1][0], D.DVHAV[s.hav - 1][1]]; g.quests.life_add("dv_hav")
		"dvforge": s0.close(); g.forge_ui.open()
		"dvpots": s.potDay = g.people.day(); g.player.potions += 3; msg = "Three potions, still warm from the sun."
		"dvmant":
			s.mantle = "" if s.get("mantle", "") == arg else str(arg)
			msg = ("You wear %s. %s" % [D.DVMANT[arg][0], D.DVMANT[arg][1]]) if s.mantle != "" else "You set the mantle aside."
			g.player.recompute()
		"dvcomp": s.comp = 0 if s.comp else 1; msg = "Harishmal: \"Lead on. I will try not to get in the way.\"" if s.comp else "Harishmal: \"Then I will mind the garden.\""
		"dvmode": s.mode = str(arg)
		"dvrelgo": s.relb = rel_val(D.DVREL[s.rel][2].c)
		"dvrel":
			var Q: Array = D.DVREL[s.rel]; var o: Dictionary = Q[2]
			if o.has("pay"):
				if g.player.coins < int(o.pay): return
				g.player.coins -= int(o.pay)
			elif rel_val(o.c) - int(s.get("relb", 0)) < int(o.n): return
			msg = Q[3][0]; s.rel += 1; s.erase("relb"); g.quests.life_add("dv_rel")
		"dvcn": var kv := str(arg).split(":"); s.cn[kv[0]] = kv[1]
		"dvfinal": s0.close(); final(str(arg))
	g.save_now()
