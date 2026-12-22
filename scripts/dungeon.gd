class_name Dungeon
extends Node3D
## One dungeon floor: the room-and-corridor layout (a straight port of genMap from the JS game)
## and its 3D build. Walls and floor tiles are each ONE MultiMesh, so a floor is a handful of draw calls.
## Collision is a tile grid, like the original: no physics bodies, so it costs almost nothing.

var N := 44
var WH := 2.6
var map := PackedByteArray()   # 1 = wall, 0 = open
var rooms: Array = []           # {x,z,w,h,cx,cz,big}
var stairs: Dictionary = {}
var seen := PackedByteArray()   # explored tiles, for the minimap
var doors: Array = []           # {x, z, axis, room, open, lock, mesh}
var door_at := {}               # cell index -> door
var wall_mm: MultiMesh
var wall_idx := {}              # cell index -> wall instance, so a wall can be broken open
var wall_own := {}              # cell index -> a wall drawn on its own (the secret's square block among modelled rock)
var trim_at := {}               # cell index -> [[MultiMesh, instance]]: ArchKit's skirting and cornice on that wall's faces
var floor_mat: Material
var sky_h := 60.0               # how high a shot may fly under an open sky
var open_top := false           # no roof (a gate's open-air or other-dimension landscape): shots fly as high as they like
var roofed := false             # build() drew a ceiling at WH (the third-person camera stays under it); towns built by hand have none


var thin := {}                  # cell (j * N + i) -> PackedFloat32Array of thin-wall boxes (cx, cz, hx, hz, cos, sin) (Interiors.stamp_grid)
var thin_rooms: Array = []      # rooms stamped on this grid: {box: PackedFloat32Array, ceil: float, id: String} (ceil_at)
static var NO_BOXES := PackedFloat32Array()   # (shared, never written to)


## is the whole tile (i, j) solid? (the grid's own walls; Wild overrides this with its tiles, your base and the chasms)
func tile_wall(i: int, j: int) -> bool:
	if i < 0 or j < 0 or i >= N or j >= N: return true
	if map[j * N + i] >= 1: return true   # 1 = wall, 2 = the Sleeper's pit
	# a locked door that has shut is a wall
	var d = door_at.get(j * N + i)
	return d != null and d.lock and d.open < 0.5


## the thin-wall boxes listed in tile (i, j) (walls thinner than a tile, furniture: scripts/interiors.gd)
func thin_at(i: int, j: int) -> PackedFloat32Array:
	if thin.is_empty() or i < 0 or j < 0 or i >= N or j >= N: return NO_BOXES
	return thin.get(j * N + i, NO_BOXES)


## are there any thin walls here at all? (keeps the old, cheaper paths where there are none)
func has_thin() -> bool:
	return not thin.is_empty()


## is the point (x, z) inside a wall: a solid tile, or a thin-wall box (padded a little)
func is_wall(x: float, z: float) -> bool:
	var i := floori(x); var j := floori(z)
	if tile_wall(i, j): return true
	var B := thin_at(i, j)
	return not B.is_empty() and Interiors.hit_point(B, x, z)


func wall_raw(x: int, z: int) -> bool:
	return x < 0 or z < 0 or x >= N or z >= N or map[z * N + x] >= 1


## does the straight line from a to b cross a wall? (shots: a fast one must not hop over a thin wall in one frame).
## With no thin walls about it is the old test of the end point alone.
func seg_wall(ax: float, az: float, bx: float, bz: float, step := 0.12) -> bool:
	if is_wall(bx, bz): return true
	if not has_thin(): return false
	var n := int(ceil(Vector2(bx - ax, bz - az).length() / step))
	for k in range(1, n):
		var t := float(k) / n
		if is_wall(ax + (bx - ax) * t, az + (bz - az) * t): return true
	return false


## how high the ceiling is over (x, z): the floor's own roof, or a stamped room's ceiling, or 99 (open sky)
func ceil_at(x: float, z: float) -> float:
	if roofed: return WH
	for R in thin_rooms:
		if Interiors.hit_point(R.box, x, z, 0.0): return float(R.ceil)
	return 99.0


## doors in every one-tile gap into a room (port of computeDoors)
func compute_doors() -> void:
	doors = []; door_at = {}
	var add := func(x: int, z: int, axis: String, R: Dictionary) -> void:
		var i := z * N + x
		if wall_raw(x, z) or door_at.has(i): return
		var d := {"x": x, "z": z, "axis": axis, "room": R, "open": 0.0, "lock": false, "mesh": null}
		door_at[i] = d; doors.append(d)
	for R in rooms:
		for x in range(R.x, R.x + R.w):
			for z in [R.z - 1, R.z + R.h]:
				if wall_raw(x - 1, z) and wall_raw(x + 1, z): add.call(x, z, "z", R)
		for z in range(R.z, R.z + R.h):
			for x in [R.x - 1, R.x + R.w]:
				if wall_raw(x, z - 1) and wall_raw(x, z + 1): add.call(x, z, "x", R)


## knock a wall out (the secret room's cracked wall)
func break_wall(x: int, z: int) -> void:
	var i := z * N + x
	map[i] = 0
	if wall_idx.has(i) and wall_mm:
		wall_mm.set_instance_transform(wall_idx[i], Transform3D(Basis().scaled(Vector3(0.001, 0.001, 0.001)), Vector3(x + 0.5, -10, z + 0.5)))
	if wall_own.has(i) and is_instance_valid(wall_own[i]): wall_own[i].queue_free()
	wall_own.erase(i)
	for t in trim_at.get(i, []): (t[0] as MultiMesh).set_instance_transform(t[1], Transform3D(Basis().scaled(Vector3(0.001, 0.001, 0.001)), Vector3(x + 0.5, -10, z + 0.5)))
	trim_at.erase(i)
	var pm := PlaneMesh.new(); pm.size = Vector2(1, 1)
	var f := MeshInstance3D.new(); f.mesh = pm; f.material_override = floor_mat; f.position = Vector3(x + 0.5, 0, z + 0.5)
	add_child(f)


## does a circle of radius r at (x,z) touch a wall? (port of collide()) Solid tiles first, then each thin-wall box
## listed in the tiles the circle covers
func collide(x: float, z: float, r: float) -> bool:
	for j in range(int(floor(z - r)), int(floor(z + r)) + 1):
		for i in range(int(floor(x - r)), int(floor(x + r)) + 1):
			if tile_wall(i, j):
				var nx: float = clamp(x, i, i + 1); var nz: float = clamp(z, j, j + 1)
				if (nx - x) * (nx - x) + (nz - z) * (nz - z) < r * r:
					return true
			else:
				var B := thin_at(i, j)
				if not B.is_empty() and Interiors.hit_circle(B, x, z, r): return true
	return false


## slide along walls: try x, then z (port of move()). A step that would touch a wall is cut to its largest free
## part (a short search), so a body slides right up to the wall: a wide body in a 1-tile corridor still lines up
## with a turn or a corridor mouth instead of stopping a step short of it. A step blocked by a corner it only
## grazes slips sideways round it (by no more than the step), so a body pressed into the corner of a corridor's
## mouth still gets in. Where there are thin walls, a step longer than Interiors.STEP_MAX (a dash) is split into
## equal parts, so nothing hops over a wall thinner than a tile.
func move(o: Object, dx: float, dz: float, r: float) -> void:
	var aq: bool = o.has_meta("aq") and has_method("in_water")   # water monsters never leave the water (Part 45)
	var n := 1
	if has_thin(): n = maxi(1, ceili(maxf(absf(dx), absf(dz)) / Interiors.STEP_MAX))
	for k in n:
		if dx != 0.0: _axis(o, dx / n, 0.0, r, aq)
		if dz != 0.0: _axis(o, 0.0, dz / n, r, aq)


func _axis(o: Object, dx: float, dz: float, r: float, aq: bool) -> void:
	var k := _part(o, dx, dz, r, aq)
	if k < 1.0:
		var s := absf(dx + dz)
		for f in [0.25, 0.5, 1.0]:
			for sg in [-1.0, 1.0]:
				var sx: float = 0.0 if dx != 0.0 else sg * s * f
				var sz: float = sg * s * f if dx != 0.0 else 0.0
				if _free(o, sx, sz, r, aq) and _free(o, sx + dx, sz + dz, r, aq):
					o.x += sx + dx; o.z += sz + dz
					return
	o.x += dx * k; o.z += dz * k


## how much (0..1) of a one-axis step is free
func _part(o: Object, dx: float, dz: float, r: float, aq: bool) -> float:
	if _free(o, dx, dz, r, aq): return 1.0
	var lo := 0.0; var hi := 1.0
	for i in 6:
		var mid := (lo + hi) * 0.5
		if _free(o, dx * mid, dz * mid, r, aq): lo = mid
		else: hi = mid
	return lo


## may o move by (dx, dz)? A water monster must also keep the water under it and 0.7 r ahead of it, the way it
## moves, so its nose never pokes onto the shore
func _free(o: Object, dx: float, dz: float, r: float, aq: bool) -> bool:
	var nx: float = o.x + dx; var nz: float = o.z + dz
	if collide(nx, nz, r): return false
	if aq:
		if not call("in_water", nx, nz): return false
		if not call("in_water", nx + signf(dx) * r * 0.7, nz + signf(dz) * r * 0.7): return false
	return true


## a body overlapping a wall (spawned in one, grown as an alpha, a door shut on it, come up from a burrow) moves
## to the nearest open spot: rings out to `reach` tiles, and never through a wall (line of sight from where it
## was, unless it stands inside a wall tile). Water bodies keep to water. Leaves it where it is if nothing is free.
## Reach and ring step default to enemy_models.json wall_fit free_reach / free_step.
func free_spot(o: Object, r: float, water := false, reach := -1.0, step := -1.0) -> bool:
	var F: Dictionary = EnemyLook.data().get("wall_fit", {})
	if reach < 0.0: reach = float(F.get("free_reach", 2.0))
	if step <= 0.0: step = float(F.get("free_step", 0.25))
	var wet: bool = water and has_method("in_water")
	if not collide(o.x, o.z, r) and (not wet or call("in_water", o.x, o.z)): return true
	var inside := is_wall(o.x, o.z)
	var k := 1
	while k * step <= reach + 0.001:
		var rr := k * step
		var a0 := float(k % 2) * PI / 12.0   # stagger the rings so they cover the gaps
		for i in 12:
			var a := a0 + float(i) * TAU / 12.0
			var nx: float = o.x + cos(a) * rr; var nz: float = o.z + sin(a) * rr
			if collide(nx, nz, r): continue
			if wet and not call("in_water", nx, nz): continue
			if not inside and not los(o.x, o.z, nx, nz): continue
			o.x = nx; o.z = nz
			if o.has_method("_place"): o.call("_place", 0.0)
			return true
		k += 1
	return false


## a body found overlapping a wall is eased back out in small steps (under a tile, so its model doesn't blink;
## wall_fit unstick_reach / unstick_step)
func unstick(o: Object, r: float) -> bool:
	if not collide(o.x, o.z, r): return false
	var F: Dictionary = EnemyLook.data().get("wall_fit", {})
	return free_spot(o, r, o.has_meta("aq"), float(F.get("unstick_reach", 1.0)), float(F.get("unstick_step", 0.1)))


## line of sight across the tile grid (port of los())
func los(ax: float, az: float, bx: float, bz: float) -> bool:
	var d := Vector2(bx - ax, bz - az).length()
	var n := int(ceil(d / 0.2))
	for i in range(1, n):
		var t := float(i) / n
		if is_wall(ax + (bx - ax) * t, az + (bz - az) * t): return false
	return true


func _gap(a: Dictionary, b: Dictionary) -> float:
	return max(0.0, abs(a.cx - b.cx) - (a.w + b.w) / 2.0) + max(0.0, abs(a.cz - b.cz) - (a.h + b.h) / 2.0)


func _carve(a: Dictionary, b: Dictionary) -> void:
	var x: int = a.cx; var z: int = a.cz
	if randf() < 0.5:
		while x != b.cx: map[z * N + x] = 0; x += signi(b.cx - x)
		while z != b.cz: map[z * N + x] = 0; z += signi(b.cz - z)
	else:
		while z != b.cz: map[z * N + x] = 0; z += signi(b.cz - z)
		while x != b.cx: map[z * N + x] = 0; x += signi(b.cx - x)
	map[z * N + x] = 0


## rooms, a big hall, a spanning tree of corridors plus a few loops. Returns the stairs room.
func gen_map() -> Dictionary:
	map.resize(N * N); map.fill(1); rooms = []
	var PA := 36 if N >= 44 else 26
	var PO := (N - PA) >> 1
	var big = null
	for t in 40:
		var w := 2 * (4 + randi() % 3); var h := 2 * (4 + randi() % 3)
		var x := PO + 1 + int(randf() * (PA - w - 2)); var z := PO + 1 + int(randf() * (PA - h - 2))
		if x + w < N - 1 and z + h < N - 1:
			big = {"x": x, "z": z, "w": w, "h": h, "cx": x + (w >> 1), "cz": z + (h >> 1), "big": true}
			break
	if big: rooms.append(big)
	for t in 220:
		if rooms.size() >= 9: break
		var w: int = int(6 + randf() * 5) if PA > 26 else int(4 + randf() * 4)
		var h: int = int(6 + randf() * 5) if PA > 26 else int(4 + randf() * 4)
		var x := PO + 1 + int(randf() * (PA - w - 2)); var z := PO + 1 + int(randf() * (PA - h - 2))
		var hit := false
		for r in rooms:
			if x < r.x + r.w + 1 and x + w + 1 > r.x and z < r.z + r.h + 1 and z + h + 1 > r.z: hit = true; break
		if hit: continue
		rooms.append({"x": x, "z": z, "w": w, "h": h, "cx": x + (w >> 1), "cz": z + (h >> 1), "big": false})
	if big and rooms.size() > 2:
		rooms.pop_front()
		rooms.insert(1 + randi() % (rooms.size() - 1), big)
	map.fill(1)
	for r in rooms:
		for j in range(r.z, r.z + r.h):
			for i in range(r.x, r.x + r.w): map[j * N + i] = 0
	# spanning tree: always link the nearest unlinked room
	var linked := {}
	var key := func(a, b) -> String:
		var ia := rooms.find(a); var ib := rooms.find(b)
		return "%d,%d" % [min(ia, ib), max(ia, ib)]
	var in_t: Array = [rooms[0]]; var out: Array = rooms.slice(1)
	while out.size() > 0:
		var bd := 1e9; var ba = null; var bi := 0
		for a in in_t:
			for i in out.size():
				var d := _gap(a, out[i])
				if d < bd: bd = d; ba = a; bi = i
		var b = out.pop_at(bi)
		_carve(ba, b); linked[key.call(ba, b)] = true; in_t.append(b)
	# a few extra loops
	for a in rooms:
		var near := rooms.filter(func(b): return b != a and not linked.has(key.call(a, b)))
		near.sort_custom(func(p, q): return _gap(a, p) < _gap(a, q))
		for b in near.slice(0, 1):
			if _gap(a, b) < 9 and randf() < 0.7:
				_carve(a, b); linked[key.call(a, b)] = true
	# stairs: the room farthest from the start that isn't the big hall
	var s: Dictionary = rooms[0]
	var far: Dictionary = rooms[1]
	for i in range(1, rooms.size()):
		if not rooms[i].big: far = rooms[i]; break
	for r in rooms:
		if not r.big and r != s and Vector2(r.cx - s.cx, r.cz - s.cz).length() > Vector2(far.cx - s.cx, far.cz - s.cz).length():
			far = r
	return far


func generate() -> void:
	roofed = false; thin = {}; thin_rooms = []
	N = 44
	while true:
		stairs = gen_map()
		if rooms.size() >= 6: break
	seen.resize(N * N); seen.fill(0)
	doors = []; door_at = {}


## a gate's dungeon (scripts/gate_gen.gd): take its finished layout as this floor
func load_layout(D: Dictionary) -> void:
	roofed = false; thin = {}; thin_rooms = []
	N = int(D.N); map = (D.map as PackedByteArray).duplicate(); rooms = D.rooms
	stairs = D.exit
	seen.resize(N * N); seen.fill(0)
	doors = []; door_at = {}


## a hand-made level: one open hall with the given walls (rush arenas, the Colossus hall)
func custom(n: int, open_rect: Rect2i, pillars: Array, st: Vector2i) -> void:
	roofed = false; thin = {}; thin_rooms = []   # a new level starts with no thin walls (Aldmoor stamps its own after this)
	N = n
	map.resize(N * N); map.fill(1)
	for j in range(open_rect.position.y, open_rect.end.y):
		for i in range(open_rect.position.x, open_rect.end.x): map[j * N + i] = 0
	for c in pillars: map[c.y * N + c.x] = 1
	var R := {"x": open_rect.position.x, "z": open_rect.position.y, "w": open_rect.size.x, "h": open_rect.size.y,
		"cx": open_rect.position.x + open_rect.size.x / 2, "cz": open_rect.position.y + open_rect.size.y / 2, "big": true}
	rooms = [R, R]
	stairs = {"cx": st.x, "cz": st.y, "x": st.x, "z": st.y, "w": 1, "h": 1, "big": false}
	seen.resize(N * N); seen.fill(1)
	doors = []; door_at = {}


## build the 3D floor: walls, floor, ceiling, stairs and torches, tinted by the biome
func build(biome: Dictionary) -> void:
	for c in get_children(): c.queue_free()
	var wall_cells: Array = []; var floor_cells: Array = []
	trim_at = {}
	for z in N:
		for x in N:
			if map[z * N + x] == 1:
				var touches := false
				for d in [[1, 0], [-1, 0], [0, 1], [0, -1], [1, 1], [-1, -1], [1, -1], [-1, 1]]:
					var a: int = x + d[0]; var b: int = z + d[1]
					if a >= 0 and b >= 0 and a < N and b < N and map[b * N + a] == 0: touches = true; break
				if touches: wall_cells.append(Vector2i(x, z))
			elif map[z * N + x] == 0 and (biome.get("no_stairs", false) or not (x == stairs.cx and z == stairs.cz)):
				floor_cells.append(Vector2i(x, z))

	var wmat: Material = biome.wall_mat if biome.has("wall_mat") else Art.surface("dwall", tint(Color(biome.wall)), 0.5)   # a gate theme brings its own
	open_top = bool(biome.get("no_ceil", false)); sky_h = float(biome.get("sky_h", 60.0))
	wall_mm = null; wall_idx = {}
	var plain: Vector2i = biome.get("plain_cell", Vector2i(-1, -1))   # the secret's cracked wall: a true square block, so the crack sits on its face
	if biome.get("no_walls", false):   # an island in the void: its edge is the wall (only the secret's block is drawn)
		wall_cells = [plain] if plain.x >= 0 else []
		if not wall_cells.is_empty():
			var pb := BoxMesh.new(); pb.size = Vector3(1, WH, 1)
			wall_mm = _multi(pb, wmat, wall_cells, WH / 2.0)
	elif biome.has("rock_face"):   # natural rock: one unbroken face round the open ground; only the secret's cracked wall is a block on its own
		RockFace.raise(self, biome)
		var under := PlaneMesh.new(); under.size = Vector2(1, 1)   # the ground runs on under the rock's foot
		_multi(under, biome.floor_mat, wall_cells.filter(func(c): return c != plain), 0.0)
		if plain.x >= 0:
			var sh := (cell_h(plain.x, plain.y, int(biome.get("seed", 0)), float(biome.wall_h[0]), float(biome.wall_h[1])) if open_top else WH) + 0.15
			var sb := BoxMesh.new(); sb.size = Vector3(1, sh, 1)
			var smi := MeshInstance3D.new(); smi.mesh = sb; smi.material_override = wmat
			smi.position = Vector3(plain.x + 0.5, sh / 2.0, plain.y + 0.5); add_child(smi)
			wall_own[plain.y * N + plain.x] = smi
	elif biome.has("wall_h"):   # the same in plain blocks (Potato): each its own height (the same every time, from the gate's seed)
		var hr: Array = biome.wall_h
		var ub := BoxMesh.new(); ub.size = Vector3.ONE
		wall_mm = _multi(ub, wmat, wall_cells, 0.0)
		for k in wall_cells.size():
			var h := cell_h(wall_cells[k].x, wall_cells[k].y, int(biome.get("seed", 0)), float(hr[0]), float(hr[1]))
			if wall_cells[k] == plain:
				wall_mm.set_instance_transform(k, Transform3D(Basis().scaled(Vector3(1, h, 1)), Vector3(plain.x + 0.5, h / 2.0, plain.y + 0.5)))
				continue
			# each block a little fat, turned and leaning, so the rock face isn't a ruled grid
			var j := hash(Vector3i(wall_cells[k].x, wall_cells[k].y, int(biome.get("seed", 0)) + 7))
			var j1 := float(j & 0xFF) / 255.0; var j2 := float((j >> 8) & 0xFF) / 255.0; var j3 := float((j >> 16) & 0xFF) / 255.0
			var bs := Basis.from_euler(Vector3((j1 - 0.5) * 0.14, (j2 - 0.5) * 0.5, (j3 - 0.5) * 0.14)).scaled(Vector3(1.12 + j3 * 0.2, h + 0.3, 1.12 + j1 * 0.2))
			wall_mm.set_instance_transform(k, Transform3D(bs, Vector3(wall_cells[k].x + 0.5, h / 2.0 - 0.1, wall_cells[k].y + 0.5)))
	else:
		var box := BoxMesh.new(); box.size = Vector3(1, WH, 1)
		wall_mm = _multi(box, wmat, wall_cells, WH / 2.0)
		trim_at = ArchKit.dungeon(self, wall_cells, biome.get("trim_mat", wmat), not bool(biome.get("no_ceil", false)), not biome.has("vault"))   # built walls get stonework (architecture pass)
	if wall_mm: for k in wall_cells.size(): wall_idx[wall_cells[k].y * N + wall_cells[k].x] = k

	var fmat: Material = biome.floor_mat if biome.has("floor_mat") else Art.surface("dfloor", tint(Color(biome.floor)), 0.5)
	if biome.has("floor_depth"):   # floating ground: each tile is the top of a deep block
		var fd := float(biome.floor_depth)
		var fb := BoxMesh.new(); fb.size = Vector3(1, fd, 1)
		_multi(fb, fmat, floor_cells, -fd / 2.0)
	else:
		var plane := PlaneMesh.new(); plane.size = Vector2(1, 1)
		_multi(plane, fmat, floor_cells, 0.0)
	floor_mat = fmat

	roofed = not open_top
	set_meta("rock_roof", null)   # (null takes it away)
	if biome.has("vault"): GateVault.raise(self, biome)   # a built gate: vaulted rooms, flat corridors
	elif biome.has("rock_face") and not open_top: RockFace.roof(self, biome)   # a cave: rough rock overhead
	elif not open_top:
		var cmat: Material = biome.ceil_mat if biome.has("ceil_mat") else Art.surface("dceil", tint(Color(biome.ceil)) * 0.8, 0.35)
		var cp := PlaneMesh.new(); cp.size = Vector2(N, N); cp.flip_faces = true
		var ce := MeshInstance3D.new(); ce.mesh = cp; ce.material_override = cmat
		ce.position = Vector3(N / 2.0, WH, N / 2.0); add_child(ce)

	if not biome.get("no_stairs", false): _build_stairs()   # a gate's way out is a portal, drawn by Gates
	if not biome.get("no_torches", false): _build_torches(wall_cells)
	# heavy wooden doors that slide up into the ceiling
	var dmat := Art.surface("door", Color.WHITE, 1.0 / WH)
	for d in doors:
		var dm := BoxMesh.new(); dm.size = Vector3(1, WH, 0.14) if d.axis == "z" else Vector3(0.14, WH, 1)
		var mi := MeshInstance3D.new(); mi.mesh = dm; mi.material_override = dmat
		mi.position = Vector3(d.x + 0.5, WH / 2.0, d.z + 0.5); add_child(mi); d.mesh = mi


## how tall the natural rock at a wall cell stands: rolling, with a little chatter, the same for the same seed
static func cell_h(x: int, z: int, s: int, lo: float, hi: float) -> float:
	var a := float(s % 97) * 0.37
	var roll := 0.5 + 0.5 * sin(x * 0.61 + a) * cos(z * 0.53 - a * 1.7)
	var chat := float(hash(Vector3i(x, z, s)) & 0xFFFF) / 65535.0
	return lerpf(lo, hi, clampf(roll * 0.65 + chat * 0.35, 0.0, 1.0))


## a place's colour, kept as a hue on the real stone (the surfaces carry their own light and dark)
static func tint(c: Color) -> Color:
	var m: float = max(0.05, max(c.r, max(c.g, c.b)))
	var t := Color(c.r / m, c.g / m, c.b / m) * 0.92
	t = t.lerp(Color(0.92, 0.92, 0.92), 0.45); t.a = 1.0
	return t


func _multi(mesh: Mesh, mat: Material, cells: Array, y: float) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = cells.size()
	for i in cells.size():
		mm.set_instance_transform(i, Transform3D(Basis(), Vector3(cells[i].x + 0.5, y, cells[i].y + 0.5)))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm; mi.material_override = mat
	add_child(mi)
	return mm


## a stone stairwell going down, lit from below
func _build_stairs() -> void:
	var sx: float = stairs.cx + 0.5; var sz: float = stairs.cz + 0.5
	var smat := Art.surface("dfloor", Color("#b8b0a4"), 0.8)
	for k in 4:
		var b := MeshInstance3D.new(); var bm := BoxMesh.new()
		bm.size = Vector3(1, 0.12, 0.25); b.mesh = bm; b.material_override = smat
		b.position = Vector3(sx, -0.1 - k * 0.22, sz - 0.375 + k * 0.25); add_child(b)
	var hole := MeshInstance3D.new(); var hm := BoxMesh.new(); hm.size = Vector3(1, 0.05, 1)
	var hmat := StandardMaterial3D.new(); hmat.albedo_color = Color.BLACK
	hole.mesh = hm; hole.material_override = hmat; hole.position = Vector3(sx, -0.95, sz); add_child(hole)
	var l := OmniLight3D.new(); l.light_color = Color("#7fb0ff"); l.light_energy = 1.6; l.omni_range = 3.5
	l.position = Vector3(sx, 0.3, sz); add_child(l)


## a torch's flame: the original's 16-frame flame, always facing you (game._flicker plays it)
static func flame(size := 0.34, ph := -1.0) -> Node3D:   # ph: where in its flicker it starts (else rolled on the global dice)
	var t: Texture2D = Art.tex("fx/flame")
	if t == null:
		var mi := MeshInstance3D.new(); var fm := SphereMesh.new(); fm.radius = size * 0.2; fm.height = size * 0.5; mi.mesh = fm
		var m := StandardMaterial3D.new(); m.albedo_color = Color("#ffb04a"); m.emission_enabled = true; m.emission = Color("#ff8a2a"); m.emission_energy_multiplier = 3.0
		mi.material_override = m; return mi
	var sp := Sprite3D.new(); sp.texture = t; sp.hframes = 4; sp.vframes = 4; sp.frame = randi() % 16 if ph < 0.0 else int(ph)
	sp.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y; sp.shaded = false; sp.double_sided = true
	sp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED; sp.transparent = true
	sp.pixel_size = size / 128.0; sp.modulate = Color(1.6, 1.3, 1.1)
	sp.set_meta("ph", randf() * 16.0 if ph < 0.0 else ph); sp.add_to_group("flame")
	return sp


## warm torches on real walls (never in doorways), one in each room, a few in long halls
func _build_torches(_wall_cells: Array) -> void:
	var tmat := StandardMaterial3D.new(); tmat.albedo_color = Color("#ffb04a")
	tmat.emission_enabled = true; tmat.emission = Color("#ff8a2a"); tmat.emission_energy_multiplier = 3.0
	var stick := StandardMaterial3D.new(); stick.albedo_color = Color("#3a2a1a")
	for r in rooms:
		var spots := [[r.x + (r.w >> 1), r.z - 1, 0, 1], [r.x + (r.w >> 1), r.z + r.h, 0, -1], [r.x - 1, r.z + (r.h >> 1), 1, 0], [r.x + r.w, r.z + (r.h >> 1), -1, 0]]
		spots.shuffle()
		var placed := 0
		for s in spots:
			if placed >= (2 if r.big else 1): break
			var wx: int = s[0]; var wz: int = s[1]
			if wx < 0 or wz < 0 or wx >= N or wz >= N or map[wz * N + wx] != 1: continue
			var px: float = wx + 0.5 + s[2] * 0.56; var pz: float = wz + 0.5 + s[3] * 0.56
			var st := MeshInstance3D.new(); var sm := BoxMesh.new(); sm.size = Vector3(0.06, 0.3, 0.06)
			st.mesh = sm; st.material_override = stick; st.position = Vector3(px, 1.45, pz); add_child(st)
			var fl := Dungeon.flame(); fl.position = Vector3(px, 1.72, pz); add_child(fl)
			var l := OmniLight3D.new(); l.light_color = Color("#ff9a4a"); l.light_energy = 1.4; l.omni_range = 6.0
			l.omni_attenuation = 1.4; l.position = Vector3(px + s[2] * 0.2, 1.7, pz + s[3] * 0.2)
			l.set_meta("flicker", randf() * 10.0)
			l.add_to_group("torch"); add_child(l)
			placed += 1


## remove this floor's walls, floor, torches and doors (when going up to town)
func clear_geometry() -> void:
	for c in get_children(): c.queue_free()
	doors = []; door_at = {}; wall_mm = null; wall_idx = {}; wall_own = {}; trim_at = {}


func random_cell(r: Dictionary, m: float = 0.6) -> Vector2:
	return Vector2(r.x + m + randf() * (r.w - 2 * m), r.z + m + randf() * (r.h - 2 * m))


func room_at(x: float, z: float):
	for r in rooms:
		if x >= r.x and x < r.x + r.w and z >= r.z and z < r.z + r.h: return r
	return null
