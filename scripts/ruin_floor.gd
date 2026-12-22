class_name RuinFloor
## The floors under and over the ruins (play-through: "ruin underground levels all look alike"): a keep, a tower, a vault,
## a crypt, a gaol, a mine... each has its own walls and floor and its own rooms (barracks, armoury, larder; study,
## shelves, instruments; coffers and bullion; niches, coffins and tombs), from the game's texture sets and furniture models.
## All of it is data/ruin_floors.json. Looks only: Structs._floor lays the rooms, stairs, chests and monsters exactly as
## before; `dress` then sets furniture along the walls, on its own dice (the same every visit), clear of the ways in, the
## stairs, every chest and whoever stands there. What is taller than walk_over is solid (Dungeon.thin).

static var _d := {}


static func data() -> Dictionary:
	if _d.is_empty():
		var f := FileAccess.open("res://data/ruin_floors.json", FileAccess.READ)
		var j = JSON.parse_string(f.get_as_text()) if f != null else null
		_d = j if j is Dictionary else {"looks": {}}
	return _d


## which look a place's floors have
static func look_of(p: Dictionary) -> String:
	var D := data()
	return str((D.get("kinds", {}) as Dictionary).get(str(p.t), (D.get("themes", {}) as Dictionary).get(str(Structs.T[p.t]["in"][3]), "keep")))


## its walls, floor, ceiling and stonework, for Dungeon.build. Your own Depths pictures (Part 52) still win.
static func surfaces(B: Dictionary, p: Dictionary) -> void:
	var L: Dictionary = (data().looks as Dictionary).get(look_of(p), {})
	for q in [["wall", "dwall"], ["floor", "dfloor"], ["ceil", "dceil"], ["trim", "dwall"]]:
		if L.has(q[0]) and not YourArt.has(Art.YOURS[q[1]]): B[q[0] + "_mat"] = GateScape._mat(str(L[q[0]][0]), Color(str(L[q[0]][1])))


static func size_of(k: String) -> Vector3:
	var D := data(); var kind := k.get_slice(":", 0)
	var a: Array = (D.groups[k] as Dictionary).size if (D.groups as Dictionary).has(k) else (D.sizes as Dictionary).get(kind, ((Interiors.data().get("items", {}) as Dictionary).get(kind, {}) as Dictionary).get("size", [1.0, 1.0, 1.0]))
	return Vector3(a[0], a[1], a[2])


static func dress(S: Structs, p: Dictionary, fl: int) -> void:
	var g = S.g; var dun: Dungeon = g.dun; var D := data()
	var L: Dictionary = (D.looks as Dictionary).get(look_of(p), {})
	if L.is_empty(): return
	var R := RandomNumberGenerator.new(); R.seed = hash([int(p.seed), fl, "dress"])
	var root := Node3D.new(); root.name = "dressing"; S.add_child(root)
	S.inside.append({"key": "props", "x": -999.0, "z": -999.0, "n": "", "node": root})
	# what the furniture keeps off: [middle, how far]
	var off: Array = [[Vector2(g.player.x, g.player.z), 1.0], [Vector2(dun.stairs.cx + 0.5, dun.stairs.cz + 0.5), 1.7]]
	for o in S.inside: off.append([Vector2(o.x, o.z), 1.3])
	for q in g.pickups: off.append([Vector2(q.x, q.z), 1.0])
	for e in g.enemies: off.append([Vector2(e.x, e.z), e.wall_r() + 0.35])
	var sec = g.extras.secret
	if sec != null: off.append([Vector2(sec.cx + 0.5 + sec.nx, sec.cz + 0.5 + sec.nz), 1.2])
	var uses: Array = (L.rooms as Array).duplicate()
	for i in range(uses.size() - 1, 0, -1):
		var j := R.randi() % (i + 1); var t = uses[i]; uses[i] = uses[j]; uses[j] = t
	var i := 0
	var dmg := float(Structs.COND[p.cond].dmg)
	var W: Dictionary = D.get("wear", {}); var n := dun.rooms.size()
	for r: Dictionary in dun.rooms:
		var node := Node3D.new(); node.position = Vector3(r.x + r.w / 2.0, 0.0, r.z + r.h / 2.0); root.add_child(node)
		_room(dun, node, r, D.uses[uses[i % uses.size()]], off, R, hash([p.id, fl, i]), dmg * float(W.get("rubble", 5.0)) / n, dmg * float(W.get("hole", 5.0)) / n)
		_stains(node, r, p, R, dun, dmg / n, W)
		i += 1


## one room: its use's pieces along the walls, one in the middle of a big room, things hung up, and what has fallen
static func _room(dun: Dungeon, node: Node3D, r: Dictionary, U: Dictionary, off: Array, R: RandomNumberGenerator, seed_n: int, rub: float, holes: float) -> void:
	var D := data()
	var runs := walls_of(dun, r)
	var L: Array = []        # for HomeKit: [{k, size, xf, goods, top}]
	var put: Array = []      # Rect2 of each piece on the floor
	var lane: Array = []     # and the way past it: what stands against one wall never closes the way along another
	# doorways and corridor mouths stay open
	var gates: Array = []
	for x in range(int(r.x), int(r.x + r.w)):
		if not dun.wall_raw(x, int(r.z) - 1): gates.append(Rect2(x - 0.35, r.z, 1.7, 1.3))
		if not dun.wall_raw(x, int(r.z + r.h)): gates.append(Rect2(x - 0.35, r.z + r.h - 1.3, 1.7, 1.3))
	for z in range(int(r.z), int(r.z + r.h)):
		if not dun.wall_raw(int(r.x) - 1, z): gates.append(Rect2(r.x, z - 0.35, 1.3, 1.7))
		if not dun.wall_raw(int(r.x + r.w), z): gates.append(Rect2(r.x + r.w - 1.3, z - 0.35, 1.3, 1.7))
	var mids: Array = U.get("mid", [])
	if not mids.is_empty() and mini(int(r.w), int(r.h)) >= int(D.get("mid_room", 7)):   # to one side of the middle: the ways across run through it
		var k: String = mids[R.randi() % mids.size()]; var s := size_of(k)
		var turn := R.randi() % 2
		var ext := Vector2(s.z, s.x) if turn == 1 else Vector2(s.x, s.z)
		for t in 8:
			var c := Vector2(r.x + r.w * (0.32 if t & 1 else 0.68), r.z + r.h * (0.32 if t & 2 else 0.68)) if k != "rug_big" else Vector2(r.x + r.w / 2.0, r.z + r.h / 2.0)
			var q := Rect2(c - ext / 2.0, ext)
			if not Rect2(r.x, r.z, r.w, r.h).grow(-1.3).encloses(q) or not _clear(q.grow(0.9), [], gates, []) or not _clear(q, off, [], []): continue   # room to go round it from every way in
			_put(dun, node, L, k, c, turn * PI / 2.0, s, r); if s.y > 0.1: put.append(q.grow(0.2))
			break
	var want: Array = []
	for e in U.get("wall", []):
		for k in int(e[1]): want.append(str(e[0]))
	for k in _times(rub, R): want.append("rubble" if R.randf() < 0.5 else ("column" if R.randf() < 0.4 else "rubble_small"))
	for k: String in want:
		var s := size_of(k)
		var at := _slot(runs, s, off, gates + lane, put, R)
		if at.is_empty(): continue
		put.append(at.rect); lane.append(at.lane); _put(dun, node, L, k, at.c, at.yaw, s, r)
	# hung on the wall or knocked out of it: above what stands there, never by a torch
	var up: Array = []
	for e in U.get("hang", []):
		for k in int(e[1]): up.append(str(e[0]))
	for k in _times(holes, R): up.append("hole")
	var on: Array = []
	for k: String in up:
		var s := size_of(k); s.y = 2.0
		var at := _slot(runs, s, [], [], on if k != "hole" else on + put, R, 0.0)
		if at.is_empty(): continue
		on.append(at.rect)
		if k == "hole": at.c -= Vector2(sin(at.yaw), cos(at.yaw)) * 0.12   # broken out of the wall's own face
		_put(dun, node, L, k, at.c, at.yaw, size_of(k), r, 0.9 + R.randf() * 0.6 if k == "hole" else 0.0, false)
	HomeKit.furnish(node, L, {"seed": seed_n, "ceil": dun.WH, "shadow": false})
	for c in node.get_children():
		if c is GeometryInstance3D: c.visibility_range_end = float(D.get("far_m", 22.0)) + maxf(r.w, r.h)


static func _times(n: float, R: RandomNumberGenerator) -> int:
	return int(n) + (1 if R.randf() < n - int(n) else 0)


## the lengths of wall round a room something can stand against: [{a: where it starts, u: along it, n: into the room, len, yaw,
## torch: how far along a torch may hang}]
static func walls_of(dun: Dungeon, r: Dictionary) -> Array:
	var out: Array = []
	for sd in [[Vector2(r.x, r.z), Vector2(1, 0), Vector2(0, 1), int(r.w), 0.0], [Vector2(r.x, r.z + r.h), Vector2(1, 0), Vector2(0, -1), int(r.w), PI],
			[Vector2(r.x, r.z), Vector2(0, 1), Vector2(1, 0), int(r.h), PI / 2.0], [Vector2(r.x + r.w, r.z), Vector2(0, 1), Vector2(-1, 0), int(r.h), -PI / 2.0]]:
		var a: Vector2 = sd[0]; var u: Vector2 = sd[1]; var nn: Vector2 = sd[2]; var n: int = sd[3]
		var i0 := -1
		for i in n + 1:
			var c := a + u * (i + 0.5) - nn * 0.5
			var solid := i < n and dun.wall_raw(floori(c.x), floori(c.y))
			if solid and i0 < 0: i0 = i
			elif not solid and i0 >= 0:
				var s0 := i0 + (0.22 if i0 == 0 else 0.3); var s1 := i - (0.22 if i == n else 0.3)   # the corner's pilaster, a doorway's jamb
				if s1 - s0 > 0.4: out.append({"a": a + u * s0, "u": u, "n": nn, "len": s1 - s0, "yaw": sd[4], "torch": (n >> 1) + 0.5 - s0})
				i0 = -1
	return out


static func _clear(q: Rect2, off: Array, gates: Array, put: Array) -> bool:
	for o: Array in off:
		if q.grow(float(o[1])).has_point(o[0]): return false
	for h: Rect2 in gates + put:
		if q.intersects(h): return false
	return true


## a free place along the walls for a piece s big, with a way past it: {c, yaw, rect, lane}, or {}
static func _slot(runs: Array, s: Vector3, off: Array, gates: Array, put: Array, R: RandomNumberGenerator, past := 0.75) -> Dictionary:
	if runs.is_empty(): return {}
	var i0 := R.randi() % runs.size(); var f := R.randf()
	for i in runs.size():
		var W: Dictionary = runs[(i0 + i) % runs.size()]
		var free: float = float(W.len) - s.x
		if free < 0.0: continue
		var m := maxi(1, ceili(free / 0.3))
		for k in m:
			var t := free * fposmod(f + float(k) / m, 1.0)
			if s.y > 1.35 and absf(t + s.x / 2.0 - float(W.torch)) < s.x / 2.0 + 0.4: continue
			var c: Vector2 = W.a + W.u * (t + s.x / 2.0) + W.n * (s.z / 2.0 + 0.09)   # clear of the skirting
			var ext := Vector2(absf(W.u.x) * s.x + absf(W.n.x) * s.z, absf(W.u.y) * s.x + absf(W.n.y) * s.z)
			var q := Rect2(c - ext / 2.0, ext).grow(0.06)
			var front := q.merge(Rect2(q.position + W.n * past, q.size))
			if _clear(q, off, gates, []) and _clear(front, [], [], put): return {"c": c, "yaw": float(W.yaw), "rect": q, "lane": front}
	return {}


## set a piece (or a group of them) down at c, and in the way if it stands tall enough
static func _put(dun: Dungeon, node: Node3D, L: Array, k: String, c: Vector2, yaw: float, s: Vector3, r: Dictionary, y := 0.0, solid := true) -> void:
	var D := data()
	var here := Transform3D(Basis(Vector3.UP, yaw), Vector3(c.x, y, c.y) - node.position)
	if solid and s.y > float(D.get("walk_over", 0.36)): Interiors.add_box(dun.thin, dun.N, Interiors.box_of(c, s.x / 2.0 - 0.03, s.z / 2.0 - 0.03, yaw))
	if (D.groups as Dictionary).has(k):
		for q: Array in D.groups[k].parts: _piece(node, L, str(q[0]), here * Transform3D(Basis(Vector3.UP, deg_to_rad(float(q[3]))), Vector3(q[1], 0, q[2])))
	else: _piece(node, L, k, here)


static func _piece(node: Node3D, L: Array, k: String, xf: Transform3D) -> void:
	if k.begins_with("@"):
		var nm := k.substr(1); var one: Node3D = null
		if nm == "minecart_v2": one = PropKit.make(nm)
		else:
			var m: Mesh = GateScape.land_dressed(nm, {}, "#8ae07a") if nm.begins_with("mushroom") else WorldArt.model(nm)
			if m != null:
				var mi := MeshInstance3D.new(); mi.mesh = m; one = mi
				var b := m.get_aabb().size; one.scale = Vector3.ONE * (size_of(k).x / maxf(0.1, maxf(b.x, b.z)))
		if one != null: one.transform = xf * one.transform; node.add_child(one)
		return
	if k == "cellside": k = "cellbars"; xf = xf * Transform3D(Basis.from_scale(Vector3(0.72, 1, 1)), Vector3.ZERO)   # the short side of a cell
	var w := k.get_slice(":", 1) if ":" in k else ""; var kind := k.get_slice(":", 0)
	var d := {"k": kind, "size": size_of(kind), "xf": xf * Transform3D(Basis(), Vector3(0, -HomeKit.FLOOR if not kind in ["rug", "rug_big", "banner"] else 0.0, 0))}
	if w != "": d["goods" if kind == "shelf" else "top"] = w
	elif kind in ["table", "table2"]: d["top"] = ""
	L.append(d)


## cracks, moss and soot on the walls and floor, by the place's condition
static func _stains(node: Node3D, r: Dictionary, p: Dictionary, R: RandomNumberGenerator, dun: Dungeon, k: float, W: Dictionary) -> void:
	if Art.tier() == "low": return
	var runs := walls_of(dun, r)
	for w: String in Structs.wear_of(str(p.cond)):
		for i in _times(k * float(W.get(w, 6.0)), R):
			var s := 1.6 + R.randf() * 1.4
			if runs.is_empty() or R.randf() < 0.35: node.add_child(stain(w, Vector3(r.x + 1.0 + R.randf() * (r.w - 2.0), 0.0, r.z + 1.0 + R.randf() * (r.h - 2.0)) - node.position, Vector3.UP, s, R.randf() * TAU))
			else:
				var a: Dictionary = runs[R.randi() % runs.size()]
				var c: Vector2 = a.a + a.u * (float(a.len) * R.randf())
				node.add_child(stain(w, Vector3(c.x, 0.4 + R.randf() * 1.6, c.y) - node.position, Vector3(a.n.x, 0, a.n.y), s, R.randf() * TAU))


## a weathering decal (WorldArt.decal_tex) on a face looking along n, s metres across, turned about it
static func stain(kind: String, at: Vector3, n: Vector3, s: float, turn: float, far := 26.0) -> Decal:
	var tx: Array = WorldArt.decal_tex(kind)
	var de := Decal.new(); de.texture_albedo = tx[0]; de.texture_normal = tx[1]
	de.size = Vector3(s, 0.7, s); de.position = at; de.cull_mask = 1
	de.basis = Basis(Quaternion(Vector3.UP, n)) * Basis(Vector3.UP, turn)
	de.normal_fade = 0.4   # not smeared down the sides of what it lies on
	de.distance_fade_enabled = true; de.distance_fade_begin = far; de.distance_fade_length = far * 0.4
	return de
