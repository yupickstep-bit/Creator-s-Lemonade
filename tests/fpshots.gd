extends Node
## Pictures of your own arms in first person (scripts/fp_arms.gd) next to your third-person body, idle and mid-blow,
## with fists and every weapon kind (FP_ONLY=<kind> for one) and a shield. FP_CAL=1 adds a grid of hand_fix turns (the
## rig's forearm twist against the modelled hand; the hand itself is always the model, so the default 0 is right).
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
	# FP_SKIN=#3a2418 tries another skin tone, FP_GLOVES=1 puts gloves on: the arms must follow gear_look()
	var keep_skin = Chars.me().look.get("skin")
	if OS.get_environment("FP_SKIN") != "": Chars.me().look["skin"] = OS.get_environment("FP_SKIN")
	g.new_game(4)
	await _wait(20)
	var p = g.player
	print("fp skin: ", p.gear_look().get("skin"), " (char %d)" % Chars.cur)
	if OS.get_environment("FP_GLOVES") != "":
		p.sack.append({"it": {"cat": "trk", "bases": ["gloves"], "name": "Gloves", "rar": 0, "elems": [], "traits": [], "ench": [], "sock": []}, "x": 0, "y": 0})
		print("fp gloves: ", p.gear_look().get("gloves", false))
	if g.tp.on: g.tp.toggle()
	Settings.S["time"] = 0.45
	p.yaw = 0.0; p.pitch = -0.05
	await _wait(30)
	print("fp arms ok: ", g.fp_arms != null and g.fp_arms.ok)
	if OS.get_environment("FP_MOVES") != "":
		await _moves()
		get_tree().quit()
		return
	if OS.get_environment("FP_CAL") != "":
		# both hands held still in the middle of the view, no HUD: how the hand bone turns against the modelled hand
		if g.hud: g.hud.visible = false
		g.vm_test = {"rp": Vector3(0.14, -0.16, -0.42), "rr": Vector3.ZERO, "lp": Vector3(-0.14, -0.16, -0.42), "lr": Vector3.ZERO}
		for rz in [0, 90, 180, 270]:
			for rx in [0, 90, 270]:
				FPArms.D().hand_fix = {"R": [rx, 0, rz], "L": [rx, 0, -rz]}
				await _hold("swing", 0.0, 3)
				await _shot("fpcal_x%d_z%d" % [rx, rz])
		FPArms._D = {}
		g.vm_test = {}
		if g.hud: g.hud.visible = true
	await _hold("swing", 0.0, 3); await _shot("fp_1_fists")
	await _hold("swing", 0.14, 1); await _shot("fp_2_fists_punch_r")
	await _hold("lswing", 0.14, 1); await _shot("fp_3_fists_punch_l")
	# every weapon kind, at rest and mid-blow (FP_ONLY=<kind> for one); then a sword with a shield
	var only := OS.get_environment("FP_ONLY")
	for wt in [["slash", "sword"], ["dagger", "dagger"], ["boomerang", "axe"], ["hammer", "hammer"], ["spear", "spear"],
			["bow", "bow"], ["bolt", "staff"], ["whip", "whip"], ["shield", "shield"]]:
		if only != "" and only != wt[1]: continue
		var w := _weapon("slash" if wt[0] == "shield" else wt[0])
		if w.is_empty(): print("no weapon for ", wt[0]); continue
		if wt[0] == "shield":
			p.wear({"cat": "arm", "bases": ["kshield"], "name": "Kite Shield", "rar": 0, "elems": [], "traits": [], "ench": [], "sock": []})
		p.hot[p.hsel] = w; p.sync_hands()
		await _hold("swing", 0.0, 8); await _shot("fp_4_%s" % wt[1])
		await _hold("swing", 0.15, 1); await _shot("fp_5_%s_swing" % wt[1])
	p.hot[p.hsel] = null; p.sync_hands()
	await _wait(4)
	# your body from outside, for comparison
	g.tp.toggle()
	await _wait(20)
	await _shot("fp_9_third_person")
	g.tp.toggle()
	Chars.me().look["skin"] = keep_skin
	get_tree().quit()


## FP_MOVES=1: every attack move (data/fp_moves.json) held at five moments, one picture each, named
## mv_<pattern>_<move>_<n>.png; FP_MOVES=<pattern> for one pattern only
func _moves() -> void:
	if g.hud: g.hud.visible = false
	var only := OS.get_environment("FP_MOVES")
	var S: Dictionary = FPMoves.D().sets
	for pat in S:
		if pat in ["sword", "axe", "staff"] or (only != "1" and not pat in only.split(",")): continue
		var w := {} if pat == "fist" else _weapon(pat)
		if pat != "fist" and w.is_empty(): print("no weapon for ", pat); continue
		g.player.hot[g.player.hsel] = null if pat == "fist" else w; g.player.sync_hands()
		await _wait(4)
		var fam: String = g.VM_FAM.get(pat, "sword")
		var st := FPMoves.stance(fam)
		var ids: Array = []
		for m in S[pat].get("light", []) + [S[pat].get("heavy", "")] + S[pat].get("left", []):
			if m != "" and not m in ids: ids.append(m)
		for m in ids:
			var n := 0
			for t in [0.25, 0.4, 0.5, 0.64, 0.85]:
				var o := FPMoves.sample(m, t)
				g.vm_test = {"rp": st.rp + o.rp, "rr": st.rr + o.rr, "lp": st.lp + o.lp, "lr": st.lr + o.lr, "lv": true}
				await _wait(2)
				await _shot("mv_%s_%s_%d" % [pat, m, n]); n += 1
	g.vm_test = {}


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
