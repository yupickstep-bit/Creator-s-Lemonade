extends Node
## Pictures of your third-person body's attacks (scripts/tp_moves.gd): for each weapon kind, the body at rest holding
## it, walking with it, and every move of its set held at a few moments, from behind (the game's camera) and, for each
## move's contact, a three-quarter view from the front. Names tp_<pattern>_<move>_<n>.png and tp_<pattern>_q_<move>.png.
##   SHOTS_DIR=/tmp/x xvfb-run -a -s "-screen 0 1280x800x24" godot --path . --rendering-driver opengl3 --resolution 1280x800 -- --tpshots
## TP_MOVES=<pattern>[,<pattern>] for some only, TP_MOVE=<move> one move; TP_T=0.26,0.5,0.63 the moments; FP_SKIN=#4a2c1c a darker skin.
var g
var out := ""
var cam: Camera3D = null


func _ready() -> void:
	g = get_parent()
	out = OS.get_environment("SHOTS_DIR")
	if out == "": out = ProjectSettings.globalize_path("user://shots")
	DirAccess.make_dir_recursive_absolute(out)
	await _wait(5)
	Saves.delete_slot(4)
	var keep_skin = Chars.me().look.get("skin")
	if OS.get_environment("FP_SKIN") != "": Chars.me().look["skin"] = OS.get_environment("FP_SKIN")
	g.new_game(4)
	await _wait(20)
	var p = g.player
	Settings.S["time"] = 0.45
	if g.hud: g.hud.visible = false
	if not g.tp.on: g.tp.toggle()
	p.yaw = 0.0; p.pitch = -0.12
	p.z -= 3.0   # clear of the wall behind the start, so the camera has its full reach
	await _wait(30)
	print("tp moves on: ", g.tp.moves != null)
	var only := OS.get_environment("TP_MOVES")
	var ts: Array = []
	for v in OS.get_environment("TP_T").split(",", false): ts.append(float(v))
	if ts.is_empty(): ts = [0.26, 0.5, 0.63]
	var S: Dictionary = FPMoves.D().sets
	for pat in ["fist", "slash", "dagger", "boomerang", "hammer", "spear", "bow", "bolt", "meteor", "nova", "whip"]:
		if only != "" and not pat in only.split(","): continue
		var w := {} if pat == "fist" else _weapon(pat)
		if pat != "fist" and w.is_empty(): print("no weapon for ", pat); continue
		p.hot[p.hsel] = null if pat == "fist" else w; p.sync_hands()
		g.vm_test = {}
		await _wait(50)
		await _shot("tp_%s_idle" % pat)
		# walking with it
		for i in 40:
			p.x += 0.04 * -sin(p.yaw); p.z += 0.04 * -cos(p.yaw)
			p.bobt += 0.15
			await _wait(1)
		await _shot("tp_%s_walk" % pat)
		for i in 40:   # and back, so every set is pictured in the same spot
			p.x -= 0.04 * -sin(p.yaw); p.z -= 0.04 * -cos(p.yaw)
			await _wait(1)
		await _wait(30)
		var fam: String = g.VM_FAM.get(pat, "sword")
		var st := FPMoves.stance(fam)
		var ids: Array = []
		var set_: Dictionary = S.get(pat, S.get(fam, {}))
		for m in set_.get("light", []) + [set_.get("heavy", "")] + set_.get("left", []):
			if m != "" and not m in ids: ids.append(m)
		var om := OS.get_environment("TP_MOVE")
		for m in ids:
			if om != "" and m != om: continue
			var n := 0
			for t in ts:
				_hold(m, t, st)
				await _wait(3)
				await _shot("tp_%s_%s_%d" % [pat, m, n]); n += 1
			_hold(m, 0.5, st)
			await _wait(3)
			await _quarter("tp_%s_q_%s" % [pat, m])
		g.vm_test = {}
	Chars.me().look["skin"] = keep_skin
	get_tree().quit()


func _hold(m: String, t: float, st: Dictionary) -> void:
	var o := FPMoves.sample(m, t)
	g.vm_test = {"rp": st.rp + o.rp, "rr": st.rr + o.rr, "lp": st.lp + o.lp, "lr": st.lr + o.lr, "lv": true, "mv": m, "t": t}


## a three-quarter view from in front and to your left
func _quarter(name: String) -> void:
	var B: Node3D = g.tp.body
	if cam == null:
		cam = Camera3D.new(); cam.fov = 50.0; g.add_child(cam)
	var at: Vector3 = B.global_position + Vector3(0, 1.05, 0)
	cam.global_position = B.global_position + B.global_basis.orthonormalized() * Vector3(2.6, 1.45, 1.6)
	cam.look_at(at, Vector3.UP)
	cam.make_current()
	await _wait(1)
	await _shot(name)
	g.player.cam.make_current()


## a weapon of this attack pattern
func _weapon(pat: String) -> Dictionary:
	var L: Array = DB.WEAPONS.filter(func(w): return w.pat == pat)
	return DB.make_weapon(L[0], 5, int(L[0].rar)) if not L.is_empty() else {}


func _wait(n: int) -> void:
	for i in n:
		g.player.hp = g.player.max_hp
		for e in g.enemies: e.dormant = true
		await get_tree().process_frame


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out.path_join(name + ".png"))
	print("shot " + name)
