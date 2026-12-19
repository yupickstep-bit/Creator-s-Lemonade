extends Node
## Pictures of the gate landscapes (scripts/gate/gate_scape.gd): one or two views of each scene. SHOTS_ONLY=a,b limits
## it to some scenes. Needs a real display (not --headless):
##   SHOTS_DIR=/tmp/x xvfb-run -a -s "-screen 0 1280x800x24" godot --path . --rendering-driver opengl3 --resolution 1280x800 -- --gatelandshots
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
	var only := OS.get_environment("SHOTS_ONLY")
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
	for SC in GateScape.data().get("scenes", []):
		if only != "" and not (str(SC.id) in only.split(",")): continue
		var th: String = SC.themes[0] if SC.has("themes") else "bone_ossuary"
		var Q := GT.debug_spawn("D", th, {"red": false, "double": false, "mismatch": false, "scape": SC.id})
		GT.enter(Q)
		await _wait(10)
		for e in g.enemies: e.dormant = true
		p.pitch = 0.0
		await _wait(30)
		await _shot("land_%s_1_start" % SC.id)
		# the biggest ordinary room, seen from its edge looking across
		var best: Dictionary = GT.D.rooms[1]
		for r in GT.D.rooms:
			if r.kind in ["combat", "elite"] and r.w * r.h >= best.w * best.h: best = r
		p.x = best.cx + 0.5; p.z = best.z + best.h - 1.5; p.yaw = 0.0; p.pitch = 0.05
		await _wait(30)
		await _shot("land_%s_2_room" % SC.id)
		GT.leave()
		await _wait(15)
	await _shot("land_zz_back_outside")
	print("GATELANDSHOTS DONE")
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
