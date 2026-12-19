# Boss phase change (A and S rank bosses) for Gates._boss_tick, next to the line that plays "roar_phase2":
#   boss.play("roar_phase2"); BossEnrage.start(boss, rank)          # glow ramps up over the roar and stays
#   BossEnrage.stop(boss)                                           # on death (fades out over half a second)
# What it does: raises the emission already baked into the boss (slag seams, ice crown, grave-light...), adds a pulsing
# rim aura in the boss's own glow colour, and one light at chest height. Potato/Light skip the light and the aura.
class_name BossEnrage

const AURA := preload("res://scripts/gate/elite_aura.gdshader")
const GLOW := {"boss_drowned_abbot": Color("#40e6b3"), "boss_slag_colossus": Color("#ff7314"), "boss_rime_wyrm": Color("#66bfff"), "boss_rime_wyrm_coiled": Color("#66bfff"),
	"boss_rootmother": Color("#80f24d"), "boss_ossuary_colossus": Color("#4dff80"), "boss_breach_herald": Color("#f22640")}
const RANK_GAIN := {"A": 3.0, "S": 4.5}          # how many times brighter the baked glow gets
const LIGHT := "EnrageLight"

static func start(boss: Node3D, rank := "A", seconds := 1.6, colour := Color(0, 0, 0, 0), with_aura := true) -> void:
	var c := colour
	if c.a == 0.0:
		c = GLOW.get((boss as Monster).id if boss is Monster else "", Color("#ff4020"))
	var gain: float = RANK_GAIN.get(rank, 3.0)
	var tier := str(Quality.p("texture_tier"))
	var cheap := tier == "potato" or tier == "low"
	var mats: Array[BaseMaterial3D] = []
	var aura: ShaderMaterial = null
	if not cheap and with_aura:
		aura = ShaderMaterial.new(); aura.shader = AURA
		aura.set_shader_parameter("aura_colour", c)
		aura.set_shader_parameter("strength", 0.0)
		aura.set_shader_parameter("pulse_speed", 5.0)
		aura.set_shader_parameter("pulse_amount", 0.35)
	for mi in boss.find_children("*", "MeshInstance3D", true, false):
		var m3 := mi as MeshInstance3D
		for s in m3.get_surface_override_material_count():
			var own := m3.get_active_material(s)
			if own is BaseMaterial3D:
				var d: BaseMaterial3D = own.duplicate()        # own copy, so other bosses of the same kind stay calm
				if not d.emission_enabled:
					d.emission_enabled = true; d.emission = c; d.emission_energy_multiplier = 0.0
				d.set_meta("calm_energy", d.emission_energy_multiplier)
				m3.set_surface_override_material(s, d); mats.append(d)
		if aura:
			m3.material_overlay = aura
	var light: OmniLight3D = null
	if not cheap:
		light = OmniLight3D.new(); light.name = LIGHT
		light.light_color = c; light.light_energy = 0.0; light.omni_range = 9.0; light.shadow_enabled = false
		var h := Monster.height((boss as Monster).id) if boss is Monster else 3.0
		light.position = Vector3(0, maxf(h, 2.0) * 0.6, 0)
		boss.add_child(light)
	boss.set_meta("enraged", true)
	var tw := boss.create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_method(func(v: float):
		for d in mats:
			var calm: float = d.get_meta("calm_energy")
			d.emission_energy_multiplier = lerpf(calm, maxf(calm, 0.6) * gain, v)
		if aura: aura.set_shader_parameter("strength", v * (1.6 if rank == "S" else 1.1))
		if light: light.light_energy = v * (4.0 if rank == "S" else 2.5)
	, 0.0, 1.0, seconds)

static func stop(boss: Node3D, seconds := 0.5) -> void:
	if not boss.get_meta("enraged", false):
		return
	boss.set_meta("enraged", false)
	var light := boss.get_node_or_null(LIGHT) as OmniLight3D
	var meshes := boss.find_children("*", "MeshInstance3D", true, false)
	var e0 := light.light_energy if light else 0.0
	var tw := boss.create_tween()
	tw.tween_method(func(v: float):
		if light: light.light_energy = e0 * v
		for mi in meshes:
			var m3 := mi as MeshInstance3D
			if m3.material_overlay is ShaderMaterial: (m3.material_overlay as ShaderMaterial).set_shader_parameter("strength", v)
			for s in m3.get_surface_override_material_count():
				var d := m3.get_surface_override_material(s)
				if d is BaseMaterial3D and d.has_meta("calm_energy"):
					(d as BaseMaterial3D).emission_energy_multiplier = lerpf(float(d.get_meta("calm_energy")), (d as BaseMaterial3D).emission_energy_multiplier, v)
	, 1.0, 0.0, seconds)
	tw.tween_callback(_finish.bind(boss))

static func _finish(boss: Node3D) -> void:
	var light := boss.get_node_or_null(LIGHT)
	if light:
		light.queue_free()
	for mi in boss.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).material_overlay = null
