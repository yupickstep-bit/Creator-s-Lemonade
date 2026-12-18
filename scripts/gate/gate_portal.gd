# Tex.gate_portal(rank) -> GatePortal.material(rank). Ranks E grey, D green, C blue, B purple, A gold, S red; "red" = red gate.
# Animate the gate by tweening material.set_shader_parameter("state", ...): 0 -> 1 opening, 1 idle, 1 -> 2 breaking.
class_name GatePortal
const SHADER := preload("res://scripts/gate/gate_portal.gdshader")
const NOISE := "res://assets/textures/gate/_portal/portal_noise.png"
const RANKS := {"E": Color("#9a9aa4"), "D": Color("#3fbf5a"), "C": Color("#3a7bff"), "B": Color("#a24cff"), "A": Color("#ffc23a"), "S": Color("#ff3030"), "red": Color("#c01010")}

static func material(rank: String) -> ShaderMaterial:
	var m := ShaderMaterial.new(); m.shader = SHADER
	m.set_shader_parameter("noise_tex", load(NOISE))
	m.set_shader_parameter("rank_colour", RANKS.get(rank, RANKS["E"]))
	m.set_shader_parameter("red_gate", rank == "red")
	if rank == "red": m.set_shader_parameter("core_colour", Color(0.12, 0.0, 0.0))
	if Quality.p("texture_tier") == "potato": m.set_shader_parameter("intensity", 2.0)
	return m

static func open(m: ShaderMaterial, node: Node, seconds := 1.5) -> void:
	m.set_shader_parameter("state", 0.0)
	node.create_tween().tween_method(func(v): m.set_shader_parameter("state", v), 0.0, 1.0, seconds)

static func shatter(m: ShaderMaterial, node: Node, seconds := 1.2) -> void:
	node.create_tween().tween_method(func(v): m.set_shader_parameter("state", v), 1.0, 2.0, seconds)
