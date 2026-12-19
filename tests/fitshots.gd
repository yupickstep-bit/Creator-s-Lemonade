extends Node
## Pictures for judging whether the art fits: your own arms, Aldmoor's shops, Lower Aldmoor, a road town, a capital.
##   SHOTS_DIR=/tmp/x xvfb-run -a -s "-screen 0 1280x800x24" godot --path . --rendering-driver opengl3 --resolution 1280x800 -- --fitshots
var g
var out := ""

func _ready() -> void:
	g = get_parent()
	out = OS.get_environment("SHOTS_DIR")
	if out == "": out = ProjectSettings.globalize_path("user://shots")
	DirAccess.make_dir_recursive_absolute(out)
	var ql := OS.get_environment("SHOTS_QUALITY")
	if ql != "": Settings.S["quality"] = ql; Settings.apply(g)
	await _wait(5)
	Saves.delete_slot(4)
	g.new_game(4)
	await _wait(20)
	var p = g.player
	# Aldmoor's plaza and shops
	p.yaw = 0.0; p.pitch = 0.0
	await _wait(20)
	await _shot("fit_1_town_a")
	p.yaw = PI; await _wait(10)
	await _shot("fit_1_town_b")
	g.enter_wild()
	await _wait(15)
	Settings.S["time"] = 0.4
	var L: Vector2 = Aldmoor.low_at(g)
	p.x = L.x - 12.0; p.z = L.y - 1.0; p.yaw = PI * 0.65; p.pitch = 0.0
	await _wait(40)
	await _shot("fit_2_lower_a")
	p.x = L.x - 26.0; p.z = L.y + 1.0; p.yaw = -PI * 0.3
	await _wait(20)
	await _shot("fit_2_lower_b")
	# the nearest road town
	var best = null
	for T in Realms.towns:
		if best == null or Vector2(T.x - p.x, T.z - p.z).length() < Vector2(best.x - p.x, best.z - p.z).length(): best = T
	if best != null:
		p.x = best.x + 1.0; p.z = best.z + 9.0; p.yaw = 0.0
		await _wait(60)
		await _shot("fit_3_roadtown_a")
		p.yaw = PI * 0.5; await _wait(10)
		await _shot("fit_3_roadtown_b")
	# a capital
	for id in ["frosthelm", "lumenspire"]:
		var k: Dictionary = Realms.K[id]
		p.x = k.x; p.z = k.z0 + 26.0; p.yaw = 0.0
		await _wait(80)
		await _shot("fit_4_%s" % id)
	print("FITSHOTS DONE")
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
