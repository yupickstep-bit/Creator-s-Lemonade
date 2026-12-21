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
	check(FPArms.D().get("grip_in_hand") is Array and FPArms.D().get("hand_fix", {}).has("R") and FPArms.D().get("hand_fix", {}).has("L"), "the grip's place in the fist and the hand's turn are set (data/fp_arms.json)")
	check(g.fp_moves != null, "the view model plays the moves")
	print("FPMOVETEST ", "OK" if fails == 0 else "FAILED", " (%d failed)" % fails)
	get_tree().quit()
