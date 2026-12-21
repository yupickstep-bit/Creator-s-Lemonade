class_name HouseKit
## One house, built properly: stone footing, timber-framed plaster walls, a pitched roof of two tiled slopes with
## eaves and plastered gable ends, a planked door in a frame, shuttered windows, a chimney. Every town that used to
## put up a bare box with a pyramid on it (Lower Aldmoor, Aldmoor's shops, the road towns, the kingdom capitals) calls
## this instead, so they all share the pack's worn dark-fantasy surfaces (scripts/art.gd). Pure dressing: it adds
## no collision and no gameplay; callers keep their own door spots and solid boxes.
## Open houses (owner, 21 Dec 2026: working townsfolk indoors): o.hollow builds four walls a tile thick with a doorway
## you walk through (one tile wide on an odd span, two on an even one), the door leaves open inside, a planked floor and
## ceiling and a lamp. `open_cells` says which tiles are wall and which are floor, for the caller's own collision.

const SIDES := {"s": Vector2(0, 1), "n": Vector2(0, -1), "e": Vector2(1, 0), "w": Vector2(-1, 0)}
const SHUTTERS := ["#3d4a56", "#5a2e28", "#3c4a38", "#4a3d50", "#6a5530"]   # worn paint, not toy colours

static var _mats := {}


## a pack surface mapped in the piece's own space (so beams and tile courses sit the same on every house)
## world = true: projected in world space, so walls, footings and gables that meet carry on one texture (ArchKit)
static func mat(key: String, tint := Color.WHITE, world := false) -> Material:
	var k := "%s|%s|%s|%s" % [key, tint.to_html(), Art.tier(), world]
	if _mats.has(k): return _mats[k]
	var m: Material = null
	var path: String = Art.PBR.get(key, key)
	if path.contains("/"): m = Art.pack_material(path, tint, true, world)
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
	var st := ArchKit.style(str(o.get("style", "")))   # the kingdom's building style (data/arch.json)
	var h0: float = o.get("h", 3.0)
	var cx := x + w / 2.0; var cz := z + d / 2.0
	var stone: bool = o.get("stone", false)
	var along_x := w >= d
	var long := w if along_x else d; var short := d if along_x else w
	var RL := ArchKit.roofline(x, z, w, d, h0, clampf(short * 0.34, 1.3, 2.4), o, st)   # varied rooflines and storeys
	var h: float = RL.h
	var wallc: Color = o.get("wall", Color("#d8cbb0"))
	var walls := mat("castle", wallc, true) if stone else mat("plaster", wallc, true)
	var foot := mat("castle", Color("#8e887e"), true)
	var timber := mat("ladder", Color("#8a7a68"))
	var rk: Array = [o.roof_key, o.get("roof_tint", Color.WHITE)] if o.has("roof_key") else roof_for(o.get("roof", Color("#8a3a22")))
	if not o.has("roof_key") and not stone and str(st.get("roof", "")) != "": rk = [str(st.roof), Color(st.get("roof_tint", "#ffffff"))]
	var roofm := mat(str(rk[0]), rk[1])
	var side: String = o.get("door", "s")
	var hollow: bool = o.get("hollow", false)
	var gap := 0.0
	var recess: float = 0.0 if hollow else float(o.get("recess", 0.0))   # a doorway cut this deep into a solid house (DoorKit builds the passage in it)
	var rw: float = float(o.get("recess_w", 1.6)); var rh: float = float(o.get("recess_h", 2.2))
	if hollow: gap = _open_walls(n, x, z, w, d, y0, h, side, walls, stone)
	elif recess > 0.0: _notched(n, x, z, x + w, z + d, y0, y0 + h, side, rw, recess, rh, walls)
	else: _box(n, Vector3(w, h, d), Vector3(cx, y0 + h / 2.0, cz), walls)
	var fh: float = o.get("foot_h", 0.45)   # the footing's height (a house built against another takes a lower one, so their tops don't share a plane)
	if recess > 0.0: _notched(n, x - 0.16, z - 0.16, x + w + 0.16, z + d + 0.16, y0 - 0.025, y0 - 0.025 + fh, side, rw, recess + 0.16, -1.0, foot)
	elif not hollow: _box(n, Vector3(w + 0.32, fh, d + 0.32), Vector3(cx, y0 - 0.025 + fh / 2.0, cz), foot)   # sunk a little, so slopes don't show a gap
	else:   # an open house's footing runs under its walls only, not across the room or the doorway
		# its doorway is cut a finger wider than the wall's, so the two jamb faces never share a plane; the side strips
		# run between the end strips, so no two strips overlap at a corner
		var gp := gap_of(w, d, side) + 0.04
		var fr := {"n": [x - 0.16, z - 0.16, x + w + 0.16, z + 0.5], "s": [x - 0.16, z + d - 0.5, x + w + 0.16, z + d + 0.16],
			"w": [x - 0.16, z + 0.5, x + 0.5, z + d - 0.5], "e": [x + w - 0.5, z + 0.5, x + w + 0.16, z + d - 0.5]}
		for k in fr:
			var r: Array = fr[k]
			var pieces: Array = [r]
			if k == side:
				if k in ["n", "s"]: pieces = [[r[0], r[1], cx - gp / 2.0, r[3]], [cx + gp / 2.0, r[1], r[2], r[3]]]
				else: pieces = [[r[0], r[1], r[2], cz - gp / 2.0], [r[0], cz + gp / 2.0, r[2], r[3]]]
			for q in pieces: _box(n, Vector3(q[2] - q[0], fh, q[3] - q[1]), Vector3((q[0] + q[2]) / 2.0, y0 - 0.025 + fh / 2.0, (q[1] + q[3]) / 2.0), foot)
	if not stone and str(st.get("frames", "timber")) != "stone":
		for sx in [-1, 1]:
			for sz in [-1, 1]: _box(n, Vector3(0.22, h, 0.22), Vector3(cx + sx * w / 2.0, y0 + h / 2.0, cz + sz * d / 2.0), timber)
		_box(n, Vector3(w + 0.1, 0.2, d + 0.1), Vector3(cx, y0 + h - 0.1, cz), timber)   # the wall plate under the eaves
	# the roof: its ridge runs the long way. Built in a turned frame so the long side is always local X.
	var R := Node3D.new(); R.position = Vector3(cx, y0 + h, cz); R.rotation.y = 0.0 if along_x else PI / 2.0; n.add_child(R)
	var rise: float = o.get("rise", RL.rise)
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
	var nv: Vector2 = SIDES.get(side, SIDES.s)
	var fx := cx + nv.x * w / 2.0; var fz := cz + nv.y * d / 2.0
	var ry := atan2(nv.x, nv.y)
	var ux := cos(ry); var uz := -sin(ry)
	var dw := 1.5 if stone else 1.1; var dh := 2.4 if stone else 2.0
	if hollow: dw = gap
	# the leaf and its frame stand proud of the footing, which would otherwise run across the doorway
	if recess > 0.0: pass   # the caller stands its own double doors in the doorway (DoorKit.model)
	elif not hollow: _small(_box(n, Vector3(dw, dh, 0.1), Vector3(fx + nv.x * 0.13, y0 + dh / 2.0, fz + nv.y * 0.13), mat("door"), ry), false)
	else:   # the leaves stand open inside, flat against the wall either side of the doorway
		var inner: float = (d if side in ["n", "s"] else w) / 2.0 - WALL_T - 0.06
		var sides: Array = [-1.0] if gap < 1.5 else [-1.0, 1.0]
		for s: float in sides:
			var lc := Vector3(cx + nv.x * inner + ux * s * (gap / 2.0 + 0.47), y0 + dh / 2.0, cz + nv.y * inner + uz * s * (gap / 2.0 + 0.47))
			_small(_box(n, Vector3(0.92, dh, 0.08), lc, mat("door"), ry), false)
	if recess <= 0.0:
		_small(_box(n, Vector3(dw + 0.34, 0.18, 0.22), Vector3(fx + nv.x * 0.13, y0 + dh + 0.09, fz + nv.y * 0.13), timber, ry))
		# the posts stand a finger into the doorway (their inner faces proud of the wall's jamb and the footing's, not in their plane)
		for s: float in [-1.0, 1.0]: _small(_box(n, Vector3(0.16, dh, 0.22), Vector3(fx + nv.x * 0.13 + ux * s * (dw / 2.0 + 0.06), y0 + dh / 2.0, fz + nv.y * 0.13 + uz * s * (dw / 2.0 + 0.06)), timber, ry))
		_box(n, Vector3(dw + 0.6, 0.16, 0.5), Vector3(fx + nv.x * 0.25, y0 + 0.02, fz + nv.y * 0.25), foot, ry)   # the step
	if hollow: _room(n, x, z, w, d, y0, h, o)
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
			ArchKit.window(n, Vector3(px, wy, pz), ry, st)
	# a chimney on the bigger houses, through the roof beside the ridge
	if o.get("chimney", w * d >= 24.0):
		var off := short * 0.2
		var cp := Vector3(long * 0.28, 0, off).rotated(Vector3.UP, R.rotation.y)
		_box(n, Vector3(0.7, rise + 1.0, 0.7), Vector3(cx + cp.x, y0 + h + (rise + 1.0) / 2.0 - 0.2, cz + cp.z), mat("castle", Color("#7a746c"), true))
		_box(n, Vector3(0.86, 0.14, 0.86), Vector3(cx + cp.x, y0 + h + rise + 0.82, cz + cp.z), foot)
	ArchKit.house(n, {"x": x, "z": z, "w": w, "d": d, "y0": y0, "h": h, "h0": h0, "side": side, "stone": stone, "hollow": hollow,
		"R": R, "long": long, "short": short, "rise": rise, "along_x": along_x, "storey": RL.storey}, st)
	return {"x": fx + nv.x * 0.8, "z": fz + nv.y * 0.8, "node": n, "fx": fx, "fz": fz, "nv": nv, "yaw": ry + PI}   # yaw: the door's (DoorKit: -Z out)


const WALL_T := 1.0   # an open house's walls fill their tiles, so the room inside ends where the collision does


## how wide an open house's doorway is: one tile on an odd span (centred on a tile), two on an even one
static func gap_of(w: float, d: float, side: String) -> float:
	var span := int(w if side in ["n", "s"] else d)
	return 1.0 if span % 2 == 1 else 2.0


## the tiles of an open house on the rectangle (x, z, w, d) with its door on `side`: {"wall": [Vector2i], "floor": [Vector2i]}
## (the doorway counts as floor)
static func open_cells(x: int, z: int, w: int, d: int, side: String) -> Dictionary:
	var wall: Array = []; var flo: Array = []
	var gap := int(gap_of(w, d, side))
	var span := w if side in ["n", "s"] else d
	var g0 := (span - gap) / 2
	for j in d:
		for i in w:
			var edge := i == 0 or j == 0 or i == w - 1 or j == d - 1
			var door := false
			match side:
				"s": door = j == d - 1 and i >= g0 and i < g0 + gap
				"n": door = j == 0 and i >= g0 and i < g0 + gap
				"e": door = i == w - 1 and j >= g0 and j < g0 + gap
				"w": door = i == 0 and j >= g0 and j < g0 + gap
			if edge and not door: wall.append(Vector2i(x + i, z + j))
			else: flo.append(Vector2i(x + i, z + j))
	return {"wall": wall, "floor": flo}


## four walls a tile thick, the door's wall split round the doorway with a lintel over it; returns the doorway's width
static func _open_walls(n: Node3D, x: float, z: float, w: float, d: float, y0: float, h: float, side: String, walls: Material, stone: bool) -> float:
	var t := WALL_T
	var gap := gap_of(w, d, side)
	var dh := 2.4 if stone else 2.0
	var cx := x + w / 2.0; var cz := z + d / 2.0
	# each wall as a rectangle on the ground: [x0, z0, x1, z1]
	var R := {"n": [x, z, x + w, z + t], "s": [x, z + d - t, x + w, z + d], "w": [x, z + t, x + t, z + d - t], "e": [x + w - t, z + t, x + w, z + d - t]}
	for k in R:
		var r: Array = R[k]
		if k != side:
			_box(n, Vector3(r[2] - r[0], h, r[3] - r[1]), Vector3((r[0] + r[2]) / 2.0, y0 + h / 2.0, (r[1] + r[3]) / 2.0), walls)
			continue
		var along_x: bool = k in ["n", "s"]
		var c: float = cx if along_x else cz
		var a0: float = r[0] if along_x else r[1]; var a1: float = r[2] if along_x else r[3]
		var b0: float = r[1] if along_x else r[0]; var b1: float = r[3] if along_x else r[2]
		for seg in [[a0, c - gap / 2.0, 0.0, h], [c + gap / 2.0, a1, 0.0, h], [c - gap / 2.0, c + gap / 2.0, dh, h]]:
			var ln: float = seg[1] - seg[0]; var ht: float = seg[3] - seg[2]
			if ln <= 0.01 or ht <= 0.01: continue
			var mid: float = (seg[0] + seg[1]) / 2.0; var yc: float = y0 + (seg[2] + seg[3]) / 2.0
			if along_x: _box(n, Vector3(ln, ht, b1 - b0), Vector3(mid, yc, (b0 + b1) / 2.0), walls)
			else: _box(n, Vector3(b1 - b0, ht, ln), Vector3((b0 + b1) / 2.0, yc, mid), walls)
	return gap


## the room inside an open house: planked floor and ceiling, a warm lamp
static func _room(n: Node3D, x: float, z: float, w: float, d: float, y0: float, h: float, o: Dictionary) -> void:
	var t := WALL_T
	var iw := w - t * 2.0; var idp := d - t * 2.0
	var c := Vector3(x + w / 2.0, y0, z + d / 2.0)
	var planks := mat("wood", Color("#a08868"))
	# the floor, laid round any hole in it (o.floor_hole: Rect2 on the ground, the Stair-Keep's stairwell)
	var fr := Rect2(x + t - 0.01, z + t - 0.01, iw + 0.02, idp + 0.02)
	for q: Rect2 in rect_minus(fr, o.get("floor_hole", Rect2())):
		var fl := _box(n, Vector3(q.size.x, 0.06, q.size.y), Vector3(q.position.x + q.size.x / 2.0, y0 + 0.03, q.position.y + q.size.y / 2.0), planks)
		fl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var ce := _box(n, Vector3(iw + 0.02, 0.1, idp + 0.02), c + Vector3(0, h - 0.05, 0), mat("wood", Color("#6a5440")))
	ce.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for i in range(1, int(idp)):   # beams across the ceiling
		_small(_box(n, Vector3(iw, 0.16, 0.18), Vector3(c.x, y0 + h - 0.18, z + t + i), mat("ladder", Color("#7a6a58"))))
	var l := OmniLight3D.new(); l.light_color = Color(o.get("light", Color("#ffc888"))); l.light_energy = 1.1
	l.omni_range = maxf(iw, idp) + 2.5; l.position = c + Vector3(0, h - 0.7, 0); n.add_child(l)


## a rectangle with a rectangular hole cut out of it: the pieces left (up to four), none of them overlapping
static func rect_minus(r: Rect2, hole: Rect2) -> Array:
	var h := r.intersection(hole)
	if h.size.x <= 0.001 or h.size.y <= 0.001: return [r]
	var out: Array = []
	if h.position.y > r.position.y: out.append(Rect2(r.position.x, r.position.y, r.size.x, h.position.y - r.position.y))
	if h.end.y < r.end.y: out.append(Rect2(r.position.x, h.end.y, r.size.x, r.end.y - h.end.y))
	if h.position.x > r.position.x: out.append(Rect2(r.position.x, h.position.y, h.position.x - r.position.x, h.size.y))
	if h.end.x < r.end.x: out.append(Rect2(h.end.x, h.position.y, r.end.x - h.end.x, h.size.y))
	return out


## a solid block on the ground rectangle (x0, z0)-(x1, z1) from ya to yb with a doorway notched into its `side` face:
## gap wide, `depth` deep, open up to `top` (top < 0: open all the way up, as for a footing)
static func _notched(n: Node3D, x0: float, z0: float, x1: float, z1: float, ya: float, yb: float, side: String, gap: float, depth: float, top: float, m: Material) -> void:
	var full := Rect2(x0, z0, x1 - x0, z1 - z0)
	var cx := (x0 + x1) / 2.0; var cz := (z0 + z1) / 2.0
	var hole := Rect2()
	match side:
		"s": hole = Rect2(cx - gap / 2.0, z1 - depth, gap, depth)
		"n": hole = Rect2(cx - gap / 2.0, z0, gap, depth)
		"e": hole = Rect2(x1 - depth, cz - gap / 2.0, depth, gap)
		_: hole = Rect2(x0, cz - gap / 2.0, depth, gap)
	for q: Rect2 in rect_minus(full, hole):
		_box(n, Vector3(q.size.x, yb - ya, q.size.y), Vector3(q.position.x + q.size.x / 2.0, (ya + yb) / 2.0, q.position.y + q.size.y / 2.0), m)
	if top >= 0.0 and ya + top < yb:   # the wall carries on over the doorway
		_box(n, Vector3(hole.size.x, yb - ya - top, hole.size.y), Vector3(hole.position.x + hole.size.x / 2.0, (ya + top + yb) / 2.0, hole.position.y + hole.size.y / 2.0), m)
