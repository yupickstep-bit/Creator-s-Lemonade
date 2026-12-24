class_name SafeZone
## The quiet ground round every settlement (owner, 21 Dec 2026: "create a spawn radius around villages where monsters
## cant spawn"). One place that knows every settlement's bounds: Aldmoor's walls, its West Gate and Lower Aldmoor,
## the five kingdom towns with the market row outside their south gates, every road town, every lived-in village
## (scripts/structs.gd) and every coach post. No monster appears within `pad` metres (data/safe_zone.json, 25) of the
## last house or wall: the wild's own monsters, water monsters, road ambushes and war soldiers, quest and mission
## targets, ruin guardians and new gates all ask here first, and pick another spot or wait.
## Not asked, on purpose: monsters from a broken gate (meta `gbreak`), story and quest duels fought where an NPC
## stands, boss fights' own summons. Monsters are never turned back at the edge. Peaceful animals don't ask.
##   if SafeZone.near(g, x, z): continue          # a spawn roll landed too near a settlement: roll again
##   var q := SafeZone.out(g, Vector2(x, z))       # the same spot, moved out past the edge if it was inside

const DATA := "res://data/safe_zone.json"

static var _d := {}
static var _fixed: Array = []      # the zones that never move: {id, kind, rect, r}
static var _fixed_n := -1          # how many places the fixed list was built from (rebuilt if the world plan changes)


static func data() -> Dictionary:
	if _d.is_empty():
		var f := FileAccess.open(DATA, FileAccess.READ)
		if f != null:
			var d = JSON.parse_string(f.get_as_text())
			if d is Dictionary: _d = d
		if _d.is_empty(): _d = {"on": true, "pad": 25.0}
	return _d


## how far past the last house or wall no monster appears (metres)
static func pad() -> float:
	return float(data().get("pad", 25.0))


static func _kind_on(k: String) -> bool:
	return bool((data().get("kinds", {}) as Dictionary).get(k, true))


## the box round a list of houses [x, z, w, d, ...] set down at (ox, oz)
static func _bounds(houses: Array, ox: float, oz: float) -> Rect2:
	var r := Rect2(); var first := true
	for h in houses:
		var b := Rect2(ox + float(h[0]), oz + float(h[1]), float(h[2]), float(h[3]))
		r = b if first else r.merge(b); first = false
	return r


static func _zone(id: String, kind: String, rect: Rect2, r := 0.0) -> Dictionary:
	return {"id": id, "kind": kind, "rect": rect, "r": r}


## the settlements that never move (built once from the world plan)
static func _build_fixed() -> void:
	Realms.ensure()
	var n := Realms.towns.size() + Structs.list.size() + Realms.K.size()
	if n == _fixed_n: return
	_fixed_n = n; _fixed = []
	# Aldmoor seen from outside: its 80 x 80 walled block
	if _kind_on("aldmoor"): _fixed.append(_zone("aldmoor", "aldmoor", Rect2(Wild.KX, Wild.KZ, 80, 80)))
	# the five kingdom towns: the 44 x 44 walls, and the market row outside the south gate
	if _kind_on("kingdom"):
		for id in Realms.K:
			var k: Dictionary = Realms.K[id]
			if k.get("home", false): continue
			var rect := Rect2(float(k.x0), float(k.z0), 44, 44)
			var shops: Array = []
			for M in Realms.MARKETH: shops.append([M[1], M[2], M[3], M[4]])
			rect = rect.merge(_bounds(shops, float(k.x), float(k.z)))
			_fixed.append(_zone("king:" + str(id), "kingdom", rect))
	# the road towns: seven houses round a well
	if _kind_on("town"):
		for T in Realms.towns:
			_fixed.append(_zone("town:" + str(T.id), "town", _bounds(Realms.TOWNH, float(T.x), float(T.z))))
	# villages: the lived-in places of the world plan (farms, lodges, hermitages, shelters, tree-towns)
	if _kind_on("village"):
		var cats: Array = data().get("village_cats", ["settle"])
		var bad: Array = data().get("village_not", ["abandoned", "burned"])
		var TT: Dictionary = Structs.types()
		for p in Structs.list:
			var K: Dictionary = TT.get(str(p.t), {})
			if not (str(K.get("cat", "")) in cats) or not K.has("folk") or str(p.get("cond", "")) in bad: continue
			_fixed.append(_zone("village:" + str(p.id), "village", Rect2(float(p.x), float(p.z), 0, 0), float(K.get("r", 12.0))))
	# the Yornlands' two capitals, inside their walls
	if _kind_on("yorn"):
		for id: String in YornCity.IDS: _fixed.append(_zone("yorn:" + id, "yorn", YornCity.rect(id).grow(YornCity.WT * 2.0)))


## the settlements that follow something: Lower Aldmoor and the West Gate (the gate), the coach posts (found the
## first time the coaches are asked for)
static func _moving(g) -> Array:
	var out: Array = []
	if _kind_on("lower"):
		var gate := Vector2(Wild.KX + 1.5, Wild.KZ + 22.5)
		if g != null and g.get("wild") != null: gate = g.wild.gate
		var L := Vector2(gate.x - 17.5, gate.y - 0.5)   # Aldmoor.low_at
		out.append(_zone("lower", "lower", _bounds(Aldmoor.LOW_HOUSES, L.x, L.y).expand(gate)))
	if _kind_on("post") and g != null and g.get("transport") != null and g.get("wild") != null:
		var pr := float(data().get("post_r", 6.0))
		for P in g.transport._posts():
			out.append(_zone("post:" + str(P.id), "post", Rect2(float(P.x), float(P.z), 0, 0), pr))
	return out


## every settlement's bounds right now: {id, kind, rect, r} (r rounds a rect out into a circle: villages, coach posts)
static func zones(g = null) -> Array:
	_build_fixed()
	return _fixed + _moving(g)


static func _dist(Z: Dictionary, x: float, z: float) -> float:
	var rc: Rect2 = Z.rect
	var dx := maxf(maxf(rc.position.x - x, x - rc.end.x), 0.0)
	var dz := maxf(maxf(rc.position.y - z, z - rc.end.y), 0.0)
	return sqrt(dx * dx + dz * dz) - float(Z.r)


## metres from (x, z) to the nearest settlement's last house or wall (0 or less inside one; INF with none)
static func dist(g, x: float, z: float) -> float:
	var best := INF
	for Z in zones(g): best = minf(best, _dist(Z, x, z))
	return best


## the settlement whose quiet ground (x, z) is on, {} if none
static func at(g, x: float, z: float, extra := 0.0) -> Dictionary:
	if not data().get("on", true): return {}
	var lim := pad() + extra
	_build_fixed()
	for Z in _fixed:
		if _dist(Z, x, z) < lim: return Z
	for Z in _moving(g):
		if _dist(Z, x, z) < lim: return Z
	return {}


## true when (x, z) is on a settlement's quiet ground: no monster may appear here (extra widens it, for a pack that
## spreads out round its spot)
static func near(g, x: float, z: float, extra := 0.0) -> bool:
	return not at(g, x, z, extra).is_empty()


## p itself if it is clear, else the nearest spot just past the edge of the quiet ground it was on (a quest target
## or a ruin's guardians set down too near a village are moved, not lost)
static func out(g, p: Vector2, extra := 0.0) -> Vector2:
	if not data().get("on", true): return p
	var lim := pad() + extra
	for i in 6:   # pushed out of one, it may land on the next
		var Z := at(g, p.x, p.y, extra)
		if Z.is_empty(): return p
		var rc: Rect2 = Z.rect
		var c := Vector2(clampf(p.x, rc.position.x, rc.end.x), clampf(p.y, rc.position.y, rc.end.y))   # the nearest point of its bounds
		var dir := p - c
		if dir.length() < 0.01: dir = p - rc.get_center()
		if dir.length() < 0.01: dir = Vector2(1, 0)
		p = c + dir.normalized() * (float(Z.r) + lim + 1.0)
	return p
