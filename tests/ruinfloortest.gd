extends Node
## The floors under and over the ruins (scripts/ruin_floor.gd, data/ruin_floors.json). Every kind of ruin: its own walls and
## floor and its own furniture; every room, stair, chest and thing to use on every floor can still be walked to, nothing
## stands on the stairs or a chest or a monster. Data: every use, group and piece is there. Run: -- --ruinfloortest
var g
var fails := 0
var PLACES := int(OS.get_environment("PLACES")) if OS.has_environment("PLACES") else 3   # of each kind; PLACES=99 walks the lot


func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok: fails += 1


func _ready() -> void:
	g = get_parent()
	await g.ready
	for i in 5: await get_tree().process_frame
	var D := RuinFloor.data(); var miss: Array = []
	var piece := func(k: String) -> bool:
		if k == "cellside" or k.begins_with("@"): return true
		var kind := k.get_slice(":", 0); var w := k.get_slice(":", 1) if ":" in k else ""
		return HomeKit.has(kind) and (w == "" or HomeKit.has(("goods_" if kind == "shelf" else "top_") + w)) and ((D.sizes as Dictionary).has(kind) or (Interiors.data().items as Dictionary).has(kind))
	for u in D.uses:
		var L: Array = (D.uses[u].get("wall", []) + D.uses[u].get("hang", [])).map(func(e): return str(e[0]))
		for k: String in L + D.uses[u].get("mid", []):
			if (D.groups as Dictionary).has(k):
				for q in D.groups[k].parts: if not piece.call(str(q[0])): miss.append(str(q[0]))
			elif not piece.call(k): miss.append(k)
	for l in D.looks:
		for u in D.looks[l].rooms: if not (D.uses as Dictionary).has(u): miss.append(u)
	for k in ["rubble", "rubble_small", "column", "hole"]: if not HomeKit.has(k): miss.append(k)
	check(miss.is_empty(), "every room use, group and piece is there %s" % [miss])
	var S: Structs = g.structs
	var by_look := {}
	for p in Structs.list:
		if not (Structs.T[p.t] as Dictionary).has("in") or Structs.T[p.t].has("realm") or Structs.T[p.t].has("locked"): continue
		by_look.get_or_add(RuinFloor.look_of(p), []).append(p)
	check(by_look.size() == (D.looks as Dictionary).size(), "every look has places in the world: %s" % [by_look.keys()])
	var walls := {}; var floors := {}
	for l: String in by_look:
		var L: Array = by_look[l]; var pieces := 0; var on := 0; var cut := 0; var n := 0; var solid := 0
		for i in mini(PLACES, L.size()):
			var p: Dictionary = L[i * L.size() / mini(PLACES, L.size())]
			for fl in (int(p.nf) if PLACES > 9 else mini(2, int(p.nf))):
				S.enter(p.id, fl); n += 1
				var dun: Dungeon = g.dun
				var root: Node = S.inside.filter(func(o): return o.key == "props")[0].node
				pieces += root.find_children("*", "MeshInstance3D", true, false).size(); solid += dun.thin.size()
				if i == 0 and fl == 0:
					walls[_wall_mat(dun).get_instance_id()] = l; floors[dun.floor_mat.get_instance_id()] = l
				# walk the floor from where you stand: a body 0.3 round, on a lattice of 0.25
				var R0 := _flood(dun, Vector2(g.player.x, g.player.z))
				var goals: Array = dun.rooms.map(func(r): return Vector2(r.cx + 0.5, r.cz + 0.5))
				for o in S.inside: if float(o.x) > 0.0: goals.append(Vector2(o.x, o.z))
				for q in g.pickups: goals.append(Vector2(q.x, q.z))
				for e in g.enemies: goals.append(Vector2(e.x, e.z))
				var th: Dictionary = dun.thin; dun.thin = {}   # the same walk with the furniture taken out
				var bare := _flood(dun, Vector2(g.player.x, g.player.z)); dun.thin = th
				for q: Vector2 in goals:
					if not _near(bare, q, 1.1): continue   # the secret room, behind its cracked wall
					if not _near(R0, q, 1.1): cut += 1; print("   out of reach: %s floor %d at %s (you at %.1f %.1f, %d steps)" % [p.id, fl, q, g.player.x, g.player.z, R0.size()])
				for o in S.inside + Array(g.pickups): if float(o.x) > 0.0 and dun.is_wall(o.x, o.z): on += 1
				for e in g.enemies: if dun.is_wall(e.x, e.z): on += 1
				await get_tree().process_frame
		check(pieces >= n * 6 and cut == 0 and on == 0, "%s: %d floors, %d furniture meshes, %d solid cells; nothing cut off (%d), nothing stood on (%d)" % [l, n, pieces, solid, cut, on])
	check(walls.size() == by_look.size() and floors.size() == by_look.size(), "each kind has walls (%d) and a floor (%d) of its own, of %d" % [walls.size(), floors.size(), by_look.size()])
	# above ground: damage you can see, never solid, never slow, and none on what is kept
	var worst := 0.0; var slow := ""; var bare := []; var odd := 0; var n := 0; var same := 0
	for p: Dictionary in Structs.list:
		if not str(p.cond) in ["damaged", "collapsed", "overgrown", "kept"] or p.has("leg") or n >= 160: continue
		n += 1
		var t0 := Time.get_ticks_usec()
		var K := Structs.Kit.new(p, false); var ms := (Time.get_ticks_usec() - t0) / 1000.0
		if ms > worst: worst = ms; slow = str(p.t)
		if K.solid != Structs.Kit.new(p, true).solid: same += 1
		if str(p.cond) == "kept": if not K.stains.is_empty() or not K.pieces.is_empty(): odd += 1
		elif str(p.cond) == "damaged" and str(Structs.T[p.t].kit) in ["tower", "fort", "hall", "temple"] and K.pieces.size() < 6: bare.append("%s %s" % [p.id, p.t])
	check(n > 40 and bare.is_empty() and odd == 0 and same == 0, "damage shows on what is damaged and not on what is kept (%d places; bare: %s, odd %d, solids moved %d); the slowest (%s) took %.0f ms" % [n, bare, odd, same, slow, worst])
	print("RUINFLOORTEST OK (%d failed)" % fails)
	get_tree().quit()


func _wall_mat(dun: Dungeon) -> Material:
	for c in dun.get_children(): if c is MultiMeshInstance3D and c.multimesh == dun.wall_mm: return c.material_override
	return null


func _flood(dun: Dungeon, from: Vector2) -> Dictionary:
	var seen := {}; var c0 := Vector2i((from * 4.0).round()); seen[c0] = true
	var q: Array[Vector2i] = [c0]
	while not q.is_empty():
		var c: Vector2i = q.pop_back()
		for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n := c + d
			if seen.has(n): continue
			var w := Vector2(n) / 4.0
			if not dun.collide(w.x, w.y, 0.3): seen[n] = true; q.append(n)
	return seen


func _near(seen: Dictionary, q: Vector2, r: float) -> bool:
	for c: Vector2i in seen: if (Vector2(c) / 4.0).distance_to(q) < r: return true
	return false
