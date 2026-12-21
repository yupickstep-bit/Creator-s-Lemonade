extends Node
## Pictures of the townsfolk's clips (task #45) for judging them: every folk clip frozen part-way through, six to a
## picture with its name under each body, close-ups of the work clips with their tools, a row per role, and a
## look-at check (heads turned to the camera). Needs a real display (not --headless):
##   SHOTS_DIR=/tmp/x xvfb-run -a -s "-screen 0 1280x800x24" godot --path . --rendering-driver opengl3 --resolution 1280x800 -- --folkanimshots
## FOLK_CLIPS=<substring> only pictures clips whose name contains it (add FOLK_CLOSE=1 for their work close-ups too); FOLK_AT=<0..1> freezes at that point (default 0.35).
var g
var out := ""


class Who:
	var x := 0.0
	var z := 0.0


func _ready() -> void:
	g = get_parent()
	out = OS.get_environment("SHOTS_DIR")
	if out == "": out = ProjectSettings.globalize_path("user://shots")
	DirAccess.make_dir_recursive_absolute(out)
	await _wait(5)
	Saves.delete_slot(4)
	g.new_game(4)
	await _wait(10)
	if g.hud: g.hud.visible = false
	var stage := Node3D.new(); stage.position = Vector3(400, 300, 400); g.add_child(stage)
	var floor_m := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(40, 40); floor_m.mesh = pm; stage.add_child(floor_m)
	var fm := StandardMaterial3D.new(); fm.albedo_color = Color("#5a5248"); floor_m.material_override = fm
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-45, 30, 0); sun.light_energy = 1.2; sun.shadow_enabled = true; stage.add_child(sun)
	var fill := OmniLight3D.new(); fill.position = Vector3(0, 3, 5); fill.omni_range = 14; fill.light_energy = 0.7; stage.add_child(fill)
	var cam := Camera3D.new(); stage.add_child(cam); cam.current = true; cam.fov = 40
	var only := OS.get_environment("FOLK_CLIPS")
	var at := float(OS.get_environment("FOLK_AT")) if OS.get_environment("FOLK_AT") != "" else 0.35
	var names: Array = FolkClips.data().clips.keys().filter(func(n): return not n.begins_with("check_") and (only == "" or n.contains(only)))
	var far := Who.new(); far.x = 9999.0
	# 1: every clip, six to a picture
	var page := 0
	for i in range(0, names.size(), 6):
		var row: Array = []
		for j in range(i, mini(i + 6, names.size())):
			var c: String = names[j]
			var f := _pose("folk/" + c, at, stage, Vector3(-4.0 + (j - i) * 1.6, 0, 0), j, far)
			row.append(f)
			var l := Label3D.new(); l.text = c; l.font_size = 40; l.pixel_size = 0.004; l.position = Vector3(-4.0 + (j - i) * 1.6, 0.05, 0.6)
			l.rotation_degrees = Vector3(-60, 0, 0); l.modulate = Color("#f0e0c0"); stage.add_child(l); row.append(l)
		cam.position = Vector3(0, 1.6, 7.2); cam.look_at(stage.global_position + Vector3(0, 0.85, 0))
		await _wait(8); _shot("folkanim_%02d" % page); page += 1
		for n in row: n.queue_free()
		await _wait(2)
	if only != "" and OS.get_environment("FOLK_CLOSE") == "":
		_end(); return
	# 2: work clips close, three to a picture from the front three-quarter, to judge hands and tools
	var work: Array = names.filter(func(n): return n.begins_with("work_"))
	page = 0
	for i in range(0, work.size(), 3):
		var row: Array = []
		for j in range(i, mini(i + 3, work.size())):
			row.append(_pose("folk/" + work[j], at, stage, Vector3(-1.6 + (j - i) * 1.6, 0, 0), j + 3, far))
		cam.position = Vector3(1.2, 1.5, 3.6); cam.look_at(stage.global_position + Vector3(0, 0.95, 0))
		await _wait(8); _shot("folkanim_work_%02d" % page); page += 1
		for n in row: n.queue_free()
		await _wait(2)
	if only != "":
		_end(); return
	# 3: the roles standing in their own loops, live (not frozen), and heads turned to you
	var me := Who.new(); me.x = stage.global_position.x; me.z = stage.global_position.z + 3.0
	var roles := [["villager", 1.0, ""], ["merchant", 1.0, "f"], ["villager", 0.75, ""], ["guard", 1.0, ""], ["noble", 1.0, ""], ["villager", 0.95, "grandfather"]]
	var row2: Array = []
	for i in roles.size():
		var f := Folk.make(roles[i][0], "", "", roles[i][1], 200 + i, roles[i][2]); f.player_ref = me
		f.position = Vector3(-3.5 + i * 1.4, 0, 0); stage.add_child(f); row2.append(f)
	cam.position = Vector3(0, 1.4, 5.0); cam.look_at(stage.global_position + Vector3(0, 0.9, 0))
	for k in 4:
		await _wait(90); _shot("folkanim_roles_%d" % k)
	for n in row2: n.queue_free()
	_end()


func _end() -> void:
	print("FOLKANIMSHOTS DONE")
	get_tree().quit()


## a lively body frozen in a clip at a point through it (0..1), its tools in hand
func _pose(c: String, at: float, stage: Node3D, p: Vector3, seed: int, who) -> Folk:
	var f := Folk.make("villager" if seed % 3 else "merchant", "", "", 1.0, 300 + seed, "f" if seed % 2 else "m")
	f.player_ref = who; f.position = p; stage.add_child(f)
	var lod := f.get_node_or_null("AnimLOD")
	if lod != null: lod.free()
	f.set_process(false)
	f.anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	if f._live() and f.anim.has_animation(c):
		f.motion.play(c, 0.0, true)
		f.anim.seek(f.anim.get_animation(c).length * at, true)
	return f


func _wait(n: int) -> void:
	for i in n: await get_tree().process_frame


func _shot(name: String) -> void:
	var img := get_viewport().get_texture().get_image()
	img.save_png(out.path_join(name + ".png"))
	print("SHOT ", name)
