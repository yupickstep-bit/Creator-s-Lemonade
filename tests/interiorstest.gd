extends Node
## Walk-in interiors, the shared kit (task 59, scripts/interiors.gd). One synthetic house on a grid and one in the wild:
## thin walls stop you, a monster and a shot from both sides and at dash speed; the doorway lets you in; los is cut by a
## wall and open through the door; the leaves swing for anyone near and shut behind them; dressing builds near you and is
## freed as you walk off (capped by quality); a resident walks home at night and is in bed at 23:00; the third-person
## camera stays under the ceiling; an old position inside a new wall is freed when you enter the wild.
## Run: -- --interiorstest
var g
var fails := 0


class Body:
	var x := 0.0
	var z := 0.0
	func _init(ax: float, az: float) -> void: x = ax; z = az


func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok: fails += 1


func frames(n: int) -> void:
	for i in n: await get_tree().process_frame


## walk b toward `to` in steps of `st` metres, n steps, on dun's collision
func push(dun: Dungeon, b: Body, to: Vector2, st: float, n: int, r: float) -> void:
	for i in n:
		var d := Vector2(to.x - b.x, to.y - b.z)
		if d.length() < 0.01: return
		var s := d.limit_length(st)
		dun.move(b, s.x, s.y, r)


## a flat grid of N x N with a wall round the edge
func grid(N: int) -> Dungeon:
	var D := Dungeon.new()
	D.N = N
	D.map.resize(N * N); D.map.fill(0)
	for i in N:
		D.map[i] = 1; D.map[(N - 1) * N + i] = 1; D.map[i * N] = 1; D.map[i * N + N - 1] = 1
	return D


func _ready() -> void:
	g = get_parent()
	await get_tree().process_frame
	Saves.delete_slot(3)
	g.new_game(3)
	g.enter_town(false)
	await frames(2)
	Interiors.drop(Town.OWNER)   # Aldmoor's own houses (package A) are set aside: these checks build test houses of their own
	var R := Player.RADIUS
	# ------------------------------------------------------------------ 1. a house on a grid (Aldmoor's kind)
	var D := grid(40)
	var P := Interiors.plan("test:grid", 10.0, 10.0, 7.0, 6.0, "s", {"t": 0.3, "set": "bare"})   # an empty room, for the walls
	var PF := Interiors.plan("test:home", 22.0, 10.0, 7.0, 6.0, "s", {"t": 0.3, "seed": 3, "set": "home", "beds": 2})   # a lived-in one
	Interiors.stamp_grid(D, P)
	Interiors.stamp_grid(D, PF)
	check(not D.thin.is_empty() and D.has_thin(), "the houses' walls and furniture are in the grid's thin-wall registry (%d cells)" % D.thin.size())
	check((P.walls as Array).size() == 5, "four walls, the door's in two pieces (%d boxes)" % (P.walls as Array).size())
	check((PF.beds as Array).size() == 2 and not (PF.seats as Array).is_empty() and not (PF.work as Array).is_empty(), "two beds, seats and a work spot laid out (%d, %d, %d)" % [(PF.beds as Array).size(), (PF.seats as Array).size(), (PF.work as Array).size()])
	var lane_ok := true
	for it: Dictionary in PF.items:
		if it.solid and absf(float(it.a)) < 0.6 + 0.3 and float(it.kk) < 1.5: lane_ok = false
	check(lane_ok and (PF.items as Array).size() >= 6, "nothing solid stands in the way in from the door (%d pieces)" % (PF.items as Array).size())
	var room: Rect2 = Rect2(10.3, 10.3, 6.4, 5.4)
	var mid := room.get_center()
	# from inside, straight at the back wall (north, z = 10.3)
	var b := Body.new(mid.x, mid.y)
	push(D, b, Vector2(mid.x - 2.0, 9.0), 0.08, 200, R)
	check(b.z - R >= 10.3 - 0.01, "a thin wall stops you from inside (z %.2f, wall face 10.30)" % b.z)
	# from outside, at it
	b = Body.new(13.0, 8.5)
	push(D, b, Vector2(13.0, 12.0), 0.08, 200, R)
	check(b.z + R <= 10.0 + 0.01, "and from outside (z %.2f, wall face 10.00)" % b.z)
	# a dash: 13 m/s at dt 0.05 is 0.65 m a step
	b = Body.new(12.0, 9.2)
	for i in 12: D.move(b, 0.0, 0.65, R)
	check(b.z < 10.0, "a dash at 0.65 m a step does not pass through it (z %.2f)" % b.z)
	b = Body.new(14.0, 11.5)
	for i in 12: D.move(b, 0.0, -0.65, R)
	check(b.z > 10.3, "nor from inside (z %.2f)" % b.z)
	# monsters: the grid's wall radius and the wild's cap
	for wr: float in [0.42, 0.7]:
		b = Body.new(8.5, 13.0)
		push(D, b, Vector2(13.0, 13.0), 0.1, 200, wr)
		check(b.x + wr <= 10.0 + 0.01, "a monster of radius %.2f is stopped by the side wall (x %.2f)" % [wr, b.x])
	# the doorway lets you in, and back out
	var outp: Vector2 = P.out; var inp: Vector2 = P["in"]
	b = Body.new(outp.x, outp.y + 1.0)
	push(D, b, outp, 0.08, 100, R)
	push(D, b, inp, 0.08, 100, R)
	push(D, b, mid, 0.08, 100, R)
	check(Vector2(b.x, b.z).distance_to(mid) < 0.05, "you walk in through the doorway to the room's middle (%.2f, %.2f)" % [b.x, b.z])
	push(D, b, Vector2(mid.x, 20.0), 0.08, 200, R)
	check(Vector2(b.x, b.z).distance_to(Vector2(mid.x, 20.0)) < 0.05, "and back out")
	b = Body.new(outp.x, outp.y + 1.0)
	push(D, b, Vector2(outp.x, inp.y), 0.08, 100, 0.42)
	check(b.z < 15.0, "a monster of radius 0.42 walks in through a 1.2 m doorway too (z %.2f)" % b.z)
	# shots: a 30 m/s shot at dt 0.05 crosses 1.5 m in one step
	check(D.seg_wall(13.0, 11.0, 13.0, 9.5), "a fast shot from inside is stopped by the wall it would hop over")
	check(D.seg_wall(12.0, 9.0, 12.0, 10.5), "and one from outside")
	check(not D.seg_wall(outp.x, outp.y, inp.x, inp.y), "a shot through the doorway flies on")
	check(not D.los(12.0, 8.5, 12.0, 12.5) and D.los(outp.x, outp.y - 0.5, mid.x, mid.y), "no line of sight through a wall, a clear one through the door")
	check(D.is_wall(12.0, 10.15) and not D.wall_raw(12, 10), "a point in the wall is wall; the tile under it is not (wall_raw keeps the tiles)")
	check(absf(D.ceil_at(mid.x, mid.y) - 3.0) < 0.01 and D.ceil_at(5.0, 5.0) > 90.0, "the room has a 3 m ceiling, the street none")
	# furniture is solid where it stands
	var bed: Dictionary = PF.beds[0]
	check(D.collide((bed.at as Vector2).x, (bed.at as Vector2).y, 0.2), "a bed is solid")
	# ------------------------------------------------------------------ 2. the drawn house: thin shell, hinged leaves, doors
	var par := Node3D.new(); par.name = "interiors_test"; g.add_child(par)
	var H: Dictionary = Interiors.shell(par, PF, 0.0, {"wall": Color("#d8cbb0")})
	outp = PF.out; inp = PF["in"]
	var thin_walls := 0
	for mi in (H.node as Node).find_children("*", "MeshInstance3D", true, false):
		if (mi as MeshInstance3D).mesh is BoxMesh:
			var sz: Vector3 = ((mi as MeshInstance3D).mesh as BoxMesh).size
			if sz.y > 2.5 and (absf(sz.x - 0.3) < 0.01 or absf(sz.z - 0.3) < 0.01): thin_walls += 1
	check(thin_walls >= 5, "the shell's walls are drawn 0.3 m thick (%d pieces)" % thin_walls)
	check((H.node as Node).find_children("leaf_hinge*", "", true, false).size() == 1, "a 1.2 m doorway hangs one leaf")
	var P2 := Interiors.plan("test:double", 28.0, 24.0, 9.0, 7.0, "e", {"t": 0.5, "gap": 1.8, "set": "inn"})
	var H2: Dictionary = Interiors.shell(par, P2, 0.0, {"stone": true})
	check((H2.node as Node).find_children("leaf_hinge*", "", true, false).size() == 2, "a 1.8 m doorway hangs two")
	var door: Dictionary = (H.doors as Array)[0]
	var lf: Node3D = (door.leaves as Array)[0].node
	var base: float = (door.leaves as Array)[0].base
	DoorKit.swing(H.doors, [outp + Vector2(0, 0.6)], 0.5)
	check(float(door.open) > 0.99 and absf(lf.rotation.y - base) > 1.0, "the leaf opens for someone walking up outside (%.2f rad)" % (lf.rotation.y - base))
	var in_side: float = lf.rotation.y - base
	DoorKit.swing(H.doors, [outp + Vector2(0, 6.0)], 0.5)
	check(float(door.open) < 0.01 and absf(lf.rotation.y - base) < 0.01, "and shuts once they have gone")
	DoorKit.swing(H.doors, [inp], 0.5)
	check(float(door.open) > 0.99 and signf(lf.rotation.y - base) == -signf(in_side), "from inside it swings the other way, away from them")
	DoorKit.swing(H.doors, [Vector2(-50, -50)], 0.5)
	DoorKit.swing(H.doors, [Vector2(-50, -50), outp + Vector2(0.3, 0.2)], 0.5)
	check(float(door.open) > 0.99, "it opens for a monster as well (anyone near)")
	# ------------------------------------------------------------------ 3. dressing by distance, through Interiors.frame
	DoorKit.swing(H.doors, [Vector2(-50, -50)], 0.5)
	Interiors.add("test", H)
	Interiors.add("test", H2)
	var p = g.player
	var keep := Vector2(p.x, p.z)
	p.x = outp.x; p.z = outp.y + 1.0
	Interiors._t = 0.0
	Interiors.frame(g, 0.5)
	check(H.fur != null and is_instance_valid(H.fur) and (H.fur as Node).get_child_count() >= 2, "the house near you is dressed (%d meshes and a light)" % ((H.fur as Node).get_child_count() if H.fur != null else 0))
	check(float(door.open) > 0.0, "Interiors.frame swings the door for you")
	var lights: Array = (H.fur as Node).find_children("*", "OmniLight3D", true, false) if H.fur != null else []
	check(lights.size() == 1 and (lights[0] as OmniLight3D).distance_fade_enabled, "one warm light, faded with distance")
	p.x = outp.x; p.z = outp.y + 120.0
	Interiors._t = 0.0
	Interiors.frame(g, 0.5)
	check(H.fur == null and H2.fur == null, "walking 120 m off frees the dressing")
	var q0: String = str(Settings.val("quality"))
	Settings.S.quality = "potato"
	var extra: Array = []
	for i in 3:
		var Pi := Interiors.plan("test:pot%d" % i, 10.0 + i * 8.0, 30.0, 6.0, 6.0, "n", {"set": "home"})
		var Hi: Dictionary = Interiors.shell(par, Pi, 0.0, {})
		Interiors.add("test", Hi); extra.append(Hi)
	p.x = 20.0; p.z = 28.0
	Interiors._t = 0.0
	Interiors.frame(g, 0.5)
	var n_d := Interiors.all().filter(func(h): return h.fur != null).size()
	check(n_d == 2, "on Low only the two nearest houses are dressed (%d)" % n_d)
	var pot_meshes: Array = Interiors.all().filter(func(h): return h.fur != null).map(func(h): return (h.fur as Node).get_child_count())
	Settings.S.quality = q0
	Interiors.drop("test")
	check(Interiors.all().is_empty() and H.fur == null, "dropping a settlement's houses undresses them")
	Interiors.add("test", H)
	var fin: Vector2 = (PF["in"] as Vector2)
	p.x = fin.x; p.z = fin.y
	Interiors._t = 0.0
	Interiors.frame(g, 0.5)
	var full_n: int = (H.fur as Node).get_child_count() if H.fur != null else 0
	check(full_n > int(pot_meshes.max() if not pot_meshes.is_empty() else 99), "on High the dressing has more in it than on Low (%d against %s)" % [full_n, pot_meshes])
	check(g.room == "test:home", "standing inside sets the room you're in (%s)" % g.room)
	# its walls hide the street from in here, but never the doorway or a window (HouseKit._occluder)
	var oc: OccluderInstance3D = (H.node as Node).find_children("*", "OccluderInstance3D", true, false)[0]
	check(oc.visible and g.get_viewport().use_occlusion_culling, "inside, its walls hide what is outside")
	var V: PackedVector3Array = (oc.occluder as ArrayOccluder3D).vertices; var I: PackedInt32Array = (oc.occluder as ArrayOccluder3D).indices
	var eye := Vector3(fin.x, float(H.y0) + 1.6, fin.y); var hidden := func(at: Vector3) -> bool:
		for t in range(0, I.size(), 3):
			if Geometry3D.segment_intersects_triangle(eye, at, oc.global_transform * V[I[t]], oc.global_transform * V[I[t + 1]], oc.global_transform * V[I[t + 2]]) != null: return true
		return false
	var Ud: Vector2 = PF.u; var od: Vector2 = (PF.door as Vector2) + (PF.nv as Vector2) * 0.3
	var clear := true
	for k in [-0.45, 0.0, 0.45]:
		for y: float in [0.1, 1.0, 1.9]: clear = clear and not hidden.call(Vector3(od.x + Ud.x * k * float(PF.gap), float(H.y0) + y, od.y + Ud.y * k * float(PF.gap)))
	check(clear, "the doorway stays open to the eye, corner to corner")
	var far := fin - (PF.nv as Vector2) * 30.0
	check(hidden.call(Vector3(far.x, eye.y, far.y)), "the street behind the back wall does not")
	p.x += 200.0; Interiors.frame(g, 0.5)
	check(not oc.visible and not g.get_viewport().use_occlusion_culling, "and out in the street nothing is hidden")
	Interiors.drop("test")
	# ------------------------------------------------------------------ 4. a resident walks home and is in bed at 23:00
	var Rd: Dictionary = Interiors.resident(H, 0, {"key": "test:tess", "name": "Tess"})
	check(str(Rd.key) == "test:tess" and not (Rd.bed as Dictionary).is_empty(), "a resident has a key and a bed")
	var street := Vector2(30.5, 30.5)
	var v := {"x": street.x, "z": street.y, "path": [], "ry": 0.0}
	var hr := 18.5
	var home := false
	var way_ok := true
	var at_2300 := Vector2.INF
	var step_h := 0.02   # game hours per tick
	while hr < 23.5:
		if Interiors.home_time(hr) and not home and (v.path as Array).is_empty():
			var sp: Dictionary = Interiors.night_spot(H, 0, hr)
			var L: Array = Interiors.street_path(D, Vector2(v.x, v.z), PF.out, Rect2i(1, 1, 38, 38), "test")
			L.append_array(Interiors.route(H, sp.at, true).slice(1))
			for w: Vector2 in L.slice(0, L.size() - 4):
				if D.is_wall(w.x, w.y): way_ok = false
			v.path = L; home = true
		elif home and (v.path as Array).is_empty():
			var sp2: Dictionary = Interiors.night_spot(H, 0, hr)
			if Vector2(v.x, v.z).distance_to(sp2.at) > 0.05: v.path = [sp2.at]
		Interiors.walk(v, 0.5, 1.3)
		hr += step_h
		if at_2300 == Vector2.INF and hr >= 23.0: at_2300 = Vector2(v.x, v.z)
	var bed2: Vector2 = (Rd.bed as Dictionary).at
	check(way_ok, "the street path keeps clear of walls and houses")
	check(at_2300.distance_to(bed2) < 0.05 and Interiors.night_spot(H, 0, 23.0).clip == "sleep_bed", "at 23:00 she is in bed (%.2f m off)" % at_2300.distance_to(bed2))
	check(Interiors.night_spot(H, 0, 20.0).clip in ["sit_eat", "sit_chair"], "in the evening she sits at the table")
	# talking to her wakes her
	H.res = [{"key": "test:tess", "name": "Tess", "x": bed2.x, "z": bed2.y, "vis": true, "asleep": true}]
	Interiors.add("test", H)
	p.x = bed2.x + 1.0; p.z = bed2.y
	var T: Array = Interiors.talkers(g)
	check(T.size() == 1 and bool(T[0].extra.asleep), "a resident at home can be talked to, and is known to be asleep")
	Interiors.drop("test")
	# ------------------------------------------------------------------ 5. the wild: a house stamped, an old spot freed
	g.enter_wild()
	await frames(2)
	var W: Wild = g.wild
	var at := Vector2.INF
	for k in range(4, 60):
		var c := Vector2(W.gate.x - 6.0 - k, W.gate.y)
		var free := true
		for j in range(-1, 8):
			for i in range(-1, 9):
				if W.tile_wall(floori(c.x) + i, floori(c.y) + j) or W.in_water(c.x + i, c.y + j): free = false
		if free: at = c; break
	check(at != Vector2.INF, "an open patch of the wild near the gate (%s)" % at)
	if at != Vector2.INF:
		var PW := Interiors.plan("test:wild", floorf(at.x), floorf(at.y), 7.0, 6.0, "s", {"t": 0.3, "rot": 0.3, "set": "bare"})
		for bx in Interiors.boxes(PW): Interiors.add_box(Interiors.wild, Wild.WSIZE, bx)
		Interiors._add_room(PW, true)
		var cw: Vector2 = (PW.rect as Rect2).get_center()
		var nv: Vector2 = PW.nv
		var wall_pt: Vector2 = (PW.door as Vector2) + (PW.u as Vector2) * 2.5   # in the door's wall, beside the doorway
		check(W.is_wall(wall_pt.x, wall_pt.y) and not W.wall_raw(floori(wall_pt.x), floori(wall_pt.y)), "a turned thin wall is solid in the wild")
		b = Body.new(cw.x, cw.y)
		push(W, b, cw + nv * 8.0 + (PW.u as Vector2) * 2.5, 0.08, 200, R)
		check(Vector2(b.x, b.z).distance_to(cw) < 4.0, "it stops you walking out through it (%.2f m from the middle)" % Vector2(b.x, b.z).distance_to(cw))
		b = Body.new((PW.out as Vector2).x, (PW.out as Vector2).y)
		for i in 8: W.move(b, -nv.x * 0.65, -nv.y * 0.65, R)
		check(Vector2(b.x, b.z).distance_to(cw) < 3.0, "a dash goes in through the turned doorway (%.2f m from the middle)" % Vector2(b.x, b.z).distance_to(cw))
		check(W.ceil_at(cw.x, cw.y) < 3.5 and W.ceil_at(at.x - 20.0, at.y) > 90.0, "the wild knows the room's ceiling")
		p.x = cw.x; p.z = cw.y
		check(g.tp.ceil_room(p) < 3.0, "the third-person camera stays under the ceiling (%.2f)" % g.tp.ceil_room(p))
		Interiors._t = 0.0
		Interiors.frame(g, 0.1)
		check(g.room == "test:wild" and g.sky.under_roof, "inside: the room is known and no rain falls on you")
		# an old save's position inside the new wall
		g.enter_town(false)
		await frames(2)
		g.enter_wild(wall_pt)
		check(not g.wild.collide(p.x, p.z, R) and Vector2(p.x, p.z).distance_to(wall_pt) < 4.0, "an old spot inside the wall loads free (%.2f m off)" % Vector2(p.x, p.z).distance_to(wall_pt))
		Interiors.clear_wild()
		check(not g.wild.has_thin() and not g.wild.is_wall(wall_pt.x, wall_pt.y), "clearing the registry leaves the old world")
	p.x = keep.x; p.z = keep.y
	par.queue_free()
	D.free()
	furniture()
	print("INTERIORSTEST OK (0 failed)" if fails == 0 else "INTERIORSTEST FAILED (%d failed)" % fails)
	get_tree().quit()


## 6. every furnished room in the game: no two pieces stand in each other or in a wall, and there is a way round them
## to every bed, seat and work spot. A room is {id, box (the floor), door, L: [[what, box (Interiors.box_of), solid]], to: [[what, at, reach]]}
func furniture() -> void:
	var rooms: Array = []
	var plans: Array = []
	for k in AldmoorMap.HOMES:
		var Hd: Dictionary = AldmoorMap.HOMES[k]
		plans.append(Interiors.plan("home:" + str(k), Hd.r[0], Hd.r[1], Hd.r[2], Hd.r[3], Hd.door, {"set": Hd.set, "beds": int(Hd.beds), "seed": hash("aldmoor:" + str(k)), "t": AldmoorMap.WALL_T}))
	Realms.ensure()
	for D2: Dictionary in [Roads.plans, RealmWorld.plans, Places.plans, YornCity.plans]:
		for k in D2: plans.append_array(D2[k] if D2[k] is Array else [D2[k]])
	plans.append_array(Aldmoor.low_plans)
	for i in 12:   # villages in the wild: every layout at the sizes they come in
		for sz: Array in [[5.7, 5.0], [6.4, 5.4], [7.0, 6.2], [8.0, 6.7], [5.8, 6.7]]: plans.append(Interiors.plan("rst:%d" % i, 0, 0, sz[0], sz[1], "n", {"set": "wild_home", "gap": 1.2}))
	for k in ["home", "inn", "shop", "workshop"]:
		for i in 4: plans.append(Interiors.plan("base:%s%d" % [k, i], 0, 0, 9, 7, "s", {"set": k}))
	for P: Dictionary in plans:
		var L: Array = []; var to: Array = []
		for it: Dictionary in P.items:
			if (it.size as Vector3).y > 0.1 and it.get("y", 0.0) == 0.0 and not str(it.k) in ["banner", "curtain", "canopy"]: L.append([it.k, Interiors.box_of(it.at, (it.size as Vector3).x / 2.0, (it.size as Vector3).z / 2.0, it.ry), it.solid])
		for b in P.beds: to.append(["bed", b.at, 1.5])
		for b in P.seats: to.append(["seat", b.at, 0.9])
		for b in P.work: to.append(["work spot", b.at, 0.3])
		rooms.append({"id": P.id, "key": "%s %.1f %.1f %s" % [P.get("set", ""), P.S, P.DP, (P.items as Array).map(func(q): return [q.k, snappedf(q.a, 0.1), snappedf(q.kk, 0.1)])], "box": P.room, "door": P["in"], "L": L, "to": to})
	for T: Dictionary in [AldmoorMap.SHOPS, AldmoorMap.WORKS]:
		for k in T:
			var h: Array = T[k].r; var t: float = float(T[k].get("t", AldmoorMap.WALL_T))
			var W: Array = Town.WORKS.filter(func(w): return w.key == k)
			var kind: String = Town.ROOMK.get(k, "counter") if W.is_empty() else "counter" if W[0].kind == "wand" else str(W[0].kind)
			var ks: Array = [0.0] if W.is_empty() else W[0].at
			var P := WorkRooms.plan(h[0], h[1], h[2], h[3], T[k].door, t)
			var L: Array = []; var to: Array = []
			for it: Dictionary in WorkRooms.furnishing(P, kind, ks, k):
				if (it.size as Vector3).y > 0.1: L.append([it.k, Interiors.box_of(WorkRooms.pos(P, it.a, it.kk), (it.size as Vector3).x / 2.0, (it.size as Vector3).z / 2.0, float(P.ry) + float(it.get("turn", 0.0))), it.solid])
			for a in ks: to.append(["you", WorkRooms.pos(P, a, 0.0), 0.3]); L.append(["the keeper", Interiors.box_of(WorkRooms.pos(P, a, float(int(P.rows) - 1)), 0.2, 0.2), false])
			if k == "wsmith": L.append_array([["Wren's cot", Interiors.box_of(AldmoorMap.WREN_COT, 0.45, 1.0), true], ["screen", Interiors.box_of(AldmoorMap.WREN_SCREEN, 0.04, 1.0), true]]); to.append(["Wren's way in", AldmoorMap.WREN_COT + Vector2(0, 1.6), 0.3])
			if k == "wshop": L.append(["the magic anvil", Interiors.box_of(WorkRooms.pos(P, 3.0, 2.0), 0.5, 0.5), true]); to.append(["the anvil's spot", WorkRooms.pos(P, 3.0, 1.0), 0.3])
			var rr: Rect2 = P.room
			rooms.append({"id": k, "key": k, "box": Interiors.box_of(rr.get_center(), rr.size.x / 2.0, rr.size.y / 2.0), "door": WorkRooms.pos(P, 0.0, -0.2), "L": L, "to": to})
	for tier in range(1, Aldmoor.TIERS.size()):
		var hr := AldmoorMap.house_rect(tier)
		var W := hr.size.x - 2.0; var Dd := hr.size.y - 2.0
		for bought: Array in [[], ["chest", "forge", "garden", "fire", "shelf", "rack", "plant"], ["fire", "garden", "rack"], ["garden", "forge", "shelf", "rack"]]:
			var f := {}
			for k in bought: f[k] = Aldmoor.CH_MAX[tier] if k == "chest" else 1
			var L: Array = []; var to: Array = []
			for it: Dictionary in Aldmoor.house_plan(W, Dd, tier, f):
				if (it.size as Vector3).y > 0.1: L.append([it.k, Interiors.box_of(it.at, (it.size as Vector3).x / 2.0, (it.size as Vector3).z / 2.0, int(it.q) * PI / 2.0), (it.size as Vector3).y > 0.35])
				if it.has("st"): to.append([it.st[1], it.spot, 0.7])
			rooms.append({"id": "your house %d %s" % [tier, bought], "key": "your house %d %s" % [tier, bought], "box": Interiors.box_of(Vector2(W, Dd) / 2.0, W / 2.0, Dd / 2.0), "door": Vector2(W / 2.0, Dd - 0.4), "L": L, "to": to})
	var clash: Array = []; var out: Array = []; var lost: Array = []; var seen := {}
	for Rm: Dictionary in rooms:
		var L: Array = Rm.L
		for i in L.size():
			for c: Vector2 in corners(L[i][1], 0.03):
				if not Interiors.hit_point(Rm.box, c.x, c.y, 0.0): out.append("%s: %s" % [Rm.id, L[i][0]]); break
			for j in i:
				if overlap(L[i][1], L[j][1], 0.02): clash.append("%s: %s in %s" % [Rm.id, L[i][0], L[j][0]])
		if seen.has(Rm.key): continue
		seen[Rm.key] = true
		lost.append_array(unreached(Rm))
	check(overlap(Interiors.box_of(Vector2.ZERO, 1.0, 0.5, 0.7), Interiors.box_of(Vector2(0.9, 0.0), 0.5, 0.5), 0.02) and rooms.size() > 200 and clash.is_empty(), "no two pieces of furniture stand in each other (%d rooms, %d layouts; %s)" % [rooms.size(), seen.size(), clash.slice(0, 8)])
	check(out.is_empty(), "nor in a wall (%s)" % [out.slice(0, 8)])
	check(lost.is_empty(), "there is a way from the door to every bed, seat, work spot and station (%s)" % [lost.slice(0, 40)])
	# a room is merged once, not at every arrival in Aldmoor
	var M: Array = [0.0, 0.0, 1.0].map(func(x):
		var n := Node3D.new(); HomeKit.furnish(n, [{"k": "bed", "size": Vector3(1.0, 0.55, 2.0), "xf": Transform3D(Basis(), Vector3(x, 0, 0))}], {"seed": 7})
		var ms: Array = n.find_children("fur_*", "MeshInstance3D", false, false).map(func(c): return c.mesh); n.free(); return ms)
	check(not M[0].is_empty() and M[0] == M[1] and M[0] != M[2], "the same room again is the same meshes, another room its own")


func corners(b: PackedFloat32Array, inset: float) -> Array:
	var u := Vector2(b[4], b[5]); var v := Vector2(-b[5], b[4])
	var o: Array = []
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]: o.append(Vector2(b[0], b[1]) + u * sx * maxf(0.0, b[2] - inset) + v * sz * maxf(0.0, b[3] - inset))
	return o


## do two turned boxes share more than `tol` of ground? (separating axes)
func overlap(a: PackedFloat32Array, b: PackedFloat32Array, tol: float) -> bool:
	var A := corners(a, 0.0); var B := corners(b, 0.0)
	for ax: Vector2 in [Vector2(a[4], a[5]), Vector2(-a[5], a[4]), Vector2(b[4], b[5]), Vector2(-b[5], b[4])]:
		var pa := A.map(func(p): return ax.dot(p)); var pb := B.map(func(p): return ax.dot(p))
		if minf(pa.max(), pb.max()) - maxf(pa.min(), pb.min()) < tol: return false
	return true


## what you can't get to in a room, walking from its door with your own width (a 10 cm grid)
func unreached(Rm: Dictionary) -> Array:
	var st := 0.1
	var free := func(c: Vector2i) -> bool:
		var q: Vector2 = Rm.door + Vector2(c) * st
		if not Interiors.hit_point(Rm.box, q.x, q.y, -0.28): return false
		for e: Array in Rm.L:
			if e[2] and Interiors.hit_circle(e[1], q.x, q.y, 0.28): return false
		return true
	var been := {Vector2i.ZERO: true}; var Q: Array = [Vector2i.ZERO]
	while not Q.is_empty():
		var c: Vector2i = Q.pop_back()
		for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			if not been.has(c + d):
				been[c + d] = free.call(c + d)
				if been[c + d]: Q.append(c + d)
	var bad: Array = []
	for t: Array in Rm.to:
		var ok := false
		for c in been:
			if been[c] and (Rm.door + Vector2(c) * st).distance_to(t[1]) <= maxf(t[2], st): ok = true; break
		if not ok: bad.append("%s: %s" % [Rm.id, t[0]])
	return bad
