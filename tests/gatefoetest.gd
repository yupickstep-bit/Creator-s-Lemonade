extends Node
## Who you meet inside a gate (Phase 4, data/gates/foes.json): the theme's own monsters, levels rising with depth,
## elites and their modifiers, each theme's named master in its pack model, minions, phases, and the clear with its
## banner and reward chests. Run: -- --gatefoetest
var g
var fails := 0

func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok: fails += 1

func frames(n: int) -> void:
	for i in n:
		g.player.hp = g.player.max_hp   # the test hunter doesn't die
		await get_tree().process_frame

## its health before its table of attacks makes the fight longer (an ordinary monster's does that too)
func own_hp(e) -> float: return e.max_hp / Strikes.at_level(e.sk_row.get("hp_k", []), g.strikes.lv_of(e), 1.0)


func _ready() -> void:
	g = get_parent()
	await get_tree().process_frame
	var GT: Gates = g.gates
	Saves.delete_slot(4)
	g.new_game(4)
	g.enter_wild()
	await frames(5)
	var p = g.player
	p.x = g.wild.gate.x - 30.0; p.z = g.wild.gate.y
	await frames(3)
	var none := {"red": false, "double": false, "mismatch": false}
	# every theme's master: its own name, its pack model, its element
	for T in GT.TH.themes:
		var m := GT.boss_def(T.id)
		var e: Enemy = g.spawn(m, p.x + 6.0, p.z)
		check(m.name == T.boss and m.boss and e.look != null and e.look.id == T.boss_model, "%s: %s, wearing %s" % [T.id, m.name, e.look.id if e.look else "no model"])
		g.enemies.erase(e); e.queue_free()
	# a rank C Rootwarren: packs, levels, elites, the master
	var Q := GT.debug_spawn("C", "rootwarren", none)
	GT.enter(Q)
	await frames(5)
	var L: Dictionary = GT.D
	var T := GT.theme_info("rootwarren")
	var foes: Array = g.enemies.filter(func(e): return not e.has_meta("gboss"))
	check(foes.all(func(e): return e.m.body in T.enemies), "every monster is one of the Rootwarren's kinds (%d)" % foes.size())
	var el: Array = GT.rank_info("C").enemy_level
	check(foes.all(func(e): return int(e.get_meta("lv")) >= int(el[0]) and int(e.get_meta("lv")) <= int(el[1])), "all within rank C's levels")
	var ok_depth := true
	for e in foes:
		var r = g.dun.room_at(e.x, e.z)
		var want := clampi(int(Q.lv) + floori(int(r.depth) * float(GT.foes().level_per_depth)), int(el[0]), int(el[1]))
		if int(e.get_meta("lv")) != want: ok_depth = false
	check(ok_depth, "deeper rooms hold stronger monsters (level = gate level + depth x %s)" % str(GT.foes().level_per_depth))
	var elites: Array = foes.filter(func(e): return e.has_meta("elite"))
	var rooms_e: int = L.rooms.filter(func(r): return r.kind == "elite").size()
	check(elites.size() == rooms_e and rooms_e >= 1, "an elite in each elite room (%d)" % elites.size())
	var FR: Dictionary = GT.foes().by_rank.C
	check(elites.all(func(e): return e.get_meta("mods").size() >= int(FR.mods[0]) and e.get_meta("mods").size() <= int(FR.mods[1])), "each with %d to %d modifiers" % [FR.mods[0], FR.mods[1]])
	check(elites.all(func(e): return GT.foes().modifiers[e.get_meta("mods")[0]].name in e.m.name), "named for them (%s)" % (elites[0].m.name if not elites.is_empty() else "-"))
	var B: Array = g.enemies.filter(func(e): return e.has_meta("gboss"))
	check(B.size() == 1 and B[0].m.name == "The Sporemother" and B[0].look != null and B[0].look.id == "boss_rootmother", "its master is the Sporemother, in her own model")
	# (it told only the monsters' level: at level 4 the page said "about 1", and a master of level 4 took 66 s to fall)
	check(absi(GT.master_lv(Q, int(Q.rooms) / 2) - int(B[0].get_meta("lv"))) <= 1, "the gate's page tells its level before you go in: about %d, and it is %d (the monsters at the door: %d)" % [GT.master_lv(Q, int(Q.rooms) / 2), int(B[0].get_meta("lv")), int(Q.lv)])
	var rfb := Gates.ref_mon(T, int(B[0].get_meta("lv")))
	var bhp := own_hp(B[0])
	check(bhp <= rfb.x * float(FR.boss_cap[0]) + 0.5 and bhp >= rfb.x * 8.0 and B[0].dmg <= rfb.y * float(FR.boss_cap[1]) + 0.01, "the master is held to %sx an ordinary monster's health and %sx its blows (P3#17: %.0f HP = %.1fx, %.1f a blow = %.1fx)" % [str(FR.boss_cap[0]), str(FR.boss_cap[1]), bhp, bhp / rfb.x, B[0].dmg, B[0].dmg / rfb.y])
	if not elites.is_empty():   # P3#7: the marks sit just above the model's real head, shrink up close and fade out inside 4 m
		var el0 = elites[0]
		var hd: Node3D = el0.get_node_or_null(EliteMarks.HOLDER)
		var top: float = float(el0.look.half_h) * 2.0 * float(GT.foes().elite.size) if el0.look else -1.0
		var ehp := Vector3(el0.x, el0.global_position.y, el0.z)   # the ground it stands on (a raised floor, a floating pod)
		EliteMarks.tick(el0, ehp + Vector3(0.0, 1.3, 1.5), 6.0, 4.0)
		var near_ok: bool = hd != null and not hd.visible
		EliteMarks.tick(el0, ehp + Vector3(0.0, 1.3, 3.0), 6.0, 4.0)
		var mid_s: float = hd.scale.x if hd else 0.0
		EliteMarks.tick(el0, ehp + Vector3(0.0, 1.3, 12.0), 6.0, 4.0)
		check(hd != null and absf(hd.position.y - (top + 0.35)) < 0.01 and near_ok and mid_s < 0.6 and hd.visible and hd.scale.x == 1.0, "an elite's marks sit on its real head (%.2f m), hide up close, stay small at 3 m (x%.2f)" % [top, mid_s])
	var ecap := float(GT.foes().elite.dmg_cap)
	check(elites.all(func(e): return e.dmg <= Gates.ref_mon(T, int(e.get_meta("lv"))).y * ecap + 0.01), "elites hit at most %sx an ordinary monster of their level" % str(ecap))
	var snap: Array = g.enemies.map(func(e): return [e.m.name, snapped(e.x, 0.01), snapped(e.z, 0.01)])
	GT.leave(); await frames(3)
	GT.enter(Q); await frames(3)
	var again: Array = g.enemies.map(func(e): return [e.m.name, snapped(e.x, 0.01), snapped(e.z, 0.01)])
	var same := again.size() == snap.size()
	for i in mini(again.size(), snap.size()):   # the same monsters in the same places (awake ones may take a step in 3 frames)
		same = same and again[i][0] == snap[i][0] and Vector2(again[i][1], again[i][2]).distance_to(Vector2(snap[i][1], snap[i][2])) < 1.5
	check(same, "the same gate fills the same way every time")
	# the modifiers do what they say
	var R0: Dictionary = L.rooms[0]
	var probe := func(mods: Array) -> Enemy:
		var e: Enemy = g.spawn(GT._pick_mon(T, 20, RandomNumberGenerator.new(), false), R0.cx + 0.5, R0.cz + 1.5)
		GT.make_elite(e, mods); e.dormant = true
		return e
	var a: Enemy = probe.call(["armored"]); var plain: Enemy = g.spawn(a.m, R0.cx + 1.5, R0.cz + 1.5)
	a.dormant = false; plain.dormant = false
	var h0 := a.hp; g.hit(a, 100.0, {"name": "ability"}, true); var h1 := plain.hp; g.hit(plain, 100.0, {"name": "ability"}, true)
	check(absf((h0 - a.hp) / maxf(0.001, h1 - plain.hp) - 0.6) < 0.05, "Armored takes 60%% of the damage (%.0f vs %.0f)" % [h0 - a.hp, h1 - plain.hp])
	var rg: Enemy = probe.call(["regenerating"]); rg.aggro = true; rg.dormant = false; rg.hp = rg.max_hp * 0.5
	await frames(30)
	check(rg.hp > rg.max_hp * 0.5, "Regenerating heals itself")
	var sw: Enemy = probe.call(["swift"]); var ref: Enemy = g.spawn(sw.m, R0.cx, R0.cz)
	check(sw.spd > ref.spd * 1.2, "Swift is faster")
	var ex: Enemy = probe.call(["explosive"])
	g.player.x = ex.x + 1.0; g.player.z = ex.z
	var hp0: float = g.player.max_hp; g.player.hp = hp0
	ex.hp = 0.0; g.kill(ex)
	check(g.player.hp < hp0, "Explosive goes off when it dies (%.0f damage)" % (hp0 - g.player.hp))
	for e in [a, plain, rg, sw, ref]:
		if is_instance_valid(e): g.enemies.erase(e); e.queue_free()
	GT.leave(); await frames(3)
	# rank B: minions; rank A: a second phase; rank S: three phases
	for rk in ["B", "A", "S"]:
		p.x += 200.0
		await frames(2)
		var QR := GT.debug_spawn(rk, "ember_foundry", none)
		GT.enter(QR); await frames(3)
		var bs: Enemy = g.enemies.filter(func(e): return e.has_meta("gboss"))[0]
		var FRk: Dictionary = GT.foes().by_rank[rk]
		var rfk := Gates.ref_mon(GT.theme_info("ember_foundry"), int(bs.get_meta("lv")))
		check(own_hp(bs) <= rfk.x * float(FRk.boss_cap[0]) + 0.5 and bs.dmg <= rfk.y * float(FRk.boss_cap[1]) + 0.01, "rank %s: Kaldrek has %.0f HP (%.1fx an ordinary monster) and %.1f a blow (%.1fx)" % [rk, own_hp(bs), own_hp(bs) / rfk.x, bs.dmg, bs.dmg / rfk.y])
		GT.debug_to_boss(); bs.dormant = false; bs.aggro = true
		bs.set_meta("gmin_t", 0.0)
		await frames(3)
		var adds: int = g.enemies.filter(func(e): return e.has_meta("gadd")).size()
		check(adds >= int(FRk.minions.n), "rank %s: the master calls minions (%d)" % [rk, adds])
		var PH: Array = FRk.phases
		var d0 := bs.dmg
		for i in PH.size():
			bs.hp = bs.max_hp * (float(PH[i]) - 0.01)
			await frames(2)
		check(int(bs.get_meta("gph")) == PH.size(), "rank %s: %d phase%s past the first" % [rk, PH.size(), "" if PH.size() == 1 else "s"])
		if PH.size() > 0: check(bs.dmg > d0 and GT.banner.contains("phase"), "rank %s: each phase angrier, with a banner" % rk)
		bs.hp = 0.0
		await frames(4)
		check(QR.state == "cleared" and GT.banner == "GATE CLEARED", "rank %s: GATE CLEARED" % rk)
		check(g.pickups.filter(func(q): return q.kind == "chest" and str(q.get("gchest", "")).begins_with("rw_")).size() == int(FRk.reward_chests), "rank %s: %d reward chests in the master's hall" % [rk, FRk.reward_chests])
		await frames(4)
		check(g.enemies.filter(func(e): return e.has_meta("gadd")).is_empty(), "rank %s: its minions fall with it" % rk)
		GT.leave(); await frames(3)
	Saves.delete_slot(4)
	print("GATEFOETEST OK (0 failed)" if fails == 0 else "GATEFOETEST FAILED (%d failed)" % fails)
	get_tree().quit()
