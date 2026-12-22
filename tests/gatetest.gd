extends Node
## Ranked gates, Phase 2 (scripts/gates.gd): data, rank spread, seeds, spawning rules, portals, the prompt and its
## warning, expiry, and saving. Run: -- --gatetest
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
	Saves.delete_slot(4)
	g.new_game(4)
	var GT: Gates = g.gates
	# data
	check(GT.RANKS == ["E", "D", "C", "B", "A", "S"], "six ranks, E to S (%s)" % str(GT.RANKS))
	check(GT.TH.get("themes", []).size() == 6, "six themes with art")
	check(GT.land_rank(5) == "E" and GT.land_rank(15) == "D" and GT.land_rank(60) == "A" and GT.land_rank(120) == "S", "a land's rank comes from its level; past 95 is S")
	# the spread: 10,000 gates on rank-C land follow the weights
	var dice := RandomNumberGenerator.new(); dice.seed = 1234
	var w := GT.weights("C"); var tot := 0.0
	for v in w: tot += v
	var cnt := {}
	for i in 10000:
		var r := GT.pick_rank("C", dice); cnt[r] = int(cnt.get(r, 0)) + 1
	var worst := 0.0
	for i in GT.RANKS.size():
		worst = maxf(worst, absf(float(cnt.get(GT.RANKS[i], 0)) / 10000.0 - w[i] / tot))
	check(worst < 0.02, "10,000 gates match the rank weights (worst gap %.3f)" % worst)
	check(int(cnt.get("C", 0)) > int(cnt.get("E", 0)) and int(cnt.get("C", 0)) > int(cnt.get("S", 0)), "the land's own rank is the most common there")
	var tcount := {}
	for i in 2000: var t := GT.pick_theme("E", "forest", dice); tcount[t] = int(tcount.get(t, 0)) + 1
	check(int(tcount.get("rootwarren", 0)) > 1000, "in the forest, the Rootwarren is the usual theme (%d/2000)" % int(tcount.get("rootwarren", 0)))
	check(not tcount.has("riftbreach"), "the Riftbreach never opens below rank S")
	# out into the wild: the first gates open on their own
	g.enter_wild()
	check(g.veil.visible, "you step out through a moment of dark")
	g.turns = 1
	check(g.turn() and not g.turn(), "one big thing may be built a frame")
	g.turns = 99
	for i in 1200:   # (their places are looked for one a frame, on ground the workers make)
		if GT._more == 0 and GT.S().get("first_done", false): break
		await frames(1)
	var G := GT.S()
	var open := GT.open_gates()
	for i in 300:
		if not g.veil.visible: break
		await frames(1)
	check(not g.veil.visible, "and the dark is gone again")
	check(open.size() >= 1 and open.size() <= int(GT.R.spawn.max_active), "gates open in the wild (%d)" % open.size())
	var ok_spots := true
	for q in open:
		var t: int = g.wild.tile(floori(q.x), floori(q.z))
		if not (t in GT.R.spawn.ground.map(func(v): return int(v))): ok_spots = false
		if Vector2(q.x - g.wild.gate.x, q.z - g.wild.gate.y).length() < float(GT.R.spawn.town_gate_clear): ok_spots = false
		if g.realm_world.safe(q.x, q.z) or Wild.land_at(q.x, q.z) == "sea": ok_spots = false
		for o in open:
			if o != q and Vector2(o.x - q.x, o.z - q.z).length() < float(GT.R.spawn.min_gap): ok_spots = false
	check(ok_spots, "each on open ground, clear of the town, the kingdoms, the sea and each other")
	var there := 0; var beside := 0; var tried := 0   # (how thick the plants stand round the town differs from world to world)
	for i in 200:
		var c := GT._cast(g.player.x, g.player.z, GT.R.spawn); var s := GT._settle(c, GT.R.spawn)
		if s == Vector2.INF: continue
		tried += 1; there += GT.plants_near(c.x, c.y, 3.3, 2.4); beside += GT.plants_near(s.x, s.y, 3.3, 2.4)
		if tried >= 12: break
	check(tried > 0 and beside * 3 <= there, "each steps aside to where little grows through its stone base (%d plants at %d places, %d had it stayed)" % [beside, tried, there])
	check(open.all(func(q): return q.seed == (hash([int(G.seed), q.id]) & 0x7FFFFFFF)), "each gate's seed comes from the world's gate seed and its id (rebuildable)")
	check(open.all(func(q): return GT.rank_info(q.rank).enemy_level[0] <= q.lv and q.lv <= GT.rank_info(q.rank).enemy_level[1]), "monster levels sit in each rank's range")
	# on a slope: the stone's top is level with the highest ground round it, its foot below the lowest, no grass through it
	var sl := Vector2.ZERO; var rise := 0.0
	for j in 60: for i in 60:
		var lx := int(g.player.x) / Wild.LAT - 30 + i; var lz := int(g.player.z) / Wild.LAT - 30 + j; var a := Wild.lat_raw(lx, lz); var b := Wild.lat_raw(lx + 1, lz)
		if absf(a.x - b.x) > rise and a.y + b.y == 0.0: rise = absf(a.x - b.x); sl = Vector2(lx * Wild.LAT + 2.5, lz * Wild.LAT + 0.5)
	var SQ := {"id": "slope", "x": sl.x, "z": sl.y, "shown": "S", "rank": "S", "theme": "rootwarren", "red": false, "double": false, "mismatch": false, "state": "open", "lv": 80, "seed": 1}
	GT.build(SQ); var SN: Node3D = GT.built["slope"]; var hid := 0; var low := 99.0
	for i in 24:
		var sw := sl + Vector2.from_angle(i * TAU / 24.0) * (1.5 if i % 2 == 0 else 2.0) * 1.8; var gh := Wild.gy(sw.x, sw.y); hid += int(i % 2 == 0 and gh > SN.position.y + 0.1); low = minf(low, gh)
	var foot := 0.0
	for mi in SN.get_children(): if mi is MeshInstance3D and mi.mesh is CylinderMesh: foot = minf(foot, SN.position.y + mi.position.y - mi.mesh.height / 2.0 - low)
	check(rise > 0.3 and hid == 0 and foot < 0.0, "on a slope its stone shows all round (%.1f m of rise, %d of 24 under, foot %.2f)" % [SN.position.y - low, hid, foot])
	check(g.wild.bare.has(int(sl.y) * Wild.WSIZE + int(sl.x)), "and no grass grows through it")
	GT.unbuild("slope")
	# one right beside you: its portal, the prompt, the page
	var p = g.player
	p.x = g.wild.gate.x - 30.0; p.z = g.wild.gate.y   # away from Aldmoor's own gate, whose G comes first
	var Q := GT.debug_spawn("D", "rootwarren", {"red": false, "double": false, "mismatch": false})
	await frames(3)
	check(GT.built.has(Q.id), "its portal stands beside you")
	p.x = Q.x; p.z = Q.z + 1.0
	await frames(3)
	check(GT.near_gate != null and GT.near_gate.id == Q.id, "walking up to it: the [G] prompt")
	g.interact()
	await frames(3)
	check(g.stations.visible and g.stations.mode == "gate" and GT.ui.id == Q.id, "G opens its page")
	check(GT.warn(Q), "a Rank D gate warns an F-rank hunter (two ranks above)")
	var QE := GT.make_gate(Q.x + 300.0, Q.z, "E", "drowned_crypt", {"red": false, "double": false, "mismatch": false})
	check(not GT.warn(QE), "a Rank E gate doesn't (one rank above)")
	g.stations.act("gateleave", Q.id)
	check(not g.stations.visible, "'Leave it be' closes the page")
	check(Q.state == "open", "and the gate stays open (stepping through: --gatedungeontest)")
	var QM := GT.make_gate(Q.x - 300.0, Q.z, "C", "", {"red": false, "double": false, "mismatch": true})
	check(QM.shown == "D" and QM.rank == "C", "a mismatched gate shows one rank lower than it is")
	# saving keeps every gate (shared by the slot's characters)
	var ids := GT.open_gates().map(func(q): return q.id)
	g.save_now()
	var pr := Saves.load_prog(4)
	check(pr.get("gate", {}).get("list", []).size() >= ids.size(), "open gates are saved")
	g.to_title(); g.continue_game(4)
	await frames(5)
	if not g.in_wild: g.enter_wild(Vector2(Q.x, Q.z + 1.0))
	await frames(3)
	check(GT.open_gates().map(func(q): return q.id) == ids, "and come back on load (%d)" % ids.size())
	# time runs out: the gate closes and its portal goes
	var Q2: Dictionary = GT.open_gates().filter(func(q): return q.id == Q.id)[0] if GT.open_gates().any(func(q): return q.id == Q.id) else {}
	if not Q2.is_empty():
		p.x = Q2.x; p.z = Q2.z + 1.0
		await frames(3)
		Settings.S.gateBreaks = false   # with breaks off a gate just closes (breaks: --gatebreaktest)
		GT.S().t = float(Q2.t1) + 1.0
		await frames(3)
		check(Q2.state == "gone" and GT.open_gates().all(func(q): return q.id != Q2.id), "when its time is up the gate closes")
		await get_tree().create_timer(1.6).timeout
		check(not GT.built.has(Q2.id), "and its portal is gone")
	else:
		check(false, "the test gate survived the reload")
	# a Phase-2 gate that runs out never hurts you (breaks come later)
	check(g.player.hp > 0, "nothing bad comes of an expired gate yet")
	# an old save with no gate key loads and gets an empty, working state
	g.prog.erase("gate")
	var S0 := GT.S()
	check(S0.list.is_empty() and S0.has("seed"), "an old save without gates starts with none")
	# home: portals are put away
	p.x = g.wild.gate.x - 1.0; p.z = g.wild.gate.y
	g.interact()
	check(g.in_town and GT.built.is_empty(), "back in Aldmoor, the portals are put away")
	Saves.delete_slot(4)
	print("GATETEST OK (0 failed)" if fails == 0 else "GATETEST FAILED (%d failed)" % fails)
	get_tree().quit()
