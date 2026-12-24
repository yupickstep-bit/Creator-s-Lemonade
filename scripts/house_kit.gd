class_name HouseKit
## One house, built properly: stone footing, timber-framed plaster walls, a pitched roof of two tiled slopes with
## eaves and plastered gable ends, a planked door in a frame, shuttered windows, a chimney. Every town that used to
## put up a bare box with a pyramid on it (Lower Aldmoor, Aldmoor's shops, the road towns, the kingdom capitals) calls
## this instead, so they all share the pack's worn dark-fantasy surfaces (scripts/art.gd). Pure dressing: it adds
## no collision and no gameplay; callers keep their own door spots and solid boxes.
## Open houses (owner, 21 Dec 2026: working townsfolk indoors): o.hollow builds four walls a tile thick with a doorway
## you walk through (one tile wide on an odd span, two on an even one), the door leaves open inside, a planked floor and
## ceiling and a lamp. `open_cells` says which tiles are wall and which are floor, for the caller's own collision.
## Thin walls (task 59, walk-in interiors): o.wall_t under 1 builds the open house's walls that thick (0.3 timber, 0.5
## stone) round a doorway o.gap wide; o.leaf = false leaves the fixed open leaves out (Interiors hangs hinged ones);
## o.glass cuts real window holes with glass in the door's wall; the ceiling sits at o.ceil (h0). `wall_rects` is the one
## source for the walls drawn here and the solid boxes Interiors registers. Callers with wall_t 1.0 get what they always had.

const SIDES := {"s": Vector2(0, 1), "n": Vector2(0, -1), "e": Vector2(1, 0), "w": Vector2(-1, 0)}
const SHUTTERS := ["#3d4a56", "#5a2e28", "#3c4a38", "#4a3d50", "#6a5530"]   # worn paint, not toy colours

static var _mats := {}


## a pack surface mapped in the piece's own space (so beams and tile courses sit the same on every house)
## world = true: projected in world space, so walls, footings and gables that meet carry on one texture (ArchKit)
static func mat(key: String, tint := Color.WHITE, world := false) -> Material:
	var k := "%s|%s|%s|%s" % [key, tint, Art.tier(), world]   # not to_html: tints may go over 1
	if _mats.has(k): return _mats[k]
	var m: Material = null
	var path: String = Art.PBR.get(key, key)
	if path.begins_with("yorn/"): m = YornKingdoms.material(path.get_file(), tint, world)   # the Yornlands' own stone, slate, plaster and thatch
	elif path.contains("/"): m = Art.pack_material(path, tint, true, world)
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
	mi.mesh = bm; mi.material_override = m; mi.position = pos; mi.rotation.y = ry; stand(mi); par.add_child(mi)
	return mi


## the wood sets, whose boards run across: how many metres down the tile the middle of one board lies
const BOARDS := {"planks": 0.62, "dark_planks": 0.88, "old_timber": 0.52}
static var _stood := {}   # a wood -> its twin for beams; a beam's size -> its mesh

## a long wooden box with its grain along it: a wall's boards run across, which made a post look like a stack of blocks.
## Every _box helper calls this; any other shape or stuff stays as it is
static func stand(mi: MeshInstance3D) -> void:
	var s: Vector3 = (mi.mesh as BoxMesh).size; var m := mi.material_override as StandardMaterial3D
	var ax := 1 if s.y >= 3.0 * maxf(s.x, s.z) else (2 if s.z >= 3.0 * maxf(s.x, s.y) else 0)   # lying along x it is right already
	if ax == 0 or m == null or m.albedo_texture == null: return
	var at: float = BOARDS.get(m.albedo_texture.resource_path.get_base_dir().get_base_dir().get_file(), 0.0)
	if at == 0.0: return
	if not _stood.has(m):
		var t: StandardMaterial3D = m.duplicate(); t.uv1_triplanar = false; _stood[m] = t
	mi.material_override = _stood[m]
	var k := "%s %s" % [s, at]
	if not _stood.has(k):
		var A := (mi.mesh as BoxMesh).get_mesh_arrays(); var P: PackedVector3Array = A[Mesh.ARRAY_VERTEX]; var N: PackedVector3Array = A[Mesh.ARRAY_NORMAL]; var U := PackedVector2Array()
		for i in P.size():
			var nx := N[i].abs().max_axis_index()
			U.append(Vector2(P[i][(ax + 1) % 3], P[i][(ax + 2) % 3] + at) if nx == ax else Vector2(P[i][ax], P[i][3 - nx - ax] + at))
		A[Mesh.ARRAY_TEX_UV] = U; A[Mesh.ARRAY_TANGENT] = null
		var am := ArrayMesh.new(); am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, A)
		var st := SurfaceTool.new(); st.create_from(am, 0); st.generate_tangents(); am = st.commit(); am.set_meta("box", s); _stood[k] = am
	mi.mesh = _stood[k]


static var _lantern: ArrayMesh = null

## a small lantern (doors, street posts): a dim flame between an iron foot and cap; `at` is its middle. One mesh for all
static func lantern(par: Node3D, at: Vector3) -> void:
	if _lantern == null:
		var gl := StandardMaterial3D.new(); gl.albedo_color = Color("#ffcf80"); gl.emission_enabled = true; gl.emission = Color("#a8641c"); gl.emission_energy_multiplier = 1.4
		var iron := mat("world/iron", Color(0.34, 0.32, 0.3))
		var P := [[Vector3(0.13, 0.2, 0.13), Vector3.ZERO], [Vector3(0.24, 0.04, 0.24), Vector3(0, -0.12, 0)], [Vector3(0.26, 0.05, 0.26), Vector3(0, 0.13, 0)], [Vector3(0.12, 0.06, 0.12), Vector3(0, 0.18, 0)]]
		for cx in [-0.09, 0.09]:
			for cz in [-0.09, 0.09]: P.append([Vector3(0.02, 0.22, 0.02), Vector3(cx, 0, cz)])
		_lantern = ArrayMesh.new()
		for part in [[P.slice(0, 1), gl], [P.slice(1), iron]]:
			var st := SurfaceTool.new()
			for b in part[0]:
				var bm := BoxMesh.new(); bm.size = b[0]; st.append_from(bm, 0, Transform3D(Basis(), b[1]))
			st.commit(_lantern); _lantern.surface_set_material(_lantern.get_surface_count() - 1, part[1])
	var mi := MeshInstance3D.new(); mi.mesh = _lantern; mi.position = at; par.add_child(mi); _small(mi)


## a fire bowl on a stone foot, its light flickering (the castle forecourt, the Titans' arenas); `at` is the ground under it
static func brazier(par: Node3D, at: Vector3, reach := 6.5, stone := "world/town_stone") -> void:
	var iron := mat("world/iron", Color(0.38, 0.37, 0.36))
	var coal := StandardMaterial3D.new(); coal.albedo_color = Color("#ff7a2a"); coal.emission_enabled = true; coal.emission = Color("#ff5a10"); coal.emission_energy_multiplier = 2.4
	_box(par, Vector3(0.7, 0.5, 0.7), at + Vector3(0, 0.25, 0), ArchKit.mat(stone, Color("#c8c0b0")))
	_box(par, Vector3(0.86, 0.1, 0.86), at + Vector3(0, 0.55, 0), ArchKit.mat(stone, Color("#e4dccc")))
	for q in [[0.07, 0.1, 0.5, 0.85, iron], [0.38, 0.16, 0.26, 1.23, iron], [0.33, 0.33, 0.04, 1.36, coal]]:   # stem, bowl, embers
		var mi := MeshInstance3D.new(); var cm := CylinderMesh.new(); cm.top_radius = q[0]; cm.bottom_radius = q[1]; cm.height = q[2]; cm.radial_segments = 16; mi.mesh = cm
		mi.material_override = q[4]; mi.position = at + Vector3(0, q[3], 0); par.add_child(mi)
	var fl := Dungeon.flame(0.62); fl.position = at + Vector3(0, 1.62, 0); par.add_child(fl)
	var l := OmniLight3D.new(); l.light_color = Color("#ff9a4a"); l.light_energy = 1.4; l.omni_range = reach; l.omni_attenuation = 1.4
	l.position = at + Vector3(0, 1.9, 0); l.set_meta("flicker", at.z); l.add_to_group("torch"); par.add_child(l)


## the Crafting Table: a smith's workbench with his tools on it and an anvil on its stump beside it, `w` wide, its front
## to +z turned by `ry` (Aldmoor's plaza, the kingdoms)
static func craft_table(par: Node3D, at: Vector3, w: float, ry := 0.0) -> void:
	var T := Transform3D(Basis(Vector3.UP, ry), at - Vector3(0, HomeKit.FLOOR, 0))
	Interiors.furniture(par, [{"k": "workbench", "size": Vector3(w - 0.8, 0.9, 0.7), "xf": T.translated_local(Vector3(-0.4, 0, 0)), "top": "smith"},
		{"k": "anvil", "size": Vector3(0.63, 0.76, 0.4), "xf": T.translated_local(Vector3(w / 2.0 - 0.36, 0, 0.05))}])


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
	var timber := mat("ladder", Color(str(st.get("timber", "#8a7a68"))))
	var own: bool = st.has("wall")   # a people that builds in stuff of its own (the Yornlands' two crowns)
	if own: foot = ArchKit.smat(st, "stone"); walls = foot if stone else mat(str(st.wall), Color(str(st.wall_tint)), true)
	var rk: Array = [o.roof_key, o.get("roof_tint", Color.WHITE)] if o.has("roof_key") else roof_for(o.get("roof", Color("#8a3a22")))
	if not o.has("roof_key") and not stone and str(st.get("roof", "")) != "": rk = [str(st.roof), Color(st.get("roof_tint", "#ffffff"))]
	var roofm := mat(str(rk[0]), rk[1])
	var side: String = o.get("door", "s")
	var hollow: bool = o.get("hollow", false)
	var wt: float = float(o.get("wall_t", WALL_T)) if hollow else WALL_T
	var gap := 0.0
	var recess: float = 0.0 if hollow else float(o.get("recess", 0.0))   # a doorway cut this deep into a solid house (DoorKit builds the passage in it)
	var rw: float = float(o.get("recess_w", 1.6)); var rh: float = float(o.get("recess_h", 2.2))
	var dh: float = o.get("door_h", 2.4 if stone else 2.0)
	if hollow: gap = _open_walls(n, x, z, w, d, y0, h, side, walls, dh, wt, float(o.get("gap", 0.0)), o.get("glass", false) and o.get("windows", true), h0 * 0.6)
	elif recess > 0.0: _notched(n, x, z, x + w, z + d, y0, y0 + h, side, rw, recess, rh, walls)
	else: _box(n, Vector3(w, h, d), Vector3(cx, y0 + h / 2.0, cz), walls)
	var fh: float = o.get("foot_h", 0.45)   # the footing's height (a house built against another takes a lower one, so their tops don't share a plane)
	if recess > 0.0: _notched(n, x - 0.16, z - 0.16, x + w + 0.16, z + d + 0.16, y0 - 0.025, y0 - 0.025 + fh, side, rw, recess + 0.16, -1.0, foot)
	elif not hollow: _box(n, Vector3(w + 0.32, fh, d + 0.32), Vector3(cx, y0 - 0.025 + fh / 2.0, cz), foot)   # sunk a little, so slopes don't show a gap
	else:   # an open house's footing runs under its walls only, not across the room or the doorway
		# its doorway is cut a finger wider than the wall's, so the two jamb faces never share a plane; the side strips
		# run between the end strips, so no two strips overlap at a corner
		var gp := gap + 0.04
		var fi := minf(0.5, wt - 0.05)   # the footing's inner edge stays inside the wall
		var fr := {"n": [x - 0.16, z - 0.16, x + w + 0.16, z + fi], "s": [x - 0.16, z + d - fi, x + w + 0.16, z + d + 0.16],
			"w": [x - 0.16, z + fi, x + fi, z + d - fi], "e": [x + w - fi, z + fi, x + w + 0.16, z + d - fi]}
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
	var dw := 1.5 if stone else 1.1
	if hollow: dw = gap
	# the leaf and its frame stand proud of the footing, which would otherwise run across the doorway
	if recess > 0.0: pass   # the caller stands its own double doors in the doorway (DoorKit.model)
	elif not hollow: _small(_box(n, Vector3(dw, dh, 0.1), Vector3(fx + nv.x * 0.13, y0 + dh / 2.0, fz + nv.y * 0.13), mat("door"), ry), false)
	elif o.get("leaf", true):   # the leaves stand open inside, flat against the wall either side of the doorway
		var inner: float = (d if side in ["n", "s"] else w) / 2.0 - wt - 0.06
		var sides: Array = [-1.0] if gap < 1.5 else [-1.0, 1.0]
		for s: float in sides:
			var lc := Vector3(cx + nv.x * inner + ux * s * (gap / 2.0 + 0.47), y0 + dh / 2.0, cz + nv.y * inner + uz * s * (gap / 2.0 + 0.47))
			_small(_box(n, Vector3(0.92, dh, 0.08), lc, mat("door"), ry), false)
	if recess <= 0.0:
		_small(_box(n, Vector3(dw + 0.34, 0.18, 0.22), Vector3(fx + nv.x * 0.13, y0 + dh + 0.09, fz + nv.y * 0.13), timber, ry))
		# the posts stand a finger into the doorway (their inner faces proud of the wall's jamb and the footing's, not in their plane)
		for s: float in [-1.0, 1.0]: _small(_box(n, Vector3(0.16, dh, 0.22), Vector3(fx + nv.x * 0.13 + ux * s * (dw / 2.0 + 0.06), y0 + dh / 2.0, fz + nv.y * 0.13 + uz * s * (dw / 2.0 + 0.06)), timber, ry))
		_box(n, Vector3(dw + 0.6, 0.16, 0.5), Vector3(fx + nv.x * 0.25, y0 + 0.02, fz + nv.y * 0.25), foot, ry)   # the step
	if hollow: _room(n, x, z, w, d, y0, minf(h, float(o.get("ceil", h0))), o, wt)
	if hollow and wt < WALL_T:   # a thin wall's doorway gets a timber sill, 2 cm proud of the floor planks (never in their plane)
		var sl := _box(n, Vector3(gap + 0.02, 0.08, wt + 0.04) if side in ["n", "s"] else Vector3(wt + 0.04, 0.08, gap + 0.02),
			Vector3(fx - nv.x * wt / 2.0, y0 + 0.04, fz - nv.y * wt / 2.0), mat("wood", Color("#7a6248")))
		sl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if o.get("lamp", true):
		# it hangs over the door, clear of the windows either side
		var lp := Vector3(fx + nv.x * 0.42, y0 + dh + 0.36, fz + nv.y * 0.42)
		_small(_box(n, Vector3(0.05, 0.05, 0.44), Vector3(fx + nv.x * 0.22, lp.y + 0.2, fz + nv.y * 0.22), mat("trim"), ry))
		lantern(n, lp)
	# windows on the door's wall, either side, with shutters
	var span := w if side in ["n", "s"] else d
	if o.get("windows", true) and span >= 4.0 and not (hollow and o.get("glass", false)):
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
		# its foot 17 cm under the eaves: inside the wall plate (2.8..3.0 on a 3 m house), never in the plane of its underside
		# (a house you walk into: inside its ceiling boards, not showing under them)
		var dn := 0.05 if hollow else 0.17
		_box(n, Vector3(0.7, rise + 0.8 + dn, 0.7), Vector3(cx + cp.x, y0 + h - dn + (rise + 0.8 + dn) / 2.0, cz + cp.z), foot if own else mat("castle", Color("#7a746c"), true))
		_box(n, Vector3(0.86, 0.14, 0.86), Vector3(cx + cp.x, y0 + h + rise + 0.82, cz + cp.z), foot)
	if hollow and o.get("glass", false) and o.get("windows", true) and span >= 4.0: _glass_windows(n, fx, fz, nv, ry, ux, uz, span, y0 + h0 * 0.6, wt, st)
	ArchKit.house(n, {"x": x, "z": z, "w": w, "d": d, "y0": y0, "h": h, "h0": h0, "side": side, "stone": stone, "hollow": hollow, "wall_t": wt,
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


## the walls of an open house as rectangles on the ground: [x0, z0, x1, z1, side], t thick, the door's wall in two
## pieces either side of a doorway `gap` wide (gap <= 0: gap_of). The one source for drawn and solid walls.
static func wall_rects(x: float, z: float, w: float, d: float, side: String, t: float = WALL_T, gap: float = 0.0) -> Array:
	if gap <= 0.0: gap = gap_of(w, d, side)
	var cx := x + w / 2.0; var cz := z + d / 2.0
	var R := {"n": [x, z, x + w, z + t], "s": [x, z + d - t, x + w, z + d], "w": [x, z + t, x + t, z + d - t], "e": [x + w - t, z + t, x + w, z + d - t]}
	var out: Array = []
	for k in R:
		var r: Array = R[k]
		if k != side: out.append([r[0], r[1], r[2], r[3], k]); continue
		if k in ["n", "s"]:
			out.append([r[0], r[1], cx - gap / 2.0, r[3], k]); out.append([cx + gap / 2.0, r[1], r[2], r[3], k])
		else:
			out.append([r[0], r[1], r[2], cz - gap / 2.0, k]); out.append([r[0], cz + gap / 2.0, r[2], r[3], k])
	return out


## where the glass windows go in the door's wall: offsets along it from the doorway's middle
static func window_offsets(span: float) -> Array:
	return [-span * 0.31, span * 0.31] if span >= 4.0 else []


const WIN_W := 0.7
const WIN_H := 0.85


## four walls t thick (a tile by default), the door's wall split round the doorway with a lintel over it; returns the
## doorway's width. glass: the door's wall also has its two windows cut out (_glass_windows fills them).
static func _open_walls(n: Node3D, x: float, z: float, w: float, d: float, y0: float, h: float, side: String, walls: Material, dh: float,
		t: float = WALL_T, gap: float = 0.0, glass := false, win_y := 1.8) -> float:
	if gap <= 0.0: gap = gap_of(w, d, side)
	var cx := x + w / 2.0; var cz := z + d / 2.0
	var along_d: bool = side in ["n", "s"]
	var c: float = cx if along_d else cz
	var wy0 := 0.0; var wy1 := 0.0; var holes: Array = []
	if glass:
		var span := w if along_d else d
		wy0 = win_y - WIN_H / 2.0; wy1 = win_y + WIN_H / 2.0
		for off: float in window_offsets(span): holes.append([c + off - WIN_W / 2.0, c + off + WIN_W / 2.0])
	for r: Array in wall_rects(x, z, w, d, side, t, gap):
		if r[4] != side:
			_box(n, Vector3(r[2] - r[0], h, r[3] - r[1]), Vector3((r[0] + r[2]) / 2.0, y0 + h / 2.0, (r[1] + r[3]) / 2.0), walls)
			continue
		var along_x: bool = along_d
		var a0: float = r[0] if along_x else r[1]; var a1: float = r[2] if along_x else r[3]
		var b0: float = r[1] if along_x else r[0]; var b1: float = r[3] if along_x else r[2]
		var segs: Array = []   # [from, to, y_from, y_to] along the wall
		var tt := a0
		for hw: Array in holes:
			if hw[0] < a0 or hw[1] > a1: continue
			segs.append([tt, hw[0], 0.0, h]); segs.append([hw[0], hw[1], 0.0, wy0]); segs.append([hw[0], hw[1], wy1, h]); tt = hw[1]
		segs.append([tt, a1, 0.0, h])
		for seg in segs:
			var ln: float = seg[1] - seg[0]; var ht: float = seg[3] - seg[2]
			if ln <= 0.01 or ht <= 0.01: continue
			var mid: float = (seg[0] + seg[1]) / 2.0; var yc: float = y0 + (seg[2] + seg[3]) / 2.0
			if along_x: _box(n, Vector3(ln, ht, b1 - b0), Vector3(mid, yc, (b0 + b1) / 2.0), walls)
			else: _box(n, Vector3(b1 - b0, ht, ln), Vector3((b0 + b1) / 2.0, yc, mid), walls)
	# the lintel over the doorway
	var R0: Array = wall_rects(x, z, w, d, side, t, gap).filter(func(q): return q[4] == side)[0]
	var bb0: float = R0[1] if along_d else R0[0]; var bb1: float = R0[3] if along_d else R0[2]
	if h - dh > 0.01:
		if along_d: _box(n, Vector3(gap, h - dh, bb1 - bb0), Vector3(c, y0 + (dh + h) / 2.0, (bb0 + bb1) / 2.0), walls)
		else: _box(n, Vector3(bb1 - bb0, h - dh, gap), Vector3((bb0 + bb1) / 2.0, y0 + (dh + h) / 2.0, c), walls)
	holes = holes.map(func(q): return [q[0], q[1], wy0, wy1]); holes.append([c - gap / 2.0, c + gap / 2.0, 0.0, dh])
	_occluder(n, x, z, w, d, y0, h, side, t, holes)
	return gap


## what the walls hide from someone in the room (Interiors.frame shows it only while you are in there, so nothing changes out
## in the street): without it the whole town was drawn behind them. A sheet in the middle of each wall, ending a hand's
## breadth short of the doorway and the windows (openings of the door's wall: [from, to, low, high])
static func _occluder(n: Node3D, x: float, z: float, w: float, d: float, y0: float, h: float, side: String, t: float, openings: Array) -> void:
	var V := PackedVector3Array(); var I := PackedInt32Array(); var e := 0.1
	openings.sort_custom(func(a, b): return a[0] < b[0])
	for k: String in ["n", "s", "w", "e"]:
		var ax: bool = k in ["n", "s"]
		var m: float = {"n": z + t / 2.0, "s": z + d - t / 2.0, "w": x + t / 2.0, "e": x + w - t / 2.0}[k]
		var at: float = x if ax else z; var end: float = x + w if ax else z + d
		var P: Array = []   # [from, to, low, high]
		for q: Array in openings if k == side else []:
			P.append([at, q[0] - e, 0.0, h]); P.append([q[0] - e, q[1] + e, 0.0, q[2] - e]); P.append([q[0] - e, q[1] + e, q[3] + e, h]); at = q[1] + e
		P.append([at, end, 0.0, h])
		for q: Array in P:
			if q[1] <= q[0] or q[3] <= q[2]: continue
			var i := V.size()
			for c: Vector2 in [Vector2(q[0], q[2]), Vector2(q[1], q[2]), Vector2(q[1], q[3]), Vector2(q[0], q[3])]: V.append(Vector3(c.x, y0 + c.y, m) if ax else Vector3(m, y0 + c.y, c.x))
			I.append_array([i, i + 1, i + 2, i, i + 2, i + 3])
	var oc := ArrayOccluder3D.new(); oc.set_arrays(V, I)
	var o := OccluderInstance3D.new(); o.occluder = oc; o.visible = false; o.add_to_group("walls_hide"); n.add_child(o)


## glass in the window holes of the door's wall (o.glass): a pane in the middle of the wall's thickness, a timber frame
## proud of the outer face, shutters either side, a sill
static func _glass_windows(n: Node3D, fx: float, fz: float, nv: Vector2, ry: float, ux: float, uz: float, span: float, wy: float, t: float, st: Dictionary) -> void:
	if not _mats.has("_glass"):
		var gm := StandardMaterial3D.new(); gm.albedo_color = Color(0.55, 0.62, 0.66, 0.35); gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		gm.roughness = 0.08; gm.metallic = 0.2; gm.cull_mode = BaseMaterial3D.CULL_DISABLED
		_mats["_glass"] = gm
	var timber := mat("ladder", Color("#8a7a68"))
	var shc := Color(SHUTTERS[int(absf(fx * 7.0 + fz * 3.0)) % SHUTTERS.size()])
	var shut := mat("door", shc.lightened(0.35))
	for off: float in window_offsets(span):
		var px: float = fx + ux * off; var pz: float = fz + uz * off
		var mid := Vector3(px - nv.x * t / 2.0, wy, pz - nv.y * t / 2.0)
		var pane := _box(n, Vector3(WIN_W, WIN_H, 0.02), mid, _mats["_glass"], ry); pane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_small(_box(n, Vector3(0.05, WIN_H, 0.06), mid, timber, ry))
		_small(_box(n, Vector3(WIN_W, 0.05, 0.06), mid, timber, ry))
		var o2 := Vector3(px + nv.x * 0.05, wy, pz + nv.y * 0.05)
		for s2: float in [-1.0, 1.0]: _small(_box(n, Vector3(0.3, 0.92, 0.06), o2 + Vector3(ux, 0, uz) * s2 * 0.52, shut, ry))
		_small(_box(n, Vector3(0.9, 0.1, 0.2), Vector3(px + nv.x * 0.08, wy - 0.5, pz + nv.y * 0.08), timber, ry))
		ArchKit.window(n, Vector3(px + nv.x * 0.05, wy, pz + nv.y * 0.05), ry, st)


## the room inside an open house: planked floor and ceiling, a warm lamp
static func _room(n: Node3D, x: float, z: float, w: float, d: float, y0: float, h: float, o: Dictionary, t: float = WALL_T) -> void:
	var iw := w - t * 2.0; var idp := d - t * 2.0
	var c := Vector3(x + w / 2.0, y0, z + d / 2.0)
	var planks: Material = o.get("floor", mat("wood", Color("#a08868")))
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
