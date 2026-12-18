# Nature: dresses the nature models with their real textures, wind, season and condition.
# Autoload as "Nature" (after "Quality").
#   var tree := preload("res://assets/models/nature/oak_mature.glb").instantiate()
#   Nature.dress(tree)                 # current season and quality
#   Nature.set_season("autumn")         # every dressed tree changes its leaves (spring, summer, autumn, winter)
#   Nature.set_wind(Vector2(1, 0.3), 0.6)
# Diseased trees: Nature.dress(tree, "diseased") uses the diseased leaves whatever the season.
extends Node

signal season_changed(season: String)

const TEX := "res://assets/textures/nature/"
const SHADER := preload("res://scripts/nature/foliage_wind.gdshader")
const BARK := ["bark_oak", "bark_pine", "bark_dead", "bark_birch", "moss_bark"]

var season := "summer"
var _cache := {}
var _dressed: Array[WeakRef] = []

func _ready() -> void:
	set_wind(Vector2(1, 0.2), 0.35)
	Quality.changed.connect(func(_l): _cache.clear(); _redress())

func set_wind(direction: Vector2, strength: float) -> void:
	RenderingServer.global_shader_parameter_set("wind_dir", direction.normalized())
	RenderingServer.global_shader_parameter_set("wind_strength", strength)

func set_season(s: String) -> void:
	season = s
	_redress()
	season_changed.emit(s)

func _tier() -> String:
	return Quality.p("texture_tier")

func _load_set(set_name: String) -> Dictionary:
	var tier := _tier()
	var ext := ".png" if tier == "low" else ".webp"
	var d := TEX + set_name + "/" + tier
	var out := {"albedo": load(d + "/albedo" + ext)}
	if tier != "low":
		out.normal = load(d + "/normal" + ext)
		out.orm = load(d + "/orm" + ext)
	return out

func material(kind: String, condition: String = "") -> ShaderMaterial:
	var leafy := kind == "leaves" or kind == "crop"
	var set_name := kind
	if leafy:
		set_name = "leaves_" + (condition if condition == "diseased" else season)
	var key := set_name + "@" + _tier()
	if _cache.has(key):
		return _cache[key]
	var t := _load_set(set_name)
	var m := ShaderMaterial.new()
	m.shader = SHADER
	m.set_shader_parameter("is_leaf", leafy)
	m.set_shader_parameter("low_quality", _tier() == "low")
	m.set_shader_parameter("albedo_tex", t.albedo)
	if t.has("normal"):
		m.set_shader_parameter("normal_tex", t.normal)
		m.set_shader_parameter("orm_tex", t.orm)
	m.set_shader_parameter("uv_scale", 1.0)
	_cache[key] = m
	return m

# Replaces each surface's placeholder material by name (bark_oak, leaves, moss_bark, ...).
func dress(root: Node, condition: String = "") -> void:
	root.set_meta("nature_condition", condition)
	_dressed.append(weakref(root))
	_apply(root, condition)

func _apply(node: Node, condition: String) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		for i in mi.mesh.get_surface_count():
			var m := mi.mesh.surface_get_material(i)
			var nm := m.resource_name if m else ""
			nm = nm.get_slice(".", 0)
			if nm == "leaves" or nm == "crop" or nm in BARK:
				mi.set_surface_override_material(i, material(nm, condition))
			elif nm == "rock":
				mi.set_surface_override_material(i, TextureSet.material("res://assets/textures/world/cliff_rock"))
	for c in node.get_children():
		_apply(c, condition)

func _redress() -> void:
	var keep: Array[WeakRef] = []
	for w in _dressed:
		var n = w.get_ref()
		if n:
			_apply(n, n.get_meta("nature_condition", ""))
			keep.append(w)
	_dressed = keep
