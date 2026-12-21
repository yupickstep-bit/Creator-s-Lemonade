# Wisp: one shared model (assets/models/creatures/wisp/wisp.glb), 19 kinds from data/wisp_kinds.json.
#   var w := Wisp.make("wisp_ember"); add_child(w); w.play("idle_hover")
# Animations: idle_hover, idle_flicker, drift, dash, blink_out, blink_in, spawn_ignite, attack_spark_spiral,
# attack_burst, hit_light, hit_heavy, stagger, death_fade.
class_name Wisp
extends Node3D

const MODEL := preload("res://assets/models/creatures/wisp/wisp.glb")
const SHADER := preload("res://scripts/creatures/wisp.gdshader")
static var _kinds := {}

var kind := "wisp"
var anim: AnimationPlayer
var light: OmniLight3D
var sparks: GPUParticles3D
var smoke: GPUParticles3D
var _mat: ShaderMaterial
var _t := 0.0

static func make(kind_id: String) -> Wisp:
	if _kinds.is_empty():
		_kinds = JSON.parse_string(FileAccess.open("res://data/wisp_kinds.json", FileAccess.READ).get_as_text())
	var w := Wisp.new(); w.kind = kind_id if _kinds.has(kind_id) else "wisp"
	return w

func _ready() -> void:
	var k: Dictionary = _kinds[kind]
	var model: Node3D = MODEL.instantiate(); add_child(model)
	anim = model.find_child("AnimationPlayer", true, false)
	if anim:   # its hover and drift go round and round (set on every wisp: the file's own clips play once and stop)
		for cn in ["idle_hover", "idle_flicker", "drift", "dash"]:
			if anim.has_animation(cn): anim.get_animation(cn).loop_mode = Animation.LOOP_LINEAR
	_mat = ShaderMaterial.new(); _mat.shader = SHADER
	_mat.set_shader_parameter("core_colour", Color(k.core)); _mat.set_shader_parameter("flame_colour", Color(k.flame))
	_mat.set_shader_parameter("edge_colour", Color(k.edge)); _mat.set_shader_parameter("smoke_colour", Color(k.smoke))
	if kind == "wisp_void":
		_mat.set_shader_parameter("dark_flame", 1.0)
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).material_override = _mat
		(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var skel: Skeleton3D = model.find_children("*", "Skeleton3D", true, false)[0]
	# light on the core
	var at := BoneAttachment3D.new(); at.bone_name = "socket_light"; skel.add_child(at)
	light = OmniLight3D.new(); light.light_color = Color(k.light); light.omni_range = 5.0; light.light_energy = 1.6
	at.add_child(light)
	# sparks around the core and smoke off the tail
	sparks = _particles(Color(k.sparks), 24, 0.8, 0.012, Vector3(0, 0.6, 0)); at.add_child(sparks)
	var at2 := BoneAttachment3D.new(); at2.bone_name = "socket_particles_trail"; skel.add_child(at2)
	smoke = _particles(Color(k.smoke), 16, 1.4, 0.05, Vector3(0, 0.15, 0)); at2.add_child(smoke)
	Quality.changed.connect(_on_quality)   # a method (not a lambda), so it disconnects when the wisp is freed
	_apply_quality()
	play("idle_hover")

func play(name: String) -> void:
	if anim and anim.has_animation(name): anim.play(name)
	match name:
		"blink_out", "death_fade": _fade_to(0.0, 0.4 if name == "blink_out" else 1.6)
		"blink_in", "spawn_ignite": _fade_to(1.0, 0.4)

func _fade_to(v: float, secs: float) -> void:
	var tw := create_tween(); tw.tween_method(func(x): _mat.set_shader_parameter("fade", x); light.light_energy = 1.6 * x, _mat.get_shader_parameter("fade") if _mat.get_shader_parameter("fade") != null else 1.0, v, secs)

func _process(delta: float) -> void:
	_t += delta
	if light: light.light_energy = (1.5 + 0.25 * sin(_t * 9.0) + 0.15 * sin(_t * 23.0)) * float(_mat.get_shader_parameter("fade") if _mat.get_shader_parameter("fade") != null else 1.0)

func _on_quality(_l) -> void:
	_apply_quality()

func _apply_quality() -> void:
	var low: bool = Quality.level == Quality.Level.LOW
	_mat.set_shader_parameter("low_quality", low)
	light.shadow_enabled = Quality.level == Quality.Level.HIGH
	smoke.emitting = not low
	sparks.amount = 8 if low else (24 if Quality.level == Quality.Level.MEDIUM else 48)

func _particles(col: Color, amount: int, life: float, size: float, vel: Vector3) -> GPUParticles3D:
	var p := GPUParticles3D.new(); p.amount = amount; p.lifetime = life; p.local_coords = false
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE; pm.emission_sphere_radius = 0.08
	pm.direction = vel.normalized() if vel.length() > 0 else Vector3.UP; pm.initial_velocity_min = vel.length() * 0.5; pm.initial_velocity_max = vel.length()
	pm.gravity = Vector3.ZERO; pm.scale_min = 0.6; pm.scale_max = 1.2
	var ramp := Gradient.new(); ramp.set_color(0, col); ramp.set_color(1, Color(col, 0.0))
	var gt := GradientTexture1D.new(); gt.gradient = ramp; pm.color_ramp = gt
	p.process_material = pm
	var q := QuadMesh.new(); q.size = Vector2(size, size)
	var m := StandardMaterial3D.new(); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES; m.vertex_color_use_as_albedo = true; m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	q.material = m; p.draw_pass_1 = q
	return p
