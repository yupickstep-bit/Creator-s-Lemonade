class_name Shattered
extends Node3D
## The Shattered Plains (port of the JS warcamps, campTick, allies, vbSpawn/vbRaid/raidTick, cocoonSpawn/cocoonTick,
## the Chasm Leviathan, spDeath, ladders and the chasm floor's monsters).
## Ten highprinces hold warcamps on the plateaus; the Voidbringers climb out of the chasms to raid them and to take
## the heartgem cocoons that rise on the plateaus; Chasm Leviathans hunt down in the chasms. You can climb down
## into the chasms on ladders.

var g
var built := {}          # camp id -> Node3D
var allies: Array = []   # {node, x, z, hp, camp, bow, cd, home}
var stations: Array = [] # princes to speak with
var cocoons: Array = []
var T := {"raid": 35.0, "coc": 60.0, "lev": 30.0, "deep": 2.0, "regen": 4.0}
var VOID := {}
var LEVI := {}
var in_sp := false


func _ready() -> void:
	var base := func(b: String) -> Dictionary:
		for m in DB.MONS:
			if m.body == b and m.get("el", "") == "" and not m.get("elder", false) and not m.get("boss", false): return m
		for m in DB.MONS:
			if m.body == b: return m
		return DB.MONS[0]
	var n := 6001
	for k in [["soldier", "knight", "Voidbringer Soldier", 1.3], ["caller", "cultist", "Voidbringer Caller", 1.2], ["wraith", "ghost", "Voidbringer Wraith", 1.2],
			["brute", "golem", "Voidbringer Brute", 1.6], ["crawler", "spider", "Voidbringer Crawler", 1.0], ["skull", "skull", "Voidbringer Skull", 0.9]]:
		var B: Dictionary = base.call(k[1]).duplicate()
		B.merge({"no": n, "name": k[2], "el": "void", "hp": float(B.hp) * k[3] * 1.25, "dmg": float(B.dmg) * 1.2, "minF": 1, "elder": false, "c": "#2a1a3a", "acc": "#ff3c6e"}, true)
		VOID[k[0]] = B; n += 1
	var L: Dictionary = DB.BOSSES[3].duplicate()
	L.merge({"no": 6020, "name": "Voidbringer Lord", "el": "void", "boss": true, "hp": 2600.0, "dmg": 22.0, "s": 3.0, "minF": 1, "c": "#2a1a3a"}, true)
	VOID["lord"] = L
	LEVI = {"no": 6100, "name": "Chasm Leviathan", "body": "troll", "boss": true, "s": 7.2, "hp": 8000.0, "c": "#2a3646", "el": "", "shot": "boss", "rate": 1.15, "dmg": 30.0,
		"kit": ["boulder", "quake", "charge", "slam", "fissure"], "acc": "#ffb030", "minF": 1, "fly": false, "elder": false}


func camp_state(id: String) -> Dictionary:
	if not g.prog.has("camps"): g.prog.camps = {}
	if not g.prog.camps.has(id): g.prog.camps[id] = {"g": 240, "pd": 0.0}
	return g.prog.camps[id]


# ---------------------------------------------------------------- prince reputation (PRT, prep, prTier, prAdd)

const PRT := [[0, "Stranger"], [25, "Known"], [75, "Friend"], [150, "Ally"], [300, "Sworn Shield"]]
var sq_t := 0.0

func prep(id: String) -> int: return int(g.prog.get("prep", {}).get(id, 0))
func pr_tier(id: String) -> int:
	var v := prep(id); var t := 0
	for i in PRT.size():
		if v >= PRT[i][0]: t = i
	return t


func camp_of(id: String) -> Dictionary:
	for C in Realms.camps:
		if C.id == id: return C
	return {}


## the prince remembers what you did for his camp; a new tier brings its gift
func pr_add(id: String, v: int) -> void:
	if not g.prog.has("prep") or not (g.prog.prep is Dictionary): g.prog.prep = {}
	var t0 := pr_tier(id)
	g.prog.prep[id] = maxi(0, prep(id) + v)
	var t1 := pr_tier(id)
	if t1 <= t0: return
	var C := camp_of(id); var nm: String = C.get("name", "The prince")
	g.say("%s: you are now %s of his camp." % [nm, PRT[t1][1]], Color("#f6cf4e"))
	Sfx.play("stairs")
	g.life.prtier = maxi(int(g.life.get("prtier", 0)), t1)
	match t1:
		2: g.player.coins += 500; g.say(nm + ": \"A friend of my camp is a friend of mine. Take this, for the road.\" (+500 coins)", Color("#f6cf4e"))
		3: g.say(nm + ": \"My soldiers will ride with you whenever you walk the Plains.\"", Color("#f6cf4e"))
		4:
			var it: Dictionary = DB.make_gear("arm", 6, maxi(g.floor_n, 60))
			for k in it.s: it.s[k] = float(it.s[k]) * 2.4
			it.s.def = float(it.s.get("def", 0.0)) + 40.0; it.s.hp = float(it.s.get("hp", 0.0)) + 80.0
			it.name = nm.split(" ")[-1] + "'s Shardplate"; it.lock = true; it.custom = "prince"
			g.add_pickup("item", g.player.x, g.player.z + 0.6, {"it": it})
			g.say(nm + " kneels and gives you a suit of Shardplate. You are his Sworn Shield.", Color("#f6cf4e"))


## the prince's errand: bring down Voidbringers near his camp (repeatable)
func pr_task(id: String) -> Dictionary:
	if not g.prog.has("prtask") or not (g.prog.prtask is Dictionary): g.prog.prtask = {}
	return g.prog.prtask.get(id, {})


## a squad of the friendliest prince's soldiers rides with you on the Plains (squadTick)
func _squad(dt: float) -> void:
	var p = g.player
	var best := ""; var bv := 0
	for C in Realms.camps:
		if pr_tier(C.id) >= 3 and prep(C.id) > bv: bv = prep(C.id); best = C.id
	var have: Array = allies.filter(func(a): return a.get("squad", false))
	if not in_sp or best == "" or Wild.deep:
		for a in have: a.node.queue_free(); allies.erase(a)
		return
	for a in have:
		if Vector2(a.x - p.x, a.z - p.z).length() > 35.0: a.x = p.x + 1.0; a.z = p.z - 1.0
		a.home = Vector2(p.x + (1.4 if a.bow else -1.4), p.z + 1.5)
	sq_t -= dt
	if have.size() < 2 and sq_t <= 0.0:
		sq_t = 20.0
		var C := camp_of(best)
		_ally(C, not have.is_empty(), p.x + 1.2, p.z + 1.2)
		var a: Dictionary = allies[-1]; a.squad = true; a.camp = "squad"; a.hp *= 2.0


func _m(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new(); m.albedo_color = c
	return m


func _folk(par: Node3D, kind: String, c: String, acc: String, at: Vector3, s := 1.0, who := "") -> Node3D:
	var f := Folk.make(kind, c, acc, s, 0, who)
	f.position = at; f.player_ref = g.player
	par.add_child(f)
	return f


# ---------------------------------------------------------------- camps you walk into (task 59, package D)

## The prince's great tent is an open-fronted pavilion you walk into (map table, cot, chest), and the twelve small tents
## (but the two the pavilion stands on) are solid, with a flap open on a bedroll. Laid out once in Realms._camps (lay_camp: the pavilion's cloth walls and
## every tent stamped into the wild's collision); numbers in data/homes_kingdoms.json "camps".
static var plans := {}   # "c:<camp id>" -> the pavilion's plan


static func camp_d() -> Dictionary:
	return Interiors.data().get("camps", {})


## a small tent's place in its camp (local to the camp's middle) and its turn
static func tent_at(k: int) -> Vector3:
	var a := k / 12.0 * TAU + 0.26; var r := 14.0 if k % 2 else 10.0
	return Vector3(cos(a) * r, a, sin(a) * r)


## the small tents still standing round the great tent: of the twelve places, those the pavilion doesn't cover
## (its footprint, from data, plus the cone's reach and a step to pass by)
static func tents() -> Array[int]:
	var S: Dictionary = camp_d().get("shattered", {})
	var pv: Array = S.get("pavilion", [-3.5, -13.0, 7.0, 6.0, "s"])
	var reach: float = float(S.get("tent_half", 0.95)) * 1.42 + 0.5
	var r := Rect2(float(pv[0]), float(pv[1]), float(pv[2]), float(pv[3])).grow(reach)
	var out: Array[int] = []
	for k in 12:
		var q := tent_at(k)
		if not r.has_point(Vector2(q.x, q.z)): out.append(k)
	return out


## where the k-th soldier guarding a camp stands (local to its middle): on the ring 8 m out, turned on past the pavilion
## (and a step round it) and the small tents (P2#16: two of them stood half inside the pavilion's cloth)
static func guard_at(k: int) -> Vector2:
	var S: Dictionary = camp_d().get("shattered", {})
	var pv: Array = S.get("pavilion", [-3.5, -13.0, 7.0, 6.0, "s"])
	var r := Rect2(float(pv[0]), float(pv[1]), float(pv[2]), float(pv[3])).grow(1.2)
	var a := k * 0.63
	for j in 32:
		var q := Vector2(cos(a), sin(a)) * 8.0
		var ok := not r.has_point(q) and q.distance_to(Vector2(0, -6)) > 1.5   # nor on the prince
		for t in tents():
			var tq := tent_at(t)
			if q.distance_to(Vector2(tq.x, tq.z)) < 2.4: ok = false
		if ok: return q
		a += 0.2
	return Vector2(cos(k * 0.63), sin(k * 0.63)) * 8.0


static func lay_camp(C: Dictionary) -> void:
	var D := camp_d()
	var S: Dictionary = D.get("shattered", {})
	var t: float = float(D.get("tent_t", 0.2))
	var cx := float(C.x) + 0.5; var cz := float(C.z) + 0.5
	var pv: Array = S.get("pavilion", [-3.5, -13.0, 7.0, 6.0, "s"])
	plans["c:" + str(C.id)] = lay_pavilion("c:" + str(C.id), cx + float(pv[0]), cz + float(pv[1]), float(pv[2]), float(pv[3]), str(pv[4]), t)
	var h: float = float(S.get("tent_half", 0.95))
	for k in tents():
		var q := tent_at(k)
		Interiors.add_box(Interiors.wild, Wild.WSIZE, Interiors.box_of(Vector2(cx + q.x, cz + q.z), h, h, q.y + PI / 4.0))   # the cone's square foot


## an open-fronted pavilion: cloth on three sides, two poles at the open front, laid out as an Interiors house
static func lay_pavilion(id: String, x: float, z: float, w: float, d: float, side: String, t: float) -> Dictionary:
	var span := w if side in ["n", "s"] else d
	var P := Interiors.plan(id, x, z, w, d, side, {"t": t, "set": "pavilion", "gap": span - 2.0 * t, "seed": hash(id), "ceil": 2.4})
	Interiors.stamp_wild(P)
	return P


## draw a pavilion (or what's left of one after a fire): cloth walls from its plan, a ridge roof, the front poles.
## Returns its house record (Interiors dresses the furniture inside while you're near).
static func draw_pavilion(par: Node3D, P: Dictionary, y0: float, cloth: Material, wood: Material, burnt := false) -> Dictionary:
	var pv: Vector2 = P.pivot
	var root := Node3D.new(); root.name = "pavilion"; par.add_child(root)
	root.position = Vector3(pv.x, y0, pv.y) - par.position   # par stands in its parent's frame, which is the world's
	var wh := 0.9 if burnt else 2.2
	var bm := BoxMesh.new()
	for b: PackedFloat32Array in P.walls:
		var mi := MeshInstance3D.new(); var m := BoxMesh.new(); m.size = Vector3(b[2] * 2.0, wh, b[3] * 2.0)
		mi.mesh = m; mi.material_override = cloth
		mi.position = Vector3(b[0] - pv.x, wh / 2.0, b[1] - pv.y); mi.rotation.y = atan2(-b[5], b[4]); root.add_child(mi)
	if burnt: return Interiors.record(P, root, y0)
	var r: Rect2 = P.rect
	var along_x: bool = str(P.side) in ["n", "s"]   # the ridge runs from the open front to the back
	var half := (r.size.x if along_x else r.size.y) / 2.0 + 0.25
	var run := (r.size.y if along_x else r.size.x) + 0.3
	var rise := 1.2
	var sl := sqrt(half * half + rise * rise)
	var tilt := atan2(rise, half)
	for sd: float in [-1.0, 1.0]:
		var mi := MeshInstance3D.new(); var m := BoxMesh.new(); m.size = Vector3(sl, 0.05, run) if along_x else Vector3(run, 0.05, sl)
		mi.mesh = m; mi.material_override = cloth
		if along_x:
			mi.position = Vector3(sd * half / 2.0, wh + rise / 2.0, 0.0); mi.rotation.z = -sd * tilt
		else:
			mi.position = Vector3(0.0, wh + rise / 2.0, sd * half / 2.0); mi.rotation.x = sd * tilt
		root.add_child(mi)
	# the ridge pole and the two poles holding up the open front
	var rp := MeshInstance3D.new(); bm.size = Vector3(0.12, 0.12, run) if along_x else Vector3(run, 0.12, 0.12); rp.mesh = bm.duplicate(); rp.material_override = wood
	rp.position = Vector3(0, wh + rise, 0); root.add_child(rp)
	var u: Vector2 = P.u; var dr: Vector2 = (P.door as Vector2) - pv
	for sd2: float in [-1.0, 1.0]:
		var q: Vector2 = dr + u * sd2 * (float(P.span) / 2.0 - 0.1)
		var pl := MeshInstance3D.new(); var pm := BoxMesh.new(); pm.size = Vector3(0.12, wh + rise * 0.15, 0.12); pl.mesh = pm; pl.material_override = wood
		pl.position = Vector3(q.x, (wh + rise * 0.15) / 2.0, q.y); root.add_child(pl)
	return Interiors.record(P, root, y0)


## a tent's flap pinned open on the side toward `inward`, with a bedroll lying in its mouth. at: the tent's foot (world);
## r, h, segs, rot: its cone (CylinderMesh bottom radius, height, sides, turn)
static func tent_flap(par: Node3D, at: Vector3, r: float, h: float, segs: int, rot: float, inward: Vector2, dark: Material, roll: Material) -> void:
	var best := -INF; var wd := Vector3.ZERO
	for q in segs:
		var la := (q + 0.5) * TAU / segs
		var dv := Vector3(sin(la), 0, cos(la)).rotated(Vector3.UP, rot)
		var dd := dv.x * inward.x + dv.z * inward.y
		if dd > best: best = dd; wd = dv
	var ap := r * cos(PI / segs)
	var tilt := atan2(ap, h)
	var fh := minf(1.3, h * 0.5)
	var f := MeshInstance3D.new(); var fm := BoxMesh.new(); fm.size = Vector3(minf(0.9, ap * 0.9), fh, 0.03); f.mesh = fm; f.material_override = dark
	f.position = at + wd * (ap * (1.0 - fh / 2.0 / h) + 0.04) + Vector3(0, fh / 2.0, 0)
	f.rotation = Vector3(-tilt, atan2(wd.x, wd.z), 0.0); par.add_child(f)
	var b := MeshInstance3D.new(); var bb := BoxMesh.new(); bb.size = Vector3(0.7, 0.1, 1.2); b.mesh = bb; b.material_override = roll
	b.position = at + wd * (ap * 0.75) + Vector3(0, 0.05, 0); b.rotation.y = atan2(wd.x, wd.z); par.add_child(b)


## tents, banners and a fire in the prince's colours (campDecor)
func build(C: Dictionary) -> void:
	var n := Node3D.new(); n.position = Vector3(C.x + 0.5, 0, C.z + 0.5); add_child(n); built[C.id] = n
	if float(camp_state(C.id).get("fall", 0.0)) > 0.0 and g.world2: g.world2.camp_fallen_build(C, n); return   # fallen to the Voidbringers (Part 49)
	var col := Color(C.c)
	var tent: Material = Art.cloth("burlap", col.darkened(0.3)); var pale: Material = Art.cloth("linen", col.lerp(Color("#8a8070"), 0.5)); var wood: Material = HouseKit.mat("ladder", Color("#8a7a68"))
	var dark := _m(Color("#1a1410")); var roll: Material = Art.cloth("burlap", Color("#6a4a3a"))
	for k in tents():
		var q := tent_at(k); var a := q.y
		var cn := MeshInstance3D.new(); var cm := CylinderMesh.new(); cm.top_radius = 0.0; cm.bottom_radius = 1.5; cm.height = 2.4; cm.radial_segments = 4
		cn.mesh = cm; cn.material_override = tent if k % 3 else pale; cn.position = Vector3(q.x, 1.2, q.z); cn.rotation.y = a; n.add_child(cn)
		tent_flap(n, Vector3(q.x, 0.0, q.z), 1.5, 2.4, 4, a, -Vector2(q.x, q.z).normalized(), dark, roll)   # solid: its flap open on a bedroll
	# the prince's great tent: an open-fronted pavilion you walk into (package D)
	var P: Dictionary = plans.get("c:" + str(C.id), {})
	if not P.is_empty():
		var H := draw_pavilion(n, P, 0.0, tent, wood)
		Interiors.add("c:" + str(C.id), H)
	for pp in [Vector2(-4, -4), Vector2(4, -4), Vector2(-4, 4), Vector2(4, 4), Vector2(0, 18), Vector2(0, -18), Vector2(18, 0), Vector2(-18, 0)]:
		var pole := MeshInstance3D.new(); var pb := BoxMesh.new(); pb.size = Vector3(0.18, 4.2, 0.18); pole.mesh = pb; pole.material_override = wood; pole.position = Vector3(pp.x, 2.1, pp.y); n.add_child(pole)
		var fl := MeshInstance3D.new(); var fb := BoxMesh.new(); fb.size = Vector3(1.4, 0.9, 0.04); fl.mesh = fb; fl.material_override = tent; fl.position = Vector3(pp.x + 0.72, 3.6, pp.y); n.add_child(fl)
	var fire := OmniLight3D.new(); fire.light_color = Color("#ff9a30"); fire.light_energy = 1.6; fire.omni_range = 9.0; fire.position = Vector3(0, 1.0, 2); n.add_child(fire)
	var fm := MeshInstance3D.new(); var fcm := CylinderMesh.new(); fcm.top_radius = 0.0; fcm.bottom_radius = 0.6; fcm.height = 1.1; fm.mesh = fcm
	var fmat := StandardMaterial3D.new(); fmat.albedo_color = Color("#ff9a30"); fmat.emission_enabled = true; fmat.emission = Color("#ff7a20"); fm.material_override = fmat; fm.position = Vector3(0, 0.55, 2); n.add_child(fm)
	var lab := Label3D.new(); lab.text = ("Warcamp of " + C.name).to_upper(); lab.modulate = col.lightened(0.3); lab.outline_size = 12; lab.font_size = 56; lab.pixel_size = 0.008
	lab.billboard = BaseMaterial3D.BILLBOARD_ENABLED; lab.position = Vector3(0, 5.0, 23.0); n.add_child(lab)
	# the prince before the great tent
	var pr := _folk(n, "noble", C.c, "#f6cf4e", Vector3(0, 0.0, -6), 1.1, C.name)
	var pl := Label3D.new(); pl.text = C.name; pl.modulate = Color("#f6cf4e"); pl.outline_size = 10; pl.font_size = 48; pl.pixel_size = 0.004
	pl.billboard = BaseMaterial3D.BILLBOARD_ENABLED; pl.position = Vector3(0, 2.5, -6); n.add_child(pl)
	stations.append({"key": "prince", "n": C.name, "x": C.x + 0.5, "z": C.z - 5.0, "camp": C.id, "node": pr})
	# soldiers come out to guard it
	var st := camp_state(C.id)
	var ns := mini(int(st.g), 10)
	st.g = int(st.g) - ns
	for k in ns:
		var gq := guard_at(k)
		_ally(C, k % 3 == 0, C.x + 0.5 + gq.x, C.z + 0.5 + gq.y)


func unbuild(id: String) -> void:
	if built.has(id): built[id].queue_free(); built.erase(id)
	Interiors.drop("c:" + id)
	stations = stations.filter(func(s): return s.camp != id)
	for a in allies.duplicate():
		if a.camp == id:
			if a.hp > 0.0: camp_state(id).g = int(camp_state(id).g) + 1
			a.node.queue_free(); allies.erase(a)


func _ally(C: Dictionary, bow: bool, x: float, z: float) -> void:
	var node := _folk(self, "archer" if bow else "soldier", C.c, "#d8d8e0" if bow else "#f6cf4e", Vector3(x, 0.0, z), 1.0)
	allies.append({"node": node, "x": x, "z": z, "hp": 120.0 + g.floor_n * 8.0, "camp": C.id, "bow": bow, "cd": randf(), "home": Vector2(x, z)})


func clear() -> void:
	for id in built.keys(): unbuild(id)
	for a in allies: a.node.queue_free()
	allies = []; stations = []; cocoons = []


func near_station():
	var best = null; var bd := 2.4
	for s in stations:
		var d := Vector2(s.x - g.player.x, s.z - g.player.z).length()
		if d < bd: bd = d; best = s
	return best


func talk(s: Dictionary) -> void:
	var C: Dictionary = Realms.camps.filter(func(c): return c.id == s.camp)[0]
	var st := camp_state(C.id)
	var garrison: int = int(st.g) + allies.filter(func(a): return a.camp == C.id).size()
	var tk := pr_task(C.id)
	if not tk.is_empty() and int(tk.have) >= int(tk.n):
		g.prog.prtask.erase(C.id); g.player.coins += 400 + 40 * int(tk.n); pr_add(C.id, 15)
		g.say("%s: \"%d of them, and my soldiers saw every one. You have my thanks, and this.\" (+%d coins)" % [C.name, int(tk.n), 400 + 40 * int(tk.n)], Color(C.c).lightened(0.3)); Sfx.play("chest", -6.0)
		return
	if tk.is_empty() and pr_tier(C.id) < 4:
		g.prog.prtask[C.id] = {"n": 12 + pr_tier(C.id) * 4, "have": 0}
		g.say("%s (you are %s here): \"Bring down %d Voidbringers near my camp, and I will remember it.\"" % [C.name, PRT[pr_tier(C.id)][1], 12 + pr_tier(C.id) * 4], Color(C.c).lightened(0.3))
		return
	if not tk.is_empty():
		g.say("%s (you are %s here): \"%d of %d so far. The chasms are not getting any emptier.\"" % [C.name, PRT[pr_tier(C.id)][1], int(tk.have), int(tk.n)], Color(C.c).lightened(0.3))
		return
	g.say("%s: \"The Voidbringers come out of the chasms every night. My camp holds %d soldiers. Break their cocoons before they hatch, and watch the depths for Leviathans.\"" % [C.name, garrison], Color(C.c).lightened(0.3))


# ---------------------------------------------------------------- the ladders down into the chasms

## the ladder you can use from here: {x, z, dir, down}
func near_ladder():
	var W: Wild = g.wild
	var p = g.player
	var px := floori(p.x); var pz := floori(p.z)
	for dz in range(-2, 3):
		for dx in range(-2, 3):
			var lx := px + dx; var lz := pz + dz
			var d := W.ladder_at(lx, lz)
			if d == Vector2i.ZERO: continue
			if Wild.deep:
				if Vector2(lx + 0.5 - p.x, lz + 0.5 - p.z).length() < 1.4: return {"x": lx, "z": lz, "dir": d, "down": false}
			else:
				if Vector2(lx + 0.5 + d.x - p.x, lz + 0.5 + d.y - p.z).length() < 1.4: return {"x": lx, "z": lz, "dir": d, "down": true}
	return null


func climb(L: Dictionary) -> void:
	var p = g.player
	for e in g.enemies.duplicate():
		if e.has_meta("wild") or e.has_meta("void") or e.has_meta("deep"): g.enemies.erase(e); e.queue_free()
	g.fauna.clear()
	if L.down:
		Wild.deep = true
		p.x = L.x + 0.5 - L.dir.x * 0.4; p.z = L.z + 0.5 - L.dir.y * 0.4
		g.say("You climb down into the chasm. Things live down here.", Color("#c9c4d4"))
	else:
		Wild.deep = false
		p.x = L.x + 0.5 + L.dir.x * 2.0; p.z = L.z + 0.5 + L.dir.y * 2.0
		g.say("You climb back up onto the plateau.", Color("#c9c4d4"))
	p.yaw = atan2(L.dir.x, L.dir.y) if L.down else atan2(-L.dir.x, -L.dir.y)
	Sfx.play("stairs", -8.0)


# ---------------------------------------------------------------- spawning

func vb_spawn(k: String, x: float, z: float, lv: int):
	var f0: int = g.floor_n
	g.floor_n = maxi(1, lv)
	var e = g.spawn(VOID[k], x, z)
	g.floor_n = f0
	e.set_meta("void", true); e.set_meta("lv", lv)
	if Wild.deep: e.set_meta("deep", true)
	return e


## a spot on open plateau ground r0..r1 from (cx, cz), away from the camps (plateauSpot); sweep: after the random
## tries fail, also try the ring in order (the cocoon uses it; raids and spawns just try again later)
func spot(cx: float, cz: float, r0: float, r1: float, camps_ok := false, sweep := false):
	for t in 60:
		var a := randf() * TAU; var r := r0 + randf() * (r1 - r0)
		var x := cx + cos(a) * r; var z := cz + sin(a) * r
		if _spot_ok(x, z, camps_ok): return Vector2(x, z)
	if not sweep: return null
	# sixty random tries can all land on chasm walls or near a camp: sweep the ring in order before giving up,
	# starting at a random turn so it isn't always the same side
	var a0 := randf() * TAU
	for ri in 6:
		var r := r0 + (r1 - r0) * (float(ri) + 0.5) / 6.0
		for ai in 24:
			var a := a0 + TAU * float(ai) / 24.0
			var x := cx + cos(a) * r; var z := cz + sin(a) * r
			if _spot_ok(x, z, camps_ok): return Vector2(x, z)
	return null


func _spot_ok(x: float, z: float, camps_ok: bool) -> bool:
	var W: Wild = g.wild
	if W.is_wall(x, z) or W.is_wall(x + 0.4, z) or W.is_wall(x - 0.4, z) or W.is_wall(x, z + 0.4) or W.is_wall(x, z - 0.4): return false
	if W.in_water(x, z) or Wild.land_at(x, z) != "shattered": return false
	if SafeZone.near(g, x, z): return false   # not by a village or a coach post (scripts/safe_zone.gd)
	if not Wild.deep and not camps_ok and _near_camp(x, z, 26.0) != null: return false
	return true


func _near_camp(x: float, z: float, m: float):
	for C in Realms.camps:
		if Vector2(C.x - x, C.z - z).length() < m: return C
	return null


func raid(tx: float, tz: float, n: int, lv: int) -> int:
	var k := 0
	var kinds := ["soldier", "soldier", "soldier", "caller", "wraith", "crawler", "skull", "brute"]
	for i in n:
		var q = spot(tx, tz, 16.0, 30.0)
		if q == null: continue
		var e = vb_spawn(kinds.pick_random(), q.x, q.y, lv); e.aggro = true; k += 1
		# they march on their target: through the nearest gate if it's a camp, then to its heart
		var goals: Array = [Vector2(tx, tz)]
		var C = _near_camp(tx, tz, 2.0)
		if C != null:
			var best := Vector2.ZERO; var bd := INF
			for u in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
				var gp = Vector2(tx, tz) + u * 23.0
				if gp.distance_to(q) < bd: bd = gp.distance_to(q); best = gp
			goals.push_front(best)
		e.set_meta("goals", goals)
	return k


func cocoon_spawn() -> void:
	var p = g.player
	var s = spot(p.x, p.z, 40.0, 85.0, false, true)   # a rare event: look harder than a raid does before missing it
	if s == null: return
	var lv: int = Wild.level_at(s.x, s.y)
	var m := {"no": 6110, "name": "Heartgem Cocoon", "body": "golem", "boss": false, "s": 2.6, "hp": 900.0, "c": "#8a6a4a", "acc": "#ff9ad0", "el": "", "shot": "single", "rate": 9.0, "dmg": 1.0, "minF": 1, "fly": false, "elder": false}
	var f0: int = g.floor_n
	g.floor_n = lv
	var e = g.spawn(m, s.x, s.y)
	g.floor_n = f0
	e.inert = true; e.set_meta("cocoon", true); e.set_meta("lv", lv); e.set_meta("born", g.time)
	cocoons.append(e)
	raid(s.x, s.y, 7 + randi() % 6, lv)
	var dir = ["east", "south-east", "south", "south-west", "west", "north-west", "north", "north-east"][(roundi(atan2(s.y - p.z, s.x - p.x) / (TAU / 8)) + 8) % 8]
	g.say("A great cocoon has risen on a plateau to the %s! The Voidbringers race for its heartgem." % dir, Color("#ff9ad0"))


func levi_spawn(x: float, z: float, lv: int):
	var f0: int = g.floor_n
	g.floor_n = maxi(1, lv)
	var e = g.spawn(LEVI, x, z)
	g.floor_n = f0
	e.set_meta("levi", true); e.set_meta("lv", lv); e.aggro = true
	if Wild.deep: e.set_meta("deep", true)
	g.shake(0.9)
	return e


func tick(dt: float) -> void:
	var p = g.player
	in_sp = Wild.land_at(p.x, p.z) == "shattered"
	# the camps near you
	for C in Realms.camps:
		var d := Vector2(p.x - C.x, p.z - C.z).length()
		if not built.has(C.id) and d < 160.0: build(C)
		elif built.has(C.id) and d > 220.0: unbuild(C.id)
	T.regen -= dt
	if T.regen <= 0.0:
		T.regen = 4.0
		for C in Realms.camps:
			var st := camp_state(C.id)
			if int(st.g) < 300 and float(st.get("fall", 0.0)) <= 0.0: st.g = int(st.g) + 1
	_allies(dt)
	_squad(dt)
	_cocoons()
	_march(dt)
	for s in stations:   # the princes turn to watch you (only people turn; a thing stays put)
		if is_instance_valid(s.node) and s.node is Folk: s.node.rotation.y = lerp_angle(s.node.rotation.y, atan2(p.x - s.x, p.z - s.z), min(1.0, dt * 3.0))
	if not in_sp: return
	T.raid -= dt; T.coc -= dt; T.lev -= dt; T.deep -= dt
	if Wild.deep:
		# down in the chasms: their own creatures, and sometimes a Leviathan
		if T.deep <= 0.0:
			T.deep = 1.5
			var have: int = g.enemies.filter(func(e): return e.has_meta("deep")).size()
			if have < 11:
				var q = spot(p.x, p.z, 12.0, 28.0)
				if q != null:
					var lv: int = Wild.level_at(q.x, q.y) + 6
					if randf() < 0.3: vb_spawn(["crawler", "wraith", "skull", "brute", "soldier"].pick_random(), q.x, q.y, lv)
					else:
						var B: Dictionary = Wild.WBIO.shattered
						var pool: Array = DB.MONS.filter(func(m): return not m.get("boss", false) and int(m.get("minF", 1)) <= lv and m.body in B.bodies)
						var f0: int = g.floor_n
						g.floor_n = lv
						var e = g.spawn(pool.pick_random(), q.x, q.y)
						g.floor_n = f0
						e.set_meta("deep", true); e.set_meta("lv", lv)
			if not g.enemies.any(func(e): return e.has_meta("levi")) and randf() < 0.02:
				var q2 = spot(p.x, p.z, 16.0, 30.0)
				if q2 != null:
					levi_spawn(q2.x, q2.y, Wild.level_at(q2.x, q2.y) + 8)
					g.say("Something enormous is moving down here. You can hear it.", Color("#ffb030"))
		return
	if T.raid <= 0.0:
		T.raid = 55.0 + randf() * 45.0
		var C2 = null; var bd := 150.0
		for C in Realms.camps:
			var d2 := Vector2(C.x - p.x, C.z - p.z).length()
			if built.has(C.id) and d2 < bd: bd = d2; C2 = C
		var lv2: int = Wild.level_at(p.x, p.z)
		var n := 8 + randi() % 8
		if C2 != null:
			if raid(C2.x + 0.5, C2.z + 0.5, n, lv2): g.say("Voidbringers climb out of the chasms and march on the warcamp of %s!" % C2.name, Color("#c070ff"))
		elif raid(p.x, p.z, roundi(n * 0.6), lv2): g.say("Shadows stir at the chasm edge: Voidbringers are coming for you.", Color("#c070ff"))
	if T.coc <= 0.0:
		T.coc = 120.0 + randf() * 90.0
		if cocoons.size() < 3: cocoon_spawn()
	if T.lev <= 0.0:
		T.lev = 30.0
		if not g.enemies.any(func(e): return e.has_meta("levi")) and randf() < 0.012:
			var s = spot(p.x, p.z, 30.0, 50.0)
			if s != null:
				levi_spawn(s.x, s.y, Wild.level_at(s.x, s.y) + 8)
				g.say("The plateau shudders... a CHASM LEVIATHAN hauls itself up out of the chasm!", Color("#ffb030"))


## the princes' soldiers fight the Voidbringers near their camp (a light port of allyTick)
func _allies(dt: float) -> void:
	for a in allies.duplicate():
		if a.hp <= 0.0:
			g.fx_ring(Vector3(a.x, 0.05, a.z), 0.8, Color("#8a8a8a")); a.node.queue_free(); allies.erase(a); continue
		a.cd -= dt
		var tgt = null; var bd := 30.0
		var T: Tactics = g.tactics if g.tactics and g.tactics.active() else null
		if T:   # the Voidbringer that matters most (scripts/tactics.gd)
			tgt = T.pick_target(a.x, a.z, 30.0, false, func(e): return e.has_meta("void") and e.has_meta("deep") == Wild.deep)
			if tgt != null: bd = Vector2(tgt.x - a.x, tgt.z - a.z).length()
		else:
			for e in g.enemies:
				if not e.has_meta("void") or e.dormant or e.has_meta("deep") != Wild.deep: continue
				var d := Vector2(e.x - a.x, e.z - a.z).length()
				if d < bd: bd = d; tgt = e
		var goal: Vector2 = a.home
		if tgt != null: goal = Vector2(tgt.x, tgt.z)
		var v := goal - Vector2(a.x, a.z)
		var reach := 14.0 if a.bow else 1.3
		var back := Vector2.INF
		if T:
			back = T.ally_back(a, dt, tgt)   # badly hurt: falls back behind you once (no healing)
			# a squad walks with you, so it keeps out of your swing; a camp's soldiers hold their camp
			if back != Vector2.INF: goal = back
			elif tgt == null: goal = T.ally_spot(a.home) if a.get("squad", false) else a.home
			elif not a.bow: goal = T.far_spot(tgt, a.x, a.z)
			v = goal - Vector2(a.x, a.z)
			var mv := Vector2.ZERO
			if back != Vector2.INF or not a.bow or tgt == null:
				if v.length() > (Tactics.num("allies.idle_camp", 0.5) if tgt == null else Tactics.num("allies.arrive", 0.25)): mv = v.normalized() * 2.6 * dt
			else:   # a bow keeps its range
				var br: Array = Tactics.D().get("allies", {}).get("bow_range", [6.0, 9.6])
				if bd > float(br[1]): mv = v.normalized() * 2.6 * dt
				elif bd < float(br[0]): mv = -v.normalized() * 2.6 * dt
			if mv != Vector2.ZERO and not g.dun.is_wall(a.x + mv.x, a.z + mv.y): a.x += mv.x; a.z += mv.y
			if tgt != null:
				v = Vector2(tgt.x - a.x, tgt.z - a.z)
				if back == Vector2.INF: bd = v.length()
		elif tgt == null and v.length() < 0.5: pass
		elif v.length() > reach * 0.8:
			var mv := v.normalized() * 2.6 * dt
			if not g.dun.is_wall(a.x + mv.x, a.z + mv.y): a.x += mv.x; a.z += mv.y
		if tgt != null and back == Vector2.INF and bd < reach and a.cd <= 0.0:
			a.cd = 1.1 if a.bow else 0.8
			var dmg: float = (10.0 + g.floor_n * 1.6) * (0.8 if a.bow else 1.0)
			tgt.hp -= dmg; tgt.flash = 0.1
			a.node.attack()
			if a.bow: g.fx_line(Vector3(a.x, 1.0, a.z), Vector3(tgt.x, tgt.eye_y(g.time), tgt.z), Color("#e8d8a0"))
			g.pop_num(Vector3(tgt.x, tgt.eye_y(g.time) + 0.4, tgt.z), str(roundi(dmg)), Color("#c8e0ff"))
		# the Voidbringers hit back
		for e in g.enemies:
			if e.has_meta("void") and Vector2(e.x - a.x, e.z - a.z).length() < 1.2: a.hp -= e.dmg * 0.5 * dt
		a.node.position = Vector3(a.x, Wild.gy(a.x, a.z), a.z)
		if v.length() > 0.1: a.node.rotation.y = lerp_angle(a.node.rotation.y, atan2(v.x, v.y), min(1.0, dt * 8.0))


## raiders march on their goal unless you're close enough to draw them off
func _march(dt: float) -> void:
	var p = g.player
	for e in g.enemies:
		if not e.has_meta("goals") or e.dormant: continue
		var goals: Array = e.get_meta("goals")
		if goals.is_empty(): continue
		if Vector2(e.x - p.x, e.z - p.z).length() < 10.0: continue
		var gl: Vector2 = goals[0]
		var v := gl - Vector2(e.x, e.z)
		if v.length() < 2.0:
			goals.pop_front(); continue
		var mv = v.normalized() * max(1.2, e.spd) * dt
		g.dun.move(e, mv.x, mv.y, e.wall_r())


## cocoons hatch after four minutes if no soldiers guard them (cocoonTick)
func _cocoons() -> void:
	for e in cocoons.duplicate():
		if not is_instance_valid(e) or e.hp <= 0.0: cocoons.erase(e); continue
		if g.time - float(e.get_meta("born")) > 240.0:
			if allies.any(func(a): return Vector2(a.x - e.x, a.z - e.z).length() < 14.0):
				e.set_meta("born", float(e.get_meta("born")) + 45.0); continue
			var lv: int = int(e.get_meta("lv"))
			cocoons.erase(e); e.set_meta("hatched", true); e.hp = 0.0
			if randf() < 0.15:
				levi_spawn(e.x, e.z, lv + 8); g.say("The cocoon splits open... a CHASM LEVIATHAN crawls out!", Color("#ffb030"))
			else:
				var L = vb_spawn("lord", e.x, e.z, lv + 4); L.aggro = true
				for k in 4:
					var q = spot(e.x, e.z, 2.0, 6.0)
					if q != null: vb_spawn("soldier", q.x, q.y, lv)
				g.say("The Voidbringers kept the cocoon: a Voidbringer Lord hatches from it!", Color("#c070ff"))


## what dying means out here (spDeath): called from kill
func on_death(e) -> void:
	var lv: int = int(e.get_meta("lv", 60))
	if e.has_meta("cocoon"):
		if e.has_meta("hatched"): return
		var C = (func():
			var best = null; var bd := 1e9
			for c in Realms.camps:
				var d := Vector2(c.x - e.x, c.z - e.z).length()
				if d < bd: bd = d; best = c
			return best).call()
		var t: int = mini(4, maxi(0, (lv - 55) / 18))
		var hg: Array = g.craft.MATS.filter(func(m): return m.b == "shattered" and m.line == "gemheart" and m.t <= t)
		for k in 2 + randi() % 2: g.craft.add_mat((hg.pick_random() if not hg.is_empty() else g.craft.MATI["shattered.gemheart.0"]).id)
		g.drop_coins(400.0 + lv * 20.0, e.x, e.z)
		g.add_pickup("item", e.x + 0.5, e.z, {"it": DB.make_item(5 if randf() < 0.3 else 4, lv)})
		g.say("You cracked the cocoon! Heartgems and treasure spill out.", Color("#ff9ad0"))
		if C != null: camp_state(C.id).g = int(camp_state(C.id).g) + 10; pr_add(C.id, 5)
		Sfx.play("stairs")
	elif e.has_meta("levi"):
		for id in ["shattered.gemheart.3", "shattered.carapace.%d" % (4 if randf() < 0.3 else 3), "shattered.carapace.2"]: g.craft.add_mat(id)
		g.drop_coins(3000.0, e.x, e.z)
		g.add_pickup("item", e.x + 0.8, e.z, {"it": DB.make_item(6 if randf() < 0.35 else 5, lv, "atk")})
		g.player.potions += 1
		g.say("The Chasm Leviathan is slain! Its carapace and heartgem are yours.", Color("#ffb030"))
		g.shake(0.8); Sfx.play("stairs")
	if e.has_meta("void"):
		# the nearest camp's prince hears about it (prAdd on a Voidbringer kill near a camp)
		var nc = _near_camp(e.x, e.z, 90.0)
		if nc != null:
			pr_add(nc.id, 6 if e.m.get("boss", false) else 1)
			var tk := pr_task(nc.id)
			if not tk.is_empty() and int(tk.have) < int(tk.n):
				tk.have = int(tk.have) + 1
				if int(tk.have) >= int(tk.n): g.say("Go back to %s: his errand is done." % nc.name, Color("#f6cf4e"))
	if e.has_meta("void") and randf() < 0.12:
		var va: Array = g.craft.MATS.filter(func(m): return m.b == "shattered" and m.line == "voidash" and m.t <= 2)
		if not va.is_empty(): g.craft.add_mat(va.pick_random().id)
