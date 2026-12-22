extends Node
## Pictures of your own arms in first person (scripts/fp_arms.gd) next to your third-person body, idle and mid-blow,
## with fists and every weapon kind (FP_ONLY=<kind> for one) and a shield. FP_CAL=1 adds a grid of hand_fix turns (the
## rig's forearm twist against the modelled hand; the hand itself is always the model, so the default 0 is right).
##   SHOTS_DIR=/tmp/x xvfb-run -a -s "-screen 0 1280x800x24" godot --path . --rendering-driver vulkan --resolution 1280x800 -- --fpshots
## (Vulkan is the game's own renderer, Forward+; software Vulkan is slow, so a contact sheet can use --resolution 800x500.)
## FP_SHEET=1|<patterns>: contact sheets, every move of a weapon kind tiled (see _sheets). FP_TRACE=1|<patterns>: numbers,
## every move played through the real code and the arm measured (see _trace). FP_DRIFT=1: the right arm's bone sizes
## after 500, 1000 ... posings (they must not change: they used to creep until the forearm was a pole).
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
	p.hot[p.hsel] = null; p.sync_hands()   # (a new character starts with a weapon in hand: these pictures begin with bare fists)
	print("fp skin: ", p.gear_look().get("skin"), " (char %d)" % Chars.cur)
	if OS.get_environment("FP_GLOVES") != "":
		p.sack.append({"it": {"cat": "trk", "bases": ["gloves"], "name": "Gloves", "rar": 0, "elems": [], "traits": [], "ench": [], "sock": []}, "x": 0, "y": 0})
		print("fp gloves: ", p.gear_look().get("gloves", false))
	if g.tp.on: g.tp.toggle()
	Settings.S["time"] = 0.45
	p.yaw = 0.0; p.pitch = -0.05
	await _wait(30)
	print("fp arms ok: ", g.fp_arms != null and g.fp_arms.ok)
	if OS.get_environment("FP_DRIFT") != "":
		var A0: FPArms = g.fp_arms
		for round in 6:
			var sk0 := A0.skel
			var line := ""
			for n in ["clavicle.R", "upper_arm.R", "forearm.R", "hand.R"]:
				var i := sk0.find_bone(n)
				line += "%s pos %.4f sc %s | " % [n, sk0.get_bone_pose_position(i).length(), sk0.get_bone_pose_scale(i)]
			print("drift ", round * 500, ": ", line)
			for i in 500: g._update_view_model(0.016)
		get_tree().quit()
		return
	if OS.get_environment("FP_TRACE") != "":
		await _trace()
		get_tree().quit()
		return
	if OS.get_environment("FP_SHEET") != "":
		await _sheets()
		get_tree().quit()
		return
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
				g.vm_test = {"rp": st.rp + o.rp, "rr": st.rr + o.rr, "lp": st.lp + o.lp, "lr": st.lr + o.lr, "rq": o.rq, "lq": o.lq, "lv": true}
				await _wait(2)
				await _shot("mv_%s_%s_%d" % [pat, m, n]); n += 1
	g.vm_test = {}


## FP_SHEET=1 (or a list of patterns: fist,slash,hammer,spear,bow,bolt ...; "shield" and "dual" are a sword with a
## shield and two blades): one contact sheet per weapon kind, sheet_<pattern>[_n].png: the stance, then every move of
## the set at five moments through the blow, tiled (a row per move), each tile labelled. FP_MOVE=<part of a name>
## keeps only those moves, FP_T=0.3,0.5 picks the moments, FP_TILE=640 the tile width, FP_ROWS=3 the rows per sheet,
## FP_NOLEFT=1 leaves out the bare left punches, FP_ONE=1 the looking-down and looking-up stances.
func _sheets() -> void:
	if g.hud: g.hud.visible = false
	var only := OS.get_environment("FP_SHEET")
	var mv_only := OS.get_environment("FP_MOVE")
	var TS: Array = [0.26, 0.4, 0.5, 0.63, 0.82]
	if OS.get_environment("FP_T") != "":
		TS = []
		for t in OS.get_environment("FP_T").split(","): TS.append(float(t))
	var tw := int(OS.get_environment("FP_TILE")) if OS.get_environment("FP_TILE") != "" else 400
	var rows_per := int(OS.get_environment("FP_ROWS")) if OS.get_environment("FP_ROWS") != "" else 3
	var lay := CanvasLayer.new(); lay.layer = 120; add_child(lay)
	var lab := Label.new(); lab.position = Vector2(16, 10); lab.add_theme_font_size_override("font_size", int(44.0 * get_viewport().get_visible_rect().size.x / 1280.0))
	lab.add_theme_color_override("font_color", Color.WHITE); lab.add_theme_color_override("font_outline_color", Color.BLACK)
	lab.add_theme_constant_override("outline_size", 10); lay.add_child(lab)
	var S: Dictionary = FPMoves.D().sets
	var pats: Array = S.keys() + ["shield", "dual"]
	var p = g.player
	for pat in pats:
		if pat in ["sword", "axe", "staff"]: continue
		if only != "1" and not pat in only.split(","): continue
		var wp: String = "slash" if pat in ["shield", "dual"] else pat
		var w := {} if wp == "fist" else _weapon(wp)
		if wp != "fist" and w.is_empty(): print("no weapon for ", pat); continue
		for i in p.hot.size(): p.hot[i] = null
		p.hot[p.hsel] = null if wp == "fist" else w
		if pat == "shield":
			p.wear({"cat": "arm", "bases": ["kshield"], "name": "Kite Shield", "rar": 0, "elems": [], "traits": [], "ench": [], "sock": []})
		p.lhand = _weapon("dagger") if pat == "dual" else null
		p.sync_hands()
		g.vm_test = {}
		await _wait(6)
		var fam: String = g.VM_FAM.get(wp, "sword")
		var st := FPMoves.stance(fam, g.vm_left if g.vm_left in ["shield", "blade", "on"] else "")
		var ids: Array = []
		var lefts: Array = S[wp].get("left", []) if pat == "dual" else (FPMoves.D().sets.fist.left if g.player.left_free() else [])
		if OS.get_environment("FP_NOLEFT") != "" and pat != "dual": lefts = []   # the bare left punches are the same with every weapon
		for m in S[wp].get("light", []) + [S[wp].get("heavy", "")] + lefts:
			if m != "" and not m in ids and (mv_only == "" or _any_in(mv_only, m)): ids.append(m)
		var tiles: Array = []   # rows of images
		# the stance as the game shows it, and looking down and up at it
		var row0: Array = []
		for pv in ([-0.05] if OS.get_environment("FP_ONE") != "" else [-0.05, -0.5, 0.35]):
			p.pitch = pv
			lab.text = "%s  stance  pitch %.2f" % [pat, pv]
			await _wait(3)
			row0.append(await _grab(tw))
		p.pitch = -0.05
		# FP_LROT / FP_RROT="x,y,z;x,y,z": the stance with the left / right grip turned these ways instead (for tuning a hold)
		for side in ["l", "r"]:
			var cal := OS.get_environment("FP_LROT" if side == "l" else "FP_RROT")
			for part in cal.split(";", false):
				var v := part.split(",")
				var rot := Vector3(float(v[0]), float(v[1]), float(v[2]))
				g.vm_test = {"rp": st.rp, "rr": rot if side == "r" else st.rr, "lp": st.lp, "lr": rot if side == "l" else st.lr, "t": 0.0}
				lab.text = "%s  %s rot %s" % [pat, side, part]
				await _wait(3)
				row0.append(await _grab(tw))
		g.vm_test = {}
		tiles.append(row0)
		if g.vm_parts.has("shield"): print("shield bounds ", ItemArt.bounds(g.vm_parts.shield.get_child(0)), " scale ", g.vm_parts.shield.get_child(0).scale)
		var play := OS.get_environment("FP_PLAY") != ""
		var dummy = _dummy() if play else null
		for m in ids:
			var row: Array = []
			var left: bool = m in lefts
			for t in TS:
				lab.text = "%s  %s  t %.2f" % [pat, m, t]
				if play:   # the real code plays the blow up to t (the streak too), then the world is held still for the picture
					await _play_to(wp, m, t)
					row.append(await _grab(tw))
					Engine.time_scale = 1.0
					continue
				var o := FPMoves.sample(m, t)
				g.vm_test = {"rp": st.rp + o.rp, "rr": st.rr + o.rr, "lp": st.lp + o.lp, "lr": st.lr + o.lr, "rq": o.rq, "lq": o.lq, "t": t}
				if left: g.vm_test["lv"] = true
				await _wait(2)
				row.append(await _grab(tw))
			tiles.append(row)
		if dummy != null and is_instance_valid(dummy): g.enemies.erase(dummy); dummy.queue_free()
		g.vm_test = {}
		var n := 0
		for r0 in range(0, tiles.size(), rows_per):
			var part: Array = tiles.slice(r0, r0 + rows_per)
			var cols := 0
			for r in part: cols = maxi(cols, (r as Array).size())
			var th: int = (part[0][0] as Image).get_height()
			var sheet := Image.create(tw * cols, th * part.size(), false, Image.FORMAT_RGB8)
			for ri in part.size():
				for ci in (part[ri] as Array).size():
					var im: Image = part[ri][ci]
					sheet.blit_rect(im, Rect2i(0, 0, tw, th), Vector2i(ci * tw, ri * th))
			var nm := "sheet_%s%s" % [pat, "" if tiles.size() <= rows_per else "_%d" % n]
			sheet.save_png(out.path_join(nm + ".png")); print("shot " + nm)
			n += 1
		if pat == "shield":
			for it in p.sack.duplicate():
				if it is Dictionary and str(it.get("it", {}).get("name", "")) == "Kite Shield": p.sack.erase(it)
			p.sync_hands()
	lab.queue_free()


## FP_PLAY=1 with FP_SHEET: each moment is played through the real code from the start of the blow (its real length,
## the blade streak drawn from its real path), with a foe standing where you strike. Light blows by their place in the
## combo, the heavy by hvy_t, a second weapon's by swing_off; bare left punches are not played.
func _play_to(pat: String, m: String, t: float) -> void:
	var p = g.player
	var S := FPMoves.set_for(pat, g.VM_FAM.get(pat, "sword"))
	var fm: FPMoves = g.fp_moves
	var heavy: bool = m == str(S.get("heavy", ""))
	var L: Array = S.get("light", [])
	var off: bool = (S.get("left", []) as Array).has(m) and not L.has(m) and not heavy
	Engine.time_scale = 1.0
	p.swing = 0.0; p.lswing = 0.0; p.hvy_t = 0.0; p.swing_off = false; p.strike = {}
	for i in 30: g._update_view_model(1.0 / 60.0); g._trail_tick(1.0 / 60.0)
	var w: Dictionary = p.weapons[p.cur]
	var tm := FPMoves.timing(w, heavy, p.w_cd(w) * (1.75 if heavy else 1.0))
	var len: float = tm.x if tm.x > 0.0 else 0.25
	if heavy: p.hvy_t = 0.5
	elif off: fm.combo_l = maxi(0, (S.left as Array).find(m)); p.swing_off = true
	else: fm.combo = maxi(0, L.find(m)); fm.since = 0.0
	fm.last_sw = 0.0
	p.swing = len
	var dt := 1.0 / 120.0
	var el := 0.0
	while el < t * len - 0.0001:
		var st := minf(dt, t * len - el)
		g._update_view_model(st); g._trail_tick(st)
		p.swing = maxf(0.0, p.swing - st); p.hvy_t = maxf(0.0, p.hvy_t - st)
		el += st
	g._update_view_model(0.0001); g._trail_tick(0.0001)
	Engine.time_scale = 0.0
	await get_tree().process_frame
	await get_tree().process_frame


## a foe to strike at in the pictures: standing still 1.5 m ahead, a little below the middle of the view
func _dummy():
	var p = g.player
	var L: Array = DB.MONS.filter(func(mm): return str(mm.get("body", "")) in ["knight", "orc", "goblin", "cultist"] and not mm.get("boss", false))
	if L.is_empty(): return null
	var e = g.spawn(L[0], p.x - sin(p.yaw) * 1.6, p.z - cos(p.yaw) * 1.6)
	e.dormant = true; e.hp = 1e7; e.max_hp = 1e7; e.cd = 999.0
	return e


## FP_TRACE=1 (or a list of patterns): no pictures, numbers. Every move of every set is played through the real
## view-model code at 240 steps a second (blow, then the ease home; then again cut short by the next blow), and each
## step's arm is measured: how far it is stretched (never a locked-out pole), the elbow's angle, the wrist's bend,
## how far the hand fell short of its grip, and how far the elbow and hand jump between two steps (a pop). Prints one
## line per move and the worst of each; ends FPTRACE OK or FAILED.
func _trace() -> void:
	var only := OS.get_environment("FP_TRACE")
	var p = g.player
	var A: FPArms = g.fp_arms
	var S: Dictionary = FPMoves.D().sets
	var bad := 0
	var worst := {"reach": 0.0, "elbow": 0.0, "wrist": 0.0, "pop": 0.0, "fell": 0.0}
	var fine := 4   # steps per 60th of a second: a real jump stays as big however fine the steps; a fast swing shrinks
	var dt := 1.0 / (60.0 * fine)
	for pat in S.keys() + ["shield", "dual"]:
		if pat in ["sword", "axe", "staff"]: continue
		if only != "1" and not pat in only.split(","): continue
		var wp: String = "slash" if pat in ["shield", "dual"] else pat
		var w := {} if wp == "fist" else _weapon(wp)
		if wp != "fist" and w.is_empty(): continue
		for i in p.hot.size(): p.hot[i] = null
		p.hot[p.hsel] = null if wp == "fist" else w
		if pat == "shield":
			p.wear({"cat": "arm", "bases": ["kshield"], "name": "Kite Shield", "rar": 0, "elems": [], "traits": [], "ench": [], "sock": []})
		p.lhand = _weapon("dagger") if pat == "dual" else null
		p.sync_hands()
		g.vm_test = {}
		await _wait(4)
		var fm: FPMoves = g.fp_moves
		var L: Array = S[wp].get("light", [])
		var plays: Array = []   # [name, kind, index]
		for i in L.size(): plays.append([L[i], "light", i])
		if S[wp].has("heavy"): plays.append([S[wp].heavy, "heavy", 0])
		if pat == "dual":
			for i in (S[wp].get("left", []) as Array).size(): plays.append([S[wp].left[i], "off", i])
		elif p.left_free():
			for m in FPMoves.D().sets.fist.left: plays.append([m, "punch", 0])
		for cut in [false, true]:   # the whole blow and its ease home; then the same blow cut short by the next one
			for pl in plays:
				p.swing = 0.0; p.lswing = 0.0; p.hvy_t = 0.0; p.swing_off = false
				for i in 40: g._update_view_model(1.0 / 60.0)   # at rest
				var mx := {"reach": 0.0, "elbow": 0.0, "wrist": 0.0, "pop": 0.0, "fell": 0.0}
				var prev := {}
				var steps := (15 + 24 if not cut else 9 + 15 + 24) * fine
				for i in steps:
					var start: bool = i == 0 or (cut and i == 9 * fine)
					if start:
						match str(pl[1]):
							"light": fm.combo = int(pl[2]); fm.since = 0.0; p.swing = 0.25
							"heavy": p.hvy_t = 0.5; p.swing = 0.25
							"off": fm.combo_l = int(pl[2]); p.swing_off = true; p.swing = 0.25
							"punch": p.lswing = 0.25
						if str(pl[1]) != "punch": fm.last_sw = 0.0
						else: fm.last_lsw = 0.0
					g._update_view_model(dt)
					if start and str(pl[1]) == "punch": fm.cur_l = str(pl[0])
					p.swing = maxf(0.0, p.swing - dt); p.lswing = maxf(0.0, p.lswing - dt); p.hvy_t = maxf(0.0, p.hvy_t - dt)
					var now := _arm_now(A)
					for sd in ["R", "L"]:
						if not now.has(sd): continue
						var q: Dictionary = now[sd]
						mx.reach = maxf(mx.reach, q.reach); mx.elbow = maxf(mx.elbow, q.elbow); mx.wrist = maxf(mx.wrist, q.wrist); mx.fell = maxf(mx.fell, q.fell)
						if prev.has(sd) and i > 0:
							# a pop: the elbow moving much further in one step than the hand did
							var de: float = (q.e - prev[sd].e).length(); var dh: float = (q.h - prev[sd].h).length()
							mx.pop = maxf(mx.pop, de - dh * 1.5)
					prev = now
				var okm: bool = mx.reach <= 0.985 and mx.elbow <= 165.0 and mx.wrist <= 92.0 and mx.pop <= 0.03 and mx.fell <= 0.06
				if not okm: bad += 1
				print("%s %-8s %-13s%s reach %.2f elbow %3.0f wrist %3.0f pop %.3f fell %.3f" % ["ok  " if okm else "BAD ", pat, pl[0], " cut" if cut else "    ", mx.reach, mx.elbow, mx.wrist, mx.pop, mx.fell])
				for k in worst: worst[k] = maxf(worst[k], mx[k])
		if pat == "shield":
			for it in p.sack.duplicate():
				if it is Dictionary and str(it.get("it", {}).get("name", "")) == "Kite Shield": p.sack.erase(it)
			p.sync_hands()
	print("worst: ", worst)
	print("FPTRACE ", "OK" if bad == 0 else "FAILED", " (%d bad)" % bad)


## each arm in use as it is posed now, in the view's frame: elbow e, hand h, stretch, elbow angle (180 = a straight
## pole), wrist bend (degrees between the forearm and the hand), how far the hand fell short of its grip
func _arm_now(A: FPArms) -> Dictionary:
	var o := {}
	if A == null or not A.ok: return o
	var sk := A.skel
	var X: Transform3D = g.view_model.global_transform.affine_inverse() * sk.global_transform
	for sd in ["R", "L"]:
		if float(A.use_w[sd]) < 0.999: continue
		var s := sk.get_bone_global_pose(A.rig.bi["upper_arm." + sd]).origin
		var e := sk.get_bone_global_pose(A.rig.bi["forearm." + sd]).origin
		var hT := sk.get_bone_global_pose(A.rig.bi["hand." + sd])
		var h := hT.origin
		var hy: Vector3 = FPArms.hand_frame(A.rig, sd).basis.y.normalized()
		o[sd] = {"e": X * e, "h": X * h, "reach": float(A.reach[sd]), "elbow": rad_to_deg((s - e).angle_to(h - e)),
			"wrist": rad_to_deg((h - e).angle_to(hy)), "fell": float(A.fell[sd]) * X.basis.get_scale().x}
	return o


func _any_in(parts: String, m: String) -> bool:
	for q in parts.split(",", false):
		if q in m: return true
	return false


## the screen as a small picture
func _grab(tw: int) -> Image:
	await RenderingServer.frame_post_draw
	var im: Image = get_viewport().get_texture().get_image()
	im.convert(Image.FORMAT_RGB8)
	im.resize(tw, int(tw * im.get_height() / float(im.get_width())), Image.INTERPOLATE_LANCZOS)
	return im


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
