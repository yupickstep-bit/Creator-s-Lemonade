# Materials for creatures and their gear: the people shader in mode 2 (three texture sets mixed by vertex colour
# R / G / B; vertex alpha 0 marks the eyes). Sets with their own colour (world/ metals, people/bone) keep it.
class_name CreatureMaterial

const SHADER := preload("res://scripts/people/character.gdshader")
const TEX := "res://assets/textures/"
static var _cache := {}

static func make(sets: Array, tints: Array) -> ShaderMaterial:
	var tier: String = str(Quality.p("texture_tier"))
	var key := ",".join(sets) + "|" + ",".join(tints) + "|" + tier
	if _cache.has(key): return _cache[key]
	var low := tier == "low"; var ext := ".png" if low else ".webp"
	var m := ShaderMaterial.new(); m.shader = SHADER
	m.set_shader_parameter("mode", 2); m.set_shader_parameter("low_quality", low)
	var letters := ["a", "b", "c"]
	for i in min(3, sets.size()):
		var st: String = sets[i]; var d := TEX + st + "/" + tier
		m.set_shader_parameter("albedo_" + letters[i], load(d + "/albedo" + ext))
		if not low:
			m.set_shader_parameter("normal_" + letters[i], load(d + "/normal" + ext))
			m.set_shader_parameter("orm_" + letters[i], load(d + "/orm" + ext))
		var info: Dictionary = JSON.parse_string(FileAccess.open(TEX + st + "/set.json", FileAccess.READ).get_as_text())
		m.set_shader_parameter("metres_" + letters[i], float(info.get("uv_metres", 0.4)))
		var coloured := st.begins_with("world/") or st == "people/bone"
		m.set_shader_parameter("gain_" + letters[i], 1.0 if coloured else 2.0)
		m.set_shader_parameter("metal_" + letters[i], 1.0 if st.begins_with("world/") else 0.0)
		var t := Color(tints[i]) if i < tints.size() else Color.WHITE
		m.set_shader_parameter("tint_" + letters[i], Color.WHITE.lerp(t, 0.35) if coloured else t)
	m.set_shader_parameter("wear", 0.25)
	_cache[key] = m
	return m
