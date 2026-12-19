# Hidden master of a double dungeon's secret room (Gates._fill, meta "ghid"): a ghostly recolour of the theme's master.
#   var echo := EchoMaster.make("boss_slag_colossus"); add_child(echo)     # same model, skeleton and clips as the master
#   echo.play("idle")                                                      # it is a Monster, so play() works as usual
#   EchoMaster.title("boss_slag_colossus")                                 # "The Echo of the Slag Colossus"
# No new model files: the master's own glb is drawn with the echo_ghost shader (pale, see-through, rim-lit, drifting mist bands).
# You can ghost any other model too: EchoMaster.ghost(node, Color("#8fd0ff")).
class_name EchoMaster

const SHADER := preload("res://scripts/gate/echo_ghost.gdshader")
const TINTS := {"boss_drowned_abbot": Color("#7ff0d0"), "boss_slag_colossus": Color("#ffc08a"), "boss_rime_wyrm": Color("#a8dcff"), "boss_rime_wyrm_coiled": Color("#a8dcff"),
	"boss_rootmother": Color("#b8f08a"), "boss_ossuary_colossus": Color("#d8f0c8"), "boss_breach_herald": Color("#ff9ab0")}
const NAMES := {"boss_drowned_abbot": "the Drowned Abbot", "boss_slag_colossus": "the Slag Colossus", "boss_rime_wyrm": "the Rime Wyrm", "boss_rime_wyrm_coiled": "the Rime Wyrm",
	"boss_rootmother": "the Rootmother", "boss_ossuary_colossus": "the Ossuary Colossus", "boss_breach_herald": "the Breach Herald"}

static func title(master_id: String) -> String:
	return "The Echo of " + NAMES.get(master_id, master_id.capitalize())

static func make(master_id: String) -> Monster:
	var m := Monster.make(master_id)
	m.name = "Echo_" + master_id
	m.set_meta("echo", true)
	m.ready.connect(func(): ghost(m, TINTS.get(master_id, Color("#a8dcff"))))
	return m

static func ghost(node: Node3D, tint: Color, opacity := 0.62) -> void:
	for mi in node.find_children("*", "MeshInstance3D", true, false):
		var m3 := mi as MeshInstance3D
		var own := m3.get_active_material(0)
		var g := ShaderMaterial.new(); g.shader = SHADER
		g.set_shader_parameter("tint", tint)
		g.set_shader_parameter("opacity", opacity)
		if own is BaseMaterial3D:
			var b := own as BaseMaterial3D
			if b.albedo_texture: g.set_shader_parameter("albedo_tex", b.albedo_texture)
			if b.emission_enabled and b.emission_texture:
				g.set_shader_parameter("emission_tex", b.emission_texture)
				g.set_shader_parameter("has_emission", true)
		m3.material_override = g
		m3.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
