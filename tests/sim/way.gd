class_name SimWay
extends RefCounted
## How the simulated player (tests/sim/bot.gd) finds its way: a search over the ground that can be walked, in half-metre
## cells as wide as a body, asked of the game's own collision (g.dun.collide: walls, thin walls, furniture, trees, rocks).
## A long way across country is first laid out in 2 m cells over the land that is known, and then walked piece by piece.
## A search takes a few milliseconds of each frame at most, so it never makes a long frame of its own.

const C := 0.5         # a cell's side (m)
const BIG := 2.0       # ... of the coarse search
const R := 0.24        # the room a body needs: Player.RADIUS and a hair
const ROW := 40000     # cells to a row (the world is 12,800 m wide)
const SLICE := 3500    # microseconds of searching in one frame

var b                  # the player (bot.gd)
var g
var looked := 0        # cells looked at by the last search
var stairs := false     # it means to take the stairs (else it goes round that one square: a step on it is the way down)
var bad: Array = []     # places out in the wild it had to run from, [middle, radius]: from now on it goes round them
var _c := {}           # cell -> what stepping onto it costs (INF: nobody can stand there)
var _big := {}         # the same for the coarse cells
var _in := ""          # the place _c was looked up in
var _age := 0.0


func _init(bot) -> void:
	b = bot; g = bot.g


## forget what was looked up when you are somewhere else, or after a while (doors, broken walls)
func fresh(force := false) -> void:
	var w: String = b.world()
	if force or w != _in or b.now - _age > 25.0: _c = {}; _big = {}; _in = w; _age = b.now


## what a step onto this cell costs: 1 on open ground, less on a road, more in water or on spikes, INF in a wall
func cell(ix: int, iz: int) -> float:
	var k := iz * ROW + ix
	var c = _c.get(k)
	if c != null: return c
	var x := (ix + 0.5) * C; var z := (iz + 0.5) * C
	var v := 1.0
	if g.in_wild and not known(x, z): v = 1.3   # nobody has seen it yet: it may well be open
	elif x < 0.0 or z < 0.0 or g.dun.collide(x, z, R):   # (the shut door of a lord's hall gives way to who walks against it)
		v = 6.0 if door(Vector2(x, z)) else INF
	elif g.in_wild:
		match g.wild.tile(int(x), int(z)):
			Wild.T_WATER: v = 3.0
			Wild.T_PATH, Wild.T_BRIDGE, Wild.T_PLAZA: v = 0.75
		v += _bad(x, z)
	else:
		for q in g.extras.traps:
			if absf(q.x + 0.5 - x) < 0.75 and absf(q.z + 0.5 - z) < 0.75: v = 5.0; break
		if steps(Vector2(x, z)): v = 40.0
	_c[k] = v
	return v


## the stairs down are here, and it doesn't mean to take them
func steps(q: Vector2) -> bool:
	return not stairs and not g.in_wild and int(q.x) == g.dun.stairs.get("cx", -1) and int(q.y) == g.dun.stairs.get("cz", -1)


## a shut and locked door stands here
func door(q: Vector2) -> bool:
	var d = g.dun.door_at.get(int(q.y) * g.dun.N + int(q.x)) if not g.in_wild else null
	return d != null and d.lock and d.open < 0.5


## is this land known (its ground made)? Asking for the rest would make it here and now, up to 70 ms a piece
func known(x: float, z: float) -> bool:
	return g.wild.data.has(Wild.chunk_key(int(x) / Wild.CH, int(z) / Wild.CH))


## it could not be walked after all: not over this bit of ground again for a while (go: it moved its legs and got nowhere)
func shut(p: Vector2, q: Vector2) -> void:
	var d := (q - p).normalized()
	for s in [0.45, 0.8]: _c[floori((p.y + d.y * s) / C) * ROW + floori((p.x + d.x * s) / C)] = INF
func shut_big(q: Vector2) -> void: _big[floori(q.y / BIG) * ROW + floori(q.x / BIG)] = INF


func _bad(x: float, z: float) -> float:
	for q in bad:
		if Vector2(x, z).distance_to(q[0]) < q[1]: return 6.0
	return 0.0


func _cell_big(ix: int, iz: int) -> float:
	var k := iz * ROW + ix
	var c = _big.get(k)
	if c != null: return c
	var x := ix * 2; var z := iz * 2
	var v := 1.3
	if x < 0 or z < 0: v = INF
	elif not g.in_wild or known(x, z):
		var shut := 0; v = 0.0
		for i in 4:
			var tx := x + i % 2; var tz := z + i / 2
			if g.dun.tile_wall(tx, tz): shut += 1; continue
			if g.in_wild:
				var t: int = g.wild.tile(tx, tz)
				v += 3.0 if t == Wild.T_WATER else (0.75 if t in [Wild.T_PATH, Wild.T_BRIDGE, Wild.T_PLAZA] else 1.0)
			else: v += 1.0
		v = INF if shut == 4 else v / (4 - shut) * (1.0 + 0.7 * shut)
	if g.in_wild: v += _bad(x, z)
	_big[k] = v
	return v


## the way from a to z: {"path": points, "whole": it gets there (else it ends as near as it could)}. reach: how near is
## near enough; room: a Rect2 the end must lie in (a shop's room), or nothing
func find(a: Vector2, z: Vector2, reach := 1.0, most := 9000, big := false, room := Rect2()) -> Dictionary:
	fresh()
	var S := BIG if big else C
	var ask: Callable = _cell_big if big else cell
	var gc := {}; var from := {}
	var Q: Array = []; var qi := 0      # cells still to look at, in buckets of how long the way over them must be
	var h := func(p: Vector2) -> float:
		var dx := absf(p.x - z.x); var dz := absf(p.y - z.y)
		return (maxf(dx, dz) + 0.41 * minf(dx, dz)) / S * 0.9
	var push := func(f: float, k: int) -> void:
		var n := int(f * 2.0)
		while Q.size() <= n: Q.append(PackedInt64Array())
		Q[n].append(k)
	# from where you stand: the free cells round you that you can step to
	var ax := floori(a.x / S); var az := floori(a.y / S)
	for j in range(az - 1, az + 2):
		for i in range(ax - 1, ax + 2):
			var c := Vector2((i + 0.5) * S, (j + 0.5) * S)
			if is_inf(ask.call(i, j)) or (not big and not clear(a, c)): continue
			var k := j * ROW + i
			gc[k] = a.distance_to(c) / S; from[k] = -1; push.call(gc[k] + h.call(c), k)
	var done := {}; var best := -1; var bh := INF; var near := -1; var hit := -1; looked = 0
	var t0 := Time.get_ticks_usec()
	while qi < Q.size():
		if Q[qi].is_empty(): qi += 1; continue
		var k: int = Q[qi][-1]; Q[qi].remove_at(Q[qi].size() - 1)
		if done.has(k): continue
		done[k] = true; looked += 1
		if looked > most: break
		if looked % 64 == 0 and Time.get_ticks_usec() - t0 > SLICE:
			await b.get_tree().process_frame
			if b.gone() or b.world() != _in: return {"path": PackedVector2Array(), "whole": false}
			t0 = Time.get_ticks_usec()
		var iz := k / ROW; var ix := k % ROW
		var c := Vector2((ix + 0.5) * S, (iz + 0.5) * S)
		var d := c.distance_to(z)
		if d <= maxf(reach, S * 0.75) and (not room.has_area() or room.has_point(c)):
			if big or reach < 0.8 or sees(c, z): hit = k; break
			if near < 0: near = k   # near enough, but a wall or a counter stands between: only if there is nothing better
		if d < bh: bh = d; best = k
		var gk: float = gc[k]
		var W: float = ask.call(ix - 1, iz); var E: float = ask.call(ix + 1, iz)
		var N: float = ask.call(ix, iz - 1); var O: float = ask.call(ix, iz + 1)
		for q in [[k - 1, W, -1, 0], [k + 1, E, 1, 0], [k - ROW, N, 0, -1], [k + ROW, O, 0, 1]]:
			if is_inf(q[1]) or done.has(q[0]): continue
			var n: float = gk + q[1]
			if n < gc.get(q[0], INF): gc[q[0]] = n; from[q[0]] = k; push.call(n + h.call(c + Vector2(q[2], q[3]) * S), q[0])
		for q in [[W, N, -1, -1], [E, N, 1, -1], [W, O, -1, 1], [E, O, 1, 1]]:
			if is_inf(q[0]) or is_inf(q[1]): continue   # never across a corner
			var k2: int = k + q[3] * ROW + q[2]
			if done.has(k2): continue
			var v: float = ask.call(ix + q[2], iz + q[3])
			if is_inf(v): continue
			var n: float = gk + v * 1.41
			if n < gc.get(k2, INF): gc[k2] = n; from[k2] = k; push.call(n + h.call(c + Vector2(q[2], q[3]) * S), k2)
	if hit < 0: hit = near
	var whole := hit >= 0
	if hit < 0: hit = best
	var P := PackedVector2Array()
	while hit >= 0:
		P.append(Vector2((hit % ROW + 0.5) * S, (hit / ROW + 0.5) * S)); hit = from[hit]
	P.reverse()
	return {"path": P, "whole": whole}


## can you walk straight from p to q (not over spikes or through water you could walk round)?
func clear(p: Vector2, q: Vector2, r := R) -> bool:
	var d := p.distance_to(q); var n := maxi(1, ceili(d / 0.25))
	for i in range(1, n + 1):
		var s := p.lerp(q, float(i) / n)
		if g.in_wild and not known(s.x, s.y): return true
		if g.dun.collide(s.x, s.y, r): return false
		if n > 2 and cell(int(s.x / C), int(s.y / C)) > 2.0: return false
	return true


func sees(p: Vector2, q: Vector2) -> bool:
	return (g.in_wild and not known(q.x, q.y)) or g.dun.los(p.x, p.y, q.x, q.y)


## the nearest place where the known part of a floor ends (what nobody has walked into yet): a point, or null when all of
## it has been seen. Among those about as near, one at random. bar: places not to try again (Vector2i tiles)
func edge(bar := {}, w := 6.0):
	fresh()
	var D = g.dun; var N: int = D.N
	var s := Vector2i(int(b.p.x), int(b.p.z))
	var Q: Array = [s]; var dist := {s: 0.0}; var L: Array = []; var i := 0; var t0 := Time.get_ticks_usec()
	while i < Q.size():
		var c: Vector2i = Q[i]; i += 1
		if i % 128 == 0 and Time.get_ticks_usec() - t0 > SLICE:
			await b.get_tree().process_frame
			if b.gone() or b.world() != _in: return null
			t0 = Time.get_ticks_usec()
		if not L.is_empty() and dist[c] > L[0][0] + w: break
		var new := false
		for o in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var q: Vector2i = c + o
			if q.x < 0 or q.y < 0 or q.x >= N or q.y >= N: continue
			if D.tile_wall(q.x, q.y): continue
			if not D.seen[q.y * N + q.x]: new = true; continue
			if dist.has(q) or is_inf(cell(q.x * 2, q.y * 2)) and is_inf(cell(q.x * 2 + 1, q.y * 2 + 1)): continue
			dist[q] = dist[c] + 1.0; Q.append(q)
		if new and not bar.has(c): L.append([dist[c], c])
	if L.is_empty(): return null
	var e: Vector2i = L[b.rng.randi() % L.size()][1]
	return Vector2(e.x + 0.5, e.y + 0.5)


## a small drawing of the ground round a point: # solid, . open, ~ water, ^ spikes, v stairs, * the way, x where it leads, @ you
func picture(at: Vector2, path := PackedVector2Array(), to := Vector2.INF, n := 9) -> Array:
	var on := {}
	for q in path: on[Vector2i(floori(q.x / C), floori(q.y / C))] = true
	var L: Array = []
	var cx := floori(at.x / C); var cz := floori(at.y / C)
	for j in range(cz - n, cz + n + 1):
		var s := ""
		for i in range(cx - n, cx + n + 1):
			var v := Vector2i(i, j)
			if i == cx and j == cz: s += "@"
			elif to != Vector2.INF and v == Vector2i(floori(to.x / C), floori(to.y / C)): s += "x"
			else:
				var c := cell(i, j)
				s += "#" if is_inf(c) else ("*" if on.has(v) else ("~" if c == 3.0 else ("^" if c == 5.0 else ("v" if c == 40.0 else "."))))
		L.append(s)
	return L
