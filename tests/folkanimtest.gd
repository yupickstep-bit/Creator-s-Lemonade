extends Node
## Townsfolk animation (task #45): the folk clip library (data/folk_clips.json via FolkClips), the lively motion
## (FolkMotion: steps that match the ground, smooth changes, eased turning, roles and work loops) and the live layers
## (FolkLayers: look-at, breathing). Prints each walk clip's measured ground speed (folk_anims.json motion.walk_v).
## Run: -- --folkanimtest
var g
var fails := 0
const DT := 1.0 / 60.0


class Who:
	var x := 0.0
	var z := 0.0


func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok: fails += 1


func _sk(f: Folk) -> Skeleton3D:
	return f.model.find_children("*", "Skeleton3D", true, false)[0]


## a lively body we step by hand: its own process and the distance LOD are off
func _body(kind: String, k := 1.0, seed := 41, who := "", p = null) -> Folk:
	var f := Folk.make(kind, "", "", k, seed, who)
	f.player_ref = p if p != null else Who.new()
	if f.player_ref is Who: f.player_ref.x = 500.0
	add_child(f)
	var lod := f.get_node_or_null("AnimLOD")
	if lod != null: lod.free()
	f.set_process(false)
	f.anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	f.rotation.y = PI / 2.0   # facing +x, the way the tests move it
	f._live()
	return f


func _step(f: Folk, dt := DT) -> void:
	f._process(dt)
	f.anim.advance(dt)


func _ready() -> void:
	g = get_parent()
	await get_tree().process_frame
	var D := FolkClips.data()
	var names: Array = D.clips.keys()
	check(names.size() >= 70, "the clip library holds %d clips" % names.size())
	# --- what building the library once costs (the first pack body made pays it)
	var tb := _body("villager", 1.0, 40, "m")
	var t0 := Time.get_ticks_usec()
	FolkClips.build(_sk(tb), str(tb.anim.get_node(tb.anim.root_node).get_path_to(_sk(tb))))
	print("FOLKCLIPS build: %.0f ms for %d clips" % [(Time.get_ticks_usec() - t0) / 1000.0, names.size()])
	tb.free()
	# --- every clip on both bodies, finite, and the axis mapping proven against the body's own clips
	for sx in ["m", "f"]:
		var f := _body("villager", 1.0, 41, sx)
		check(f._live() and f.anim.has_animation_library("folk"), "%s: a lively body gets the folk library" % sx)
		var miss: Array = names.filter(func(n): return not f.anim.has_animation("folk/" + n))
		check(miss.is_empty(), "%s: every data clip is on the body %s" % [sx, miss])
		var bad := []
		for n in names:
			var a := f.anim.get_animation("folk/" + n)
			for t in a.get_track_count():
				for u in [0.0, 0.37, 0.71]:
					var v = a.rotation_track_interpolate(t, u * a.length) if a.track_get_type(t) == Animation.TYPE_ROTATION_3D else a.position_track_interpolate(t, u * a.length)
					if not (v is Quaternion and v.is_finite() or v is Vector3 and v.is_finite()): bad.append(n)
		check(bad.is_empty(), "%s: no NaN in any clip %s" % [sx, bad.slice(0, 5)])
		for pair in [["wave", "check_wave"], ["work_hammer", "check_hammer"]]:
			var A := f.anim.get_animation(pair[0]); var Bc := f.anim.get_animation("folk/" + pair[1])
			var errs: Array = []; var stat := 0.0
			for t in A.get_track_count():
				if A.track_get_type(t) != Animation.TYPE_ROTATION_3D: continue
				var u := Bc.find_track(A.track_get_path(t), Animation.TYPE_ROTATION_3D)
				for kk in A.track_get_key_count(t):
					var tt := A.track_get_key_time(t, kk)
					if tt < 0.05: continue   # the export's frame 0 is before the clip's first key
					var e := (A.track_get_key_value(t, kk) as Quaternion).angle_to(Bc.rotation_track_interpolate(u, fposmod(tt - 1.0 / 30.0, Bc.length)))
					errs.append(e)
					if A.track_get_key_count(t) == 1: stat = maxf(stat, e)
			errs.sort()
			var med: float = rad_to_deg(errs[errs.size() / 2])
			check(med < 1.0 and rad_to_deg(stat) < 0.5, "%s: %s rebuilt from data matches the body's own clip (median %.2f deg, held bones %.2f deg)" % [sx, pair[0], med, rad_to_deg(stat)])
		f.free()
	# --- how far each walk clip carries the body: the planted foot's speed backwards
	var V: Dictionary = FolkMotion.data().motion.walk_v.duplicate()
	for c in D.get("walk_v", {}): V["folk/" + c] = D.walk_v[c]
	var wf := _body("villager")
	wf._live()
	var wsk := _sk(wf)
	for c in V:
		if not wf.anim.has_animation(c) or not c.begins_with("folk/"): continue   # the body's own walk and run are a sine swing, not planted
		var v := _clip_speed(wf, wsk, c)
		var want := FolkMotion.walk_v(c)
		print("WALK_V %s measured %.2f m/s (data %.2f)" % [c, v, want])
		check(absf(v - want) < want * 0.15, "%s: walk_v %.2f is within 15%% of the clip's real %.2f m/s" % [c, want, v])
	wf.free()
	# --- feet don't slide: a lively body moved at walking and running speeds, big and small
	for k in [1.0, 0.7]:
		for sp in [1.05, 1.45, 3.4]:
			var f := _body("villager", k, 43)
			var slip := _slip(f, sp)
			if sp > 2.0:   # a run's stance is ~6 frames long: one body reads 1.15 to 1.23 by where in the stride it starts, so take the mean of 16
				for i in 15: f.free(); f = _body("villager", k, 43); slip += _slip(f, sp)
				slip /= 16.0
			var lim: float = 0.3 if sp < 2.0 else (0.15 if k == 1.0 else 0.2) * sp   # a child at a grown runner's pace is at its clip's top rate
			check(slip < lim, "size %.1f at %.2f m/s: planted feet slide %.2f m/s (%s at x%.2f)" % [k, sp, slip, f.anim.current_animation, f.anim.speed_scale])
			f.free()
	# --- nothing snaps: idle -> walk -> stop -> greeting -> talk -> work -> attack -> idle
	var p := Who.new(); p.x = 500.0
	var s := _body("villager", 1.0, 44, "", p)
	s.activity = ""; s.motion.rng.seed = 44   # its picks the same every run
	var worst := 0.0; var where := ""; var atk_worst := 0.0
	var jerk := 0.0; var jwhere := ""   # a cut shows as a sudden jump in how fast a bone turns, a wave's fast arm doesn't
	var sk := _sk(s)
	var prev: Array = _pose(sk)
	var pe: Array = []; pe.resize(prev.size()); pe.fill(0.0)
	var on_clip := ""; var on_n := 0   # frames the same clip has played (a walk's own heel strike is quick: steady walking is left out)
	var plan := [["stand", 60], ["walk", 90], ["stand", 90], ["near", 120], ["stand", 120], ["work", 150], ["attack", 40], ["far", 120]]
	for st in plan:
		for i in int(st[1]):
			match st[0]:
				"walk": s.position.x += 1.4 * DT
				"near": p.x = s.position.x; p.z = s.position.z + 1.6
				"work": p.x = 500.0; s.activity = "work"
				"attack":
					if i == 0: s.attack()
				"far": s.activity = ""; p.x = 500.0
			_step(s)
			var now: Array = _pose(sk)
			if s.anim.current_animation == on_clip: on_n += 1
			else: on_clip = s.anim.current_animation; on_n = 0
			var steady_walk: bool = on_n > 16 and (on_clip.contains("walk") or on_clip.contains("run"))
			for b in now.size():
				var e: float = (now[b] as Quaternion).angle_to(prev[b])
				if st[0] == "attack": atk_worst = maxf(atk_worst, e); continue   # a swing is meant to be quick
				if e > worst: worst = e; where = "%s frame %d %s on %s (motion cur %s once %s)" % [st[0], i, sk.get_bone_name(b), s.anim.current_animation, s.motion.cur, s.motion.once]
				var j: float = e - float(pe[b])
				if j > jerk and not steady_walk: jerk = j; jwhere = "%s frame %d %s on %s" % [st[0], i, sk.get_bone_name(b), s.anim.current_animation]
				pe[b] = e
			prev = now
	check(worst < 0.2, "no bone turns more than %.2f rad in a frame through idle, walk, stop, greet, talk and work (worst %s)" % [worst, where])
	check(jerk < 0.12, "and no bone's turn speeds up by more than %.3f rad/frame from one frame to the next: no cuts (worst %s)" % [jerk, jwhere])
	check(atk_worst < 0.45, "and the attack blends in without a snap (%.2f rad)" % atk_worst)
	# --- the same one-shot twice in a row plays again from its start, never holding its last pose
	var rp := _body("villager", 1.0, 52)
	rp.activity = "chat"; rp.listening = false
	for i in 20: _step(rp)
	var held := 0; var plays := 0
	var g1 := "folk/talk_explain"
	for r in 3:
		rp.motion.play_once(g1)
		var last := -1.0; var still_n := 0
		for i in int(rp.motion.once_t / DT) - 2:
			_step(rp)
			var pos := rp.anim.current_animation_position
			if rp.anim.current_animation == g1 and absf(pos - last) < 0.0001: still_n += 1
			last = pos
		if still_n == 0: plays += 1
		held = maxi(held, still_n)
	check(plays == 3, "a gesture played three times in a row moves forward each time (frames held: %d)" % held)
	rp.free()
	# --- in a fight (an ally between swings) there are no greetings, chat or fidgets, and turning is quick
	var fp := Who.new(); fp.x = 500.0
	var al := _body("villager", 1.0, 53, "", fp)
	for i in 10: _step(al)
	al.attack()
	for i in 40: _step(al)
	fp.x = al.position.x + 1.2; fp.z = al.position.z
	var calm := true
	for i in 180:
		_step(al)
		if al.motion.once != "" or al.motion.talk_clip != "" or al.anim.current_animation.begins_with("folk/greet") or al.anim.current_animation == "wave": calm = false
	check(calm and al.anim.current_animation == FolkMotion.data().idle.get("fight_loop", "idle"), "an ally in a fight stands ready: no greeting, talk or fidget when you come close (%s)" % al.anim.current_animation)
	al.free()
	# --- the body turns smoothly however the node is snapped round
	var tf := _body("villager", 1.0, 45)
	for i in 10: _step(tf)
	var y0 := tf.model.global_rotation.y; var fastest := 0.0; var stepped := false
	tf.rotation.y += PI * 0.95
	for i in 120:
		_step(tf)
		if tf.anim.current_animation.begins_with("folk/turn_"): stepped = true
		var y1 := tf.model.global_rotation.y
		fastest = maxf(fastest, absf(wrapf(y1 - y0, -PI, PI)) / DT); y0 = y1
	var settled: float = absf(wrapf(tf.model.global_rotation.y - tf.global_rotation.y, -PI, PI))
	check(fastest <= FolkMotion.num("turn.max", 4.2) + 0.05 and settled < 0.05, "a 171 deg snap turns at most %.1f rad/s (%.1f) and settles (%.3f rad off)" % [FolkMotion.num("turn.max", 4.2), fastest, settled])
	check(stepped, "standing, a big turn takes a step")
	tf.free()
	# --- roles and work loops
	var kid := _body("villager", 0.75, 46)
	check(kid.motion.role == "child", "a small body is a child (%s)" % kid.motion.role)
	var gd := _body("guard", 1.0, 47)
	check(gd.motion.role == "guard" and gd.motion.walk_clip == "folk/walk_march", "a guard marches (%s, %s)" % [gd.motion.role, gd.motion.walk_clip])
	var sm := _body("merchant", 1.05, 48, "weaponsmith"); sm.activity = "work"
	for i in 30: _step(sm)
	check(sm.motion.work_clip == "folk/work_smith" and sm.anim.current_animation == "folk/work_smith", "the weaponsmith works the anvil (%s)" % sm.anim.current_animation)
	var tool = sm.model.find_child("tool_R", true, false)
	check(tool != null and tool.get_children().any(func(c): return c.visible), "with a hammer in his hand")
	var hint := _body("villager", 1.0, 49); hint.work_hint = "the washerwoman"; hint.activity = "work"
	for i in 5: _step(hint)
	check(hint.motion.work_clip == "folk/work_scrub", "Aldmoor's washerwoman scrubs (%s)" % hint.motion.work_clip)
	var spot := _body("villager", 1.0, 50); spot.job_id = ""; spot.work_hint = "someone"; spot.work_at = "chapel"; spot.activity = "work"
	for i in 5: _step(spot)
	check(spot.motion.work_clip == "folk/work_pray", "someone at the chapel prays (%s)" % spot.motion.work_clip)
	# --- your own bodies, statues and bodies with no one to watch keep the plain code
	var me := Folk.make_dressed({"sex": "m"}, 11); add_child(me); me.player_ref = Who.new()
	var st := Folk.make("robe", "", "", 1.0, 77, "lefisha"); st.still = true; st.player_ref = Who.new(); add_child(st)
	var nob := Folk.make("guard", "", "", 1.0, 2); add_child(nob)
	await get_tree().process_frame; await get_tree().process_frame
	check(not me._live() and not st._live() and not nob._live() and me.motion == null and nob.motion == null, "your body, a statue and a body with no one to watch get no lively code")
	check(_sk(me).find_children("*", "FolkLayers", true, false).is_empty() and _sk(nob).find_children("*", "FolkLayers", true, false).is_empty(), "and no layers")
	# --- no one stands about or works with both hands up at the shoulders (but to greet the sun, reach up or swing)
	var hs := _body("villager", 1.0, 52, "m"); var hk := _sk(hs)
	var UP := ["work_chop", "work_lamp", "work_dig", "work_stack", "idle_stretch", "guard_yawn"]
	var highs: Array = []
	for n: String in names:
		if not (n.begins_with("work_") or n.begins_with("idle_") or n.begins_with("guard_") or n.begins_with("sit_")) or n in UP: continue
		hs.anim.play("folk/" + n, 0.0)
		var up := 0; var ln := hs.anim.get_animation("folk/" + n).length
		for i in 24:
			hs.anim.seek(ln * i / 24.0, true)
			var sh := hk.get_bone_global_pose(hk.find_bone("upper_arm.L")).origin.y
			if minf(hk.get_bone_global_pose(hk.find_bone("hand.L")).origin.y, hk.get_bone_global_pose(hk.find_bone("hand.R")).origin.y) > sh - 0.12: up += 1
		if up > 4: highs.append("%s (%d of 24)" % [n, up])
	check(highs.is_empty(), "no work, idle or guard clip keeps both hands at shoulder height (%s)" % [highs])
	check(not FolkMotion.arr("roles.work.once").has("folk/idle_stretch"), "and nobody stretches, arms up, behind a counter")
	# --- a keeper's palms lie on the counter whatever their size
	for q: Array in [["f", 0.95], ["f", 1.12], ["m", 0.95], ["m", 1.12]]:
		var kp := _body("merchant", q[1], 54, q[0]); var ks := _sk(kp); kp._live(); var ly := FolkLayers.new(); ly.folk = kp; ks.add_child(ly)
		kp._clip = "folk/work_counter"; kp.anim.play(kp._clip, 0.0); kp.anim.seek(1.0, true)
		var was := ks.to_global(ks.get_bone_global_pose(ks.find_bone("hand.L")).origin).y
		for side in [".L", ".R"]: ly._palm(ks, side)
		var offm := 0.0; var upk := ks.global_transform.basis.get_scale().y
		for side in ["hand.L", "hand.R"]: offm = maxf(offm, absf(ks.to_global(ks.get_bone_global_pose(ks.find_bone(side)).origin).y - kp.global_position.y - FolkMotion.num("palm.top", 0.0) - FolkMotion.num("palm.wrist", 0.0) * upk))
		check(offm < 0.006, "a keeper of size %.2f (%s) has both palms on the counter (%.1f cm off; the clip alone %.1f cm)" % [upk, q[0], offm * 100.0, (was - kp.global_position.y - 0.855 - 0.046 * upk) * 100.0])
		kp.free()
	# --- at home: seated on the chair, and asleep in a nightshirt under a blanket
	var hm := _body("villager", 1.0, 53, "f")
	hm.home_pose("sit_eat")
	var ate := false; var sat := false
	for i in 3600:
		_step(hm, 1.0 / 30.0); ate = ate or hm.motion.cur == "folk/sit_eat"; sat = sat or hm.motion.cur == "folk/sit_chair"
	var hip: float = _sk(hm).global_transform.origin.y + _sk(hm).get_bone_global_pose(_sk(hm).find_bone("hips")).origin.y * hm.model.global_transform.basis.get_scale().y
	check(ate and sat and not hm.sit, "at the table they eat, and sit between bites")
	check(hip > Folk.SEAT + 0.02 and hip < Folk.SEAT + 0.2, "hips on a seat %.2f m high (%.2f)" % [Folk.SEAT, hip])
	hm.home_pose("sleep_bed", "home:test"); hm.lie(Vector3(3, 0.5, 4), 0.7)
	check(hm.still and hm.visible and not hm.model.visible and hm.abed != null, "asleep: still, the day clothes put away")
	var ap := hm.abed.find_child("AnimationPlayer", true, false) as AnimationPlayer; ap.advance(0.1)
	var bs := hm.abed.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var hw: Vector3 = bs.global_transform * bs.get_bone_global_pose(bs.find_bone("head")).origin
	var up_bed := Vector3(sin(0.7), 0, cos(0.7))
	check(str(ap.current_animation).contains("sleep_") and (hw - Vector3(3, 0.5, 4)).dot(up_bed) > 0.5 and hw.y > 0.5 and hw.y < 0.8, "lying down (%s), the head on the pillow (%.2f m up the bed, %.2f m over it)" % [ap.current_animation, (hw - Vector3(3, 0.5, 4)).dot(up_bed), hw.y - 0.5])
	var bl := hm.abed.get_node("Blanket") as MeshInstance3D; var bb := bl.mesh.get_aabb()
	check(bb.size.y > 0.2 and bb.size.y < 0.8 and bl.get_surface_override_material(0) != null and bl.get_surface_override_material(1) != null, "under a blanket that follows the body (%.2f m high)" % bb.size.y)
	check(absf(-Folk.PILLOW + bb.end.z * bl.scale.z * hm.scale.y - Folk.BED_FOOT) < 0.04, "that reaches the foot of the bed (%.2f m from its middle)" % (-Folk.PILLOW + bb.end.z * bl.scale.z * hm.scale.y))
	hm.home_pose("")
	check(hm.abed == null and hm.model.visible and not hm.still, "and up again in the morning")
	# the eyeballs have no shape keys of their own: they follow an elder's face; a child is a small grown body, whole
	var PK := Folk._kit(); var who := {}
	for key in ["age_teen", "age_elder", "smile"]: who[key] = PK.build_look({"sex": "f", "keys": {key: 1.0}})
	var eye := func(m: Node3D) -> Vector3: return (m.find_children("eye_L*", "MeshInstance3D", true, false)[0] as Node3D).position
	check(is_equal_approx(eye.call(who.age_elder).z - eye.call(who.smile).z, 0.0299), "an elder's eyes sit in their sockets")
	check(is_equal_approx(who.age_teen.scale.y, 0.79) and eye.call(who.age_teen) == eye.call(who.smile), "a child is a smaller body with its eyes in place (%.2f)" % who.age_teen.scale.y)
	var ur: Node3D = PK.build("urchin_m"); check(ur.find_children("beard*", "", true, false).is_empty() and (ur.get_meta("look").parts as Array).all(func(p): return not str(p.part).begins_with("beard")), "and no child has a beard"); ur.free()
	for m: Node3D in who.values(): m.free()
	# --- a guard's spear stands upright in the hand, whatever plays
	var sg := _body("guard", 1.0, 54); var sl = null
	for i in 3: _step(sg)
	sl = _sk(sg).get_node_or_null("FolkLayers"); sl.force = true
	var tilt := 0.0
	for c in ["idle", "folk/guard_stand", "folk/guard_scan", "folk/walk_march", "walk"]:
		sg.anim.play(c, 0.0); sg._clip = c
		for i in 8:
			sg.anim.advance(0.1); await get_tree().process_frame
			tilt = maxf(tilt, rad_to_deg(sl.shaft.angle_to(Vector3.UP)))
	check(sg.spear != null and tilt < 25.0, "a guard's spear stays upright, standing and walking (%.0f degrees off at most)" % tilt)
	# --- look-at: the head turns toward you when you're near and in front, and back when you go
	var lp := Who.new()
	var lk := Folk.make("villager", "", "", 1.0, 51); lk.player_ref = lp; lk.position = Vector3(0, 0, 0); add_child(lk)
	lp.x = 2.5; lp.z = 2.5
	for i in 4: await get_tree().process_frame
	var ly = _sk(lk).get_node_or_null("FolkLayers")
	check(ly != null, "a lively body carries the layers")
	if ly != null:
		ly.force = true
		for i in 120: await get_tree().process_frame
		var hd: Vector3 = ly.head_dir
		var want_yaw := atan2(2.5, 2.5)
		check(ly.w > 0.95 and absf(atan2(hd.x, hd.z) - want_yaw) < 0.2, "near and in front, it looks at you (w %.2f, head yaw %.2f, you at %.2f)" % [ly.w, atan2(hd.x, hd.z), want_yaw])
		lp.x = -3.0; lp.z = 0.3
		for i in 120: await get_tree().process_frame
		hd = ly.head_dir
		check(absf(atan2(hd.x, hd.z)) <= FolkMotion.num("look.yaw", 1.15) + 0.15, "it never turns its head past the limit (%.2f rad)" % atan2(hd.x, hd.z))
		lp.x = 0.0; lp.z = 40.0
		for i in 150: await get_tree().process_frame
		check(ly.w < 0.02, "and looks away when you go (w %.2f)" % ly.w)
		check(ly.breaths > 0, "it breathes (%d frames of breathing)" % ly.breaths)
	print("FOLKANIMTEST ", "OK" if fails == 0 else "FAILED", " (%d failed)" % fails)
	get_tree().quit()


func _pose(sk: Skeleton3D) -> Array:
	var a: Array = []
	for b in sk.get_bone_count(): a.append(sk.get_bone_pose_rotation(b))
	return a


## the clip's ground speed at speed 1 and size 1: how fast the planted foot (the lower one, on the ground) moves back
func _clip_speed(f: Folk, sk: Skeleton3D, c: String) -> float:
	f.anim.play(c, 0.0); f.anim.speed_scale = 1.0
	var a := f.anim.get_animation(c)
	var n := 240
	var lf := sk.find_bone("foot.L"); var rf := sk.find_bone("foot.R")
	var S: Array = []
	for i in n + 1:
		f.anim.seek(a.length * i / n, true)
		S.append([sk.get_bone_global_pose(lf).origin, sk.get_bone_global_pose(rf).origin])
	return _planted_speed(S, a.length / n, true) * f.model.scale.z


## the mean speed of whichever foot is down (lower than the other by a margin, and within 2 cm of the lowest seen):
## back along z (clip, back=true) or its slide over the ground (world)
func _planted_speed(S: Array, dt: float, back: bool) -> float:
	var g := INF
	for s in S: g = minf(g, minf(s[0].y, s[1].y))
	var tot := 0.0; var cnt := 0
	for i in range(1, S.size()):
		for j in 2:
			var a: Vector3 = S[i - 1][j]; var b: Vector3 = S[i][j]; var o: Vector3 = S[i][1 - j]
			if b.y < g + 0.02 and a.y < g + 0.02 and o.y > b.y + 0.01:
				tot += (-(b.z - a.z) if back else Vector2(b.x - a.x, b.z - a.z).length()) / dt; cnt += 1
	return tot / maxf(1, cnt)


## how fast the planted foot slides over the ground while the body moves at sp m/s
func _slip(f: Folk, sp: float) -> float:
	var sk := _sk(f)
	var lf := sk.find_bone("foot.L"); var rf := sk.find_bone("foot.R")
	for i in 90:
		f.position.x += sp * DT; _step(f)
	var S: Array = []
	for i in 240:
		f.position.x += sp * DT; _step(f)
		S.append([sk.global_transform * sk.get_bone_global_pose(lf).origin, sk.global_transform * sk.get_bone_global_pose(rf).origin])
	return _planted_speed(S, DT, false)
