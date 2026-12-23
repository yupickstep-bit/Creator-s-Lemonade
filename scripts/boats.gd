class_name Boats
extends RefCounted
## The boats you buy at a landing (Transport.vmesh): a clinker hull of overlapping planks on its ribs, a floor above the
## water, thwarts, a keel and a gunwale; two oars, or a mast whose sail hangs over your head, so that from your seat you see
## the water ahead of you. One mesh a material, kept per kind. Frame: +z the bow, you sit in the middle, the water at 0.04.

## length, half the beam, the side's height, how much it rises at the bow and at the stern, how full the stern is
const HULL := {"row": [3.0, 0.72, 0.44, 0.24, 0.1, 0.62], "sail": [4.4, 0.92, 0.52, 0.32, 0.12, 0.66], "cog": [6.4, 1.35, 0.66, 0.34, 0.2, 0.74]}
const STRAKES := 6
const FLOOR := 0.15

static var _made := {}  # kind -> {hull, floor, wood, sail, trim, rope: ArrayMesh}


## a point of the hull: sx which side, s from stern to bow, t from the gunwale down to the keel
static func _at(k: String, sx: float, s: float, t: float) -> Vector3:
	var H: Array = HULL[k]
	var bow := clampf((s - 0.45) / 0.55, 0.0, 1.0); var aft := clampf((0.45 - s) / 0.45, 0.0, 1.0)
	var b: float = H[1] * pow(1.0 - pow(bow, 2.4), 0.8) * (1.0 - (1.0 - float(H[5])) * aft * aft)
	var top: float = H[2] + H[3] * bow * bow + H[4] * aft * aft
	var keel := -0.2 + (top + 0.1) * pow(bow, 7.0)   # the stem sweeps up out of the water
	var a := t * PI / 2.0
	return Vector3(sx * b * pow(cos(a), 0.75), lerpf(top, keel, pow(sin(a), 1.35)), (s - 0.5) * float(H[0]))


## how wide the inside is at height y
static func _half(k: String, s: float, y: float) -> float:
	var x := 0.0
	for i in 25:
		var q := _at(k, 1.0, s, i / 24.0)
		if q.y >= y: x = q.x
	return x


static func _plank(st: SurfaceTool, size: Vector3, at: Vector3, b := Basis()) -> void:
	var m := BoxMesh.new(); m.size = size; st.append_from(m, 0, Transform3D(b, at))


static func meshes(k: String) -> Dictionary:
	if _made.has(k): return _made[k]
	var M := {}
	for q: String in ["hull", "floor", "wood", "sail", "trim", "rope"]:
		var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); M[q] = st
	var L: float = HULL[k][0]; var B: float = HULL[k][1]; var side: float = HULL[k][2]
	for sx: float in [-1.0, 1.0]:
		Pavilion._sheet(M.hull, func(s: float, t: float) -> Vector3:   # each plank's lower edge stands out over the next
			var i := roundi(t * STRAKES * 2.0)
			return _at(k, sx, s, (i / 2 + (i % 2) * 0.96) / STRAKES) + Vector3(sx * 0.018 * (i % 2), 0, 0), 24, STRAKES * 2)
		for i in 16: Pavilion._rod(M.wood, _at(k, sx, i / 16.0, 0.0), _at(k, sx, (i + 1) / 16.0, 0.0), 0.034)
		for s: float in [0.12, 0.27, 0.42, 0.57, 0.72, 0.84]:
			for i in 4: Pavilion._rod(M.wood, _at(k, sx, s, i / 4.0) - Vector3(sx * 0.02, 0, 0), _at(k, sx, s, (i + 1) / 4.0) - Vector3(sx * 0.02, 0, 0), 0.022)
	for i in 16: Pavilion._rod(M.wood, _at(k, 1.0, i / 16.0, 1.0), _at(k, 1.0, (i + 1) / 16.0, 1.0), 0.04)
	Pavilion._rod(M.wood, _at(k, 1.0, 1.0, 1.0) - Vector3(0, 0.12, 0.02), _at(k, 1.0, 1.0, 0.0) + Vector3(0, 0.14, 0.05), 0.045)   # the stem's head
	Pavilion._sheet(M.hull, func(u: float, t: float) -> Vector3:   # the transom
		var q := _at(k, 1.0, 0.0, t); return Vector3(q.x * (2.0 * u - 1.0), q.y, q.z), 6, 8)
	Pavilion._rod(M.wood, _at(k, -1.0, 0.0, 0.0), _at(k, 1.0, 0.0, 0.0), 0.034)
	Pavilion._sheet(M.floor, func(s: float, u: float) -> Vector3: return Vector3(_half(k, s * 0.93, FLOOR) * (2.0 * u - 1.0), FLOOR, (s * 0.93 - 0.5) * L), 28, 2)
	for z: float in [-0.36, 0.0, 0.26]:   # thwarts: the stern bench, your seat, one before it
		_plank(M.floor, Vector3(2.0 * _half(k, 0.5 + z, side - 0.1), 0.045, 0.3), Vector3(0, side - 0.1, z * L))
	match k:
		"row":
			for sx: float in [-1.0, 1.0]: Pavilion._rod(M.wood, Vector3(sx * B, side, 0.32), Vector3(sx * B, side + 0.13, 0.32), 0.022)   # the rowlocks
		"sail":   # one tall sail along the boat, swung out a little on its boom
			var P := Vector3(0, 0, 1.3); var out := Basis(Vector3.UP, 0.24)
			var A: Array[Vector3] = [Vector3(0, 3.35, -0.06), Vector3(0, 4.25, -1.9), Vector3(0, 1.72, -0.06), Vector3(0, 1.86, -2.5)]   # throat, peak, tack, clew
			Pavilion._sheet(M.sail, func(s: float, t: float) -> Vector3:
				var q := A[0].lerp(A[1], s).lerp(A[2].lerp(A[3], s), t); q.x += 0.26 * sin(PI * s) * sin(PI * (0.12 + 0.8 * t)); return P + out * q, 20, 20)
			Pavilion._rod(M.wood, P + Vector3(0, -0.1, 0), P + Vector3(0, 4.0, 0), 0.05); Pavilion._knob(M.wood, P + Vector3(0, 4.02, 0), 0.06)
			for q: Array in [[Vector3(0, 3.33, 0.08), Vector3(0, 4.32, -2.02)], [Vector3(0, 1.68, 0.08), Vector3(0, 1.82, -2.62)]]: Pavilion._rod(M.wood, P + out * (q[0] as Vector3), P + out * (q[1] as Vector3), 0.032)
			_rig(k, M, P + Vector3(0, 3.9, 0))
			Pavilion._rod(M.rope, P + out * Vector3(0, 1.82, -2.55), Vector3(0.1, side + 0.05, -L / 2.0 + 0.1), 0.011)   # the sheet, down to the stern
		"cog":   # a square sail in stripes on a yard, a castle at the stern
			var P2 := Vector3(0, 0, 1.5)
			for i in 6:
				Pavilion._sheet(M.sail if i % 2 == 0 else M.trim, func(s: float, t: float) -> Vector3:
					var u := (i + s) / 6.0; return P2 + Vector3((u - 0.5) * lerpf(3.3, 3.0, t), lerpf(4.75, 2.45, t) - 0.12 * sin(PI * u) * (1.0 - t), 0.12 + 0.5 * sin(PI * u) * sin(PI * (0.1 + 0.75 * t))), 5, 14)
			Pavilion._rod(M.wood, P2 + Vector3(0, -0.1, 0), P2 + Vector3(0, 5.5, 0), 0.085); Pavilion._knob(M.wood, P2 + Vector3(0, 5.55, 0), 0.1)
			Pavilion._rod(M.wood, P2 + Vector3(-1.8, 4.78, 0.12), P2 + Vector3(1.8, 4.78, 0.12), 0.05)
			for sx: float in [-1.0, 1.0]: Pavilion._rod(M.rope, P2 + Vector3(sx * 1.5, 2.45, 0.2), Vector3(sx * B * 0.98, side + 0.02, 0.1), 0.012)
			_rig(k, M, P2 + Vector3(0, 5.3, 0))
			var y := side + 0.55; var z0 := -L / 2.0 - 0.1; var w := 1.15
			_plank(M.floor, Vector3(w * 2.0, 0.07, 1.5), Vector3(0, y, z0 + 0.75))
			for sx: float in [-1.0, 1.0]:
				for z: float in [0.05, 0.75, 1.45]: Pavilion._rod(M.wood, Vector3(sx * (w - 0.05), 0.2, z0 + maxf(z, 0.16)), Vector3(sx * (w - 0.05), y + 0.6, z0 + z), 0.04)
				_plank(M.hull, Vector3(0.05, 0.42, 1.5), Vector3(sx * (w - 0.02), y + 0.24, z0 + 0.75)); _plank(M.wood, Vector3(0.1, 0.06, 1.56), Vector3(sx * (w - 0.03), y + 0.6, z0 + 0.75))
			_plank(M.hull, Vector3(w * 2.0, 0.42, 0.05), Vector3(0, y + 0.24, z0)); _plank(M.wood, Vector3(w * 2.0, 0.06, 0.1), Vector3(0, y + 0.6, z0))
	if k != "row":   # the rudder and its tiller
		_plank(M.hull, Vector3(0.05, side + 0.45, 0.32), Vector3(0, side * 0.5 - 0.1, -L / 2.0 - 0.18)); Pavilion._rod(M.wood, Vector3(0, side + 0.14, -L / 2.0 - 0.2), Vector3(0.12, side + 0.2, -L / 2.0 + 0.65), 0.028)
	_made[k] = {}
	for q: String in M:
		var m: ArrayMesh = (M[q] as SurfaceTool).commit()
		if m != null and m.get_surface_count() > 0: _made[k][q] = m
	return _made[k]


## the stays from the masthead to the bow and either side
static func _rig(k: String, M: Dictionary, head: Vector3) -> void:
	for q: Vector3 in [_at(k, 1.0, 0.97, 0.0), _at(k, -1.0, 0.74, 0.0), _at(k, 1.0, 0.74, 0.0)]: Pavilion._rod(M.rope, head, q, 0.008)


## one oar, lying along x from its rowlock: the handle inboard, the blade out
static func oar(sx: float) -> ArrayMesh:
	var k := "oar%d" % int(sx)
	if not _made.has(k):
		var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
		Pavilion._rod(st, Vector3(-sx * 0.55, 0, 0), Vector3(sx * 1.3, 0, 0), 0.026); _plank(st, Vector3(0.5, 0.15, 0.025), Vector3(sx * 1.45, 0, 0))
		_made[k] = st.commit()
	return _made[k]
