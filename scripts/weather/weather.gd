# Weather: rain, snow, falling ash with embers (Burning Wastes, Ashenfall), dust (desert) and highstorms
# (a wall of storm that sweeps across the land; the old game's highstorm). Put this node under the camera rig.
#   $Weather.set_weather("rain", 0.8)      # kind, intensity 0..1
#   $Weather.set_weather("clear")
# Counts follow Quality.p("particle_amount"); highstorms also push Nature's wind to 2.0.
extends Node3D

const TEX := "res://assets/textures/weather/"
const KINDS := {
	"rain":  {"tex": "rain",  "amount": 3000, "size": Vector2(0.02, 0.5), "speed": 18.0, "color": Color(0.7, 0.75, 0.85, 0.55), "wind": 0.6, "fog": 0.02},
	"snow":  {"tex": "snow",  "amount": 2000, "size": Vector2(0.07, 0.07), "speed": 1.6, "color": Color(1, 1, 1, 0.9), "wind": 0.4, "fog": 0.03},
	"ash":   {"tex": "ash",   "amount": 1500, "size": Vector2(0.06, 0.06), "speed": 0.8, "color": Color(0.35, 0.33, 0.32, 0.8), "wind": 0.3, "fog": 0.035, "embers": true},
	"dust":  {"tex": "dust",  "amount": 600,  "size": Vector2(1.5, 1.5), "speed": 4.0, "color": Color(0.8, 0.65, 0.45, 0.25), "wind": 1.0, "fog": 0.04},
	"highstorm": {"tex": "rain", "amount": 5000, "size": Vector2(0.03, 0.8), "speed": 30.0, "color": Color(0.6, 0.65, 0.75, 0.6), "wind": 2.0, "fog": 0.08},
}

@export var environment: WorldEnvironment
var kind := "clear"
var _p: GPUParticles3D
var _embers: GPUParticles3D

func _ready() -> void:
	_p = _make(); add_child(_p)
	_embers = _make(); add_child(_embers)
	set_weather("clear")
	Quality.changed.connect(func(_l): set_weather(kind))

func _make() -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.local_coords = false
	p.lifetime = 3.0
	p.visibility_aabb = AABB(Vector3(-30, -20, -30), Vector3(60, 50, 60))
	p.position = Vector3(0, 15, 0)
	return p

func set_weather(k: String, intensity: float = 1.0) -> void:
	kind = k
	if not KINDS.has(k):
		_p.emitting = false; _embers.emitting = false
		Nature.set_wind(Vector2(1, 0.2), 0.35)
		if environment: environment.environment.fog_density = 0.005
		return
	var K: Dictionary = KINDS[k]
	var n := int(K.amount * intensity * Quality.p("particle_amount"))
	_setup(_p, K.tex, n, K.size, K.speed, K.color, false)
	if K.get("embers", false):
		_setup(_embers, "ember", int(n * 0.15), Vector2(0.04, 0.04), 1.0, Color(1.0, 0.5, 0.15, 1), true)
	else:
		_embers.emitting = false
	Nature.set_wind(Vector2(1, 0.3), lerp(0.35, float(K.wind), intensity))
	if environment: environment.environment.fog_density = lerp(0.005, float(K.fog), intensity)

func _setup(p: GPUParticles3D, tex: String, n: int, size: Vector2, speed: float, color: Color, glow: bool) -> void:
	p.emitting = n > 0
	p.amount = max(1, n)
	p.lifetime = 30.0 / max(speed, 0.5)
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(25, 1, 25)
	pm.direction = Vector3(0.15, -1, 0.05)
	pm.spread = 6.0
	pm.initial_velocity_min = speed * 0.8
	pm.initial_velocity_max = speed * 1.2
	pm.gravity = Vector3.ZERO
	pm.turbulence_enabled = speed < 5.0
	pm.color = color
	p.process_material = pm
	var q := QuadMesh.new()
	q.size = size
	var m := StandardMaterial3D.new()
	m.albedo_texture = load(TEX + tex + ".png")
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y if size.y > size.x * 2.0 else BaseMaterial3D.BILLBOARD_PARTICLES
	if glow:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = 3.0
	q.material = m
	p.draw_pass_1 = q
