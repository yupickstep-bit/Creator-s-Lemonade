class_name Pavilion
extends RefCounted
## A great tent's cloth, poles and ropes (Shattered.draw_pavilion: the princes' warcamps and the Measurers' camp). Cloth
## walls hang in folds from the eaves, the roof sags between its ridge and its ropes, a scalloped valance runs round it, the
## front is held open by two drapes tied back to the poles. All of it follows the Interiors plan it is given (the walls
## stand where the plan is solid); drapes, ropes and pegs are only to look at. One mesh a material, kept per shape of tent.
## Frame: x along the open front, z out of it, y up from the ground at the plan's pivot.

const WALL := 2.2       # the eaves' height
const RISE := 1.2       # the ridge over the eaves
const OVER := 0.3       # how far the roof stands out past the walls
const FOLD := 0.62      # a fold's width
const ROPE := 1.25      # how far out the pegs are

static var _made := {}  # shape -> {cloth, trim, wood, rope: ArrayMesh} (a flag: its mesh)


## the parts of the pavilion of a plan, as meshes in the frame above; burnt: what a fire leaves of it
static func meshes(P: Dictionary, burnt := false) -> Dictionary:
	var w: float = P.span; var d: float = P.deep
	var key := [w, d, burnt, (P.walls as Array).size()]
	if _made.has(key): return _made[key]
	var pv: Vector2 = P.pivot; var nv: Vector2 = P.nv; var u := Vector2(nv.y, -nv.x)
	var M := {}
	for k: String in ["cloth", "trim", "wood", "rope"]:
		var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); M[k] = st
	var half := w / 2.0 + OVER; var run := d + OVER * 2.0
	# the roof over a point: down from the ridge, hanging between it and the eave, and between one rope and the next
	var roof := func(x: float, z: float) -> float:
		var t := clampf(absf(x) / half, 0.0, 1.0); var s := clampf(z / run + 0.5, 0.0, 1.0)
		return WALL + RISE * (1.0 - t) - 0.17 * sin(PI * t) - 0.07 * t * absf(sin(s * PI * 3.0)) - 0.06 * (1.0 - t) * sin(PI * s)
	for b: PackedFloat32Array in P.walls:
		var ax := Vector2(b[4], b[5]) if b[2] >= b[3] else Vector2(-b[5], b[4])   # the way the wall runs
		var ln := maxf(b[2], b[3]) * 2.0
		if ln < 0.6: continue   # the stubs beside the opening: the drapes hang there
		var c := Vector2(b[0], b[1]) - pv
		var at := func(s: float, t: float) -> Vector3:   # t: 0 at the top, 1 on the ground
			var q := c + ax * (s - 0.5) * ln
			var x := q.dot(u); var z := q.dot(nv)
			var top: float = roof.call(x, z) + 0.03
			if burnt: top = 0.62 + 0.3 * sin(s * 23.0) * sin(s * 9.0 + 1.0) + 0.12 * sin(s * 61.0)   # burnt down to a ragged edge
			var f := (0.02 + 0.055 * t) * sin(s * ln * TAU / FOLD + 0.9 * sin(s * ln * 1.3))
			var nm := Vector2(-ax.y, ax.x)
			return Vector3(x + nm.dot(u) * f, lerpf(top, -0.12, t), z + nm.dot(nv) * f)
		_sheet(M.cloth, at, maxi(8, int(ln / FOLD * 7.0)), 6)
	if burnt:
		for sx: float in [-1.0, 1.0]: _rod(M.wood, Vector3(sx * (w / 2.0 - 0.1), 0, d / 2.0 - 0.1), Vector3(sx * (w / 2.0 - 0.25), 1.3 + sx * 0.3, d / 2.0 - 0.2), 0.055)
	else:
		for sx: float in [-1.0, 1.0]:
			_sheet(M.cloth, func(s: float, t: float) -> Vector3:
				var x := sx * half * t; var z := (0.5 - s) * run * sx
				return Vector3(x, roof.call(x, z), z), 24, 10)
			# the valance along the eave and up the front and back edges, its hem cut in scallops
			_sheet(M.trim, func(s: float, t: float) -> Vector3:
				var z := (0.5 - s) * run * sx
				return Vector3(sx * (half + 0.015 + 0.02 * t * sin(z * 9.0)), roof.call(half, z) + 0.02 - t * (0.14 + 0.13 * absf(sin(s * run * PI / 0.5))), z), int(run / 0.5) * 6, 2)
			_sheet(M.trim, func(s: float, t: float) -> Vector3:
				var x := (s - 0.5) * 2.0 * half * sx
				return Vector3(x, roof.call(x, run / 2.0) + 0.02 - t * (0.14 + 0.13 * absf(sin(s * half * 2.0 * PI / 0.5))), sx * (run / 2.0 + 0.015)), int(half * 4.0) * 6, 2)
			# a drape at either side of the open front, gathered to its pole at waist height
			_sheet(M.cloth, func(s: float, t: float) -> Vector3:
				var wd := lerpf(0.95, 0.16, smoothstep(0.0, 0.55, t)) if t < 0.55 else lerpf(0.16, 0.42, smoothstep(0.55, 1.0, t))
				var x := sx * (w / 2.0 - 0.02 - wd * s); var z := d / 2.0 + 0.02 + 0.05 * sin(s * TAU * 3.0)
				return Vector3(x, lerpf(roof.call(x, z) - 0.04, 0.02, t), z), 24, 12)
			var px := sx * (w / 2.0 - 0.1); var pz := d / 2.0 + 0.06
			_rod(M.rope, Vector3(px - 0.12, WALL * 0.45, pz + 0.06), Vector3(px + 0.12, WALL * 0.45 + 0.03, pz + 0.06), 0.022)
			# the front poles stand up through the roof, with a turned knob and a pennant on each
			_rod(M.wood, Vector3(px, -0.1, pz), Vector3(px, WALL + 1.05, pz), 0.055)
			_knob(M.wood, Vector3(px, WALL + 1.1, pz), 0.085)
			_sheet(M.trim, func(s: float, t: float) -> Vector3:
				return Vector3(px + 0.05 + s * 0.62, WALL + 1.0 - t * 0.3 * (1.0 - s) - 0.15 * s, pz + 0.05 * sin(s * 5.0)), 8, 2)
			for e: float in [-1.0, 1.0]:   # rafters from the eave to the ridge, front and back
				var rz := e * (d / 2.0 + 0.04)
				for i in 5:   # bent under the cloth
					var x0 := sx * w / 2.0 * i / 5.0; var x1 := sx * w / 2.0 * (i + 1) / 5.0
					_rod(M.wood, Vector3(x1, float(roof.call(x1, rz)) - 0.05, rz), Vector3(x0, float(roof.call(x0, rz)) - 0.05, rz), 0.045)
			for i in 4:   # guy ropes from the eave to pegs in the ground
				var gz := (i / 3.0 - 0.5) * (run - 0.3)
				var top := Vector3(sx * half, float(roof.call(half, gz)), gz)
				var peg := Vector3(sx * (half + ROPE), 0.12, gz * 1.1)
				_rod(M.rope, top, peg, 0.013)
				_rod(M.wood, peg + Vector3(sx * 0.07, 0.12, 0), peg - Vector3(sx * 0.1, 0.25, 0), 0.03)
		_rod(M.wood, Vector3(0, WALL + RISE - 0.04, -run / 2.0 - 0.12), Vector3(0, WALL + RISE - 0.04, run / 2.0 + 0.3), 0.06)   # the ridge pole
		for e: float in [-1.0, 1.0]: _knob(M.wood, Vector3(0, WALL + RISE - 0.04, e * run / 2.0 + 0.09 + e * 0.21), 0.1)
		_rod(M.wood, Vector3(0, 0, -d / 2.0 + 0.22), Vector3(0, WALL + RISE - 0.1, -d / 2.0 + 0.22), 0.055)     # and its prop against the back wall
	var out := {}
	for k: String in M:
		var m: ArrayMesh = (M[k] as SurfaceTool).commit()
		if m != null and m.get_surface_count() > 0: out[k] = m
	_made[key] = out
	return out


## a small tent on a foot of n sides (r to its corners, h high): the cloth hangs between its ridges, and the front side (+z)
## is split and rolled back to either hand. Same foot as the plain cone it replaced, so what is solid stays solid.
static func tent(n: int, r: float, h: float) -> Dictionary:
	var key := ["tent", n, r, h]
	if _made.has(key): return _made[key]
	var M := {}
	for k: String in ["cloth", "wood", "rope"]:
		var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); M[k] = st
	var sd := TAU / n; var cut := minf(0.3, 0.62 / (2.0 * r * sin(sd / 2.0)))   # half the mouth, as a share of its side
	var gap := func(t: float) -> float: return cut * clampf((t - 0.24) / 0.76, 0.0, 1.0)
	var on := func(i: int, s: float, t0: float) -> Vector3:   # on side i: s along it, t0 down it
		var t := lerpf(0.03, 1.0, t0); var a := (i - 0.5) * sd
		var q := Vector3(sin(a), 0, cos(a)).lerp(Vector3(sin(a + sd), 0, cos(a + sd)), s) * r * (t - 0.07 * sin(PI * t))
		q -= Vector3(sin(i * sd), 0, cos(i * sd)) * r * (0.07 * sin(PI * t) * sin(PI * s) + 0.012 * t * sin(s * 31.0))
		return q + Vector3(0, h * (1.0 - t) - 0.12 * t0 * t0, 0)
	for i in range(1, n): _sheet(M.cloth, func(s: float, t: float) -> Vector3: return on.call(i, s, t), 12, 10)
	for e: float in [-1.0, 1.0]:
		_sheet(M.cloth, func(s: float, t: float) -> Vector3: return on.call(0, 0.5 + e * lerpf(0.5, float(gap.call(t)), s), t), 6, 12)
		for k in range(3, 12): _rod(M.cloth, on.call(0, 0.5 + e * float(gap.call(k / 12.0)), k / 12.0), on.call(0, 0.5 + e * float(gap.call((k + 1) / 12.0)), (k + 1) / 12.0), 0.03 + 0.0025 * k)   # the flap, rolled up
	for i in n:   # a rope and two pegs at every ridge
		var peg: Vector3 = (on.call(i, 0.0, 1.0) as Vector3) * Vector3(1.32, 0, 1.32)
		_rod(M.rope, on.call(i, 0.0, 0.5), peg + Vector3(0, 0.1, 0), 0.011)
		for q: Vector3 in [peg, on.call(i, 0.0, 1.0) as Vector3]: _rod(M.wood, Vector3(q.x, -0.2, q.z), Vector3(q.x * 1.05, 0.13, q.z * 1.05), 0.025)
	_rod(M.wood, Vector3(0, -0.1, 0), Vector3(0, h + 0.2, 0), 0.04); _knob(M.wood, Vector3(0, h + 0.22, 0), 0.06)
	_made[key] = {}
	for k: String in M: _made[key][k] = (M[k] as SurfaceTool).commit()
	return _made[key]


## a camp's flag, w wide and h high, blowing along +x from its pole
static func flag(w: float, h: float) -> ArrayMesh:
	var key := ["flag", w, h]
	if not _made.has(key):
		var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
		_sheet(st, func(s: float, t: float) -> Vector3: return Vector3(w * s * (1.0 - 0.16 * (1.0 - absf(2.0 * t - 1.0)) * s), -h * t - 0.1 * h * s, 0.1 * w * s * sin(s * 7.0 + t)), 14, 6)
		_made[key] = st.commit()
	return _made[key]


## a sheet of cloth, seen from both sides: at(s, t) for s and t in 0..1, ns by nt cells
static func _sheet(st: SurfaceTool, at: Callable, ns: int, nt: int) -> void:
	var V: PackedVector3Array = []; var W := ns + 1
	for i in nt + 1:
		for j in W: V.append(at.call(j / float(ns), i / float(nt)))
	var N: PackedVector3Array = []
	for i in nt + 1:
		for j in W:
			var a := V[i * W + mini(j + 1, ns)] - V[i * W + maxi(j - 1, 0)]
			var b := V[mini(i + 1, nt) * W + j] - V[maxi(i - 1, 0) * W + j]
			N.append(b.cross(a).normalized())
	var sh := SurfaceTool.new(); sh.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in nt:
		for j in ns:
			var a := i * W + j
			for q: int in [a, a + 1, a + W, a + 1, a + W + 1, a + W]: _v(sh, V[q] + N[q] * 0.006, N[q], q, W)
			for q: int in [a, a + W, a + 1, a + 1, a + W, a + W + 1]: _v(sh, V[q] - N[q] * 0.006, -N[q], q, W)
	sh.index()   # indexed like the poles' meshes: a surface that mixes the two loses whatever has no index
	st.append_from(sh.commit(), 0, Transform3D())


static func _v(st: SurfaceTool, p: Vector3, n: Vector3, q: int, w: int) -> void:
	st.set_normal(n); st.set_uv(Vector2((q % w) * 0.1, (q / w) * 0.1)); st.add_vertex(p)


static func _rod(st: SurfaceTool, a: Vector3, b: Vector3, r: float) -> void:
	var m := CylinderMesh.new(); m.top_radius = r * 0.9; m.bottom_radius = r; m.height = a.distance_to(b); m.radial_segments = 8; m.rings = 1
	var y := (b - a).normalized(); var x := y.cross(Vector3.RIGHT if absf(y.x) < 0.9 else Vector3.BACK).normalized()
	st.append_from(m, 0, Transform3D(Basis(x, y, x.cross(y)), (a + b) / 2.0))


static func _knob(st: SurfaceTool, at: Vector3, r: float) -> void:
	var m := SphereMesh.new(); m.radius = r; m.height = r * 2.2; m.radial_segments = 10; m.rings = 6
	st.append_from(m, 0, Transform3D(Basis(), at))
