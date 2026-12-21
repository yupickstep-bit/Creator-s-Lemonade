class_name WorkRooms
extends RefCounted
## Working townsfolk indoors (owner, 21 Dec 2026: "make every usable npc have a building where they do their work, I dont
## want them standing outside"). One shop: an open HouseKit house (walls a tile thick, a doorway you walk through, the door
## leaves open inside), the trade's name on a board over the door, and inside a room laid out the same way every time:
## the keeper at the back, their counter, anvil, desk or table in front of them, and the spot where you stand to deal with
## them just inside the door. Pure building: the caller makes the keeper (its own Folk look) and applies the solid tiles to
## its own collision (Aldmoor's grid, or the wild's stamps in Realms). Stations keep their keys; a station built here
## carries "room" (the floor inside the walls) and is only used from inside it.

const SIDES := {"s": Vector2(0, 1), "n": Vector2(0, -1), "e": Vector2(1, 0), "w": Vector2(-1, 0)}


## where things go in an open house on (x, z, w, d) with its door on `side`. pos(a, k): `a` metres across the room
## (from the middle), `k` tile rows in from the doorway's inner face (0 = the row by the door). t: the walls' thickness in
## metres (1.0, a tile, as every shop has today; thinner for Interiors' thin-walled houses).
static func plan(x: float, z: float, w: float, d: float, side: String, t := 1.0) -> Dictionary:
	var nv: Vector2 = SIDES.get(side, SIDES.s)
	var ry := atan2(nv.x, nv.y)
	var u := Vector2(cos(ry), -sin(ry))
	var deep: int = int(d if side in ["n", "s"] else w)
	var span: int = int(w if side in ["n", "s"] else d)
	if t != 1.0:
		var dp := (d if side in ["n", "s"] else w); var sp := (w if side in ["n", "s"] else d)
		return {"x": x, "z": z, "w": w, "d": d, "side": side, "nv": nv, "u": u, "ry": ry, "deep": dp, "span": sp, "t": t,
			"c": Vector2(x + w / 2.0, z + d / 2.0), "rows": floori(dp - 2.0 * t), "inner": floori(sp - 2.0 * t), "room": Rect2(x + t, z + t, w - 2.0 * t, d - 2.0 * t)}
	return {"x": x, "z": z, "w": w, "d": d, "side": side, "nv": nv, "u": u, "ry": ry, "deep": deep, "span": span, "t": 1.0,
		"c": Vector2(x + w / 2.0, z + d / 2.0), "rows": deep - 2, "inner": span - 2, "room": Rect2(x + 1.0, z + 1.0, w - 2.0, d - 2.0)}


static func pos(P: Dictionary, a: float, k: float) -> Vector2:
	var nv: Vector2 = P.nv
	return P.c + nv * (float(P.deep) / 2.0 - float(P.get("t", HouseKit.WALL_T)) - k - 0.5) + P.u * a


static func cell(q: Vector2) -> Vector2i:
	return Vector2i(floori(q.x), floori(q.y))


## the cells across one row: their offsets from the middle
static func row_offsets(P: Dictionary) -> Array:
	var L: Array = []
	var I: int = P.inner
	for i in I: L.append(-I / 2.0 + 0.5 + i)
	return L


## build it. o: everything HouseKit.build takes (h, roof, wall, stone ...) plus
##   sign (the board's words), sc (its colour), kind ("counter", "smith", "desk", "table", "stairs", "stable", "maps",
##   "wand", "bank"), keepers (Array of offsets across the room; default [0]), light (lamp colour)
##   wall_t (under 1: thin walls; then "solid" is empty and "boxes" holds the furniture as Interiors boxes)
## Returns {"plan", "keepers": [Vector3 where each stands], "spots": [Vector2 where you stand for each], "solid": [Vector2i], "boxes",
##   "face": yaw that looks out at the door, "door": Vector2 just outside the doorway, "room": Rect2}
static func build(par: Node3D, x: float, z: float, w: float, d: float, y0: float, o: Dictionary) -> Dictionary:
	var side: String = o.get("door", "s")
	var ho: Dictionary = o.duplicate(); ho.hollow = true; ho.lamp = o.get("lamp", false)
	var wt: float = float(o.get("wall_t", 1.0))   # thinner than a tile: Interiors' thin walls (the caller stamps `boxes`)
	var P := plan(x, z, w, d, side, wt)
	var well: bool = str(o.get("kind", "")) == "stairs" and bool(o.get("below", false))   # a real stairwell: the caller has cut its ground too
	if well: ho.floor_hole = stair_hole(P, o.get("keepers", [0.0]))
	var B := HouseKit.build(par, x, z, w, d, y0, ho)
	var n: Node3D = B.node
	var nv: Vector2 = P.nv
	# the trade's name on a board hung out over the doorway
	if str(o.get("sign", "")) != "":
		var bp: Vector2 = Vector2(B.fx, B.fz) + nv * 0.55
		var dh := 2.4 if o.get("stone", false) else 2.0
		Signs.board(par, str(o.sign), Vector3(bp.x, y0 + dh + 0.55, bp.y), 0.0 if side in ["n", "s"] else PI / 2.0, Color(o.get("sc", Color("#f0d08a"))), minf(2.2, float(P.span) - 0.6), 0.42)
	var rows: int = P.rows
	var kback := float(rows - 1)
	var kcount := float(rows - 2) if rows >= 3 else -1.0
	var ks: Array = o.get("keepers", [0.0])
	var kind: String = o.get("kind", "counter")
	var solid: Array = solid_of(P, kind, ks) if wt >= 1.0 else []   # what stands on the floor and must be solid to walk into
	var sboxes: Array = solid_boxes(P, kind, ks) if wt < 1.0 else []
	var keepers: Array = []; var spots: Array = []
	for a in ks:
		var q := pos(P, float(a), kback)
		keepers.append(Vector3(q.x, y0, q.y))
		spots.append(pos(P, float(a), 0.0))
	var face: float = atan2(nv.x, nv.y)   # looking out through the doorway
	var ry: float = P.ry
	var wood := HouseKit.mat("wood", Color("#8a6a48"))
	var dark := HouseKit.mat("wood", Color("#5a4230"))
	var iron := HouseKit.mat("trim", Color("#5a5c62"))
	var half_in: float = float(P.inner) / 2.0
	# the counter (or table, desk, trough) on the row in front of the keeper, a tile clear at either end
	if kcount >= 0.0 and kind != "stairs":
		var offs: Array = row_offsets(P).filter(func(a): return absf(a) <= half_in - 1.0 + 0.01)
		if offs.is_empty(): offs = [0.0]
		var a0: float = offs[0]; var a1: float = offs[offs.size() - 1]
		var mid := pos(P, (a0 + a1) / 2.0, kcount)
		var ln: float = a1 - a0 + 0.9
		var top := 0.95 if kind != "table" else 0.8
		var cm := dark if kind in ["desk", "maps", "bank"] else wood
		_bx(n, Vector3(ln, top, 0.62), Vector3(mid.x, y0 + top / 2.0, mid.y), cm, ry)
		_bx(n, Vector3(ln + 0.1, 0.06, 0.72), Vector3(mid.x, y0 + top + 0.03, mid.y), wood, ry)
		# a few things of the trade on it
		var tint := Color(o.get("sc", Color("#c9a24a")))
		match kind:
			"counter", "bank":
				for i in 3: _bx(n, Vector3(0.18, 0.2, 0.18), _v3(pos(P, a0 + i * 0.35, kcount), y0 + top + 0.16), HouseKit.mat("door", [tint, Color("#8a5a3a"), Color("#6a7a4a")][i]), ry)
			"desk", "maps":
				_bx(n, Vector3(0.5, 0.02, 0.36), _v3(pos(P, (a0 + a1) / 2.0, kcount), y0 + top + 0.07), _paper(), ry)
			"table":
				for i in 4: _bx(n, Vector3(0.09, 0.01, 0.13), _v3(pos(P, a0 + 0.2 + i * 0.2, kcount), y0 + top + 0.07), _paper(), ry + i * 0.3)
			"smith":
				_bx(n, Vector3(0.5, 0.06, 0.12), _v3(pos(P, a0, kcount), y0 + top + 0.09), iron, ry)   # tongs and a blade laid out
				_bx(n, Vector3(0.7, 0.03, 0.08), _v3(pos(P, a1, kcount), y0 + top + 0.08), iron, ry)
			"stable":
				pass
	# shelves along the back wall, behind the keeper (shallow: no more than a footing's width proud of the wall, so
	# nothing walking along the wall passes through them; the wall's inner face is at rows - 0.5)
	var kb: float = float(P.deep) - 2.0 * float(P.t) - 0.55   # the back wall's inner face is at k = deep - 2t - 0.5 (rows - 0.5 for tile walls)
	var back := pos(P, 0.0, kb)
	if kind in ["counter", "desk", "wand", "bank", "maps"]:
		_bx(n, Vector3(float(P.inner) - 0.4, 1.9, 0.1), Vector3(back.x, y0 + 0.95, back.y), dark, ry)
		for hy in [0.9, 1.45]:
			var lq := pos(P, 0.0, kb - 0.12)
			_bx(n, Vector3(float(P.inner) - 0.4, 0.04, 0.14), Vector3(lq.x, y0 + hy, lq.y), wood, ry)
		for i in int(P.inner) * 2:
			var sq := pos(P, -half_in + 0.45 + i * 0.5, kb - 0.12)
			_bx(n, Vector3(0.14, 0.2, 0.14), Vector3(sq.x, y0 + 1.02 + (i % 2) * 0.55, sq.y), HouseKit.mat("door", Color("#7a5a3a").lerp(Color(o.get("sc", Color("#c9a24a"))), 0.15 * (i % 3))), ry)
	match kind:
		"smith":   # a forge in the back corner, its coals glowing
			var fa: float = half_in - 0.5
			var fq := pos(P, fa, kback)
			if absf(fa - float(ks[0])) > 0.6:
				_bx(n, Vector3(0.95, 0.9, 0.95), Vector3(fq.x, y0 + 0.45, fq.y), HouseKit.mat("castle", Color("#6a625a")), ry)
				var coal := StandardMaterial3D.new(); coal.albedo_color = Color("#ff7a2a"); coal.emission_enabled = true; coal.emission = Color("#ff5a10"); coal.emission_energy_multiplier = 2.2
				_bx(n, Vector3(0.7, 0.05, 0.7), Vector3(fq.x, y0 + 0.92, fq.y), coal, ry)
				var fl := OmniLight3D.new(); fl.light_color = Color("#ff8a3a"); fl.light_energy = 1.1; fl.omni_range = 3.5; fl.position = Vector3(fq.x, y0 + 1.3, fq.y); n.add_child(fl)
			var aq := pos(P, float(ks[0]) - 0.9, kback - 0.05)   # the anvil by the keeper
			_bx(n, Vector3(0.3, 0.5, 0.3), Vector3(aq.x, y0 + 0.25, aq.y), iron, ry)
			_bx(n, Vector3(0.6, 0.16, 0.26), Vector3(aq.x, y0 + 0.58, aq.y), iron, ry)
		"stairs":   # the stair-head down into the Depths, dark and cold, beside the guard
			var sa: float = stair_at(P, ks)
			var rail := pos(P, sa + (0.52 if sa < 0 else -0.52), kback - 0.5)
			_bx(n, Vector3(0.05, 0.05, 1.9), Vector3(rail.x, y0 + 0.92, rail.y), iron, ry)          # a handrail on three posts
			for k3 in [kback + 0.4, kback - 0.5, kback - 1.4]:
				var rq := pos(P, sa + (0.52 if sa < 0 else -0.52), k3)
				_bx(n, Vector3(0.05, 0.9, 0.05), Vector3(rq.x, y0 + 0.45, rq.y), iron, ry)
			var cl := OmniLight3D.new(); cl.light_color = Color("#9fd8ff"); cl.light_energy = 0.8; cl.omni_range = 3.2
			var sq3 := pos(P, sa, kback - 0.3); cl.position = Vector3(sq3.x, y0 - (1.3 if well else -0.3), sq3.y); n.add_child(cl)
			if well: _stairwell(n, P, sa, kback, y0)
			else:   # no cutting the ground here: a dark slab a finger above the floor (never in its plane)
				for k2 in [kback, kback - 1.0]:
					var sq2 := pos(P, sa, k2)
					_bx(n, Vector3(0.98, 0.04, 0.98), Vector3(sq2.x, y0 + 0.09, sq2.y), _hole(), ry)
		"stable":   # hay and a feed trough
			for sa2 in [-half_in + 0.5, half_in - 0.5]:
				if absf(sa2 - float(ks[0])) < 0.6: continue
				var hq := pos(P, sa2, kback)
				_bx(n, Vector3(0.9, 0.55, 0.7), Vector3(hq.x, y0 + 0.28, hq.y), Art.cloth("burlap", Color("#c8a850")), ry)
				_bx(n, Vector3(0.8, 0.45, 0.6), Vector3(hq.x, y0 + 0.78, hq.y), Art.cloth("burlap", Color("#b89840")), ry + 0.2)
			var harness := pos(P, 0.0, float(P.deep) - 2.0 * float(P.t) - 0.53)
			_bx(n, Vector3(0.5, 0.6, 0.06), Vector3(harness.x, y0 + 1.5, harness.y), HouseKit.mat("ladder", Color("#5a3a22")), ry)
		"maps":   # a map table by the cartographer
			var ma: float = half_in - 0.5 if float(ks[0]) < 0.0 else -half_in + 0.5
			var mq := pos(P, ma, kback)
			_bx(n, Vector3(0.9, 0.78, 0.8), Vector3(mq.x, y0 + 0.39, mq.y), dark, ry)
			_bx(n, Vector3(0.8, 0.02, 0.62), Vector3(mq.x, y0 + 0.79, mq.y), _paper(), ry)
	return {"plan": P, "keepers": keepers, "spots": spots, "solid": solid, "boxes": sboxes, "face": face, "door": Vector2(B.x, B.z), "room": P.room, "node": n}


## the tiles inside an open house that its furniture stands on (counter row, forge, stair-head, hay, map table): the same
## cells build() puts them on, so a caller that stamps tiles before the house is drawn (Realms' wild stamps) can make
## them solid too, and nothing walks through a counter
static func solid_of(P: Dictionary, kind: String, ks: Array = [0.0]) -> Array:
	var solid: Array = []
	var rows: int = P.rows
	var kback := float(rows - 1)
	var kcount := float(rows - 2) if rows >= 3 else -1.0
	var half_in: float = float(P.inner) / 2.0
	if kcount >= 0.0 and kind != "stairs":
		var offs: Array = row_offsets(P).filter(func(a): return absf(a) <= half_in - 1.0 + 0.01)
		if offs.is_empty(): offs = [0.0]
		for a in offs: solid.append(cell(pos(P, float(a), kcount)))
	match kind:
		"smith":
			var fa: float = half_in - 0.5
			if absf(fa - float(ks[0])) > 0.6: solid.append(cell(pos(P, fa, kback)))
		"stairs":
			var sa: float = stair_at(P, ks)
			for k2 in [kback, kback - 1.0]: solid.append(cell(pos(P, sa, k2)))
		"stable":
			for sa2 in [-half_in + 0.5, half_in - 0.5]:
				if absf(sa2 - float(ks[0])) < 0.6: continue
				solid.append(cell(pos(P, sa2, kback)))
		"maps":
			var ma: float = half_in - 0.5 if float(ks[0]) < 0.0 else -half_in + 0.5
			solid.append(cell(pos(P, ma, kback)))
	return solid

## the same furniture as solid boxes (Interiors' format: cx, cz, hx, hz, cos, sin) for thin-walled rooms, where a whole
## tile would be too coarse: the counter as long as it is drawn, the forge, the stair-head's two tiles, hay, the map table
static func solid_boxes(P: Dictionary, kind: String, ks: Array = [0.0]) -> Array:
	var out: Array = []
	var rows: int = P.rows
	var kback := float(rows - 1)
	var kcount := float(rows - 2) if rows >= 3 else -1.0
	var half_in: float = float(P.inner) / 2.0
	var ry: float = P.ry
	if kcount >= 0.0 and kind != "stairs":
		var offs: Array = row_offsets(P).filter(func(a): return absf(a) <= half_in - 1.0 + 0.01)
		if offs.is_empty(): offs = [0.0]
		var a0: float = offs[0]; var a1: float = offs[offs.size() - 1]
		out.append(Interiors.box_of(pos(P, (a0 + a1) / 2.0, kcount), (a1 - a0 + 1.0) / 2.0, 0.36, ry))
	match kind:
		"smith":
			var fa: float = half_in - 0.5
			if absf(fa - float(ks[0])) > 0.6: out.append(Interiors.box_of(pos(P, fa, kback), 0.48, 0.48, ry))
		"stairs":
			var sa: float = stair_at(P, ks)
			out.append(Interiors.box_of(pos(P, sa, kback - 0.5), 0.5, 1.0, ry))
		"stable":
			for sa2 in [-half_in + 0.5, half_in - 0.5]:
				if absf(sa2 - float(ks[0])) < 0.6: continue
				out.append(Interiors.box_of(pos(P, sa2, kback), 0.45, 0.35, ry))
		"maps":
			var ma: float = half_in - 0.5 if float(ks[0]) < 0.0 else -half_in + 0.5
			out.append(Interiors.box_of(pos(P, ma, kback), 0.45, 0.4, ry))
	return out


## where across the room the stair-head is: the back corner away from the keeper
static func stair_at(P: Dictionary, ks: Array = [0.0]) -> float:
	var half_in: float = float(P.inner) / 2.0
	return -half_in + 0.5 if absf(-half_in + 0.5 - float(ks[0])) > 0.6 else half_in - 0.5


## the stairwell's two tiles as a rectangle on the ground (the floor and the ground are cut out here)
static func stair_hole(P: Dictionary, ks: Array = [0.0]) -> Rect2:
	var sa := stair_at(P, ks)
	var kback := float(int(P.rows) - 1)
	var a := cell(pos(P, sa, kback)); var b := cell(pos(P, sa, kback - 1.0))
	return Rect2(minf(a.x, b.x), minf(a.y, b.y), absf(a.x - b.x) + 1.0, absf(a.y - b.y) + 1.0)


## a real stair down: a stone-lined well two tiles long with a kerb round it, steps going down from the end nearer the
## door into the dark. Built in its own frame (local +Z runs toward the back wall), below the floor: the floor and the
## ground are cut round it (HouseKit o.floor_hole, Town._ground), so no two surfaces share a plane.
static func _stairwell(n: Node3D, P: Dictionary, sa: float, kback: float, y0: float) -> void:
	var near := pos(P, sa, kback - 1.5)   # the middle of the well's edge nearer the door
	var W := Node3D.new(); W.position = Vector3(near.x, y0, near.y); W.rotation.y = float(P.ry) + PI; n.add_child(W)
	var stone := HouseKit.mat("castle", Color("#8e887e"), true)
	var dark := HouseKit.mat("castle", Color("#5a564e"), true)
	var deep := 2.7; var e := 0.02; var t := 0.12; var kerb := 0.16
	var hw := 0.5 - e   # the well's clear half-width (its lining stands a finger inside the cut)
	var lay := func(size: Vector3, at: Vector3, m: Material) -> void:
		var mi := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = size; mi.mesh = bm; mi.material_override = m; mi.position = at; W.add_child(mi)
	# the lining: two long sides and the far end rise into a kerb; the near end stops under the floor's edge (you step in there)
	for sx: float in [-1.0, 1.0]: lay.call(Vector3(t, deep + kerb, 2.0 - e * 2.0), Vector3(sx * (hw + t / 2.0), (kerb - deep) / 2.0, 1.0), stone)
	lay.call(Vector3(1.0 + t * 2.0 - e * 2.0, deep + kerb, t), Vector3(0, (kerb - deep) / 2.0, 2.0 - e + t / 2.0), stone)
	lay.call(Vector3(1.0 + t * 2.0 - e * 2.0, deep + 0.04, t), Vector3(0, (0.04 - deep) / 2.0, e - t / 2.0), stone)
	# eight steps down, each a solid block to the bottom, worn stone going darker as they go
	var steps := 8; var run := (2.0 - e * 2.0) / steps; var rise := 0.3
	for i in steps:
		var top := -0.08 - i * rise
		lay.call(Vector3(hw * 2.0, deep + top, run), Vector3(0, (top - deep) / 2.0, e + run * (i + 0.5)), stone if i < 3 else dark)
	# the way on at the bottom, under the back wall: black
	var hm := StandardMaterial3D.new(); hm.albedo_color = Color("#040406"); hm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	lay.call(Vector3(hw * 2.0 - 0.16, 1.9, 0.04), Vector3(0, -deep + 1.9 / 2.0 + 0.32, 2.0 - e - 0.03), hm)


## the station dict's "room" check: are you inside the walls?
static func inside(s: Dictionary, x: float, z: float) -> bool:
	if not s.has("room"): return true
	var r: Rect2 = s.room
	return r.grow(0.05).has_point(Vector2(x, z))


static func _v3(q: Vector2, y: float) -> Vector3: return Vector3(q.x, y, q.y)


static var _pm: Material = null
static func _paper() -> Material:
	if _pm == null:
		var m := StandardMaterial3D.new(); m.albedo_color = Color("#e8dcc0"); m.roughness = 0.95; _pm = m
	return _pm


static var _hm: Material = null
static func _hole() -> Material:
	if _hm == null:
		var m := StandardMaterial3D.new(); m.albedo_color = Color("#0a0c10"); m.roughness = 1.0; _hm = m
	return _hm


static func _bx(par: Node3D, size: Vector3, at: Vector3, m: Material, ry := 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = size; mi.mesh = bm; mi.material_override = m
	mi.position = at; mi.rotation.y = ry; par.add_child(mi)
	return mi
