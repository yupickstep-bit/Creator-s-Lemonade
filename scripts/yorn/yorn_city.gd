class_name YornCity
extends RefCounted
## Varrowhold and Lanmere Court (docs/Yornlands_Spec.md, part B): the two crowns' capitals, walled cities you walk into. Their
## plans, people and furniture: data/homes_yorn.json ("yorn"). `lay` puts a city's ground and everything solid into the world
## (Realms._camps, on whatever thread asks first: no nodes, no dice). YornHolds has it drawn when you come near: `build` only
## writes down what there is to do, `tick` does one piece of it a frame, `unbuild` forgets it. Every house is one of the game's
## own (Interiors); the kingdoms' closed models (YornKingdoms) are the walls, the gates, the fields and the palace behind the hall.

const IDS := ["calloway", "vos"]
const HALF := 43      # its ground reaches this many tiles from the middle
const WALL := 40      # and its walls stand here
const WT := 0.6       # half a wall's thickness
const WHITE := {"varrow_basalt": "saelith_riverstone", "varrow_basalt_floor": "saelith_riverstone", "varrow_slate": "saelith_dome",
	"varrow_iron": "saelith_timber", "varrow_timber": "saelith_timber", "varrow_cloth": "saelith_cloth"}   # Lanmere's walls and gates are the same shapes in its own stone
## what is solid of a closed model that stands open: [x, z, half, half] from its middle
const SOLID := {"varrow_farm_plot": [[0, 3, 3.06, 0.08], [0, -3, 3.06, 0.08]],
	"saelith_watchtower": [[1, 1, 0.16, 0.16], [-1, 1, 0.16, 0.16], [1, -1, 0.16, 0.16], [-1, -1, 0.16, 0.16], [0, 1.2, 0.25, 0.5]]}
static var plans := {}   # id -> [Interiors plan], in the order of its houses (0 the hall, 1 the barracks)
static var _live := {}   # id -> {n: its node, w: a node in it that goes by the world's coordinates, L: what is still to be built}


static func D() -> Dictionary: return Interiors.data().get("yorn", {})
static func T(id: String) -> Dictionary: return D().get(id, {})
static func has(id: String) -> bool: return id in IDS
static func _mid(id: String) -> Vector2: return YornWar.at(id)


# ---------------------------------------------------------------- where things are

## the ground inside the walls
static func rect(id: String) -> Rect2: return Rect2(_mid(id) - Vector2.ONE * (WALL - WT), Vector2.ONE * (WALL - WT) * 2.0)


## just outside each gate, in the world; the main one first
static func gates(id: String) -> Array[Vector2]:
	var out: Array[Vector2] = []
	for G: Array in T(id).gates: out.append(_mid(id) + _out(G[0]) * (HALF - 0.9) + _along(G[0]) * float(G[1]))
	return out


## where its soldiers stand, in the world: at the gates, the hall's doors, the yard and the market
static func guards(id: String) -> Array[Vector2]:
	var out: Array[Vector2] = []
	for q: Array in T(id).guards: out.append(_mid(id) + Vector2(q[0], q[1]))
	return out


## where the ruler, the nobles and the captain are, from the city's middle: Vector3(x, which way they face, z), and how high
## the throne's seat is
static func seats(id: String) -> Dictionary:
	var S: Dictionary = D().seat; var P: Dictionary = plans[id][0]; var C: Array = T(id).captain
	var at := func(q: Array) -> Vector3:
		var v := Roads.at_in(P, float(q[0]), float(P.DP) - float(q[1])) - _mid(id)
		return Vector3(v.x, wrapf(float(P.yaw) + float(q[2]), -PI, PI), v.y)
	return {"ruler": at.call(S.ruler), "throne": float(S.throne), "nobles": S.nobles.map(at), "captain": Vector3(C[0], C[1], C[2])}


static func _out(side: String) -> Vector2: return Interiors.SIDES[side]
static func _along(side: String) -> Vector2: return Vector2.RIGHT if side in ["n", "s"] else Vector2.DOWN
## the turn that makes a thing's front (+Z) look out at this side
static func _yaw(side: String) -> float: return {"s": 0.0, "e": PI / 2.0, "n": PI, "w": -PI / 2.0}[side]


## what is paved, {tile from the middle: 1 a street, 2 a square}: the streets, the squares, the way through each gate and
## from each door
static func paved(id: String) -> Dictionary:
	var t := T(id); var out := {}
	var add := func(r: Rect2i, sq: bool) -> void:
		for j in range(r.position.y, r.end.y):
			for i in range(r.position.x, r.end.x): out[Vector2i(i, j)] = 2 if sq else maxi(1, out.get(Vector2i(i, j), 0))
	for r: Array in t.streets: add.call(Rect2i(r[0], r[1], r[2], r[3]), false)
	for r: Array in t.squares: add.call(Rect2i(r[0], r[1], r[2], r[3]), true)
	for G: Array in t.gates:
		var a := Vector2i(_out(G[0]) * WALL + _along(G[0]) * (int(G[1]) - 1)); var b := Vector2i(_out(G[0]) * HALF + _along(G[0]) * (int(G[1]) + 1))
		add.call(Rect2i(a.min(b), (a - b).abs() + Vector2i.ONE), false)
	for h: Dictionary in t.houses:
		var r := Rect2i(h.rect[0], h.rect[1], h.rect[2], h.rect[3]); var u := Vector2i(_out(h.door)); var v := Vector2i(_along(h.door))
		var span: int = r.size.x if v.x else r.size.y; var wide := 2 if span % 2 == 0 else (1 if span < 9 else 3)
		var at := Vector2i(r.end.x if u.x > 0 else r.position.x - 1, r.end.y if u.y > 0 else r.position.y - 1)   # the tile past the corner on the door's side
		at = (Vector2i(r.position.x, at.y) if v.x else Vector2i(at.x, r.position.y)) + v * ((span - wide) / 2)
		var n := 0
		while n < 6 and not out.has(at + v * (wide / 2) + u * n): n += 1
		if n == 0 or n == 6: continue   # it opens straight onto the paving
		var e := at + v * (wide - 1) + u * (n - 1)
		add.call(Rect2i(at.min(e), (at - e).abs() + Vector2i.ONE), false)
	return out


# ---------------------------------------------------------------- the ground, and all that is solid (Realms._camps)

static func lay(C: Dictionary) -> void:
	var id: String = C.id; var t := T(id); var c := Vector2(C.x + 0.5, C.z + 0.5)
	for j in range(-HALF, HALF + 1):
		for i in range(-HALF, HALF + 1): Realms._op(C.x + i, C.z + j, Realms.T_HOUSE if maxi(absi(i), absi(j)) == WALL else Realms.T_PLAZA)
	for q: Vector2i in paved(id): Realms._op(C.x + q.x, C.z + q.y, Realms.T_PATH)
	# the walls with their gates (the posts either side of a way 2.8 m wide), and the bridge out of each
	for side: String in Interiors.SIDES:
		var a := -WALL - WT
		for G: Array in t.gates:
			if G[0] != side: continue
			_wall(c, side, a, G[1] - 3.0, WT); a = G[1] + 3.0
			_wall(c, side, G[1] - 3.0, G[1] - 1.4, 1.0); _wall(c, side, G[1] + 1.4, G[1] + 3.0, 1.0)
			for s in [-2.3, 2.3]: _solid(c, _out(side) * (HALF - 0.3) + _along(side) * (G[1] + s), 0.08, 0.08)   # its board's posts
			_bridge(C, Vector2i(_out(side)), Vector2i(_along(side)) * int(G[1]), Vector2i(_along(side)))
		_wall(c, side, a, WALL + WT, WT)
	for q: Array in _towers(id): _round(c, Vector2(q[0], q[1]), q[2])
	for q: Array in t.towers: _round(c, Vector2(q[0], q[1]), float(q[2]) * 1.123)   # (ArchKit's stand on a foot a little wider)
	for b: Array in t.blocks:
		_solid(c, Vector2(b[0], b[1]), b[2], b[3])
		for j in range(ceili(b[1] - b[3] + 0.5), floori(b[1] + b[3] - 0.5) + 1):
			for i in range(ceili(b[0] - b[2] + 0.5), floori(b[0] + b[2] - 0.5) + 1): Realms._op(C.x + i, C.z + j, Realms.T_HOUSE)
	# the houses: walls, doors, furniture
	var L: Array = []
	for i in t.houses.size():
		var h: Dictionary = t.houses[i]; var hall: bool = h.get("id", "") == "hall"; var pid := "y:%s:%d" % [id, i]
		var P := Interiors.plan(pid, C.x + h.rect[0], C.z + h.rect[1], h.rect[2], h.rect[3], h.door, {"set": h.set, "seed": hash(pid), "t": 0.5 if hall else 0.3,
			"ceil": 6.5 if hall else 3.0, "gap": 2.6 if hall else (1.8 if h.has("n") else 1.2)})
		if h.has("fit"): _fit(P, D()[h.fit])
		if h.get("id", "") == "stables":
			for e: Array in HORSES: _solid(Roads.at_in(P, e[0], P.DP - e[1]), Vector2.ZERO, 0.35, 1.1, P.yaw)
		Interiors.stamp_wild(P); L.append(P)
	plans[id] = L
	# what stands about out of doors
	for q: Array in t.kit:
		for b: Array in SOLID.get(q[0], []): _solid(c, Vector2(q[1], q[2]) + Vector2(b[0], b[1]).rotated(-int(q[3]) * PI / 2.0), b[2], b[3], int(q[3]) * PI / 2.0)
	for q: Array in t.props:
		var sz := _size(q)
		if not (q[4] if q.size() > 4 else {}).has("y"): _solid(c, Vector2(q[1], q[2]), sz.x / 2.0, sz.z / 2.0, int(q[3]) * PI / 2.0)
	for q: Array in t.stalls: _solid(c, Vector2(q[0], q[1]), 1.17, 0.62, int(q[2]) * PI / 2.0)
	for q: Array in t.lamps: _solid(c, Vector2(q[0], q[1]), 0.08, 0.08)
	for q: Array in t.flags: _solid(c, Vector2(q[0], q[1]), 0.11, 0.11)
	if t.has("font"): _round(c, Vector2(t.font[0], t.font[1]), 1.85)
	if t.has("altar"):
		_solid(c, Vector2(t.altar[0], t.altar[1]), 1.3, 1.3)
		for s in BRAZIERS: _solid(c, Vector2(t.altar[0], t.altar[1]) + s, 0.43, 0.43)

const BRAZIERS := [Vector2(-2.2, -2.2), Vector2(2.2, -2.2), Vector2(-2.2, 2.2), Vector2(2.2, 2.2)]


static func _solid(c: Vector2, at: Vector2, hx: float, hz: float, yaw := 0.0) -> void:
	Interiors.add_box(Interiors.wild, Wild.WSIZE, Interiors.box_of(c + at, hx, hz, yaw))


## a run of wall along one side, half as thick as `th`
static func _wall(c: Vector2, side: String, a: float, b: float, th: float) -> void:
	var v := _along(side)
	_solid(c, _out(side) * WALL + v * (a + b) / 2.0, (b - a) / 2.0 if v.x else th, th if v.x else (b - a) / 2.0)


## an eight-sided foot, r to its corners
static func _round(c: Vector2, at: Vector2, r: float) -> void:
	for k in 4: _solid(c, at, r * 0.924, r * 0.383, k * PI / 4.0)


## the way out of a gate, 3 tiles wide: over the first chasm if one begins within a few steps, then a stretch with nothing in the way
static func _bridge(C: Dictionary, u: Vector2i, o: Vector2i, v: Vector2i) -> void:
	var at := Vector2i(C.x, C.z) + o
	var pit := func(n: int) -> bool: return [-1, 0, 1].any(func(w: int) -> bool: var q: Vector2i = at + u * n + v * w; return Wild.sp_f(q.x >> 2, q.y >> 2) != 0)
	var n := HALF + 1
	while n < HALF + 9 and not pit.call(n): n += 1
	if not pit.call(n): n = HALF + 1
	while n < 110 and pit.call(n): n += 1
	for k in range(HALF + 1, n + 9):
		for w in range(-2, 3):
			var q := at + u * k + v * w
			if k >= n + 3: Realms._op(q.x, q.y, Realms.T_GRASS, false, true)
			elif absi(w) < 2: Realms._op(q.x, q.y, Realms.T_BRIDGE if Wild.sp_f(q.x >> 2, q.y >> 2) != 0 else Realms.T_PATH)


## the round towers of the walls: [x, z, radius of the shaft], the four corners and one either side of the main gate
static func _towers(id: String) -> Array:
	var out: Array = []; var G: Array = T(id).gates[0]
	for s in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]: out.append([s.x * WALL, s.y * WALL, 2.0])
	for s in [-5.25, 5.25]:
		var q: Vector2 = _out(G[0]) * WALL + _along(G[0]) * (float(G[1]) + s); out.append([q.x, q.y, 2.0])
	return out


static func _size(e: Array) -> Vector3:
	var A: Array = e[4].size if e.size() > 4 and e[4].has("size") else Interiors.data().items[e[0]].size
	return Vector3(A[0], A[1], A[2])


## furniture with a place of its own, for a room that isn't dressed by a set
static func _fit(P: Dictionary, L: Array) -> void:
	for e: Array in L:
		var o: Dictionary = e[4] if e.size() > 4 else {}; var sz := _size(e)
		var k := float(P.DP) - float(e[2]); var at := Roads.at_in(P, float(e[1]), k); var ry := float(P.yaw) + int(e[3]) * PI / 2.0
		P.items.append({"k": e[0], "at": at, "lp": at - (P.pivot as Vector2), "ry": ry, "lry": ry, "size": sz, "solid": sz.y > 0.35 and not o.has("pass") and not o.has("hang"),
			"tier": str(Interiors.data().items[e[0]].get("tier", "potato")), "a": float(e[1]), "kk": k, "q": int(e[3]), "y": float(P.ceil) - HomeKit.FLOOR if o.has("hang") else float(o.get("y", 0.0))})


# ---------------------------------------------------------------- built round you, a piece a frame (YornHolds)

const LOW := -HomeKit.FLOOR   # where furniture stands out of doors, so that its feet touch the ground
const GOLD := Color("#c89a3a")
const STUFF := {"varrowmark": ["varrow_basalt", "varrow_basalt_floor", "varrow_slate", "varrow_iron", "varrow_timber", "varrow_cloth"],
	"saelith": ["saelith_riverstone", "saelith_plaster", "saelith_dome", "saelith_thatch", "saelith_timber", "saelith_cloth"]}


static func build(g, id: String, n: Node3D) -> void:
	var w := Node3D.new(); w.name = "by_the_world"; w.position = -n.position; n.add_child(w)
	var L: Array[Callable] = []; var t := T(id); var V := {"n": n, "w": w, "L": L, "horses": []}
	for nm: String in STUFF[t.side]: L.append(YornKingdoms.material.bind(nm))   # its textures first: all of them in one frame was a stumble at the gate
	L.append_array([_walls.bind(id, n), _models.bind(id, n), _paving.bind(g, id, n)])
	for i in t.houses.size(): L.append(_house.bind(g, id, V, i))
	L.append_array([_doors.bind(id), _palace.bind(id, V), _posts.bind(id, n), _holy.bind(id, n), _signs.bind(id, n)])
	for k in 3: L.append(_props.bind(id, n, k))
	for i in t.houses.size():
		if Roads.SHOPK.has(t.houses[i].get("id", "")): L.append(_trade.bind(g, id, V, i))
	for e: Array in HORSES if t.side == "saelith" else []: L.append(_horse.bind(g, id, V, e))
	L.append(_streets.bind(g, id))
	for i in t.houses.size():
		if t.houses[i].has("say"): L.append(_resident.bind(g, id, V, i))
	L.append(_walkers.bind(g, id, V))
	_live[id] = V


static func unbuild(g, id: String) -> void:
	if not _live.has(id): return
	g.yorn.drop(_live[id].n); _live.erase(id)
	g.roads.crowds.erase("y:" + id); Interiors.drop("y:" + id); Interiors.forget_streets("y:" + id)


static func tick(g, id: String, dt: float) -> void:
	var V: Dictionary = _live.get(id, {})
	if V.is_empty(): return
	var L: Array[Callable] = V.L; var t0 := Time.get_ticks_msec()
	while not L.is_empty() and (g.turn() or (g.veil.visible and Time.get_ticks_msec() - t0 < 30)): (L.pop_front() as Callable).call()   # (in the dark you step through: as much as fits, so that it stands when you can see again)
	for R: Dictionary in V.horses:
		if R.root.global_position.distance_to(Vector3(g.player.x, 0, g.player.z)) < 45.0: Mounts.anim(R, dt, 0.0, "idle", g.time)


static func _water() -> Material:
	var m := StandardMaterial3D.new(); m.albedo_color = Color("#4a7890"); m.roughness = 0.12; m.metallic = 0.25; return m


static func _style(id: String) -> Dictionary: return ArchKit.style(str(T(id).side))
static func _at(q: Vector2, y := 0.0) -> Vector3: return Vector3(q.x, y, q.y)


## a model of the kit in this crown's stone; a gate without its shut door and its plain cloth
static func _k(m: String, id: String) -> Mesh:
	var sw := WHITE if T(id).side == "saelith" else {}
	return YornKingdoms.mesh(m, "intact", sw.merged({"varrow_cloth": ""}, true), AABB(Vector3(-1.405, -0.1, -1.2), Vector3(2.81, 4.05, 2.4))) if m == "varrow_gate" else YornKingdoms.mesh(m, "intact", sw)


## the walls, their towers, and the gates, which stand open: each leaf is folded back against its post
static func _walls(id: String, n: Node3D) -> void:
	var t := T(id); var st := _style(id); var wall: Array = []; var gate: Array = []; var leaf: Array = []
	for side: String in Interiors.SIDES:
		var O: Array = t.gates.filter(func(G: Array) -> bool: return G[0] == side).map(func(G: Array) -> float: return float(G[1]))
		for k in range(1 - WALL, WALL, 2):
			if not O.any(func(o: float) -> bool: return absf(k - o) < 3.0): wall.append(ArchKit.xf(_at(_out(side) * WALL + _along(side) * k), _yaw(side), Vector3.ONE + _at(_along(side) * 0.031)))   # (a finger longer: its rounded ends go into the next piece, or there is a line down the wall every two metres)
		for o: float in O:
			var X := ArchKit.xf(_at(_out(side) * WALL + _along(side) * o), _yaw(side)); gate.append(X)
			for s in [-2.2, 2.2]: leaf.append(X * Transform3D(Basis.from_scale(Vector3(1.36, 3.8, 0.08)), Vector3(s, 1.9, -1.06)))
	ArchKit.multi(n, _k("varrow_wall", id), wall, null, false)
	ArchKit.multi(n, _k("varrow_gate", id), gate, null, false)
	ArchKit.multi(n, ArchKit.box_mesh(Vector3.ONE), leaf, YornKingdoms.material("varrow_iron" if t.side == "varrowmark" else "saelith_timber", Color.WHITE, false), false)
	var tw := _towers(id)
	if t.side == "varrowmark":
		ArchKit.multi(n, YornKingdoms.mesh("varrow_tower", "intact", {"varrow_iron": ""}), tw.map(func(q: Array) -> Transform3D: return ArchKit.xf(Vector3(q[0], 0, q[1]))), null, false)
		var slit: Array = []   # its arrow slits, dark and on the outer sides (the model's shone like tin, all toward the south)
		for q: Array in tw:
			for side: String in Interiors.SIDES:
				if _out(side).dot(Vector2(q[0], q[1])) > WALL - 1.0: slit.append_array([3.0, 6.0].map(func(y: float) -> Transform3D: return ArchKit.xf(Vector3(q[0], y, q[1]) + _at(_out(side) * 1.97), _yaw(side))))
		ArchKit.multi(n, ArchKit.box_mesh(Vector3(0.13, 0.9, 0.12)), slit, HouseKit.mat("ladder", Color("#17130f")), false)
	else:
		for q: Array in tw: ArchKit.tower(n, Vector3(q[0], 0, q[1]), float(q[2]) / 1.123, 7.6, st)
	for G: Array in t.gates: YornHolds.banner(n, t.side, _at(_out(G[0]) * (WALL + 1.0) + _along(G[0]) * float(G[1]), 5.15), _yaw(G[0]), 2.2)   # the crown's banners over each gate, and either side of the main one
	for q: Array in tw.slice(4): YornHolds.banner(n, t.side, _at(Vector2(q[0], q[1]) + _out(t.gates[0][0]) * 2.12, 7.4), _yaw(t.gates[0][0]), 3.6)


## the streets and squares, with a kerb wherever the paving ends at open ground
static func _paving(g, id: String, n: Node3D) -> void:
	var at := paved(id); var st := _style(id); var C := YornWar.camp(id); var lay := {1: [], 2: []}; var kerb: Array = []
	for q: Vector2i in at:
		lay[at[q]].append(Transform3D(Basis(), Vector3(q.x, 0.025, q.y)))
		for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var o := q + d
			if at.has(o) or maxi(absi(o.x), absi(o.y)) >= WALL or g.wild.tile(C.x + o.x, C.z + o.y) != Wild.T_PLAZA: continue
			if d.x: kerb.append(Transform3D(Basis.from_scale(Vector3(0.26, 0.22, 0.98)), Vector3(q.x + d.x * 0.63, 0, q.y)))   # (a joint between any two)
			else:   # (along x a finger higher, and round the outer corners)
				var a := 0.5 if at.has(q + Vector2i(-1, 0)) else 0.76; var b := 0.5 if at.has(q + Vector2i(1, 0)) else 0.76
				kerb.append(Transform3D(Basis.from_scale(Vector3(a + b - 0.02, 0.24, 0.26)), Vector3(q.x + (b - a) / 2.0, 0, q.y + d.y * 0.63)))
	var pm := PlaneMesh.new(); pm.size = Vector2.ONE
	ArchKit.multi(n, pm, lay[1], ArchKit.mat(st.street, Color(str(st.street_tint)))); ArchKit.multi(n, pm, lay[2], ArchKit.mat(st.plaza, Color(str(st.plaza_tint))))
	if ArchKit.on("kerbs"): ArchKit.multi(n, ArchKit.box_mesh(Vector3.ONE), kerb, ArchKit.smat(st, "trim"))


## the closed models of the crown's kit: the palace behind the hall, the fields, a watchtower
static func _models(id: String, n: Node3D) -> void:
	var by := {}
	for q: Array in T(id).kit: by.get_or_add(q[0], []).append(ArchKit.xf(Vector3(q[1], 0, q[2]), int(q[3]) * PI / 2.0, Vector3(q[4], q[5], q[6])))
	for m: String in by: ArchKit.multi(n, _k(m, id), by[m], null, false)
	var pm := PlaneMesh.new(); pm.size = Vector2(5.7, 5.7)   # reeds stand in water
	ArchKit.multi(n, pm, by.get("saelith_reed_farm", []).map(func(X: Transform3D) -> Transform3D: return X.translated(Vector3(0, 0.07, 0))), _water())


## one house
static func _house(g, id: String, V: Dictionary, i: int) -> void:
	var h: Dictionary = T(id).houses[i]; var P: Dictionary = plans[id][i]; var side: String = T(id).side; var st := _style(id); var hid: String = h.get("id", "")
	var o := {"style": side, "iron": side == "varrowmark"}
	if hid == "hall":
		P.wool = Color(str(YornWar.kd(side).col))
		o.merge({"stone": true, "h": 6.6, "rise": 5.2, "door_h": 2.95, "windows": false, "chimney": false, "lamp": false, "floor": ArchKit.mat(st.floor, Color(str(st.floor_tint))),
			"roof_key": st.roof, "roof_tint": Color(str(st.roof_tint))})
	Interiors.add("y:" + id, Interiors.shell(V.w, P, 0.0, o))
	if h.has("n") and hid != "inn": g.roads._sign(V.w, P, 0.0, h.n, Color("#f0d08a"))


const HORSES := [[-2.4, 2.1, "#6a4a30", "#2a1c14"], [2.4, 2.1, "#b8b0a4", "#6a645c"]]   # in the stables: across, from the back wall, coat, mane

static func _horse(g, id: String, V: Dictionary, e: Array) -> void:
	for P: Dictionary in plans[id]:
		if not P.items.any(func(it: Dictionary) -> bool: return it.k == "tub"): continue
		var R := Mounts.model(Mounts.roll("horse", {"coat": e[2], "mane": e[3], "size": 1.0}), g)
		R.root.position = _at(Roads.at_in(P, e[0], P.DP - e[1]), 0.06); R.root.rotation.y = float(P.yaw) + PI; V.w.add_child(R.root); V.horses.append(R)


## the hall's own way in: Aldmoor's tall doors under a carved porch, in the stone of this palace, without the gold sun and crest
## of Aldmoor over them
static func _doors(id: String) -> void:
	var H: Dictionary = Interiors.houses["y:" + id][0]; var P: Dictionary = H.P; var nv: Vector2 = P.nv; var st := _style(id); var f: Vector2 = (P.door as Vector2) + nv * float(P.t) / 2.0
	for l: Dictionary in H.doors[0].leaves: l.node.queue_free()
	var par: Node3D = (H.node as Node3D).get_parent(); var M := DoorKit.model(par, "castle_doors", _at(f), float(P.yaw) + PI)
	for mi: MeshInstance3D in M.node.find_children("*", "MeshInstance3D", true, false):
		var wear: Array = range(mi.mesh.get_surface_count()).map(func(s: int) -> Array: return [str(mi.mesh.surface_get_material(s).resource_name), mi.get_surface_override_material(s)])
		if mi.name == "castle_entry":   # (made anew, without its simpler shapes for far off: on pale stone they showed as black slivers from lantern to lantern)
			var m := ArrayMesh.new()
			for s in wear.size():
				if not wear[s][0].begins_with("gold"): m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, mi.mesh.surface_get_arrays(s))
			mi.mesh = m; wear = wear.filter(func(w: Array) -> bool: return not w[0].begins_with("gold"))
		for s in wear.size(): mi.set_surface_override_material(s, ArchKit.smat(st, "trim") if wear[s][0].begins_with("stone") else wear[s][1])
	H.doors = [DoorKit.hinged(P.door, nv, [{"node": M.leaves[0], "base": 0.0, "s": -1.0}, {"node": M.leaves[1], "base": 0.0, "s": 1.0}])]


## what rises over the hall: its two side towers, the palace's own, and the crown's banners down the front
static func _palace(id: String, V: Dictionary) -> void:
	var n: Node3D = V.n; var t := T(id); var st := _style(id); var P: Dictionary = plans[id][0]; var nv: Vector2 = P.nv; var yaw: float = P.yaw
	for q: Array in t.towers: ArchKit.tower(n, Vector3(q[0], 0, q[1]), q[2], q[3], st.merged(q[4], true))
	for q: Array in t.towers.slice(0, 2): YornHolds.banner(n, t.side, _at(Vector2(q[0], q[1]) + nv * 2.2, 11.0), yaw, 5.0)
	var f: Vector2 = (P.door as Vector2) + nv * (float(P.t) / 2.0 + 0.12) - _mid(id)
	for a in [-5.0, 5.0]: YornHolds.banner(n, t.side, _at(f + (P.u as Vector2) * a, 6.0), yaw, 4.2)
	YornHolds.banner(n, t.side, _at(f + nv * 0.8, 6.1), yaw, 1.7)   # and one on the porch, where Aldmoor's crest was
	var rose := Node3D.new(); rose.position = _at(f - nv * 0.1, 8.9); rose.rotation = Vector3(PI / 2.0, yaw, 0); n.add_child(rose)   # the great window in the gable
	for e: Array in [[1.05, 0.1, 24, "glass"], [0.22, 0.2, 12, "trim"]]:
		var mi := MeshInstance3D.new(); var cy := CylinderMesh.new(); cy.top_radius = e[0]; cy.bottom_radius = e[0]; cy.height = e[1]; cy.radial_segments = e[2]; mi.mesh = cy; mi.material_override = ArchKit.smat(st, e[3]); rose.add_child(mi)
	var tm := TorusMesh.new(); tm.inner_radius = 0.98; tm.outer_radius = 1.3; tm.rings = 32; tm.ring_segments = 6
	var ring := MeshInstance3D.new(); ring.mesh = tm; ring.material_override = ArchKit.smat(st, "trim"); rose.add_child(ring)
	ArchKit.multi(rose, ArchKit.box_mesh(Vector3(0.09, 0.14, 2.1)), range(4).map(func(k: int) -> Transform3D: return Transform3D(Basis(Vector3.UP, k * PI / 4.0), Vector3.ZERO)), ArchKit.smat(st, "trim"), false)
	var run := Roads.at_in(P, 0.0, P.DP - 10.7); var u: Vector2 = (P.u as Vector2).abs(); var K := YornWar.kd(t.side)   # the long carpet in the crown's colour, from the doors to the dais
	for e: Array in [[0.0, 2.6, 0.07, Color(str(K.col))], [-1.08, 0.12, 0.074, GOLD], [1.08, 0.12, 0.074, GOLD]]:
		var at := run + u * float(e[0]); HouseKit._box(V.w, Vector3(u.x * float(e[1]) + u.y * 15.3, 0.02, u.y * float(e[1]) + u.x * 15.3), _at(at, e[2]), Art.cloth("linen", e[3]))
	for q: Array in D().banners:   # and inside
		for c: GeometryInstance3D in YornHolds.banner(V.w, t.side, _at(Roads.at_in(P, q[0], P.DP - q[1]), q[3]), yaw + int(q[2]) * PI / 2.0, q[4]).get_children(): c.visibility_range_end = 50.0


## posts and what hangs on them: the stalls' awnings, the street lamps, the banner poles, the yard's sand and its rail
static func _posts(id: String, n: Node3D) -> void:
	var t := T(id); var post: Array = []; var top := {}
	var add := func(x: float, z: float, h: float, w := 0.1) -> void: post.append(Transform3D(Basis.from_scale(Vector3(w, h, w)), Vector3(x, h / 2.0, z)))
	for q: Array in t.stalls:
		var X := ArchKit.xf(Vector3(q[0], 0, q[1]), int(q[2]) * PI / 2.0)
		for c in [Vector2(-1.1, -0.55), Vector2(1.1, -0.55), Vector2(-1.1, 0.55), Vector2(1.1, 0.55)]:
			var v := X * Vector3(c.x, 0, c.y); add.call(v.x, v.z, 2.35 if c.y < 0.0 else 2.1)
		top.get_or_add(q[3], []).append_array([X * Transform3D(Basis(Vector3.RIGHT, 0.15) * Basis.from_scale(Vector3(2.7, 0.05, 1.75)), Vector3(0, 2.26, 0.1)),   # the cloth, and what hangs down of it at the front and the back
			X * Transform3D(Basis.from_scale(Vector3(2.7, 0.3, 0.04)), Vector3(0, 2.0, 0.96)), X * Transform3D(Basis.from_scale(Vector3(2.7, 0.24, 0.04)), Vector3(0, 2.29, -0.76))])
	for q: Array in t.lamps:
		add.call(q[0], q[1], 2.4, 0.12); HouseKit.lantern(n, Vector3(q[0], 2.54, q[1]))
		if Interiors.tier_n() >= 2:
			var l := OmniLight3D.new(); l.light_color = Color("#ffc070"); l.light_energy = 0.9; l.omni_range = 7.0; l.position = Vector3(q[0], 2.6, q[1])
			l.distance_fade_enabled = true; l.distance_fade_begin = 30.0; l.distance_fade_length = 10.0; n.add_child(l)
	for q: Array in t.flags:
		add.call(q[0], q[1], 7.0, 0.16); YornHolds.banner(n, t.side, Vector3(q[0], 6.7, q[1] + 0.12) if int(q[2]) == 0 else Vector3(q[0] + 0.12, 6.7, q[1]), int(q[2]) * PI / 2.0, 3.8)
	var r: Array = t.sand; var sand := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(r[2], r[3]); sand.mesh = pm
	sand.material_override = HouseKit.mat("world/sand", Color("#b0a08a"), true); sand.position = Vector3(r[0] + r[2] / 2.0, 0.02, r[1] + r[3] / 2.0); n.add_child(sand)
	ArchKit.multi(n, ArchKit.box_mesh(Vector3.ONE), post, HouseKit.mat("ladder", Color(str(_style(id).timber))), false)
	for c: String in top: ArchKit.multi(n, ArchKit.box_mesh(Vector3.ONE), top[c], Art.cloth("linen", Color(c)), false)


## what stands about: the yard's dummies and butts, the stalls' counters, barrels, crates and hay
static func _props(id: String, n: Node3D, third: int) -> void:
	var A: Array = T(id).props.duplicate()
	for q: Array in T(id).stalls:   # a counter with goods from end to end
		A.append(["counter", q[0], q[1], q[2], {"top": q[4]}])
		if Interiors.tier_n() == 0: continue   # (Low has no models for them, only boxes)
		for e: Array in [[-0.62, q[5]], [0.62, q[6]]]: A.append(["top_" + e[1], q[0] + e[0], q[1], q[2], {"y": 0.86, "size": [1, 1, 1]}])   # (0.86: a counter's top)
	var L: Array = A.slice(A.size() * third / 3, A.size() * (third + 1) / 3).map(func(q: Array) -> Dictionary:
		var o: Dictionary = q[4] if q.size() > 4 else {}
		return {"k": q[0], "size": _size(q), "xf": ArchKit.xf(Vector3(q[1], float(o.get("y", 0.0)) + LOW, q[2]), int(q[3]) * PI / 2.0, Vector3.ONE * float(o.get("k", 1.0)))}.merged({"top": o.top} if o.has("top") else {}))
	Interiors.furniture(n, L, {"seed": hash(id) + third, "wool": Color(str(YornWar.kd(T(id).side).col))})


## each crown's holy place on its great square: the Forge altar with its fires, the font of river water
static func _holy(id: String, n: Node3D) -> void:
	var t := T(id); var st := _style(id); var stone := ArchKit.smat(st, "stone"); var trim := ArchKit.smat(st, "trim")
	if t.has("altar"):
		var c := Vector3(t.altar[0], 0, t.altar[1])
		HouseKit._box(n, Vector3(2.6, 0.4, 2.6), c + Vector3(0, 0.2, 0), stone); HouseKit._box(n, Vector3(1.8, 0.55, 1.8), c + Vector3(0, 0.675, 0), trim)
		for s: Vector2 in BRAZIERS: HouseKit.brazier(n, c + _at(s), 7.5, st.stone)
	if not t.has("font"): return
	var f := Vector3(t.font[0], 0, t.font[1]); var water := _water()
	for e: Array in [[1.85, 1.72, 0.2, 0.0, stone], [1.7, 1.7, 0.62, 0.0, trim], [1.5, 1.5, 0.012, 0.62, water], [0.3, 0.22, 1.5, 0.6, trim], [0.25, 0.85, 0.34, 2.0, stone], [0.74, 0.74, 0.012, 2.34, water], [0.12, 0.08, 0.7, 2.3, trim]]:   # foot and head radius, how high, from where
		var mi := MeshInstance3D.new(); var cy := CylinderMesh.new(); cy.bottom_radius = e[0]; cy.top_radius = e[1]; cy.height = e[2]; cy.radial_segments = 8 if e[0] > 1.0 else 20
		mi.mesh = cy; mi.material_override = e[4]; mi.position = f + Vector3(0, e[3] + e[2] / 2.0, 0); mi.rotation.y = PI / 8.0; n.add_child(mi)


## over the road before each gate: whose city this is
static func _signs(id: String, n: Node3D) -> void:
	var K := YornWar.kd(T(id).side)
	for G: Array in T(id).gates:
		Signs.posted(n, "%s\nheld by %s" % [YornWar.hold_name(id), K.n], _at(_out(G[0]) * (HALF - 0.3) + _along(G[0]) * float(G[1])), _yaw(G[0]), Color(str(K.ink)).lightened(0.35), 4.4)


## the two cities on the horizon, long before they stand: the same shapes a finger smaller (World2._far_boxes, whose makers these are)
static func far(put: Callable, box: Callable, house: Callable, cap: Callable) -> void:
	for id: String in IDS:
		var c := _mid(id); var t := T(id); var st := _style(id); var F: Dictionary = st.far
		for i in plans[id].size(): house.call(plans[id][i], st, F.house if i > 0 else F.stone, {} if i > 0 else {"h": 6.6, "rise": 5.2, "stone": true})
		for side: String in Interiors.SIDES:
			var a := -float(WALL); var v := _along(side); var O: Array = t.gates.filter(func(G: Array) -> bool: return G[0] == side).map(func(G: Array) -> float: return float(G[1])); O.append(WALL + 3.0)
			for o: float in O:
				var q := c + _out(side) * WALL + v * (a + o - 3.0) / 2.0; var l := o - 3.0 - a
				box.call(q.x, q.y, l if v.x else 0.8, 3.9, 0.8 if v.x else l, F.wall); a = o + 3.0
		var tw := _towers(id).map(func(q: Array) -> Array: return [q[0], q[1], 1.65, 8.9 if t.side == "varrowmark" else 7.6, {"cap": "battlement"} if t.side == "varrowmark" else {}])
		for q: Array in tw + t.towers.map(func(w: Array) -> Array: return [w[0], w[1], w[2] * 0.91, w[3], w[4]]):
			var s := st.merged(q[4], true); put.call("drum", Vector3(c.x + q[0], q[3] / 2.0 - 1.0, c.y + q[1]), Vector3(q[2], q[3] + 2.0, q[2]), F.old if q[4].has("id") else F.stone); cap.call(c.x + q[0], q[3], c.y + q[1], q[2] * 1.05, s)
		for q: Array in t.far: put.call(q[0], Vector3(c.x + q[1], q[2], c.y + q[3]), Vector3(q[4], q[5], q[6]), F[q[8]], int(q[7]) * PI / 2.0)


# ---------------------------------------------------------------- its people

## a shop or the inn: its keeper behind the counter, its sign over the door, the same pages the kingdoms' shops open
static func _trade(g, id: String, V: Dictionary, i: int) -> void:
	var h: Dictionary = T(id).houses[i]; var P: Dictionary = plans[id][i]; var inn: bool = h.id == "inn"; var k: Dictionary = Roads.SHOPK[h.id]; var nm: String = h.n if inn else k.n
	g.roads._sign(V.w, P, 0.0, nm, Color("#ffb060") if inn else Color(k.c).lerp(Color("#f0d08a"), 0.3))
	var S := Roads.keeper_spots(P); var who := "innkeeper" if inn else nm.to_lower().replace(" ", "_")
	var f: Folk = g.roads._folk(V.w, k.folk, "#7a4a2a" if inn else ["#5a4a2a", "#3a6a3a", "#2a3a6a", "#6a2a2a"][absi(hash(P.id)) % 4], "#e8c070" if inn else "#e0c890", _at(S.keeper, 0.06), 1.0, who)
	f.rotation.y = float(S.ry); f.activity = "work"
	if not inn: f.work_hint = "shopkeeper"
	var sh := {"sk": h.id, "bk": "shattered", "k": Realms.K.keys()[0], "id": P.id, "name": nm if inn else nm + " of " + YornWar.hold_name(id)}; var job: String = ("the innkeeper of " if inn else "the ") + sh.name
	g.yorn.stations.append({"own": V.n, "key": "yshop", "n": sh.name, "x": S.you.x, "z": S.you.y, "camp": id, "node": f, "r": WorkRooms.REACH, "still": true,
		"ask": "rest at " + nm if inn else "trade with the " + nm.to_lower(), "talk": {"key": "shop:" + str(P.id), "name": job, "extra": {"job": job}},
		"go": func() -> void: g.stations.tshop = sh; g.stations.open("inn" if inn else "tshop")})


## its streets as its people walk them: worked out once, before anybody has to go home
static func _streets(g, id: String) -> void:
	var c := _walk(id)
	Interiors.street_path(g.wild, Vector2(c), Vector2(c), Rect2i(c - Vector2i(27, 27), Vector2i(55, 55)), "y:" + id)


## the middle of the streets they stroll
static func _walk(id: String) -> Vector2i: var C := YornWar.camp(id); return Vector2i(C.x + int(T(id).walk[0]), C.z + int(T(id).walk[1]))


## who lives in a house and is at home in it day and night (Roads._town_folk): at work, at table, in bed
static func _resident(g, id: String, V: Dictionary, i: int) -> void:
	var t := T(id); var h: Dictionary = t.houses[i]; var H: Dictionary = Interiors.houses["y:" + id][i]; var key := "home:%s:%d" % [id, i]
	var before: int = t.houses.slice(0, i).filter(func(q: Dictionary) -> bool: return q.get("g", "") == h.g).size()
	var v := {"x": 0.0, "z": 0.0, "ry": 0.0, "key": key, "name": str(t.names[h.g][before]), "vis": true, "asleep": false, "i": -1, "hi": i, "ri": 0, "kid": false, "mode": "in", "path": [], "w": 0.0,
		"tx": 0.0, "tz": 0.0, "pose": "", "watch": [], "stay": true, "extra": {"job": "%s of %s" % [h.job, YornWar.hold_name(id)], "g": h.g, "age": "adult", "who": {"lines": h.say}}}
	if h.get("id", "") == "stables": v.post = Roads.at_in(H.P, 0.0, H.P.DP - 3.4); v.post_ry = H.P.yaw
	var sp: Dictionary = g.roads._home_spot(v, H, g.roads._hour()); v.x = sp.at.x; v.z = sp.at.y
	v.node = g.roads._folk(V.w, "robe" if h.set in ["k_healer", "k_elder"] else "villager", Roads.CROWDC[i % Roads.CROWDC.size()], "", _at(sp.at, 0.06), 1.0, h.g, hash(key))
	_crowd(g, id).append(v); (H.res as Array).append(v)


static func _crowd(g, id: String) -> Array:
	var c := _walk(id); var y := "y:" + id
	return g.roads.crowds.get_or_add(y, {"list": [], "c": Vector2(c), "r": float(T(id).walk[2]), "town": {"id": y, "x": c.x, "z": c.y, "bk": "yorn", "name": YornWar.hold_name(id)}}).list


## the few who walk its streets by day and sleep in its houses; a merchant and a scholar lodge at the inn (Roads.town_crowd)
static func _walkers(g, id: String, V: Dictionary) -> void:
	var t := T(id); var old := _crowd(g, id); var C: Dictionary = g.roads.crowds["y:" + id].town; var live := {}; var L := [0, 1, 4]; var names := {}
	for i in t.houses.size():
		if t.houses[i].get("id", "") == "inn": live[str(i)] = [2, 3]
		elif t.houses[i].has("out"): live[str(i)] = range(int(t.houses[i].out)).map(func(_k: int) -> int: return L.pop_front())
	for s: String in t.names: names[s] = t.names[s].slice(t.houses.filter(func(q: Dictionary) -> bool: return q.get("g", "") == s).size())
	g.roads.town_crowd(C, V.w, {"crowd": 5, "live": live, "names": {"yorn": names}, "wander": [0.0, 0.0, float(t.walk[2])], "ri0": 1})
	g.roads.crowds["y:" + id].list.append_array(old)
