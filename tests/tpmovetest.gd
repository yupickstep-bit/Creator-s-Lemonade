extends Node
## your third-person body's attacks (scripts/tp_moves.gd): the body carries the moves you see in first person. A blow
## raises the attack layer, the right hand reaches the mapped grip, the chest coils and unwinds the way the move goes,
## quick blows walk the same combo as first person, a heavy plays its own move, the feet stay where the clip puts them
## (or step in), the layer lets go after the guard, the weapon sits in your hand, the swing timers run the same with
## third person on or off, and riding keeps the rider's clip. Run: -- --tpmovetest
var g
var fails := 0

func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok: fails += 1


func frames(n: int) -> void:
	for i in n:
		g.player.hp = g.player.max_hp
		for e in g.enemies: e.dormant = true
		await get_tree().process_frame


func _weapon(pat: String) -> Dictionary:
	var L: Array = DB.WEAPONS.filter(func(w): return w.pat == pat)
	return DB.make_weapon(L[0], 5, int(L[0].rar)) if not L.is_empty() else {}


## hold the swing at moment t of the blow for a few frames (the moves read 1 - swing / 0.25)
func at_t(t: float, n := 3) -> void:
	for i in n:
		g.player.swing = 0.25 * (1.0 - t)
		await frames(1)


func _ready() -> void:
	g = get_parent()
	await get_tree().process_frame
	var D := FPMoves.D()
	var bad: Array = []
	for id in D.moves:
		for k in D.moves[id].k:
			if not (k.get("b") is Array) or (k.b as Array).size() != 6: bad.append(id); break
	check(bad.is_empty(), "every move key has a body channel of 6 numbers %s" % [bad])
	check(not TPMoves.D().is_empty(), "data/tp_moves.json loads")
	Saves.delete_slot(5)
	g.new_game(5)
	await frames(6)
	var p = g.player
	if not g.tp.on: g.tp.toggle()
	await frames(12)
	var M: TPMoves = g.tp.moves
	check(M != null, "your third-person body carries the attack layer")
	if M == null:
		print("TPMOVETEST FAILED (%d failed)" % fails); get_tree().quit(); return
	# a sword in your hand
	var w := _weapon("slash")
	p.hot[p.hsel] = w; p.sync_hands()
	await frames(8)
	check(M.grips.has("R") and (M.grips.R as Node3D).get_child_count() > 0, "the sword sits in your third-person right hand")
	if M.grips.has("R"):
		var e: float = (M.dbg.get("weapon_R", Vector3(9, 9, 9)) as Vector3).distance_to(M.dbg.get("hand_grip_R", Vector3.ZERO))
		check(e < 0.005, "on the hand's grip (%.3f off)" % e)
	# a slash: the layer comes in, the hand reaches its grip
	p.swing = 0.25; p.hvy_t = 0.0
	await frames(1)
	var cur0: String = str(g.fp_moves.cur)
	await at_t(0.26, 4)
	check(M.w > 0.9, "a blow brings the attack layer in (%.2f)" % M.w)
	check(M.mv == cur0 and cur0 == "slash_r2l", "the body plays the first-person move (%s / %s)" % [M.mv, cur0])
	var miss: float = (M.dbg.get("grip_R", Vector3.ZERO) as Vector3).distance_to(M.dbg.get("tgt_R", Vector3(9, 9, 9)))
	check(miss < 0.03, "the right hand holds the mapped grip (%.3f m off)" % miss)
	await at_t(0.63, 4)
	var d1: Dictionary = M.dbg
	# the body around the cut, held at two moments (wound up, carried through)
	var st0 := FPMoves.stance("sword")
	var held := {}
	for t in [0.26, 0.63]:
		var o := FPMoves.sample("slash_r2l", t)
		g.vm_test = {"rp": st0.rp + o.rp, "rr": st0.rr + o.rr, "lp": st0.lp + o.lp, "lr": st0.lr + o.lr, "rq": o.rq, "lq": o.lq, "mv": "slash_r2l", "t": t}
		await frames(3)
		held[t] = M.dbg.duplicate()
	g.vm_test = {}
	var wind: Vector3 = held[0.26].get("shoulders", Vector3.ZERO); var thru: Vector3 = held[0.63].get("shoulders", Vector3.ZERO)
	print("  shoulders wound %s, through %s, chest yaw %.2f -> %.2f" % [wind, thru, float(held[0.26].get("yaw_c", 0)), float(held[0.63].get("yaw_c", 0))])
	check(float(held[0.26].get("yaw_c", 0)) < -0.1 and float(held[0.63].get("yaw_c", 0)) > 0.3, "the chest coils right, then unwinds left through the cut")
	check(wind.z > thru.z + 0.05, "the shoulders turn with it (%.2f -> %.2f)" % [wind.z, thru.z])
	var fmiss := 0.0
	for s in ["L", "R"]:
		if d1.has("foot_" + s): fmiss = maxf(fmiss, (d1["foot_" + s] as Vector3).distance_to(d1["foot_clip_" + s]))
	check(fmiss < 0.02, "the feet stay where the clip puts them on a cut (%.3f m)" % fmiss)
	await at_t(1.0, 2)
	p.swing = 0.0
	await frames(2)
	# reach: every family's stance and every move, held still, the hands get there
	var worst := 0.0; var worst_at := ""; var n_all := 0; var n_far := 0; var wmiss := 0.0
	for fam in ["sword", "dagger", "axe", "hammer", "spear", "bow", "staff", "fist"]:
		var st := FPMoves.stance(fam)
		var ids: Array = [""]
		for pat in D.sets:
			if g.VM_FAM.get(pat, pat) != fam and pat != fam: continue
			for m in D.sets[pat].get("light", []) + [D.sets[pat].get("heavy", "")]:
				if m != "" and not m in ids: ids.append(m)
		for m in ids:
			for t in ([0.0] if m == "" else [0.0, 0.26, 0.4, 0.5, 0.63, 0.8, 1.0]):
				var o := FPMoves.zero() if m == "" else FPMoves.sample(m, t)
				g.vm_test = {"rp": st.rp + o.rp, "rr": st.rr + o.rr, "lp": st.lp + o.lp, "lr": st.lr + o.lr, "rq": o.rq, "lq": o.lq, "lv": true, "mv": m, "t": t}
				await frames(2)
				var dd: Dictionary = M.dbg
				for s in ["R", "L"]:
					if not dd.has("tgt_" + s): continue
					var e: float = (dd["grip_" + s] as Vector3).distance_to(dd["tgt_" + s])
					n_all += 1
					if e > 0.03: n_far += 1
					if e > worst: worst = e; worst_at = "%s %s %.2f %s" % [fam, m, t, s]
					if dd.has("weapon_" + s): wmiss = maxf(wmiss, (dd["weapon_" + s] as Vector3).distance_to(dd["hand_grip_" + s]))
	g.vm_test = {}
	print("  out of reach: %d of %d hand poses by more than 3 cm (worst %.3f m at %s)" % [n_far, n_all, worst, worst_at])
	check(n_far * 100 <= n_all * 15, "nearly every stance and move lies within reach of your third-person arms")
	check(wmiss < 0.005, "and where a lunge outreaches the arm the weapon stays in the hand (%.3f)" % wmiss)
	await frames(4)
	# five quick blows: the same combo as first person
	var seen: Array = []
	for i in 5:
		p.swing = 0.25; p.hvy_t = 0.0
		await frames(2)
		seen.append(M.mv)
		p.swing = 0.0
		await frames(2)
	check(seen == ["slash_r2l", "slash_l2r", "slash_over", "slash_thrust", "slash_r2l"], "quick blows walk the combo %s" % [seen])
	# a heavy
	await get_tree().create_timer(0.8).timeout
	p.swing = 0.25; p.hvy_t = 0.5
	await frames(2)
	check(M.mv == "slash_heavy", "a heavy blow plays its own move (%s)" % M.mv)
	await at_t(0.6, 3)
	var dh: Dictionary = M.dbg
	var step := 0.0
	if dh.has("foot_L"): step = ((dh.foot_L as Vector3) - (dh.foot_clip_L as Vector3)).z
	check(step > 0.03, "and steps the lead foot in (%.2f m)" % step)
	p.swing = 0.0; p.hvy_t = 0.0
	await frames(2)
	# the guard lets go: bare fists drop back to the clip after guard_s + out_s
	p.hot[p.hsel] = null; p.sync_hands()
	await frames(4)
	p.swing = 0.25; await frames(2); p.swing = 0.0
	await get_tree().create_timer(TPMoves.num("guard_s", 1.4) + TPMoves.num("out_s", 0.4) + 0.6).timeout
	check(M.w < 0.01, "after the guard your arms go back to the walk and idle clips (%.2f)" % M.w)
	# timing unchanged: the swing timer runs down at the same rate with third person on and off
	var rate := {}
	for on in [true, false]:
		if g.tp.on != on: g.tp.toggle()
		await frames(3)
		p.swing = 0.25
		var t0: float = g.time   # (the game's own clock: it cuts a slow frame short, a busy machine's doesn't)
		while p.swing > 0.05: await get_tree().process_frame
		rate[on] = (0.25 - p.swing) / maxf(0.0001, g.time - t0)
		p.swing = 0.0
	print("  swing runs down at %.3f/s (third person) and %.3f/s (first person)" % [rate[true], rate[false]])
	check(absf(rate[true] - rate[false]) < 0.15 * rate[false], "the swing's timing is the same in both views")
	if not g.tp.on: g.tp.toggle()
	await frames(3)
	# riding keeps the rider's own clip
	g.enter_wild(); await frames(6)
	var Mo: Mounts = g.mounts
	var C := Mo.rhc()
	p.coins = 100000
	Mo.build_stable("horse")
	C.horse.append(Mounts.roll("horse")); C.act = C.horse[-1].id
	for r in range(0, 200, 3):
		var ok2 := false
		for a in 16:
			var x2: float = p.x + cos(a / 16.0 * TAU) * r; var z2: float = p.z + sin(a / 16.0 * TAU) * r
			if not g.wild.is_wall(x2, z2) and not g.wild.in_water(x2, z2) and not g.wild.in_water(x2 + 2, z2) and not g.wild.in_water(x2 - 2, z2):
				p.x = x2; p.z = z2; ok2 = true; break
		if ok2: break
	await frames(6)
	Mo.call_mount(); await frames(6)
	await get_tree().create_timer(0.5).timeout
	if Mo.riding():
		var B: Folk = g.tp.body
		p.swing = 0.25; await frames(3)
		check(B._clip == "rider_attack_r", "in the saddle you swing with the rider's clip (%s)" % B._clip)
		check(g.tp.moves == null or g.tp.moves.w < 0.5, "and the attack layer stays out of it")
		p.swing = 0.0
		Mo.dismount(true); await frames(2)
	else: check(false, "riding your horse")
	print("TPMOVETEST ", "OK" if fails == 0 else "FAILED", " (%d failed)" % fails)
	get_tree().quit()
