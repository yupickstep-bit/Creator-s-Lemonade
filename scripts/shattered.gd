class_name Shattered
extends Node3D
## The Yornlands' ground and what lives in it (port of the JS vbSpawn/vbRaid/raidTick, the Chasm Leviathan, spDeath,
## ladders and the chasm floor's monsters). You can climb down into the chasms on ladders: the Chasmborn are down there,
## and Leviathans hunt. Up on the plateaus the land's own beasts climb over the edge and march on the strongholds. Whose
## those are, and the war over them, is scripts/yorn/yornlands.gd; how a camp's tents and pavilion are laid out and drawn is
## here. (Ids and save keys keep the old names: "shattered", "prince", "void", "gemheart".)

var g
var T := {"raid": 35.0, "lev": 30.0, "deep": 2.0}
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
	for k in [["soldier", "knight", "Chasmborn Soldier", 1.3], ["caller", "cultist", "Chasmborn Caller", 1.2], ["wraith", "ghost", "Chasmborn Wraith", 1.2],
			["brute", "golem", "Chasmborn Brute", 1.6], ["crawler", "spider", "Chasmborn Crawler", 1.0], ["skull", "skull", "Chasmborn Skull", 0.9]]:
		var B: Dictionary = base.call(k[1]).duplicate()
		B.merge({"no": n, "name": k[2], "el": "void", "hp": float(B.hp) * k[3] * 1.25, "dmg": float(B.dmg) * 1.2, "minF": 1, "elder": false, "c": "#2a1a3a", "acc": "#ff3c6e"}, true)
		VOID[k[0]] = B; n += 1
	var L: Dictionary = DB.BOSSES[3].duplicate()
	L.merge({"no": 6020, "name": "Chasmborn Lord", "el": "void", "boss": true, "hp": 2600.0, "dmg": 22.0, "s": 3.0, "minF": 1, "c": "#2a1a3a"}, true)
	VOID["lord"] = L
	LEVI = {"no": 6100, "name": "Chasm Leviathan", "body": "troll", "boss": true, "s": 7.2, "hp": 8000.0, "c": "#2a3646", "el": "", "shot": "boss", "rate": 1.15, "dmg": 30.0,
		"kit": ["boulder", "quake", "charge", "slam", "fissure"], "acc": "#ffb030", "minF": 1, "fly": false, "elder": false}


## the ten warlords are history now, but whoever talked with one still has them on the People page: their key there has the
## title older saves know
static func talk_key(C: Dictionary) -> String:
	return "n:Highprince%s%s" % ["ss" if C.g == "f" else "", str(C.name).trim_prefix("Warlord")]


# ---------------------------------------------------------------- camps you walk into (task 59, package D)

## A camp's great tent is an open-fronted pavilion you walk into (map table, cot, chest), and the twelve small tents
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
	var r := Rect2(float(pv[0]), float(pv[1]), float(pv[2]), float(pv[3])).grow(2.0)   # clear of its ropes and pegs
	var a := k * 0.63
	for j in 32:
		var q := Vector2(cos(a), sin(a)) * 8.0
		var ok := not r.has_point(q) and q.distance_to(Vector2(0, -6)) > 1.5   # nor on who commands here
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


## draw a pavilion (or what's left of one after a fire): Pavilion's cloth, poles and ropes, standing on the plan's solid
## walls; trim: the valance's and pennants' cloth. Returns its house record (Interiors dresses the furniture inside while
## you're near).
static func draw_pavilion(par: Node3D, P: Dictionary, y0: float, cloth: Material, burnt := false, trim: Material = null) -> Dictionary:
	var pv: Vector2 = P.pivot; var nv: Vector2 = P.nv
	var root := Node3D.new(); root.name = "pavilion"; par.add_child(root)
	root.position = Vector3(pv.x, y0, pv.y) - par.position   # par stands in its parent's frame, which is the world's
	var turn := Node3D.new(); turn.rotation.y = atan2(nv.x, nv.y); root.add_child(turn)   # Pavilion's front (+z) to the open side
	var mats := {"cloth": cloth, "trim": trim if trim != null else cloth, "wood": HouseKit.mat("nature/bark_oak", Color(0.4, 0.37, 0.35) if burnt else Color(1.25, 1.05, 0.85)), "rope": Art.cloth("burlap", Color("#a08a5a"))}
	var M := Pavilion.meshes(P, burnt)
	for k: String in M:
		var mi := MeshInstance3D.new(); mi.name = k; mi.mesh = M[k]; mi.material_override = mats[k]; turn.add_child(mi)
	return Interiors.record(P, root, y0)


## a small tent on the foot of a cone (corners r out, h high, segs sides, turned rot), open on the side nearest `inward`,
## with a bedroll lying in it. at: the tent's foot in par's frame
static func draw_tent(par: Node3D, at: Vector3, r: float, h: float, segs: int, rot: float, inward: Vector2, cloth: Material) -> void:
	var sd := TAU / segs
	var n := Node3D.new(); n.position = at; n.rotation.y = rot + (roundf((atan2(inward.x, inward.y) - rot) / sd - 0.5) + 0.5) * sd; par.add_child(n)
	var M := Pavilion.tent(segs, r, h)
	var mats := {"cloth": cloth, "wood": HouseKit.mat("nature/bark_oak", Color(1.25, 1.05, 0.85)), "rope": Art.cloth("burlap", Color("#a08a5a"))}
	for k: String in M:
		var mi := MeshInstance3D.new(); mi.mesh = M[k]; mi.material_override = mats[k]; n.add_child(mi)
	var ln := minf(1.7, r * cos(PI / segs) * 1.7)
	Interiors.furniture(n, [{"k": "bedroll", "size": Vector3(0.75, 0.12, ln), "xf": Transform3D(Basis(), Vector3(0.05, -HomeKit.FLOOR, 0))}])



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
		if e.has_meta("wild") or e.has_meta("void") or e.has_meta("deep") or e.has_meta("goals"): g.enemies.erase(e); e.queue_free()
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


## one of the land's own beasts (bodies: only these of them)
func native(x: float, z: float, lv: int, bodies := []):
	var B: Array = bodies if not bodies.is_empty() else Wild.WBIO.shattered.bodies
	var pool: Array = DB.MONS.filter(func(m): return not m.get("boss", false) and int(m.get("minF", 1)) <= lv and m.body in B)
	var f0: int = g.floor_n
	g.floor_n = maxi(1, lv)
	var e = g.spawn(pool.pick_random(), x, z)
	g.floor_n = f0
	e.set_meta("lv", lv)
	return e


## a spot on open plateau ground r0..r1 from (cx, cz), away from the strongholds (plateauSpot); null: no luck, try again later
func spot(cx: float, cz: float, r0: float, r1: float, camps_ok := false):
	for t in 60:
		var a := randf() * TAU; var r := r0 + randf() * (r1 - r0)
		var x := cx + cos(a) * r; var z := cz + sin(a) * r
		if _spot_ok(x, z, camps_ok): return Vector2(x, z)
	return null


func _spot_ok(x: float, z: float, camps_ok: bool) -> bool:
	var W: Wild = g.wild
	if W.is_wall(x, z) or W.is_wall(x + 0.4, z) or W.is_wall(x - 0.4, z) or W.is_wall(x, z + 0.4) or W.is_wall(x, z - 0.4): return false
	if W.in_water(x, z) or Wild.land_at(x, z) != "shattered": return false
	if SafeZone.near(g, x, z): return false   # not by a village or a coach post (scripts/safe_zone.gd)
	if not Wild.deep and not camps_ok and (YornHolds.at(x, z) != "" or _near_camp(x, z, 26.0) != null): return false
	return true


func _near_camp(x: float, z: float, m: float):
	for C in Realms.camps:
		if Vector2(C.x - x, C.z - z).length() < m: return C
	return null


## n of the land's beasts climb over the edge near a place and march on it: through the nearest gate if it's a stronghold,
## then to its middle. How many came
func raid(tx: float, tz: float, n: int, lv: int) -> int:
	var k := 0; var id := YornHolds.at(tx, tz); var N := YornHolds.N()
	for i in n:
		var q = spot(tx, tz, 16.0, 30.0)
		if q == null: continue
		q = g.out_of_sight(q)
		if g.wild.is_wall(q.x, q.y) or Wild.land_at(q.x, q.y) != "shattered": continue
		var e = native(q.x, q.y, lv, N.raid_bodies); e.aggro = true; k += 1
		var goals: Array = [Vector2(tx, tz)]
		if id != "":
			var G := YornHolds.gates(id); G.sort_custom(func(a, b): return a.distance_to(q) < b.distance_to(q))
			goals.push_front(G[0])
		e.set_meta("goals", goals)
	return k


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
	_march()
	if not in_sp: return
	T.raid -= dt; T.lev -= dt; T.deep -= dt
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
					else: native(q.x, q.y, lv).set_meta("deep", true)
			if not g.enemies.any(func(e): return e.has_meta("levi")) and randf() < 0.02:
				var q2 = spot(p.x, p.z, 16.0, 30.0)
				if q2 != null:
					levi_spawn(q2.x, q2.y, Wild.level_at(q2.x, q2.y) + 8)
					g.say("Something enormous is moving down here. You can hear it.", Color("#ffb030"))
		return
	if g.yorn.beasts.beast != null: return   # one thing at a time: nothing else climbs up while a Great Beast is here
	if T.raid <= 0.0:
		var N := YornHolds.N(); var id := ""; var bd := float(N.raid_near)
		for h in g.yorn.holds.built:
			var d := YornWar.at(h).distance_to(Vector2(p.x, p.z))
			if d < bd and not YornWar.is_cap(h) and g.yorn.holds.built[h].own != "": bd = d; id = h
		var R: Array = N.raid if id != "" else N.raid_you
		T.raid = randf_range(float(R[0]), float(R[1]))
		var n := randi_range(int(N.raid_n[0]), int(N.raid_n[1])); var lv2: int = Wild.level_at(p.x, p.z)
		if id != "":
			var at := YornWar.at(id)
			if raid(at.x, at.y, n, lv2) > 0: g.say("Beasts climb out of the chasms and make for %s!" % YornWar.hold_name(id), Color("#e8b070"))
		elif g.mind.fight_t > 0.0: T.raid = 15.0   # you have your hands full: they wait below
		elif YornHolds.at(p.x, p.z) == "" and raid(p.x, p.z, roundi(n * 0.6), lv2) > 0: g.say("Claws on stone, below the edge. Something is climbing up to you.", Color("#e8b070"))
	if T.lev <= 0.0:
		T.lev = 30.0
		if not g.enemies.any(func(e): return e.has_meta("levi")) and randf() < 0.012:
			var s = spot(p.x, p.z, 30.0, 50.0)
			if s != null:
				levi_spawn(s.x, s.y, Wild.level_at(s.x, s.y) + 8)
				g.say("The plateau shudders... a CHASM LEVIATHAN hauls itself up out of the chasm!", Color("#ffb030"))


## raiders march on their goal unless you're close enough to draw them off (Enemy.tick walks them there); far behind you
## they go back down
func _march() -> void:
	var p = g.player; var far := float(YornHolds.N().raid_far)
	for e in g.enemies.duplicate():
		if not e.has_meta("goals"): continue
		var d := Vector2(e.x - p.x, e.z - p.z).length()
		if d > far: g.enemies.erase(e); e.queue_free(); continue
		var goals: Array = e.get_meta("goals")
		if e.dormant or goals.is_empty() or d < 10.0: continue
		if Vector2(e.x, e.z).distance_to(goals[0]) < 2.0: goals.pop_front()
		else: e.led = goals[0]


## what dying means out here (spDeath): called from kill
func on_death(e) -> void:
	var lv: int = int(e.get_meta("lv", 60))
	if e.has_meta("levi"):
		for id in ["shattered.gemheart.3", "shattered.carapace.%d" % (4 if randf() < 0.3 else 3), "shattered.carapace.2"]: g.craft.add_mat(id)
		g.drop_coins(3000.0, e.x, e.z)
		g.add_pickup("item", e.x + 0.8, e.z, {"it": DB.make_item(6 if randf() < 0.35 else 5, lv, "atk")})
		g.player.potions += 1
		g.say("The Chasm Leviathan is slain! Its carapace and yornheart are yours.", Color("#ffb030"))
		g.shake(0.8); Sfx.play("stairs")
	if e.has_meta("void") and randf() < 0.12:
		var va: Array = g.craft.MATS.filter(func(m): return m.b == "shattered" and m.line == "voidash" and m.t <= 2)
		if not va.is_empty(): g.craft.add_mat(va.pick_random().id)
