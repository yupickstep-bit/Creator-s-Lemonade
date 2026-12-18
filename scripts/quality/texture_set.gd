# TextureSet: builds a StandardMaterial3D from one of the pack's texture folders, at the current quality.
# Folder layout (every texture set in assets/textures follows it):
#   <set>/high/albedo.webp, normal.webp, orm.webp   (2048 px; orm = R ambient occlusion, G roughness, B metallic)
#   <set>/medium/...                                 (1024 px, WebP)
#   <set>/low/albedo.png                             (256 px; light is already painted in, no normal or orm)
#   <set>/set.json                                   (uv scale in metres, emission, alpha, notes)
# Usage:  mesh.material_override = TextureSet.material("res://assets/textures/world/town_stone")
# Materials are cached per set and tier; when the quality changes, call TextureSet.clear_cache() and rebuild.
class_name TextureSet
extends RefCounted

static var _cache := {}

static func clear_cache() -> void:
	_cache.clear()

static func material(set_path: String, tier: String = "") -> StandardMaterial3D:
	if tier == "":
		tier = Quality.p("texture_tier")
	var key := set_path + "@" + tier
	if _cache.has(key):
		return _cache[key]
	var info := {}
	var f := FileAccess.open(set_path + "/set.json", FileAccess.READ)
	if f:
		info = JSON.parse_string(f.get_as_text())
	var dir := set_path + "/" + tier
	var ext := ".png" if tier == "low" else ".webp"
	var m := StandardMaterial3D.new()
	m.albedo_texture = load(dir + "/albedo" + ext)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	if tier != "low":
		m.normal_enabled = true
		m.normal_texture = load(dir + "/normal" + ext)
		var orm := load(dir + "/orm" + ext)
		m.ao_enabled = true
		m.ao_texture = orm
		m.ao_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
		m.roughness_texture = orm
		m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
		m.metallic_texture = orm
		m.metallic_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_BLUE
		m.metallic = 1.0
	else:
		m.roughness = info.get("low_roughness", 0.85)
	if info.has("uv_metres"):
		var s := 1.0 / float(info.uv_metres)
		m.uv1_scale = Vector3(s, s, s)
		m.uv1_triplanar = info.get("triplanar", false)
		m.uv1_world_triplanar = info.get("triplanar", false)
	if info.get("alpha_scissor", false):
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		m.alpha_scissor_threshold = 0.5
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if ResourceLoader.exists(dir + "/emission" + ext):
		m.emission_enabled = true
		m.emission_texture = load(dir + "/emission" + ext)
		m.emission_energy_multiplier = info.get("emission_energy", 1.5)
	_cache[key] = m
	return m
