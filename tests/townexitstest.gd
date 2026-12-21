extends Node
## Coming out of a door never leaves you stuck, and doors need no key (owner, 21 Dec 2026: "I walked out and im glitched
## in buildings", "I want to be able to walk through the double doors without touching buttons", "the elven marks rotate
## with me", "remove the graves"). For a new game (the keep's Great Hall), the Old Kings' Hall, every walk-in building, waking in your house,
## coming up from the Depths and coming in through the West Gate: you stand free (radius 0.3) and can walk 3 m some way.
## Every door opens as you walk up and takes you through, both ways, with no key; arriving never sends you straight back.
## The castle's forecourt is clear. Only people turn to watch you. The same standing checks for a road town's and a
## kingdom's shop doors. Run: -- --townexitstest
var g
var fails := 0
const R := 0.3

func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok: fails += 1


func frames(n: int) -> void:
	for i in n: await get_tree().process_frame


## how far you get walking 3 m from where you stand, in the best of 16 directions (on the game's own collision)
func reach(from: Vector2) -> float:
	var best := 0.0
	var body := Body.new()
	for a in 16:
		var d := Vector2(cos(a / 16.0 * TAU), sin(a / 16.0 * TAU))
		body.x = from.x; body.z = from.y
		for i in 38: g.dun.move(body, d.x * 0.08, d.y * 0.08, g.player.RADIUS)
		best = maxf(best, Vector2(body.x - from.x, body.z - from.y).length())
	return best

class Body:
	var x := 0.0
	var z := 0.0


func stands_free(what: String) -> void:
	var p = g.player
	var hit: bool = g.dun.collide(p.x, p.z, R)
	var far := reach(Vector2(p.x, p.z))
	check(not hit and far >= 2.9, "%s: you stand free at (%.2f, %.2f) and can walk %.1f m" % [what, p.x, p.z, far])


## walk in a straight line toward `to` on the real collision, ticking the town; stops when you get there, when a door
## takes you through (the place changes) or after `far` metres. Returns true when the place changed.
func walk(to: Vector2, far := 12.0) -> bool:
	var p = g.player
	var was: String = g.town.inside
	var n := ceili(far / 0.08)
	for i in n:
		var d := Vector2(to.x - p.x, to.y - p.z)
		if d.length() < 0.05: break
		var st := d.limit_length(0.08)
		g.dun.move(p, st.x, st.y, p.RADIUS)
		g.town.tick(0.05)
		if g.town.inside != was: return true
	return false


func open_now() -> float:
	var best := 0.0
	for d in g.town.doors:
		for l in d.leaves:
			if is_instance_valid(l): best = maxf(best, absf(l.rotation.y))
	return best


func stay(secs: float) -> void:
	for i in ceili(secs / 0.05): g.town.tick(0.05)


## the free cells on the edge of a shop's house (its doorway), from its room; a thin-walled walk-in house's doorway
## from its plan (Interiors)
func doorways(room: Rect2) -> Array:
	for H: Dictionary in Interiors.all():
		var P: Dictionary = H.P
		if Interiors.hit_point(P.room, room.get_center().x, room.get_center().y, 0.0): return [P.door]
	var h := room.grow(1.0)
	var L: Array = []
	for j in range(floori(h.position.y), floori(h.end.y)):
		for i in range(floori(h.position.x), floori(h.end.x)):
			var edge := i == floori(h.position.x) or j == floori(h.position.y) or i == floori(h.end.x) - 1 or j == floori(h.end.y) - 1
			if edge and not g.dun.is_wall(i + 0.5, j + 0.5): L.append(Vector2(i + 0.5, j + 0.5))
	return L


func shop_doors(sts: Array, label: String) -> void:
	var p = g.player
	var seen := {}
	for s in sts:
		if not (s.get("room") is Rect2) or seen.has(s.room): continue
		seen[s.room] = true
		var L := doorways(s.room)
		check(not L.is_empty(), "%s %s has a doorway" % [label, s.key])
		for q: Vector2 in L:
			p.x = q.x; p.z = q.y
			stands_free("%s %s doorway" % [label, s.key])


## your way in and out of a walk-in building of Aldmoor (Town.rooms: door and its outward normal)
func walk_room(RM: Dictionary) -> void:
	var p = g.player
	var T = g.town
	var d: Vector2 = RM.door; var nv: Vector2 = RM.nv
	var a0 := d + nv * 1.5   # lanes between buildings can be two tiles wide
	p.x = a0.x; p.z = a0.y
	check(not g.dun.collide(p.x, p.z, R), "%s: the approach is free" % RM.id)
	walk(d - nv * 1.6, 6.0)
	T.tick(0.05)
	check(T.room == RM.id and T.inside == "", "%s: walking in through its door takes you inside, no key, nothing rebuilt (%s)" % [RM.id, T.room])
	stands_free("inside " + str(RM.id))
	walk(d + nv * 1.5, 6.0)
	T.tick(0.05)
	check(T.room == "" and T.inside == "", "%s: and back out into the street" % RM.id)
	stands_free("out of " + str(RM.id))


func _ready() -> void:
	g = get_parent()
	await get_tree().process_frame
	Saves.delete_slot(3)
	g.new_game(3)
	g.first_steps()   # as the title screen does: a new game starts in the castle hall
	await frames(3)
	var p = g.player
	var T = g.town
	# ---- a new game: you stand in the keep's Great Hall, and walk out through its doors without a key
	check(g.in_town and T.room == "castle" and T.inside == "", "a new game starts in the keep's Great Hall (%s)" % T.room)
	stands_free("new game, in the hall")
	stay(2.0)
	check(T.room == "castle", "standing where you arrive does not send you anywhere")
	var KR: Dictionary = T.rooms.filter(func(r): return r.id == "castle")[0]
	var kd: Vector2 = KR.door
	walk(Vector2(kd.x, kd.y - 2.0))
	stay(1.0)
	check(T.castle_open > 0.9 and open_now() > 1.0, "the keep's doors swing open as you walk up (%.2f)" % open_now())
	walk(Vector2(kd.x, kd.y + 3.0))
	T.tick(0.05)
	check(T.room == "" and T.inside == "" and p.z > kd.y + 2.5, "walking on through takes you out onto the forecourt, no key")
	stands_free("out of the keep on a new game")
	stay(2.0)
	check(T.room == "" and T.inside == "", "coming out does not send you straight back in")
	# ---- the forecourt: nothing stands in it but its two braziers, and the way from the doors to the plaza is open
	var F := Rect2i(AldmoorMap.FORECOURT)
	var solid: Array = []
	for z in range(F.position.y, F.end.y):
		for x in range(F.position.x, F.end.x):
			if g.dun.map[z * Town.N + x] != 0: solid.append(Vector2i(x, z))
	var braz: Array = AldmoorMap.BRAZIERS.map(func(q): return Vector2i(floori(q.x), floori(q.y)))
	check(solid.size() == braz.size() and solid.all(func(c): return c in braz), "the forecourt x %d-%d, z %d-%d is clear but for its braziers (%s)" % [F.position.x, F.end.x - 1, F.position.y, F.end.y - 1, solid])
	var line_free := true
	for z in range(int(kd.y), AldmoorMap.CURTAIN_ARCH[1] + 1):
		for dx in [-1, 0, 1]:
			if g.dun.map[z * Town.N + floori(kd.x) + dx] != 0: line_free = false
	for x in range(AldmoorMap.CURTAIN_X - 1, floori(kd.x) + 1):
		for z in range(AldmoorMap.CURTAIN_ARCH[0], AldmoorMap.CURTAIN_ARCH[1] + 1):
			if g.dun.map[z * Town.N + x] != 0: line_free = false
	check(line_free, "the way from the keep's doors down the bailey and out through the curtain wall's arch is three tiles wide and empty")
	var FP: Dictionary = AldmoorMap.footprints()
	for k in FP:
		if k == "keep": continue
		check(not (FP[k] as Rect2i).intersects(F), "%s stands clear of the forecourt" % k)
	# ---- the Old Kings' Hall (the one separate hall): walk in with no key, stand free, walk out with no key, stand free
	Aldmoor.rh(g).tier = 2
	g.enter_town(false)
	await frames(2)
	var went := false
	var ex: Dictionary = {}
	for k in Aldmoor.DOORS:
		var D: Dictionary = Aldmoor.DOORS[k]
		var recs: Array = T.doors.filter(func(d): return d.k == k)
		check(recs.size() == 1 and recs[0].leaves.size() == 2, "%s has double doors" % D.n)
		if recs.is_empty(): continue
		var nv: Vector2 = recs[0].nv
		var at := Vector2(D.x, D.z)
		p.x = at.x - nv.x * 2.4; p.z = at.y - nv.y * 2.4
		T.door_armed = true
		check(not g.dun.collide(p.x, p.z, R), "%s: the approach is free" % D.n)
		stay(1.5)
		check(open_now() > 1.0, "%s: the doors swing open as you walk up (%.2f)" % [D.n, open_now()])
		went = walk(at + nv * 1.0, 6.0)
		check(went and T.inside == k, "%s: walking through takes you in, no key (%s)" % [D.n, T.inside])
		if T.inside != k: continue
		stands_free("inside " + str(D.n))
		check(not T.door_armed, "arriving through a door does not count as walking out through it")
		stay(2.0)
		check(T.inside == k, "%s: arriving does not send you back out" % D.n)
		ex = T.stations.filter(func(s): return s.key == "exit")[0]
		walk(Vector2(ex.x, ex.z - 3.6))
		check(T.door_armed, "stepping away arms the doors")
		walk(Vector2(ex.x, ex.z - 1.0))
		stay(1.5)
		went = walk(Vector2(ex.x, ex.z + 1.0), 4.0)
		check(went and T.inside == "", "%s: walking back through takes you out, no key" % D.n)
		stands_free("out of " + str(D.n))
		check(Vector2(p.x - at.x, p.z - at.y).length() < 3.5 and Vector2(p.x - at.x, p.z - at.y).dot(nv) < 0.0, "%s: you stand before its door" % D.n)
		check(Vector2(-sin(p.yaw), -cos(p.yaw)).dot(nv) < -0.7, "%s: facing away from the door" % D.n)
		stay(2.0)
		check(T.inside == "", "%s: coming out does not send you back in" % D.n)
		# the key still works both ways (old flows)
		var st: Array = T.stations.filter(func(s): return s.key == "door:" + k)
		check(st.size() == 1, "%s keeps its station" % D.n)
		if st.size() == 1:
			g._station_go(st[0])
			check(T.inside == k, "%s: the key still takes you in" % D.n)
			g._station_go(T.stations.filter(func(s): return s.key == "exit")[0])
			check(T.inside == "", "%s: the key still takes you out" % D.n)
			stands_free("out of %s by the key" % D.n)
	# a spot that is blocked: you are put on free ground anyway
	var KD: Dictionary = Aldmoor.DOORS.kings
	g.dun.map[floori(KD.z + 1.2) * Town.N + floori(KD.x)] = 1
	T.stand_free(Vector2(KD.x, KD.z), Vector2(0, 1.2))
	check(not g.dun.collide(p.x, p.z, R), "a blocked way out puts you on the nearest free ground (%.1f, %.1f)" % [p.x, p.z])
	# ---- every walk-in building in Aldmoor: shops, works, homes, the keep, the Hall, the Lemon, your house
	g.enter_town(false)
	await frames(2)
	var ids: Array = T.rooms.map(func(r): return r.id)
	check(ids.has("house") and ids.has("castle") and ids.has("hall") and ids.has("lemon") and ids.size() >= 25, "every building has a room (%d)" % ids.size())
	for RR: Dictionary in T.rooms:
		if (RR.door as Vector2) == Vector2.INF: continue
		walk_room(RR)
	# ---- only people turn to watch you: the eleven marks and the shrine are stone
	var things: Array = T.stations.filter(func(s): return s.get("node") is Node3D and not (s.node is Folk))
	check(things.any(func(s): return s.key == "dv:marks") and things.any(func(s): return s.key == "shrine"), "the eleven marks and the shrine are there")
	var before: Array = things.map(func(s): return s.node.rotation.y)
	var folk: Array = T.stations.filter(func(s): return s.get("node") is Folk and s.key == "king")
	for a in 24:
		var mk: Dictionary = things.filter(func(s): return s.key == "dv:marks")[0]
		p.x = mk.x + cos(a / 24.0 * TAU) * 2.5; p.z = mk.z + sin(a / 24.0 * TAU) * 2.5
		for i in 10: T.tick(0.05)
	var turned: Array = []
	for i in things.size():
		if absf(things[i].node.rotation.y - before[i]) > 0.0001: turned.append(things[i].key)
	check(turned.is_empty(), "nothing that is not a person turns as you walk round it (%s)" % [turned])
	var kg: Dictionary = folk[0] if not folk.is_empty() else {"x": 0.0, "z": 0.0}
	p.x = kg.x - 4.0; p.z = kg.z + 2.0   # well round to the King's side: he turns to you
	for i in 80: T.tick(0.05)
	var k1: float = folk[0].node.rotation.y if not folk.is_empty() else 0.0
	p.x = kg.x + 4.0; p.z = kg.z + 2.0
	for i in 80: T.tick(0.05)
	check(not folk.is_empty() and absf(wrapf(folk[0].node.rotation.y - k1, -PI, PI)) > 0.3, "the King still turns to watch you")
	# ---- no graves by the shrine (headstones: small thin upright slabs)
	var sh: Dictionary = T.stations.filter(func(s): return s.key == "shrine")[0]
	var graves := 0
	for c in T.get_children():
		if c is MeshInstance3D and c.mesh is BoxMesh and Vector2(c.position.x - sh.x, c.position.z - sh.z).length() < 6.0:
			var bs: Vector3 = (c.mesh as BoxMesh).size
			if bs.y > 0.4 and bs.y < 1.0 and minf(bs.x, bs.z) < 0.25 and maxf(bs.x, bs.z) < 0.8 and c.position.y < 0.6: graves += 1
	check(graves == 0, "no headstones in the middle of the plaza (%d)" % graves)
	# ---- waking in your house, coming up from the Depths, coming in through the West Gate
	g.enter_town(false, false, true)
	await frames(2)
	check(T.room_at(p.x, p.z) == "house" and T.inside == "", "you wake in your own house")
	stands_free("waking in your house")
	stay(2.0)
	check(T.room_at(p.x, p.z) == "house", "and stay there")
	g.enter_town(true)
	await frames(2)
	stands_free("coming up from the Depths")
	g.enter_town(false, true)
	await frames(2)
	stands_free("coming in through the West Gate")
	stay(2.0)
	check(g.in_town, "and the gate does not send you back out")
	# ---- a road town's and a kingdom's shop doors
	g.enter_wild()
	await frames(2)
	var RT: Dictionary = Realms.towns[0]
	p.x = RT.x + 0.5; p.z = RT.z + 2.5
	await frames(4)
	g.roads.tick(0.1)
	shop_doors(g.roads.stations.filter(func(s): return s.get("town", "") == RT.id), str(RT.name))
	var kid := ""
	for id in Realms.K:
		if not Realms.K[id].get("home", false): kid = id; break
	var K: Dictionary = Realms.K[kid]
	p.x = K.x + 0.5; p.z = K.z + 0.5
	await frames(4)
	g.realm_world.tick(0.1); g.roads.tick(0.1)
	shop_doors(g.realm_world.stations.filter(func(s): return s.realm == kid), str(K.name))
	shop_doors(g.roads.stations.filter(func(s): return s.get("town", "") == "m:" + kid), str(K.name) + " market")
	Saves.delete_slot(3)
	print("TOWNEXITSTEST OK (0 failed)" if fails == 0 else "TOWNEXITSTEST FAILED (%d failed)" % fails)
	get_tree().quit()
