class_name LefLounge
extends Control
## Lefisha's Lounge (port of rLefVisit): the home of the goddess you married, above the world. A floor of cut marble
## ringed with gilded columns in a pink sky, clouds below, petals falling, and Lefisha on her daybed of light.
## Talk with her, rest beside her once a day (full health, +2 potions), or return to Aldmoor.
## hall() builds the place; the character creator (lounge.gd) stands you in the same one at dusk.

const KIT := "res://assets/models/props/lounge_kit.glb"   # tools/art_kit/scripts/lounge_props.py
const BAYS := 16
const SEAT_K := 1.25                                      # her size there: as tall as you
var g
var people
var cam: Camera3D
var msg: Label
var t := 0.0
var vp: SubViewport


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var svc := SubViewportContainer.new(); svc.stretch = true; svc.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR; svc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); add_child(svc)
	vp = SubViewport.new(); vp.own_world_3d = true; svc.add_child(vp)
	var room := Node3D.new(); vp.add_child(room); hall(room, true, Vector2(0.0, -3.2), 0.0)
	var key := OmniLight3D.new(); key.light_color = Color("#fff0ea"); key.light_energy = 1.2; key.omni_range = 9.0; key.position = Vector3(-1.6, 2.6, 0.6); vp.add_child(key)
	cam = Camera3D.new(); cam.fov = 42.0; vp.add_child(cam)
	# the panel
	var sb := StyleBoxFlat.new(); sb.bg_color = Color("#2a1c22ee"); sb.border_color = Color("#c8a060"); sb.set_border_width_all(2); sb.set_corner_radius_all(8); sb.set_content_margin_all(12)
	var pan := PanelContainer.new(); pan.add_theme_stylebox_override("panel", sb); pan.position = Vector2(14, 14); pan.custom_minimum_size = Vector2(320, 0); add_child(pan)
	var v := VBoxContainer.new(); pan.add_child(v)
	var t1 := Label.new(); t1.text = "Lefisha's Lounge"; t1.add_theme_font_size_override("font_size", 24); t1.add_theme_color_override("font_color", Color("#ffcf6a")); v.add_child(t1)
	var married: bool = Talk.st(g).get("wed") == "n:Lefisha"
	var t2 := Label.new(); t2.text = "Home of the goddess you married. Only you may enter." if married else "Her door opens for the most faithful."; t2.autowrap_mode = TextServer.AUTOWRAP_WORD; t2.custom_minimum_size.x = 300; v.add_child(t2)
	for b in [["Talk with Lefisha", talk], ["Rest beside her (once a day)", rest], ["Return to Aldmoor", leave]]:
		var bt := Button.new(); bt.text = b[0]; bt.pressed.connect(b[1]); v.add_child(bt)
	msg = Label.new(); msg.autowrap_mode = TextServer.AUTOWRAP_WORD; msg.custom_minimum_size.x = 300; msg.add_theme_color_override("font_color", Color("#ffd8f0")); v.add_child(msg)


func _process(dt: float) -> void:
	t += dt
	cam.position = Vector3(-0.75 + sin(t * 0.08) * 0.35, 1.75, 2.1)   # she sits right of the panel
	cam.look_at(Vector3(-0.75, 1.15, -3.2))


func talk() -> void:
	g.talk_ui.open({"key": "n:Lefisha", "name": "Lefisha"})
	g.talk_ui.get_parent().move_child(g.talk_ui, -1)


func rest() -> void:
	msg.text = people.rest()


func leave() -> void:
	if g.talk_ui.visible: g.talk_ui.close()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	queue_free()
	people.lounge = null


func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and e.physical_keycode == KEY_ESCAPE and not g.talk_ui.visible:
		leave(); get_viewport().set_input_as_handled()


## the hall above the clouds: floor, ring of columns, hangings, lemon trees, fires, falling petals, its sky and its
## light, and Lefisha seated on her daybed at `bed` (x, z), turned by `ry`. day: pink daylight, else the dusk
static func hall(par: Node3D, day: bool, bed: Vector2, ry: float) -> void:
	var sun_at := (Vector3(-0.55, 0.6, 0.6) if day else Vector3(0.1, 0.12, -1.0)).normalized()
	var sky := ShaderMaterial.new(); sky.shader = load("res://scripts/sky/sky_lemonade.gdshader")   # the game's own sky, held at one hour
	var P := {"sun_dir": sun_at, "clouds_tex": load("res://assets/textures/sky/clouds.png"), "tw": 0.3 if day else 1.0, "cloud": 0.5, "cloud_speed": 0.0015}
	for c: Array in [["day_top", "#a9a4d8", "#4a3a62"], ["day_horizon", "#ffd6e2", "#c0708a"], ["dusk_horizon", "#ffc4d2", "#ffa46a"], ["cloud_day", "#fff2f6", "#c88a96"], ["sun_col", "#fff0d8", "#ffd0a0"]]:
		P[c[0]] = Color(c[1] if day else c[2])
	var haze := Color("#ffdce8" if day else "#f0a07c").srgb_to_linear(); P["fogc"] = Vector3(haze.r, haze.g, haze.b)
	for k: String in P: sky.set_shader_parameter(k, P[k])
	var env := Environment.new(); env.background_mode = Environment.BG_SKY; env.sky = Sky.new(); env.sky.sky_material = sky; env.sky.radiance_size = Sky.RADIANCE_SIZE_64
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.ambient_light_color = Color("#ffeef4" if day else "#e8c4c4"); env.ambient_light_energy = 0.42 if day else 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC; env.tonemap_white = 1.5 if day else 1.25; env.glow_enabled = Art.tier() != "low"; env.glow_intensity = 0.5; env.glow_bloom = 0.04
	var we := WorldEnvironment.new(); we.environment = env; par.add_child(we)
	var sun := DirectionalLight3D.new(); sun.light_color = Color("#fff2e0" if day else "#ffb47a"); sun.light_energy = 0.6 if day else 1.5; sun.basis = Basis.looking_at(-sun_at)
	sun.shadow_enabled = Art.tier() != "low"; sun.directional_shadow_max_distance = 32.0; par.add_child(sun)
	# the sea of clouds
	var sea := MeshInstance3D.new(); var pl := PlaneMesh.new(); pl.size = Vector2(460, 460); pl.subdivide_width = 160; pl.subdivide_depth = 160; sea.mesh = pl; sea.position.y = -7.0
	var sm := ShaderMaterial.new(); sm.shader = load("res://scripts/sky/cloud_sea.gdshader"); sm.set_shader_parameter("clouds_tex", P.clouds_tex); sm.set_shader_parameter("sun_dir", sun_at)
	sm.set_shader_parameter("lit", Color("#fffafa" if day else "#ffc49a")); sm.set_shader_parameter("shade", Color("#e8bcd0" if day else "#8a5a78"))
	sea.material_override = sm; sea.custom_aabb = AABB(Vector3(-230, -30, -230), Vector3(460, 80, 460)); par.add_child(sea)
	# the hall itself: one bay of the ring, turned round it, a cloth in every second gap and lemon trees at four of them
	var kit := HomeKit.model(KIT); var trees := HomeKit.model("res://assets/models/props/hall_kit.glb"); par.add_child(kit)
	var bay: Node3D = kit.find_child("lounge_bay", true, false); var cloth: Node3D = kit.find_child("lounge_drape", true, false); var tree: Node3D = trees.find_child("lemontree", true, false)
	for i in BAYS:
		var a := i * TAU / BAYS
		var b: Node3D = bay.duplicate(); b.rotation.y = a + PI / BAYS; kit.add_child(b)
		if i % 2 == 0: var c: Node3D = cloth.duplicate(); c.rotation.y = a; kit.add_child(c)
		for s: float in ([-0.13, 0.13] if i % 4 == 0 else []):
			var tr: Node3D = tree.duplicate(); tr.position = Vector3(sin(a + s), 0, -cos(a + s)) * 11.0; tr.rotation.y = i + s * 9.0; kit.add_child(tr)
	bay.free(); cloth.free(); trees.free()
	for x: float in [-3.3, 3.3]: HouseKit.brazier(par, Vector3(bed.x + x, 0, bed.y - 1.6), 7.0, "world/white_marble")
	var couch: Node3D = kit.find_child("daybed", true, false); couch.position = Vector3(bed.x, 0, bed.y); couch.rotation.y = ry
	# petals, drifting down
	var pet: MeshInstance3D = kit.find_child("petal", true, false); var fall := GPUParticles3D.new(); fall.draw_pass_1 = pet.mesh; fall.material_override = pet.get_surface_override_material(0); pet.free()
	var pm := ParticleProcessMaterial.new(); pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX; pm.emission_box_extents = Vector3(11, 3, 11)
	pm.direction = Vector3(0.2, -1, 0.1); pm.spread = 20.0; pm.initial_velocity_min = 0.35; pm.initial_velocity_max = 0.6; pm.gravity = Vector3.ZERO
	pm.particle_flag_rotate_y = true; pm.angle_max = 360.0; pm.angular_velocity_min = -90.0; pm.angular_velocity_max = 90.0
	pm.turbulence_enabled = true; pm.turbulence_noise_strength = 0.35; pm.turbulence_noise_scale = 4.0; pm.turbulence_influence_max = 0.06
	fall.process_material = pm; fall.amount = maxi(12, int(110 * float(Quality.p("particle_amount")))); fall.lifetime = 16.0; fall.preprocess = 16.0; fall.position.y = 6.5
	fall.visibility_aabb = AABB(Vector3(-14, -12, -14), Vector3(28, 18, 28)); fall.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; par.add_child(fall)
	# Lefisha
	var lef := Folk.make("robe", "#fbf4ff", "#f0d8f8", 1.0, 77, "lefisha"); lef.look = false; lef.scale = Vector3.ONE * SEAT_K
	lef.player_ref = {"x": 0.0, "z": 5.0}   # someone to be with: only a lively body can sit on a seat
	lef.position = Vector3(bed.x, 0.28, bed.y) + Vector3(0, 0, 0.1).rotated(Vector3.UP, ry); lef.rotation.y = ry; par.add_child(lef); lef.home_pose("sit_chair")
	var halo := OmniLight3D.new(); halo.light_color = Color("#fff0c8"); halo.light_energy = 0.2 if day else 0.5; halo.omni_range = 5.0; halo.position = Vector3(bed.x, 2.7, bed.y + 0.9); par.add_child(halo)
