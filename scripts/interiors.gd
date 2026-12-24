class_name Interiors
extends RefCounted
## Walk-in interiors (owner, task 59: "every building [should have] openable doors and interiors"). The shared kit every
## area uses (package K of the build plan): one thin-walled house is
##   plan        a pure layout (no nodes, its own dice only): walls, doorway, furniture, beds, seats, work spots;
##   stamp_*     its solid boxes put into the collision (the wild's registry during Realms._layout, or a grid's dun.thin);
##   shell       the house drawn (HouseKit with thin walls, hinged leaves from DoorKit), returning a house record H;
##   dress       its furniture drawn only while you are near (by quality tier), freed again as you walk off;
##   frame       once a frame: doors swing for anyone near, dressing by distance, g.room, the roof over you, riders.
## People: resident / night_spot / route / street_path / walk / talkers give a house's folk a bed, a seat and a way home.
## Collision never waits for dressing: the boxes come from `plan`, dressing only draws them. Every number lives in
## data/homes.json (merged with data/homes_<area>.json). One box shape everywhere: a turned box of 6 floats
## (cx, cz, hx, hz, cos, sin): world = centre + lx * (cos, sin) + lz * (-sin, cos). Round walls are 16 box segments.

const STEP_MAX := 0.25   # Dungeon.move splits a longer step where there are thin walls (data "step_max" documents it)
const PAD := 0.08        # is_wall's point test is padded this much
const AREAS := ["aldmoor", "roads", "kingdoms", "wild", "yorn"]
const BEDS := ["bed", "pallet", "bedroll"]
const SEATS := ["chair", "stool", "bench"]
const LOOSE := ["table", "longtable", "chair", "stool", "bench"]   # what needs elbow room from a bed
const FRONT := [Vector2(0, -1), Vector2(1, 0), Vector2(0, 1), Vector2(-1, 0)]   # a piece's front in the (a, k) frame, by quarter turns
const SIDES := {"s": Vector2(0, 1), "n": Vector2(0, -1), "e": Vector2(1, 0), "w": Vector2(-1, 0)}

static var wild := {}        # cell (j * Wild.WSIZE + i) -> boxes; filled only during Realms._layout (under its mutex), read-only after
static var rooms := {}       # room id -> {id, box, ceil, roofed}: the wild's rooms (ceil_wild)
static var _rb := {}         # 16 m bucket -> [room id]
static var houses := {}      # owner -> [H]: built houses (shell) that frame() looks after
static var _D := {}
static var _t := 0.0
static var _say_t := 0.0
static var _in := ""          # the room frame() last found you in
static var _hid = null        # its house, if its walls hide what is outside (HouseKit._occluder)
const HOUSE := 1 << 15        # the visual layer of a dressed house's own pieces (its lamp's shadow_caster_mask)
static var _paths := {}      # street_path's grids, one per settlement key


# ------------------------------------------------------------------------------------------------- data

static func data() -> Dictionary:
	if not _D.is_empty(): return _D
	var D: Dictionary = _read("res://data/homes.json")
	for a in AREAS:
		var X: Dictionary = _read("res://data/homes_%s.json" % a)
		for k in X:
			if X[k] is Dictionary and D.get(k) is Dictionary: (D[k] as Dictionary).merge(X[k], true)
			else: D[k] = X[k]
	_D = D
	return _D


static func _read(path: String) -> Dictionary:
	if not FileAccess.file_exists(path): return {}
	var f := FileAccess.open(path, FileAccess.READ)
	var d = JSON.parse_string(f.get_as_text()) if f != null else null
	return d if d is Dictionary else {}


static func num(k: String, d := 0.0) -> float:
	return float(data().get(k, d))


## the quality setting as a tier number: potato 0, light 1, full 2, high 3
static func tier_n(q := "") -> int:
	if q == "": q = str(Settings.val("quality"))
	return int((data().get("tiers", {}) as Dictionary).get(q, 2))


# ------------------------------------------------------------------------------------------------- boxes

## a box centred on c, hx by hz, turned by a Godot yaw (local x along (cos yaw, -sin yaw))
static func box_of(c: Vector2, hx: float, hz: float, yaw := 0.0) -> PackedFloat32Array:
	return PackedFloat32Array([c.x, c.y, hx, hz, cos(yaw), -sin(yaw)])


static func hit_point(b: PackedFloat32Array, x: float, z: float, pad := PAD) -> bool:
	for n in range(0, b.size(), 6):
		var dx: float = x - b[n]; var dz: float = z - b[n + 1]
		var c: float = b[n + 4]; var s: float = b[n + 5]
		if absf(dx * c + dz * s) <= b[n + 2] + pad and absf(-dx * s + dz * c) <= b[n + 3] + pad: return true
	return false


static func hit_circle(b: PackedFloat32Array, x: float, z: float, r: float) -> bool:
	for n in range(0, b.size(), 6):
		var dx: float = x - b[n]; var dz: float = z - b[n + 1]
		var c: float = b[n + 4]; var s: float = b[n + 5]
		var lx := dx * c + dz * s; var lz := -dx * s + dz * c
		var qx := clampf(lx, -b[n + 2], b[n + 2]); var qz := clampf(lz, -b[n + 3], b[n + 3])
		if (lx - qx) * (lx - qx) + (lz - qz) * (lz - qz) < r * r: return true
	return false


## list box b in every cell (j * key_w + i) its bounds (padded) touch
static func add_box(reg: Dictionary, key_w: int, b: PackedFloat32Array) -> void:
	for n in range(0, b.size(), 6):
		var c := absf(b[n + 4]); var s := absf(b[n + 5])
		var ex: float = c * b[n + 2] + s * b[n + 3] + PAD; var ez: float = s * b[n + 2] + c * b[n + 3] + PAD
		var one := b.slice(n, n + 6)
		for j in range(floori(b[n + 1] - ez), floori(b[n + 1] + ez) + 1):
			for i in range(floori(b[n] - ex), floori(b[n] + ex) + 1):
				var k := j * key_w + i
				var A: PackedFloat32Array = reg.get(k, PackedFloat32Array())
				A.append_array(one)
				reg[k] = A


## a round wall (a tower) as 16 box segments: centre c, radius r, thickness t, with a doorway `gap` wide facing yaw
static func ring(c: Vector2, r: float, t: float, gap := 0.0, yaw := 0.0) -> Array:
	var out: Array = []
	var seg := TAU * r / 16.0
	for i in 16:
		var a := (i + 0.5) * TAU / 16.0
		var m := c + Vector2(cos(a), sin(a)) * r
		if gap > 0.0:
			var dv := Vector2(sin(yaw), cos(yaw))   # the doorway's direction (Godot yaw: local +Z)
			if (m - c).normalized().dot(dv) > cos(asin(clampf(gap / 2.0 / r, 0.0, 1.0)) + PI / 16.0): continue
		out.append(box_of(m, seg / 2.0 + 0.02, t / 2.0, -a - PI / 2.0))
	return out


# ------------------------------------------------------------------------------------------------- layout (pure)

## which of a set's layouts a house has: "variants" lists them, the house's own id picks (never dice: the same house is
## the same every time)
static func set_for(k: String, id: String) -> String:
	var V: Array = ((data().get("sets", {}) as Dictionary).get(k, {}) as Dictionary).get("variants", [])
	if V.is_empty(): return k
	var R := RandomNumberGenerator.new(); R.seed = id.hash()   # (a string hash's last bits follow its last letters only)
	return str(V[R.randi() % V.size()])


## lay one house out. id: its room id; (x, z, w, d): the footprint before turning; side: the door's wall ("n", "s", "e", "w").
## o: t (walls: 0.3 timber, 0.5 stone, 1.0 tile), gap (1.2 single, 1.8 double), set (homes.json sets; "home"), seed,
##    rot (radians, about pivot), pivot (Vector2; the footprint's middle), ceil (3.0), beds (the set's)
## Returns {id, rect, room, side, nv, u, door, out, in, gap, t, ceil, rot, pivot, foot, walls: [box], items: [{k, at, lp,
## ry, lry, size, solid, tier, work, goods, top}], seats: [{at, ry}], beds: [{at, ry}], work: [{at, ry}], set (the layout
## used), nook: {box, gate} (the partitioned corner round the beds and its opening, if the set has one)}
static func plan(id: String, x: float, z: float, w: float, d: float, side: String, o: Dictionary = {}) -> Dictionary:
	var D := data()
	var t: float = float(o.get("t", D.get("wall_t", 0.3)))
	var gap: float = float(o.get("gap", (D.get("door", {}) as Dictionary).get("gap_single", 1.2)))
	var ceil_h: float = float(o.get("ceil", D.get("ceil", 3.0)))
	var rot: float = float(o.get("rot", 0.0))
	var pivot: Vector2 = o.get("pivot", Vector2(x + w / 2.0, z + d / 2.0))
	var nv0: Vector2 = SIDES.get(side, SIDES.s)
	var ry0 := atan2(nv0.x, nv0.y)
	var u0 := Vector2(cos(ry0), -sin(ry0))
	var deep: float = d if side in ["n", "s"] else w
	var span: float = w if side in ["n", "s"] else d
	var c0 := Vector2(x + w / 2.0, z + d / 2.0)
	var S := span - 2.0 * t; var DP := deep - 2.0 * t
	var cr := cos(rot); var sr := sin(rot)
	var P := {"id": id, "rect": Rect2(x, z, w, d), "side": side, "gap": gap, "t": t, "ceil": ceil_h, "rot": rot, "pivot": pivot,
		"span": span, "deep": deep, "S": S, "DP": DP, "ry0": ry0}
	# the frame: (a across, k in from the doorway's inner face) -> unturned point -> world
	var loc := func(a: float, k: float) -> Vector2: return c0 + nv0 * (deep / 2.0 - t - k) + u0 * a
	var wpt := func(q: Vector2) -> Vector2:
		var v := q - pivot
		return pivot + Vector2(v.x * cr - v.y * sr, v.x * sr + v.y * cr)
	P.nv = Vector2(nv0.x * cr - nv0.y * sr, nv0.x * sr + nv0.y * cr)
	P.u = Vector2(u0.x * cr - u0.y * sr, u0.x * sr + u0.y * cr)
	P.door = wpt.call(loc.call(0.0, -t / 2.0))
	P.out = wpt.call(loc.call(0.0, -t - 1.0))
	P["in"] = wpt.call(loc.call(0.0, 1.0))
	P.room = box_of(wpt.call(c0), S / 2.0 if side in ["n", "s"] else DP / 2.0, DP / 2.0 if side in ["n", "s"] else S / 2.0, -rot)
	P.foot = box_of(wpt.call(c0), w / 2.0, d / 2.0, -rot)
	P.yaw = ry0 - rot   # the door's world yaw (local +Z out of the house)
	# walls
	var walls: Array = []
	for r: Array in HouseKit.wall_rects(x, z, w, d, side, t, gap):
		var cc := Vector2((float(r[0]) + float(r[2])) / 2.0, (float(r[1]) + float(r[3])) / 2.0)
		walls.append(box_of(wpt.call(cc), (float(r[2]) - float(r[0])) / 2.0, (float(r[3]) - float(r[1])) / 2.0, -rot))
	P.walls = walls
	# furniture, laid out on the (a, k) frame, never in the lane in from the door
	var set_k := set_for(str(o.get("set", "home")), id)
	P.set = set_k
	var SET: Dictionary = (D.get("sets", {}) as Dictionary).get(set_k, {})
	var IT: Dictionary = D.get("items", {})
	var L: Dictionary = D.get("lane", {})
	var PD: Dictionary = D.get("room", {})
	var lane_h: float = gap / 2.0 + float(L.get("half_pad", 0.3))
	var lane_k: float = minf(DP * float(L.get("depth_k", 0.6)), float(L.get("depth", 2.0)))
	var placed: Array = []   # [a0, k0, a1, k1, what]: a solid piece's kind, or "keep" (left clear to stand in), "nook" (the beds' corner)
	var items: Array = []; var seats: Array = []; var beds: Array = []; var work: Array = []
	var rng := RandomNumberGenerator.new(); rng.seed = int(o.get("seed", hash(id)))
	var flip := -1.0 if rng.randf() < 0.5 else 1.0
	var bed_gap: float = float(PD.get("bed_gap", 0.35))
	# does a piece (middle a, k; half sizes ea, ek) stand clear of everything? A table or a seat keeps bed_gap from a bed.
	var fits := func(kind: String, a: float, k: float, ea: float, ek: float, solid: bool, in_nook: bool) -> bool:
		if a - ea < -S / 2.0 + 0.02 or a + ea > S / 2.0 - 0.02 or k - ek < 0.02 or k + ek > DP - 0.02: return false
		if solid and absf(a) < lane_h + ea and k - ek < lane_k: return false
		for q: Array in placed:
			var what: String = q[4]
			var pad := 0.08
			if not solid:
				if what != "screen" and what != "nook": continue   # a rug lies under the table, never under a partition
				pad = 0.0
			elif what == "nook":
				if in_nook: continue
				pad = 0.0
			elif what == "keep": pad = 0.0
			elif what == "screen": pad = 0.03
			elif (what in BEDS and kind in LOOSE) or (kind in BEDS and what in LOOSE): pad = bed_gap
			elif kind in SEATS: pad = 0.04
			if a - ea < q[2] + pad and a + ea > q[0] - pad and k - ek < q[3] + pad and k + ek > q[1] - pad: return false
		return true
	# try to put a piece at (a, k), turned `quarter` quarter turns from facing the door. e: its entry in the set (clear:
	# [in front, behind] metres left free to stand in; the piece's own default in homes.json items)
	var put := func(kind: String, a: float, k: float, quarter: int, sz: Vector3, extra: Dictionary, e: Dictionary = {}) -> Dictionary:
		var I: Dictionary = IT.get(kind, {})
		var even := quarter % 2 == 0
		var ea: float = (sz.x if even else sz.z) / 2.0
		var ek: float = (sz.z if even else sz.x) / 2.0
		var solid: bool = sz.y > 0.35 and bool(I.get("solid", true))
		var in_nook: bool = str(e.get("in", "")) == "nook"
		if not fits.call(kind, a, k, ea, ek, solid, in_nook): return {}
		var keeps: Array = []
		var CL: Array = e.get("clear", I.get("clear", [0.0, 0.0]))
		for n in 2:
			var c: float = float(CL[n])
			if c <= 0.0 or not solid: continue
			var F: Vector2 = FRONT[quarter] * (1.0 if n == 0 else -1.0)
			var m := Vector2(a, k) + F * (sz.z / 2.0 + c / 2.0)
			var hw := minf(sz.x / 2.0, 0.42)
			var half := Vector2(hw if F.x == 0.0 else c / 2.0, hw if F.y == 0.0 else c / 2.0)
			if m.x - half.x < -S / 2.0 or m.x + half.x > S / 2.0 or m.y - half.y < 0.0 or m.y + half.y > DP: return {}
			for q: Array in placed:
				if q[4] == "keep" or q[4] == "nook": continue
				if m.x - half.x < q[2] and m.x + half.x > q[0] and m.y - half.y < q[3] and m.y + half.y > q[1]: return {}
			keeps.append([m.x - half.x, m.y - half.y, m.x + half.x, m.y + half.y, "keep"])
		if solid: placed.append([a - ea, k - ek, a + ea, k + ek, kind])
		placed.append_array(keeps)
		var lry: float = ry0 + quarter * PI / 2.0
		var unt: Vector2 = loc.call(a, k)
		var it := {"k": kind, "at": wpt.call(unt), "lp": unt - pivot, "ry": lry - rot, "lry": lry, "size": sz, "solid": solid,
			"tier": str(I.get("tier", "potato")), "a": a, "kk": k, "q": quarter}
		for gk: String in ["goods", "top"]:
			if e.has(gk): it[gk] = e[gk]
		it.merge(extra)
		items.append(it)
		return it
	var size_of := func(kind: String, e: Dictionary = {}) -> Vector3:
		var A: Array = (IT.get(kind, {}) as Dictionary).get("size", [0.8, 0.8, 0.8])
		return Vector3(float(e.get("w", A[0])), float(A[1]), float(A[2]))
	# beds first, by the set's "lay": "back" (heads to the back wall, a row from one side), "side" (heads to a side wall),
	# "dorm" (heads to both side walls, an aisle between), "apart" (one in each back corner), "along" (lying along the wall)
	var nb: int = int(o.get("beds", SET.get("beds", 0)))
	var bed_k: String = str(o.get("bed_k", SET.get("bed_k", "bed")))   # "pallet": a straw pallet on the floor (Lower Aldmoor)
	var bs: Vector3 = size_of.call(bed_k)
	var NK: Dictionary = SET.get("nook", {}) if nb > 0 else {}
	var bg: float = float(SET.get("bed_gap", bed_gap))
	var cand: Array = []   # [a, k, quarter turns]
	var row_a := S / 2.0 - bs.x / 2.0 - 0.05; var row_k := DP - bs.z / 2.0 - 0.03     # heads to the back wall
	var side_a := S / 2.0 - bs.z / 2.0 - 0.03; var side_k := DP - bs.x / 2.0 - 0.05   # heads to a side wall
	var lq := 1 if flip > 0.0 else 3   # a bed whose head is at the first side wall (a = -S/2 * flip) faces across from it
	match str(SET.get("lay", "back")):
		"side", "dorm":
			var both: bool = str(SET.lay) == "dorm"
			for i in 8:
				var k: float = side_k - i * (bs.x + bg)
				cand.append([-flip * side_a, k, lq])
				if both: cand.append([flip * side_a, k, (lq + 2) % 4])
			if not both:
				for i in 8: cand.append([flip * side_a, side_k - i * (bs.x + bg), (lq + 2) % 4])
		"apart":
			for i in 3:
				for sd: float in [-1.0, 1.0]: cand.append([sd * flip * row_a, row_k - i * (bs.z + bg), 0])
		"along":
			for i in 3:
				for sd: float in [-1.0, 1.0]: cand.append([sd * flip * side_a, side_k - i * (bs.x + bg), lq if sd < 0.0 else (lq + 2) % 4])
	var span_row: float = nb * bs.x + (nb - 1) * bg + 0.1
	var ev: float = (S - 0.3 - nb * bs.x) / maxf(1.0, nb - 1.0) if bool(NK.get("full", false)) and nb > 1 else bg   # a full-width row spreads out
	if span_row > S: ev = bg
	var ba := -row_a - (0.0 if ev == bg else -0.1)
	while ba <= row_a + 0.001: cand.append([ba * flip, row_k, 0]); ba += bs.x + ev
	var bk := row_k - (bs.z + bg)
	while bk - bs.z / 2.0 > 0.02:
		for sd: float in [-1.0, 1.0]: cand.append([sd * flip * row_a, bk, 0])
		bk -= bs.z + bg
	for cnd: Array in cand:
		if beds.size() >= nb: break
		var it: Dictionary = put.call(bed_k, float(cnd[0]), float(cnd[1]), int(cnd[2]), bs, {})
		if it.is_empty(): continue
		# lying with the head at the wall end: the body's yaw points from the foot to the head
		beds.append({"at": it.at, "ry": float(it.ry) + PI, "i": items.size() - 1})
	# the beds' nook: a partition round them and a curtain in its opening, so nobody sleeps in plain view of the shop or
	# the common room. The corner behind the beds' first side wall, w across and kd deep, grown by an aisle ("foot": at the
	# beds' feet, "beside": next to the bed, "mid": between the rows)
	var nook: Array = []   # [a0, k0, a1, k1]
	if not NK.is_empty() and not placed.is_empty():
		var far := 0.0; var deepest := DP
		for q: Array in placed: far = maxf(far, S / 2.0 + (q[2] if flip > 0.0 else -q[0])); deepest = minf(deepest, q[1])
		var aisle: float = float(NK.get("aisle_w", 0.85)); var ak: String = str(NK.get("aisle", "foot"))
		var side_lay: bool = str(SET.get("lay", "back")) == "side"
		var wn: float = far + (aisle if ak == "beside" or (ak == "foot" and side_lay) else 0.08)
		var kd: float = DP - deepest + (aisle if ak == "foot" and not side_lay else 0.08)
		if bool(NK.get("full", false)) or S - wn < 1.0: wn = S
		if DP - kd < 1.0: kd = DP
		var gw: float = float(NK.get("gate_w", 0.85))
		var ks: float = DP - kd                         # the front run's line
		var sa := func(x: float) -> float: return flip * (-S / 2.0 + x)   # x metres from the first side wall
		var front: Array = []; var side_r: Array = []   # runs as [from, to, curtain?] (front: x from the side wall; side: k)
		if kd >= DP:
			var gk: float = lerpf(gw / 2.0 + 0.1, DP - gw / 2.0 - 0.1, float(NK.get("gate", 0.35)))
			side_r = [[0.0, gk - gw / 2.0, false], [gk - gw / 2.0, gk + gw / 2.0, true], [gk + gw / 2.0, DP, false]]
		elif wn < S and ak == "foot" and not side_lay:
			front = [[0.0, wn + 0.04, false]]
			side_r = [[ks + 0.04, ks + 0.04 + gw, true], [ks + 0.04 + gw, DP, false]]
		else:
			var gx: float = wn * float(NK.get("gate", 0.5)) if wn >= S else wn - gw / 2.0
			front = [[0.0, gx - gw / 2.0, false], [gx - gw / 2.0, gx + gw / 2.0, true], [gx + gw / 2.0, wn + (0.04 if wn < S else 0.0), false]]
			if wn < S: side_r = [[ks + 0.04, DP, false]]
		var gate := Vector2.INF
		for run in 2:
			for r: Array in [front, side_r][run]:
				var ln: float = float(r[1]) - float(r[0])
				if ln < 0.06: continue
				var mid: float = (float(r[0]) + float(r[1])) / 2.0
				var a: float = sa.call(mid) if run == 0 else sa.call(wn)
				var k: float = ks if run == 0 else mid
				var kind := "curtain" if r[2] else str(NK.get("screen", "screen"))
				var sz := Vector3(ln, 2.1, 0.08)
				var solid := not bool(r[2])
				var ha: float = ln / 2.0 if run == 0 else 0.04; var hk: float = 0.04 if run == 0 else ln / 2.0
				if solid: placed.append([a - ha, k - hk, a + ha, k + hk, "screen"])
				else:
					gate = Vector2(a, k)
					placed.append([a - maxf(ha, 0.7), k - maxf(hk, 0.7), a + maxf(ha, 0.7), k + maxf(hk, 0.7), "keep"])
				var unt: Vector2 = loc.call(a, k)
				var lry: float = ry0 + (0.0 if run == 0 else PI / 2.0)
				items.append({"k": kind, "at": wpt.call(unt), "lp": unt - pivot, "ry": lry - rot, "lry": lry, "size": sz, "solid": solid,
					"tier": "light" if r[2] else "potato", "a": a, "kk": k, "q": run})
		var n0: float = sa.call(0.0); var n1: float = sa.call(wn)
		nook = [minf(n0, n1), ks, maxf(n0, n1), DP]
		placed.append([nook[0], nook[1], nook[2], nook[3], "nook"])
		P.nook = {"box": box_of(wpt.call(loc.call((nook[0] + nook[2]) / 2.0, (nook[1] + nook[3]) / 2.0)),
			(wn if side in ["n", "s"] else kd) / 2.0, (kd if side in ["n", "s"] else wn) / 2.0, -rot), "gate": wpt.call(loc.call(gate.x, gate.y))}
	# the set's furniture
	for e: Dictionary in SET.get("items", []):
		var kind: String = str(e.get("k", ""))
		var sz: Vector3 = size_of.call(kind, e)
		if e.has("by"):   # chairs, stools or benches round the last table placed: its long sides first ("ends": its ends)
			var tb: Dictionary = {}
			for q in range(items.size() - 1, -1, -1):
				if items[q].k == str(e.by): tb = items[q]; break
			if tb.is_empty(): continue
			var ev2: bool = int(tb.q) % 2 == 0
			var ha: float = ((tb.size as Vector3).x if ev2 else (tb.size as Vector3).z) / 2.0
			var hk: float = ((tb.size as Vector3).z if ev2 else (tb.size as Vector3).x) / 2.0
			var off: float = sz.z / 2.0 + 0.06
			var A2: Array = [[float(tb.a) - ha - off, float(tb.kk), 1], [float(tb.a) + ha + off, float(tb.kk), 3]]
			var K2: Array = [[float(tb.a), float(tb.kk) - hk - off, 2], [float(tb.a), float(tb.kk) + hk + off, 0]]
			var L4: Array = (A2 + K2) if (hk > ha) != bool(e.get("ends", false)) else (K2 + A2)
			var got := 0
			for tr: Array in L4:
				if got >= int(e.get("n", 2)): break
				var it: Dictionary = put.call(kind, float(tr[0]), float(tr[1]), int(tr[2]), sz, {}, e)
				if it.is_empty(): continue
				got += 1
				seats.append({"at": it.at, "ry": float(it.ry), "face": tb.at})
			continue
		var f: float = float(e.get("f", 0.5))
		var out: float = float(e.get("out", 0.0))   # metres it stands out from its wall
		var tries: Array = []   # [a, k, the way its front faces]
		if str(e.get("in", "")) == "nook":   # somewhere along the nook's own walls
			if nook.is_empty(): continue
			for i in 60:
				var t2: float = i * 0.1 + 0.05
				tries.append([nook[0] + sz.x / 2.0 + t2, DP - sz.z / 2.0 - 0.03, 0])
				tries.append([(nook[0] + sz.z / 2.0 + 0.06) if flip > 0.0 else (nook[2] - sz.z / 2.0 - 0.06), nook[1] + sz.x / 2.0 + t2, lq])
				tries.append([nook[0] + sz.x / 2.0 + t2, nook[1] + sz.z / 2.0 + 0.1, 2])
			tries = tries.filter(func(tr: Array) -> bool:
				var hx: float = (sz.x if int(tr[2]) % 2 == 0 else sz.z) / 2.0; var hz2: float = (sz.z if int(tr[2]) % 2 == 0 else sz.x) / 2.0
				return tr[0] - hx > nook[0] and tr[0] + hx < nook[2] and tr[1] - hz2 > nook[1] and tr[1] + hz2 < DP)
		else:
			var walls2: Array = [str(e.get("wall", "mid"))]
			if walls2[0] == "left": walls2.append("right")
			elif walls2[0] == "right": walls2.append("left")
			elif kind == "table" and walls2[0] == "mid": walls2.append_array(["right", "left", "front"])   # a small room: against a wall
			for wl: String in walls2:
				if wl == "mid":   # wanted spot first, then a little to each side of it
					var fq: int = int(e.get("q", 0))
					if flip < 0.0 and fq % 2 == 1: fq = (fq + 2) % 4
					for st: Array in [[0, 0], [1, 0], [-1, 0], [0, 1], [0, -1], [1, 1], [-1, 1], [1, -1], [-1, -1], [2, 0], [-2, 0], [2, 1], [-2, 1], [3, 0], [-3, 0]]:
						tries.append([flip * ((f * 2.0 - 1.0) * S * 0.5 + st[0] * 0.25), DP * float(e.get("kf", 0.55)) + st[1] * 0.2, fq])
					continue
				# along a wall: the wanted spot first, then the nearest free one
				var run_l: float = (S if wl in ["back", "front"] else DP) - sz.x - 0.1
				if run_l < 0.0: continue
				var want: float = f * run_l
				for i in 40:
					for sg: float in ([1.0, -1.0] if i > 0 else [1.0]):
						var p2: float = want + sg * i * 0.12
						if p2 < 0.0 or p2 > run_l: continue
						if wl == "back": tries.append([flip * (-S / 2.0 + sz.x / 2.0 + 0.05 + p2), DP - sz.z / 2.0 - 0.03 - out, 0])
						elif wl == "front": tries.append([flip * (-S / 2.0 + sz.x / 2.0 + 0.05 + p2), sz.z / 2.0 + 0.03 + out, 2])
						else:
							var sd: float = (-1.0 if wl == "left" else 1.0) * flip
							tries.append([sd * (S / 2.0 - sz.z / 2.0 - 0.03 - out), sz.x / 2.0 + 0.05 + p2, 1 if sd < 0.0 else 3])
		for tr: Array in tries:
			var it: Dictionary = put.call(kind, float(tr[0]), float(tr[1]), int(tr[2]), sz, {"work": e.has("work")}, e)
			if it.is_empty(): continue
			if e.has("work"):   # someone works at it: in front of it, or behind it (a bar's keeper)
				var fwd := Vector2(sin(float(it.ry)), cos(float(it.ry)))
				var back: bool = str(e.work) == "behind"
				work.append({"at": (it.at as Vector2) + fwd * ((-sz.z / 2.0 - 0.36) if back else (sz.z / 2.0 + (0.55 if kind == "hearth" else 0.42))), "ry": float(it.ry) + (0.0 if back else PI)})
			break
	P.items = items; P.seats = seats; P.beds = beds; P.work = work
	if work.is_empty(): work.append({"at": wpt.call(loc.call(0.0, DP * 0.5)), "ry": P.yaw + PI})
	return P


## the solid boxes of a plan: its walls and every item taller than 0.35 m
static func boxes(P: Dictionary) -> Array:
	var out: Array = (P.walls as Array).duplicate()
	for it: Dictionary in P.items:
		if not it.solid: continue
		var sz: Vector3 = it.size
		out.append(box_of(it.at, sz.x / 2.0, sz.z / 2.0, float(it.ry)))
	return out


## the wild: the footprint's tiles become house floor (a plaza if roofless) through Realms._op, and the boxes go into the
## wild registry. Only from Realms._layout (under its mutex).
static func stamp_wild(P: Dictionary, roofed := true) -> void:
	var fb: PackedFloat32Array = P.foot
	var ext := Vector2(absf(fb[4]) * fb[2] + absf(fb[5]) * fb[3], absf(fb[5]) * fb[2] + absf(fb[4]) * fb[3])
	for j in range(floori(fb[1] - ext.y), floori(fb[1] + ext.y) + 1):
		for i in range(floori(fb[0] - ext.x), floori(fb[0] + ext.x) + 1):
			if hit_point(fb, i + 0.5, j + 0.5, 0.0): Realms._op(i, j, Realms.T_HFLOOR if roofed else Wild.T_PLAZA)
	for b in boxes(P): add_box(wild, Wild.WSIZE, b)
	_add_room(P, roofed)


static func _add_room(P: Dictionary, roofed: bool) -> void:
	var R := {"id": P.id, "box": P.room, "ceil": float(P.ceil) if roofed else 99.0, "roofed": roofed}
	rooms[P.id] = R
	var rb: PackedFloat32Array = P.room
	var e: float = maxf(rb[2], rb[3]) * 1.5
	for bj in range(floori((rb[1] - e) / 16.0), floori((rb[1] + e) / 16.0) + 1):
		for bi in range(floori((rb[0] - e) / 16.0), floori((rb[0] + e) / 16.0) + 1):
			var k := Vector2i(bi, bj)
			if not _rb.has(k): _rb[k] = []
			if not P.id in _rb[k]: (_rb[k] as Array).append(P.id)


## a stamped wild room's ceiling over (x, z), or 99
static func ceil_wild(x: float, z: float) -> float:
	if _rb.is_empty(): return 99.0
	for id in _rb.get(Vector2i(floori(x / 16.0), floori(z / 16.0)), []):
		var R: Dictionary = rooms[id]
		if hit_point(R.box, x, z, 0.0): return float(R.ceil)
	return 99.0


## the wild room you stand in, or ""
static func room_wild(x: float, z: float) -> String:
	for id in _rb.get(Vector2i(floori(x / 16.0), floori(z / 16.0)), []):
		if hit_point((rooms[id] as Dictionary).box, x, z, 0.0): return str(id)
	return ""


## a grid (Aldmoor): the boxes go into dun.thin and the room into dun.thin_rooms (its ceiling for the camera)
static func stamp_grid(dun: Dungeon, P: Dictionary) -> void:
	for b in boxes(P): add_box(dun.thin, dun.N, b)
	dun.thin_rooms.append({"id": P.id, "box": P.room, "ceil": float(P.ceil)})


## forget everything stamped in the wild (a new world layout; tests)
static func clear_wild() -> void:
	wild = {}; rooms = {}; _rb = {}; _paths = {}


# ------------------------------------------------------------------------------------------------- build

## draw the house: HouseKit's thin shell and hinged leaves under one node turned about the pivot. o: everything
## HouseKit.build takes (wall, roof, stone, style, h ...), iron (iron-banded leaves). Returns the house record
## H {id, P, node, y0, doors, fur (the dressing, or null), res (its residents), owner}
static func shell(par: Node3D, P: Dictionary, y0: float, o: Dictionary = {}) -> Dictionary:
	var pv: Vector2 = P.pivot
	var root := Node3D.new(); root.name = "house_" + str(P.id).validate_node_name()
	root.position = Vector3(pv.x, y0, pv.y); root.rotation.y = -float(P.rot)
	par.add_child(root)
	var r: Rect2 = P.rect
	var ho: Dictionary = o.duplicate()
	ho.hollow = true; ho.wall_t = P.t; ho.gap = P.gap; ho.leaf = false; ho.door = P.side; ho.ceil = P.ceil
	ho.lamp = o.get("lamp", true); ho.glass = tier_n() >= 2 and o.get("glass", true)
	HouseKit.build(root, r.position.x - pv.x, r.position.y - pv.y, r.size.x, r.size.y, 0.0, ho)
	# the leaves, hinged in the middle of the wall
	var nv0: Vector2 = SIDES.get(str(P.side), SIDES.s)
	var c0 := r.get_center()
	var dl: Vector2 = c0 + nv0 * (float(P.deep) / 2.0 - float(P.t) / 2.0) - pv
	var DD: Dictionary = data().get("door", {})
	var lv := DoorKit.leaf(root, Vector3(dl.x, 0.0, dl.y), float(P.ry0), float(P.gap), {"iron": o.get("iron", false), "box": tier_n() == 0,
		"h": float(DD.get("h", 2.0)), "t": minf(0.07, float(P.t) * 0.5)})
	var door := DoorKit.hinged(P.door, P.nv, lv)
	return {"id": P.id, "P": P, "node": root, "y0": y0, "doors": [door], "fur": null, "res": [], "owner": "", "d": INF}


## a house record for a plan drawn by someone else (a hall, a shop): only its doors and dressing are looked after here
static func record(P: Dictionary, node: Node3D, y0: float, doors: Array = []) -> Dictionary:
	return {"id": P.id, "P": P, "node": node, "y0": y0, "doors": doors, "fur": null, "res": [], "owner": "", "d": INF}


static var _fm := {}
static func _fmat(key: String) -> Material:
	if _fm.has(key + Art.tier()): return _fm[key + Art.tier()]
	var m: Material
	match key:
		"wood": m = HouseKit.mat("wood", Color("#8a6a48"))
		"dark": m = HouseKit.mat("wood", Color("#5a4230"))
		"stone": m = HouseKit.mat("castle", Color("#8e887e"), true)
		"iron": m = HouseKit.mat("trim", Color("#4a4c52"))
		"cloth": m = Art.cloth("linen", Color("#d8ccb0"))
		"wool": m = Art.cloth("burlap", Color("#7a3a2a"))
		"rug": m = Art.cloth("burlap", Color("#6a4a7a"))
		"straw": m = Art.cloth("burlap", Color("#c8a850"))
		"gold": m = HouseKit.mat("trim", Color("#c9a24a"))
		"banner": m = Art.cloth("burlap", Color("#8a2a2a"))
		"leaf": m = Art.cloth("burlap", Color("#3a6a2c"))
		"fire":
			var f := StandardMaterial3D.new(); f.albedo_color = Color("#ff7a2a"); f.emission_enabled = true; f.emission = Color("#ff5a10"); f.emission_energy_multiplier = 2.2
			m = f
		_: m = HouseKit.mat("door")
	_fm[key + Art.tier()] = m
	return m


## the parts of one piece of furniture: [size, centre (item frame, y up from the floor), material key]. Front = local +Z.
static func parts(kind: String, sz: Vector3, tn: int) -> Array:
	var P: Array = []
	match kind:
		"bed":
			P.append([Vector3(sz.x, 0.3, sz.z), Vector3(0, 0.15, 0), "dark"])
			P.append([Vector3(sz.x - 0.1, 0.16, sz.z - 0.12), Vector3(0, 0.38, 0.03), "cloth"])
			P.append([Vector3(sz.x - 0.08, 0.05, sz.z * 0.6), Vector3(0, 0.47, sz.z * 0.18), "wool"])
			P.append([Vector3(sz.x * 0.6, 0.1, 0.3), Vector3(0, 0.5, -sz.z / 2.0 + 0.25), "cloth"])
			P.append([Vector3(sz.x, 0.8, 0.08), Vector3(0, 0.4, -sz.z / 2.0 + 0.04), "dark"])
		"table", "longtable", "maptable":
			P.append([Vector3(sz.x, 0.06, sz.z), Vector3(0, sz.y - 0.03, 0), "wood"])
			if kind == "maptable": P.append([Vector3(sz.x * 0.8, 0.01, sz.z * 0.7), Vector3(0, sz.y + 0.005, 0), "cloth"])   # a map spread out
			for sx: float in [-1.0, 1.0]:
				for sz2: float in [-1.0, 1.0]: P.append([Vector3(0.08, sz.y - 0.06, 0.08), Vector3(sx * (sz.x / 2.0 - 0.08), (sz.y - 0.06) / 2.0, sz2 * (sz.z / 2.0 - 0.08)), "dark"])
			if tn >= 2 and kind == "table":   # a jug and two cups
				P.append([Vector3(0.12, 0.2, 0.12), Vector3(0.1, sz.y + 0.1, 0), "stone"])
				P.append([Vector3(0.07, 0.08, 0.07), Vector3(-0.3, sz.y + 0.04, 0.15), "wood"])
				P.append([Vector3(0.07, 0.08, 0.07), Vector3(0.35, sz.y + 0.04, -0.18), "wood"])
		"chair", "stool":
			var sh := 0.45 if kind == "chair" else sz.y
			P.append([Vector3(sz.x, 0.05, sz.z), Vector3(0, sh - 0.025, 0), "wood"])
			for sx: float in [-1.0, 1.0]:
				for sz2: float in [-1.0, 1.0]: P.append([Vector3(0.05, sh - 0.05, 0.05), Vector3(sx * (sz.x / 2.0 - 0.04), (sh - 0.05) / 2.0, sz2 * (sz.z / 2.0 - 0.04)), "dark"])
			if kind == "chair": P.append([Vector3(sz.x, sz.y - sh, 0.05), Vector3(0, sh + (sz.y - sh) / 2.0, -sz.z / 2.0 + 0.03), "wood"])
		"bench":
			P.append([Vector3(sz.x, 0.06, sz.z), Vector3(0, sz.y - 0.03, 0), "wood"])
			for sx: float in [-1.0, 1.0]: P.append([Vector3(0.06, sz.y - 0.06, sz.z - 0.06), Vector3(sx * (sz.x / 2.0 - 0.12), (sz.y - 0.06) / 2.0, 0), "dark"])
		"hearth":
			P.append([Vector3(sz.x, sz.y, sz.z), Vector3(0, sz.y / 2.0, 0), "stone"])
			P.append([Vector3(sz.x * 0.6, sz.y * 0.5, 0.04), Vector3(0, sz.y * 0.3, sz.z / 2.0 + 0.0), "iron"])
			P.append([Vector3(sz.x * 0.45, 0.08, 0.2), Vector3(0, 0.14, sz.z / 2.0 - 0.08), "fire"])
			P.append([Vector3(sz.x + 0.12, 0.08, sz.z + 0.08), Vector3(0, sz.y + 0.04, 0.02), "dark"])
		"chest":
			P.append([Vector3(sz.x, sz.y - 0.1, sz.z), Vector3(0, (sz.y - 0.1) / 2.0, 0), "wood"])
			P.append([Vector3(sz.x + 0.02, 0.1, sz.z + 0.02), Vector3(0, sz.y - 0.05, 0), "dark"])
			P.append([Vector3(0.1, 0.12, 0.03), Vector3(0, sz.y - 0.14, sz.z / 2.0 + 0.01), "iron"])
		"shelf", "cupboard":
			P.append([Vector3(sz.x, sz.y, 0.04), Vector3(0, sz.y / 2.0, -sz.z / 2.0 + 0.02), "dark"])
			for sx: float in [-1.0, 1.0]: P.append([Vector3(0.04, sz.y, sz.z), Vector3(sx * (sz.x / 2.0 - 0.02), sz.y / 2.0, 0), "dark"])
			var nsh := 4 if kind == "shelf" else 2
			for i in nsh: P.append([Vector3(sz.x - 0.08, 0.04, sz.z - 0.04), Vector3(0, 0.05 + i * (sz.y - 0.1) / (nsh - 1), 0.0), "wood"])
			if kind == "cupboard": P.append([Vector3(sz.x - 0.08, sz.y - 0.1, 0.03), Vector3(0, sz.y / 2.0, sz.z / 2.0 - 0.02), "wood"])
			elif tn >= 2:
				for i in 6: P.append([Vector3(0.12, 0.18, 0.12), Vector3(-sz.x / 2.0 + 0.2 + i * (sz.x - 0.4) / 5.0, 0.07 + 0.09 + (i % 3) * (sz.y - 0.1) / 3.0, 0), ["stone", "wood", "cloth"][i % 3]])
		"barrel":
			P.append([Vector3(sz.x, sz.y, sz.z), Vector3(0, sz.y / 2.0, 0), "wood"])
			for hy in [0.15, sz.y - 0.15]: P.append([Vector3(sz.x + 0.02, 0.05, sz.z + 0.02), Vector3(0, hy, 0), "iron"])
		"dummy", "butt":   # out in the castle's yard
			P.append([Vector3(0.1, sz.y, 0.1), Vector3(0, sz.y / 2.0, -0.05), "wood"])
			P.append([Vector3(1.0, 0.1, 0.1), Vector3(0, sz.y * 0.72, 0), "wood"])
			P.append([Vector3(0.4, 0.65, 0.34) if kind == "dummy" else Vector3(1.0, 1.0, 0.18), Vector3(0, sz.y * 0.6, 0.05), "straw" if kind == "dummy" else "cloth"])
		"counter", "workbench":
			P.append([Vector3(sz.x, sz.y - 0.06, sz.z), Vector3(0, (sz.y - 0.06) / 2.0, 0), "dark" if kind == "counter" else "wood"])
			P.append([Vector3(sz.x + 0.08, 0.06, sz.z + 0.08), Vector3(0, sz.y - 0.03, 0), "wood"])
			if kind == "workbench" and tn >= 2:
				P.append([Vector3(0.5, 0.04, 0.12), Vector3(-0.3, sz.y + 0.02, 0.1), "iron"])
				P.append([Vector3(0.3, 0.1, 0.2), Vector3(0.4, sz.y + 0.05, -0.1), "wood"])
		"rug", "carpet":
			P.append([Vector3(sz.x, 0.02, sz.z), Vector3(0, 0.07, 0), "rug" if kind == "rug" else "banner"])   # over the 6 cm floor planks
		# the kingdoms' pieces (package D, data/homes_kingdoms.json)
		"throne":
			P.append([Vector3(sz.x, 0.2, sz.z), Vector3(0, 0.1, 0), "stone"])                                  # its step
			P.append([Vector3(sz.x - 0.2, 0.35, sz.z - 0.25), Vector3(0, 0.375, 0.02), "dark"])                 # the seat's body
			P.append([Vector3(sz.x - 0.3, 0.1, sz.z - 0.35), Vector3(0, 0.6, 0.04), "wool"])                    # its cushion
			P.append([Vector3(sz.x - 0.2, sz.y - 0.55, 0.14), Vector3(0, 0.55 + (sz.y - 0.55) / 2.0, -sz.z / 2.0 + 0.2), "gold"])   # the tall back
			for sx: float in [-1.0, 1.0]: P.append([Vector3(0.1, 0.32, sz.z - 0.4), Vector3(sx * (sz.x / 2.0 - 0.17), 0.71, 0.05), "gold"])   # arms
		"brazier":
			P.append([Vector3(0.14, sz.y - 0.25, 0.14), Vector3(0, (sz.y - 0.25) / 2.0, 0), "iron"])
			P.append([Vector3(sz.x * 0.7, 0.04, sz.z * 0.7), Vector3(0, 0.02, 0), "iron"])
			P.append([Vector3(sz.x, 0.22, sz.z), Vector3(0, sz.y - 0.14, 0), "iron"])
			P.append([Vector3(sz.x * 0.62, 0.14, sz.z * 0.62), Vector3(0, sz.y + 0.04, 0), "fire"])
		"banner":   # hung on the wall above head height (it stands in no one's way)
			P.append([Vector3(sz.x + 0.1, 0.06, 0.06), Vector3(0, 3.05, 0), "dark"])
			P.append([Vector3(sz.x, 1.5, 0.03), Vector3(0, 2.25, 0.02), "banner"])
		"loom":
			for sx: float in [-1.0, 1.0]:
				for sz2: float in [-1.0, 1.0]: P.append([Vector3(0.07, sz.y, 0.07), Vector3(sx * (sz.x / 2.0 - 0.04), sz.y / 2.0, sz2 * (sz.z / 2.0 - 0.04)), "dark"])
			P.append([Vector3(sz.x - 0.02, 0.07, 0.07), Vector3(0, sz.y - 0.04, -sz.z / 2.0 + 0.04), "wood"])
			P.append([Vector3(sz.x - 0.02, 0.07, 0.07), Vector3(0, 0.72, sz.z / 2.0 - 0.04), "wood"])
			P.append([Vector3(sz.x - 0.22, sz.y * 0.5, 0.02), Vector3(0, sz.y * 0.62, -0.05), "cloth"])        # the warp
			P.append([Vector3(sz.x - 0.3, 0.05, sz.z - 0.3), Vector3(0, 0.75, 0.0), "cloth"])                  # woven cloth on the breast beam
		"rack":
			for sx: float in [-1.0, 1.0]: P.append([Vector3(0.08, sz.y, sz.z), Vector3(sx * (sz.x / 2.0 - 0.04), sz.y / 2.0, 0), "dark"])
			for hy: float in [0.45, sz.y - 0.15]: P.append([Vector3(sz.x - 0.1, 0.06, 0.06), Vector3(0, hy, 0), "wood"])
			P.append([Vector3(sz.x * 0.62, sz.y * 0.5, 0.03), Vector3(0, sz.y * 0.62, 0.05), "wool"])          # a hide stretched to dry
		"sacks":
			for i in 3: P.append([Vector3(sz.x / 3.0 - 0.04, sz.y - (i % 2) * 0.12, sz.z - 0.06), Vector3(-sz.x / 3.0 + i * sz.x / 3.0, (sz.y - (i % 2) * 0.12) / 2.0, 0), "straw"])
		"quern":
			P.append([Vector3(sz.x, sz.y - 0.2, sz.z), Vector3(0, (sz.y - 0.2) / 2.0, 0), "wood"])
			P.append([Vector3(sz.x * 0.8, 0.12, sz.z * 0.8), Vector3(0, sz.y - 0.14, 0), "stone"])
			P.append([Vector3(sz.x * 0.72, 0.1, sz.z * 0.72), Vector3(0, sz.y - 0.03, 0), "stone"])
			P.append([Vector3(0.05, 0.22, 0.05), Vector3(sz.x * 0.28, sz.y + 0.12, 0), "dark"])
		"pallet":   # straw stuffed in sacking on the floor, a rough blanket over the foot
			P.append([Vector3(sz.x, sz.y - 0.04, sz.z), Vector3(0, (sz.y - 0.04) / 2.0, 0), "straw"])
			P.append([Vector3(sz.x - 0.06, 0.04, sz.z * 0.55), Vector3(0, sz.y - 0.02, sz.z * 0.2), "wool"])
			P.append([Vector3(sz.x * 0.55, 0.08, 0.32), Vector3(0, sz.y + 0.02, -sz.z / 2.0 + 0.24), "cloth"])
		"forge":
			P.append([sz, Vector3(0, sz.y / 2.0, 0), "stone"])
			P.append([Vector3(sz.x * 0.7, 0.05, sz.z * 0.7), Vector3(0, sz.y + 0.02, 0), "fire"])
		"anvil":
			P.append([Vector3(0.3, sz.y - 0.2, 0.3), Vector3(0, (sz.y - 0.2) / 2.0, 0), "dark"])
			P.append([Vector3(sz.x, 0.18, sz.z), Vector3(0, sz.y - 0.09, 0), "iron"])
		"hay":
			P.append([sz, Vector3(0, sz.y / 2.0, 0), "straw"])
		"bedroll":
			P.append([Vector3(sz.x, 0.08, sz.z), Vector3(0, 0.04, 0), "wool"])
			P.append([Vector3(sz.x - 0.1, 0.1, 0.35), Vector3(0, 0.1, -sz.z / 2.0 + 0.25), "cloth"])
		"truss", "chandelier", "lemonswag": pass   # hung up: Low goes without
		"pillar", "dais", "plinth", "giantbase", "stele", "signstone", "mural": P.append([sz, Vector3(0, sz.y / 2.0, 0), "stone"])
		"hanging": P.append([Vector3(sz.x, 4.3, 0.04), Vector3(0, 3.3, 0.05), "banner"])
		"canopy":
			P.append([Vector3(3.0, sz.y - 1.2, 0.04), Vector3(0, sz.y / 2.0 - 0.2, 0.05), "banner"])
			P.append([Vector3(sz.x, 0.5, sz.z), Vector3(0, sz.y - 0.6, sz.z / 2.0 + 0.02), "dark"])
			for sx: float in [-1.0, 1.0]: P.append([Vector3(0.14, sz.y - 1.3, 0.14), Vector3(sx * 1.66, sz.y / 2.0 - 0.2, 2.0), "dark"])
		"easel":
			P.append([Vector3(sz.x, 0.06, 0.12), Vector3(0, 0.85, 0.12), "dark"])
			P.append([Vector3(0.08, sz.y, 0.08), Vector3(0, sz.y / 2.0, -0.06), "dark"])
		"veiled": P.append([Vector3(sz.x * 0.7, sz.y, sz.z * 0.7), Vector3(0, sz.y / 2.0, 0), "cloth"])
		"coins": P.append([sz * 0.7, Vector3(0, sz.y * 0.35, 0), "gold"])
		"campfire": P.append([Vector3(0.6, 0.3, 0.6), Vector3(0, 0.15, 0), "fire"])
		"bell":
			P.append([Vector3(0.6, 0.5, 0.6), Vector3(0, 1.45, 0), "gold"])
			for sx: float in [-0.5, 0.5]: P.append([Vector3(0.1, sz.y, 0.1), Vector3(sx, sz.y / 2.0, 0), "dark"])
		"candles": P.append([Vector3(0.08, sz.y, 0.08), Vector3(0, sz.y / 2.0, 0), "iron"])
		"lectern":
			P.append([Vector3(0.12, sz.y, 0.12), Vector3(0, sz.y / 2.0, 0), "dark"])
			P.append([Vector3(sz.x, 0.08, sz.z), Vector3(0, sz.y, 0), "cloth"])
		"lemontree":
			P.append([Vector3(sz.x, 0.5, sz.z), Vector3(0, 0.25, 0), "dark"])
			P.append([Vector3(sz.x, sz.y - 0.8, sz.z), Vector3(0, sz.y / 2.0 + 0.4, 0), "leaf"])
		"settle":
			P.append([Vector3(sz.x, 0.45, sz.z), Vector3(0, 0.225, 0), "wood"])
			P.append([Vector3(sz.x, sz.y - 0.45, 0.08), Vector3(0, sz.y / 2.0 + 0.225, -sz.z / 2.0 + 0.04), "wood"])
		_ when kind.begins_with("crown"): P.append([sz, Vector3(0, sz.y / 2.0, 0), "gold"])
		_:
			P.append([sz, Vector3(0, sz.y / 2.0, 0), "wood"])
	return P


## draw furniture under `par`: L [{k, size, xf (in par's frame), goods, top}]. Low: plain boxes (`parts`), one merged mesh per
## material; Medium and up: the models (HomeKit). o as HomeKit.furnish.
static func furniture(par: Node3D, L: Array, o: Dictionary = {}) -> void:
	var tn := tier_n()
	var st := {}   # material key -> SurfaceTool
	var bm := BoxMesh.new()
	var M: Array = []
	for it: Dictionary in L:
		if tn >= 1 and HomeKit.has(str(it.k)): M.append(it); continue
		for p: Array in parts(str(it.k), it.size, tn):
			var key: String = p[2]
			if tn == 0 and key in ["cloth", "wool"]: key = "wood"
			if not st.has(key):
				var s := SurfaceTool.new(); s.begin(Mesh.PRIMITIVE_TRIANGLES); st[key] = s
			bm.size = p[0]
			(st[key] as SurfaceTool).append_from(bm, 0, (it.xf as Transform3D) * Transform3D(Basis.from_scale(Vector3(1.0, HomeKit.hk(str(it.k)), 1.0)), Vector3.ZERO) * Transform3D(Basis(), p[1]))
	for key in st:
		var mi := MeshInstance3D.new(); mi.mesh = (st[key] as SurfaceTool).commit(); mi.material_override = Art.cloth("burlap", o.wool) if key == "banner" and o.has("wool") else _fmat(key); mi.name = "fur_" + key   # (a crown's own cloth over its throne)
		if tn <= 1: mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		par.add_child(mi, true)
	if not M.is_empty(): HomeKit.furnish(par, M, {"shadow": tn >= 2}.merged(o))


## dress a house: its furniture for the current tier and one warm light (a hearth's if it has one). Low: plain boxes, the
## light unshadowed and faded with distance; Medium and up: the models, shelves and tables with goods on them, a fire in
## the hearth; High and Ultra add rugs, glass and shadows.
static func dress(H: Dictionary) -> void:
	if H.fur != null and is_instance_valid(H.fur): return
	var P: Dictionary = H.P
	var root: Node3D = H.node
	if not is_instance_valid(root): return
	var tn := tier_n()
	var TI: Dictionary = data().get("tiers", {})
	var fur := Node3D.new(); fur.name = "dressing"; root.add_child(fur)
	var hearth := Vector3.INF
	var L: Array = []
	for it: Dictionary in P.items:
		if int(TI.get(str(it.tier), 0)) > tn and not it.solid: continue   # what you bump into is always drawn
		var xf := Transform3D(Basis(Vector3.UP, float(it.lry)), Vector3((it.lp as Vector2).x, float(it.get("y", 0.0)), (it.lp as Vector2).y))   # (y: hung, or raised on a dais)
		var d := {"k": it.k, "size": it.size, "xf": xf}
		for gk: String in ["goods", "top"]:
			if it.has(gk): d[gk] = it[gk]
		L.append(d)
		if str(it.k) == "hearth" and hearth == Vector3.INF:
			hearth = xf * Vector3(0, 0.6, float((it.size as Vector3).z) / 2.0 + 0.3)
	furniture(fur, L, {"seed": hash(str(P.id)), "ceil": P.ceil}.merged({"wool": P.wool} if P.has("wool") else {}))
	var LD: Dictionary = data().get("light", {})
	var l := OmniLight3D.new(); l.light_color = Color(str(LD.get("color", "#ffc888")))
	l.light_energy = float(LD.get("energy", 1.1))
	l.omni_range = maxf(float(P.S), float(P.DP)) * float(LD.get("range_k", 1.25))
	l.shadow_enabled = tn >= 2
	l.distance_fade_enabled = true; l.distance_fade_begin = float(LD.get("fade_begin", 22.0)); l.distance_fade_length = float(LD.get("fade_len", 8.0))
	var cc: Vector2 = (P.rect as Rect2).get_center() - (P.pivot as Vector2)
	l.position = hearth if hearth != Vector3.INF else Vector3(cc.x, float(P.ceil) - 0.7, cc.y)
	if hearth != Vector3.INF:
		l.light_color = Color("#ff9a50")
		if tn >= 1: l.set_meta("flicker", l.position.x); l.add_to_group("torch")   # the fire's light moves with it (Game._flicker)
	fur.add_child(l)
	for v in root.find_children("*", "VisualInstance3D", true, false): (v as VisualInstance3D).layers |= HOUSE
	l.shadow_caster_mask = 0xFFFFFFFF if str(P.id) == _in else HOUSE
	H.fur = fur; H.lamp = l


static func undress(H: Dictionary) -> void:
	if H.fur != null and is_instance_valid(H.fur): (H.fur as Node).queue_free()
	H.fur = null


static func add(owner: String, H: Dictionary) -> void:
	H.owner = owner
	if not houses.has(owner): houses[owner] = []
	(houses[owner] as Array).append(H)


static func drop(owner: String) -> void:
	for H: Dictionary in houses.get(owner, []): undress(H)
	houses.erase(owner)


static func all() -> Array:
	var out: Array = []
	for k in houses: out.append_array(houses[k])
	return out


## once a frame from Game._process: doors swing for anyone near, dressing by distance (every check_t), g.room, the roof
## over you (Sky.under_roof), and riders turned back at a doorway
static func frame(g, dt: float) -> void:
	var p = g.player
	if p == null: return
	var me := Vector2(p.x, p.z)
	_t -= dt; _say_t -= dt
	var near_r: float = num("near", 30.0)
	var walkers: Array = []
	var gathered := false
	var room := ""
	for k in houses:
		for H: Dictionary in houses[k]:
			var P: Dictionary = H.P
			var fb: PackedFloat32Array = P.foot
			var c := Vector2(fb[0], fb[1])
			H.d = me.distance_to(c)
			if room == "" and hit_point(P.room, me.x, me.y, 0.0): room = str(P.id)
			if float(H.d) > near_r: continue
			if not gathered: walkers = _walkers(g); gathered = true
			DoorKit.swing(H.doors, walkers, dt)
			_ride_check(g, P)
	if room == "" and g.in_wild: room = room_wild(me.x, me.y)
	g.room = room
	if room != _in or (_hid != null and not is_instance_valid(_hid.node)): _came_in(g, room)
	if g.sky != null and "under_roof" in g.sky:
		g.sky.under_roof = g.dun != null and g.dun.ceil_at(me.x, me.y) < 90.0
		g.sky.sun.directional_shadow_max_distance = SkyDay.SUN_FAR if _hid == null or _sees_out(g) else maxf(16.0, 1.5 * maxf(_hid.P.S, _hid.P.DP))
	if _t <= 0.0:
		_t = num("check_t", 0.5)
		_dress_near(g)


## you came into a room, or out of one: its walls hide what is outside (from in here the whole town was drawn behind them),
## and only its lamp throws everybody's shadow. The other houses' lamps throw their own walls' and furniture's
static func _came_in(g, room: String) -> void:
	_in = room; _hid = null
	for H: Dictionary in all():
		if str(H.P.id) == room and is_instance_valid(H.node): _hid = H
		if H.get("lamp") != null and is_instance_valid(H.lamp): H.lamp.shadow_caster_mask = 0xFFFFFFFF if str(H.P.id) == room else HOUSE
	var hid := false
	for o in g.get_tree().get_nodes_in_group("walls_hide"):
		o.visible = _hid != null and (_hid.node as Node).is_ancestor_of(o); hid = hid or o.visible
	if not hid: _hid = null
	g.get_viewport().use_occlusion_culling = hid


## is the doorway or a window (all in the door's wall) of the room you are in anywhere near what you see? If not, the sun's
## shadows need reach no further than the room
static func _sees_out(g) -> bool:
	var cam: Camera3D = g.get_viewport().get_camera_3d()
	if cam == null or (g.split != null and g.split.on): return true
	var P: Dictionary = _hid.P; var c := cam.global_position; var sz: Vector2 = g.get_viewport().get_visible_rect().size
	if not hit_point(P.room, c.x, c.z, 0.0): return true
	var reach := atan(tan(deg_to_rad(cam.fov) / 2.0) * sqrt(1.0 + pow(sz.x / sz.y, 2.0))) + 0.25   # to the corners of the screen, and some
	for i in 10:
		var q: Vector2 = (P.door as Vector2) + (P.u as Vector2) * float(P.S) * (i % 5 - 2) * 0.2
		var d := Vector3(q.x, float(_hid.y0) + (0.1 if i < 5 else 2.3), q.y) - c
		if d.length() < 1.2 or d.angle_to(-cam.global_basis.z) < reach: return true
	return false


static func _walkers(g) -> Array:
	var W: Array = [Vector2(g.player.x, g.player.z)]
	if g.split != null and g.split.on and not (g.split.p2 as Dictionary).is_empty() and g.split.p2.has("x"): W.append(Vector2(float(g.split.p2.x), float(g.split.p2.z)))
	for k in houses:
		for H: Dictionary in houses[k]:
			for v: Dictionary in H.res:
				if v.get("vis", true): W.append(Vector2(float(v.x), float(v.z)))
	if g.in_town and g.people != null:
		for f in g.people.list:
			if f.vis: W.append(Vector2(f.x, f.z))
	for e in g.enemies:
		if not e.dormant and e.hp > 0.0: W.append(Vector2(e.x, e.z))
	return W


## the nearest houses get dressed, up to the tier's cap within dress_in; past dress_out (or past the cap) they're freed
static func _dress_near(g) -> void:
	var D := data()
	var pot := tier_n() == 0
	var din: float = num("dress_in_potato" if pot else "dress_in", 28.0)
	var dout: float = num("dress_out_potato" if pot else "dress_out", 40.0)
	var cap: int = int((D.get("cap", {}) as Dictionary).get(str(Settings.val("quality")), 5))
	var L: Array = all()
	L.sort_custom(func(a, b): return float(a.d) < float(b.d))
	var n := 0
	for H: Dictionary in L:
		if H.get("fixed", false): continue   # drawn by its owner (a shop, a hall): nothing to dress
		var dressed: bool = H.fur != null and is_instance_valid(H.fur)
		if n < cap and (float(H.d) < din or (dressed and float(H.d) < dout)):
			if not dressed:
				dress(H)
				if not pot: _t = 0.0; return   # one house a frame: putting a room's models together takes some ms
			n += 1
		elif dressed: undress(H)


static func _ride_check(g, P: Dictionary) -> void:
	if g.mounts == null or not g.mounts.riding(): return
	var p = g.player
	var R: Dictionary = data().get("ride", {})
	var at: Vector2 = P.door; var nv: Vector2 = P.nv; var u: Vector2 = P.u
	var rel := Vector2(p.x - at.x, p.z - at.y)
	var fwd := rel.dot(nv); var lat := absf(rel.dot(u))
	if lat < float(P.gap) / 2.0 + 0.3 and fwd < float(P.t) / 2.0 + float(R.get("door_in", 0.35)) and fwd > -float(P.t) - 1.5:
		var back := at + nv * (float(P.t) / 2.0 + float(R.get("door_back", 0.9)))
		p.x = back.x; p.z = back.y
		if _say_t <= 0.0:
			_say_t = 4.0
			if g.has_method("say"): g.say("You can't ride indoors. Get down to go in.", Color("#e8d8b0"))


# ------------------------------------------------------------------------------------------------- people

## a house's i-th resident: {key, name, seed (their look), bed, seat, work}. who: key, name, work (Vector2) to override.
static func resident(H: Dictionary, i: int, who: Dictionary = {}) -> Dictionary:
	var P: Dictionary = H.P
	var key: String = str(who.get("key", "%s:%d" % [P.id, i]))
	var beds: Array = P.beds; var seats: Array = P.seats; var work: Array = P.work
	var bed: Dictionary = beds[i % beds.size()].duplicate() if not beds.is_empty() else {"at": P["in"], "ry": P.yaw + PI}
	if not beds.is_empty() and i >= beds.size():   # more folk than beds: two to a bed, side by side
		bed.at = (bed.at as Vector2) + Vector2(cos(float(bed.ry)), -sin(float(bed.ry))) * (0.27 if (i / beds.size()) % 2 == 1 else -0.27)
	return {"key": key, "name": str(who.get("name", "")), "seed": hash(key), "i": i,
		"bed": bed,
		"seat": seats[i % seats.size()] if not seats.is_empty() else {},
		"work": who.get("work", work[i % work.size()])}


## where a resident is at hour hr while at home, and what they do there: {at, ry, clip}. In bed (sleep_bed) from the
## schedule's "bed" to "wake"; otherwise in a seat (sit_eat in the evening, sit_chair) or at the house's work spot.
static func night_spot(H: Dictionary, i: int, hr: float) -> Dictionary:
	var S: Dictionary = data().get("schedule", {})
	var R := resident(H, i)
	var bed_h: float = float(S.get("bed", 21.5)); var wake: float = float(S.get("wake", 6.5))
	if hr >= bed_h or hr < wake: return {"at": R.bed.at, "ry": R.bed.ry, "clip": "sleep_bed"}
	if not (R.seat as Dictionary).is_empty():   # turned to the table it is set at
		var d: Vector2 = (R.seat.get("face", R.seat.at) as Vector2) - (R.seat.at as Vector2)
		return {"at": R.seat.at, "ry": atan2(d.x, d.y) if d != Vector2.ZERO else float(R.seat.ry), "clip": "sit_eat" if hr >= float(S.get("home", 19.0)) else "sit_chair"}
	return {"at": R.work.at, "ry": R.work.ry, "clip": "work"}


## is hour hr a time to be at home? (from "home" in the evening until "out" in the morning)
static func home_time(hr: float) -> bool:
	var S: Dictionary = data().get("schedule", {})
	return hr >= float(S.get("home", 19.0)) or hr < float(S.get("out", 8.0))


## the opening of the beds' nook if exactly one of a and b is in it: [gate], else []
static func via(P: Dictionary, a: Vector2, b: Vector2) -> Array:
	if not P.has("nook"): return []
	var box: PackedFloat32Array = P.nook.box
	return [P.nook.gate] if hit_point(box, a.x, a.y, 0.0) != hit_point(box, b.x, b.y, 0.0) else []


## the way in (or out) between the street and a spot inside: [out, door, in, (the nook's opening,) spot] in straight legs
## (reversed going out)
static func route(H: Dictionary, spot: Vector2, going_in: bool) -> Array:
	var P: Dictionary = H.P
	var L: Array = [P.out, P.door, P["in"]] + via(P, P["in"], spot) + [spot]
	if not going_in: L.reverse()
	return L


## a way along the streets of a settlement from a to b over whole tiles (BFS), with every house footprint blocked, as
## tile centres ending on b. area: the settlement's tiles; key: its cache key (the grid is made once per settlement).
static func street_path(dun: Dungeon, a: Vector2, b: Vector2, area: Rect2i, key: String) -> Array:
	if not _paths.has(key):
		var G := PackedByteArray(); G.resize(area.size.x * area.size.y)
		var F: Array = all().map(func(H: Dictionary) -> PackedFloat32Array: return H.P.foot).filter(func(f: PackedFloat32Array) -> bool:
			return Rect2(area).grow(maxf(f[2], f[3]) * 1.5).has_point(Vector2(f[0], f[1])))   # the houses standing in it, gathered once: asked again for every tile they took a tenth of a second
		for j in area.size.y:
			for i in area.size.x:
				var x := area.position.x + i; var z := area.position.y + j
				var free := not dun.tile_wall(x, z) and dun.thin_at(x, z).is_empty()
				if free:
					for f: PackedFloat32Array in F:
						if hit_point(f, x + 0.5, z + 0.5, 0.0): free = false; break
				G[j * area.size.x + i] = 1 if free else 0
		_paths[key] = G
	var G2: PackedByteArray = _paths[key]
	var W := area.size.x
	var cell := func(q: Vector2) -> Vector2i: return Vector2i(floori(q.x) - area.position.x, floori(q.y) - area.position.y)
	var ok := func(c: Vector2i) -> bool: return c.x >= 0 and c.y >= 0 and c.x < W and c.y < area.size.y and G2[c.y * W + c.x] == 1
	var s: Vector2i = cell.call(a); var e: Vector2i = cell.call(b)
	s = _nearest_free(s, ok); e = _nearest_free(e, ok)
	if s.x < 0 or e.x < 0: return [b]
	var prev := {s: s}; var q: Array = [s]
	while not q.is_empty():
		var c: Vector2i = q.pop_front()
		if c == e: break
		for dv in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var nb: Vector2i = c + dv
			if prev.has(nb) or not ok.call(nb): continue
			prev[nb] = c; q.append(nb)
	if not prev.has(e): return [b]
	var L: Array = []; var c2: Vector2i = e
	while c2 != s: L.push_front(Vector2(c2.x + area.position.x + 0.5, c2.y + area.position.y + 0.5)); c2 = prev[c2]
	L.append(b)
	return L


static func _nearest_free(c: Vector2i, ok: Callable) -> Vector2i:
	if ok.call(c): return c
	for r in range(1, 4):
		for dj in range(-r, r + 1):
			for di in range(-r, r + 1):
				if maxi(absi(di), absi(dj)) == r and ok.call(c + Vector2i(di, dj)): return c + Vector2i(di, dj)
	return Vector2i(-1, -1)


## forget a settlement's street grid (its houses changed)
static func forget_streets(key: String) -> void:
	_paths.erase(key)


## move v (a Dictionary with x, z and path: [Vector2]) along its path at speed; turns v.ry to face the way. True once the
## path is walked.
static func walk(v: Dictionary, dt: float, speed: float) -> bool:
	var L: Array = v.get("path", [])
	var step := speed * dt
	while not L.is_empty() and step > 0.0:
		var to: Vector2 = L[0]
		var d := Vector2(to.x - float(v.x), to.y - float(v.z))
		var n := d.length()
		if n <= step:
			v.x = to.x; v.z = to.y; step -= n; L.pop_front()
			continue
		d /= n
		v.x = float(v.x) + d.x * step; v.z = float(v.z) + d.y * step
		v.ry = atan2(d.x, d.y)
		step = 0.0
	v.path = L
	return L.is_empty()


## residents near you that you can talk to, as Game.talk_target entries {x, z, key, name, extra}
static func talkers(g) -> Array:
	var out: Array = []
	if houses.is_empty() or g.player == null: return out
	var me := Vector2(g.player.x, g.player.z)
	var r: float = num("talk_r", 2.8) + 3.0
	for k in houses:
		for H: Dictionary in houses[k]:
			for v: Dictionary in H.res:
				if not v.get("vis", true) or str(v.get("name", "")) == "": continue
				if me.distance_to(Vector2(float(v.x), float(v.z))) > r: continue
				var ex: Dictionary = (v.get("extra", {}) as Dictionary).duplicate()
				ex.asleep = bool(v.get("asleep", false))
				out.append({"x": float(v.x), "z": float(v.z), "key": str(v.key), "name": str(v.name), "extra": ex})
	return out
