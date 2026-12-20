extends Node
## Pictures of our own prop models in place: the castle entrance, the West Gate's gatehouse (shut and open), Lefisha's
## statue, the eleven marks, the Vault, the magic anvil, the Material Trader's stall, a chest, a waystone and the coach.
##   SHOTS_DIR=/tmp/x xvfb-run -a -s "-screen 0 1280x800x24" godot --path . --rendering-driver opengl3 --resolution 1280x800 -- --propshots
var g
var out := ""

func _ready() -> void:
	g = get_parent()
	out = OS.get_environment("SHOTS_DIR")
	if out == "": out = ProjectSettings.globalize_path("user://shots")
	DirAccess.make_dir_recursive_absolute(out)
	await _wait(5)
	Saves.delete_slot(4)
	g.new_game(4)
	Settings.S["time"] = 0.4
	await _wait(20)
	var T = g.town
	var sh: Vector2 = g.people.shrine
	var mk = T.stations.filter(func(s): return s.key == "dv:marks")
	var spots := [
		["castle", 30.0, 14.5, -PI / 2.0, 0.12], ["gate_shut", 11.0, 20.5, PI / 2.0, 0.08], ["gate_open", 6.4, 20.3, PI / 2.0, 0.05],
		["statue", sh.x, sh.y + 2.8, 0.0, -0.05], ["vault", 31.0, 21.5, -PI / 2.0 - 0.25, -0.1], ["anvil", 15.9, 21.8, PI, -0.25],
		["trader", 27.5, 10.0, 0.0, -0.05]]
	if not mk.is_empty(): spots.append(["marks", mk[0].x, mk[0].z + 2.2, 0.0, -0.75])
	var only := OS.get_environment("PROP_ONLY")
	spots.append(["statue_near", sh.x + 0.4, sh.y + 1.6, 0.2, 0.25])
	spots.append(["sign_shops", 14.0, 17.5, 0.15, 0.08]); spots.append(["sign_stall", 13.0, 21.2, PI, 0.1])
	spots.append(["sign_hall", 26.0, 33.6, PI, 0.15]); spots.append(["sign_brandt", 10.0, 19.8, 0.3, 0.05])
	for s in spots:
		if only != "" and not str(s[0]).begins_with(only): continue
		g.player.x = s[1]; g.player.z = s[2]; g.player.yaw = s[3]; g.player.pitch = s[4]
		await _wait(45)
		await _shot("prop_" + s[0])
	if only != "": print("PROPSHOTS DONE"); g.get_tree().quit(); return
	g.add_chest(20.5, 18.0, 1); g.add_chest(22.0, 18.0, 0)
	g.player.x = 21.2; g.player.z = 20.6; g.player.yaw = 0.0; g.player.pitch = -0.45
	await _wait(20)
	await _shot("prop_chests")
	# out in the wild: Aldmoor's coach post with its coach and waystone
	g.enter_wild()
	await _wait(20)
	var P: Dictionary = g.transport._posts()[0]
	g.player.x = P.x + 1.0; g.player.z = P.z + 9.0; g.player.yaw = 0.0; g.player.pitch = -0.05
	await _wait(80)
	await _shot("prop_post")
	g.player.x = P.x - 3.5; g.player.z = P.z + 4.5; g.player.yaw = 0.0; g.player.pitch = 0.05
	await _wait(20)
	await _shot("prop_waystone")
	print("PROPSHOTS DONE")
	g.get_tree().quit()

func _wait(n: int) -> void:
	for i in n:
		g.player.hp = g.player.max_hp
		for e in g.enemies: e.dormant = true
		await get_tree().process_frame

func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out.path_join(name + ".png"))
	print("shot " + name)
