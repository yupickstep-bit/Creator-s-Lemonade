class_name RockFace
extends RefCounted
## The natural rock round a cave's or valley's open ground, as one unbroken face: the line between open tiles and rock is
## traced, softened a little, and raised into bands of cracked, stepped stone that lean back from you (a cave's lean in over
## you to meet its roof). It used to be a cliff model stood on every tile, which read as stacked boxes with seams.
## A cave also gets its rough roof here (roof).
## Looks only: the solid tiles, the secret's square block (Dungeon.wall_own) and where everything stands are unchanged.
## Numbers: data/gates/landscapes.json "rock". Potato keeps plain blocks (GateScape.biome).

const RUN := 72   # columns of rock to one mesh, so what is behind you isn't drawn


static func cfg() -> Dictionary: return GateScape.data().get("rock", {})


## how high the rock's edge is at a point: the wall tiles' own heights (Dungeon.cell_h), smoothed between them
static func top_at(x: float, z: float, s: int, lo: float, hi: float) -> float:
	var fx := x - 0.5; var fz := z - 0.5
	var ix := floori(fx); var iz := floori(fz)
	var a := lerpf(Dungeon.cell_h(ix, iz, s, lo, hi), Dungeon.cell_h(ix + 1, iz, s, lo, hi), fx - ix)
	var b := lerpf(Dungeon.cell_h(ix, iz + 1, s, lo, hi), Dungeon.cell_h(ix + 1, iz + 1, s, lo, hi), fx - ix)
	return lerpf(a, b, fz - iz)


## the closed lines round the open ground: each a run of [corner, way into the rock, open tile], the open side kept on one hand
static func loops(map: PackedByteArray, N: int, also := Vector2i(-1, -1)) -> Array:
	var open := func(c: Vector2i) -> bool: return c.x >= 0 and c.y >= 0 and c.x < N and c.y < N and (map[c.y * N + c.x] == 0 or c == also)
	var from := {}   # a corner (in half tiles) -> the edges that start there
	for z in N:
		for x in N:
			var c := Vector2i(x, z)
			if not open.call(c): continue
			for d: Vector2i in GateGen.DIRS:
				if open.call(c + d): continue
				var t := Vector2i(-d.y, d.x)
				var a: Vector2i = c * 2 + Vector2i.ONE + d - t
				if not from.has(a): from[a] = []
				from[a].append([a, d, c])
	var out: Array = []
	while not from.is_empty():
		var e: Array = from.values()[0][0]
		var line: Array = []
		while true:
			var L: Array = from.get(e[0], [])
			L.erase(e)
			if L.is_empty(): from.erase(e[0])
			line.append(e)
			var d: Vector2i = e[1]
			var nx: Array = from.get(e[0] + Vector2i(-d.y, d.x) * 2, [])
			if nx.is_empty(): break
			e = nx[0]
			for o in nx: if o[2] == line.back()[2]: e = o   # where two open tiles touch by a corner, keep to your own side
		out.append(line)
	return out


## raise the rock round dun's open tiles. B: Dungeon.build's biome (wall_h, wall_mat, floor_mat, seed, plain_cell, no_ceil)
static func raise(dun, B: Dictionary) -> void:
	var M: Dictionary = B.made.rock if B.has("made") else make(dun, B)   # worked out beforehand (Gates.get_ready)
	var wall: Material = B.wall_mat; var turf: Material = B.floor_mat
	if wall is StandardMaterial3D:   # the cracks and the undersides are darker: painted in the vertices
		wall = wall.duplicate(); (wall as StandardMaterial3D).vertex_color_use_as_albedo = true
	for A: Array in M.face: _put(dun, A, wall, "rock_face")
	if M.hill.is_empty(): return
	if turf is StandardMaterial3D:   # no sheen: a slope between you and the sun would glare white
		turf = turf.duplicate(); (turf as StandardMaterial3D).metallic_specular = 0.05
	_put(dun, M.hill, turf, "rock_hill")


static func _put(dun, A: Array, mat: Material, group: String) -> void:
	var am := ArrayMesh.new(); am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, A); am.surface_set_material(0, mat)
	var mi := MeshInstance3D.new(); mi.mesh = am; mi.add_to_group(group); dun.add_child(mi)


## the shapes alone (0.3 s of arithmetic in a big gate): {face: [mesh arrays], hill: mesh arrays}. Safe on a worker thread:
## dun is only read for N, WH and map
static func make(dun, B: Dictionary) -> Dictionary:
	var C := cfg()
	var face: Array = []
	var N: int = dun.N
	var per: int = int(B.rock_face)            # columns a metre
	var sky: bool = B.get("no_ceil", false)
	var s := int(B.get("seed", 0))
	var lo := float(B.wall_h[0]); var hi := float(B.wall_h[1])
	var plain: Vector2i = B.get("plain_cell", Vector2i(-1, -1))
	var shift := float(C.get("round", 0.2)); var lean := float(C.get("lean", 0.35)) if sky else 0.08
	var over := 0.0 if sky else float(C.get("overhang", 0.32))
	var step := float(C.get("ledge", 0.16)); var chunk := float(C.get("block", 0.16)); var fine := float(C.get("fine", 0.05))
	var bands: Array = C.get("bands", [0.0, 0.3, 0.56, 0.8, 1.0])
	var cell := FastNoiseLite.new(); cell.seed = s % 100003; cell.noise_type = FastNoiseLite.TYPE_CELLULAR
	cell.cellular_return_type = FastNoiseLite.RETURN_CELL_VALUE; cell.frequency = 1.0; cell.fractal_type = FastNoiseLite.FRACTAL_NONE
	var soft := FastNoiseLite.new(); soft.seed = s % 100003 + 1; soft.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH; soft.frequency = 1.0
	soft.fractal_type = FastNoiseLite.FRACTAL_NONE
	# the rows, foot to brow: [share of the height, band, part of the band]
	var rows: Array = [[0.0, 0, 0.0]]
	for b in bands.size() - 1:
		for f in ([0.04, 0.5, 0.97] if per > 2 else [0.05, 0.96]): rows.append([lerpf(float(bands[b]), float(bands[b + 1]), f), b, f])
	var R := rows.size()
	var brow := {}   # [open tile, way into the rock] -> the brow's points along that tile edge
	for line: Array in loops(dun.map, N, plain):
		# columns along the line
		var P := PackedVector2Array(); var Q := PackedVector2Array(); var pin := PackedFloat32Array()
		var L := line.size()
		for i in L:
			var a := Vector2(line[i][0]) * 0.5; var d := Vector2(line[i][1]); var t := Vector2(-d.y, d.x)
			for k in per:
				var q := a + t * (float(k) / per)
				P.append(q)
				var near := maxf(absf(q.x - plain.x - 0.5), absf(q.y - plain.y - 0.5)) - 0.5   # the secret's block stands flush in its gap
				pin.append(clampf(near / 0.5, 0.0, 1.0) if plain.x >= 0 else 1.0)
		var n := P.size()
		if n < 4 * per: continue
		Q = P.duplicate()
		for it in per * 2:   # soften the square corners
			var W := Q.duplicate()
			for i in n: W[i] = (Q[posmod(i - 1, n)] + Q[i] * 2.0 + Q[(i + 1) % n]) * 0.25
			Q = W
		var into := PackedVector2Array(); var room := PackedFloat32Array(); var H := PackedFloat32Array()
		for i in n: Q[i] = P[i] + (Q[i] - P[i]).limit_length(shift) * pin[i]
		for i in n:
			var t := (Q[(i + 1) % n] - Q[posmod(i - 1, n)]).normalized()
			var d := Vector2(t.y, -t.x)
			into.append(d)
			var th := 0.6   # how thick the rock is here: its two sides must not pass through each other
			while th < 1.2:
				var c := P[i] + d * th
				if dun.map[clampi(floori(c.y), 0, N - 1) * N + clampi(floori(c.x), 0, N - 1)] == 0: break
				th += 0.3
			room.append(th * 0.5)
			var m := Q[i] + d * 0.5
			H.append(top_at(m.x, m.y, s, lo, hi) if sky else float(dun.WH) + 0.12)
		# every vertex, column by column
		var V := PackedVector3Array(); var K := PackedColorArray()
		V.resize(n * R); K.resize(n * R)
		var w0 := lean + step * 1.5
		for i in n:
			var q := Q[i]; var d := into[i]; var w := pin[i]; var h := H[i]
			var tilt := soft.get_noise_2d(q.x * 0.11, q.y * 0.11) * 0.1        # the bands dip and rise along the face
			var bulk := (soft.get_noise_2d(q.x * 0.3 + 40.0, q.y * 0.3) * 0.5 + 0.5) * 0.12
			var cleft := pow(1.0 - absf(soft.get_noise_2d(q.x * 0.55, q.y * 0.55 + 90.0)), 14.0)   # a deep crack here and there, foot to brow
			var set_back := 0.0; var band := 0; var dep := 0.0
			for r in R:
				var j := i * R + r
				var S: Array = rows[r]
				if int(S[1]) != band:   # a ledge: this band stands back from the one under it, by more in some places than others
					band = S[1]; set_back += step * clampf(soft.get_noise_2d(q.x * 0.35 + band * 17.0, q.y * 0.35) + 0.45, 0.0, 1.0)
				var v: float = S[0]
				var y := h * clampf(v + tilt * sin(v * PI), 0.0, 1.0)
				var blk := cell.get_noise_3d(q.x * 0.75, y * 1.1 + band * 3.0, q.y * 0.75) * 0.5 + 0.5
				var fn := soft.get_noise_3d(q.x * 1.7, y * 1.7, q.y * 1.7)
				dep = bulk + set_back + lean * v * v + chunk * blk + fine * (fn + 1.0) + 0.3 * cleft - over * smoothstep(0.45, 1.0, v)
				dep += (0.03 if S[2] < 0.3 else (-0.03 if S[2] > 0.9 else 0.0))   # each band's lip hangs a little over its foot
				dep *= w; var most := maxf(0.02, room[i] - 0.05)
				if dep > 0.0: dep = most * (1.0 - exp(-dep / most))   # it eases off towards the most it may stand back, so ledges never line up flat
				V[j] = Vector3(q.x + d.x * dep, y if r > 0 else -0.08, q.y + d.y * dep)   # its foot is in the ground, which runs on under it
				var lit := lerpf(0.62, 1.0, smoothstep(0.0, 0.7, y)) * (1.0 - 0.55 * cleft) * (0.86 + 0.14 * fn) * (0.72 if S[2] < 0.3 and band > 0 else 1.0) * lerpf(1.0, 0.86, blk)
				K[j] = Color(lit, lit, lit)
		# normals from the grid, then the meshes
		var G := PackedVector3Array(); G.resize(n * R)
		for i in n:
			var i0 := posmod(i - 1, n) * R; var i1 := ((i + 1) % n) * R; var ii := i * R
			for r in R:
				var g := (V[i1 + r] - V[i0 + r]).cross(V[ii + mini(r + 1, R - 1)] - V[ii + maxi(r - 1, 0)])
				G[ii + r] = g.normalized() if g.length_squared() > 1e-9 else Vector3.UP
		var i := 0
		while i < n:
			var m := mini(RUN, n - i)
			face.append(_strip(V, G, K, n, R, i, m))
			i += m
		for e in L:
			var T: Array = []
			for k in per + 1: T.append(V[((e * per + k) % n) * R + R - 1])
			brow[[line[e][2], line[e][1]]] = T
	return {"face": face, "hill": _hill(dun, brow, plain, s, lo, hi, float(C.get("rise", 1.3))) if sky else []}


## the rock over a cave: a sheet over the open tiles and a tile beyond, level where it meets the walls' brows and climbing in
## broken, cracked blocks over the open ground. It never hangs lower than Dungeon.WH, the old flat roof (shots, the camera
## and your eye at the top of a jump go by it). Its heights are kept for what hangs from it (roof_at)
static func roof(dun, B: Dictionary) -> void:
	var M: Dictionary = B.made.roof if B.has("made") else make_roof(dun, B)
	dun.set_meta("rock_roof", M.at)
	var mat: Material = B.ceil_mat
	if mat is StandardMaterial3D: mat = mat.duplicate(); (mat as StandardMaterial3D).vertex_color_use_as_albedo = true
	for A: Array in M.parts: _put(dun, A, mat, "rock_roof")


## its shape alone, as make: {at: what roof_at reads, parts: [mesh arrays]}
static func make_roof(dun, B: Dictionary) -> Dictionary:
	var C := cfg()
	var N: int = dun.N; var per := clampi(int(B.rock_face) - 1, 1, 3); var s := int(B.get("seed", 0)); var low := float(dun.WH)
	var rise := float(C.get("roof_rise", 0.9)); var chunk := float(C.get("roof_block", 0.3)); var fine := float(C.get("fine", 0.05))
	var cell := FastNoiseLite.new(); cell.seed = s % 100003 + 2; cell.noise_type = FastNoiseLite.TYPE_CELLULAR
	cell.cellular_return_type = FastNoiseLite.RETURN_CELL_VALUE; cell.frequency = 1.0; cell.fractal_type = FastNoiseLite.FRACTAL_NONE
	var soft := FastNoiseLite.new(); soft.seed = s % 100003 + 3; soft.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH; soft.frequency = 1.0
	soft.fractal_type = FastNoiseLite.FRACTAL_NONE
	# how open the ground is round each tile corner, 0..1 (its own four tiles, then its neighbours')
	var M := N + 1
	var raw := PackedFloat32Array(); raw.resize(M * M)
	for z in N:
		for x in N:
			if dun.map[z * N + x] != 0: continue
			for k in [z * M + x, z * M + x + 1, (z + 1) * M + x, (z + 1) * M + x + 1]: raw[k] += 0.25
	var E := PackedFloat32Array(); E.resize(M * M)
	for z in range(1, N):
		for x in range(1, N):
			var i := z * M + x
			E[i] = raw[i] * 0.4 + (raw[i - 1] + raw[i + 1] + raw[i - M] + raw[i + M]) * 0.15
	var W := N * per + 1
	var H := PackedFloat32Array(); H.resize(W * W); H.fill(low)
	var K := PackedFloat32Array(); K.resize(W * W); K.fill(-1.0)   # light and dark; -1: no rock wanted here
	for z in N:
		for x in N:
			var any := false
			for dz in [-1, 0, 1]:
				for dx in [-1, 0, 1]:
					var a: int = x + dx; var b: int = z + dz
					if a >= 0 and b >= 0 and a < N and b < N and dun.map[b * N + a] == 0: any = true
			if not any: continue
			var i := z * M + x
			for jz in per + 1:
				for jx in per + 1:
					var at := (z * per + jz) * W + x * per + jx
					if K[at] >= 0.0: continue
					var u := float(jx) / per; var v := float(jz) / per; var px := x + u; var pz := z + v
					var f := smoothstep(0.5, 1.0, lerpf(lerpf(E[i], E[i + 1], u), lerpf(E[i + M], E[i + M + 1], u), v))
					var fn := soft.get_noise_2d(px * 1.3, pz * 1.3)
					var blk := cell.get_noise_2d(px * 0.7 + fn * 0.12, pz * 0.7) * 0.5 + 0.5
					var cleft := pow(1.0 - absf(soft.get_noise_2d(px * 0.3 + 30.0, pz * 0.3)), 12.0)
					H[at] = low + maxf(0.0, fine * (fn + 1.0) + f * (rise * (0.45 + 0.55 * soft.get_noise_2d(px * 0.14 + 70.0, pz * 0.14)) + chunk * blk + 0.35 * cleft))
					K[at] = lerpf(1.0, 0.8, blk * f) * (1.0 - 0.6 * cleft * f) * (0.86 + 0.14 * fn)
	var parts: Array = []
	const PART := 16   # tiles to one mesh, so what is behind you isn't drawn
	for cz in range(0, N, PART):
		for cx in range(0, N, PART):
			var V := PackedVector3Array(); var G := PackedVector3Array(); var Q := PackedColorArray(); var idx := PackedInt32Array(); var num := {}
			for z in range(cz * per, mini(N, cz + PART) * per):
				for x in range(cx * per, mini(N, cx + PART) * per):
					var c := [z * W + x, z * W + x + 1, (z + 1) * W + x + 1, (z + 1) * W + x]
					if c.any(func(k: int) -> bool: return K[k] < 0.0): continue
					for k: int in c:
						if num.has(k): continue
						num[k] = V.size()
						var gx := k % W; var gz := k / W
						V.append(Vector3(float(gx) / per, H[k], float(gz) / per)); Q.append(Color(K[k], K[k], K[k]))
						G.append(Vector3((H[gz * W + mini(gx + 1, W - 1)] - H[gz * W + maxi(gx - 1, 0)]) * per * 0.5, -1.0, (H[mini(gz + 1, W - 1) * W + gx] - H[maxi(gz - 1, 0) * W + gx]) * per * 0.5).normalized())
					idx.append_array(PackedInt32Array([num[c[0]], num[c[2]], num[c[1]], num[c[0]], num[c[3]], num[c[2]]]))
			if idx.is_empty(): continue
			var A: Array = []; A.resize(Mesh.ARRAY_MAX)
			A[Mesh.ARRAY_VERTEX] = V; A[Mesh.ARRAY_NORMAL] = G; A[Mesh.ARRAY_COLOR] = Q; A[Mesh.ARRAY_INDEX] = idx
			parts.append(A)
	return {"at": [H, W, per], "parts": parts}


## how high the rock overhead is at a point (the flat roof where there is none)
static func roof_at(dun, x: float, z: float) -> float:
	if not dun.has_meta("rock_roof"): return float(dun.WH)
	var R: Array = dun.get_meta("rock_roof"); var W: int = R[1]; var per: int = R[2]
	return R[0][clampi(roundi(z * per), 0, W - 1) * W + clampi(roundi(x * per), 0, W - 1)]


## the hill over the brow: every rock tile near open ground is a fan round its middle, its open sides taken from the brow
## itself, so the turf and the face share an edge. It climbs as it goes back
static func _hill(dun, brow: Dictionary, plain: Vector2i, s: int, lo: float, hi: float, rise: float) -> Array:
	var N: int = dun.N
	var far := {}   # rock tile -> how many tiles from open ground (1..3); a tile off the map counts too
	var edge: Array = []
	for z in N:
		for x in N:
			if dun.map[z * N + x] == 0 or Vector2i(x, z) == plain: far[Vector2i(x, z)] = 0; edge.append(Vector2i(x, z))
	for ring in [1, 2, 3]:
		var next: Array = []
		for c: Vector2i in edge:
			for dz in [-1, 0, 1]:
				for dx in [-1, 0, 1]:
					var o := c + Vector2i(dx, dz)
					if not far.has(o): far[o] = ring; next.append(o)
		edge = next
	var up := func(c: Vector2i) -> float: return rise * [0.0, 0.12, 0.65, 1.0][far.get(c, 3)] * (0.85 + 0.3 * ArchKit.h01(c.x, c.y, s))
	var corner := func(x: int, z: int) -> Vector3:   # where four tiles meet, off the brow
		var u := 0.0
		for o in [Vector2i(x, z), Vector2i(x - 1, z), Vector2i(x, z - 1), Vector2i(x - 1, z - 1)]: u += up.call(o) * 0.25
		return Vector3(x, top_at(x, z, s, lo, hi) + u, z)
	var at := {}   # a corner on the brow -> where the brow really is
	for k in brow:
		var c: Vector2i = k[0]; var d: Vector2i = k[1]; var t := Vector2i(-d.y, d.x)
		var a := Vector2i(c * 2 + Vector2i.ONE + d - t) / 2; var T: Array = brow[k]
		at[a] = T[0]; at[a + t] = T.back()
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for c: Vector2i in far:
		if far[c] == 0: continue
		var ring: Array = []; var mid := Vector3.ZERO
		for d: Vector2i in [Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1)]:   # round the tile in order
			var t := Vector2i(-d.y, d.x)
			var T: Array = brow.get([c + d, -d], []).duplicate()   # the open tile beyond sees this rock the other way about, so its points run backwards
			if T.is_empty():
				var a := Vector2i(c * 2 + Vector2i.ONE + d - t) / 2
				T = [at[a + t] if at.has(a + t) else corner.call(a.x + t.x, a.y + t.y), at[a] if at.has(a) else corner.call(a.x, a.y)]
			T.reverse(); ring.append_array(T); mid += (T[0] + T.back()) * 0.125
		mid.y = top_at(c.x + 0.5, c.y + 0.5, s, lo, hi) + up.call(c)
		for i in ring.size():   # right round, corners too: where two open tiles only touch by a corner their brows don't meet
			var p: Vector3 = ring[i]; var q: Vector3 = ring[(i + 1) % ring.size()]
			if p.is_equal_approx(q): continue
			st.add_vertex(mid); st.add_vertex(p); st.add_vertex(q)
	st.generate_normals(); st.index()
	return st.commit_to_arrays()


## m columns of the face from column i0, as mesh arrays
static func _strip(V: PackedVector3Array, G: PackedVector3Array, K: PackedColorArray, n: int, R: int, i0: int, m: int) -> Array:
	var v := PackedVector3Array(); var g := PackedVector3Array(); var k := PackedColorArray()
	for c in m + 1:
		var a := ((i0 + c) % n) * R
		v.append_array(V.slice(a, a + R)); g.append_array(G.slice(a, a + R)); k.append_array(K.slice(a, a + R))
	var idx := PackedInt32Array()
	for c in m:
		for r in R - 1:
			var a := c * R + r; var b := a + R
			idx.append_array(PackedInt32Array([a, a + 1, b, a + 1, b + 1, b]))
	var A: Array = []; A.resize(Mesh.ARRAY_MAX)
	A[Mesh.ARRAY_VERTEX] = v; A[Mesh.ARRAY_NORMAL] = g; A[Mesh.ARRAY_COLOR] = k; A[Mesh.ARRAY_INDEX] = idx
	return A
