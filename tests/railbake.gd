extends Node
## Works out data/rail_ways.json: every Old Line halt whose straight lines are all refused (settlements, ruins, hills)
## gets one line to the nearest halt it can reach, straight or by a bend or two (max_way_m). A halt with none left is
## not built (Transport.build_site). It also writes down where every halt stands and which straight lines run, so the land
## can be cleared along them (Transport.clear_track) without moving a halt. Run again if the world plan or the rail rules change: -- --railbake
var g
var TR: Transport
const CELL := 8.0


func _ready() -> void:
	g = get_parent()
	Transport._plan = {"halts": {}, "straight": {}, "ways": {}, "by": {}}   # as if nothing were baked: the world's own trees and rocks decide
	await get_tree().process_frame
	Saves.delete_slot(5)
	g.new_game(5)
	g.talk_ui.no_intros = true
	for i in 3: await get_tree().process_frame
	g.enter_wild()
	for i in 3: await get_tree().process_frame
	TR = g.transport
	var H := {}
	var span := ceili(Wild.WSIZE / float(Move.SITE_K.rail[0]))   # every halt in the world
	for j in span:
		for i in span:
			var s = TR.rail_at(i, j)
			if s != null: H[Vector2i(i, j)] = s
	var has := {}; var straight: Array = []
	for c in H:
		var LN: Array = TR.lines_of(H[c])
		has[c] = not LN.is_empty()
		for e in LN:
			if e.o.si > c.x or e.o.sj > c.y: straight.append("%d:%d|%d:%d" % [c.x, c.y, e.o.si, e.o.sj])
	var W := {}; var bare: Array = []; var longest := 0.0
	var cap := float(Transport.cfg().rail.get("max_way_m", 460.0))
	# shortcut: ways round are only looked for among the first 26 by 26 cells (the middle lands), 20 minutes of work; widen
	# it if halts missing in the far lands ever matter
	for c: Vector2i in H:
		if has[c] or c.x > 25 or c.y > 25: continue
		var a := Vector2(H[c].x, H[c].z)
		var L: Array = []
		for dj in range(-2, 3):
			for di in range(-2, 3):
				var d := c + Vector2i(di, dj)
				if d != c and H.has(d): L.append(d)
		L.sort_custom(func(p, q): return a.distance_squared_to(Vector2(H[p].x, H[p].z)) < a.distance_squared_to(Vector2(H[q].x, H[q].z)))
		var best := cap; var got = null; var inner := PackedVector2Array()
		for d: Vector2i in L:
			var b := Vector2(H[d].x, H[d].z)
			if a.distance_to(b) >= best: break
			var w := PackedVector2Array([a, b])
			if not TR.way_ok(w): w = _round(a, b)
			if w.size() >= 2 and Transport.way_len(Transport.rounded(w)) < best: best = Transport.way_len(Transport.rounded(w)); got = d; inner = w.slice(1, w.size() - 1)
		if got == null: bare.append(c); continue
		has[c] = true; has[got] = true; longest = maxf(longest, best)
		W["%d:%d|%d:%d" % [c.x, c.y, got.x, got.y]] = Array(inner).map(func(q): return [roundi(q.x), roundi(q.y)])
		print(c, " -> ", got, "  %d m, straight %d m, %d bends" % [best, a.distance_to(Vector2(H[got].x, H[got].z)), inner.size()])
	var bad: Array = bare.filter(func(c): return not has[c])
	print("RAILBAKE %d halts, %d ways round (longest %d m), %d halts not built: %s" % [H.size(), W.size(), longest, bad.size(), bad])
	var f := FileAccess.open("res://data/rail_ways.json", FileAccess.WRITE)
	f.store_string("{\n \"_about\": \"The Old Line's ways round, worked out by -- --railbake (tests/railbake.gd): a halt whose straight lines are all refused gets one line to the nearest halt it can reach. halt cell | halt cell: the bends between them, world metres.\",\n \"ways\": {\n")
	var ks := W.keys()
	for i in ks.size(): f.store_string("  \"%s\": %s%s\n" % [ks[i], JSON.stringify(W[ks[i]]), "," if i < ks.size() - 1 else ""])
	f.store_string(" },\n \"_halts\": \"every halt's tile, and the straight lines between neighbours that may run\",\n")
	var hs := {}
	for c in H: hs["%d:%d" % [c.x, c.y]] = [floori(H[c].x), floori(H[c].z)]
	f.store_string(" \"halts\": %s,\n \"straight\": %s\n}\n" % [JSON.stringify(hs), JSON.stringify(straight)]); f.close()
	get_tree().quit()


## a way round from a to b: over open ground on an 8 m grid, gentle slopes first, then the bends that aren't needed left out
func _round(a: Vector2, b: Vector2) -> PackedVector2Array:
	var bb := Rect2(a, Vector2.ZERO).expand(b).grow(100.0)
	var w := ceili(bb.size.x / CELL) + 1; var h := ceili(bb.size.y / CELL) + 1
	var A := AStarGrid2D.new(); A.region = Rect2i(0, 0, w, h); A.cell_size = Vector2(CELL, CELL); A.offset = bb.position
	A.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES; A.update()
	var hs := PackedFloat32Array(); hs.resize(w * h)
	var at := func(i: int, j: int) -> Vector2: return bb.position + Vector2(i, j) * CELL
	for j in h:
		for i in w:
			var q: Vector2 = at.call(i, j); var v := Wild.lat_raw(roundi(q.x / Wild.LAT), roundi(q.y / Wild.LAT)); hs[j * w + i] = v.x + v.y
	var clear := float(Transport.cfg().rail.get("settle_clear_m", 4.0)) + 4.0
	var TT: Dictionary = Structs.types()
	var near: Array = Structs.list.filter(func(P): return bb.grow(40.0).has_point(Vector2(P.x, P.z)))
	var s := Vector2i(((a - bb.position) / CELL).round()); var e := Vector2i(((b - bb.position) / CELL).round())
	for j in h:
		for i in w:
			var c := Vector2i(i, j); var q: Vector2 = at.call(i, j)
			if c == s or c == e: continue
			var shut := not SafeZone.at(g, q.x, q.y, clear - SafeZone.pad()).is_empty()
			for P in near:
				if shut: break
				shut = q.distance_to(Vector2(P.x, P.z)) < float(TT.get(str(P.t), {}).get("r", 12.0)) + clear
			# (a cave's mound or a house may lie between two points of the grid)
			if shut or [Vector2.ZERO, Vector2(4, 0), Vector2(-4, 0), Vector2(0, 4), Vector2(0, -4)].any(func(d): return Realms._in_way(q + d)): A.set_point_solid(c, true); continue
			var g0 := 0.0
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var c2: Vector2i = c + d
				if c2.x >= 0 and c2.y >= 0 and c2.x < w and c2.y < h: g0 = maxf(g0, absf(hs[c2.y * w + c2.x] - hs[j * w + i]) / CELL)
			A.set_point_weight_scale(c, 1.0 + 12.0 * maxf(0.0, g0 - 0.18))
	var path := A.get_point_path(s, e)
	if path.size() < 2: return PackedVector2Array()
	path[0] = a; path[-1] = b
	# straighten: from each kept point, the furthest one a good leg reaches
	for lim in [999, 12, 6]:
		var out := PackedVector2Array([a]); var i := 0
		while i < path.size() - 1:
			var j := mini(path.size() - 1, i + lim)
			while j > i + 1 and not TR.way_ok(PackedVector2Array([path[i], path[j]])): j -= 1
			out.append(path[j]); i = j
		for k in range(1, out.size() - 1): out[k] = out[k].round()
		if TR.way_ok(Transport.rounded(out)): return out
	return PackedVector2Array()
