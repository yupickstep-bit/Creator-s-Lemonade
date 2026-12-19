# Gate break tear (Gates.break_gate): stands in the wild where a gate broke.
#   var tear := GateTear.make("A"); tear.position = spot; world.add_child(tear)     # rank E, D, C, B, A, S or "red"
#   GateTear.seal(tear)                                   # when the break is quelled: the rip closes, then frees itself
# The tear is about 2 m wide and 4 m tall, its foot at y = 0. Potato/Light: a flat upright sprite
# (assets/textures/gate/_tear/tear_<rank>.png). Full/High: the animated shader, plus a light in the rank's colour.
class_name GateTear

const SHADER := preload("res://scripts/gate/gate_tear.gdshader")
const NOISE := "res://assets/textures/gate/_portal/portal_noise.png"
const SPRITE := "res://assets/textures/gate/_tear/tear_%s.png"

static func make(rank := "E", height := 4.0) -> Node3D:
	var root := Node3D.new(); root.name = "GateTear"
	var col: Color = GatePortal.RANKS.get(rank, GatePortal.RANKS["E"])
	var tier := str(Quality.p("texture_tier"))
	if tier == "potato" or tier == "low":
		var s := Sprite3D.new(); s.name = "Sprite"
		var p := SPRITE % rank
		s.texture = load(p if ResourceLoader.exists(p) else SPRITE % "E")
		s.pixel_size = height / 512.0
		s.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
		s.shaded = false
		s.position.y = height * 0.5
		root.add_child(s)
	else:
		var q := QuadMesh.new(); q.size = Vector2(height * 0.5, height)
		var mi := MeshInstance3D.new(); mi.name = "Rip"; mi.mesh = q
		var m := ShaderMaterial.new(); m.shader = SHADER
		m.set_shader_parameter("noise_tex", load(NOISE))
		m.set_shader_parameter("rank_colour", col)
		mi.material_override = m
		mi.position.y = height * 0.5
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.extra_cull_margin = height                     # the shader billboards the quad, so keep it from being culled early
		root.add_child(mi)
		var l := OmniLight3D.new(); l.name = "Light"
		l.light_color = col; l.light_energy = 2.0; l.omni_range = height * 2.0; l.shadow_enabled = false
		l.position.y = height * 0.5
		root.add_child(l)
		root.set_meta("mat", m)
	# opens over half a second
	root.scale = Vector3(1, 0.01, 1)
	root.ready.connect(func(): root.create_tween().tween_property(root, "scale", Vector3.ONE, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT))
	return root

static func seal(tear: Node3D, seconds := 1.8) -> void:
	var tw := tear.create_tween()
	if tear.has_meta("mat"):
		var m: ShaderMaterial = tear.get_meta("mat")
		tw.tween_method(func(v: float): m.set_shader_parameter("seal", v), 0.0, 1.0, seconds)
		var l := tear.get_node_or_null("Light") as OmniLight3D
		if l:
			tw.parallel().tween_property(l, "light_energy", 0.0, seconds)
	else:
		var s := tear.get_node("Sprite") as Sprite3D
		tw.tween_property(tear, "scale", Vector3(0.02, 1.0, 1.0), seconds).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.parallel().tween_property(s, "modulate:a", 0.0, seconds)
	tw.tween_callback(tear.queue_free)
