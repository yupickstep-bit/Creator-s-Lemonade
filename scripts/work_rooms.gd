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
##   "wand", "bank"), trade (TRADES: whose goods), keepers (Array of offsets across the room; default [0]), light (lamp colour)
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
	var sboxes: Array = solid_boxes(P, kind, ks, str(o.get("trade", ""))) if wt < 1.0 else []
	var keepers: Array = []; var spots: Array = []
	var front := maxf(0.0, kcount - 1.0 if kcount >= 0.0 and kind != "stairs" else kback - 1.4)   # you stand at the counter, not by the door
	for a in ks:
		var q := pos(P, float(a), kback - (0.3 if kcount >= 0.0 and kind != "stairs" else 0.0))   # at the counter, hands on it
		keepers.append(Vector3(q.x, y0 + 0.06, q.y))   # on the floor boards
		spots.append(pos(P, float(a), front))
	var face: float = atan2(nv.x, nv.y)   # looking out through the doorway
	var ry: float = P.ry
	var iron := HouseKit.mat("trim", Color("#5a5c62"))
	var tn := Interiors.tier_n()
	Interiors.furniture(n, furnishing(P, kind, ks, str(o.get("trade", ""))).filter(func(it): return tn >= 2 or it.k != "rug").map(func(it):
		var q := pos(P, it.a, it.kk)
		return it.merged({"xf": Transform3D(Basis(Vector3.UP, ry + float(it.get("turn", 0.0))), Vector3(q.x, y0, q.y))})), {"seed": hash(str(o.get("sign", "")))})
	match kind:
		"smith":   # the forge's glow
			var fq := pos(P, float(P.inner) / 2.0 - 0.5, kback)
			if absf(float(P.inner) / 2.0 - 0.5 - float(ks[0])) > 0.6:
				var fl := OmniLight3D.new(); fl.light_color = Color("#ff8a3a"); fl.light_energy = 1.1; fl.omni_range = 3.5; fl.position = Vector3(fq.x, y0 + 1.3, fq.y); n.add_child(fl)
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
	return {"plan": P, "keepers": keepers, "spots": spots, "solid": solid, "boxes": sboxes, "face": face, "door": Vector2(B.x, B.z), "room": P.room, "node": n}


## what stands in each trade's shop: the goods on its back shelves (in turn), what lies on its counter (in turn)
const TRADES := {"shop": [["general", "food", "cloth"], ["general", "food"]], "enchant": [["arcane", "potion", "books"], ["arcane"]], "gamble": [["potion", "coin", "home"], ["cards"]],
	"bank": [["coin", "books", "gem"], ["coin", "books"]], "trophies": [["books", "maps", "general"], ["books"]], "wshop": [["wands", "arcane", "wands", "books"], ["wands", "gem"]],
	"guild": [["maps", "books", "general"], ["books", "map"]], "cart": [["maps", "books"], ["map", "books"]], "stable": [["tack", "general"], []], "wsmith": [["arms"], ["smith", "arms"]], "armorer": [["armour"], ["armour", "smith"]]}
## along the side walls between the door and the counter: [kind, side (-1 left, 1 right as you come in), rows in, goods]
const ALONG := {"shop": [["crates", -1, 1.5], ["barrel", -1, 2.6], ["sacks", 1, 1.5], ["shelf", 1, 3.0, "food"]], "enchant": [["cauldron", -1, 2.0], ["gemcase", 1, 1.6], ["plant", 1, 2.9]],
	"gamble": [["cupboard", -1, 1.6], ["barrel", -1, 2.7], ["bench", 1, 2.0]], "wshop": [["gemcase", -1, 1.6], ["shelf", -1, 3.2, "arcane"]], "guild": [["wrack", -1, 1.6], ["armstand", -1, 3.0], ["bench", 1, 1.6], ["cupboard", 1, 3.0]],
	"cart": [["chest", -1, 1.3], ["plant", 1, 1.2]], "stable": [["sacks", -1, 1.5], ["barrel", -1, 2.7], ["rack", 1, 2.0]], "wsmith": [["wrack", 1, 1.7], ["armstand", 1, 3.1]], "armorer": [["armstand", -1, 1.3], ["armstand", -1, 2.3], ["armstand", -1, 3.3], ["wrack", 1, 1.8]]}


## the furniture of one room: [{k, size, a (across), kk (rows in from the door), goods, top, turn}], facing the door. The
## counter (table, bench) is on the row in front of the keeper, a tile clear at either end; the shelves stand flat against
## the back wall behind them (no more than 0.25 m deep, so they need not be solid); the rest are ("solid")
static func furnishing(P: Dictionary, kind: String, ks: Array, trade: String) -> Array:
	var L: Array = []
	var T: Array = TRADES.get(trade, TRADES.shop)
	var kback := float(int(P.rows) - 1)
	var half_in: float = float(P.inner) / 2.0
	var add := func(k: String, size: Array, a: float, kk: float, o := {}) -> void:
		L.append({"k": k, "size": Vector3(size[0], size[1], size[2]), "a": a, "kk": kk, "goods": "general", "solid": true}.merged(o, true))
	if int(P.rows) >= 3 and kind != "stairs":
		var offs: Array = row_offsets(P).filter(func(a): return absf(a) <= half_in - 1.0 + 0.01)
		if offs.is_empty(): offs = [0.0]
		var ln: float = float(offs[-1]) - float(offs[0]) + 0.96
		var ck: String = {"table": "table", "smith": "workbench"}.get(kind, "counter")
		var cn := maxi(1, roundi(ln / {"table": 1.4, "workbench": 1.6}.get(ck, 2.0)))
		for i in cn:
			var tp: Array = T[1]
			add.call(ck, [ln / cn, 0.78 if ck == "table" else 0.9 if ck == "workbench" else 1.0, 0.68], (float(offs[0]) + float(offs[-1])) / 2.0 + ln / cn * (i - (cn - 1) / 2.0), kback - 1.0, {"top": tp[i % tp.size()] if not tp.is_empty() else ""})
	var kw: float = float(P.deep) - 2.0 * float(P.t) - 0.5   # the back wall's inner face
	if kind in ["counter", "desk", "wand", "bank", "maps", "table"]:
		var n := int((float(P.inner) - 0.3) / 1.25)
		for i in n: add.call("shelf", [1.2, 1.8, 0.24], (i - (n - 1) / 2.0) * (float(P.inner) - 0.3) / n, kw - 0.125, {"solid": false, "goods": T[0][i % (T[0] as Array).size()]})
	match kind:
		"smith":   # a forge in the back corner, the anvil by the keeper, blades or armour on the back wall
			if absf(half_in - 0.5 - float(ks[0])) > 0.6: add.call("forge", [0.95, 0.9, 0.95], half_in - 0.5, kback)
			add.call("anvil", [0.4, 0.72, 0.3], float(ks[0]) - 0.9, kback - 0.05)
			add.call("shelf", [1.2, 1.8, 0.24], -half_in + 0.75, kw - 0.125, {"solid": false, "goods": T[0][0]})
		"stable":   # hay in the back corners, the tack between them
			for sa in [-half_in + 0.5, half_in - 0.5]:
				if absf(sa - float(ks[0])) >= 0.6: add.call("hay", [0.9, 1.0, 0.7], sa, kback)
			add.call("shelf", [1.2, 1.8, 0.24], 0.0, kw - 0.125, {"solid": false, "goods": T[0][0]})
		"maps":   # a map table by the cartographer
			add.call("maptable", [0.9, 0.85, 0.8], half_in - 0.5 if float(ks[0]) < 0.0 else -half_in + 0.5, kback, {"top": "map"})
	if kind in ["counter", "wand", "bank", "desk", "maps", "table"]: add.call("rug", [1.6, 0.02, 1.1], 0.0, 0.5, {"solid": false})
	if float(P.t) < 1.0:   # (the stone Treasury has its coin piles there)
		var items: Dictionary = Interiors.data().items
		for e: Array in ALONG.get(trade, []):
			var sz: Array = (items[e[0]] as Dictionary).size
			add.call(e[0], sz, float(e[1]) * (float(P.span) / 2.0 - float(P.t) - float(sz[2]) / 2.0 - 0.02), float(e[2]), {"turn": -PI / 2.0 * float(e[1]), "goods": e[3] if e.size() > 3 else "general"})
	return L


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
static func solid_boxes(P: Dictionary, kind: String, ks: Array = [0.0], trade := "") -> Array:
	var out: Array = []
	if kind == "stairs": out.append(Interiors.box_of(pos(P, stair_at(P, ks), float(int(P.rows) - 1) - 0.5), 0.5, 1.0, P.ry))
	for it: Dictionary in furnishing(P, kind, ks, trade):
		if it.solid: out.append(Interiors.box_of(pos(P, it.a, it.kk), (it.size as Vector3).x / 2.0, (it.size as Vector3).z / 2.0, float(P.ry) + float(it.get("turn", 0.0))))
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


## how near you must be to a keeper's spot at the counter before they serve you (owner, 23 Dec 2026: the menu came up at the door)
const REACH := 1.2


## the station dict's "room" check: are you inside the walls, and at the counter? (People at a table are met from any side.)
static func inside(s: Dictionary, x: float, z: float) -> bool:
	if not s.has("room"): return true
	var r: Rect2 = s.room; var at := Vector2(x, z)
	return r.grow(0.05).has_point(at) and (s.key == "person" or at.distance_to(Vector2(s.x, s.z)) < REACH)


static func _v3(q: Vector2, y: float) -> Vector3: return Vector3(q.x, y, q.y)


static var _hm: Material = null
static func _hole() -> Material:
	if _hm == null:
		var m := StandardMaterial3D.new(); m.albedo_color = Color("#0a0c10"); m.roughness = 1.0; _hm = m
	return _hm


static func _bx(par: Node3D, size: Vector3, at: Vector3, m: Material, ry := 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = size; mi.mesh = bm; mi.material_override = m
	mi.position = at; mi.rotation.y = ry; par.add_child(mi)
	return mi
