class_name LefLounge
extends Control
## Lefisha's Lounge (port of rLefVisit): the home of the goddess you married, above the world. A floor of white
## stone ringed with columns in a pink sky, clouds below, petals falling, and Lefisha on a daybed of light.
## Talk with her, rest beside her once a day (full health, +2 potions), or return to Aldmoor.

var g
var people
var cam: Camera3D
var petals: Array = []
var msg: Label
var t := 0.0
var vp: SubViewport


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var svc := SubViewportContainer.new(); svc.stretch = true; svc.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR; svc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); add_child(svc)
	vp = SubViewport.new(); vp.own_world_3d = true; svc.add_child(vp)
	var env := Environment.new(); env.background_mode = Environment.BG_COLOR; env.background_color = Color("#f4d8e8")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.ambient_light_color = Color("#fff4f8"); env.ambient_light_energy = 0.8
	env.fog_enabled = true; env.fog_light_color = Color("#f8e0ec"); env.fog_density = 0.02
	var we := WorldEnvironment.new(); we.environment = env; vp.add_child(we)
	var sun := DirectionalLight3D.new(); sun.light_color = Color("#fff0d8"); sun.light_energy = 0.8; sun.rotation = Vector3(-0.9, 0.5, 0); vp.add_child(sun)
	cam = Camera3D.new(); cam.fov = 42.0; cam.position = Vector3(0, 2.2, 4.2); vp.add_child(cam)
	var white := StandardMaterial3D.new(); white.albedo_color = Color("#faf6f0"); white.roughness = 0.3
	var fl := MeshInstance3D.new(); var cy := CylinderMesh.new(); cy.top_radius = 14; cy.bottom_radius = 14; cy.height = 0.2; cy.radial_segments = 48; fl.mesh = cy
	var fm := StandardMaterial3D.new(); fm.albedo_color = Color("#f4eef0"); fm.roughness = 0.15; fm.metallic_specular = 0.8; fl.material_override = fm; fl.position.y = -0.1; vp.add_child(fl)
	for i in 12:
		var a := i / 12.0 * TAU
		var c := MeshInstance3D.new(); var cm := CylinderMesh.new(); cm.top_radius = 0.35; cm.bottom_radius = 0.42; cm.height = 7.0; c.mesh = cm; c.material_override = white
		c.position = Vector3(cos(a) * 12.0, 3.5, sin(a) * 12.0); vp.add_child(c)
	var cloud := StandardMaterial3D.new(); cloud.albedo_color = Color(1, 1, 1, 0.75); cloud.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; cloud.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for i in 22:
		var cl := MeshInstance3D.new(); var sm := SphereMesh.new(); var r := 2.0 + randf() * 3.0; sm.radius = r; sm.height = r * 2.0; cl.mesh = sm; cl.material_override = cloud
		var a2 := randf() * TAU; var rr := 22.0 + randf() * 16.0
		cl.position = Vector3(cos(a2) * rr, -2.0 + randf() * 10.0, sin(a2) * rr); cl.scale.y = 0.45; vp.add_child(cl)
	var pm := StandardMaterial3D.new(); pm.albedo_color = Color("#ff9ac8"); pm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var pmesh := BoxMesh.new(); pmesh.size = Vector3(0.08, 0.02, 0.06)
	for i in 160:
		var pe := MeshInstance3D.new(); pe.mesh = pmesh; pe.material_override = pm
		pe.position = Vector3(randf_range(-13, 13), randf() * 12.0, randf_range(-13, 13)); vp.add_child(pe); petals.append(pe)
	var bed := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = Vector3(2.6, 0.45, 1.1); bed.mesh = bm
	var bmat := StandardMaterial3D.new(); bmat.albedo_color = Color("#f8e8f4"); bmat.emission_enabled = true; bmat.emission = Color("#3a2030"); bed.material_override = bmat
	bed.position = Vector3(0, 0.22, -3.4); vp.add_child(bed)
	var lef := Folk.make("robe", "#fbf4ff", "#f0d8f8", 1.0, 77, "lefisha"); lef.look = false
	lef.scale = Vector3.ONE   # her own room and camera: kept at the size it was framed for
	lef.position = Vector3(0, 0, -2.6); vp.add_child(lef)
	var halo := OmniLight3D.new(); halo.light_color = Color("#fff4c0"); halo.light_energy = 2.0; halo.omni_range = 4.0; halo.position = Vector3(0, 2.6, -2.7); vp.add_child(halo)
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
	cam.position.x = sin(t * 0.08) * 0.8
	cam.look_at(Vector3(0, 1.5, -3))
	for pe in petals:
		pe.position.y -= dt * 0.4
		pe.rotation.y += dt
		if pe.position.y < 0.0: pe.position.y = 12.0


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
