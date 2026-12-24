class_name ArchKit
extends RefCounted
## The architecture pass (owner, 21 Dec 2026: "make things look more architectural"): stonework and trim that dress
## what the game already builds, without moving a wall or a solid tile. Pieces are the project's own models
## (tools/art_kit/scripts/arch_kit.py -> assets/models/arch: columns, pilasters, arches, cornices, plinths, quoins,
## window surrounds, dormers, finials, tower caps, battlements, merlons, buttresses), wearing each
## kingdom's own texture sets (data/arch.json `styles`). Every surface is projected in world space (triplanar), so
## pieces that meet carry on one texture with no seam, smear or stretch.
## What each quality setting draws is data (arch.json `levels`): Potato keeps only the cheap parts (skirting in
## dungeons, kerbs, towers) and the low models; Ultra adds finials and ceiling ribs.
## Users: HouseKit (trim, rooflines, dormers, turrets, parapets), Dungeon.build (skirting, cornice, door arches,
## pilasters, ribs), RealmWorld (towers, gate arches, merlons, buttresses, kerbed streets, the paved plaza),
## Town (Aldmoor's corner towers and wall mouldings), Structs' kit (column bases and capitals, string courses).
## Looks only: nothing here adds collision or touches a save.

const DIR := "res://assets/models/arch/"
static var D := {}
static var style_now := ""        # set by whoever is building a town (RealmWorld, Roads): HouseKit dresses in it
static var _mats := {}
static var _meshes := {}
static var _raw := {}


static func data() -> Dictionary:
	if D.is_empty():
		var f := FileAccess.open("res://data/arch.json", FileAccess.READ)
		var d = JSON.parse_string(f.get_as_text()) if f != null else null
		D = d if d is Dictionary else {"levels": {}, "styles": {}, "lands": {}}
	return D


static func quality() -> String:
	return str(Settings.val("quality"))


## what this quality setting draws: a key of arch.json `levels` (false when unknown)
static func on(key: String) -> bool:
	var L: Dictionary = data().levels.get(quality(), data().levels.get("full", {}))
	return bool(L.get(key, false))


static func lo() -> bool:
	return str(data().levels.get(quality(), {}).get("models", "hi")) == "lo"


## a style by id ("" = the one being built now, else Aldmoor's); always has every key of aldmoor's
static func style(id := "") -> Dictionary:
	if id == "": id = style_now
	var S: Dictionary = data().styles
	var base: Dictionary = S.get("aldmoor", {})
	if id == "" or not S.has(id): return base
	var r: Dictionary = base.duplicate(); r.merge(S[id], true); r.id = id
	return r


static func style_of_land(bk: String) -> String:
	return str(data().lands.get(bk, "aldmoor"))


## a texture set at the current quality, projected in world space; falls back to the old castle stone
static func mat(set_path: String, tint := Color.WHITE) -> Material:
	var k := "%s|%s|%s" % [set_path, tint.to_html(), Art.tier()]
	if _mats.has(k): return _mats[k]
	var m: Material = YornKingdoms.material(set_path.get_file(), tint) if set_path.begins_with("yorn/") else Art.pack_material(set_path, tint, true, true)
	if m == null: m = Art.surface("castle", tint, 0.5)
	_mats[k] = m
	return m


static func smat(st: Dictionary, slot: String) -> Material:
	match slot:
		"stone": return mat(str(st.stone), Color(st.stone_tint))
		"roof": return mat(str(st.cap_roof), Color(st.cap_tint))
		"iron": return mat("world/iron", Color(0.55, 0.55, 0.6))
		"gold": return mat("world/gold", Color.WHITE)
		"glass":
			if not _mats.has("_glass"):
				var gm := StandardMaterial3D.new(); gm.albedo_color = Color("#1c222a"); gm.roughness = 0.25; gm.metallic = 0.3
				gm.emission_enabled = true; gm.emission = Color("#8a5a20"); gm.emission_energy_multiplier = 0.35
				_mats["_glass"] = gm
			return _mats["_glass"]
	return mat(str(st.trim), Color(st.trim_tint))


## the model file's mesh (the low one where this quality asks for it and there is one)
static func raw_mesh(id: String) -> Mesh:
	var want := id + "_lo" if lo() and ResourceLoader.exists(DIR + id + "_lo.glb") else id
	if _raw.has(want): return _raw[want]
	var m: Mesh = null
	var p := DIR + want + ".glb"
	if ResourceLoader.exists(p):
		var ps = load(p)
		if ps is PackedScene:
			var n: Node = ps.instantiate()
			for c in n.find_children("*", "MeshInstance3D", true, false):
				m = (c as MeshInstance3D).mesh; break
			n.free()
	_raw[want] = m
	return m


## the piece's mesh dressed in a style: a copy whose surfaces carry the style's materials (so MultiMesh can use it)
static func mesh(id: String, st: Dictionary) -> Mesh:
	var k := "%s|%s|%s|%s" % [id, st.get("id", "aldmoor"), Art.tier(), lo()]
	if _meshes.has(k): return _meshes[k]
	var src := raw_mesh(id)
	var out: Mesh = null
	if src != null:
		out = src.duplicate()
		for s in out.get_surface_count():
			var sm := out.surface_get_material(s)
			var nm := str(sm.resource_name).to_lower().get_slice(".", 0) if sm != null else "stone"
			out.surface_set_material(s, smat(st, nm))
	_meshes[k] = out
	return out


## one piece; xf places it (origin at its foot, facing +Z). small: trim that casts no shadow and fades out far off
static func piece(par: Node3D, id: String, st: Dictionary, xf: Transform3D, small := true) -> MeshInstance3D:
	var m := mesh(id, st)
	if m == null: return null
	var mi := MeshInstance3D.new(); mi.mesh = m; mi.transform = xf; par.add_child(mi)
	if small: _small(mi)
	return mi


static func _small(gi: GeometryInstance3D) -> void:
	gi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	gi.visibility_range_end = float(data().get("trim_fade", 80.0)); gi.visibility_range_end_margin = 8.0


## many copies of one mesh in one draw (merlons, kerbs, skirting)
static func multi(par: Node3D, m: Mesh, xfs: Array, mat_over: Material = null, small := true) -> MultiMeshInstance3D:
	if m == null or xfs.is_empty(): return null
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = m; mm.instance_count = xfs.size()
	for i in xfs.size(): mm.set_instance_transform(i, xfs[i])
	var mi := MultiMeshInstance3D.new(); mi.multimesh = mm
	if mat_over != null: mi.material_override = mat_over
	par.add_child(mi)
	if small: mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


static func box_mesh(size: Vector3) -> BoxMesh:
	var b := BoxMesh.new(); b.size = size; return b


static func xf(pos: Vector3, yaw := 0.0, s := Vector3.ONE) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, yaw).scaled(s), pos)


## a stable 0..1 number for a place (so every visit builds the same look; never the global dice)
static func h01(a: float, b: float, salt := 0) -> float:
	return float(hash(Vector3i(roundi(a * 10.0), roundi(b * 10.0), salt)) & 0xFFFF) / 65535.0


# ------------------------------------------------------------------------------------------------- houses

## a house's roofline before HouseKit builds it: returns {h, rise, roof_key?, storey} for the style and the place
static func roofline(x: float, z: float, w: float, d: float, h: float, rise: float, o: Dictionary, st: Dictionary) -> Dictionary:
	var R: Dictionary = data().get("roofline", {})
	var r := {"h": h, "rise": rise, "storey": false}
	if o.has("rise"): return r   # the caller chose it (the keeps)
	var v := h01(x, z, 11) * 2.0 - 1.0
	r.rise = clampf(rise * float(st.get("rise_k", 1.0)) * (1.0 + v * float(R.get("rise_var", 0.2))), 0.5, 4.2)
	if (not o.get("hollow", false) or float(o.get("wall_t", 1.0)) < 1.0) and not o.get("stone", false) and float(o.get("h", 3.0)) <= 3.0 and w * d >= float(R.get("storey_min_area", 28.0)) \
		and h01(x, z, 12) < float(R.get("storey_chance", 0.35)):
		r.h = h + float(R.get("storey_h", 1.1)); r.storey = true
	return r


## everything ArchKit adds to one house once HouseKit has built it. H: {x, z, w, d, y0, h, h0, side, stone, hollow,
## R (the roof frame), long, short, rise, along_x, storey}
static func house(n: Node3D, H: Dictionary, st: Dictionary) -> void:
	var x: float = H.x; var z: float = H.z; var w: float = H.w; var d: float = H.d; var y0: float = H.y0; var h: float = H.h
	var stone: bool = H.stone or str(st.frames) == "stone"
	if H.storey and not H.stone:   # a jettied upper storey: a timber band where the floor runs
		var tb := HouseKit.mat("ladder", Color("#8a7a68"))
		var bi := MeshInstance3D.new(); bi.mesh = box_mesh(Vector3(w + 0.14, 0.18, d + 0.14)); bi.material_override = tb
		bi.position = Vector3(x + w / 2.0, y0 + float(H.h0), z + d / 2.0); n.add_child(bi); _small(bi)
	if not on("house_trim"): return
	var trim := smat(st, "trim")
	# quoins up every corner of a stone-dressed house
	if stone and str(st.quoins) != "":
		var qt := minf(1.0, (float(H.get("wall_t", 1.0)) - 0.012) / 0.33) if H.hollow else 1.0   # a corner stone is 33 cm deep: kept inside a thin wall, not out in the room
		var qs := Vector3(qt, h / 3.0, qt)
		for c in [[x, z, 0.0], [x + w, z, -PI / 2.0], [x + w, z + d, PI], [x, z + d, PI / 2.0]]:
			piece(n, "quoin", st, xf(Vector3(c[0], y0, c[1]), c[2], qs))
	# a cornice along both eaves under the roof
	var Rn: Node3D = H.R
	var long: float = H.long; var short: float = H.short
	var cm := mesh("cornice", st)
	if cm != null:
		for s: float in [-1.0, 1.0]:
			var p := Vector3(0, -0.27, s * short / 2.0)
			var mi := MeshInstance3D.new(); mi.mesh = cm
			mi.transform = Transform3D(Basis(Vector3.UP, 0.0 if s > 0 else PI).scaled(Vector3(long + 0.3, 1, 1)), p)
			Rn.add_child(mi); _small(mi)
	# parapets: a crenellated top along the eaves (Cindergate, Sandhaven)
	if bool(st.get("parapet", false)) and on("merlons"):
		var mm := mesh("merlon", st)
		var xfs: Array = []
		for s: float in [-1.0, 1.0]:
			var k := 0.0
			while k <= long - 0.6:
				xfs.append(Transform3D(Basis(Vector3.UP, 0.0 if s > 0 else PI).scaled(Vector3(0.7, 0.7, 0.6)), Vector3(-long / 2.0 + 0.4 + k, -0.02, s * (short / 2.0 - 0.12))))
				k += 1.2
		var mmi := multi(Rn, mm, xfs)
		if mmi: _small(mmi)
	var rise: float = H.rise
	# dormers on the slope that faces the street (Full and up), only where the roof is tall enough to take one
	if on("dormers") and short >= 5.0 and rise >= 1.55 and long >= 5.0:
		var nd := 2 if long >= 9.0 else 1
		var sd := 1.0 if h01(x, z, 13) < 0.5 else -1.0
		var dz := short / 2.0 - 0.75
		var yb := rise * (1.0 - dz / (short / 2.0)) - 0.12
		for i in nd:
			var px := 0.0 if nd == 1 else (-1.0 if i == 0 else 1.0) * long * 0.22
			piece(Rn, "dormer", st, Transform3D(Basis(Vector3.UP, 0.0 if sd > 0 else PI).scaled(Vector3(0.85, 0.85, 0.85)), Vector3(px, yb, sd * dz)), false)
	# finials on both gables (Ultra)
	if on("finials"):
		for s: float in [-1.0, 1.0]: piece(Rn, "finial", st, xf(Vector3(s * (long / 2.0 + 0.38), rise + 0.12, 0)))
	# a corner turret on the bigger houses of a towered style (Full and up)
	if on("dormers") and bool(st.get("turret", false)) and (not H.hollow or float(H.get("wall_t", 1.0)) < 1.0) and w * d >= 40.0 and h01(x, z, 14) < 0.6:
		var side: String = H.side
		var cx := x if side in ["e", "s"] else x + w
		var cz := z if side in ["w", "s"] else z + d
		if H.hollow: cx += -0.25 if cx == x else 0.25; cz += -0.25 if cz == z else 0.25   # clear of the room inside thin walls
		var tr := 0.75; var y1 := y0 + 2.95; var top := y0 + h + rise + 0.6
		var shaft := MeshInstance3D.new(); var cy := CylinderMesh.new(); cy.top_radius = tr; cy.bottom_radius = tr; cy.height = top - y1; cy.radial_segments = 14
		shaft.mesh = cy; shaft.material_override = smat(st, "stone"); shaft.position = Vector3(cx, (y1 + top) / 2.0, cz); n.add_child(shaft)
		# its corbel starts over every head (2 m), so nothing walking round the corner passes through it
		var cor := MeshInstance3D.new(); var cc := CylinderMesh.new(); cc.top_radius = tr; cc.bottom_radius = 0.12; cc.height = 0.9; cc.radial_segments = 14
		cor.mesh = cc; cor.material_override = trim; cor.position = Vector3(cx, y1 - 0.45, cz); n.add_child(cor)
		piece(n, "cap_" + _cap_id(st), st, xf(Vector3(cx, top, cz), 0.0, Vector3.ONE * tr), false)


static func _cap_id(st: Dictionary) -> String:
	var c := str(st.get("cap", "cone"))
	return "cone" if c == "battlement" else c


## a stone surround for one of HouseKit's windows (styles whose frames are stone)
static func window(n: Node3D, pos: Vector3, ry: float, st: Dictionary) -> void:
	if on("house_trim") and str(st.frames) == "stone": piece(n, "win_frame", st, xf(pos, ry))


# ------------------------------------------------------------------------------------------------- dungeons

## skirting where every wall meets the floor, a cornice where it meets the ceiling, arches over the doorways,
## pilasters in the room corners and ribs across the bigger rooms. Pieces wear the floor's own wall material, so
## they read as the same stone. ribs false: the place has a vault of its own (GateVault). Returns cell index -> [[MultiMesh, instance]] so a broken wall can take its trim.
static func dungeon(dun: Dungeon, wall_cells: Array, wmat: Material, roofed: bool, ribs := true) -> Dictionary:
	var own := {}
	var DD: Dictionary = data().get("dungeon", {})
	var N: int = dun.N; var WH: float = dun.WH
	var faces: Array = []   # [cell, centre on the face, yaw]
	for c: Vector2i in wall_cells:
		for dv in [[0, 1, 0.0], [0, -1, PI], [1, 0, PI / 2.0], [-1, 0, -PI / 2.0]]:
			var a: int = c.x + dv[0]; var b: int = c.y + dv[1]
			if a < 0 or b < 0 or a >= N or b >= N or dun.map[b * N + a] != 0: continue
			faces.append([c, Vector3(c.x + 0.5 + dv[0] * 0.5, 0, c.y + 0.5 + dv[1] * 0.5), float(dv[2])])
	var parts: Array = []
	if on("dungeon_skirt"):
		var sh: float = DD.get("skirt_h", 0.24); var stt: float = DD.get("skirt_t", 0.07)
		parts.append([box_mesh(Vector3(1.0 + stt * 2.0, sh, stt * 2.0)), sh / 2.0])
	if on("dungeon_cornice") and roofed:
		var ch: float = DD.get("cornice_h", 0.2); var ct: float = DD.get("cornice_t", 0.12)
		parts.append([box_mesh(Vector3(1.0 + ct * 2.0, ch, ct * 2.0)), WH - ch / 2.0])
		parts.append([box_mesh(Vector3(1.0 + ct, ch * 0.4, ct * 1.3)), WH - ch - ch * 0.2])
	for P in parts:
		var xfs: Array = []
		for f in faces: xfs.append(xf(f[1] + Vector3(0, P[1], 0), f[2]))
		var mi := multi(dun, P[0], xfs, wmat)
		if mi == null: continue
		for i in faces.size():
			var key: int = faces[i][0].y * N + faces[i][0].x
			if not own.has(key): own[key] = []
			own[key].append([mi.multimesh, i])
	var st := style("aldmoor").duplicate()
	st.id = "_dun"
	# arches over every doorway, both faces, springing so the crown sits under the ceiling
	if on("dungeon_arches"):
		var am := raw_mesh("arch_round")
		var axfs: Array = []; var jxfs: Array = []
		var spring := WH - 0.88
		for dr in dun.doors:
			var cx: float = dr.x + 0.5; var cz: float = dr.z + 0.5
			var along_x: bool = dr.axis == "z"
			for s: float in [-0.5, 0.5]:
				var p := Vector3(cx, spring, cz + s) if along_x else Vector3(cx + s, spring, cz)
				var yaw := 0.0 if along_x else PI / 2.0
				axfs.append(xf(p, yaw))
				for j: float in [-0.56, 0.56]:
					var q := Vector3(cx + j, spring / 2.0, cz + s) if along_x else Vector3(cx + s, spring / 2.0, cz + j)
					jxfs.append(xf(q, yaw))
		if am != null: multi(dun, am, axfs, wmat)
		multi(dun, box_mesh(Vector3(0.14, spring, 0.36)), jxfs, wmat)
	# pilasters where room walls meet (Full and up), and ribs across the ceiling of the bigger rooms (Ultra)
	if on("pilasters"):
		var pw: float = DD.get("pilaster_w", 0.42); var pt: float = DD.get("pilaster_t", 0.12)
		var pxfs: Array = []
		var shaft := box_mesh(Vector3(pw, 1.0, pw))
		var caps: Array = []
		for r in dun.rooms:
			for c in [Vector2(r.x, r.z), Vector2(r.x + r.w, r.z), Vector2(r.x, r.z + r.h), Vector2(r.x + r.w, r.z + r.h)]:
				var ix := int(c.x) - (1 if c.x > r.x else 0); var iz := int(c.y) - (1 if c.y > r.z else 0)
				var ox := int(c.x) - (0 if c.x > r.x else 1); var oz := int(c.y) - (0 if c.y > r.z else 1)
				# a corner only when both of its walls stand (no doorway or opening at the corner)
				if not dun.wall_raw(ox, iz) or not dun.wall_raw(ix, oz): continue
				var sx := 1.0 if c.x > r.x else -1.0; var sz := 1.0 if c.y > r.z else -1.0
				var p := Vector3(c.x - sx * (pt - pw / 2.0), 0, c.y - sz * (pt - pw / 2.0))
				pxfs.append(Transform3D(Basis().scaled(Vector3(1, WH - (0.3 if roofed else 0.0), 1)), p + Vector3(0, (WH - (0.3 if roofed else 0.0)) / 2.0, 0)))
				caps.append(p)
		multi(dun, shaft, pxfs, wmat)
		var cx2: Array = []; var bx2: Array = []
		for p in caps:
			bx2.append(xf(p + Vector3(0, 0.12, 0), 0.0, Vector3(pw + 0.12, 0.24, pw + 0.12)))
			if roofed: cx2.append(xf(p + Vector3(0, WH - 0.34, 0), 0.0, Vector3(pw + 0.14, 0.12, pw + 0.14)))
		multi(dun, box_mesh(Vector3.ONE), bx2 + cx2, wmat)
		if ribs and on("ribs") and roofed:
			var every: int = int(DD.get("rib_every", 3)); var mr: int = int(DD.get("rib_min_room", 6))
			var rx: Array = []
			for r in dun.rooms:
				if r.w < mr or r.h < mr: continue
				var across_x: bool = r.w <= r.h
				var n: int = r.h if across_x else r.w
				for k in range(every, n, every):
					if across_x: rx.append(xf(Vector3(r.x + r.w / 2.0, WH - 0.1, r.z + k), 0.0, Vector3(r.w, 0.2, 0.28)))
					else: rx.append(xf(Vector3(r.x + k, WH - 0.1, r.z + r.h / 2.0), 0.0, Vector3(0.28, 0.2, r.h)))
			multi(dun, box_mesh(Vector3.ONE), rx, wmat)
	return own


# ------------------------------------------------------------------------------------------------- towers and walls

## a tower: shaft (round or square) from y0 to y0 + h, a string course, and the style's cap. r: radius / half-width
static func tower(par: Node3D, pos: Vector3, r: float, h: float, st: Dictionary, square := false) -> Node3D:
	var n := Node3D.new(); n.position = pos; par.add_child(n)
	var stone := smat(st, "stone"); var trim := smat(st, "trim")
	var mi := MeshInstance3D.new()
	if square: mi.mesh = box_mesh(Vector3(r * 2.0, h, r * 2.0))
	else:
		var cy := CylinderMesh.new(); cy.top_radius = r; cy.bottom_radius = r * 1.08; cy.height = h; cy.radial_segments = 8 if quality() == "potato" else 18
		mi.mesh = cy
	mi.material_override = stone; mi.position.y = h / 2.0; n.add_child(mi)
	var band := MeshInstance3D.new()
	if square: band.mesh = box_mesh(Vector3(r * 2.0 + 0.24, 0.22, r * 2.0 + 0.24))
	else:
		var bc := CylinderMesh.new(); bc.top_radius = r + 0.12; bc.bottom_radius = r + 0.12; bc.height = 0.22; bc.radial_segments = 18; band.mesh = bc
	band.material_override = trim; band.position.y = h - 0.5; n.add_child(band)
	var cap := str(st.get("cap", "cone"))
	if cap == "battlement" or (square and cap == "battlement"):
		if square:
			var xfs: Array = []
			var k := -r + 0.35
			while k <= r - 0.3:
				for side in [[k, -r + 0.25, PI], [k, r - 0.25, 0.0], [-r + 0.25, k, -PI / 2.0], [r - 0.25, k, PI / 2.0]]:
					xfs.append(xf(Vector3(side[0], h, side[1]), side[2], Vector3(0.7, 0.8, 0.8)))
				k += 1.0
			multi(n, mesh("merlon", st), xfs, null, false)
		else: piece(n, "battlement", st, xf(Vector3(0, h, 0), 0.0, Vector3.ONE * r), false)
	else:
		piece(n, "cap_" + cap, st, xf(Vector3(0, h, 0), PI / 4.0 if square and cap == "pyramid" else 0.0, Vector3.ONE * (r * (1.42 if square and cap == "pyramid" else 1.05))), false)
	return n


## a gate arch over a gap `span` wide in a wall `thick` deep; yaw 0 = the way through runs along z
static func gate_arch(par: Node3D, pos: Vector3, span: float, thick: float, yaw: float, st: Dictionary, spring := 2.6) -> void:
	var id := "arch_" + ("pointed" if str(st.arch) == "pointed" else "round")
	var s := span
	for k in [-1.0, 1.0]:   # an arch on each face of the wall, the vault between them
		var p := pos + Vector3(0, spring, k * (thick / 2.0 - 0.15 * s * 0.5)).rotated(Vector3.UP, yaw)
		piece(par, id, st, Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3(s, s, s * 0.5)), p), false)
	var trim := smat(st, "trim")
	var top := spring + 0.86 * s
	for k in [-1.0, 1.0]:   # jambs
		var jm := MeshInstance3D.new(); jm.mesh = box_mesh(Vector3(0.3, spring, thick + 0.1)); jm.material_override = trim
		jm.position = pos + Vector3(k * (span / 2.0), spring / 2.0, 0).rotated(Vector3.UP, yaw); jm.rotation.y = yaw; par.add_child(jm)
	var vault := MeshInstance3D.new(); vault.mesh = box_mesh(Vector3(span + 0.2, 0.3, thick - 0.2)); vault.material_override = smat(st, "stone")
	vault.position = pos + Vector3(0, spring + span / 2.0 + 0.15, 0); vault.rotation.y = yaw; par.add_child(vault)
	if on("merlons"):
		var xfs: Array = []
		for k in [-1.0, 0.0, 1.0]: xfs.append(xf(pos + Vector3(k * span * 0.55, top, 0).rotated(Vector3.UP, yaw), yaw, Vector3(1, 1, 1.6)))
		multi(par, mesh("merlon", st), xfs, null, false)


## mouldings along a straight wall face: segments [[a, b]] along `dir` from `o`, the face's outward normal `nrm`
static func wall_trim(par: Node3D, o: Vector3, dir: Vector3, nrm: Vector3, segs: Array, st: Dictionary, plinth := true, cornice_y := -1.0) -> void:
	var yaw := atan2(nrm.x, nrm.z)
	var pl := mesh("plinth", st); var co := mesh("cornice", st)
	var px: Array = []; var cx: Array = []
	for sg in segs:
		var a: float = sg[0]; var b: float = sg[1]
		var t := a
		while t < b - 0.01:
			var L := minf(1.0, b - t)
			var c := o + dir * (t + L / 2.0)
			if plinth: px.append(Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3(L + 0.002, 1, 1)), c))
			if cornice_y > 0.0: cx.append(Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3(L + 0.002, 1, 1)), c + Vector3(0, cornice_y, 0)))
			t += L
	multi(par, pl, px); multi(par, co, cx)


# ------------------------------------------------------------------------------------------------- kingdoms

## a kingdom's walls, gates and streets: merlons and a string course on the walls, buttresses, corner towers,
## arched gates, the cross streets with kerbs and gutters, a paved plaza. k: Realms.K[id]
static func kingdom(n: Node3D, k: Dictionary, st: Dictionary) -> void:
	var x0: float = k.x0; var z0: float = k.z0
	var WH := 4.0   # Wild draws T_WALL tiles 4 m tall
	# the four big round corner towers (owner, 22 Dec 2026: "bring back the big fat towers"); every tile round each one's
	# foot is solid ground (RealmWorld.tower_cells), so nothing walks into it
	var tr := RealmWorld.tower_r()
	if on("towers"):
		for c: Vector2 in RealmWorld.tower_at(k):
			tower(n, Vector3(c.x, Wild.gy(c.x, c.y) - 0.1, c.y), tr, RealmWorld.tower_h(), st)
	# along each side: merlons on the outer half, a cornice under them outside, plinths at the foot both sides
	var sides := [[Vector3(x0, 0, z0), Vector3(1, 0, 0), Vector3(0, 0, -1)], [Vector3(x0, 0, z0 + 44), Vector3(1, 0, 0), Vector3(0, 0, 1)],
		[Vector3(x0, 0, z0), Vector3(0, 0, 1), Vector3(-1, 0, 0)], [Vector3(x0 + 44, 0, z0), Vector3(0, 0, 1), Vector3(1, 0, 0)]]
	var tw := 0.5 + tr * 1.08 + 0.1   # how far a corner tower's foot reaches along a side from its corner
	var segs := [[tw, 21.0], [24.0, 44.0 - tw]]   # the gate gap is tiles 21..23; the corners carry towers
	var merl: Array = []; var butt: Array = []
	for S in sides:
		var o: Vector3 = S[0]; var dir: Vector3 = S[1]; var nrm: Vector3 = S[2]
		var face_out := o
		var face_in := o - nrm if (nrm.x > 0 or nrm.z > 0) else o + Vector3(absf(nrm.x), 0, absf(nrm.z))
		var yaw := atan2(nrm.x, nrm.z)
		wall_trim(n, face_out, dir, nrm, segs, st, true, WH - 0.55 if on("merlons") else -1.0)
		if on("house_trim"): wall_trim(n, face_in, dir, -nrm, segs, st, true, -1.0)
		if on("merlons"):
			for sg in segs:
				var t: float = sg[0] + 0.5
				while t < sg[1]:
					merl.append(xf(face_out - nrm * 0.27 + dir * t + Vector3(0, WH, 0), yaw, Vector3(0.9, 1, 0.9)))
					t += 2.0
		if bool(st.get("buttress", false)) and on("dormers"):
			for sg in segs:
				var t2: float = sg[0] + 3.0
				while t2 < sg[1] - 1.5:
					butt.append(xf(face_out + dir * t2, yaw, Vector3(1, WH / 3.0, 1)))
					t2 += 6.0
	multi(n, mesh("merlon", st), merl, null, false)
	multi(n, mesh("buttress", st), butt, null, false)
	streets(n, k, st)


## the cross streets from the gates to the middle, kerbed, with gutters, and a paved round plaza where they meet
static func streets(n: Node3D, k: Dictionary, st: Dictionary) -> void:
	if not on("kerbs"): return
	var S: Dictionary = data().get("street", {})
	var sw: float = S.get("width", 3.2); var kw: float = S.get("kerb_w", 0.26); var kh: float = S.get("kerb_h", 0.12); var gw: float = S.get("gutter_w", 0.18)
	var x0: float = k.x0; var z0: float = k.z0
	var cxm: float = k.x + 0.5; var czm: float = k.z + 0.5
	var pr := 5.0   # the plaza's radius
	var road := mat(str(st.street), Color(st.get("street_tint", "#d8d4cc")))
	var kerb := smat(st, "trim")
	var gut := mat("world/iron", Color(0.25, 0.24, 0.24))
	# runs: [from, to, fixed, along_x]
	var runs := [[x0 + 1.0, cxm - pr, czm, true], [cxm + pr, x0 + 43.0, czm, true], [cxm + pr, z0 + 43.0, cxm, false], [z0 + float((RealmWorld.kd().get("ruler", {}) as Dictionary).get("dais_z", 13.5)) + 1.5, cxm - pr, cxm, false]]   # the north street starts past the ruler's dais
	var rx: Array = []; var kx: Array = []; var gx: Array = []
	for r in runs:
		var a: float = r[0]; var b: float = r[1]; var f: float = r[2]; var ax: bool = r[3]
		var t := a
		while t < b - 0.01:
			var L := minf(1.0, b - t); var m := t + L / 2.0
			var c := Vector3(m, 0, f) if ax else Vector3(f, 0, m)
			var gy := Wild.gy(c.x, c.z)
			rx.append(Transform3D(Basis().scaled(Vector3(L if ax else sw, 1, sw if ax else L)), c + Vector3(0, gy + 0.025, 0)))
			for s: float in [-1.0, 1.0]:
				var off := s * (sw / 2.0 + kw / 2.0)
				kx.append(Transform3D(Basis().scaled(Vector3(L if ax else kw, kh, kw if ax else L)), c + (Vector3(0, gy + kh / 2.0, off) if ax else Vector3(off, gy + kh / 2.0, 0))))
				var go := s * (sw / 2.0 - gw / 2.0)
				gx.append(Transform3D(Basis().scaled(Vector3(L if ax else gw, 1, gw if ax else L)), c + (Vector3(0, gy + 0.032, go) if ax else Vector3(go, gy + 0.032, 0))))
			t += L
	var pm := PlaneMesh.new(); pm.size = Vector2.ONE
	multi(n, pm, rx, road)
	multi(n, box_mesh(Vector3.ONE), kx, kerb)
	multi(n, pm, gx, gut)
	# the plaza: a paved round with a kerb ring
	var pz := MeshInstance3D.new(); var cy := CylinderMesh.new(); cy.top_radius = pr; cy.bottom_radius = pr; cy.height = 0.05; cy.radial_segments = 40
	pz.mesh = cy; pz.material_override = mat(str(st.plaza), Color.WHITE); pz.position = Vector3(cxm, Wild.gy(cxm, czm) + 0.0, czm); n.add_child(pz)
	_small(pz)
	var ring := MeshInstance3D.new(); var tm := TorusMesh.new(); tm.inner_radius = pr - 0.05; tm.outer_radius = pr + 0.25; tm.rings = 40; tm.ring_segments = 4
	ring.mesh = tm; ring.material_override = kerb; ring.scale = Vector3(1, 0.4, 1); ring.position = Vector3(cxm, Wild.gy(cxm, czm) + 0.03, czm); n.add_child(ring)
	_small(ring)


# ------------------------------------------------------------------------------------------------- Aldmoor

## Aldmoor's own walls (Town): big round towers on the four corners (owner, 22 Dec 2026: "big, fat towers back";
## every tile under one is solid, AldmoorMap.tower_cells, so nothing walks into one), a cornice under the battlements
## inside and a plinth at their foot, clear of the towers, the West Gate, the Old Kings' Hall doors and the castle keep
static func aldmoor(t: Node3D, N: int) -> void:
	var st := style("aldmoor")
	if on("towers"):
		for c: Vector2 in AldmoorMap.tower_at():
			tower(t, Vector3(c.x, 0, c.y), AldmoorMap.TOWER_R, AldmoorMap.TOWER_H, st)
	var top := 7.0 - 0.55
	var L := float(N - 6)                # each inner face runs from tile 3 to N - 3
	var tw: float = AldmoorMap.TOWER_R * 1.08 + 2.5 - 3.0 + 0.2   # how far a corner tower reaches along a face from its corner
	var kx: float = AldmoorMap.SPOT.kings.x - 3.0
	var gz: float = AldmoorMap.SPOT.gate.y - 3.0
	var keep_x := float(AldmoorMap.KEEP.position.x) - 3.0
	var keep_z := float(AldmoorMap.KEEP.end.y) - 3.0
	# inner faces: north z = 3 (the Old Kings' Hall doors; the keep from x 53), south z = N - 3, west x = 3 (the gate),
	# east x = N - 3 (behind the keep down to z 30, then the bailey and the Hall's lane)
	# [origin, along, normal, plinth segments]
	for W in [[Vector3(3, 0, 3), Vector3(1, 0, 0), Vector3(0, 0, 1), [[tw, kx - 1.2], [kx + 1.2, keep_x]]],
			[Vector3(3, 0, N - 3), Vector3(1, 0, 0), Vector3(0, 0, -1), [[tw, L - tw]]],
			[Vector3(3, 0, 3), Vector3(0, 0, 1), Vector3(1, 0, 0), [[tw, gz - 4.2], [gz + 4.2, L - tw]]],
			[Vector3(N - 3, 0, 3), Vector3(0, 0, 1), Vector3(-1, 0, 0), [[keep_z, L - tw]]]]:
		wall_trim(t, W[0], W[1], W[2], W[3], st, true, -1.0)
		var cs: Array = W[3] if W[2].x > 0.5 else ([[tw, keep_x]] if W[2].z > 0.5 else W[3])   # the gatehouse rises through the west wall
		wall_trim(t, W[0], W[1], W[2], cs, st, false, top)
