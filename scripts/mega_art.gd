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


## a painted set as a material: k = tiles per model unit; tint multiplies the colour
static func mat(set_name: String, k: float, tint := Color.WHITE) -> StandardMaterial3D:
	var lo := Art.tier() == "low"
	var key := "%s|%.4f|%s|%s" % [set_name, k, tint.to_html(), lo]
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
	else: m.roughness = 0.9
	if S.has("emis"):
		var et := _tex(set_name, "emission")
		if et != null:
			m.emission_enabled = true; m.emission_texture = et; m.emission = Color.WHITE; m.emission_energy_multiplier = float(S.emis)
			m.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY   # add (the default) lights the whole surface white: the floor-10 Colossus's white arm
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	_mats[key] = m
	return m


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
	return mat(str(Sl.get("set", "stone")), k, Color(str(Sl.get("tint", "#ffffff"))))


## dress every mesh under root by its slot names. over: slot -> Material to use instead. Returns the materials used
## (one entry per slot), so callers can tint or fade them.
static func dress(root: Node, model_id: String, over := {}, shadows := false) -> Dictionary:
	var used := {}
	for mi in root.find_children("*", "MeshInstance3D", true, false):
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
