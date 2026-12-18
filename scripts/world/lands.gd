# Lands: reads data/lands.json and gives each land its ground material and its sky/fog colours.
# Usage:
#   $Terrain.material_override = Lands.terrain_material("plains")
#   Lands.apply_atmosphere("plains", $WorldEnvironment.environment, $Sun)
# Add as an autoload named "Lands" (after "Quality").
extends Node

const TABLE := "res://data/land_looks.json"  # renamed so it does not overwrite the game's own data/lands.json
const TEX := "res://assets/textures/"
const SHADER := preload("res://scripts/world/land_terrain.gdshader")

var data := {}
var _cache := {}

func _ready() -> void:
	var f := FileAccess.open(TABLE, FileAccess.READ)
	data = JSON.parse_string(f.get_as_text())
	Quality.changed.connect(func(_l): _cache.clear())

func land(id: String) -> Dictionary:
	return data.lands.get(id, data.lands.plains)

func terrain_material(id: String) -> ShaderMaterial:
	var key: String = id + "@" + str(Quality.p("texture_tier"))
	if _cache.has(key):
		return _cache[key]
	var L := land(id)
	var tier: String = Quality.p("texture_tier")
	var low := tier == "low"
	var m := ShaderMaterial.new()
	m.shader = SHADER
	m.set_shader_parameter("low_quality", low)
	for layer in ["ground", "ground2", "path", "cliff"]:
		var set_path: String = TEX + L[layer]
		var dir := set_path + "/" + tier
		var ext := ".png" if low else ".webp"
		m.set_shader_parameter(layer + "_albedo", load(dir + "/albedo" + ext))
		if not low:
			m.set_shader_parameter(layer + "_normal", load(dir + "/normal" + ext))
			m.set_shader_parameter(layer + "_orm", load(dir + "/orm" + ext))
		var info: Dictionary = JSON.parse_string(FileAccess.open(set_path + "/set.json", FileAccess.READ).get_as_text())
		m.set_shader_parameter(layer + "_metres", float(info.get("uv_metres", 3.0)))
	var noise := NoiseTexture2D.new()
	noise.seamless = true
	noise.noise = FastNoiseLite.new()
	noise.noise.frequency = 0.02
	m.set_shader_parameter("patch_noise", noise)
	_cache[key] = m
	return m

# Fog, sun and ambient colours for a land. Blend between two lands with lerp() at borders if you want soft edges.
func apply_atmosphere(id: String, env: Environment, sun: DirectionalLight3D) -> void:
	var L := land(id)
	env.fog_enabled = true
	env.fog_light_color = Color(L.fog)
	env.ambient_light_color = Color(L.ambient)
	if sun:
		sun.light_color = Color(L.sun)
