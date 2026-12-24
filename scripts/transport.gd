class_name Transport
extends Node3D
## Getting about (port of the original's v127 stage G transport: TRN, trnRide, trnPosts, the portals, boats,
## cable lifts, the Old Line and caravans). Every ride follows a real route between two real places; only
## portals jump.
## - A coach post outside every realm (Aldmoor's by its gate): coaches to any post you've found, or your own
##   wagon (no fares, better axles and bed) that carries cargo between posts for pay.
## - Portals: a waystone at every post (these were settlement portals), dungeon portals by the great dungeons, ancient arches in the
##   wilds (woken once for a fee, then in your Portal Directory), hidden one-way arches, and your own portal stone.
## - Boats: landings on lake shores sell a rowboat, sailing boat or cog; you steer it across the water and it
##   waits where you step ashore. Ferries run between landings you've visited across the same water.
## - Cable lifts in the high and broken lands: three stations on one cable.
## - The Old Line: miners' rail halts all over, each linked to its neighbours; carts roll between them.
## - Trading caravans wander the roads and sell traversal gear anywhere.
## The routes you know, your wagon, boat, cargo and woken portals live in the shared world (prog.trn).

const BOAT := {"row": {"n": "Rowboat", "p": 600, "v": 5.0, "d": "Small and slow, and it goes anywhere there is water."},
	"sail": {"n": "Sailing boat", "p": 2400, "v": 8.5, "d": "Quick across open water."},
	"cog": {"n": "Cog", "p": 9000, "v": 7.5, "d": "A proper ship. Ferrymen wave you through, so ferries cost you nothing."}}
const NA := ["Ash", "Bram", "Cold", "Dun", "Elder", "Fen", "Grey", "Hollow", "Iron", "Kes", "Long", "Marl", "Nether", "Old", "Pike", "Quill", "Red", "Stone", "Thorn", "Under", "Vale", "Wind"]
const NB := ["ford", "gate", "haven", "mouth", "reach", "stead", "wick", "holm", "cross", "fall", "mere", "rest"]
const KINDS := ["aportal", "hportal", "dock", "lift", "rail"]

var g
var ride := {}       # a ride along a route: {kind, pts, v, h, hop, name, i, d, y, tot, left, node, end}
var boat := {}       # you're in your boat: {k, v, sp, stuck, node, d}
var posts: Array = []
var dports: Array = []
var sites: Array = []    # transport sites built near you: {kind, key, node, ...}
var bare := {}           # Old Line halts no line can reach (keys): not built
var spots: Array = []    # things G can use: {kind, x, z, label, o}
var car := {}
var car_t := 120.0
var parked = null
var own_node = null
var t := 0.0
var near_s = null
var ui := {}         # what the transport page shows: {kind, o}


func S() -> Dictionary:
	var T = g.prog.get("trn")
	if not (T is Dictionary): T = {"v": 1}; g.prog.trn = T
	for k in ["port", "seen"]:
		if not (T.get(k) is Dictionary): T[k] = {}
	for k in ["wagon", "boat", "cargo", "own"]:
		if not T.has(k): T[k] = null
	for q in T.port.values():   # older saves woke "settlement portals": only the names they show change
		if q is Dictionary and str(q.get("t", "")) == "Settlement portal":
			q.t = "Waystone"; q.n = str(q.get("n", "")).trim_suffix(" Gate") + " Waystone"
	return T


func busy() -> bool: return not ride.is_empty() or not boat.is_empty()


static func dir_name(dx: float, dz: float) -> String:
	return ["north", "north-east", "east", "south-east", "south", "south-west", "west", "north-west"][posmod(roundi(atan2(dx, -dz) / (PI / 4.0)), 8)]


static func name_of(si: int, sj: int, k: int) -> String:
	return NA[int(Move._h(si, sj, k) * NA.size()) % NA.size()] + NB[int(Move._h(si, sj, k + 1) * NB.size()) % NB.size()]


func _free(x: float, z: float) -> bool:
	return not g.wild.is_wall(x, z) and not g.wild.in_water(x, z) and Wild.land_at(x, z) != "sea"


## the nearest open, dry tile to (x, z), within R
func spot(x: float, z: float, R := 40) -> Vector2:
	var cx := floori(x); var cz := floori(z)
	for r in R + 1:
		var n := maxi(1, r * 6)
		for k in n:
			var a := float(k) / n * TAU
			var px := floori(cx + cos(a) * r); var pz := floori(cz + sin(a) * r)
			if _free(px + 0.5, pz + 0.5): return Vector2(px + 0.5, pz + 0.5)
	return Vector2.INF


func out() -> bool: return g.in_wild and not g.in_cave and not Wild.deep and g.realm_world.in_dun == ""


static var _cfg := {}
## the Old Line's rules and the coach's route (data/transport.json)
static func cfg() -> Dictionary:
	if _cfg.is_empty():
		var f := FileAccess.open("res://data/transport.json", FileAccess.READ)
		if f != null:
			var d = JSON.parse_string(f.get_as_text())
			if d is Dictionary: _cfg = d
		if _cfg.is_empty(): _cfg = {"rail": {}, "coach": {}}
	return _cfg


static var _links := {}
## whether the Old Line runs straight between two halts (P2#7, P2#8: track crossed squares, shop floors, walls and
## villages, and climbed near-vertical slopes)
func link_ok(A: Dictionary, B: Dictionary) -> bool:
	if A.has("si") and B.has("si") and not plan().straight.is_empty(): return plan().straight.has(Vector4i(A.si, A.sj, B.si, B.sj))
	var key := "%s|%s" % ([A.key, B.key] if str(A.key) < str(B.key) else [B.key, A.key])
	if not _links.has(key): _links[key] = way_ok(PackedVector2Array([Vector2(A.x, A.z), Vector2(B.x, B.z)]))
	return _links[key]


## whether track can run along w (world points): it keeps off every settlement, village and ruin, and over the hills a
## gentle line would never stand more than lift_m above the ground. From the world's own lattice: no chunk is made.
func way_ok(w: PackedVector2Array) -> bool:
	var R: Dictionary = cfg().get("rail", {})
	var L := way_len(w)
	var n := maxi(2, ceili(L / float(R.get("sample_m", 4.0))))
	var clear := float(R.get("settle_clear_m", 4.0))
	var P := along(w, 0.0, L, n)
	var hs := PackedFloat32Array(); hs.resize(n + 1)
	for i in n + 1:
		var q := P[i]
		if i > 0 and i < n and not SafeZone.at(g, q.x, q.y, clear - SafeZone.pad()).is_empty(): return false
		var v := Wild.lat_raw(roundi(q.x / Wild.LAT), roundi(q.y / Wild.LAT))
		hs[i] = v.x + v.y
	# every place of the world plan with walls (ruins, abandoned villages) the quiet ground leaves out
	var TT: Dictionary = Structs.types()
	for S0 in Structs.list:
		var c := Vector2(float(S0.x), float(S0.z)); var r := float(TT.get(str(S0.t), {}).get("r", 12.0)) + clear
		for i in w.size() - 1:
			if c.distance_to(Geometry2D.get_closest_point_to_segment(c, w[i], w[i + 1])) < r: return false
	# nor through what else was built there (a cave's mound, a house for sale, a camp's wall), like the main roads
	for q in along(w, 0.0, L, ceili(L)):
		if Realms._in_way(q): return false
	return lift(hs, L / n, tan(deg_to_rad(float(R.get("max_grade_deg", 14.0))))) <= float(R.get("lift_m", 3.0))


static func way_len(w: PackedVector2Array) -> float:
	var L := 0.0
	for i in w.size() - 1: L += w[i].distance_to(w[i + 1])
	return L


## n + 1 points evenly spaced along w, from s0 to s1 metres
static func along(w: PackedVector2Array, s0: float, s1: float, n: int) -> PackedVector2Array:
	var out := PackedVector2Array(); out.resize(n + 1)
	var i := 0; var at := 0.0   # w[i] lies at metres along
	for k in n + 1:
		var s := s0 + (s1 - s0) * k / n
		while i < w.size() - 2 and s > at + w[i].distance_to(w[i + 1]): at += w[i].distance_to(w[i + 1]); i += 1
		out[k] = w[i].move_toward(w[i + 1], s - at)
	return out


## a way with its corners rounded off (the ends stay)
static func rounded(w: PackedVector2Array) -> PackedVector2Array:
	for k in 3:
		if w.size() < 3: break
		var o := PackedVector2Array([w[0]])
		for i in range(1, w.size() - 1): o.append(w[i].lerp(w[i - 1], 0.25)); o.append(w[i].lerp(w[i + 1], 0.25))
		o.append(w[-1]); w = o
	return w


static var _plan := {}
static var _plan_mtx := Mutex.new()
## the Old Line as it was baked (data/rail_ways.json, `-- --railbake`): where every halt stands, which straight lines run,
## and the ways round (100 halts had every straight line refused, so these go to the nearest halt that can be reached, by
## a bend or two). {halts: cell -> Vector2, straight: Vector4i(cell, cell) -> true, ways: cell -> [[the other halt's cell,
## points between]], by: chunk -> the pieces of line [from, to] that cross it}. Worker threads ask too (Wild.gen_data).
static func plan() -> Dictionary:
	if not _plan.is_empty(): return _plan
	_plan_mtx.lock()
	if _plan.is_empty():
		var f := FileAccess.open("res://data/rail_ways.json", FileAccess.READ)
		var d = JSON.parse_string(f.get_as_text()) if f != null else null
		var B: Dictionary = d if d is Dictionary else {}
		var P := {"halts": {}, "straight": {}, "ways": {}, "by": {}, "clear": float(cfg().get("rail", {}).get("clear_m", 2.0))}
		var cell := func(s: String) -> Vector2i: return Vector2i(int(s.get_slice(":", 0)), int(s.get_slice(":", 1)))
		for k: String in B.get("halts", {}): P.halts[cell.call(k)] = Vector2(float(B.halts[k][0]) + 0.5, float(B.halts[k][1]) + 0.5)
		var lines: Array = []
		for k: String in B.get("straight", []):
			var a: Vector2i = cell.call(k.get_slice("|", 0)); var b: Vector2i = cell.call(k.get_slice("|", 1))
			P.straight[Vector4i(a.x, a.y, b.x, b.y)] = true; P.straight[Vector4i(b.x, b.y, a.x, a.y)] = true
			lines.append(PackedVector2Array([P.halts[a], P.halts[b]]))
		for k: String in B.get("ways", {}):
			var a: Vector2i = cell.call(k.get_slice("|", 0)); var b: Vector2i = cell.call(k.get_slice("|", 1)); var W := PackedVector2Array()
			for q in B.ways[k]: W.append(Vector2(float(q[0]), float(q[1])))
			var Q := W.duplicate(); Q.reverse()
			P.ways.get_or_add(a, []).append([b, W]); P.ways.get_or_add(b, []).append([a, Q])
			if P.halts.has(a) and P.halts.has(b): W = W.duplicate(); W.insert(0, P.halts[a]); W.append(P.halts[b]); lines.append(rounded(W))
		var CH := float(Wild.CH)
		for w: PackedVector2Array in lines:
			for i in w.size() - 1:
				var r := Rect2(w[i], Vector2.ZERO).expand(w[i + 1]).grow(8.0)
				for cj in range(floori(r.position.y / CH), floori(r.end.y / CH) + 1):
					for ci in range(floori(r.position.x / CH), floori(r.end.x / CH) + 1):
						var c := Vector2(ci + 0.5, cj + 0.5) * CH
						if c.distance_to(Geometry2D.get_closest_point_to_segment(c, w[i], w[i + 1])) < CH * 0.71 + 8.0: P.by.get_or_add(Wild.chunk_key(ci, cj), []).append([w[i], w[i + 1]])
		_plan = P
	_plan_mtx.unlock()
	return _plan


static func ways() -> Dictionary: return plan().ways


## the Old Line keeps its way clear: no tree or rock stands within clear_m of the track (Wild.gen_data; carts drove through them)
static func clear_track(ci: int, cj: int, tiles: PackedByteArray) -> void:
	if not plan().by.has(Wild.chunk_key(ci, cj)): return
	var m: float = plan().clear
	for i in tiles.size():
		if tiles[i] != Wild.T_TREE and tiles[i] != Wild.T_ROCK: continue
		var q := Vector2(ci * Wild.CH + i % Wild.CH + 0.5, cj * Wild.CH + i / Wild.CH + 0.5)
		if on_track(ci, cj, q, m): tiles[i] = Wild.T_GRASS


## does a line's track run within m of a point of this chunk?
static func on_track(ci: int, cj: int, q: Vector2, m: float) -> bool:
	return plan().by.get(Wild.chunk_key(ci, cj), []).any(func(s): return q.distance_to(Geometry2D.get_closest_point_to_segment(q, s[0], s[1])) < m)


## the lines that run from a halt: [{o: the halt at the other end, way: world points from here to there}]
func lines_of(s: Dictionary) -> Array:
	var out: Array = []
	var a := Vector2(s.x, s.z)
	for nb in [[1, 0], [0, 1], [-1, 0], [0, -1]]:
		var o = rail_at(s.si + nb[0], s.sj + nb[1])
		if o != null and a.distance_to(Vector2(o.x, o.z)) > 4.0 and link_ok(s, o): out.append({"o": o, "way": PackedVector2Array([a, Vector2(o.x, o.z)])})
	for e: Array in ways().get(Vector2i(s.si, s.sj), []):
		var o = rail_at(e[0].x, e[0].y)
		if o == null: continue
		var w := PackedVector2Array([a]); w.append_array(e[1]); w.append(Vector2(o.x, o.z))
		out.append({"o": o, "way": rounded(w)})
	return out


## how high (m) a line no steeper than grade must stand over ground heights hs (spaced step m) to never cut into it
static func lift(hs: PackedFloat32Array, step: float, grade: float) -> float:
	var y := hs.duplicate()
	for i in range(1, y.size()): y[i] = maxf(y[i], y[i - 1] - grade * step)
	for i in range(y.size() - 2, -1, -1): y[i] = maxf(y[i], y[i + 1] - grade * step)
	var top := 0.0
	for i in y.size(): top = maxf(top, y[i] - hs[i])
	return top


## a coach's way from post A to post B (P2#9: it drove a straight line through trees, walls and Lower Aldmoor's
## houses): out of A's realm by its street to the road, along the roads to the junction west of Aldmoor and out along
## B's road, then in by B's street; where the two roads run together it doesn't go back and forth
func coach_route(A: Dictionary, B: Dictionary) -> Array:
	Realms.ensure()
	var la := _leg(A); var lb := _leg(B)
	var k := 0
	while k < mini(la.size(), lb.size()) and la[k].distance_to(lb[k]) < 1.0: k += 1
	var pts: Array = []
	for i in range(la.size() - 1, maxi(0, k - 1) - 1, -1): pts.append(la[i])
	for i in range(k, lb.size()): pts.append(lb[i])
	return _ease(_mend(pts)).map(func(q: Vector2) -> Dictionary: return {"x": q.x, "z": q.y})


## from the junction to a post: its realm's road, then from the road's end by the streets to the post
func _leg(P: Dictionary) -> Array:
	var r: PackedVector2Array = Realms.routes.get(str(P.id), PackedVector2Array())
	var L: Array = []
	if str(P.id) == "aldmoor":   # Aldmoor's road runs from its gate to the junction: walk it backwards
		for i in range(r.size() - 1, -1, -1): L.append(r[i])
	else:
		for q in r: L.append(q)
	if L.is_empty(): return [Vector2(P.x, P.z)]
	# the post may stand beside the road rather than at its end (Aldmoor's does): leave the road a little before it draws
	# level, not at the gate and back
	var at := Vector2(P.x, P.z); var n := L.size() - 1
	for i in range(L.size() - 1, maxi(0, L.size() - 25), -1):
		if L[i].distance_to(at) < L[n].distance_to(at): n = i
	if n < L.size() - 1: L = L.slice(0, maxi(1, n - 2))
	var st := _street(L[-1], at)
	L.append_array(st if not st.is_empty() else [Vector2(P.x, P.z)])
	return L


func _blocked(q: Vector2) -> bool:
	var i := floori(q.x); var j := floori(q.y)
	return g.wild.tile_wall(i, j) or g.wild.tile(i, j) == Wild.T_HFLOOR or not g.wild.thin_at(i, j).is_empty()


## by a settlement or a ruin, where the road's middle runs over a house floor or a wall (Lower Aldmoor's and the road
## towns' houses stand on their road's edge, a ruin's stones on it), go round by the street. Only there is the ground
## looked at, a metre at a time.
func _mend(L: Array) -> Array:
	var R := float(cfg().get("coach", {}).get("mend_m", 40.0))
	var bb := Rect2(L[0], Vector2.ZERO)
	for q in L: bb = bb.expand(q)
	bb = bb.grow(R + 40.0)
	var TT: Dictionary = Structs.types()
	var ruins: Array = (Structs.list + Realms.ruins + Realms.caves + Realms.camps + Realms.lairs + Realms.TITANS + Realms.forges).filter(func(P): return bb.has_point(Vector2(float(P.x), float(P.z))))
	var near := func(q: Vector2) -> bool:
		if not SafeZone.at(g, q.x, q.y, R - SafeZone.pad()).is_empty(): return true
		for P in ruins:
			if q.distance_to(Vector2(float(P.x), float(P.z))) < float(TT.get(str(P.get("t", "")), {}).get("r", 12.0)) + R: return true
		return false
	var dense: Array = []
	var was: bool = near.call(L[0])
	for i in L.size() - 1:
		var a: Vector2 = L[i]; var b: Vector2 = L[i + 1]
		var nb: bool = near.call(b)
		var m := maxi(1, ceili(a.distance_to(b))) if (was or nb) else 1
		for k in m: dense.append(a.lerp(b, float(k) / m))
		was = nb
	dense.append(L[-1])
	var out: Array = []
	var i := 0
	while i < dense.size():
		if i == 0 or i == dense.size() - 1 or not near.call(dense[i]) or not _blocked(dense[i]): out.append(dense[i]); i += 1; continue
		var j := i
		while j < dense.size() - 1 and _blocked(dense[j]): j += 1
		var st := _street(out[-1], dense[j])
		if st.size() > 2: out.append_array(st.slice(1, st.size() - 1))
		i = j
	return out


## the ways round stitched on by _mend and _street go tile by tile and join the road at right angles: pull straight every
## out-and-back a coach has room to drive past, then round the corners. Ground is only looked at where the points stand
## a metre apart (by a settlement or ruin, as in _mend) and at sharp turns; no point moves onto a wall, a floor or water.
func _ease(L: Array) -> Array:
	var C: Dictionary = cfg().get("coach", {})
	var far := float(C.get("pull_m", 24.0))
	var seen := {}
	var bad := func(q: Vector2) -> bool:
		var c := Vector2i(q.floor())
		if not seen.has(c): seen[c] = _blocked(q) or g.wild.tile(c.x, c.y) == Wild.T_WATER
		return seen[c]
	var pull := func(i: int) -> Vector2:   # the straight that saves most from point i: [how many points on, metres saved]
		var best := Vector2(1, 0); var run := 0.0
		for k in range(1, L.size() - i):
			run += L[i + k].distance_to(L[i + k - 1])
			if run > far: break
			var a: Vector2 = L[i]; var b: Vector2 = L[i + k]; var d := a.distance_to(b)
			if run - d < maxf(best.y, d * 0.12 + 0.5): continue
			var side := (b - a).normalized().orthogonal() * 0.9; var m := maxi(1, ceili(d * 2.0))
			if range(1, m).any(func(e: int) -> bool: var q := a.lerp(b, float(e) / m); return bad.call(q) or bad.call(q + side) or bad.call(q - side)): continue
			best = Vector2(k, run - d)
		return best
	var out: Array = [L[0]]
	var i := 0
	var now: Vector2 = pull.call(0)
	while i < L.size() - 1:
		var next: Vector2 = pull.call(i + 1) if i + 1 < L.size() - 1 else Vector2(1, 0)
		if now.x > 1.0 and now.y >= next.y:   # a later start would save less: drive straight across from here
			var d: float = L[i].distance_to(L[i + int(now.x)])
			for e in range(1, maxi(1, roundi(d))): out.append(L[i].lerp(L[i + int(now.x)], e / roundf(d)))
			i += int(now.x); out.append(L[i])
			now = pull.call(i) if i < L.size() - 1 else Vector2(1, 0)
		else: i += 1; out.append(L[i]); now = next
	for t in int(C.get("ease", 24)):
		var was := out.duplicate()
		for k in range(1, was.size() - 1):
			var a: Vector2 = was[k] - was[k - 1]; var b: Vector2 = was[k + 1] - was[k]
			if maxf(a.length(), b.length()) > 1.8 and absf(a.angle_to(b)) < 0.35: continue   # out on the road the points stand 3 m apart and the road is its own curve
			var q: Vector2 = (was[k - 1] + was[k] * 2.0 + was[k + 1]) / 4.0
			if not (bad.call(q) or bad.call((q + out[k - 1]) / 2.0) or bad.call((q + was[k + 1]) / 2.0)): out[k] = q
	return out


## a way through open ground from a to b (within 16 m of the box round them): a breadth-first walk that keeps off walls,
## house floors and thin walls, trees and water, and first tries for a street wide enough for a coach; [] if none
func _street(a: Vector2, b: Vector2) -> Array:
	var box := Rect2(a, Vector2.ZERO).expand(b).grow(16.0)
	var x0 := floori(box.position.x); var z0 := floori(box.position.y)
	var w := ceili(box.size.x) + 1; var h := ceili(box.size.y) + 1
	var open := PackedByteArray(); open.resize(w * h)
	for j in h:
		for i in w:
			var t: int = g.wild.tile(x0 + i, z0 + j)
			open[j * w + i] = 0 if g.wild.tile_wall(x0 + i, z0 + j) or t == Wild.T_HFLOOR or t == Wild.T_WATER or not g.wild.thin_at(x0 + i, z0 + j).is_empty() else 1
	var s := Vector2i(clampi(floori(a.x) - x0, 0, w - 1), clampi(floori(a.y) - z0, 0, h - 1))
	var e := Vector2i(clampi(floori(b.x) - x0, 0, w - 1), clampi(floori(b.y) - z0, 0, h - 1))
	for wide in [true, false]:
		var ok := func(c: Vector2i) -> bool:
			if c.x < 0 or c.y < 0 or c.x >= w or c.y >= h: return false
			if c == s or c == e: return true
			if open[c.y * w + c.x] == 0: return false
			if not wide: return true
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var q: Vector2i = c + d
				if q.x < 0 or q.y < 0 or q.x >= w or q.y >= h or open[q.y * w + q.x] == 0: return false
			return true
		var from := PackedInt32Array(); from.resize(w * h); from.fill(-1)
		from[s.y * w + s.x] = s.y * w + s.x
		var fr: Array = [s]; var hd := 0
		while hd < fr.size() and from[e.y * w + e.x] < 0:
			var c: Vector2i = fr[hd]; hd += 1
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1)]:
				var q: Vector2i = c + d
				if not ok.call(q) or from[q.y * w + q.x] >= 0: continue
				if d.x != 0 and d.y != 0 and not (ok.call(Vector2i(c.x + d.x, c.y)) and ok.call(Vector2i(c.x, c.y + d.y))): continue   # no cutting a corner
				from[q.y * w + q.x] = c.y * w + c.x; fr.append(q)
		if from[e.y * w + e.x] < 0: continue
		var path: Array = []
		var k := e.y * w + e.x
		while true:
			path.push_front(Vector2(x0 + k % w + 0.5, z0 + k / w + 0.5))
			if k == s.y * w + s.x: break
			k = from[k]
		path[0] = a; path[-1] = b
		return path
	return []


# ---------------------------------------------------------------- meshes

## what a colour stands for: [texture set, its average colour]; any other colour is planks
const STUFF := {"ece2cc": ["people/linen", "#acb1b9"], "c8605a": ["people/linen", "#acb1b9"], "c8c8d0": ["world/town_stone", "#716c62"],
	"6a6a70": ["world/iron", "#93918f"], "1a1814": ["world/iron", "#93918f"], "2a2420": ["world/iron", "#93918f"]}

func _m(c: Color) -> StandardMaterial3D:
	var S: Array = STUFF.get(c.to_html(false), ["world/planks", "#625043"]); var a := Color(S[1])
	return HouseKit.mat(S[0], Color(c.r / a.r, c.g / a.g, c.b / a.b)) as StandardMaterial3D


func _box(par: Node3D, s: Vector3, p: Vector3, c: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new(); var b := BoxMesh.new(); b.size = s; mi.mesh = b; mi.material_override = _m(c); mi.position = p; HouseKit.stand(mi); par.add_child(mi)
	return mi


## which of our own models (scripts/prop_kit.gd) draws each wheeled kind; the box build below is only the fallback
const PORT_ROWS := 12   # portals on one page of the Portal Directory
const MODELS := {"coach": "coach_v2", "wagon": "wagon_v2", "caravan": "caravan_v2", "cart": "minecart_v2"}


## a coach, wagon, caravan, cart, gondola or boat (trnMesh)
func vmesh(kind: String) -> Node3D:
	var n := Node3D.new(); var wheels: Array = []
	var wheel := func(x: float, z: float, r: float):
		var w := MeshInstance3D.new(); var cm := CylinderMesh.new(); cm.top_radius = r; cm.bottom_radius = r; cm.height = 0.08; cm.radial_segments = 10
		w.mesh = cm; w.material_override = _m(Color("#3a2a1a")); w.rotation.z = PI / 2.0; w.position = Vector3(x, r, z); n.add_child(w); wheels.append(w)
	var own: Node3D = PropKit.make(MODELS[kind], Color("#ffc46a"), PropKit.DIR, {"rust": Color("#a87a66")} if kind == "cart" else ({"canvas": Color("#a8926c")} if kind == "coach" else {})) if MODELS.has(kind) else null
	if own != null:   # our own carriage or mine cart model; its wheel parts are what spin
		own.name = "model"; n.add_child(own)
		for w in own.find_children("wheel_*", "Node3D", true, false): wheels.append(w)
		if kind != "cart":
			var tz := float(cfg().get("coach", {}).get("team_z", {}).get("horse", 2.42))
			var team: Array = []
			for s in [-0.35, 0.35]:
				var hb2 := PackBeast.make("draft:horse")
				if hb2 != null: hb2.position = Vector3(s, 0, tz); n.add_child(hb2)
				team.append(hb2)
			Harness.rig(own, team)   # collars, traces, reins and the pole's bar
		n.set_meta("wheels", wheels); n.set_meta("model", MODELS[kind])
		return n
	match kind:
		"coach", "wagon", "caravan":
			_box(n, Vector3(1.3, 0.12, 2.4), Vector3(0, 0.55, 0), Color("#8a6448"))
			for s in [-1.0, 1.0]:
				_box(n, Vector3(0.08, 0.5, 2.4), Vector3(s * 0.62, 0.85, 0), Color("#9a7454"))
				wheel.call(s * 0.72, 0.8, 0.42); wheel.call(s * 0.72, -0.8, 0.42)
			_box(n, Vector3(1.3, 0.5, 0.08), Vector3(0, 0.85, -1.18), Color("#9a7454"))
			if kind != "wagon":
				var c := MeshInstance3D.new(); var cm2 := CylinderMesh.new(); cm2.top_radius = 0.72; cm2.bottom_radius = 0.72; cm2.height = 2.2; cm2.radial_segments = 12
				c.mesh = cm2; c.material_override = _m(Color("#c8605a") if kind == "caravan" else Color("#ece2cc")); c.rotation.x = PI / 2.0; c.position = Vector3(0, 1.05, -0.05); c.scale = Vector3(1, 1, 0.9); n.add_child(c)
			for s in [-0.35, 0.35]:
				var hb := PackBeast.make("draft:horse")   # the pack's bridled horse; it walks when the coach moves
				if hb != null: hb.position = Vector3(s, 0, 2.3); n.add_child(hb); continue
				Mounts._ell(0.22, 0.3, 0.6, _m(Color("#6a4a2e")), Vector3(s, 0.75, 2.2), n)
				_box(n, Vector3(0.1, 0.5, 0.1), Vector3(s, 0.35, 2.5), Color("#6a4a2e")); _box(n, Vector3(0.1, 0.5, 0.1), Vector3(s, 0.35, 1.9), Color("#6a4a2e"))
				Mounts._ell(0.12, 0.16, 0.25, _m(Color("#6a4a2e")), Vector3(s, 1.05, 2.85), n)
		"cart":
			_box(n, Vector3(0.9, 0.5, 1.3), Vector3(0, 0.55, 0), Color("#6a5a4a")); _box(n, Vector3(0.8, 0.08, 1.2), Vector3(0, 0.82, 0), Color("#2a2420"))
			for s in [-1.0, 1.0]: wheel.call(s * 0.45, 0.45, 0.2); wheel.call(s * 0.45, -0.45, 0.2)
		"gondola":
			_box(n, Vector3(1.2, 0.07, 1.6), Vector3(0, -0.72, 0), Color("#6a5034"))   # an open basket of boards on two iron arms
			for s: float in [-1.0, 1.0]:
				_box(n, Vector3(0.05, 0.86, 1.6), Vector3(s * 0.6, -0.28, 0), Color("#8a6444")); _box(n, Vector3(1.2, 0.86, 0.05), Vector3(0, -0.28, s * 0.8), Color("#8a6444"))
				_box(n, Vector3(0.1, 0.07, 1.72), Vector3(s * 0.6, 0.18, 0), Color("#4a3a26")); _box(n, Vector3(1.12, 0.07, 0.1), Vector3(0, 0.18, s * 0.8), Color("#4a3a26"))
				for z: float in [-0.8, 0.8]: _box(n, Vector3(0.11, 1.0, 0.11), Vector3(s * 0.6, -0.27, z), Color("#4a3a26"))
				var arm := _box(n, Vector3(0.045, 1.5, 0.045), Vector3(s * 0.35, 0.93, 0), Color("#2a2420")); arm.rotation.z = s * 0.36
			_box(n, Vector3(0.3, 0.07, 0.08), Vector3(0, 1.64, 0), Color("#2a2420")); _box(n, Vector3(0.05, 0.22, 0.22), Vector3(0, 1.76, 0), Color("#2a2420"))
		_:
			var mats := {"hull": _m(Color("#7a5434")), "floor": _m(Color("#9a7a54")), "wood": HouseKit.mat("people/leather", Color(0.6, 0.46, 0.31)), "sail": _m(Color("#ece2cc")), "trim": Art.cloth("linen", Color("#a03a32")), "rope": Art.cloth("burlap", Color("#a08a5a"))}
			var M := Boats.meshes(kind)
			for k: String in M:
				var mi := MeshInstance3D.new(); mi.mesh = M[k]; mi.material_override = mats[k]; n.add_child(mi)
			if kind == "row":   # its oars, which dip as you row (_boat_tick)
				var oars: Array = []
				for sx: float in [-1.0, 1.0]:
					var o := MeshInstance3D.new(); o.mesh = Boats.oar(sx); o.material_override = mats.floor; o.position = Vector3(sx * Boats.HULL.row[1], Boats.HULL.row[2] + 0.1, 0.32); o.rotation.z = -sx * 0.24; n.add_child(o); oars.append(o)
				n.set_meta("oars", oars)
	n.set_meta("wheels", wheels)
	return n


func portal_mesh(col: Color) -> Node3D:
	var n := Node3D.new()
	for s in [-1.0, 1.0]: _box(n, Vector3(0.4, 3.0, 0.4), Vector3(s * 1.1, 1.5, 0), Color("#c8c8d0"))
	_box(n, Vector3(2.8, 0.4, 0.5), Vector3(0, 3.1, 0), Color("#c8c8d0"))
	var v := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(1.8, 2.8); pm.orientation = PlaneMesh.FACE_Z; v.mesh = pm
	var vm := StandardMaterial3D.new(); vm.albedo_color = Color(col, 0.45); vm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; vm.cull_mode = BaseMaterial3D.CULL_DISABLED
	vm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; v.material_override = vm; v.position.y = 1.5; n.add_child(v)
	var l := OmniLight3D.new(); l.light_color = col; l.light_energy = 0.7; l.omni_range = 5.0; l.position.y = 1.5; n.add_child(l)
	return n


func _label(n: Node3D, txt: String, y: float, c := Color("#f6cf4e")) -> void:
	if txt == "": return
	Signs.tag(n, txt, Vector3(0, y, 0), c)


func _place(n: Node3D, x: float, z: float) -> Node3D:
	n.position = Vector3(x, Wild.gy(x, z), z); add_child(n)
	return n


# ---------------------------------------------------------------- posts: one outside every realm

func _posts() -> Array:
	if not posts.is_empty() or Realms.K.is_empty(): return posts
	for id in Realms.K:
		var K: Dictionary = Realms.K[id]
		var home: bool = id == "aldmoor"
		var c := spot(g.wild.gate.x - 9.0, g.wild.gate.y + 6.0, 30) if home else spot(float(K.x) + 10.0, float(K.z) + 10.0, 40)
		if c == Vector2.INF: continue
		posts.append({"id": id, "n": Realms.REALMS.filter(func(r): return r.id == id)[0].name, "x": c.x, "z": c.y, "home": home, "node": null, "cm": null})
	return posts


## the coachmaster: a man by his coach's door at every post (look "coachmaster", data/looks.json; each post's own
## colours as folk_looks.json alias "coachmaster_<post>"), with his name tag. He is a child of the post's node, so he
## comes and goes with it; the post's prompt and its talk (game.gd, "post:<id>") are bound to where he stands.
func _coachmaster(P: Dictionary, n: Node3D) -> Vector2:
	var at := Vector2(P.x + 1.0, P.z + 0.6)
	for o in [Vector2(1.1, 1.3), Vector2(1.0, 0.7), Vector2(0.2, 2.6), Vector2(-1.3, 1.3)]:   # by the coach door, clear of the sign board
		if _free(P.x + o.x, P.z + o.y): at = Vector2(P.x + o.x, P.z + o.y); break
	var who := "coachmaster_" + str(P.id)
	if not Folk._table().get("alias", {}).has(who): who = "coachmaster"
	var f := Folk.make("merchant", "", "", 1.0, hash("coachmaster:" + str(P.id)), who)
	f.name = "coachmaster"
	f.position = Vector3(at.x - P.x, Wild.gy(at.x, at.y) - Wild.gy(P.x, P.z), at.y - P.z)   # the post node stands at the post's own ground height
	f.player_ref = g.player; f.work_hint = "the coachmaster"
	n.add_child(f)
	Signs.tag(f, "Coachmaster", Vector3(0, 2.15, 0), Color("#ffd27a"))
	P.cm = f; P.cx = at.x; P.cz = at.y
	return at


## coachmasters turn to you as you come up (the head leads, the body follows), and back to the road when you go
func _cm_tick(dt: float) -> void:
	var p = g.player
	for P in posts:
		var f = P.get("cm")
		if f == null or not is_instance_valid(f): continue
		var near := Vector2(float(P.cx) - p.x, float(P.cz) - p.z).length() < 9.0
		f.watch(atan2(p.x - float(P.cx), p.z - float(P.cz)) if near else 0.0, dt)


func _dports() -> Array:
	if not Realms.USE_LEGACY_DUNGEONS: return dports   # the kingdom dungeons are retired: no portals by them
	if not dports.is_empty() or Realms.K.is_empty(): return dports
	for id in Realms.K:
		var D = Realms.K[id].get("dun")
		if not (D is Dictionary): continue
		var c := spot(float(D.x) - 6.0, float(D.z) + 4.0, 30)
		if c == Vector2.INF: continue
		dports.append({"id": "d_" + id, "n": str(D.n), "t": "Dungeon portal", "x": c.x, "z": c.y, "fee": Realms.DUN_PORTAL_FEE, "lv": 5, "d": "Stands outside %s." % D.n, "node": null})
	return dports


func post_portal(P: Dictionary) -> Dictionary:
	# the settlement portals became waystones (owner, 20 Dec 2026): same id ("s_" + post), same travel, new look and name
	return {"id": "s_" + P.id, "n": P.n + " Waystone", "t": "Waystone", "x": P.x - 3.5, "z": P.z + 1.6, "fee": 300, "lv": 0, "d": "A carved standing stone beside the coach post outside %s." % P.n}


## a waystone: our own carved stone (props_v2.py), its runes lit when you have woken it; the old arch if the model is missing
func waystone_mesh(lit: bool) -> Node3D:
	var n: Node3D = PropKit.make("waystone", Color("#7ad0f0") if lit else Color("#3a4a58"))
	if n == null: return portal_mesh(Color("#7ad0f0"))
	var l := OmniLight3D.new(); l.light_color = Color("#7ad0f0"); l.light_energy = 0.6 if lit else 0.0; l.omni_range = 4.0; l.position.y = 1.8; n.add_child(l)
	return n


# ---------------------------------------------------------------- the tick: what's around you

func tick(dt: float) -> void:
	if not ride.is_empty(): _ride_tick(dt)
	if not boat.is_empty(): _boat_tick(dt)
	if not out():
		if not ride.is_empty(): ride_end(true)
		if not boat.is_empty(): boat.node.queue_free(); boat = {}
		if not sites.is_empty() or not spots.is_empty() or parked != null or not car.is_empty(): clear()
		near_s = null
		return
	t -= dt
	if t <= 0.0:
		t = 1.0
		_posts_tick(); _sites_tick(); _own_tick(); _parked_tick()
	_caravan_tick(dt); _cm_tick(dt)
	if not track_q.is_empty(): _track_tick()
	# what G would use
	near_s = null
	if busy(): return
	var p = g.player; var nd := 2.3
	for s in spots:
		var d := Vector2(s.x - p.x, s.z - p.z).length()
		if d < nd: nd = d; near_s = s


func clear() -> void:
	for P in posts + dports:
		if P.node != null: P.node.queue_free(); P.node = null
		P.cm = null
	for A in sites: A.node.queue_free()
	sites = []; spots = []; track_q = []
	if parked != null: parked.queue_free(); parked = null
	if own_node != null: own_node.queue_free(); own_node = null
	if not car.is_empty(): car.node.queue_free(); car = {}


func _spot_add(kind: String, x: float, z: float, label: String, o) -> Dictionary:
	var s := {"kind": kind, "x": x, "z": z, "label": label, "o": o}
	spots.append(s)
	return s


func _spots_drop(o) -> void:
	spots = spots.filter(func(s): return not is_same(s.o, o) and not (s.o is Dictionary and is_same(s.o.get("_site"), o)))


func _posts_tick() -> void:
	var p = g.player; var T := S()
	for P in _posts():
		var d := Vector2(P.x - p.x, P.z - p.z).length()
		if d < 150.0 and P.node == null:
			var n := Node3D.new()
			var c := vmesh("coach"); c.position = Vector3(2.5, 0, 0); n.add_child(c)
			var pm := waystone_mesh(T.port.has("s_" + P.id)); pm.position = Vector3(-3.5, 0, 0); n.add_child(pm)
			_box(n, Vector3(0.14, 2.2, 0.14), Vector3(0, 1.1, 1.5), Color("#4a3a26"))
			Signs.board(n, P.n + " coach post", Vector3(0, 2.0, 1.6), 0.0, Color("#f0d08a"), 1.7, 0.42)   # on the post's own board
			var cm := _coachmaster(P, n)
			P.node = _place(n, P.x, P.z)
			_spot_add("post", cm.x, cm.y, "speak with the %s coachmaster" % P.n, P)
			var SP := post_portal(P)
			SP._site = P; SP._ws = pm
			_spot_add("portal", P.x - 3.5, P.z + 0.9, "touch the waystone", SP)
		elif P.node != null and d > 190.0:
			P.node.queue_free(); P.node = null; P.cm = null; _spots_drop(P)
		if d < 12.0 and not T.seen.has("post:" + P.id):
			T.seen["post:" + P.id] = P.n
			g.say("Coach post found: %s. Coaches from here reach every post you have visited." % P.n, Color("#ffd27a"), true)
	for D in _dports():
		var d2 := Vector2(D.x - p.x, D.z - p.z).length()
		if d2 < 150.0 and D.node == null:
			var n2 := portal_mesh(Color("#d86a5a")); Signs.post(n2, "Dungeon portal", Vector3(2.0, 0, 0.6), 0.0, Color("#ff9a8a"), 1.5)
			D.node = _place(n2, D.x, D.z); _spot_add("portal", D.x, D.z + 0.8, "use the dungeon portal", D)
		elif D.node != null and d2 > 190.0:
			D.node.queue_free(); D.node = null; _spots_drop(D)


## the sector sites (ancient and hidden portals, landings, cable lifts, Old Line halts)
func _sites_tick() -> void:
	var p = g.player; var mv = p.mv
	var halts: Array = ride.get("halts", [])
	for A in sites.duplicate():
		if Vector2(A.x - p.x, A.z - p.z).length() > 200.0 and not A.key in halts:
			A.node.queue_free(); sites.erase(A); _spots_drop(A)
	for k: String in halts:   # each halt lays its own half of a line, so both ends stand till you arrive (the rails ended in the open)
		var c := k.split(":")
		var s = null if sites.any(func(a): return a.key == k) else mv.site_near("rail", int(c[1]), int(c[2]), INF)
		if s != null: sites.append(build_site("rail", s))
		elif not sites.any(func(a): return a.key == k): t = 0.1   # its ground is being made: ask again soon, or the far half came late
	for kind in KINDS:
		var SS: float = Move.SITE_K[kind][0]
		for sj in range(floori((p.z - 150) / SS), floori((p.z + 150) / SS) + 1):
			for si in range(floori((p.x - 150) / SS), floori((p.x + 150) / SS) + 1):
				var key := "%s:%d:%d" % [kind, si, sj]
				if bare.has(key) or sites.any(func(a): return a.key == key): continue
				var s = mv.site_near(kind, si, sj, 150.0)
				if s == null: continue
				if not g.turn(): t = 0.0; return   # the next frame, not the next second
				var A = build_site(kind, s)
				if A != null: sites.append(A)
				else: g.turns += 1   # nothing stands there after all: the next one may be built


func build_site(kind: String, s: Dictionary):
	var land := Wild.land_at(s.x, s.z)
	match kind:
		"aportal":
			var P := {"id": "a_%d_%d" % [s.si, s.sj], "n": "The %s Arch" % name_of(s.si, s.sj, 3), "t": "Ancient portal", "x": s.x, "z": s.z, "fee": 600, "lv": 8,
				"d": "An old arch in the %s wilds." % str(Wild.WNAME.get(land, land)).trim_prefix("The ")}
			var n := portal_mesh(Color("#b08aff")); Signs.post(n, "Ancient portal", Vector3(2.0, 0, 0.6), 0.0, Color("#d8b8ff"), 1.5)
			var A := {"kind": kind, "key": s.key, "x": s.x, "z": s.z, "node": _place(n, s.x, s.z)}
			P._site = A; _spot_add("portal", s.x, s.z + 0.8, "use the ancient portal", P)
			return A
		"hportal":
			if not land in ["forest", "shattered", "frost", "desert"]: return null
			var P2 := {"id": "h_%d_%d" % [s.si, s.sj], "n": "A half-buried arch", "t": "Hidden portal", "x": s.x, "z": s.z, "one": true,
				"tx": Realms.WC * 2.0 - s.x, "tz": Realms.WC * 2.0 - s.z, "d": "Moss covers most of it. It was never on any map."}
			var n2 := portal_mesh(Color("#6ad86a")); n2.scale = Vector3.ONE * 0.7
			var A2 := {"kind": kind, "key": s.key, "x": s.x, "z": s.z, "node": _place(n2, s.x, s.z)}
			P2._site = A2; _spot_add("portal", s.x, s.z + 0.6, "look at the mossy arch", P2)
			return A2
		"dock":
			var w := water_near(s.x, s.z, 4)
			if w == Vector2.INF: return null
			var D := {"key": s.key, "n": name_of(s.si, s.sj, 7) + " Landing", "x": s.x, "z": s.z, "wx": w.x, "wz": w.y}
			var n3 := Node3D.new()
			var dx: float = w.x - s.x; var dz: float = w.y - s.z; var L := Vector2(dx, dz).length() + 2.0
			var pl := _box(n3, Vector3(1.4, 0.12, L), Vector3(dx / 2.0, 0.25, dz / 2.0), Color("#8a6444")); pl.rotation.y = atan2(dx, dz)
			for tt in [0.2, 0.8]:
				var po := MeshInstance3D.new(); var cm := CylinderMesh.new(); cm.top_radius = 0.09; cm.bottom_radius = 0.09; cm.height = 1.4; po.mesh = cm; po.material_override = _m(Color("#6a4a2e"))
				po.position = Vector3(dx * tt + 0.6, 0.5, dz * tt); n3.add_child(po)
			Signs.post(n3, D.n, Vector3(-1.4, 0, 0.3), 0.0, Color("#9fd8ff"), 1.7)
			var A3 := {"kind": kind, "key": s.key, "x": s.x, "z": s.z, "node": _place(n3, s.x, s.z), "dock": D}
			D._site = A3; _spot_add("dock", s.x, s.z, "use the landing", D)
			return A3
		"lift":
			if not land in ["frost", "shattered", "wyrm", "hell", "desert"]: return null
			var a := Move._h(s.si, s.sj, 9) * TAU
			var st: Array = []
			for i in 3:
				var c := spot(s.x + cos(a) * 55.0 * i, s.z + sin(a) * 55.0 * i, 8)
				if c == Vector2.INF: break
				st.append({"x": c.x, "z": c.y, "n": name_of(s.si, s.sj, 11) + " " + ["Foot", "Halfway", "Head"][i]})
			if st.size() < 2: return null
			var n4 := Node3D.new(); var H := 9.0
			for q in st:
				_box(n4, Vector3(0.3, H + 0.6, 0.3), Vector3(q.x - s.x + 1.2, (H + 0.6) / 2.0 + Wild.gy(q.x, q.z) - Wild.gy(s.x, s.z), q.z - s.z), Color("#4a3a26"))
				_box(n4, Vector3(2.4, 0.15, 2.4), Vector3(q.x - s.x, 0.08 + Wild.gy(q.x, q.z) - Wild.gy(s.x, s.z), q.z - s.z), Color("#6a5034"))
			for i in st.size() - 1:
				var Aq: Dictionary = st[i]; var Bq: Dictionary = st[i + 1]
				var Lc := Vector2(Bq.x - Aq.x, Bq.z - Aq.z).length()
				var cb := _box(n4, Vector3(0.05, 0.05, Lc), Vector3((Aq.x + Bq.x) / 2.0 - s.x + 1.2, H + 0.5, (Aq.z + Bq.z) / 2.0 - s.z), Color("#1a1814")); cb.rotation.y = atan2(Bq.x - Aq.x, Bq.z - Aq.z)
			var lift := {"st": st, "H": H - 1.2, "key": s.key}
			var A4 := {"kind": kind, "key": s.key, "x": s.x, "z": s.z, "node": _place(n4, s.x, s.z), "lift": lift}
			for i in st.size():
				var o := {"lift": lift, "li": i, "_site": A4}
				_spot_add("lift", st[i].x, st[i].z + 0.9, "ride the cable lift (%s)" % st[i].n, o)
			return A4
		"rail":
			var ways_out: Array = lines_of(s).map(func(e): return e.way)
			if ways_out.is_empty(): bare[s.key] = true; return null   # no line can reach it: no halt stands here
			var Stn := {"key": s.key, "si": s.si, "sj": s.sj, "x": s.x, "z": s.z, "n": name_of(s.si, s.sj, 13) + " Halt"}
			var n5 := Node3D.new()
			var at := _halt(n5, s.x, s.z, ways_out, Stn.n)
			if at == Vector2.INF:   # the old build, if our models are missing
				at = Vector2(0, 1.7)
				_box(n5, Vector3(3, 0.16, 3), Vector3(0, 0.08, 0), Color("#6a5034"))
				var cart := vmesh("cart"); cart.position = Vector3(0.8, 0.1, 0); n5.add_child(cart)
				_box(n5, Vector3(0.1, 1.8, 0.1), Vector3(-1.2, 0.9, -1.2), Color("#4a3a26"))
				var lm := MeshInstance3D.new(); var sm := SphereMesh.new(); sm.radius = 0.14; sm.height = 0.28; lm.mesh = sm
				var em := StandardMaterial3D.new(); em.albedo_color = Color("#ffc060"); em.emission_enabled = true; em.emission = Color("#ffc060"); lm.material_override = em; lm.position = Vector3(-1.2, 1.9, -1.2); n5.add_child(lm)
				for w: PackedVector2Array in ways_out:
					var L: Vector2 = w[1] - w[0]
					var L2: float = L.length(); var seg := minf(L2 / 2.0 + 2.0, TRACK_FAR)
					for off in [-0.25, 0.25]:
						var r := _box(n5, Vector3(0.07, 0.07, seg), Vector3(L.x / L2 * seg / 2.0 + L.y / L2 * off, 0.1, L.y / L2 * seg / 2.0 - L.x / L2 * off), Color("#6a6a70"))
						r.rotation.y = atan2(L.x, L.y)
				_label(n5, Stn.n + " (Old Line)", 2.4, Color("#ffd8a0"))
			var A5 := {"kind": kind, "key": s.key, "x": s.x, "z": s.z, "node": _place(n5, s.x, s.z), "rail": Stn}
			Stn._site = A5; _spot_add("rail", s.x + at.x, s.z + at.y, "use the Old Line halt", Stn)
			return A5
	return null


const TRACK_FAR := 245.0  # a halt lays its half of a line, up to this (the longest line is 489 m)
## track lengths per drawn piece (MultiMesh), and how far one piece runs
const TRACK_LEN := 2.0
const TRACK_CHUNK := 12
const TRACK_R0 := 1.12    # the turntable's stone ring: track starts here


## an Old Line halt in our own models (props_v2.py): the turntable and its switch lever at the middle with a mine cart on
## it, the platform and its shelter off to a side no line runs through, the name board under the shelter, and track
## (sleepers, rails, a gravel bed; a trestle over water) out to halfway along each line, laid over the ground.
## Returns where you stand to use it (local to the halt), or INF when the models are missing (the old build is used).
func _halt(n: Node3D, x: float, z: float, ways_out: Array, nm: String) -> Vector2:
	var lines: Array = ways_out.map(func(w): return w[1] - w[0])   # the way each line leaves
	var tt: Node3D = PropKit.make("rail_turntable", Color("#ff8a40"))
	var pl: Node3D = PropKit.make("rail_halt", Color("#ffc060"))
	if tt == null or pl == null or PropKit.baked_mesh("rail_track") == null:
		if tt != null: tt.free()
		if pl != null: pl.free()
		return Vector2.INF
	var y0 := Wild.gy(x, z)
	var a0: float = atan2(lines[0].x, lines[0].y) if not lines.is_empty() else 0.0
	tt.name = "turntable"; tt.rotation.y = a0; n.add_child(tt)
	var cart := vmesh("cart"); cart.name = "cart"; cart.rotation.y = a0; n.add_child(cart)   # its wheels stand on the turntable's rails
	# the platform: the first of 16 headings (and the nearest distance) that keeps it clear of every line
	var best := Vector3(0.0, 2.1, -1.0)   # heading, distance, how clear
	for dist in [2.1, 2.6, 3.2, 4.0]:
		for k in 16:
			var a := k * PI / 8.0
			var c := _halt_clear(Vector2(sin(a), cos(a)) * dist, a, lines)
			if c > best.z: best = Vector3(a, dist, c)
		if best.z >= 0.55: break
	var d := Vector2(sin(best.x), cos(best.x)) * best.y
	pl.name = "halt"; pl.position = Vector3(d.x, Wild.gy(x + d.x, z + d.y) - y0, d.y); pl.rotation.y = best.x + PI; n.add_child(pl)
	Signs.board(pl, nm, Vector3(0, 1.98, 0.45), 0.0, Color("#ffd8a0"), 1.9, 0.34)   # hung under the shelter's front beam
	var lamp := OmniLight3D.new(); lamp.light_color = Color("#ffc060"); lamp.light_energy = 0.8; lamp.omni_range = 6.0
	lamp.position = Vector3(-1.6, 2.15, 0.82); pl.add_child(lamp)   # the lantern on the lamp post
	for w in ways_out: _lay_track(n, x, z, y0, w)
	return d


## how far (m) the platform at local c, facing the middle, keeps from the nearest line (its 3 x 1.4 footprint)
func _halt_clear(c: Vector2, a: float, lines: Array) -> float:
	var ax := Vector2(cos(a), -sin(a))   # along the platform
	var ay := Vector2(sin(a), cos(a))    # out from the middle
	var clear := 99.0
	for L in lines:
		var u: Vector2 = L.normalized()
		for i in 40:
			var p := u * (TRACK_R0 + i * 0.25) - c
			var dx := maxf(0.0, absf(p.dot(ax)) - 1.5); var dy := maxf(0.0, absf(p.dot(ay)) - 0.7)
			clear = minf(clear, Vector2(dx, dy).length() - 0.55)
	return clear


## track from the turntable to halfway along a line: lengths of rail_track over the ground, pitched to its slope, and
## rail_trestle where it crosses water, rail_viaduct over a chasm; drawn as MultiMeshes of TRACK_CHUNK lengths (so far ones cull and use their LOD)
## The lengths are laid a chunk of TRACK_CHUNK at a time, once the ground under them is known (P2#8: far out the ground
## wasn't made yet and read as height 0, so the track stood up like a pillar into the sky)
var track_q: Array = []   # [node, x, z, y0, world points between the lengths, first length, lengths]
func _lay_track(n: Node3D, x: float, z: float, y0: float, w: PackedVector2Array) -> void:
	var r1 := minf(way_len(w) / 2.0, TRACK_FAR)
	if r1 - TRACK_R0 < 0.5: return
	var cnt := maxi(1, roundi((r1 - TRACK_R0) / TRACK_LEN))
	var P := along(w, TRACK_R0, r1, cnt)
	for i0 in range(0, cnt, TRACK_CHUNK): track_q.append([n, x, z, y0, P, i0, mini(TRACK_CHUNK, cnt - i0)])


func _ground_ready(q: Vector2) -> bool:
	if not g.wild.has_ground(q.x, q.y, q.x, q.y): return false
	var D = g.wild.data.get(Wild.chunk_key(floori(q.x) / Wild.CH, floori(q.y) / Wild.CH))
	return D != null and D.has("gh")


## lay what track can be laid (a few chunks a frame)
func _track_tick() -> void:
	var left := int(cfg().get("rail", {}).get("lay_per_tick", 3))
	var keep: Array = []
	for Q in track_q:
		var n = Q[0]
		if not is_instance_valid(n) or not n.is_inside_tree(): continue   # the halt was taken down
		var a: Vector2 = Q[4][Q[5]]; var b: Vector2 = Q[4][Q[5] + Q[6]]
		if left <= 0 or not _ground_ready(a) or not _ground_ready(b) or not _ground_ready((a + b) / 2.0): keep.append(Q); continue
		left -= 1
		_lay_chunk(n, Q[1], Q[2], Q[3], Q[4], Q[5], Q[6])
	track_q = keep


func _lay_chunk(n: Node3D, x: float, z: float, y0: float, P: PackedVector2Array, i0: int, cnt: int) -> void:
	var xf := {"rail_track": [], "rail_trestle": [], "rail_viaduct": []}
	for i in range(i0, i0 + cnt):
		var pa := P[i]; var pb := P[i + 1]; var pm := (pa + pb) / 2.0
		var yaw := atan2(pb.x - pa.x, pb.y - pa.y); var step := pa.distance_to(pb)
		var wet: bool = g.wild.in_water(pm.x, pm.y)
		var ya := Wild.rim(pa.x, pa.y); var yb := Wild.rim(pb.x, pb.y)
		var pitch := atan2(yb - ya, step)
		var sd := Vector2(cos(yaw), -sin(yaw)) * 0.6   # leaning with the hillside: level across, the bed and half the sleepers sank into it
		var roll := 0.0 if wet else atan2(Wild.rim(pm.x + sd.x, pm.y + sd.y) - Wild.rim(pm.x - sd.x, pm.y - sd.y), 1.2)
		var b := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, -pitch) * Basis(Vector3.BACK, roll) * Basis.from_scale(Vector3(1.0, 1.0, Vector2(step, yb - ya).length() / TRACK_LEN))
		var over: bool = [pa, pm, pb].any(func(q): return g.wild.tile(floori(q.x), floori(q.y)) == Wild.T_CHASM)
		xf["rail_viaduct" if over else ("rail_trestle" if wet else "rail_track")].append(Transform3D(b, Vector3(pm.x - x, (ya + yb) / 2.0 - y0, pm.y - z)))
	for k: String in xf:
		if xf[k].is_empty(): continue
		var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = PropKit.baked_mesh(k)
		if mm.mesh == null: mm.mesh = PropKit.baked_mesh("rail_track")
		mm.instance_count = xf[k].size()
		for i in xf[k].size(): mm.set_instance_transform(i, xf[k][i])
		var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.name = "track"
		mi.visibility_range_end = 160.0; mi.visibility_range_end_margin = 10.0
		n.add_child(mi)


func rail_at(si: int, sj: int):
	return g.player.mv.site_at("rail", si, sj)


func water_near(x: float, z: float, R: int) -> Vector2:
	for r in range(1, R + 1):
		for k in 8:
			var a := k / 8.0 * TAU
			var px := floori(x + cos(a) * r); var pz := floori(z + sin(a) * r)
			if g.wild.in_water(px + 0.5, pz + 0.5):
				var n := 0
				for q in 8:
					var b := q / 8.0 * TAU
					if g.wild.in_water(px + 0.5 + cos(b) * 6.0, pz + 0.5 + sin(b) * 6.0): n += 1
				if n >= 5: return Vector2(px + 0.5, pz + 0.5)
	return Vector2.INF


func water_way(ax: float, az: float, bx: float, bz: float) -> bool:
	var w := 0
	for i in 25:
		if g.wild.in_water(ax + (bx - ax) * i / 24.0, az + (bz - az) * i / 24.0): w += 1
	return w / 25.0 >= 0.6


func _own_tick() -> void:
	var o = S().own; var p = g.player
	if o is Dictionary:
		var d := Vector2(o.x - p.x, o.z - p.z).length()
		if d < 120.0 and own_node == null:
			var n := portal_mesh(Color("#f6cf4e")); n.scale = Vector3.ONE * 0.8
			own_node = _place(n, o.x, o.z)
			_spot_add("portal", o.x, o.z + 0.7, "use your portal stone", {"id": "own", "n": "Your portal stone", "t": "Your own portal", "x": o.x, "z": o.z, "d": "Set down by you."})
		elif own_node != null and d > 160.0:
			own_node.queue_free(); own_node = null; spots = spots.filter(func(s): return not (s.o is Dictionary and s.o.get("id", "") == "own"))
	elif own_node != null: own_node.queue_free(); own_node = null


func _parked_tick() -> void:
	var b = S().boat; var p = g.player
	if b is Dictionary and b.get("x") != null and boat.is_empty():
		var d := Vector2(b.x - p.x, b.z - p.z).length()
		if d < 120.0 and parked == null:
			parked = vmesh(b.k); parked.position = Vector3(b.x, -0.12, b.z); parked.rotation.y = float(b.get("yaw", 0.0)) + PI; add_child(parked)
			_spot_add("boat", b.x, b.z, "board your " + BOAT[b.k].n.to_lower(), b)
		elif parked != null and d > 160.0:
			parked.queue_free(); parked = null; spots = spots.filter(func(s): return s.kind != "boat")
	elif parked != null:
		parked.queue_free(); parked = null; spots = spots.filter(func(s): return s.kind != "boat")


func _caravan_tick(dt: float) -> void:
	var p = g.player
	car_t -= dt
	if not car.is_empty():
		car.t -= dt
		if Vector2(car.x - p.x, car.z - p.z).length() > 5.0:   # it stops for whoever walks up to it (it rolled on, and you ran after it for a look at its goods)
			var nx: float = car.x + car.dx * 1.4 * dt; var nz: float = car.z + car.dz * 1.4 * dt
			if _free(nx, nz): car.x = nx; car.z = nz
			else:
				var a := randf() * TAU; car.dx = cos(a); car.dz = sin(a)
			for w in car.node.get_meta("wheels"): w.rotation.x += dt * 2.0
		car.node.position = Vector3(car.x, Wild.gy(car.x, car.z), car.z); car.node.rotation.y = atan2(car.dx, car.dz)
		car.spot.x = car.x + 1.4; car.spot.z = car.z
		var d := Vector2(car.x - p.x, car.z - p.z).length()
		if (car.t <= 0.0 and d > 40.0) or d > 170.0:
			car.node.queue_free(); spots.erase(car.spot); car = {}; car_t = 200.0 + randf() * 200.0
		return
	if car_t > 0.0 or busy(): return
	car_t = 30.0
	var a2 := randf() * TAU
	var c := spot(p.x + cos(a2) * 45.0, p.z + sin(a2) * 45.0, 6)
	if c == Vector2.INF or Vector2(c.x - p.x, c.y - p.z).length() < 25.0: return
	spawn_caravan(c)


func spawn_caravan(c: Vector2) -> void:
	var n := vmesh("caravan"); add_child(n)
	var b := randf() * TAU
	car = {"node": n, "x": c.x, "z": c.y, "dx": cos(b), "dz": sin(b), "t": 240.0}
	car.spot = _spot_add("caravan", c.x + 1.4, c.y, "trade with the caravan (traversal gear)", null)


# ---------------------------------------------------------------- riding a route (trnRide)

func start_ride(o: Dictionary) -> void:
	if busy(): return
	var p = g.player
	if g.mounts.riding(): g.mounts.dismount(true)
	if p.mv: p.mv.cl = {}; p.mv.wr = {}; p.mv.gl = {}; p.mv.sl = 0.0; p.mv.grap = {}
	ride = o
	ride.merge({"i": 0, "d": 0.0, "y": 0.0, "t": 0.0}, true)
	var tot := 0.0
	for i in range(1, o.pts.size()): tot += Vector2(o.pts[i].x - o.pts[i - 1].x, o.pts[i].z - o.pts[i - 1].z).length()
	ride.tot = tot; ride.left = tot
	ride.node = vmesh(o.kind); ride.node.position = Vector3(p.x, Wild.gy(p.x, p.z), p.z); add_child(ride.node)
	ride.seat = cfg().get("coach", {}).get("seat", {}).get(o.kind, [0.0, -1.0])   # [how far ahead of the middle, eye height]
	g.life.rides = int(g.life.get("rides", 0)) + 1
	Sfx.play("stairs", -8.0, 0.8)


func ride_end(early: bool) -> void:
	if ride.is_empty(): return
	var r := ride; ride = {}
	var p = g.player
	p.jy = 0.0; p.vy = 0.0
	if is_instance_valid(r.node): r.node.queue_free()
	if g.dun.is_wall(p.x, p.z):
		var c := spot(p.x, p.z, 6)
		if c != Vector2.INF: p.x = c.x; p.z = c.y
	if not early and r.has("end"): r.end.call()
	g.save_now()


func _ride_tick(dt: float) -> void:
	var r := ride; var p = g.player
	r.t += dt
	var left: float = r.v * dt
	while left > 0.0 and r.i < r.pts.size() - 1:
		var a: Dictionary = r.pts[r.i]; var b: Dictionary = r.pts[r.i + 1]
		var L: float = maxf(0.001, Vector2(b.x - a.x, b.z - a.z).length())
		var rem: float = L - r.d
		if left < rem: r.d += left; left = 0.0
		else: left -= rem; r.i += 1; r.d = 0.0
	if r.i >= r.pts.size() - 1:
		var e: Dictionary = r.pts.back(); p.x = e.x; p.z = e.z
		g.wild.stream(p.x, p.z, true)
		ride_end(false); return
	var a2: Dictionary = r.pts[r.i]; var b2: Dictionary = r.pts[r.i + 1]
	var L2: float = maxf(0.001, Vector2(b2.x - a2.x, b2.z - a2.z).length())
	var k: float = r.d / L2
	p.x = a2.x + (b2.x - a2.x) * k; p.z = a2.z + (b2.z - a2.z) * k
	var done := 0.0
	for i in range(1, r.i + 1): done += Vector2(r.pts[i].x - r.pts[i - 1].x, r.pts[i].z - r.pts[i - 1].z).length()
	done += r.d
	var edge := minf(done, float(r.tot) - done)
	var yT: float = float(r.get("h", 0.0)) * minf(1.0, edge / 8.0)
	r.y += (yT - r.y) * minf(1.0, dt * 3.0)
	p.jy = maxf(0.06, r.y + 0.06) + Wild.rim(p.x, p.z) - Wild.gy(p.x, p.z); p.vy = 0.0   # (level across a chasm)
	r.node.rotation.y = lerp_angle(r.node.rotation.y, atan2(b2.x - a2.x, b2.z - a2.z), minf(1.0, dt * 6.0)) if r.t > dt else atan2(b2.x - a2.x, b2.z - a2.z)   # the road wanders: turn smoothly
	var fwd := Vector2(sin(r.node.rotation.y), cos(r.node.rotation.y)) * float(r.get("seat", [0.0])[0])   # you sit on the driver's box
	r.node.position = Vector3(p.x - fwd.x, Wild.rim(p.x - fwd.x, p.z - fwd.y) + r.y, p.z - fwd.y)
	if r.kind == "cart" and not g.wild.in_water(p.x, p.z):   # it leans with its rails, up a hill and along one
		var f := Vector2(sin(r.node.rotation.y), cos(r.node.rotation.y)); var s := Vector2(f.y, -f.x); var e := minf(1.0, dt * 8.0)
		r.node.rotation.x = lerpf(r.node.rotation.x, -atan2(Wild.rim(p.x + f.x, p.z + f.y) - Wild.rim(p.x - f.x, p.z - f.y), 2.0), e)
		r.node.rotation.z = lerpf(r.node.rotation.z, atan2(Wild.rim(p.x + s.x * 0.6, p.z + s.y * 0.6) - Wild.rim(p.x - s.x * 0.6, p.z - s.y * 0.6), 1.2), e)
	if r.get("wheels", false):
		for w in r.node.get_meta("wheels"): w.rotation.x += r.v * dt * 1.6
	r.left = float(r.tot) - done


## G while on a ride (get down where you can) or in a boat (step ashore)
func g_key() -> void:
	var p = g.player
	if not ride.is_empty():
		if not ride.get("hop", false): g.say("You can't get off here."); return
		if _free(p.x, p.z): g.say("You climb down."); ride_end(true)
		else: g.say("You cannot get down here.")
	elif not boat.is_empty(): boat_land(true)


## your seated eye in a boat, gondola or coach stays where it always was (data/stature.json), whatever your standing eye
func cam_h() -> float:
	if not boat.is_empty(): return Player._stat("boat_eye", 1.15) - Player.EYE
	if not ride.is_empty() and float(ride.get("seat", [0.0, -1.0])[1]) > 0.0: return float(ride.seat[1]) - Player.EYE   # up on the driver's box (P2#18)
	if not ride.is_empty(): return (Player._stat("gondola_eye", 0.9) if ride.kind == "gondola" else Player._stat("coach_eye", 1.55)) - Player.EYE
	return 0.0


func hud_line() -> String:
	if not ride.is_empty(): return ("To " + str(ride.name) + "  ·  " if ride.has("name") else "") + "%d paces" % roundi(ride.left) + (Final.keys("  ·  {key:use} to get down") if ride.get("hop", false) else "")
	if not boat.is_empty(): return BOAT[boat.k].n + Final.keys("  ·  {key:row} to row, steer with {key:look}  ·  {key:use} to step ashore")
	return ""


# ---------------------------------------------------------------- boats

func boat_on(k: String, x: float, z: float) -> void:
	var p = g.player
	if g.mounts.riding(): g.mounts.dismount(true)
	if parked != null: parked.queue_free(); parked = null; spots = spots.filter(func(s): return s.kind != "boat")
	boat = {"k": k, "v": BOAT[k].v, "sp": 0.0, "stuck": 0.0, "d": 0.0, "node": vmesh(k)}
	add_child(boat.node)
	p.x = x; p.z = z; p.jy = 0.06; p.vy = 0.0
	if p.mv: p.mv.dv = 0.0; p.mv.gl = {}
	Sfx.play("swing", -10.0, 0.6)
	g.say("You cast off: {key:row} rows, {key:look} steers. Run onto a shore or press {key:use} to step out.", Color("#9fd8ff"))


## steering: called by the player instead of walking
func boat_move(dt: float, f: float) -> void:
	var B := boat; var p = g.player
	B.sp += (f * B.v - B.sp) * minf(1.0, dt * 1.5)
	var fx := -sin(p.yaw); var fz := -cos(p.yaw)
	var dx: float = fx * B.sp * dt; var dz: float = fz * B.sp * dt
	var moved := false
	if g.wild.in_water(p.x + dx, p.z): p.x += dx; moved = true
	if g.wild.in_water(p.x, p.z + dz): p.z += dz; moved = true
	if not moved and absf(B.sp) > 0.6: B.stuck += dt
	else: B.stuck = 0.0
	if B.stuck > 0.5: boat_land(false)


func _boat_tick(dt: float) -> void:
	var p = g.player; var B := boat
	p.jy = 0.06; p.vy = 0.0
	B.node.position = Vector3(p.x, -0.12 + sin(g.time * 1.6) * 0.04 + Wild.wave_y(p.x, p.z), p.z)   # rides the swell
	B.node.rotation = Vector3(0, p.yaw + PI, sin(g.time * 1.1) * 0.03)
	B.oar = fmod(float(B.get("oar", 0.0)) + B.sp * dt * 0.8, TAU)
	for o: Node3D in B.node.get_meta("oars", []): o.rotation = Vector3(0, 0.42 * sin(B.oar), -0.24 - 0.13 * cos(B.oar)) * signf(o.position.x)
	B.d += absf(B.sp) * dt
	if B.d > 40.0: B.d = 0.0; g.life.sailm = int(g.life.get("sailm", 0)) + 40


func boat_land(by_key: bool) -> void:
	var p = g.player; var B := boat
	if B.is_empty(): return
	var c := Vector2.INF
	for r in range(1, 4):
		for k in 12:
			var a: float = p.yaw + k / 12.0 * TAU
			var x: float = p.x - sin(a) * r; var z: float = p.z - cos(a) * r
			if _free(x, z): c = Vector2(x, z); break
		if c != Vector2.INF: break
	if c == Vector2.INF:
		if by_key: g.say("There is no shore close enough to step onto.")
		B.stuck = 0.0; return
	S().boat = {"k": B.k, "x": p.x, "z": p.z, "yaw": p.yaw}
	B.node.queue_free(); boat = {}
	p.x = c.x; p.z = c.y; p.jy = 0.0; p.vy = 0.0
	g.say("You step ashore. Your boat waits here.")
	t = 0.0


# ---------------------------------------------------------------- portals

func port_to(x: float, z: float, msg: String) -> void:
	var p = g.player
	g.wild.stream(x, z, true)
	var c := spot(x, z, 30)
	if c == Vector2.INF: g.say("The far side is blocked."); return
	# step out beside the stone, facing the most open way (P2#16: at Frosthelm you stood nose-to-nose with a house wall)
	var yw: float = p.yaw; var bo := -1.0
	for i in 8:
		var a := i * PI / 4.0
		var f := Vector2(-sin(a), -cos(a))
		var q := Vector2(x, z) - f * 1.8   # behind you, the stone
		if not _free(q.x, q.y): continue
		var o := 0.0
		while o < 12.0 and _free(q.x + f.x * (o + 0.5), q.y + f.y * (o + 0.5)): o += 0.5
		if o > bo: bo = o; yw = a; c = q
	p.x = c.x; p.z = c.y; p.jy = 0.0; p.vy = 0.0; p.yaw = yw
	g.wild.stream(p.x, p.z, true)
	g.floor_n = Wild.level_at(p.x, p.z)
	clear(); t = 0.0
	Sfx.play("stairs")
	g.fx_ring(Vector3(p.x, 0.1, p.z), 1.6, Color("#7ad0f0"))
	g.say(msg, Color("#9fe4ff"))
	g.life.portals = int(g.life.get("portals", 0)) + 1
	g.save_now()


func player_level() -> int: return int(Skills.sk(g).get("L", 1))


# ---------------------------------------------------------------- fares and pay

func fare(A: Dictionary, B: Dictionary) -> int:
	return 0 if S().wagon != null else roundi(Vector2(B.x - A.x, B.z - A.z).length() * 0.35 / 5.0) * 5 + 20


func cargo_pay(A: Dictionary, B: Dictionary) -> int:
	var W = S().wagon
	return roundi(Vector2(B.x - A.x, B.z - A.z).length() * 0.5 * (1.0 + 0.4 * (int(W.bed) if W != null else 0)) / 10.0) * 10 + 50


func ferry_fare(D: Dictionary, c: Array) -> int:
	var b = S().boat
	if b is Dictionary and b.k == "cog": return 0
	return roundi(Vector2(c[2] - D.wx, c[3] - D.wz).length() * 0.3 / 5.0) * 5 + 15


func post_by_id(id: String):
	for P in _posts():
		if P.id == id: return P
	return null


# ---------------------------------------------------------------- G: open the right page

func use(s: Dictionary) -> void:
	match s.kind:
		"caravan":
			g.player.mv.caravan_shop = true
			g.stations.open("move"); return
		"boat":
			var b: Dictionary = s.o; boat_on(b.k, b.x, b.z); return
		"dock":
			var T := S(); var D: Dictionary = s.o
			if not T.seen.has(D.key): T.seen[D.key] = D.n; T.seen["x" + D.key] = [floori(D.x), floori(D.z), D.wx, D.wz]
		"rail":
			var T2 := S(); var R0: Dictionary = s.o
			if not T2.seen.has(R0.key): T2.seen[R0.key] = R0.n
	ui = {"kind": s.kind, "o": s.o}
	g.stations.open("trn")


func pay(n: int) -> bool:
	var p = g.player
	if p.coins < n: g.stations.say("Not enough coins.", Color("#ff9a8a")); Sfx.play("deny"); return false
	p.coins -= n; Sfx.play("coin")
	return true


func act(a: String, arg) -> void:
	var T := S(); var st = g.stations
	match a:
		"trncoach", "trncargo":
			var ab: PackedStringArray = str(arg).split("|")
			var A = post_by_id(ab[0]); var B = post_by_id(ab[1])
			if A == null or B == null: return
			var W = T.wagon
			if a == "trncargo":
				if W == null or T.cargo != null: return
				T.cargo = {"to": B.id, "pay": cargo_pay(A, B), "n": B.n}
				g.say("The wagon is loaded for %s. Hand the cargo to the coachmaster there." % B.n, Color("#ffd27a"))
			elif W == null and not pay(fare(A, B)): return
			st.close()
			var bid: String = B.id; var bn: String = B.n
			var endf := func():
				g.say("You roll into %s." % bn, Color("#ffd27a"))
				if not S().seen.has("post:" + bid): S().seen["post:" + bid] = bn
			start_ride({"kind": "wagon" if W != null else "coach", "pts": [{"x": g.player.x, "z": g.player.z}] + coach_route(A, B),
				"v": (14.0 + 2.0 * int(W.ax)) if W != null else 15.0, "wheels": true, "hop": true, "name": bn, "end": endf})
		"trncargodone":
			if T.cargo != null and T.cargo.to == arg:
				g.player.coins += int(T.cargo.pay); st.say("Cargo delivered: %d coins." % T.cargo.pay, Color("#7de07d"))
				T.cargo = null; Sfx.play("coin"); g.life.cargo = int(g.life.get("cargo", 0)) + 1
		"trnwbuy":
			if T.wagon == null and pay(2500): T.wagon = {"ax": 0, "bed": 0}; st.say("The wagon and its team are yours.", Color("#7de07d"))
		"trnwup":
			var W2 = T.wagon
			if W2 != null and int(W2[arg]) < 3 and pay(800 * (int(W2[arg]) + 1)): W2[arg] = int(W2[arg]) + 1
		"trnpwake":
			var Q: Dictionary = ui.o
			if not T.port.has(Q.id) and pay(int(Q.fee)):
				T.port[Q.id] = {"id": Q.id, "n": Q.n, "t": Q.t, "d": Q.d, "x": Q.x, "z": Q.z}
				st.say("%s joins your Portal Directory." % Q.n, Color("#9fe4ff"))
				var old = Q.get("_ws")
				if old is Node3D and is_instance_valid(old):   # the waystone's runes light up
					var lit := waystone_mesh(true); lit.transform = old.transform; old.get_parent().add_child(lit); old.queue_free(); Q._ws = lit
				g.life.portalsWoken = int(g.life.get("portalsWoken", 0)) + 1
		"trnpgo":
			var Q2 = T.own if arg == "own" else T.port.get(arg)
			if Q2 != null: st.close(); port_to(Q2.x, Q2.z, "You step out at %s." % Q2.get("n", "your portal stone"))
		"trnppage": ui.pg = maxi(0, int(ui.get("pg", 0)) + int(arg))   # draw() holds it to the last page
		"trnpone":
			var Q3: Dictionary = ui.o
			if Q3.get("one", false): T.seen["hid:" + Q3.id] = 1; st.close(); port_to(Q3.tx, Q3.tz, "The arch lets go of you somewhere far away. There is no arch on this side.")
		"trnboat":
			var B2: Dictionary = BOAT[arg]
			var trade := roundi(BOAT[T.boat.k].p * 0.5) if T.boat != null else 0
			if pay(B2.p - trade): T.boat = {"k": arg}; st.say("The %s is yours." % B2.n, Color("#7de07d"))
		"trnlaunch":
			var D: Dictionary = ui.o
			if T.boat != null: st.close(); boat_on(T.boat.k, D.wx, D.wz)
		"trnferry":
			var D2: Dictionary = ui.o; var c: Array = T.seen.get("x" + str(arg), [])
			if c.is_empty(): return
			if not pay(ferry_fare(D2, c)): return
			st.close()
			var fn: String = T.seen[arg]
			var endf2 := func(): g.say("The ferry puts you ashore at %s." % fn, Color("#9fd8ff"))
			start_ride({"kind": "sail", "pts": [{"x": g.player.x, "z": g.player.z}, {"x": D2.wx, "z": D2.wz}, {"x": float(c[2]), "z": float(c[3])}, {"x": c[0] + 0.5, "z": c[1] + 0.5}],
				"v": 9.0, "name": fn, "end": endf2})
		"trnlift":
			var o: Dictionary = ui.o; var stn: Array = o.lift.st; var i: int = o.li; var j: int = int(arg)
			var pts: Array = [{"x": g.player.x, "z": g.player.z}]
			var k := i
			while k != j:
				pts.append({"x": stn[k].x, "z": stn[k].z}); k += 1 if j > i else -1
			pts.append({"x": stn[j].x, "z": stn[j].z})
			st.close()
			var ln: String = stn[j].n
			var endf3 := func(): g.say("The gondola settles at %s." % ln, Color("#ffd27a"))
			start_ride({"kind": "gondola", "pts": pts, "v": 7.0, "h": o.lift.H, "name": ln, "end": endf3})
			g.life.lifts = int(g.life.get("lifts", 0)) + 1
		"trnrail":
			var Stn: Dictionary = ui.o
			var dd: PackedStringArray = str(arg).split(":")
			var L0: Array = lines_of(Stn).filter(func(e): return e.o.si == Stn.si + int(dd[0]) and e.o.sj == Stn.sj + int(dd[1]))
			if L0.is_empty(): return
			var o2: Dictionary = L0[0].o; var w: PackedVector2Array = L0[0].way
			st.close()
			var nm := name_of(o2.si, o2.sj, 13) + " Halt"; var okey: String = o2.key
			var L := way_len(w)
			var pts: Array = [{"x": g.player.x, "z": g.player.z}]
			for q in w: pts.append({"x": q.x, "z": q.y})
			var endf4 := func():
				if not S().seen.has(okey): S().seen[okey] = nm
				g.life.railm = int(g.life.get("railm", 0)) + roundi(L)
				g.say("The cart rolls into %s." % nm, Color("#ffd8a0"))
			start_ride({"kind": "cart", "pts": pts, "v": 24.0 if T.get("cartUp", false) else 18.0,
				"wheels": true, "hop": true, "name": nm, "end": endf4, "halts": [Stn.key, okey]})
			t = 0.0   # both halts now
		"trncartup":
			if not T.get("cartUp", false) and pay(1200): T.cartUp = true
		"trnown":
			own_set()


## set your own portal stone where you stand (from the Movement page)
func own_set() -> String:
	var p = g.player; var T := S()
	if not out(): return "Set your portal stone down out in the open world."
	if p.coins < 1500: return "A portal stone costs 1500 coins."
	if not _free(p.x, p.z): return "Not here."
	p.coins -= 1500
	T.own = {"x": p.x, "z": p.z}
	if own_node != null: own_node.queue_free(); own_node = null
	spots = spots.filter(func(s): return not (s.o is Dictionary and s.o.get("id", "") == "own"))
	t = 0.0
	return "Your portal stone stands here now. Every woken portal can reach it."


func summary() -> String:
	var T := S(); var parts: Array = []
	var cnt := {"post": 0, "dock": 0, "rail": 0}
	for k in T.seen:
		for kk in cnt:
			if str(k).begins_with(kk + ":"): cnt[kk] += 1
	parts.append("%d coach posts, %d landings, %d Old Line halts known" % [cnt.post, cnt.dock, cnt.rail])
	parts.append("%d portals awake" % T.port.size())
	if T.wagon != null: parts.append("a wagon")
	if T.boat != null: parts.append("a " + BOAT[T.boat.k].n.to_lower())
	if T.cargo != null: parts.append("cargo for %s (%d coins)" % [T.cargo.n, T.cargo.pay])
	return "Routes: " + ", ".join(parts) + "."


# ---------------------------------------------------------------- the page (drawn by Stations)

func draw(st, R: Rect2, x: float, y: float) -> void:
	var T := S(); var o = ui.get("o"); var p = g.player
	var W: float = R.size.x - 48
	var row := func(yy: float, h := 30.0): UIKit.card(st, Rect2(x, yy, W, h), Color(0.09, 0.07, 0.11, 0.95))
	match ui.get("kind", ""):
		"post":
			var P: Dictionary = o
			st._txt(Vector2(x, y), "%s coach post" % P.n, 26, Color("#ffcf9a"))
			y = st._wrap(Vector2(x, y + 22), "The coach takes the roads to any post you have already found. You ride up on the driver's box the whole way and can look about. Press {key:use} to get down early.", 13, Color("#a8a2b4"), W) + 6
			if T.cargo != null and T.cargo.to == P.id:
				row.call(y); st._txt(Vector2(x + 10, y + 20), "Your cargo is for this post.", 14, Color("#7de07d"))
				st._btn(Rect2(x + W - 260, y + 3, 250, 24), "Hand it over (%d coins)" % T.cargo.pay, "trncargodone", P.id, true, true); y += 36
			var any := false
			for Q in _posts():
				if Q.id == P.id or not T.seen.has("post:" + Q.id): continue
				any = true; row.call(y)
				st._txt(Vector2(x + 10, y + 20), "%s  ·  %d paces %s" % [Q.n, roundi(Vector2(Q.x - P.x, Q.z - P.z).length()), dir_name(Q.x - P.x, Q.z - P.z)], 14, Color.WHITE)
				var arg: String = P.id + "|" + Q.id
				if T.wagon != null:
					st._btn(Rect2(x + W - 380, y + 3, 150, 24), "Drive my wagon", "trncoach", arg)
					if T.cargo == null: st._btn(Rect2(x + W - 222, y + 3, 212, 24), "Carry cargo (+%d coins)" % cargo_pay(P, Q), "trncargo", arg)
				else: st._btn(Rect2(x + W - 200, y + 3, 190, 24), "Ride (%d coins)" % fare(P, Q), "trncoach", arg, p.coins >= fare(P, Q))
				y += 34
			if not any: st._txt(Vector2(x, y + 16), "You have found no other post yet. Each realm has one outside its walls.", 14, Color("#a8a2b4")); y += 30
			y += 14
			row.call(y, 62)
			st._txt(Vector2(x + 10, y + 20), "Your own wagon", 15, Color("#ffd8a8"))
			if T.wagon != null:
				st._txt(Vector2(x + 10, y + 42), "Axles %d/3 (speed), bed %d/3 (cargo pay). No fares, and you can carry cargo between posts." % [T.wagon.ax, T.wagon.bed], 13, Color("#c8bca8"))
				if int(T.wagon.ax) < 3: st._btn(Rect2(x + W - 420, y + 18, 200, 26), "Better axles (%d)" % (800 * (int(T.wagon.ax) + 1)), "trnwup", "ax")
				if int(T.wagon.bed) < 3: st._btn(Rect2(x + W - 210, y + 18, 200, 26), "Bigger bed (%d)" % (800 * (int(T.wagon.bed) + 1)), "trnwup", "bed")
			else:
				st._txt(Vector2(x + 10, y + 42), "A wagon and team of your own: no fares, and you can carry cargo between posts for pay.", 13, Color("#c8bca8"))
				st._btn(Rect2(x + W - 210, y + 18, 200, 26), "Buy (2500 coins)", "trnwbuy", null, p.coins >= 2500)
		"portal":
			var Q: Dictionary = o
			var known: bool = T.port.has(Q.id) or Q.id == "own"
			if not known:
				st._txt(Vector2(x, y), Q.n, 26, Color("#ffcf9a"))
				y = st._wrap(Vector2(x, y + 24), "%s. %s" % [Q.t, Q.d], 14, Color("#a8a2b4"), W)
				if Q.get("one", false):
					y = st._wrap(Vector2(x, y + 10), "The arch is dark. It hums, and something on the far side pulls.", 14, Color("#efe6d6"), W)
					st._btn(Rect2(x, y + 8, 240, 28), "Step through (one way)", "trnpone", null, true, true)
				else:
					y = st._wrap(Vector2(x, y + 10), ("Its runes are dark. Wake them once and the stone joins your Portal Directory for good." if str(Q.t) == "Waystone" else "The arch is dark. Wake it once and it joins your Portal Directory for good."), 14, Color("#efe6d6"), W)
					if player_level() >= int(Q.get("lv", 0)): st._btn(Rect2(x, y + 8, 240, 28), "Wake it (%d coins)" % int(Q.fee), "trnpwake", null, p.coins >= int(Q.fee), true)
					else: st._txt(Vector2(x, y + 26), "The runes do not answer you yet. Come back at level %d." % int(Q.lv), 14, Color("#ff9a8a"))
				return
			st._txt(Vector2(x, y), "Portal Directory", 26, Color("#ffcf9a"))
			y = st._wrap(Vector2(x, y + 22), "You stand at %s. Portals open only onto other portals you have woken." % Q.n, 13, Color("#a8a2b4"), W) + 6
			var L: Array = T.port.values().filter(func(q): return q.id != Q.id)
			if T.own != null and Q.id != "own": L.append({"id": "own", "n": "Your portal stone", "t": "Your own portal", "d": "Set down by you.", "x": T.own.x, "z": T.own.z})
			var short := L.size() > 8   # the window fits its rows (ui_look fit_modes): a long directory gets one line each, a longer one pages
			var pages := maxi(1, ceili(L.size() / float(PORT_ROWS)))
			var pg := clampi(int(ui.get("pg", 0)), 0, pages - 1); ui.pg = pg
			for q in L.slice(pg * PORT_ROWS, (pg + 1) * PORT_ROWS):
				row.call(y, 30 if short else 40)
				st._txt(Vector2(x + 10, y + 17 + (2 if short else 0)), q.n + "   ", 15, Color.WHITE)
				var tx: float = x + 10 + st.font.get_string_size(q.n + "   ", HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
				if short: st._txt(Vector2(tx, y + 19), "%s  ·  %d paces %s" % [q.t, roundi(Vector2(q.x - Q.x, q.z - Q.z).length()), dir_name(q.x - Q.x, q.z - Q.z)], 12, Color("#7de0ff"))
				else:
					st._txt(Vector2(tx, y + 17), q.t, 12, Color("#7de0ff"))
					st._txt(Vector2(x + 10, y + 34), "%s %d paces %s." % [q.d, roundi(Vector2(q.x - Q.x, q.z - Q.z).length()), dir_name(q.x - Q.x, q.z - Q.z)], 12, Color("#a89a86"))
				st._btn(Rect2(x + W - 160, y + (2 if short else 8), 150, 26), "Step through", "trnpgo", q.id)
				y += 34 if short else 44
			if pages > 1:
				y += 4
				st._btn(Rect2(x, y, 110, 26), "Previous", "trnppage", -1, pg > 0)
				st._btn(Rect2(x + W - 110, y, 110, 26), "Next", "trnppage", 1, pg < pages - 1)
				st._txt(Vector2(x + 126, y + 18), "Page %d of %d  ·  %d portals woken" % [pg + 1, pages, L.size()], 14, Color("#c8bca8"))
				y += 32
			if L.is_empty(): y = st._wrap(Vector2(x, y + 10), "No other portal is awake yet. Waystones stand by coach posts, and ancient portals out in the wilds.", 14, Color("#a8a2b4"), W)
			y += 12
			st._txt(Vector2(x, y + 14), ("Your portal stone stands %d paces %s. Move it from the Movement page." % [roundi(Vector2(T.own.x - Q.x, T.own.z - Q.z).length()), dir_name(T.own.x - Q.x, T.own.z - Q.z)]) if T.own != null else "You can set one portal stone of your own anywhere in the open world, from the Movement page (1500 coins).", 13, Color("#c8bca8"))
		"dock":
			var D: Dictionary = o; var B = T.boat
			st._txt(Vector2(x, y), D.n, 26, Color("#ffcf9a"))
			y = st._wrap(Vector2(x, y + 22), "A landing stage. In a boat, {key:row} rows and {key:look} steers. Run the bow onto a shore, or press {key:use}, to step out. The boat stays where you leave it.", 13, Color("#a8a2b4"), W) + 6
			row.call(y, 34 + 32 * 3)
			st._txt(Vector2(x + 10, y + 20), "Your boat: " + (BOAT[B.k].n if B != null else "none"), 15, Color.WHITE)
			if B != null: st._btn(Rect2(x + W - 260, y + 4, 250, 26), "Bring it round and cast off", "trnlaunch", null, true, true)
			var by := y + 34
			for k in BOAT:
				if B != null and BOAT[k].p <= BOAT[B.k].p: continue
				var cost: int = BOAT[k].p - (roundi(BOAT[B.k].p * 0.5) if B != null else 0)
				st._btn(Rect2(x + 10, by, 280, 26), ("Trade up to a " if B != null else "Buy a ") + "%s (%d)" % [BOAT[k].n, cost], "trnboat", k, p.coins >= cost)
				st._txt(Vector2(x + 300, by + 18), BOAT[k].d, 12, Color("#a89a86")); by += 32
			y += 34 + 32 * 3 + 12
			st._txt(Vector2(x, y + 4), "Ferries to landings you have visited across this water", 15, Color("#9fd8ff")); y += 14
			var anyf := false
			for k2 in T.seen:
				if not str(k2).begins_with("dock:") or k2 == D.key: continue
				var c: Array = T.seen.get("x" + k2, [])
				if c.is_empty() or not water_way(D.wx, D.wz, c[2], c[3]): continue
				anyf = true
				var ff := ferry_fare(D, c)
				st._btn(Rect2(x, y + 6, 300, 26), "%s (%s)" % [T.seen[k2], "free" if ff == 0 else "%d coins" % ff], "trnferry", k2, p.coins >= ff); y += 32
			if not anyf: st._txt(Vector2(x, y + 20), "No ferry runs from here to any landing you know.", 13, Color("#a8a2b4"))
		"lift":
			var o3: Dictionary = o; var stn: Array = o3.lift.st
			st._txt(Vector2(x, y), stn[o3.li].n, 26, Color("#ffcf9a"))
			y = st._wrap(Vector2(x, y + 22), "A cable lift. Turn the crank and the gondola carries you over whatever lies between the stations.", 13, Color("#a8a2b4"), W) + 6
			for j in stn.size():
				if j == o3.li: continue
				row.call(y)
				st._txt(Vector2(x + 10, y + 20), "%s  ·  %d paces" % [stn[j].n, roundi(Vector2(stn[j].x - stn[o3.li].x, stn[j].z - stn[o3.li].z).length())], 14, Color.WHITE)
				st._btn(Rect2(x + W - 110, y + 3, 100, 24), "Ride", "trnlift", j); y += 34
		"rail":
			var Stn: Dictionary = o
			st._txt(Vector2(x, y), Stn.n, 26, Color("#ffcf9a"))
			y = st._wrap(Vector2(x, y + 22), "A halt on the Old Line, the miners' railway nobody runs any more. The carts still roll. Throw the switch for the line you want.", 13, Color("#a8a2b4"), W) + 6
			for e: Dictionary in lines_of(Stn):
				var o4: Dictionary = e.o
				row.call(y)
				st._txt(Vector2(x + 10, y + 20), "%s line to %s  ·  %d paces%s" % [dir_name(o4.x - Stn.x, o4.z - Stn.z).capitalize().replace(" ", "-"), name_of(o4.si, o4.sj, 13) + " Halt", roundi(way_len(e.way)), "" if T.seen.has(o4.key) else "  ·  you have not been there"], 14, Color.WHITE)
				st._btn(Rect2(x + W - 110, y + 3, 100, 24), "Ride", "trnrail", "%d:%d" % [o4.si - Stn.si, o4.sj - Stn.sj]); y += 34
			y += 12
			if T.get("cartUp", false): st._txt(Vector2(x, y + 16), "Your greased axle-box makes every cart faster.", 13, Color("#7de07d"))
			else: st._btn(Rect2(x, y + 4, 420, 26), "Buy a greased axle-box (1200 coins): carts run a third faster", "trncartup", null, p.coins >= 1200)
