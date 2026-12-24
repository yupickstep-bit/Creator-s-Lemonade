extends Node
## Varrowhold and Lanmere Court (scripts/yorn/yorn_city.gd): the ground (nothing else in the Yornlands moved, no chasm shows
## through, every gate can be walked to), the walls (in at a gate and nowhere else, to every door, counter and the throne),
## where the people of the other parts stand, old saves, the quiet ground, and the city as it is drawn: every frame short,
## no two faces in one plane, shops that trade, people at home, nothing left when you go, twice over. Run: -- --yorncitytest
const OUTPOSTS := 20023620007316   # the eight outposts' ground before there were capitals (outposts())
const N := 116       # half the side of the flood's square, in steps of half a metre (58 m)
const BODY := 0.35
var g
var p
var fails := 0

func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok: fails += 1


## the ground of the eight outposts: every tile of the chunks round them, and their solid boxes
static func outposts() -> int:
	var A := PackedByteArray()
	for C in Realms.camps:
		if C.id in ["calloway", "vos"]: continue
		for cj in range((C.z - 64) / 32, (C.z + 64) / 32 + 1):
			for ci in range((C.x - 64) / 32, (C.x + 64) / 32 + 1):
				A.append_array(Wild._tiles_of(ci, cj).tiles)
				for j in 32:
					for i in 32:
						var b: PackedFloat32Array = Interiors.wild.get((cj * 32 + j) * Wild.WSIZE + ci * 32 + i, PackedFloat32Array())
						A.append_array(b.to_byte_array())
	var h := HashingContext.new(); h.start(HashingContext.HASH_SHA256); h.update(A)
	return h.finish().hex_encode().left(12).hex_to_int()


## everywhere a body can walk from these places, round one city: 1 where it has been. shut: the gates are walled up
func flood(c: Vector2, from: Array, shut: Array = []) -> PackedByteArray:
	var W := N * 2 + 1; var B := PackedByteArray(); B.resize(W * W); var Q := PackedInt32Array()
	for q: Vector2 in from:
		var i := roundi((q.x - c.x) * 2.0) + N; var j := roundi((q.y - c.y) * 2.0) + N
		B[j * W + i] = 1; Q.append(j * W + i)
	var h := 0
	while h < Q.size():
		var k := Q[h]; h += 1
		for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var i := k % W + d.x; var j := k / W + d.y
			if i < 0 or j < 0 or i >= W or j >= W or B[j * W + i]: continue
			var q := c + Vector2(i - N, j - N) * 0.5
			if shut.any(func(r: Rect2) -> bool: return r.has_point(q)) or g.dun.collide(q.x, q.y, BODY): B[j * W + i] = 2; continue
			B[j * W + i] = 1; Q.append(j * W + i)
	return B


func reached(B: PackedByteArray, c: Vector2, q: Vector2) -> bool:
	var W := N * 2 + 1
	for d: Vector2 in [Vector2(0.25, 0.25), Vector2(-0.25, 0.25), Vector2(0.25, -0.25), Vector2(-0.25, -0.25), Vector2.ZERO]:   # the steps round it
		if B[(roundi((q.y + d.y - c.y) * 2.0) + N) * W + roundi((q.x + d.x - c.x) * 2.0) + N] == 1 and not g.dun.collide(q.x, q.y, BODY): return true
	return false


## how far from a stronghold's middle you can walk from here, never nearer to it than `keep` (in whole metres; 170 is out in the open)
func away(c: Vector2, from: Vector2, keep := YornCity.WALL + 1) -> int:
	var o := Vector2i(c.floor()); var seen := {Vector2i(from.floor()): true}; var Q: Array[Vector2i] = [Vector2i(from.floor())]; var far := 0; var h := 0
	while h < Q.size() and far < 170:
		var q := Q[h]; h += 1
		for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n := q + d; var r := (n - o).abs(); var m := maxi(r.x, r.y)
			if seen.has(n) or m < keep or g.dun.is_wall(n.x + 0.5, n.y + 0.5): continue
			seen[n] = true; Q.append(n); far = maxi(far, m)
	return far


func ground() -> void:
	check(outposts() == OUTPOSTS, "the eight outposts' ground and walls are what they were (%d)" % outposts())
	var cut: Array = Realms.camps.map(func(C: Dictionary) -> String: return C.id).filter(func(id: String) -> bool: return not YornCity.has(id) and away(YornWar.at(id), g.yorn.holds.gates(id)[0], 0) < 170)
	check(cut.is_empty(), "each of them can still be walked to (not: %s)" % [cut])
	for id: String in YornCity.IDS:
		var c := YornWar.at(id); var o := Vector2i(c.floor()); var nm := YornWar.hold_name(id); g.wild.stream(c.x, c.y, true)
		# the ground: whole, level, and told the same way at every chunk's edge
		var holes := 0; var steps := 0; var H := YornCity.HALF
		for j in range(-H, H + 1):
			for i in range(-H, H + 1):
				var t: int = g.wild.tile(o.x + i, o.y + j)
				if t in [Wild.T_CHASM, Wild.T_BRIDGE, Wild.T_WATER] or Wild._pit_guess(o.x + i, o.y + j): holes += 1
				if absf(g.wild.height(o.x + i + 0.5, o.y + j + 0.5)) > 0.01: steps += 1
		var wrong := 0
		for j in range(o.y - 80, o.y + 80):
			for i in range(o.x - 80, o.x + 80):
				if (i % 32 in [0, 31] or j % 32 in [0, 31]) and Wild.land_at(i, j) == Wild.land_at(o.x, o.y) and (Wild._pit_guess(i, j) != 0) != (g.wild.tile(i, j) in [Wild.T_CHASM, Wild.T_BRIDGE]): wrong += 1
		check(holes == 0 and steps == 0 and wrong == 0, "%s: no hole (%d) and no step (%d) inside its ground, and a chunk's edge knows its neighbour's chasms (%d wrong)" % [nm, holes, steps, wrong])
		# the gates
		var G := YornCity.gates(id); var far: Array = G.map(func(q: Vector2) -> int: return away(c, q))
		check(G.size() >= 3 and far.min() >= 170, "%s: %d gates, each walked to from the land around (%s m)" % [nm, G.size(), far])
		# in at the gates, and nowhere else
		var B := flood(c, G); var R := YornCity.rect(id); var S := YornCity.seats(id); var lost: Array = []
		var goals := {"the throne": Roads.at_in(YornCity.plans[id][0], 0.0, YornCity.plans[id][0].DP - 3.7)}
		for i in YornCity.plans[id].size():
			var P: Dictionary = YornCity.plans[id][i]; var hn: String = YornCity.T(id).houses[i].get("id", "house %d" % i)
			goals["the door of " + hn] = P.out; goals["inside " + hn] = P["in"]
			if P.items.any(func(it: Dictionary) -> bool: return it.k == "counter"): goals["the counter of " + hn] = Roads.keeper_spots(P).you
		for k: String in goals:
			if not reached(B, c, goals[k]): lost.append(k)
		check(lost.is_empty(), "%s: from outside its gates you can walk to all %d doors, rooms and counters and to the throne (not to: %s)" % [nm, goals.size(), lost])
		var shut: Array = YornCity.T(id).gates.map(func(q: Array) -> Rect2:
			return Rect2(c + YornCity._out(q[0]) * YornCity.WALL + YornCity._along(q[0]) * float(q[1]), Vector2.ZERO).grow_individual(1.6, 1.6, 1.6, 1.6))
		var B2 := flood(c, G, shut); var in2 := 0; var W := N * 2 + 1
		for k in B2.size():
			if B2[k] == 1 and R.has_point(c + Vector2(k % W - N, k / W - N) * 0.5): in2 += 1
		check(in2 == 0, "%s: with its gates walled up there is no way in (%d)" % [nm, in2])
		# where the others stand
		var bad: Array = []; var at := func(v: Vector3) -> Vector2: return c + Vector2(v.x, v.z)
		var stand := {"captain": at.call(S.captain)}
		for i in 3: stand["noble %d" % i] = at.call(S.nobles[i])
		for i in YornCity.guards(id).size(): stand["guard %d" % i] = YornCity.guards(id)[i]
		for k: String in stand:
			if not reached(B, c, stand[k]) or g.dun.collide(stand[k].x, stand[k].y, 0.6): bad.append(k)
		var th: Vector2 = at.call(S.ruler)
		check(bad.is_empty() and YornCity.guards(id).size() == 10 and S.nobles.size() == 3 and Interiors.room_wild(th.x, th.y) == str(YornCity.plans[id][0].id),
			"%s: the throne is in the hall, and ten guards, three nobles and the captain stand on free ground (not: %s)" % [nm, bad])
		# nothing of the wild's own inside
		var inside := func(q: Vector2, r: float) -> bool: return R.grow(3.0 + r).has_point(q)
		var guests: Array = Structs.list.filter(func(s: Dictionary) -> bool: return inside.call(Vector2(s.x, s.z), 0.0)).map(func(s: Dictionary) -> String: return str(s.id))
		for kind: String in Move.SITE_K:
			var ss: int = Move.SITE_K[kind][0]
			for sj in range(int(c.y - 80) / ss, int(c.y + 80) / ss + 1):
				for si in range(int(c.x - 80) / ss, int(c.x + 80) / ss + 1):
					var s = p.mv.site_at(kind, si, sj)
					if s != null and inside.call(Vector2(s.x, s.z), 27.0 if kind == "rings" else 0.0): guests.append(s.key)
		for L: Array in Transport.plan().by.values():
			for w: Array in L:
				for k in 21:
					if inside.call((w[0] as Vector2).lerp(w[1], k / 20.0), 0.0) and not "rails" in guests: guests.append("rails")
		check(guests.is_empty(), "%s: no landmark, updraft, sky ring, landing or rail inside its walls %s" % [nm, guests])
		check(SafeZone.near(g, c.x, c.y) and SafeZone.near(g, R.position.x, R.end.y + 20.0) and not SafeZone.near(g, c.x, R.end.y + 30.0) and SafeZone.zones(g).any(func(z: Dictionary) -> bool: return z.id == "yorn:" + id),
			"%s: quiet ground to 25 m past its walls" % nm)


func saves() -> void:
	var c := YornWar.at("calloway"); var pits: Array[Vector2] = []; var o := Vector2i(c.floor())
	for r in range(46, 80):   # a chasm that is still there, and one the city's ground filled
		if pits.is_empty() and g.wild.tile(o.x + r, o.y) == Wild.T_CHASM and g.wild.tile(o.x + r + 1, o.y) == Wild.T_CHASM and g.wild.tile(o.x + r - 1, o.y) == Wild.T_CHASM: pits.append(Vector2(o.x + r + 0.5, c.y))
	for r in range(20, 42):
		if pits.size() == 1 and Wild.sp_f((o.x + r) >> 2, o.y >> 2) != 0: pits.append(Vector2(o.x + r + 0.5, c.y))
	check(pits.size() == 2, "a chasm outside Varrowhold's walls, and one its ground filled %s" % [pits])
	var bad: Array = []
	for e: Array in [["down in the chasm still there", pits[0], true, true], ["down in the filled chasm", pits[1], true, false], ["in the city wall", c + Vector2(-20, -40), false, false],
			["where the palace stands now", c + Vector2(9, -32), false, false], ["in a house's wall", YornCity.plans.calloway[1].door + Vector2(1.6, 0), false, false]]:
		p.x = e[1].x; p.z = e[1].y; g.in_town = false; g.in_wild = true; Wild.deep = e[2]
		g.save_now(); g.continue_game(5); p = g.player
		for i in 3: await get_tree().process_frame
		if Wild.deep != e[3] or g.dun.collide(p.x, p.z, Player.RADIUS) or Vector2(p.x, p.z).distance_to(e[1]) > 8.5: bad.append([e[0], Vector2(p.x, p.z) - e[1], Wild.deep])
	Wild.deep = false
	p.x = c.x + 9.0; p.z = c.y + 20.0; g.save_now(); g.continue_game(5); p = g.player; var k := 0
	await get_tree().process_frame
	while g.veil.visible: k += 1; await get_tree().process_frame
	check(k > 0 and g.yorn.holds.built.has("calloway") and YornCity._live.calloway.L.is_empty(), "a game loaded inside Varrowhold: all of it stands when the dark lifts (%d frames)" % k)
	check(bad.is_empty(), "a game saved where a wall, a house or filled ground is now wakes on open ground, up top; one saved in a chasm still there wakes down there (not: %s)" % [bad])


var _ms := {}   # a piece of a city -> the fewest milliseconds it took (its first time reads files too)
var _drawn := {}   # a city -> how many things are drawn, one time and the next

## the city as it is drawn: how long each piece takes, what is there when the last one stands, and what is left when you go
func drawn(id: String) -> void:
	var c := YornWar.at(id); var nm := YornWar.hold_name(id); var hs: YornHolds = g.yorn.holds; var own := "y:" + id; var side: String = YornCity.T(id).side
	g.in_town = false; g.in_wild = true; p.x = c.x; p.z = c.y + 300.0; await frames(4)
	var bare: int = hs.find_children("*", "", true, false).size()
	check(not hs.built.has(id), "%s: nothing of it stands while you are 300 m off" % nm)
	p.x = c.x; p.z = c.y; g.wild.stream(c.x, c.y, true); g.turns = 0   # (no turn for its own tick: it is built here, with a clock)
	var t0 := Time.get_ticks_usec(); hs.build(id); var first := (Time.get_ticks_usec() - t0) / 1000.0
	var L: Array[Callable] = YornCity._live[id].L; var worst: Array = []
	while not L.is_empty():
		var f: Callable = L.pop_front(); t0 = Time.get_ticks_usec(); f.call(); var ms := (Time.get_ticks_usec() - t0) / 1000.0
		var k := "%s %s%s" % [nm, f.get_method(), f.get_bound_arguments().filter(func(q) -> bool: return q is int or (q is String and not q in YornCity.IDS))]
		_ms[k] = minf(ms, _ms.get(k, INF)); worst.append([ms, k])
	var at: Vector2 = YornCity.plans[id][1]["in"]; p.x = at.x; p.z = at.y   # (in the barracks)
	worst.sort(); print("SLOWEST build %.0f, " % first, worst.slice(-6).map(func(q: Array) -> String: return "%s %.0f" % [q[1], q[0]]))
	await frames(30)
	var n: Node3D = hs.built[id].n; var t := YornCity.T(id); var Hs: Array = Interiors.houses.get(own, [])
	_drawn.get_or_add(id, []).append(n.find_children("*", "GeometryInstance3D", true, false).size())
	# every house with its leaves, and the nearest furnished
	check(Hs.size() == t.houses.size() and Hs.all(func(H: Dictionary) -> bool: return H.doors.size() == 1 and H.doors[0].leaves.size() >= 1 and H.doors[0].leaves.all(func(l: Dictionary) -> bool: return is_instance_valid(l.node)))
		and Hs[1].fur != null and Hs[1].fur.get_child_count() > 0, "%s: %d houses stand, each with a door that swings, and the one you are in is furnished" % [nm, Hs.size()])
	var Z = load("res://tests/zfighttest.gd").new(); Z.g = g; Z.judge(n, nm); fails += Z.fails; Z.free()
	# whose it is
	var words := " | ".join(n.find_children("*", "Label3D", true, false).map(func(l: Label3D) -> String: return l.text.replace("\n", ", ")))
	check(words.count("%s, held by %s" % [nm, YornWar.kd(side).n]) == t.gates.size() * 2 and n.find_children("banner_%s*" % side, "Node3D", true, false).size() >= 20 and n.find_children("banner_%s*" % YornWar.foe_of(side), "Node3D", true, false).is_empty(),
		"%s: a board at each gate says whose it is, and only that crown's banners hang in it" % nm)
	# trade
	var S: Array = g.yorn.stations.filter(func(s: Dictionary) -> bool: return is_same(s.own, n)); var sold: Array = []
	for s: Dictionary in S:
		p.x = s.x; p.z = s.z; var ok: bool = not g.dun.collide(p.x, p.z, BODY) and is_same(g.yorn.near_station(), s) and g.yorn.use() and g.stations.visible
		var sh: Dictionary = g.stations.tshop; var who = g.talk_target(); ok = ok and who != null and who.key == "shop:" + sh.id
		if sh.sk == "inn": ok = ok and g.stations.mode == "inn"
		else:
			p.coins = 10000000; p.bag.clear(); g.prog.tbuy = []; p.potions = 0
			ok = ok and g.stations.mode == "tshop" and g.roads.stock(sh).size() == 6 and g.roads.buy(sh, 2) != "" and p.coins < 10000000
		g.stations.close(); if ok: sold.append(sh.sk)
	check(sold.size() == S.size() and S.size() == 4 and "inn" in sold, "%s: its keepers trade at their counters and talk %s" % [nm, sold])
	var through: Array = []
	for i in S.size():
		var P: Dictionary = Hs.filter(func(H: Dictionary) -> bool: return H.P.foot and Interiors.hit_point(H.P.room, S[i].x, S[i].z, 0.0))[0].P; var r: Rect2 = P.rect.grow(0.25)
		for k in 80:
			var e := k % 20 / 20.0; p.x = [r.position.x + r.size.x * e, r.end.x, r.position.x, r.position.x + r.size.x * e][k / 20]; p.z = [r.position.y, r.position.y + r.size.y * e, r.position.y + r.size.y * e, r.end.y][k / 20]
			if g.yorn.near_station() != null: through.append(S[i].n)
	check(through.is_empty(), "%s: and nobody trades through a wall %s" % [nm, through])
	# people, by day and by night
	var folk: Array = g.roads.crowds[own].list; var home: Array = folk.filter(func(v: Dictionary) -> bool: return v.get("stay", false))
	var names := {}
	for v: Dictionary in folk: names[v.name] = true
	check(home.size() >= 9 and folk.size() - home.size() == 5 and names.size() == folk.size(), "%s: %d live there and %d walk its streets, no two of one name" % [nm, home.size(), folk.size() - home.size()])
	for when: Array in [["at noon", 12.0], ["at night", 23.5]]:
		g.sky.tod = fposmod(when[1] - 6.0, 24.0) / 24.0; p.x = c.x; p.z = c.y
		for i in 1500: g.roads._town_folk(g.roads.crowds[own], 0.1)
		var out: Array = []
		for v: Dictionary in folk:
			var P: Dictionary = Hs[v.hi].P; var inside := Interiors.hit_point(P.room, v.x, v.z, 0.0)
			if v.get("stay", false) or when[1] > 20.0:
				if not inside or (when[1] > 20.0 and not v.has("post") and not v.asleep): out.append([v.name, v.extra.job, v.asleep, Vector2(v.x, v.z) - c])
			elif g.dun.collide(v.x, v.z, 0.1): out.append([v.name, "in a wall", Vector2(v.x, v.z) - c])
		check(out.is_empty(), "%s: %s everybody is where they belong (not: %s)" % [nm, when[0], out])
	g.sky.tod = 0.25
	var R0: Dictionary = home[0]; p.x = R0.x; p.z = R0.z; g.roads._town_folk(g.roads.crowds[own], 0.1)
	check(Interiors.talkers(g).any(func(q: Dictionary) -> bool: return q.key == R0.key), "%s: you can talk to them" % nm)
	# a riftstorm (its warning says: get to a stronghold)
	var dry: Array = [c + Vector2(YornCity.T(id).walk[0], YornCity.T(id).walk[1]), Hs[1].P["in"], YornHolds.gates(id)[0] + (YornHolds.gates(id)[0] - c).normalized() * 25.0].map(func(q: Vector2) -> bool: p.x = q.x; p.z = q.y; return g.roads.shelter())
	check(dry == [true, true, false], "%s: a riftstorm can't reach its streets and houses, only whoever is outside the walls %s" % [nm, dry])
	# gone when you go
	p.x = c.x; p.z = c.y + 300.0; g.wild.stream(p.x, p.z, true); await frames(8)
	check(not hs.built.has(id) and not YornCity._live.has(id) and not Interiors.houses.has(own) and not g.roads.crowds.has(own) and not Interiors._paths.has(own) and not is_instance_valid(n)
		and not g.yorn.stations.any(func(s: Dictionary) -> bool: return s.get("camp", "") == id) and hs.find_children("*", "", true, false).size() <= bare, "%s: 300 m away nothing of it is left" % nm)


func frames(n: int) -> void:
	for i in n: await get_tree().process_frame


func _ready() -> void:
	g = get_parent()
	await get_tree().process_frame
	Saves.delete_slot(5); g.new_game(5)
	seed(4711); p = g.player; p.max_hp = 1e9; p.hp = 1e9
	Realms.ensure(); g.enter_wild(YornWar.at("calloway") + Vector2(9, 48))
	ground()
	await saves()
	for q: String in ["high", "potato"]:   # twice over: the best looks and the plainest
		Settings.S.quality = q
		for id: String in YornCity.IDS: await drawn(id)
	for id: String in YornCity.IDS: check(_drawn[id][1] < _drawn[id][0] * 0.9, "%s: Low draws less of it %s" % [YornWar.hold_name(id), _drawn[id]])
	# left by another way than on foot (fast travel, a ladder, death), after it built itself as in the game, a piece a frame
	var c := YornWar.at("vos"); p.x = c.x + 4.0; p.z = c.y - 7.0; g.in_town = false; g.in_wild = true; var n := 0
	while n < 400 and not (YornCity._live.has("vos") and YornCity._live.vos.L.is_empty()): n += 1; await get_tree().process_frame
	var there: int = g.roads.crowds.get("y:vos", {"list": []}).list.size(); g.enter_town(false); await frames(4)
	check(n < 400 and there == 16 and g.yorn.holds.built.is_empty() and YornCity._live.is_empty() and g.yorn.stations.is_empty()
		and not (Interiors.houses.keys() + Interiors._paths.keys() + g.roads.crowds.keys()).any(func(k: String) -> bool: return k.begins_with("y:")), "Lanmere Court builds itself round you in %d frames, and is gone when you travel off" % n)
	var slow: Array = _ms.keys().filter(func(k: String) -> bool: return _ms[k] > 60.0)
	check(slow.is_empty(), "no piece of a city holds a frame up (over 60 ms: %s)" % [slow])
	print("YORNCITYTEST ", "OK" if fails == 0 else "FAILED", " (%d failed)" % fails)
	get_tree().quit()
