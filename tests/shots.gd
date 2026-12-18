extends Node
## Screenshots of the town, the Depths and the wild, for checking art changes. Needs a real display (not --headless):
##   xvfb-run -a -s "-screen 0 1280x800x24" godot --path . --rendering-driver opengl3 -- --shots
## Images go to the folder in the SHOTS_DIR environment variable (default user://shots).
## SHOTS_QUALITY picks the quality setting first (potato, light, full or high). SHOTS_NOHUD=1 hides the HUD.
var g
var out := ""

func _ready() -> void:
	g = get_parent()
	out = OS.get_environment("SHOTS_DIR")
	if out == "": out = ProjectSettings.globalize_path("user://shots")
	DirAccess.make_dir_recursive_absolute(out)
	var q := OS.get_environment("SHOTS_QUALITY")
	if q != "":
		Settings.S["quality"] = q; Settings.apply(g)
	await _wait(5)
	Saves.delete_slot(4)
	g.new_game(4)
	await _wait(10)
	if OS.get_environment("SHOTS_NOHUD") != "" and g.hud: g.hud.visible = false
	var p = g.player
	for i in 3:
		p.yaw = i * TAU / 3.0
		await _wait(4)
		_shot("town_%d" % i)
	# close-ups of two townsfolk, to see cloth, skin and hair
	if g.people:
		var n := 0
		for f in g.people.list:
			if n >= 2 or not is_instance_valid(f.node): continue
			var t: Vector3 = f.node.global_position
			var from := t + Vector3(1.6, 0, 1.6)
			p.x = from.x; p.z = from.z
			p.yaw = atan2(-(t.x - from.x), -(t.z - from.z))
			await _wait(4)
			_shot("folk_%d" % n); n += 1
	g.leave_town(1)
	await _wait(10)
	for i in 2:
		g.player.yaw = i * PI
		await _wait(4)
		_shot("depths_%d" % i)
	g.enter_wild()
	await _wait(15)
	for i in 2:
		g.player.yaw = i * PI
		await _wait(6)
		_shot("wild_%d" % i)
	Saves.delete_slot(4)
	print("SHOTS DONE ", out)
	get_tree().quit()


func _wait(n: int) -> void:
	for i in n: await get_tree().process_frame


func _shot(name: String) -> void:
	var img := get_viewport().get_texture().get_image()
	img.save_png(out.path_join(name + ".png"))
	print("SHOT ", name)
