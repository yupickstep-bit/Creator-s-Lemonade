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


## what is paved, in tiles from the middle: {tile: true}, and as [Rect2i, is it a square]: the streets, the squares, the way
## through each gate and from each door
static func paved(id: String) -> Dictionary:
	var t := T(id); var out := {"at": {}, "rects": []}
	var add := func(r: Rect2i, sq: bool) -> void:
		out.rects.append([r, sq])
		for j in range(r.position.y, r.end.y):
			for i in range(r.position.x, r.end.x): out.at[Vector2i(i, j)] = true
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
		while n < 6 and not out.at.has(at + v * (wide / 2) + u * n): n += 1
		if n == 0 or n == 6: continue   # it opens straight onto the paving
		var e := at + v * (wide - 1) + u * (n - 1)
		add.call(Rect2i(at.min(e), (at - e).abs() + Vector2i.ONE), false)
	return out


# ---------------------------------------------------------------- the ground, and all that is solid (Realms._camps)

static func lay(C: Dictionary) -> void:
	var id: String = C.id; var t := T(id); var c := Vector2(C.x + 0.5, C.z + 0.5)
	for j in range(-HALF, HALF + 1):
		for i in range(-HALF, HALF + 1): Realms._op(C.x + i, C.z + j, Realms.T_HOUSE if maxi(absi(i), absi(j)) == WALL else Realms.T_PLAZA)
	for q: Vector2i in paved(id).at: Realms._op(C.x + q.x, C.z + q.y, Realms.T_PATH)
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


## a way out of a gate, 3 tiles wide: a bridge over the chasm as far as there is one, then a stretch with nothing in the way
static func _bridge(C: Dictionary, u: Vector2i, o: Vector2i, v: Vector2i) -> void:
	var at := Vector2i(C.x, C.z) + o; var n := HALF + 1
	while n < 110 and Wild.sp_f((at + u * n).x >> 2, (at + u * n).y >> 2) != 0: n += 1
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
	var A: Array = (e[4] if e.size() > 4 else {}).get("size", Interiors.data().items[e[0]].size)
	return Vector3(A[0], A[1], A[2])


## furniture with a place of its own, for a room that isn't dressed by a set
static func _fit(P: Dictionary, L: Array) -> void:
	for e: Array in L:
		var o: Dictionary = e[4] if e.size() > 4 else {}; var sz := _size(e)
		var k := float(P.DP) - float(e[2]); var at := Roads.at_in(P, float(e[1]), k); var ry := float(P.yaw) + int(e[3]) * PI / 2.0
		P.items.append({"k": e[0], "at": at, "lp": at - (P.pivot as Vector2), "ry": ry, "lry": ry, "size": sz, "solid": sz.y > 0.35 and not o.has("pass") and not o.has("hang"),
			"tier": str(Interiors.data().items[e[0]].get("tier", "potato")), "a": float(e[1]), "kk": k, "q": int(e[3]), "y": float(P.ceil) - HomeKit.FLOOR if o.has("hang") else float(o.get("y", 0.0))})


static func build(_g, _id: String, _n: Node3D) -> void: pass
static func unbuild(_g, _id: String) -> void: pass
static func tick(_g, _id: String, _dt: float) -> void: pass
