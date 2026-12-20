extends Node
## Pictures of your own arms in first person (scripts/fp_arms.gd) next to your third-person body, idle and mid-blow,
## with fists, a sword, a bow, a staff and a shield. FP_CAL=1 adds a grid of hand turns for calibrating hand_fix.
##   SHOTS_DIR=/tmp/x xvfb-run -a -s "-screen 0 1280x800x24" godot --path . --rendering-driver opengl3 --resolution 1280x800 -- --fpshots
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
	await _wait(20)
	var p = g.player
	if g.tp.on: g.tp.toggle()
	Settings.S["time"] = 0.45
	p.yaw = 0.0; p.pitch = -0.05
	await _wait(30)
	print("fp arms ok: ", g.fp_arms != null and g.fp_arms.ok)
	if OS.get_environment("FP_CAL") != "":
		# both hands held still in the middle of the view, no HUD: which way the fingers bend, how the hand turns
		if g.hud: g.hud.visible = false
		g.vm_test = {"rp": Vector3(0.14, -0.16, -0.42), "rr": Vector3.ZERO, "lp": Vector3(-0.14, -0.16, -0.42), "lr": Vector3.ZERO}
		var cal := OS.get_environment("FP_CAL")
		if cal == "curl":
			for ax in [[1, 0, 0], [-1, 0, 0], [0, 0, 1], [0, 0, -1]]:
				FPArms.D().curl_axis = ax; FPArms.D().thumb_axis = ax
				await _hold("swing", 0.0, 3)
				await _shot("fpcal_curl_%d_%d_%d" % ax)
		else:
			for rz in [0, 90, 180, 270]:
				for rx in [0, 90]:
					FPArms.D().hand_fix = {"R": [rx, 0, rz], "L": [rx, 0, -rz]}
					await _hold("swing", 0.0, 3)
					await _shot("fpcal_x%d_z%d" % [rx, rz])
		FPArms._D = {}
		g.vm_test = {}
		if g.hud: g.hud.visible = true
	await _hold("swing", 0.0, 3); await _shot("fp_1_fists")
	await _hold("swing", 0.14, 1); await _shot("fp_2_fists_punch_r")
	await _hold("lswing", 0.14, 1); await _shot("fp_3_fists_punch_l")
	for wt in [["slash", "sword"], ["bow", "bow"], ["bolt", "staff"], ["hammer", "hammer"]]:
		var w := _weapon(wt[0])
		if w.is_empty(): continue
		p.hot[p.hsel] = w; p.sync_hands()
		await _hold("swing", 0.0, 6); await _shot("fp_4_%s" % wt[1])
		await _hold("swing", 0.15, 1); await _shot("fp_5_%s_swing" % wt[1])
	p.hot[p.hsel] = null; p.sync_hands()
	await _wait(4)
	# your body from outside, for comparison
	g.tp.toggle()
	await _wait(20)
	await _shot("fp_9_third_person")
	g.tp.toggle()
	get_tree().quit()


## a weapon of this attack pattern
func _weapon(pat: String) -> Dictionary:
	var L: Array = DB.WEAPONS.filter(func(w): return w.pat == pat)
	return DB.make_weapon(L[0], 5, int(L[0].rar)) if not L.is_empty() else {}


## keep the player's swing (or lswing) at v for n frames, so the picture catches that moment of the blow
func _hold(what: String, v: float, n: int) -> void:
	for i in n:
		g.player.set(what, v)
		await get_tree().process_frame
	g.player.set(what, v)


func _wait(n: int) -> void:
	for i in n:
		g.player.hp = g.player.max_hp
		for e in g.enemies: e.dormant = true
		await get_tree().process_frame


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out.path_join(name + ".png"))
	print("shot " + name)
