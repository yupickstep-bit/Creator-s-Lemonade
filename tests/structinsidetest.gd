extends Node
## Walk-in ruins and landmarks (task 59, package E, scripts/structs.gd). Every kind of place with a ground room, at
## several turns and in every condition, on a flat grid holding its solid tiles and thin walls: the doorway lets you in
## and the stair spot is reachable; the room's walls stop you, a dash and a shot on every side but the door's; the spot
## you come out at lies in the room, clear. Every village house (all village kinds, many seeds, every condition) has a
## doorway you can walk through. Then one place in the wild: walk onto the stair to go in, climb out into the room.
## Run: -- --structinsidetest
var g
var fails := 0
const GN := 180
const C0 := 90


class Body:
	var x := 0.0
	var z := 0.0
	func _init(ax: float, az: float) -> void: x = ax; z = az


func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok: fails += 1


func frames(n: int) -> void:
	for i in n: await get_tree().process_frame


func push(dun: Dungeon, b: Body, to: Vector2, st: float, n: int, r: float) -> void:
	for i in n:
		var d := Vector2(to.x - b.x, to.y - b.z)
		if d.length() < 0.01: return
		var s := d.limit_length(st)
		dun.move(b, s.x, s.y, r)


## a flat grid holding one place as _stamp lays it down: its solid tiles (not by the way in) and its thin boxes
func ground(p: Dictionary, K: Structs.Kit) -> Dungeon:
	var D := Dungeon.new()
	D.N = GN
	D.map.resize(GN * GN); D.map.fill(0)
	var TT: Dictionary = Structs.T[p.t]
	var dw := Structs.world_of(p, Structs.door_at(p)) if Structs.has_way(TT) else Vector2(INF, INF)
	var ew := Structs.world_of(p, Structs.entry_at(p)) if Structs.has_way(TT) else Vector2(INF, INF)
	for c in K.solid:
		var w := Structs.world_of(p, Vector2(c.x + 0.5, c.y + 0.5))
		var cx := floori(w.x); var cz := floori(w.y)
		if dw.x != INF and (Vector2(cx + 0.5 - dw.x, cz + 0.5 - dw.y).length() < 1.6 or Vector2(cx + 0.5 - ew.x, cz + 0.5 - ew.y).length() < 1.6): continue
		if cx >= 0 and cz >= 0 and cx < GN and cz < GN: D.map[cz * GN + cx] = 1
	for b: PackedFloat32Array in Structs.boxes_of(p, K): Interiors.add_box(D.thin, GN, b)
	return D


## can a body of radius r walk from a to within `near` of b? (a search over a 0.2 m lattice in the box round both)
func reach(D: Dungeon, a: Vector2, b: Vector2, r: float, near := 0.35, m := 4.0) -> bool:
	var st := 0.2
	var x0 := minf(a.x, b.x) - m; var z0 := minf(a.y, b.y) - m
	var nx := ceili((absf(a.x - b.x) + 2.0 * m) / st) + 1; var nz := ceili((absf(a.y - b.y) + 2.0 * m) / st) + 1
	var seen := PackedByteArray(); seen.resize(nx * nz)
	var q: Array[Vector2i] = []
	var s0 := Vector2i(roundi((a.x - x0) / st), roundi((a.y - z0) / st))
	# start from the free lattice point nearest a
	var best := Vector2i(-1, -1); var bd := 9.0
	for dj in range(-3, 4):
		for di in range(-3, 4):
			var c := s0 + Vector2i(di, dj)
			var w := Vector2(x0 + c.x * st, z0 + c.y * st)
			if not D.collide(w.x, w.y, r) and w.distance_to(a) < bd: bd = w.distance_to(a); best = c
	if best.x < 0: return false
	q.append(best); seen[best.y * nx + best.x] = 1
	var h := 0
	while h < q.size():
		var c: Vector2i = q[h]; h += 1
		var w := Vector2(x0 + c.x * st, z0 + c.y * st)
		if w.distance_to(b) < near: return true
		for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n := c + d
			if n.x < 0 or n.y < 0 or n.x >= nx or n.y >= nz or seen[n.y * nx + n.x] == 1: continue
			seen[n.y * nx + n.x] = 1
			var wn := Vector2(x0 + n.x * st, z0 + n.y * st)
			if not D.collide(wn.x, wn.y, r): q.append(n)
	return false


## the room a place's stair stands in (its own frame), else its first room
func room_of(p: Dictionary, K: Structs.Kit) -> PackedFloat32Array:
	var s := Structs.stair_at(p)
	for R: Dictionary in K.rooms:
		if s != Vector2.INF and Interiors.hit_point(R.box, s.x, s.y, 0.0): return R.box
	return (K.rooms[0] as Dictionary).box if not K.rooms.is_empty() else PackedFloat32Array()


## the free spot nearest the middle of a room (furniture may stand on the middle)
func free_mid(D: Dungeon, wb: PackedFloat32Array, r: float) -> Vector2:
	var c := Vector2(wb[0], wb[1])
	for k in 40:
		var a := k * 2.4; var d := k * 0.08
		var w := c + Vector2(cos(a), sin(a)) * d
		if not D.collide(w.x, w.y, r): return w
	return c


func _ready() -> void:
	g = get_parent()
	await get_tree().process_frame
	Saves.delete_slot(4)
	g.new_game(4)
	g.talk_ui.no_intros = true
	await frames(3)
	var R := Player.RADIUS
	# ------------------------------------------------------------------ 1. every kind with a ground room
	var kinds: Dictionary = {}
	for t in Structs.T:
		var rk := Structs.room_kind({"t": t})
		if rk != "": kinds[t] = rk
	check(kinds.size() >= 20, "%d kinds of place have a room you walk into" % kinds.size())
	var by_kind: Dictionary = {}
	for t in kinds: by_kind[kinds[t]] = true
	for k in ["tower", "keep", "barracks", "hall", "tree", "grave", "vault", "leg_seafort", "leg_observ", "leg_grave", "leg_colossus"]:
		check(by_kind.has(k), "a %s room" % k)
	var bad_door: Array = []; var bad_stair: Array = []; var bad_wall: Array = []; var bad_shot: Array = []; var bad_dash: Array = []; var bad_exit: Array = []
	var cases := 0
	for t in kinds:
		var TT: Dictionary = Structs.T[t]
		var conds: Array = TT.cond
		# the best-kept condition for the walls test (ruins have holes)
		var best_c: String = conds[0]
		for c: String in conds:
			if float(Structs.COND[c].dmg) < float(Structs.COND[best_c].dmg): best_c = c
		for ci in conds.size():
			for rot: float in [0.0, 0.7, PI / 2.0, 2.4, PI, -1.1]:
				var p := {"id": "si%d" % cases, "t": t, "x": C0 - 1, "z": C0 - 1, "land": "plains", "seed": 4242 + ci * 31, "cond": conds[ci], "name": "", "nf": 2, "rot": rot}
				if TT.has("leg"): p.leg = true
				cases += 1
				var K := Structs.Kit.new(p, true)
				var D := ground(p, K)
				var lb := room_of(p, K)
				var tag := "%s/%s/%.1f" % [t, conds[ci], rot]
				if lb.is_empty(): bad_door.append(tag + " (no room)"); continue
				var wb := Structs.wbox(p, lb)
				var mid := free_mid(D, wb, R)
				var ent := Structs.world_of(p, Structs.entry_at(p))
				if not reach(D, ent, mid, R, 0.5): bad_door.append(tag)
				var sw := Structs.world_of(p, Structs.stair_at(p))
				if Structs.has_way(TT) and not reach(D, ent, sw, R, Structs.sn("way_r", 0.7) - 0.05): bad_stair.append(tag)
				if Structs.has_way(TT):
					var ex := Structs.world_of(p, Structs.exit_at(p))
					if not Interiors.hit_point(wb, ex.x, ex.y, 0.0) or D.collide(ex.x, ex.y, R) or not reach(D, ex, ent, R, 0.5): bad_exit.append(tag)
				if conds[ci] != best_c or not (rot in [0.0, 2.4, -1.1]): continue
				# the walls: straight out from the middle along the room's own axes, all but the door's side
				var u := Vector2(wb[4], wb[5]); var v := Vector2(-wb[5], wb[4])
				var de := ent - Vector2(wb[0], wb[1])
				var round_room: bool = kinds[t] in ["tower", "tree", "leg_observ"]
				for ax: Array in [[u, wb[2]], [-u, wb[2]], [v, wb[3]], [-v, wb[3]]]:
					var dv: Vector2 = ax[0]; var ha: float = ax[1]
					if de.normalized().dot(dv) > 0.5: continue
					var lim: float = ha / 0.7 + 0.35 if round_room else ha + 0.35
					var far: Vector2 = mid + dv * (lim + 4.0)
					var b := Body.new(mid.x, mid.y)
					push(D, b, far, 0.08, ceili((lim + 4.0) / 0.08) + 20, R)
					var gone: float = (Vector2(b.x, b.z) - Vector2(wb[0], wb[1])).dot(dv)
					if gone > lim: bad_wall.append("%s %s" % [tag, str(dv.snapped(Vector2(0.01, 0.01)))])
					if not D.seg_wall(mid.x, mid.y, far.x, far.y): bad_shot.append(tag)
					for i in 14: D.move(b, dv.x * 0.65, dv.y * 0.65, R)
					if (Vector2(b.x, b.z) - Vector2(wb[0], wb[1])).dot(dv) > lim: bad_dash.append(tag)
	check(bad_door.is_empty(), "the doorway lets you into the room, every kind, condition and turn (%d cases) %s" % [cases, str(bad_door.slice(0, 6))])
	check(bad_stair.is_empty(), "and on to the stair spot %s" % str(bad_stair.slice(0, 6)))
	check(bad_wall.is_empty(), "the room's walls stop you on every side but the door's %s" % str(bad_wall.slice(0, 6)))
	check(bad_dash.is_empty(), "and a dash at 0.65 m a step %s" % str(bad_dash.slice(0, 6)))
	check(bad_shot.is_empty(), "and a shot %s" % str(bad_shot.slice(0, 6)))
	check(bad_exit.is_empty(), "climbing back out puts you in the room, clear, with the way out open %s" % str(bad_exit.slice(0, 6)))
	# ------------------------------------------------------------------ 2. every village house has a door
	var houses := 0; var no_door: Array = []
	for t in Structs.T:
		if str(Structs.T[t].kit) != "village": continue
		for c: String in Structs.T[t].cond:
			for sd in 6:
				var p := {"id": "sv%d" % houses, "t": t, "x": C0 - 1, "z": C0 - 1, "land": "plains", "seed": 900 + sd * 77, "cond": c, "name": "", "nf": 0, "rot": sd * 1.3}
				var K := Structs.Kit.new(p, true)
				var D := ground(p, K)
				var hs: Array = K.homes.filter(func(h): return h.has("P"))
				if hs.size() != K.rooms.size(): no_door.append("%s/%s/%d: %d houses, %d rooms" % [t, c, sd, hs.size(), K.rooms.size()])
				for h: Dictionary in hs:
					houses += 1
					var P: Dictionary = h.P
					if float(P.gap) < 1.0 or not reach(D, P.out, P["in"], R, 0.4): no_door.append("%s/%s/%d %s" % [t, c, sd, P.id])
	check(houses >= 100 and no_door.is_empty(), "every village house has a doorway you walk in by (%d houses) %s" % [houses, str(no_door.slice(0, 6))])
	# ------------------------------------------------------------------ 3. one in the wild
	var S: Structs = g.structs
	var pl = g.player
	var L: Array = Structs.list.filter(func(q): return Structs.room_kind(q) != "" and Structs.T[q.t].has("in") and not Structs.T[q.t].has("locked") and not q.has("leg"))
	check(not L.is_empty(), "the world has such places (%d)" % L.size())
	if not L.is_empty():
		var P: Dictionary = L[0]
		g.enter_wild()
		await frames(3)
		var ex := Structs.world_of(P, Structs.exit_at(P))
		var sw := Structs.world_of(P, Structs.stair_at(P))
		pl.x = ex.x; pl.z = ex.y
		S.stream_t = 0.0
		for i in 30:   # (one big thing a frame: Game.turn)
			await frames(1)
			if S.built.has(P.id): break
		check(S.built.has(P.id) and not g.in_cave, "standing by the stair of %s (%s) does not take you in" % [P.name, P.t])
		var K := Structs.Kit.new(P, true)
		var wb := Structs.wbox(P, room_of(P, K))
		var bad := 0
		for b: PackedFloat32Array in Structs.boxes_of(P, K):
			if not g.wild.is_wall(b[0], b[1]): bad += 1
		check(bad == 0 and g.wild.has_thin(), "its thin walls are in the wild")
		var away := sw + (ex - sw).normalized() * 2.6
		pl.x = away.x; pl.z = away.y
		await frames(3)
		pl.x = sw.x; pl.z = sw.y
		await frames(3)
		check(g.in_cave and g.cave.get("st", "") == P.id, "walking onto the stair takes you in")
		while g.in_cave and int(g.cave.fl) > 0: S.back(); await frames(2)
		if g.in_cave: S.back()
		await frames(4)
		check(g.in_wild and not g.in_cave and Interiors.hit_point(wb, pl.x, pl.z, 0.0), "climbing out puts you in its room (%.1f, %.1f)" % [pl.x, pl.z])
		check(not g.wild.collide(pl.x, pl.z, R), "clear of its walls and furniture")
		await frames(3)
		check(not g.in_cave, "and you do not fall straight back in")
	print("STRUCTINSIDETEST %s (%d failed)" % ["OK" if fails == 0 else "FAILED", fails])
	get_tree().quit(1 if fails > 0 else 0)
