class_name GateGen
## The dungeon behind a gate (Dungeon Rework Plan, Phase 3): a room graph laid on a grid of cells, built only from
## the gate's seed with its own RandomNumberGenerator (never the global one), so the same gate always gives the same
## dungeon. A main path runs from the start to the boss (about 60% of the rooms); side branches hold the treasure,
## mining, elite and secret rooms; from rank B up, a loop or two. Each room sits inside its cell with a one-tile
## margin and corridors run along the cell borders, so rooms never overlap and corridors never cut through a room.
## Numbers: data/gates/layout.json (shape) and data/gates/ranks.json (room and elite counts).

const DIRS := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]

static var _L := {}


static func data() -> Dictionary:
	if _L.is_empty():
		var f := FileAccess.open("res://data/gates/layout.json", FileAccess.READ)
		if f: _L = JSON.parse_string(f.get_as_text())
		if not (_L is Dictionary): _L = {}
	return _L


static func _rr(rng: RandomNumberGenerator, a) -> int:
	return rng.randi_range(int(a[0]), int(a[1]))


## the whole layout for one gate: {ok, seed, attempt, N, map, rooms[], start, boss, exit, links[], secret}
## rooms: {x, z, w, h, cx, cz, big, kind, cell, depth, i}; kinds: start, combat, elite, treasure, mining, secret,
## preboss, boss. ri: the rank's entry in ranks.json.
## shape: {} for the built dungeon, or a landscape's shape (landscapes.json `shape`): rooms rounded off, corridors frayed.
static func layout(seed: int, rank: String, ri: Dictionary, rooms := 0, force_secret := false, shape: Dictionary = {}) -> Dictionary:
	var L := data()
	var tries := int(L.get("retries", 30))
	for a in tries:
		var D := _try(seed + a, rank, ri, L, rooms, force_secret, shape)
		if force_secret and not D.is_empty() and D.secret.is_empty() and a < tries - 1: continue   # a double dungeon needs its hidden room
		if not D.is_empty() and check(D).is_empty():
			D.seed = seed; D.attempt = a; D.ok = true
			return D
	return {"ok": false, "seed": seed}


static func _try(s: int, rank: String, ri: Dictionary, L: Dictionary, want_rooms := 0, force_secret := false, shape: Dictionary = {}) -> Dictionary:
	var rng := RandomNumberGenerator.new(); rng.seed = s
	var RK: Array = ["E", "D", "C", "B", "A", "S"]
	var rk := RK.find(rank)
	var BR: Dictionary = L.get("by_rank", {}).get(rank, {})
	var count := maxi(3, want_rooms if want_rooms > 0 else _rr(rng, ri.get("rooms", [5, 7])))   # the gate rolled its room count when it opened
	var main_len := clampi(roundi(count * float(L.get("main_frac", 0.6))), 3, count)
	# 1. the main path: a walk that keeps heading away from the start
	var cells := {}            # Vector2i -> room index
	var order: Array = []      # cells by room index
	var links: Array = []      # [a, b, secret]
	var cur := Vector2i.ZERO
	cells[cur] = 0; order.append(cur)
	for i in range(1, main_len):
		var opts: Array = []
		for d in DIRS:
			var n: Vector2i = cur + d
			if not cells.has(n) and _free_ring(cells, n, cur): opts.append(n)
		if opts.is_empty(): return {}
		var far := opts.filter(func(n): return absi(n.x) + absi(n.y) > absi(cur.x) + absi(cur.y))
		var nx := _pick(rng, far, opts)
		cells[nx] = i; order.append(nx); links.append([i - 1, i, false])
		cur = nx
	var boss_i := main_len - 1
	var pre_i := boss_i - 1 if rk >= RK.find(str(L.get("preboss_from", "B"))) else -1
	# 2. side branches, never off the boss room or the pre-boss rest
	var depth := {}
	for i in main_len: depth[i] = i
	for i in range(main_len, count):
		var hosts: Array = []
		for j in order.size():
			if j == boss_i or j == pre_i: continue
			for d in DIRS:
				if not cells.has(order[j] + d): hosts.append([j, order[j] + d])
		if hosts.is_empty(): return {}
		var h: Array = hosts[rng.randi() % hosts.size()]
		cells[h[1]] = i; order.append(h[1]); links.append([h[0], i, false]); depth[i] = int(depth[h[0]]) + 1
	# 3. loops from rank B up: link two neighbouring rooms that aren't linked yet (the boss keeps its one door)
	if rk >= RK.find(str(L.get("loops_from", "B"))):
		var want := _rr(rng, L.get("loops", [1, 2]))
		var cand: Array = []
		for j in order.size():
			for d in [Vector2i(1, 0), Vector2i(0, 1)]:
				var k = cells.get(order[j] + d)
				if k == null or j == boss_i or k == boss_i: continue
				if links.any(func(l): return (l[0] == j and l[1] == k) or (l[0] == k and l[1] == j)): continue
				cand.append([j, k])
		for t in want:
			if cand.is_empty(): break
			var c: Array = cand.pop_at(rng.randi() % cand.size())
			links.append([c[0], c[1], false])
	# 4. a secret room now and then: one more room behind a cracked wall, off a branch or the main path
	var secret_i := -1
	var sroll := rng.randf()
	if force_secret or sroll < float(L.get("secret_chance", 0.15)):
		var hosts: Array = []
		for j in order.size():
			if j == boss_i or j == 0: continue
			for d in DIRS:
				if not cells.has(order[j] + d): hosts.append([j, order[j] + d])
		if not hosts.is_empty():
			var h: Array = hosts[rng.randi() % hosts.size()]
			secret_i = order.size()
			cells[h[1]] = secret_i; order.append(h[1]); links.append([h[0], secret_i, true]); depth[secret_i] = int(depth[h[0]]) + 1
	# 5. what each room is
	var kinds: Array = []
	kinds.resize(order.size()); kinds.fill("combat")
	kinds[0] = "start"; kinds[boss_i] = "boss"
	if pre_i > 0: kinds[pre_i] = "preboss"
	if secret_i >= 0: kinds[secret_i] = "secret"
	var deg := {}
	for l in links:
		deg[l[0]] = int(deg.get(l[0], 0)) + 1; deg[l[1]] = int(deg.get(l[1], 0)) + 1
	var free := func() -> Array:
		var a: Array = []
		for j in order.size():
			if kinds[j] == "combat": a.append(j)
		return a
	# treasure and mining like dead ends; elites like the deep end of the dungeon
	for spec in [["treasure", _rr(rng, BR.get("treasure", [1, 1]))], ["mining", _rr(rng, BR.get("mining", [0, 0]))]]:
		for t in int(spec[1]):
			var f: Array = free.call()
			if f.size() <= 1: break   # keep at least one fight
			var leaves := f.filter(func(j): return int(deg.get(j, 0)) == 1)
			var pool: Array = leaves if not leaves.is_empty() else f
			kinds[pool[rng.randi() % pool.size()]] = spec[0]
	for t in _rr(rng, ri.get("elites", [0, 1])):
		var f: Array = free.call()
		if f.size() <= 1: break
		f.sort_custom(func(p, q): return int(depth[p]) > int(depth[q]))
		var top: Array = f.slice(0, maxi(1, f.size() / 2))
		kinds[top[rng.randi() % top.size()]] = "elite"
	# 6. stamp the tiles
	var CELL := int(L.get("cell", 13))
	var mn := Vector2i(1 << 20, 1 << 20); var mx := -mn
	for c in order:
		mn = Vector2i(mini(mn.x, c.x), mini(mn.y, c.y)); mx = Vector2i(maxi(mx.x, c.x), maxi(mx.y, c.y))
	var span := mx - mn + Vector2i.ONE
	var N := maxi(span.x, span.y) * CELL + 2
	var map := PackedByteArray(); map.resize(N * N); map.fill(1)
	var rooms: Array = []
	for j in order.size():
		var c: Vector2i = order[j] - mn
		var ox := 1 + c.x * CELL; var oz := 1 + c.y * CELL
		var sz: Array = L.get("room_size", [6, 10])
		if kinds[j] == "start": sz = L.get("start_size", [6, 6])
		elif kinds[j] == "boss": sz = L.get("boss_size", [10, 10])
		if not shape.is_empty() and kinds[j] != "boss": sz = shape.get("start_size" if kinds[j] == "start" else "room_size", sz)   # open country wants room
		var hi := mini(int(sz[1]), CELL - 3)
		var w := clampi(_rr(rng, [sz[0], hi]), 4, hi); var h := clampi(_rr(rng, [sz[0], hi]), 4, hi)
		var x := ox + 1 + rng.randi_range(0, CELL - 2 - w - 1); var z := oz + 1 + rng.randi_range(0, CELL - 2 - h - 1)
		var r := {"x": x, "z": z, "w": w, "h": h, "cx": x + (w >> 1), "cz": z + (h >> 1), "big": kinds[j] == "boss",
			"kind": kinds[j], "cell": [c.x, c.y], "depth": int(depth.get(j, 0)), "i": j}
		rooms.append(r)
		for zz in range(z, z + h):
			for xx in range(x, x + w): map[zz * N + xx] = 0
	var secret := {}
	for l in links:
		var A: Dictionary = rooms[l[0]]; var B: Dictionary = rooms[l[1]]
		var wall := _corridor(map, N, A, B, CELL)
		if l[2]: secret = wall   # the first tile out of the host room stays rock: a cracked wall to break
	if not secret.is_empty(): map[int(secret.z) * N + int(secret.x)] = 1
	if not shape.is_empty(): _organic(map, N, rooms, secret, s, shape)
	# 7. the way out: by the start room's back wall; you arrive two steps in front of it
	var S0: Dictionary = rooms[0]
	var ex := {"cx": S0.cx, "cz": S0.z + 1, "x": S0.cx, "z": S0.z + 1, "w": 1, "h": 1, "big": false}
	return {"N": N, "map": map, "rooms": rooms, "start": 0, "boss": boss_i, "exit": ex, "links": links,
		"secret": secret, "count": count, "main": main_len, "organic": not shape.is_empty()}


## the way out for gates from Gates.GEN 4: an open tile against the start room's wall on the side away from its main
## door, off the room's middle row and column (every corridor leaves along those) and beside no corridor, so the
## portal never stands in a doorway or in your path. Older gates keep `exit` from layout().
static func way_out(D: Dictionary) -> Dictionary:
	var S0: Dictionary = D.rooms[0]
	var N: int = D.N; var map: PackedByteArray = D.map
	var dd := door_dir(D)
	var back := Vector2(-dd.x, -dd.y); var side := Vector2(-back.y, back.x)
	var best: Dictionary = D.exit; var bs := -INF
	for z in range(int(S0.z), int(S0.z) + int(S0.h)):
		for x in range(int(S0.x), int(S0.x) + int(S0.w)):
			if map[z * N + x] != 0 or x == int(S0.cx) or z == int(S0.cz): continue
			var rock := false; var lane := false
			for d in DIRS:
				var n: Vector2i = Vector2i(x, z) + d
				var inr: bool = n.x >= int(S0.x) and n.x < int(S0.x) + int(S0.w) and n.y >= int(S0.z) and n.y < int(S0.z) + int(S0.h)
				if map[n.y * N + n.x] != 0: rock = true
				elif not inr: lane = true
			if not rock or lane: continue
			var rel := Vector2(x - int(S0.cx), z - int(S0.cz))
			var sc := rel.dot(back) * 2.0 - absf(rel.dot(side))   # far toward the back wall, near its middle
			if sc > bs: bs = sc; best = {"cx": x, "cz": z, "x": x, "z": z, "w": 1, "h": 1, "big": false}
	return best


## which way the start room's main door lies (the corridor to room 1), as a grid step
static func door_dir(D: Dictionary) -> Vector2i:
	if D.rooms.size() < 2: return Vector2i(0, 1)
	var a: Array = D.rooms[0].cell; var b: Array = D.rooms[1].cell
	return Vector2i(signi(int(b[0]) - int(a[0])), signi(int(b[1]) - int(a[1])))


## natural ground instead of masonry: corridors fray wider here and there, and every room is rounded off into a
## rough blob. The room's middle row and column stay open, so every corridor (they leave along those) still joins,
## and the way out by the back wall stays clear. Its own dice, so the room graph is the one the seed always gives.
static func _organic(map: PackedByteArray, N: int, rooms: Array, secret: Dictionary, s: int, shape: Dictionary) -> void:
	var rng := RandomNumberGenerator.new(); rng.seed = hash([s, "organic"]) & 0x7FFFFFFF
	var near := PackedByteArray(); near.resize(N * N); near.fill(0)   # 2 = in a room, 1 = right beside one
	for r in rooms:
		for z in range(maxi(0, r.z - 1), mini(N, r.z + r.h + 1)):
			for x in range(maxi(0, r.x - 1), mini(N, r.x + r.w + 1)):
				var inside: bool = x >= r.x and x < r.x + r.w and z >= r.z and z < r.z + r.h
				near[z * N + x] = 2 if inside else maxi(near[z * N + x], 1)
	# corridors: open a tile beside the path now and then (never beside a room, never by the secret's cracked wall)
	var widen := float(shape.get("widen", 0.4))
	for pass_i in int(shape.get("widen_passes", 1)):
		var open: Array = []
		for z in range(1, N - 1):
			for x in range(1, N - 1):
				if map[z * N + x] == 0 and near[z * N + x] != 2: open.append(Vector2i(x, z))
		for c in open:
			if rng.randf() >= widen: continue
			var t: Vector2i = c + DIRS[rng.randi() % 4]
			if t.x < 1 or t.y < 1 or t.x >= N - 1 or t.y >= N - 1: continue
			if map[t.y * N + t.x] != 1 or near[t.y * N + t.x] != 0: continue
			if not secret.is_empty() and maxi(absi(t.x - int(secret.x)), absi(t.y - int(secret.z))) <= 2: continue
			map[t.y * N + t.x] = 0
	# rooms: keep what lies inside a wobbling oval, plus the middle row and column
	var rnd := float(shape.get("round", 1.0)); var rough := float(shape.get("rough", 0.25))
	for r in rooms:
		var p1 := rng.randf() * TAU; var p2 := rng.randf() * TAU; var p3 := rng.randf() * TAU
		var mx: float = r.x + r.w / 2.0; var mz: float = r.z + r.h / 2.0
		for z in range(r.z, r.z + r.h):
			for x in range(r.x, r.x + r.w):
				if x == r.cx or z == r.cz: continue
				var dx: float = (x + 0.5 - mx) / (r.w / 2.0); var dz: float = (z + 0.5 - mz) / (r.h / 2.0)
				var th := atan2(dz, dx)
				var edge := rnd + rough * (0.5 * sin(2.0 * th + p1) + 0.3 * sin(3.0 * th + p2) + 0.2 * sin(5.0 * th + p3))
				if sqrt(dx * dx + dz * dz) > edge: map[z * N + x] = 1
		# anything cut off from the middle of the room is filled in, so nothing can stand somewhere it can't leave
		var seen := {Vector2i(r.cx, r.cz): true}; var q: Array = [Vector2i(r.cx, r.cz)]
		while not q.is_empty():
			var c: Vector2i = q.pop_back()
			for d in DIRS:
				var n: Vector2i = c + d
				if n.x < r.x or n.y < r.z or n.x >= r.x + r.w or n.y >= r.z + r.h or seen.has(n) or map[n.y * N + n.x] != 0: continue
				seen[n] = true; q.append(n)
		for z in range(r.z, r.z + r.h):
			for x in range(r.x, r.x + r.w):
				if map[z * N + x] == 0 and not seen.has(Vector2i(x, z)): map[z * N + x] = 1


static func _pick(rng: RandomNumberGenerator, far: Array, opts: Array) -> Vector2i:
	var pool: Array = far if not far.is_empty() and rng.randf() < 0.8 else opts
	return pool[rng.randi() % pool.size()]


## a main-path step may not touch the path except where it came from, so the path doesn't fold back on itself
static func _free_ring(cells: Dictionary, n: Vector2i, from: Vector2i) -> bool:
	for d in DIRS:
		var m: Vector2i = n + d
		if m != from and cells.has(m): return false
	return true


## carve a corridor between rooms in neighbouring cells: out of A along the axis, along the shared cell border,
## into B. Returns the first tile outside A (where a secret wall goes).
static func _corridor(map: PackedByteArray, N: int, A: Dictionary, B: Dictionary, CELL: int) -> Dictionary:
	var ca: Array = A.cell; var cb: Array = B.cell
	var out := {}
	if ca[1] == cb[1]:   # side by side: run east/west
		var left: Dictionary = A if ca[0] < cb[0] else B; var right: Dictionary = B if left == A else A
		var bx: int = 1 + int(right.cell[0]) * CELL - 1   # the border column
		for x in range(left.x + left.w, bx + 1): map[left.cz * N + x] = 0
		for z in range(mini(left.cz, right.cz), maxi(left.cz, right.cz) + 1): map[z * N + bx] = 0
		for x in range(bx, right.x): map[right.cz * N + x] = 0
		out = {"x": A.x + A.w, "z": A.cz, "nx": -1, "nz": 0} if A == left else {"x": A.x - 1, "z": A.cz, "nx": 1, "nz": 0}
	else:                # one above the other: run north/south
		var top: Dictionary = A if ca[1] < cb[1] else B; var bot: Dictionary = B if top == A else A
		var bz: int = 1 + int(bot.cell[1]) * CELL - 1
		for z in range(top.z + top.h, bz + 1): map[z * N + top.cx] = 0
		for x in range(mini(top.cx, bot.cx), maxi(top.cx, bot.cx) + 1): map[bz * N + x] = 0
		for z in range(bz, bot.z): map[z * N + bot.cx] = 0
		out = {"x": A.cx, "z": A.z + A.h, "nx": 0, "nz": -1} if A == top else {"x": A.cx, "z": A.z - 1, "nx": 0, "nz": 1}
	return out


## problems with a layout, or "" if it is sound: the boss and every room but the secret reachable from the start
## (the secret reachable once its wall breaks), no rooms overlapping, the boss well away from the start
static func check(D: Dictionary) -> String:
	if D.is_empty(): return "no layout"
	var N: int = D.N; var map: PackedByteArray = D.map; var rooms: Array = D.rooms
	for i in rooms.size():
		for j in range(i + 1, rooms.size()):
			var a: Dictionary = rooms[i]; var b: Dictionary = rooms[j]
			if a.x < b.x + b.w + 1 and a.x + a.w + 1 > b.x and a.z < b.z + b.h + 1 and a.z + a.h + 1 > b.z: return "rooms %d and %d overlap" % [i, j]
	var seen := _flood(map, N, Vector2i(rooms[0].cx, rooms[0].cz))
	for r in rooms:
		if r.kind == "secret": continue
		if not seen.has(Vector2i(r.cx, r.cz)): return "room %d (%s) can't be reached" % [r.i, r.kind]
	if not D.secret.is_empty():
		var m2 := map.duplicate(); m2[int(D.secret.z) * N + int(D.secret.x)] = 0
		var s2 := _flood(m2, N, Vector2i(rooms[0].cx, rooms[0].cz))
		for r in rooms:
			if r.kind == "secret" and not s2.has(Vector2i(r.cx, r.cz)): return "the secret room can't be reached"
			if r.kind == "secret" and seen.has(Vector2i(r.cx, r.cz)): return "the secret room isn't hidden"
	var B: Dictionary = rooms[D.boss]
	if absi(B.cell[0] - rooms[0].cell[0]) + absi(B.cell[1] - rooms[0].cell[1]) < 2: return "the boss is next to the start"
	var e: Dictionary = D.exit
	if map[int(e.cz) * N + int(e.cx)] != 0: return "the way out is in rock"
	return ""


static func _flood(map: PackedByteArray, N: int, from: Vector2i) -> Dictionary:
	var seen := {from: true}; var q: Array = [from]
	while not q.is_empty():
		var c: Vector2i = q.pop_back()
		for d in DIRS:
			var n: Vector2i = c + d
			if n.x < 0 or n.y < 0 or n.x >= N or n.y >= N or seen.has(n) or map[n.y * N + n.x] != 0: continue
			seen[n] = true; q.append(n)
	return seen


## a fingerprint of a layout, for the determinism tests
static func fingerprint(D: Dictionary) -> int:
	return hash([D.get("N", 0), D.get("map", PackedByteArray()), D.get("rooms", []).map(func(r): return [r.x, r.z, r.w, r.h, r.kind]), D.get("links", [])])
