class_name MegaArt
## The huge things' own models and surfaces (owner, Dec 2026: "some of the megalophobia things have old textures").
## Models: assets/models/mega/<id>.glb from tools/art_kit/scripts/mega_models.py; surfaces: assets/textures/mega/<set>/
## from tools/art_kit/scripts/mega_tex.py. Numbers and which slot wears what: data/mega.json.
## Every model keeps the place, size and pivots of the block build it replaces, so the old animation code, pushes and
## collision still fit. If a file is missing (or mega.json has on=false), scene() returns null and the old build runs.
## Surfaces are local triplanar: they stay on the giant when it is drawn nearer and smaller (Vast._place).

static var D := {}
static var _mats := {}
static var _scenes := {}


static func data() -> Dictionary:
	if D.is_empty():
		var f := FileAccess.open("res://data/mega.json", FileAccess.READ)
		if f: D = JSON.parse_string(f.get_as_text())
		if D == null or not (D is Dictionary): D = {"on": false}
	return D


static func on() -> bool: return bool(data().get("on", false))


## a fresh copy of the model, or null (then the caller builds the old way)
static func scene(id: String) -> Node3D:
	if not on(): return null
	var p := "res://assets/models/mega/%s.glb" % id
	if not _scenes.has(id):
		_scenes[id] = load(p) if ResourceLoader.exists(p) else null
	var ps = _scenes[id]
	if ps == null or not (ps is PackedScene): return null
	var n: Node3D = (ps as PackedScene).instantiate()
	n.set_meta("mega", id)
	return n


static func part(root: Node, nm: String) -> Node3D:
	return root.find_child(nm, true, false) as Node3D


static func _tex(set_name: String, file: String) -> Texture2D:
	var p := "res://assets/textures/mega/%s/%s.png" % [set_name, file]
	return load(p) if ResourceLoader.exists(p) else null


## a set's own colour picture as the close-up layer laid over it many times smaller: its light and dark only, and fading to
## nothing in the smaller mip levels, so it is gone some 50 m off and the giant looks the same as ever from there. The
## mix of close-up and big relief follows its alpha (StandardMaterial3D's detail layer). null where pictures can't be read
static var _near := {}
static func near_tex(set_name: String) -> ImageTexture:
	if _near.has(set_name): return _near[set_name]
	_near[set_name] = null
	var t := _tex(set_name, "albedo")
	var im: Image = t.get_image() if t != null else null
	if im == null or im.is_empty(): return null
	im = im.duplicate()
	if im.is_compressed() and im.decompress() != OK: return null
	im.clear_mipmaps(); im.convert(Image.FORMAT_RGBA8); im.resize(512, 512, Image.INTERPOLATE_TRILINEAR)
	var one: Image = im.duplicate(); one.resize(1, 1, Image.INTERPOLATE_TRILINEAR)
	var c := one.get_pixel(0, 0).srgb_to_linear()
	im.adjust_bcs(0.86 / maxf(0.05, Color(c.get_luminance(), 0, 0).linear_to_srgb().r), 1.15, 0.0)
	im.generate_mipmaps()
	var by := im.get_data()
	for lv in range(2, im.get_mipmap_count() + 1):   # 128 px and down
		var k: float = [0.75, 0.4, 0.12][lv - 2] if lv < 5 else 0.0
		var a := im.get_mipmap_offset(lv); var b := im.get_mipmap_offset(lv + 1) if lv < im.get_mipmap_count() else by.size()
		for i in range(a, b, 4):
			for j in 3: by[i + j] = int(lerpf(255.0, by[i + j], k))
			by[i + 3] = int(255.0 * k)
	_near[set_name] = ImageTexture.create_from_image(Image.create_from_data(512, 512, true, Image.FORMAT_RGBA8, by))
	return _near[set_name]


## a painted set as a material: k = tiles per model unit; tint multiplies the colour; near: how many times finer its
## close-up layer is (0: none; data/mega.json "near" by model)
static func mat(set_name: String, k: float, tint := Color.WHITE, near := 0.0) -> StandardMaterial3D:
	var lo := Art.tier() == "low"
	var key := "%s|%.4f|%s|%s|%.1f" % [set_name, k, tint.to_html(), lo, near]
	if _mats.has(key): return _mats[key]
	var S: Dictionary = data().get("sets", {}).get(set_name, {})
	var m := StandardMaterial3D.new(); m.resource_name = "mega_" + set_name
	m.albedo_texture = _tex(set_name, "low" if lo else "albedo")
	m.albedo_color = tint
	m.uv1_triplanar = true; m.uv1_scale = Vector3.ONE * k * float(S.get("k", 1.0)); m.uv1_triplanar_sharpness = 2.0
	m.metallic = float(S.get("metal", 0.0)); m.roughness = 1.0
	if not lo:
		m.normal_enabled = true; m.normal_texture = _tex(set_name, "normal"); m.normal_scale = 1.0
		m.roughness_texture = _tex(set_name, "rough"); m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GRAYSCALE
		var nt := near_tex(set_name) if near > 0.0 else null
		if nt != null:
			m.detail_enabled = true; m.detail_blend_mode = BaseMaterial3D.BLEND_MODE_MUL; m.detail_uv_layer = BaseMaterial3D.DETAIL_UV_2
			m.detail_albedo = nt; m.detail_normal = m.normal_texture
			m.uv2_triplanar = true; m.uv2_scale = m.uv1_scale * near; m.uv2_triplanar_sharpness = 2.0; m.uv2_offset = Vector3(0.37, 0.61, 0.13)
	else: m.roughness = 0.9
	if S.has("emis"):
		var et := _tex(set_name, "emission")
		if et != null:
			m.emission_enabled = true; m.emission_texture = et; m.emission = Color.WHITE; m.emission_energy_multiplier = float(S.emis)
			m.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY   # add (the default) lights the whole surface white: the floor-10 Colossus's white arm
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	_mats[key] = m
	return m


static func near_k(model_id: String) -> float: return float((data().get("near", {}) as Dictionary).get(model_id, 0.0))


## what a slot wears on this model (a shared material; duplicate it before changing it)
static func slot_mat(slot: String, model_id: String) -> StandardMaterial3D:
	var Sl: Dictionary = data().get("slots", {}).get(slot, {})
	var k := float(data().get("tiles", {}).get(model_id, 1.0))
	if Sl.has("glow") or Sl.has("flat"):
		var key := "slot|" + slot
		if _mats.has(key): return _mats[key]
		var m := StandardMaterial3D.new(); m.resource_name = "mega_" + slot
		if Sl.has("glow"):
			m.albedo_color = Color(str(Sl.glow)); m.emission_enabled = true; m.emission = Color(str(Sl.glow)); m.emission_energy_multiplier = float(Sl.get("e", 2.0))
		else: m.albedo_color = Color(str(Sl.flat)); m.roughness = 1.0
		_mats[key] = m
		return m
	return mat(str(Sl.get("set", "stone")), k, Color(str(Sl.get("tint", "#ffffff"))), near_k(model_id))


## dress every mesh under root by its slot names. over: slot -> Material to use instead. Returns the materials used
## (one entry per slot), so callers can tint or fade them.
static func dress(root: Node, model_id: String, over := {}, shadows := false) -> Dictionary:
	var used := {}
	for mi in root.find_children("*", "MeshInstance3D", true, false) + ([root] if root is MeshInstance3D else []):   # (a single part, like a wing of the Colossus, is a mesh itself)
		var M := mi as MeshInstance3D
		if M.mesh == null: continue
		M.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for i in M.mesh.get_surface_count():
			var sm := M.mesh.surface_get_material(i)
			var slot := sm.resource_name if sm != null else "stone"
			var m: Material = over[slot] if over.has(slot) else (used[slot] if used.has(slot) else slot_mat(slot, model_id))
			used[slot] = m
			M.set_surface_override_material(i, m)
	return used


## every mesh part under root (for whole-part material swaps, e.g. the Colossus waking)
static func set_part_mat(p: Node, m: Material) -> void:
	if p is MeshInstance3D:
		var M := p as MeshInstance3D
		if M.mesh != null:
			for i in M.mesh.get_surface_count(): M.set_surface_override_material(i, m)


static var _meshes := {}
## the mesh of one part of a model (shared), for placing many copies (nest spikes, crags); null if missing
static func mesh_of(id: String, nm: String) -> Mesh:
	var key := id + "/" + nm
	if _meshes.has(key): return _meshes[key]
	var n := scene(id)
	var m: Mesh = null
	if n != null:
		var p := part(n, nm)
		if p is MeshInstance3D: m = (p as MeshInstance3D).mesh
		n.free()
	_meshes[key] = m
	return m


## a slot's material made private (so it can be faded or tinted) and kept out of the fog
static func own(slot: String, model_id: String, tint := Color.WHITE, no_fog := true) -> StandardMaterial3D:
	var m: StandardMaterial3D = slot_mat(slot, model_id).duplicate()
	m.albedo_color = m.albedo_color * tint
	m.disable_fog = no_fog
	return m


# ---------------------------------------------------------------- things to read at the foot of a giant

## where a model's skin crosses each of the heights ys (its own units): [[middle, outward facing, length, which
## height, how far the skin there leans back (radians)]]
static func outline(root: Node3D, ys: PackedFloat32Array) -> Array:
	var out: Array = []
	for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		var xf := Transform3D(); var c: Node = mi
		while c != root: xf = (c as Node3D).transform * xf; c = c.get_parent()
		if mi.mesh == null: continue
		var bb := xf * mi.mesh.get_aabb()
		if ys.is_empty() or bb.position.y > ys[-1] or bb.end.y < ys[0]: continue
		for s in mi.mesh.get_surface_count():
			var A := mi.mesh.surface_get_arrays(s)
			if A.is_empty(): continue
			var V: PackedVector3Array = A[Mesh.ARRAY_VERTEX]; var I: PackedInt32Array = A[Mesh.ARRAY_INDEX]
			for i in range(0, I.size(), 3):
				var t := [xf * V[I[i]], xf * V[I[i + 1]], xf * V[I[i + 2]]]
				var lo := minf(t[0].y, minf(t[1].y, t[2].y)); var hi := maxf(t[0].y, maxf(t[1].y, t[2].y))
				if hi < ys[0] or lo > ys[-1]: continue
				var n: Vector3 = (t[2] - t[0]).cross(t[1] - t[0])   # outward: Godot's front faces run clockwise
				for yi in ys.size():
					var y := ys[yi]
					if y < lo or y > hi: continue
					var P := PackedVector2Array()
					for e in 3:
						var a: Vector3 = t[e]; var b: Vector3 = t[(e + 1) % 3]
						if (a.y < y) != (b.y < y): var h := a.lerp(b, (y - a.y) / (b.y - a.y)); P.append(Vector2(h.x, h.z))
					if P.size() == 2 and P[0].distance_to(P[1]) > 1e-5: out.append([(P[0] + P[1]) / 2.0, Vector2(n.x, n.z).normalized(), P[0].distance_to(P[1]), yi, asin(clampf(n.normalized().y, -1.0, 1.0))])
	return out


## carved panels, armour plates and swags of chain round a giant's foot, at a height you can read them (data/mega.json
## "foot" by model: [{piece, set, tint, light: how much paler than the skin, every: metres apart, y: metres above the ground, out}]; the pieces are
## mega_foot.glb, in metres). at: where the giant stands in the world, true size; ground: the land's height at (x, z).
## They hang under `par` in the world's own frame, in 48 m groups drawn within far_m; none on Potato
static func foot(par: Node3D, root: Node3D, model_id: String, at: Transform3D, ground: Callable, tint := Color.WHITE) -> int:
	var L: Array = (data().get("foot", {}) as Dictionary).get(model_id, [])
	if L.is_empty() or Art.tier() == "low": return 0
	var inv := at.affine_inverse(); var sc := at.basis.get_scale().x
	var bb := AABB(); var first := true
	for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		if first: bb = mi.mesh.get_aabb(); first = false
		else: bb = bb.merge(mi.mesh.get_aabb())
	var gs: Array = []   # the land under it, so the pieces follow a slope
	for i in 9: for j in 9: var w := at * Vector3(lerpf(bb.position.x, bb.end.x, i / 8.0), 0, lerpf(bb.position.z, bb.end.z, j / 8.0)); gs.append(float(ground.call(w.x, w.z)))
	var n := 0; var far := float(data().get("foot_far_m", 110.0))
	for F: Dictionary in L:
		var me := mesh_of("mega_foot", str(F.piece))
		if me == null: continue
		var y0: float = gs.min() + float(F.y); var y1: float = gs.max() + float(F.y); var step := 2.0
		var ys := PackedFloat32Array(); var k := clampi(ceili((y1 - y0) / step), 0, 24)
		for i in k + 1: ys.append((inv * Vector3(at.origin.x, y0 + i * step, at.origin.z)).y)
		var had := {}; var groups := {}; var every := float(F.every)
		for e: Array in outline(root, ys):
			var nv: Vector2 = e[1]
			if nv == Vector2.ZERO: continue
			var u := Vector2(-nv.y, nv.x); var m := maxi(1, ceili(float(e[2]) * sc / every * 2.0))
			for i in m:
				var q: Vector2 = e[0] + u * float(e[2]) * ((i + 0.5) / m - 0.5)
				var w := at * Vector3(q.x, ys[e[3]], q.y); var gy := float(ground.call(w.x, w.z)) + float(F.y)
				if absf(gy - w.y) > step * 0.75: continue   # not the height the land has here
				var cell := Vector2i(floori(w.x / every), floori(w.z / every)); var near := false
				for a in 9:
					for h: Vector3 in had.get(cell + Vector2i(a % 3 - 1, a / 3 - 1), []): if Vector2(h.x - w.x, h.z - w.z).length() < every * 0.97: near = true; break
				if near: continue
				had.get_or_add(cell, []).append(w)
				var out := (at.basis * Vector3(nv.x, 0, nv.y)).normalized()
				groups.get_or_add(Vector2i(floori(w.x / 48.0), floori(w.z / 48.0)), []).append(Transform3D(Basis(Vector3.UP, atan2(out.x, out.z)) * Basis(Vector3.RIGHT, -clampf(float(e[4]), -0.4, 0.4)), Vector3(w.x, gy, w.z) + out * float(F.get("out", 0.0))))
		var mt: StandardMaterial3D = mat(str(F.set), float(F.get("tiles", 0.1)), Color(str(F.get("tint", "#ffffff"))) * tint * float(F.get("light", 1.0)), 0.0).duplicate()
		mt.disable_fog = true   # like the giant itself (own)
		for c in groups:
			var X: Array = groups[c]; var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = me; mm.instance_count = X.size()
			var mid := Vector3.ZERO
			for x: Transform3D in X: mid += x.origin / X.size()
			for i in X.size(): mm.set_instance_transform(i, Transform3D(X[i].basis, X[i].origin - mid))
			var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.name = "foot_" + str(F.piece); mi.position = mid; mi.material_override = mt
			mi.visibility_range_end = far + 34.0; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			par.add_child(mi, true); n += X.size()
	return n
