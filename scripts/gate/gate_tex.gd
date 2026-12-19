# Gate dungeon materials (Gate dungeon pack). Drop-in for the game's Tex.gate_wall / gate_floor / gate_ceil hooks:
#   Tex.gate_wall(theme)  -> GateTex.wall(theme, variant)        variant 1..3 (pick by hash of the wall cell)
#   Tex.gate_floor(theme) -> GateTex.floor(theme, damaged)
#   Tex.gate_ceil(theme)  -> GateTex.ceil(theme)
# Themes: drowned_crypt, ember_foundry, rimefrost_hollow, rootwarren, bone_ossuary, riftbreach.
# Quality (Quality.p("texture_tier")): potato = colour only 512; low = colour 1024; medium = + normal, roughness, AO;
# high = + detail normal tile. Emission is used where the theme glows (foundry slag, fungus, rift light).
class_name GateTex

const ROOT := "res://assets/textures/gate/"
const METRES := {"drowned_crypt": 2.0, "ember_foundry": 1.6, "rimefrost_hollow": 2.0, "rootwarren": 2.4, "bone_ossuary": 1.8, "riftbreach": 2.4}
const GLOW := {"ember_foundry": 2.5, "rootwarren": 1.6, "riftbreach": 2.2}
static var _cache := {}

static func wall(theme: String, variant := 1) -> StandardMaterial3D:
	return _make(theme, "wall_%d" % clampi(variant, 1, 3))

static func floor(theme: String, damaged := false) -> StandardMaterial3D:
	return _make(theme, "floor_damaged" if damaged else "floor")

static func ceil(theme: String) -> StandardMaterial3D:
	return _make(theme, "ceiling")

static func _make(theme: String, surface: String) -> StandardMaterial3D:
	var tier: String = str(Quality.p("texture_tier"))
	var key := theme + "/" + surface + "/" + tier
	if _cache.has(key):
		return _cache[key]
	var d := ROOT + theme + "/" + surface + "/"
	var m := StandardMaterial3D.new()
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3.ONE / float(METRES.get(theme, 2.0))
	if tier == "potato":
		m.albedo_texture = load(d + "potato_512.png")
		m.roughness = 0.8
	else:
		m.albedo_texture = load(d + "albedo.png")
		if tier != "low":
			m.normal_enabled = true
			m.normal_texture = load(d + "normal.png")
			m.roughness_texture = load(d + "roughness.png")
			m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
			m.ao_enabled = true
			m.ao_texture = load(d + "ao.png")
		if tier == "high":
			m.detail_enabled = true
			m.detail_blend_mode = BaseMaterial3D.BLEND_MODE_MIX
			m.detail_normal = load(ROOT + "_detail/detail_normal.png")
			m.detail_albedo = m.albedo_texture   # without this Godot mixes in plain white and the surface washes out
			m.detail_uv_layer = BaseMaterial3D.DETAIL_UV_1
	if FileAccess.file_exists(d + "emissive.png") and tier != "potato":
		m.emission_enabled = true
		m.emission_texture = load(d + "emissive.png")
		m.emission = Color.WHITE
		m.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY   # the default (add) puts white on top of the map: all-white walls
		m.emission_energy_multiplier = GLOW.get(theme, 1.5)
	_cache[key] = m
	return m
