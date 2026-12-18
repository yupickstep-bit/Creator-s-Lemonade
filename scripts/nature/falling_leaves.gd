# FallingLeaves: a cheap GPU particle drift of leaves around the camera. Add as a child of the camera rig.
# Leaves use the broadleaf cell of the current season's atlas; amount follows Quality.p("particle_amount").
# Most in autumn, a few in summer, none in winter (snow is the weather system's job).
extends GPUParticles3D

const PER_SEASON := {"spring": 40, "summer": 25, "autumn": 160, "winter": 0, "diseased": 90}

func _ready() -> void:
	local_coords = false
	lifetime = 9.0
	visibility_aabb = AABB(Vector3(-25, -10, -25), Vector3(50, 30, 50))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(20, 2, 20)
	pm.direction = Vector3(0.3, -1, 0.1)
	pm.spread = 25.0
	pm.initial_velocity_min = 0.4
	pm.initial_velocity_max = 1.0
	pm.gravity = Vector3(0, -0.5, 0)
	pm.angular_velocity_min = -180.0
	pm.angular_velocity_max = 180.0
	pm.turbulence_enabled = true
	pm.turbulence_noise_strength = 1.5
	pm.scale_min = 0.08
	pm.scale_max = 0.14
	process_material = pm
	position = Vector3(0, 10, 0)
	_rebuild()
	Nature.season_changed.connect(func(_s): _rebuild())
	Quality.changed.connect(func(_l): _rebuild())

func _rebuild() -> void:
	var n := int(PER_SEASON.get(Nature.season, 30) * Quality.p("particle_amount"))
	emitting = n > 0
	amount = max(1, n)
	var quad := QuadMesh.new()
	var m := StandardMaterial3D.new()
	m.albedo_texture = load("res://assets/textures/nature/leaves_%s/medium/albedo.webp" % Nature.season)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.uv1_scale = Vector3(0.12, 0.12, 1)          # one leaf from the broadleaf cell
	m.uv1_offset = Vector3(0.2, 0.3, 0)
	quad.material = m
	draw_pass_1 = quad
