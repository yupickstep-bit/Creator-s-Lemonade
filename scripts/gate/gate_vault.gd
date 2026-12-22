class_name GateVault
extends RefCounted
## What is over your head in a built gate: every room's own vault, sprung from the cornice and rising above it (so nothing
## hangs lower than the old flat ceiling did), with ribs, corbels and a boss stone at each crown; the foundry has iron
## girders under a raised roof instead. Corridors keep the flat ceiling at Dungeon.WH. Looks only: shots, doors and
## collision still go by WH. Which theme gets what, and every number: data/gates/layout.json "vaults". Potato keeps the flat
## ceiling everywhere (Gates.enter).


static func raise(dun, B: Dictionary) -> void:
	var V: Dictionary = B.vault
	var M: Dictionary = B.made.vault if B.has("made") else make(dun, V)   # worked out beforehand (Gates.get_ready)
	var wmat: Material = B.wall_mat; var cmat: Material = B.ceil_mat
	var web: Material = wmat if str(V.get("web", "")) == "wall" else cmat
	var rib: Material = wmat
	if V.has("rib_set"):
		var pm := Art.pack_material(str(V.rib_set), Color(str(V.get("rib_tint", "#ffffff"))))
		if pm != null: rib = pm
	var pl := PlaneMesh.new(); pl.size = Vector2(1, 1); pl.flip_faces = true
	dun._multi(pl, cmat, M.flat, dun.WH)
	M.webs.add(dun, web); M.ribs.add(dun, rib); M.walls.add(dun, wmat)
	ArchKit.multi(dun, ArchKit.box_mesh(Vector3.ONE), M.blocks, rib)
	var bm := CylinderMesh.new(); bm.top_radius = 0.2; bm.bottom_radius = 0.13; bm.height = 0.16; bm.radial_segments = 10
	ArchKit.multi(dun, bm, M.bosses, rib)


## the shapes alone (0.4 s of arithmetic in a big gate). Safe on a worker thread: dun is only read for N, WH, map and rooms
static func make(dun, V: Dictionary) -> Dictionary:
	var N: int = dun.N; var WH: float = dun.WH
	var over := {}   # the tiles a room's own roof covers
	var webs := _Part.new(); var ribs := _Part.new(); var walls := _Part.new()
	var blocks: Array = []; var bosses: Array = []
	for r in dun.rooms:
		var cells: Array = []; var ok := int(r.w) >= 3 and int(r.h) >= 3
		for z in range(int(r.z), int(r.z) + int(r.h)):
			for x in range(int(r.x), int(r.x) + int(r.w)):
				if over.has(z * N + x): ok = false
				cells.append(Vector2i(x, z))
		if not ok: continue
		for c: Vector2i in cells: over[c.y * N + c.x] = true
		_room(dun, r, V, webs, ribs, walls, blocks, bosses)
		for c: Vector2i in cells:   # a pillar goes on up into the vault
			if dun.map[c.y * N + c.x] == 1: _box(walls, Vector3(c.x + 0.5, WH + float(V.rise) / 2.0, c.y + 0.5), Vector3(1, float(V.rise) + 0.1, 1))
	var flat: Array = []
	for z in N:
		for x in N:
			if dun.map[z * N + x] == 0 and not over.has(z * N + x): flat.append(Vector2i(x, z))
	return {"flat": flat, "webs": webs, "ribs": ribs, "walls": walls, "blocks": blocks, "bosses": bosses}


## an arch's height 0..1 at t (-1..1 across it); k > 0 brings it to a point
static func arc(t: float, k: float) -> float:
	var a := clampf(absf(t), 0.0, 1.0) + k
	return sqrt(maxf(0.0, (1.0 + k) * (1.0 + k) - a * a) / ((1.0 + k) * (1.0 + k) - k * k))


static func _room(dun, r: Dictionary, V: Dictionary, webs: _Part, ribs: _Part, walls: _Part, blocks: Array, bosses: Array) -> void:
	var WH: float = dun.WH; var N: int = dun.N
	var kind := str(V.get("kind", "groin"))
	var turn: bool = r.w > r.h                      # the arches span the short side
	var S := float(r.h if turn else r.w); var T := float(r.w if turn else r.h)
	var n := maxi(1, roundi(T / float(V.get("bay", 3.4)))); var b := T / n
	var rise := float(V.get("rise", 1.0)) * clampf(S / 6.0, 0.75, 1.25); var k := float(V.get("point", 0.0))
	var at := func(u: float, y: float, s: float) -> Vector3: return Vector3(r.x + s, y, r.z + u) if turn else Vector3(r.x + u, y, r.z + s)
	var high := func(u: float, s: float) -> float:
		if kind == "beams": return WH + rise
		var a := arc(u / S * 2.0 - 1.0, k)
		if kind == "groin": a = maxf(a, arc(fposmod(s, b) / b * 2.0 - 1.0, k))
		return WH + rise * a
	# the webs between the ribs
	var fine := ArchKit.quality() != "light"
	var nu := (16 if fine else 10) if kind != "beams" else 1; var ns := (8 if fine else 6) * n if kind == "groin" else (n if kind == "barrel" else 1)
	var ease := func(i: int, m: int) -> float: return (1.0 - cos(PI * i / m)) / 2.0   # closer together where the arch is steep
	var pu := func(i: int) -> float: return S * ease.call(i, nu)
	var ps := func(j: int) -> float: return T * j / ns if kind != "groin" else b * (j / (ns / n) + ease.call(j % (ns / n), ns / n))
	for i in nu:
		for j in ns:
			var q: Array = []; var nn: Array = []
			var mu: float = (pu.call(i) + pu.call(i + 1)) / 2.0; var ms: float = (ps.call(j) + ps.call(j + 1)) / 2.0
			for c in [[i, j], [i + 1, j], [i + 1, j + 1], [i, j + 1]]:
				var u: float = pu.call(c[0]); var s: float = ps.call(c[1])
				q.append(at.call(u, high.call(u, s), s))
				var gu := lerpf(u, mu, 0.2); var gs := lerpf(s, ms, 0.2)   # read just inside the quad, so the creases stay sharp
				var du: float = (high.call(gu + 0.02, gs) - high.call(gu - 0.02, gs)) / 0.04; var ds: float = (high.call(gu, gs + 0.02) - high.call(gu, gs - 0.02)) / 0.04
				nn.append((at.call(du, -1.0, ds) - at.call(0.0, 0.0, 0.0)).normalized())
			webs.quad(q[0], q[1], q[2], q[3], Vector3.DOWN, nn)
	# the walls carried up to meet it
	for side in 4:
		var face: Vector3 = (at.call(1.0, 0.0, 0.0) if side < 2 else at.call(0.0, 0.0, 1.0)) - at.call(0.0, 0.0, 0.0)
		if side % 2 == 1: face = -face
		var m := ns if side < 2 else nu
		for i in m:
			var a: float = ps.call(i) if side < 2 else pu.call(i); var c: float = ps.call(i + 1) if side < 2 else pu.call(i + 1)
			var u0 := 0.0 if side == 0 else (S if side == 1 else a); var u1 := u0 if side < 2 else c
			var s0 := a if side < 2 else (0.0 if side == 2 else T); var s1 := c if side < 2 else s0
			var y0: float = high.call(u0, s0); var y1: float = high.call(u1, s1)
			if maxf(y0, y1) < WH + 0.01: continue
			walls.quad(at.call(u0, WH - 0.01, s0), at.call(u1, WH - 0.01, s1), at.call(u1, y1, s1), at.call(u0, y0, s0), face)
	var w := float(V.rib[0]); var d := float(V.rib[1])
	if kind == "beams":   # iron girders across, two rails along
		for j in n + 1:
			var s := clampf(T * j / n, w * 0.5, T - w * 0.5)
			for e in [[w, 0.05, WH + 0.025], [w * 0.35, d, WH + d * 0.5], [w, 0.05, WH + d]]:
				blocks.append(Transform3D(Basis().scaled((Vector3(e[0], e[1], S) if turn else Vector3(S, e[1], e[0]))), at.call(S / 2.0, e[2], s)))
		for f in [0.3, 0.7]:
			blocks.append(Transform3D(Basis().scaled((Vector3(T, 0.12, w * 0.7) if turn else Vector3(w * 0.7, 0.12, T))), at.call(S * f, WH + d + 0.08, T / 2.0)))
		return
	var steps := 14 if fine else 8
	for j in n + 1:   # an arch across at every bay
		var s := clampf(b * j, w * 0.4, T - w * 0.4)
		var L: Array = []
		for i in steps + 1:
			var u := S * i / steps; L.append(at.call(u, WH + rise * arc(u / S * 2.0 - 1.0, k), s))
		ribs.strip(L, w, d)
		for e in [[0.0, 1], [S, -1]]:   # a corbel under each foot, where a wall stands to carry it
			var c: Vector3 = at.call(float(e[0]) - 0.5 * e[1], 0.0, clampf(b * j, 0.2, T - 0.2))
			if dun.map[clampi(floori(c.z), 0, N - 1) * N + clampi(floori(c.x), 0, N - 1)] != 1: continue
			for h in [[0.34, 0.14, 0.07], [0.22, 0.16, 0.22]]:
				blocks.append(Transform3D(Basis().scaled(Vector3(w + h[0] * 0.4, h[1], w + h[0] * 0.4)), at.call(float(e[0]) + e[1] * h[0] * 0.4, WH - h[2], s)))
	if kind != "groin": return
	for j in n:
		for f in [0, 1]:   # the cross ribs, corner to corner
			var L: Array = []
			for i in steps + 1:
				var t := float(i) / steps; L.append(at.call(S * t, WH + rise * arc(t * 2.0 - 1.0, k), b * (j + (t if f == 0 else 1.0 - t))))
			ribs.strip(L, w * 0.8, d * 0.85)
		for u in [w * 0.35, S - w * 0.35]:   # and an arch along each side wall
			var L: Array = []
			for i in steps / 2 + 1:
				var t := float(i) / (steps / 2); L.append(at.call(u, WH + rise * arc(t * 2.0 - 1.0, k), b * (j + t)))
			ribs.strip(L, w * 0.7, d * 0.7)
		bosses.append(Transform3D(Basis(), at.call(S / 2.0, WH + rise - d * 0.85, b * (j + 0.5))))


static func _box(P: _Part, c: Vector3, z: Vector3) -> void:
	for a: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.FORWARD, Vector3.BACK]:
		var t := a.cross(Vector3.UP); var m := c + a * (z / 2.0)
		var h := Vector3(0, z.y / 2.0, 0); var s := t * (z / 2.0)
		P.quad(m - s - h, m + s - h, m + s + h, m - s + h, a)


## triangles gathered for one material
class _Part:
	var v := PackedVector3Array()
	var n := PackedVector3Array()

	## a four-sided face seen from the side `face` points to; nn: its corners' own normals (a curved surface)
	func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, face: Vector3, nn: Array = []) -> void:
		var m := (c - a).cross(d - b)
		if m.length_squared() < 1e-10: return
		m = m.normalized()
		if m.dot(face) < 0.0: m = -m
		var P := [a, b, c, d]
		for t: Array in [[0, 1, 2], [0, 2, 3]]:
			var x: Vector3 = (P[t[1]] - P[t[0]]).cross(P[t[2]] - P[t[0]])
			if x.length_squared() < 1e-12: continue
			if x.dot(m) > 0.0: t = [t[0], t[2], t[1]]   # Godot's front faces wind clockwise
			for i in t: v.append(P[i]); n.append(m if nn.is_empty() else nn[i])

	## a rib along a line of points: its sides splay in to a narrower face hung `deep` under it
	func strip(L: Array, wide: float, deep: float) -> void:
		var R: Array = []
		for i in L.size():
			var dir: Vector3 = (L[mini(i + 1, L.size() - 1)] - L[maxi(i - 1, 0)]).normalized()
			var side := Vector3(-dir.z, 0, dir.x).normalized(); var dn := side.cross(dir).normalized()
			if dn.y > 0.0: dn = -dn
			R.append([L[i] - side * wide * 0.5 - dn * 0.04, L[i] - side * wide * 0.28 + dn * deep, L[i] + side * wide * 0.28 + dn * deep, L[i] + side * wide * 0.5 - dn * 0.04, side, dn])
		for i in R.size() - 1:
			var A: Array = R[i]; var B: Array = R[i + 1]
			quad(A[0], B[0], B[1], A[1], -A[4] + A[5]); quad(A[1], B[1], B[2], A[2], A[5]); quad(A[2], B[2], B[3], A[3], A[4] + A[5])

	func add(par: Node3D, mat: Material) -> void:
		if v.is_empty(): return
		var A: Array = []; A.resize(Mesh.ARRAY_MAX)
		A[Mesh.ARRAY_VERTEX] = v; A[Mesh.ARRAY_NORMAL] = n
		var am := ArrayMesh.new(); am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, A)
		var mi := MeshInstance3D.new(); mi.mesh = am; mi.material_override = mat; mi.add_to_group("gate_vault"); par.add_child(mi)
