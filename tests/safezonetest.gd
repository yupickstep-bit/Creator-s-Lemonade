extends Node
## The quiet ground round every settlement (scripts/safe_zone.gd, data/safe_zone.json): Aldmoor's walls, Lower
## Aldmoor and the West Gate, the five kingdom towns and their markets, the road towns, the lived-in villages and the
## coach posts are all known; the wild's own monsters never appear within the pad (200 forced rolls beside one of
## each kind); 60 m out they still do; a new gate won't open there; a wagon's ambush waits for the open road; a quest
## target set down too near is moved out; a broken gate's monsters may still come near. Run: -- --safezonetest
var g
var fails := 0

func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok: fails += 1


func frames(n: int) -> void:
	for i in n: await get_tree().process_frame


func clear_foes() -> void:
	for e in g.enemies.duplicate():
		g.enemies.erase(e); e.queue_free()


## metres from a point to a zone's bounds, worked out here (not by SafeZone)
func edge_d(Z: Dictionary, x: float, z: float) -> float:
	var rc: Rect2 = Z.rect
	var cx := clampf(x, rc.position.x, rc.end.x); var cz := clampf(z, rc.position.y, rc.end.y)
	return Vector2(x - cx, z - cz).length() - float(Z.r)


## where to stand beside a zone so the wild's spawn ring (22-34 m round you) crosses its quiet ground: `off` metres
## past the pad, on the first side where the wild spawns monsters at all
func stands(Z: Dictionary, off: float) -> Array:
	var rc: Rect2 = Z.rect; var c := rc.get_center(); var r := float(Z.r) + SafeZone.pad() + off
	return [Vector2(rc.end.x + r, c.y), Vector2(c.x, rc.end.y + r), Vector2(rc.position.x - r, c.y), Vector2(c.x, rc.position.y - r)]


func can_spawn_from(at: Vector2) -> bool:
	return not g.realm_world.safe(at.x, at.y) and not Aldmoor.in_ward(g, at.x, at.y) and at.distance_to(g.wild.gate) > 31.0 and Wild.land_at(at.x, at.y) != "sea"


## n forced spawn rolls of the wild's own spawner from `at`: [how many monsters came, how many inside the pad, nearest]
func rolls(Z: Dictionary, at: Vector2, n: int) -> Array:
	var p = g.player
	p.x = at.x; p.z = at.y
	var came := 0; var bad := 0; var nearest := INF
	for i in n:
		g.wild_spawn_t = 0.0
		g.wild_tick(0.001)
		for e in g.enemies:
			if not e.has_meta("wild"): continue
			came += 1
			var d := edge_d(Z, e.x, e.z)
			nearest = minf(nearest, d)
			if d < SafeZone.pad() - 0.75 or SafeZone.near(g, e.x, e.z, -0.75): bad += 1   # (a body set down against a wall may be eased a step aside: Dungeon.free_spot)
		clear_foes()
		if i % 25 == 24: await get_tree().process_frame
	return [came, bad, nearest]


func _ready() -> void:
	g = get_parent()
	await get_tree().process_frame
	Saves.delete_slot(5)
	g.new_game(5)
	await frames(2)
	g.enter_wild()
	await frames(5)
	var p = g.player
	p.hp = 1e9; p.inv = 1e9
	var pad := SafeZone.pad()
	check(is_equal_approx(pad, 25.0) and SafeZone.data().get("on", false), "the quiet ground is 25 m wide, from data/safe_zone.json (%.0f)" % pad)
	# ---- 1. every kind of settlement is known
	var ZS: Array = SafeZone.zones(g)
	var by := {}
	for Z in ZS:
		if not by.has(Z.kind): by[Z.kind] = []
		by[Z.kind].append(Z)
	var kings: int = Realms.K.keys().filter(func(id): return not Realms.K[id].get("home", false)).size()
	check(by.get("aldmoor", []).size() == 1 and by.get("lower", []).size() == 1, "Aldmoor's walls, and Lower Aldmoor with the West Gate")
	check(by.get("kingdom", []).size() == kings and kings == 5, "the five kingdom towns (%d)" % by.get("kingdom", []).size())
	check(by.get("town", []).size() == Realms.towns.size() and Realms.towns.size() >= 10, "every road town (%d)" % by.get("town", []).size())
	check(by.get("village", []).size() >= 10, "the lived-in villages of the world plan (%d)" % by.get("village", []).size())
	check(by.get("post", []).size() == g.transport._posts().size() and by.get("post", []).size() >= 5, "every coach post (%d)" % by.get("post", []).size())
	check(not ZS.any(func(z): return str(z.id).begins_with("camp")), "war camps are not settlements (the owner left them out)")
	# its bounds hold what stands there
	var gate: Vector2 = g.wild.gate
	var LA := Aldmoor.low_at(g)
	var low_in := true
	for h in Aldmoor.LOW_HOUSES:
		if not SafeZone.near(g, LA.x + h[0] + h[2] * 0.5, LA.y + h[1] + h[3] * 0.5, -pad + 0.1): low_in = false
	check(low_in and SafeZone.near(g, gate.x - 2.0, gate.y), "every Lower Aldmoor house and the West Gate lie inside its bounds")
	var K0: Dictionary = Realms.K[Realms.K.keys().filter(func(id): return not Realms.K[id].get("home", false))[0]]
	check(SafeZone.near(g, K0.x, K0.z + 22 + 20) and SafeZone.near(g, K0.x + 12, K0.z + 31 + 24) and not SafeZone.near(g, K0.x, K0.z + 31 + 27),
		"a kingdom: its walls, the market row outside the south gate, and 25 m past the last stall")
	var T0: Dictionary = Realms.towns[0]
	check(SafeZone.near(g, T0.x, T0.z) and SafeZone.near(g, T0.x + 18 + 24, T0.z) and not SafeZone.near(g, T0.x + 18 + 26, T0.z) and not SafeZone.near(g, T0.x - 14 - 26, T0.z),
		"a road town: 24 m past its last house is quiet, 26 m is not")
	var V0: Dictionary = by.village[0]
	var vc: Vector2 = (V0.rect as Rect2).position
	check(SafeZone.near(g, vc.x + float(V0.r) + 24.0, vc.y) and SafeZone.dist(g, vc.x + float(V0.r) + 60.0, vc.y) > pad, "a village (%s): quiet for 25 m past its last house, not at 60 m" % V0.id)
	# ---- 2. the wild's own spawner: 200 forced rolls beside one of each kind, none lands on the quiet ground
	for kind in ["aldmoor", "lower", "kingdom", "town", "village", "post"]:
		var Z: Dictionary = by[kind][0]
		if kind == "post": Z = by.post[by.post.size() - 1]
		var res: Array = [0, 0, INF]; var stood := Vector2.INF
		for at in stands(Z, 6.0):
			if not can_spawn_from(at): continue
			res = await rolls(Z, at, 200)
			stood = at
			if int(res[0]) >= 20: break
		check(int(res[0]) >= 20 and int(res[1]) == 0, "%s (%s): 200 spawn rolls from 6 m outside its quiet ground: %d monsters came, %d inside the 25 m (nearest %.1f m from the last house)" % [kind, Z.id, res[0], res[1], res[2]])
	# ---- 3. 60 m out the wild is as wild as ever
	var ZT: Dictionary = by.town[0]
	var far_at := Vector2.INF
	for at in stands(ZT, 60.0):
		if can_spawn_from(at) and not SafeZone.near(g, at.x, at.y, 40.0): far_at = at; break
	var fr: Array = await rolls(ZT, far_at, 60)
	check(far_at != Vector2.INF and int(fr[0]) >= 20 and float(fr[2]) > pad + 20.0, "60 m out from a town monsters still come (%d in 60 rolls, nearest %.0f m from the last house)" % [fr[0], fr[2]])
	# ---- 4. the same spot with the zone switched off does get monsters (so the test above is not empty)
	SafeZone.data().on = false
	var off_at := Vector2.INF
	for at in stands(ZT, 6.0):
		if can_spawn_from(at): off_at = at; break
	p.x = off_at.x; p.z = off_at.y
	var inside := 0
	for i in 200:
		g.wild_spawn_t = 0.0; g.wild_tick(0.001)
		for e in g.enemies:
			if e.has_meta("wild") and edge_d(ZT, e.x, e.z) < pad - 1.0: inside += 1
		clear_foes()
	SafeZone.data().on = true
	check(inside > 0, "with the zone switched off, monsters did appear there (%d in 200 rolls): the zone is what keeps them out" % inside)
	# ---- 5. a new gate won't open on quiet ground
	var SP: Dictionary = g.gates.R.get("spawn", {})
	var ground: Array = SP.get("ground", [0, 4, 5]).map(func(v): return int(v))
	var in_ok := 0; var out_ok := 0; var tried_in := 0
	var S0: Dictionary = g.gates.S()
	var keep: Array = S0.list.duplicate(); S0.list = []   # (no other gate in the way)
	for i in 400:
		var a := randf() * TAU
		var q_in := Vector2(T0.x + 2.0, T0.z) + Vector2(cos(a), sin(a)) * (18.0 + randf() * 20.0)
		if SafeZone.near(g, q_in.x, q_in.y):
			tried_in += 1
			if g.gates.spot_ok(floorf(q_in.x) + 0.5, floorf(q_in.y) + 0.5, ground, SP): in_ok += 1
		var q_out := Vector2(T0.x + 2.0, T0.z) + Vector2(cos(a), sin(a)) * (110.0 + randf() * 30.0)
		if not SafeZone.near(g, q_out.x, q_out.y) and g.gates.spot_ok(floorf(q_out.x) + 0.5, floorf(q_out.y) + 0.5, ground, SP): out_ok += 1
	S0.list = keep
	check(tried_in > 100 and in_ok == 0 and out_ok > 0, "no gate opens on a town's quiet ground (%d spots tried, %d allowed); further out they do (%d)" % [tried_in, in_ok, out_ok])
	# ---- 6. a wagon's ambush waits until it is out on the open road
	clear_foes()
	var road_in := Vector2(T0.x, T0.z + 8.0)
	var w := {"node": g.roads.wagon_mesh("#d8b040"), "x": road_in.x, "z": road_in.y, "hp": 400.0, "max": 400.0, "org": "aldmoor", "dst": Realms.K.keys()[1], "hd": 0.0, "vis": {},
		"amb": true, "ambd": false, "done": false, "flash": 0.0, "id": "wgtest", "guards": []}
	p.x = w.x + 5.0; p.z = w.z
	g.roads._wagon_step(w, 0.0)
	check(not w.ambd and not g.enemies.any(func(e): return e.get_meta("wgt", "") == "wgtest"), "a wagon in a town is not ambushed there")
	var open_at := Vector2.INF
	for at in stands(ZT, 30.0):
		if not g.wild.is_wall(at.x, at.y) and not g.wild.in_water(at.x, at.y) and not SafeZone.near(g, at.x, at.y, 14.0): open_at = at; break
	w.x = open_at.x; w.z = open_at.y; p.x = w.x + 5.0; p.z = w.z
	g.roads._wagon_step(w, 0.0)
	var amb: Array = g.enemies.filter(func(e): return e.get_meta("wgt", "") == "wgtest")
	check(w.ambd and not amb.is_empty() and not amb.any(func(e): return SafeZone.near(g, e.x, e.z, -0.75)), "out on the open road it is (%d attackers, none on quiet ground)" % amb.size())
	w.node.queue_free(); clear_foes()
	# ---- 7. a target set down too near is moved out, not lost
	var moved := SafeZone.out(g, Vector2(T0.x + 20.0, T0.z + 3.0))
	check(not SafeZone.near(g, moved.x, moved.y) and edge_d(ZT, moved.x, moved.y) < pad + 3.0 and SafeZone.out(g, far_at) == far_at,
		"a spot inside is moved just past the edge (%.1f m from the last house); a clear spot stays where it is" % edge_d(ZT, moved.x, moved.y))
	# ---- 8. a broken gate's monsters are the exception
	p.x = T0.x + 18.0 + 12.0; p.z = T0.z
	var Q: Dictionary = g.gates.debug_spawn("E", "rootwarren", {})
	Q.x = T0.x + 18.0 + 10.0; Q.z = T0.z   # 10 m past the last house: well inside the quiet ground
	g.gates.break_gate(Q)
	var BK: Dictionary = g.gates.R.get("break", {})
	for i in 30: g.gates._break_spawn(Q, BK)
	var loose: Array = g.enemies.filter(func(e): return str(e.get_meta("gbreak", "")) == str(Q.id))
	check(not loose.is_empty() and loose.any(func(e): return SafeZone.near(g, e.x, e.z)), "a broken gate's monsters still come near a town (%d out, %d on quiet ground)" % [loose.size(), loose.filter(func(e): return SafeZone.near(g, e.x, e.z)).size()])
	# ---- 9. peaceful animals are not asked
	check(not FileAccess.get_file_as_string("res://scripts/fauna.gd").contains("SafeZone"), "harmless wildlife is unaffected")
	print("SAFEZONETEST OK (%d failed)" % fails)
	get_tree().quit()
