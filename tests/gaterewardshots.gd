extends Node
## Pictures of the gates' rewards and UI (Phases 5 to 7): a seam of ore, the clear screen, the Journal's Gates page and
## a gate break in the wild. Needs a real display (not --headless):
##   SHOTS_DIR=/tmp/x xvfb-run -a -s "-screen 0 960x600x24" godot --path . --rendering-driver opengl3 -- --gaterewardshots
var g
var out := ""

func _ready() -> void:
	g = get_parent()
	out = OS.get_environment("SHOTS_DIR")
	if out == "": out = ProjectSettings.globalize_path("user://shots")
	DirAccess.make_dir_recursive_absolute(out)
	var ql := OS.get_environment("SHOTS_QUALITY")
	if ql != "":
		Settings.S["quality"] = ql; Settings.apply(g)
	await _wait(5)
	Saves.delete_slot(4)
	g.new_game(4)
	await _wait(10)
	g.enter_wild()
	await _wait(10)
	var p = g.player
	var GT: Gates = g.gates
	p.x = g.wild.gate.x - 40.0; p.z = g.wild.gate.y
	await _wait(5)
	var none := {"red": false, "double": false, "mismatch": false}
	# a rank B Ember Foundry: a seam of ore
	var Q := GT.debug_spawn("B", "ember_foundry", none)
	GT.enter(Q)
	await _wait(20)
	for e in g.enemies: e.dormant = true
	var ores: Array = g.pickups.filter(func(x): return x.kind == "ore")
	if not ores.is_empty():
		var o: Dictionary = ores[0]
		p.x = o.x; p.z = o.z + 1.2; p.yaw = 0.0; p.pitch = -0.35
		await _wait(30)
		await _shot("gate_seam")
	# its master falls: the clear screen
	p.pitch = 0.0
	var boss = g.enemies.filter(func(e): return e.has_meta("gboss"))[0]
	GT.debug_to_boss()
	await _wait(10)
	boss.dormant = false; boss.aggro = true
	g.hit(boss, 1.0e12, {"name": "ability"}, true)
	await _wait(50)
	p.hp = p.max_hp
	await _shot("gate_clear_screen")
	g.book.open("journal"); g.book.tab = "gates"
	await _wait(10)
	await _shot("gate_journal")
	g.book.close()
	GT.leave()
	await _wait(20)
	# a break out in the wild
	var Q2 := GT.debug_spawn("C", "bone_ossuary", none)
	Q2.x = p.x - 9.0
	GT.S().t = float(Q2.t1) + 1.0
	p.yaw = PI / 2.0
	for i in 150:
		p.hp = p.max_hp
		for e in g.enemies: e.dormant = true   # the camera hunter isn't here to fight
		await get_tree().process_frame
	await _shot("gate_break")
	Saves.delete_slot(4)
	print("GATEREWARDSHOTS DONE")
	get_tree().quit()

func _wait(n: int) -> void:
	for i in n: await get_tree().process_frame

func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out.path_join(name + ".png"))
	print("shot " + name)
