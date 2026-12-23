extends Node
## your first-person attack moves (scripts/fp_moves.gd, data/fp_moves.json): every set's moves exist, start at rest
## and stay in reach, a light attack chain walks through its combo and starts over after a pause, a heavy attack and
## the empty left hand's punch pick their own moves, a finished move eases home, the live layers stay small, and
## your real arms' fists (scripts/fp_arms.gd) are set up. Pictures: FP_MOVES=1 with --fpshots. Run: -- --fpmovetest
var g
var fails := 0

func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok: fails += 1


## the arms' IK on your own body's skeleton: an arm never locks out straight however far the grip, a far grip takes
## the shoulder with it, and (the bug the owner saw, 21 Dec 2026) posing it thousands of times leaves every bone the
## size it was: writing whole poses back each frame made the forearm creep longer and thinner without end
func _arms() -> void:
	var kit := get_tree().root.get_node_or_null("PeopleKit")
	if kit == null or not Folk._pack_ready():
		print("SKIP the arms' IK (no people pack)"); return
	var f := Folk.new()
	var L: Dictionary = f._dressed_look(g.player.gear_look(), 11)
	f.free()
	var b = kit.build_look(L)
	if not (b is Node3D):
		print("SKIP the arms' IK (no body)"); return
	add_child(b)
	var anim := (b as Node3D).find_child("AnimationPlayer", true, false) as AnimationPlayer
	if anim != null: anim.stop(); anim.active = false
	var sk: Skeleton3D = (b as Node3D).find_children("*", "Skeleton3D", true, false)[0]
	var R := FPArms.rig_of(sk)
	check(not R.is_empty(), "your body's arms are found (upper arm, forearm, hand, each side)")
	if R.is_empty(): b.queue_free(); return
	var ua: int = R.bi["upper_arm.R"]; var fa: int = R.bi["forearm.R"]; var ha: int = R.bi["hand.R"]
	var Lr: float = float(R.len_a.R) + float(R.len_b.R)
	var S := sk.get_bone_global_pose(ua).origin
	var sc0 := sk.get_bone_pose_scale(fa)
	var max_reach := 0.0; var max_elbow := 0.0
	var rng := RandomNumberGenerator.new(); rng.seed = 7
	for i in 3000:
		# grips all round the shoulder, near and far out of reach, turned every way
		var dir := Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 0.6), rng.randf_range(0.2, 1)).normalized()
		var G := Transform3D(Basis.from_euler(Vector3(rng.randf_range(-1.5, 1.5), rng.randf_range(-1.5, 1.5), rng.randf_range(-1.5, 1.5))), S + dir * Lr * rng.randf_range(0.35, 1.8))
		for q in R.rest_q: sk.set_bone_pose_rotation(q, R.rest_q[q])
		FPArms.solve(R, "R", G, Vector3(-0.6, -1.0, -0.3).normalized(), 1.0, "fist")
		var e := sk.get_bone_global_pose(fa).origin; var h := sk.get_bone_global_pose(ha).origin
		max_reach = maxf(max_reach, (h - S).length() / Lr)
		max_elbow = maxf(max_elbow, rad_to_deg((S - e).angle_to(h - e)))
	var sc1 := sk.get_bone_pose_scale(fa)
	var len1 := (sk.get_bone_global_pose(ha).origin - sk.get_bone_global_pose(fa).origin).length()
	check((sc1 - sc0).length() < 0.0005 and absf(len1 - float(R.len_b.R)) < 0.0005, "3000 poses later the forearm is the size it was (scale %s, length %.4f of %.4f): no creeping into a rubber pole" % [sc1, len1, float(R.len_b.R)])
	check(max_reach <= FPArms.num("reach_max", 0.975) + 0.005 and max_elbow < 170.0, "an arm never locks out straight, however far the grip (stretched %.3f of its length at most, elbow %.0f degrees)" % [max_reach, max_elbow])
	check(FPArms.follow(R, "R", S, S + Vector3(0, 0, Lr * 0.5)).length() < 0.0001 and FPArms.follow(R, "R", S, S + Vector3(0, 0, Lr * 1.3)).length() > Lr * 0.2, "a far grip takes the shoulder with it; a near one leaves it be")
	check(is_equal_approx(FPArms.soft_reach(0.5), 0.5) and FPArms.soft_reach(3.0) <= FPArms.num("reach_max", 0.975), "the reach is as asked when near and eased at its end")
	# a bare hand's end draws in at the joint and the body's own wrist fills it; a glove keeps its cuff (bare hands looked like rubber gloves)
	var ends: Array = []
	for nm in ["body_male", "leather_gloves"]:
		FPArms.add_hands(R, null, [nm, null, Color.WHITE]); FPArms.show_hand(R, "R", 1.0, "fist")
		var A: Array = (R.models.R.fist.find_children("*", "MeshInstance3D", true, false)[0].mesh as ArrayMesh).surface_get_arrays(0)
		var lo := 0.0; var wide := 0.0
		for v in A[Mesh.ARRAY_VERTEX]:
			if v.y < 0.0: lo = minf(lo, v.y); wide = maxf(wide, absf(v.z))
		ends.append([lo, wide, sk.get_bone_pose_scale(ha)])
	check(ends[0][0] > ends[1][0] * 0.6 and ends[0][1] < ends[1][1] and ends[0][2].z > 0.5 and ends[1][2].z < 0.3, "a bare hand is rounded off at the wrist, a glove keeps its cuff (%s)" % [ends])
	b.queue_free()


func frames(n: int) -> void:
	for i in n: await get_tree().process_frame


func _ready() -> void:
	g = get_parent()
	await get_tree().process_frame
	var D := FPMoves.D()
	var M: Dictionary = D.get("moves", {})
	var S: Dictionary = D.get("sets", {})
	check(M.size() >= 40 and S.size() >= 20, "the moves load from data/fp_moves.json (%d moves, %d sets)" % [M.size(), S.size()])
	var missing: Array = []
	for k in S:
		for m in S[k].get("light", []) + [S[k].get("heavy", "")] + S[k].get("left", []):
			if m != "" and not M.has(m): missing.append("%s:%s" % [k, m])
	check(missing.is_empty(), "every set names moves that exist %s" % [missing])
	var pats: Array = []
	for k in g.VM_FAM: if not S.has(k) and not S.has(g.VM_FAM[k]): pats.append(k)
	check(pats.is_empty(), "every attack pattern has moves, its own or its family's %s" % [pats])
	var bad_start: Array = []; var too_far: Array = []
	for id in M:
		var o0 := FPMoves.sample(id, 0.0)
		if (o0.rp as Vector3).length() > 0.08 or (o0.rr as Vector3).length() > 0.4: bad_start.append(id)
		for i in 21:
			var o := FPMoves.sample(id, i / 20.0)
			if (o.rp as Vector3).length() > 0.6 or (o.lp as Vector3).length() > 0.6: too_far.append(id); break
	check(bad_start.is_empty(), "every move starts at (or next to) the stance %s" % [bad_start])
	check(too_far.is_empty(), "no move throws a hand out of reach %s" % [too_far])
	# no jolts: at every key the hand leaves at the speed it arrived with
	var kinks: Array = []
	for id in M:
		for k in M[id].k:
			var kt := float(k.t)
			if kt <= 0.0 or kt >= 1.0: continue
			var e := 0.001   # one-sided slopes, second order, so the curve's bend doesn't count as a jolt
			var f0: Vector3 = FPMoves.sample(id, kt).rp
			var v1: Vector3 = (3.0 * f0 - 4.0 * FPMoves.sample(id, kt - e).rp + FPMoves.sample(id, kt - 2.0 * e).rp) / (2.0 * e)
			var v2: Vector3 = (-3.0 * f0 + 4.0 * FPMoves.sample(id, kt + e).rp - FPMoves.sample(id, kt + 2.0 * e).rp) / (2.0 * e)
			if (v1 - v2).length() > 0.05 + 0.05 * v1.length(): kinks.append("%s@%.2f" % [id, kt]); break
	check(kinks.is_empty(), "every move carries its speed smoothly through each key %s" % [kinks])
	# the body channel (third person, scripts/tp_moves.gd): six numbers on every key, smooth through the keys too
	var nob: Array = []; var bkinks: Array = []
	for id in M:
		for k in M[id].k:
			if not (k.get("b") is Array) or (k.b as Array).size() != 6: nob.append(id); break
		for k in M[id].k:
			var kt := float(k.t)
			if kt <= 0.0 or kt >= 1.0: continue
			var e := 0.001
			var f0 := FPMoves.sample_body(id, kt); var a1 := FPMoves.sample_body(id, kt - e); var a2 := FPMoves.sample_body(id, kt - 2.0 * e)
			var c1 := FPMoves.sample_body(id, kt + e); var c2 := FPMoves.sample_body(id, kt + 2.0 * e)
			var bad := false
			for c in 6:
				var v1: float = (3.0 * f0[c] - 4.0 * a1[c] + a2[c]) / (2.0 * e)
				var v2: float = (-3.0 * f0[c] + 4.0 * c1[c] - c2[c]) / (2.0 * e)
				if absf(v1 - v2) > 0.05 + 0.05 * absf(v1): bad = true
			if bad: bkinks.append("%s@%.2f" % [id, kt]); break
	check(nob.is_empty(), "every key carries the body channel %s" % [nob])
	check(bkinks.is_empty(), "the body moves smoothly through each key too %s" % [bkinks])
	var b0 := FPMoves.sample_body("slash_r2l", 0.26); var b1 := FPMoves.sample_body("slash_r2l", 0.63)
	check(b0[1] < -0.1 and b1[1] > 0.3, "a right-to-left cut coils the chest right, then carries it left (%.2f, %.2f)" % [b0[1], b1[1]])
	check(FPMoves.sample_body("ham_heavy", 0.6)[4] > 0.03 and FPMoves.sample_body("spear_heavy", 0.6)[5] > 0.1, "heavies crouch and lunges step in")

	Saves.delete_slot(5)
	g.new_game(5)
	await frames(4)
	var p = g.player
	var fm := FPMoves.new(); fm.g = g
	var seen: Array = []
	for i in 5:   # five quick blows: the combo walks on and wraps around
		p.swing = 0.25; p.hvy_t = 0.0
		fm.tick(0.016, "slash", "sword")
		seen.append(fm.cur)
		p.swing = 0.0
		fm.tick(0.016, "slash", "sword")
	check(seen == ["slash_r2l", "slash_l2r", "slash_over", "slash_thrust", "slash_r2l"], "quick sword blows chain through the combo %s" % [seen])
	fm.since = 2.0
	p.swing = 0.25; fm.tick(0.016, "slash", "sword")
	check(fm.cur == "slash_r2l", "after a pause the combo starts over")
	p.swing = 0.0; fm.tick(0.016, "slash", "sword")
	check(fm.rec > 0.0, "a finished blow eases back to the stance instead of snapping")
	for i in 30: fm.tick(0.016, "slash", "sword")
	check(fm.rec == 0.0, "and is home within half a second")
	p.swing = 0.25; p.hvy_t = 0.5; fm.tick(0.016, "hammer", "hammer")
	check(fm.cur == "ham_heavy", "a heavy attack plays its own move (%s)" % fm.cur)
	p.swing = 0.0; p.hvy_t = 0.0; fm.tick(0.016, "hammer", "hammer")
	p.lswing = 0.25; fm.tick(0.016, "fist", "fist")
	check(fm.cur_l.begins_with("lfist_"), "the empty left hand throws its own punch (%s)" % fm.cur_l)
	p.lswing = 0.0
	p.swing = 0.25; fm.tick(0.016, "meteor", "staff")
	check(fm.cur == "meteor", "a spell has its own move (%s)" % fm.cur)
	p.swing = 0.0
	var big := 0.0
	for i in 60:
		var o := fm.tick(0.016, "slash", "sword")
		big = maxf(big, (o.rp as Vector3).length())
	check(big < 0.2, "standing still, breathing and sway stay small (%.3f)" % big)
	# your real arms: on by default, with a modelled fist for each hand (not built headless: no mesh data)
	check(bool(FPArms.D().get("enabled", false)), "your real arms are on in first person")
	var hm: Array = []
	for k in FPArms.HANDS:
		for sd in ["R", "L"]:
			if not ResourceLoader.exists(FPArms.HANDS[k][sd]): hm.append(FPArms.HANDS[k][sd])
	check(hm.is_empty(), "the modelled hands (fist, open, bow-string pinch, both sides) are in the project %s" % [hm])
	# skin under clothes is drawn 8 mm further in, zone by zone (data/part_cover.json): hands that carried the zone of the
	# torso or the hips fell to splinters in a shift or a loincloth, in both views
	var A := []; A.resize(Mesh.ARRAY_MAX); A[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3.ZERO, Vector3.RIGHT, Vector3.UP])
	var hand := MeshInstance3D.new(); hand.mesh = ArrayMesh.new(); (hand.mesh as ArrayMesh).add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, A)
	FPArms._fit_mesh(hand, 1.0, Color.WHITE)
	var zone := int(round(1.0 - (hand.mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV2] as PackedVector2Array)[0].y)) / 10
	var over: Array = PeopleKit.cover.clothes.keys().filter(func(k): return int(PeopleKit.cover.clothes[k].get("tuck", 0)) >> zone & 1)
	hand.free()
	check(zone == 4 and over == ["gloves"], "nothing but gloves pulls the skin of the modelled hands in (zone %d, %s)" % [zone, over])
	check(FPArms.D().get("grip_in_hand") is Array and FPArms.D().get("hand_fix", {}).has("R") and FPArms.D().get("hand_fix", {}).has("L"), "the grip's place in the fist and the hand's turn are set (data/fp_arms.json)")
	check(g.fp_moves != null, "the view model plays the moves")
	# the weapon in your other hand swings the LEFT arm (it used to swing the right one), and a bare left punch is
	# always a fist's punch whatever the right hand holds
	var fm2 := FPMoves.new(); fm2.g = g
	p.swing = 0.0; p.lswing = 0.0; p.hvy_t = 0.0; fm2.tick(0.016, "slash", "sword")
	p.swing_off = true; p.swing = 0.25; fm2.tick(0.016, "slash", "sword")
	check(fm2.cur == "" and fm2.cur_l in FPMoves.D().sets.slash.left and fm2.l_swing, "an off-hand weapon's blow plays on the left hand (%s)" % fm2.cur_l)
	p.swing = 0.0; p.swing_off = false; fm2.tick(0.016, "slash", "sword")
	check(fm2.cur_l == "" and fm2.rec_l > 0.0, "and eases home when it ends")
	for i in 30: fm2.tick(0.016, "slash", "sword")
	p.lswing = 0.25; fm2.tick(0.016, "slash", "sword")
	check(fm2.cur_l.begins_with("lfist_") and not fm2.l_swing, "an empty left hand punches as a fist while the right holds a sword (%s)" % fm2.cur_l)
	p.lswing = 0.0
	check(FPMoves.stance("sword", "shield").lp != FPMoves.stance("sword").lp and FPMoves.stance("sword", "shield").rp == FPMoves.stance("sword").rp, "a shield has its own guard for the left hand")
	# your arms' IK on a real body (the skeleton exists headless; only the cut mesh does not)
	await _arms()
	check(ResourceLoader.exists(FPArms.HANDS.punch.R) and ResourceLoader.exists(FPArms.HANDS.punch.L), "a bare fist has its own tight model")
	var HD: Dictionary = FPArms.D().get("holds", {})
	check(HD.get("hammer", {}).has("L_on") and HD.get("spear", {}).has("L_on") and HD.get("spear", {}).has("R"), "a hammer's and a spear's shaft carry the left hand; the spear's fist is turned onto its shaft")
	var sb := Basis.from_euler(FPMoves.stance("spear").rr)
	var far := FPArms.on_shaft(HD.spear.L_on, Transform3D(sb, FPMoves.stance("spear").rp + Vector3(-0.1, 0.03, -0.5)), Vector3(-0.22, -0.34, 0.02))
	var near := FPArms.on_shaft(HD.spear.L_on, Transform3D(sb, FPMoves.stance("spear").rp), Vector3(-0.22, -0.34, 0.02))
	check(near.origin.z < far.origin.z - 0.05, "a thrust slides the shaft through the leading hand instead of dragging it out of reach (%.2f -> %.2f)" % [near.origin.z, far.origin.z])
	print("FPMOVETEST ", "OK" if fails == 0 else "FAILED", " (%d failed)" % fails)
	get_tree().quit()
