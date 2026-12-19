class_name HouseKit
## One house, built properly: stone footing, timber-framed plaster walls, a pitched roof of two tiled slopes with
## eaves and plastered gable ends, a planked door in a frame, shuttered windows, a chimney. Every town that used to
## put up a bare box with a pyramid on it (Lower Aldmoor, Aldmoor's shops, the road towns, the kingdom capitals) calls
## this instead, so they all share the pack's worn dark-fantasy surfaces (scripts/art.gd). Pure dressing: it adds
## no collision and no gameplay; callers keep their own door spots and solid boxes.

const SIDES := {"s": Vector2(0, 1), "n": Vector2(0, -1), "e": Vector2(1, 0), "w": Vector2(-1, 0)}
const SHUTTERS := ["#3d4a56", "#5a2e28", "#3c4a38", "#4a3d50", "#6a5530"]   # worn paint, not toy colours

static var _mats := {}


## a pack surface mapped in the piece's own space (so beams and tile courses sit the same on every house)
static func mat(key: String, tint := Color.WHITE) -> Material:
	var k := "%s|%s|%s" % [key, tint.to_html(), Art.tier()]
	if _mats.has(k): return _mats[k]
	var m: Material = null
	var path: String = Art.PBR.get(key, key)
	if path.contains("/"): m = Art.pack_material(path, tint, true, false)
	if m == null: m = Art.surface(key, tint, 0.5)
	_mats[k] = m
	return m


## which roof a colour asks for: the kingdoms give a roof colour; blue-greys are slate, purples violet slate, the
## rest fired clay. Returns [surface key, tint].
static func roof_for(c: Color) -> Array:
	if c.b > c.g * 1.2 and c.r > c.g: return ["violet", Color.WHITE]
	if c.b > c.r * 1.15 and c.b >= c.g: return ["slate", Color("#c8ccd0")]
	if c.get_luminance() < 0.2 and c.s < 0.35: return ["slate", Color("#8a8480")]   # soot-dark roofs
	return ["roof", Color("#d8c8b8")]


static func _box(par: Node3D, size: Vector3, pos: Vector3, m: Material, ry := 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = size
	mi.mesh = bm; mi.material_override = m; mi.position = pos; mi.rotation.y = ry; par.add_child(mi)
	return mi


## trim: it casts no shadow and is not drawn from far off, so a street of houses stays cheap
static func _small(mi: MeshInstance3D, fade := true) -> void:
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if fade: mi.visibility_range_end = 70.0; mi.visibility_range_end_margin = 8.0; mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED


## build one house on the rectangle (x, z)-(x+w, z+d), floor at y0. o: h (wall height, 3.0), door ("s","n","e","w"),
## wall (plaster tint), roof (Color: see roof_for) or roof_key + roof_tint, windows (true), chimney (auto by size),
## stone (true: a keep built of stone, not plaster), lamp (true). Returns the spot just outside the door.
static func build(par: Node3D, x: float, z: float, w: float, d: float, y0: float, o: Dictionary = {}) -> Dictionary:
	var n := Node3D.new(); par.add_child(n)
	var h: float = o.get("h", 3.0)
	var cx := x + w / 2.0; var cz := z + d / 2.0
	var stone: bool = o.get("stone", false)
	var wallc: Color = o.get("wall", Color("#d8cbb0"))
	var walls := mat("castle", wallc) if stone else mat("plaster", wallc)
	var foot := mat("castle", Color("#8e887e"))
	var timber := mat("ladder", Color("#8a7a68"))
	var rk: Array = [o.roof_key, o.get("roof_tint", Color.WHITE)] if o.has("roof_key") else roof_for(o.get("roof", Color("#8a3a22")))
	var roofm := mat(str(rk[0]), rk[1])
	_box(n, Vector3(w, h, d), Vector3(cx, y0 + h / 2.0, cz), walls)
	_box(n, Vector3(w + 0.32, 0.45, d + 0.32), Vector3(cx, y0 + 0.2, cz), foot)   # sunk a little, so slopes don't show a gap
	if not stone:
		for sx in [-1, 1]:
			for sz in [-1, 1]: _box(n, Vector3(0.22, h, 0.22), Vector3(cx + sx * w / 2.0, y0 + h / 2.0, cz + sz * d / 2.0), timber)
		_box(n, Vector3(w + 0.1, 0.2, d + 0.1), Vector3(cx, y0 + h - 0.1, cz), timber)   # the wall plate under the eaves
	# the roof: its ridge runs the long way. Built in a turned frame so the long side is always local X.
	var along_x := w >= d
	var long := w if along_x else d; var short := d if along_x else w
	var R := Node3D.new(); R.position = Vector3(cx, y0 + h, cz); R.rotation.y = 0.0 if along_x else PI / 2.0; n.add_child(R)
	var rise: float = o.get("rise", clampf(short * 0.34, 1.3, 2.4))
	var over := 0.4
	var a := atan2(rise, short / 2.0)
	var run := short / 2.0 + over
	var slope := run / cos(a)
	for s: float in [-1.0, 1.0]:
		var slab := _box(R, Vector3(long + over * 2.0, 0.14, slope), Vector3(0, rise - run * tan(a) / 2.0 + 0.05, s * run / 2.0), roofm)
		slab.rotation.x = s * a
	_box(R, Vector3(long + over * 2.0 + 0.06, 0.16, 0.2), Vector3(0, rise + 0.08, 0), timber)   # the ridge beam
	var gable := MeshInstance3D.new(); var pm := PrismMesh.new(); pm.size = Vector3(short, rise, long)
	gable.mesh = pm; gable.material_override = walls; gable.position = Vector3(0, rise / 2.0, 0); gable.rotation.y = PI / 2.0; R.add_child(gable)
	# the door, in a timber frame
	var side: String = o.get("door", "s")
	var nv: Vector2 = SIDES.get(side, SIDES.s)
	var fx := cx + nv.x * w / 2.0; var fz := cz + nv.y * d / 2.0
	var ry := atan2(nv.x, nv.y)
	var ux := cos(ry); var uz := -sin(ry)
	var dw := 1.5 if stone else 1.1; var dh := 2.4 if stone else 2.0
	# the leaf and its frame stand proud of the footing, which would otherwise run across the doorway
	_small(_box(n, Vector3(dw, dh, 0.1), Vector3(fx + nv.x * 0.13, y0 + dh / 2.0, fz + nv.y * 0.13), mat("door"), ry), false)
	_small(_box(n, Vector3(dw + 0.34, 0.18, 0.22), Vector3(fx + nv.x * 0.13, y0 + dh + 0.09, fz + nv.y * 0.13), timber, ry))
	for s: float in [-1.0, 1.0]: _small(_box(n, Vector3(0.16, dh, 0.22), Vector3(fx + nv.x * 0.13 + ux * s * (dw / 2.0 + 0.08), y0 + dh / 2.0, fz + nv.y * 0.13 + uz * s * (dw / 2.0 + 0.08)), timber, ry))
	_box(n, Vector3(dw + 0.6, 0.16, 0.5), Vector3(fx + nv.x * 0.25, y0 + 0.02, fz + nv.y * 0.25), foot, ry)   # the step
	if o.get("lamp", true):
		if not _mats.has("_lamp"):
			var lm := StandardMaterial3D.new(); lm.albedo_color = Color("#ffcf80"); lm.emission_enabled = true; lm.emission = Color("#c8802a"); lm.emission_energy_multiplier = 1.6
			_mats["_lamp"] = lm
		# it hangs over the door, clear of the windows either side
		var lp := Vector3(fx + nv.x * 0.42, y0 + dh + 0.36, fz + nv.y * 0.42)
		_small(_box(n, Vector3(0.05, 0.05, 0.44), Vector3(fx + nv.x * 0.22, lp.y + 0.2, fz + nv.y * 0.22), mat("trim"), ry))
		_small(_box(n, Vector3(0.15, 0.24, 0.15), lp, _mats["_lamp"]))
	# windows on the door's wall, either side, with shutters
	var span := w if side in ["n", "s"] else d
	if o.get("windows", true) and span >= 4.0:
		if not _mats.has("_pane"):
			var pn := StandardMaterial3D.new(); pn.albedo_color = Color("#1c222a"); pn.roughness = 0.25; pn.metallic = 0.3
			pn.emission_enabled = true; pn.emission = Color("#8a5a20"); pn.emission_energy_multiplier = 0.35   # a hearth somewhere inside
			_mats["_pane"] = pn
		var pane: Material = _mats["_pane"]
		var shc := Color(SHUTTERS[int(absf(cx * 7.0 + cz * 3.0)) % SHUTTERS.size()])
		var shut := mat("door", shc.lightened(0.35))
		var wy := y0 + h * 0.6
		for off: float in [-1.0, 1.0]:
			var px: float = fx + ux * off * span * 0.31 + nv.x * 0.05; var pz: float = fz + uz * off * span * 0.31 + nv.y * 0.05
			_small(_box(n, Vector3(0.7, 0.85, 0.05), Vector3(px, wy, pz), pane, ry))
			_small(_box(n, Vector3(0.05, 0.85, 0.07), Vector3(px, wy, pz), timber, ry))
			_small(_box(n, Vector3(0.7, 0.05, 0.07), Vector3(px, wy, pz), timber, ry))
			for s2: float in [-1.0, 1.0]: _small(_box(n, Vector3(0.3, 0.92, 0.06), Vector3(px + ux * s2 * 0.52, wy, pz + uz * s2 * 0.52), shut, ry))
			_small(_box(n, Vector3(0.9, 0.1, 0.2), Vector3(px + nv.x * 0.08, wy - 0.5, pz + nv.y * 0.08), timber, ry))
	# a chimney on the bigger houses, through the roof beside the ridge
	if o.get("chimney", w * d >= 24.0):
		var off := short * 0.2
		var cp := Vector3(long * 0.28, 0, off).rotated(Vector3.UP, R.rotation.y)
		_box(n, Vector3(0.7, rise + 1.0, 0.7), Vector3(cx + cp.x, y0 + h + (rise + 1.0) / 2.0 - 0.2, cz + cp.z), mat("castle", Color("#7a746c")))
		_box(n, Vector3(0.86, 0.14, 0.86), Vector3(cx + cp.x, y0 + h + rise + 0.82, cz + cp.z), foot)
	return {"x": fx + nv.x * 0.8, "z": fz + nv.y * 0.8, "node": n, "fx": fx, "fz": fz, "nv": nv}
