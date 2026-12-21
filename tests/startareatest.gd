extends Node
## The gentle start round Aldmoor (scripts/start_area.gd, data/start_area.json): the wild level is low by town and
## rises with distance to the land's own level (far out and in other lands nothing changes), the wild's spawner puts
## only gentle kinds near town and no element kinds (the Bog Slime) or elders nearer than plain_r, the plains lake
## nearest Aldmoor is safe for a new character, and its water monsters are small and few.
## Run: -- --startareatest
var g
var fails = 0

func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok: fails += 1


func frames(n: int) -> void:
	for i in n: await get_tree().process_frame


static func old_level(x: float, z: float) -> int:
	var bk := Wild.land_at(x, z)
	return int(Wild.WLV[bk]) + mini(15, int(Vector2(x - Wild.WC, z - Wild.WC).length() / 150.0))


## the wild spawner's pool at (x, z), as Game.wild_tick builds it
func pool_at(x: float, z: float) -> Array:
	var lv := Wild.level_at(x, z); var bk := Wild.land_at(x, z)
	var B: Dictionary = Wild.WBIO[bk if bk != "sea" else "plains"]
	return DB.MONS.filter(func(m): return not m.get("boss", false) and int(m.get("minF", 1)) <= max(1, lv) and m.body in B.bodies and not (m.get("el", "") in B.noel) and StartArea.pool_ok(m, x, z))


func _ready() -> void:
	g = get_parent()
	await get_tree().process_frame
	Saves.delete_slot(5)
	g.new_game(5)
	g.talk_ui.no_intros = true
	await frames(3)
	var C := StartArea.C()
	var c := StartArea.centre()
	check(not C.is_empty() and (C.lands as Array).has("plains"), "data/start_area.json loads")
	check(c.x > Wild.KX and c.x < Wild.KX + 80 and c.y > Wild.KZ and c.y < Wild.KZ + 80, "it is measured from the middle of Aldmoor")
	# ---- the level by distance
	var gate: Vector2 = g.wild.gate
	check(Wild.level_at(gate.x - 5.0, gate.y) == int(C.lv0), "level %d outside the West Gate (was %d)" % [Wild.level_at(gate.x - 5.0, gate.y), old_level(gate.x - 5.0, gate.y)])
	var rises := true; var never_above := true; var lines := []
	for dir in [Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1), Vector2(1, 0), Vector2(-0.7, 0.7)]:
		var last := 0
		for d in range(60, 1600, 40):
			var q: Vector2 = c + dir.normalized() * float(d)
			if not StartArea.in_lands(Wild.land_at(q.x, q.y)): break
			var lv := Wild.level_at(q.x, q.y)
			if lv < last: rises = false
			if lv > old_level(q.x, q.y): never_above = false
			last = lv
			if dir == Vector2(-1, 0) and d % 200 == 60: lines.append("%dm:%d(was %d)" % [d, lv, old_level(q.x, q.y)])
	print("  west: ", ", ".join(lines))
	check(rises, "the level only rises as you go out")
	check(never_above, "and never above the land's own level")
	var far_same := true
	for d in [1500.0, 2000.0, 2600.0]:
		var q: Vector2 = c + Vector2(-1, 0.3).normalized() * d
		if Wild.level_at(q.x, q.y) != old_level(q.x, q.y): far_same = false; print("  far differs at ", d)
	check(far_same, "far out the plains keep their own levels")
	var other_same := true; var n_other := 0
	for i in 400:
		var q := Vector2(randf_range(0.0, Wild.WC * 2.0), randf_range(0.0, Wild.WC * 2.0))
		var bk := Wild.land_at(q.x, q.y)
		if StartArea.in_lands(bk) or bk.begins_with("orr_") or Wild.NEWC.has(bk): continue
		n_other += 1
		if Wild.level_at(q.x, q.y) != old_level(q.x, q.y): other_same = false
	check(other_same and n_other > 20, "the other lands keep their levels (%d spots)" % n_other)
	# ---- who spawns near town
	var gentle: Array = C.gentle_bodies
	var ok_gentle := true; var ok_plain := true; var nonempty := true; var n := 0
	for i in 300:
		var a := randf() * TAU; var r := randf_range(60.0, float(C.plain_r) - 5.0)
		var q: Vector2 = c + Vector2(cos(a), sin(a)) * r
		if not StartArea.in_lands(Wild.land_at(q.x, q.y)): continue
		var P := pool_at(q.x, q.y)
		n += 1
		if P.is_empty(): nonempty = false
		for m in P:
			if str(m.el) != "" or m.get("elder", false): ok_plain = false
			if r < float(C.gentle_r) and not gentle.has(m.body): ok_gentle = false
	check(nonempty, "near town there is always something to fight (%d spots)" % n)
	check(ok_gentle, "inside %d m only gentle kinds (rats, goblins, gnomes, kobolds, bats, slimes, beetles, shrooms)" % int(C.gentle_r))
	check(ok_plain, "inside %d m no element kinds (no Bog Slimes) and no elders" % int(C.plain_r))
	var far_bog := false
	for i in 300:
		var a := randf() * TAU
		var q: Vector2 = c + Vector2(cos(a), sin(a)) * 1300.0
		if Wild.land_at(q.x, q.y) != "plains": continue
		if pool_at(q.x, q.y).any(func(m): return str(m.name).begins_with("Bog ")): far_bog = true; break
	check(far_bog, "further out the Bog Slimes and the other element kinds still come")
	# ---- the plains lake nearest Aldmoor
	var lake := Vector2.INF
	for d in range(60, 900, 6):
		for k in 72:
			var q: Vector2 = c + Vector2(cos(k * TAU / 72.0), sin(k * TAU / 72.0)) * float(d)
			if Wild.land_at(q.x, q.y) != "plains" or not g.wild.in_water(q.x, q.y): continue
			var open := true   # a real lake, not a ditch: water all round for 6 m
			for j in 8:
				var o := q + Vector2(cos(j * TAU / 8.0), sin(j * TAU / 8.0)) * 6.0
				if not g.wild.in_water(o.x, o.y): open = false; break
			if open: lake = q; break
		if lake != Vector2.INF: break
	check(lake != Vector2.INF, "found the plains lake nearest Aldmoor")
	if lake != Vector2.INF:
		# a dry spot on its shore
		var shore := lake
		for k in 40:
			var q: Vector2 = lake + (c - lake).normalized() * float(k)
			if not g.wild.in_water(q.x, q.y): shore = q; break
		var d0 := StartArea.dist(shore.x, shore.y)
		var lv := Wild.level_at(shore.x, shore.y)
		print("  lake shore %.0f m from Aldmoor, level %d (was %d)" % [d0, lv, old_level(shore.x, shore.y)])
		var P := pool_at(shore.x, shore.y)
		check(not P.any(func(m): return str(m.name).begins_with("Bog ")), "no Bog Slimes by the lake")
		var worst := 0.0
		for m in P: worst = maxf(worst, float(m.dmg) * DB.diffd(lv))
		var p = g.player
		print("  hardest blow there: %.1f against your %d health" % [worst, roundi(p.max_hp)])
		check(worst <= p.max_hp * 0.12, "a new character takes 9+ of the hardest blows there (%.1f of %d)" % [worst, roundi(p.max_hp)])
		# the real spawner on the shore
		g.enter_wild(shore)
		await frames(6)
		var names := {}; var top := 0
		for i in 120:
			g.wild_spawn_t = 0.0
			g.wild_tick(0.05)
			for e in g.enemies:
				if e.has_meta("wild"): names[e.m.name] = true; top = maxi(top, int(e.get_meta("lv")))
		print("  spawned: ", ", ".join(names.keys()), " (top level %d)" % top)
		check(not names.is_empty(), "the spawner works there")
		check(not names.keys().any(func(k): return str(k).begins_with("Bog ")), "and puts no Bog Slime there")
		check(top <= Wild.level_at(shore.x, shore.y) + 2, "nothing far above the shore's level")
		check(not names.keys().any(func(k): return str(k).begins_with("Alpha ")) or d0 >= float(C.gentle_r), "no Alphas this close to town")
		# its water monsters
		for e in g.enemies.duplicate():
			g.enemies.erase(e); e.queue_free()
		await frames(1)
		var p2 = g.player
		p2.x = lake.x; p2.z = lake.y; p2.swim = true
		var aq := {}
		for i in 40:
			g.myth.aq_t = 0.0
			g.myth.aqua_tick(0.1)
			p2.swim = true
			for e in g.enemies:
				if e.has_meta("aq"): aq[str(e.get_meta("aq"))] = true
		var n_aq: int = g.enemies.filter(func(e): return e.has_meta("aq")).size()
		print("  in the lake: ", ", ".join(aq.keys()), " (%d at once)" % n_aq)
		check(aq.keys().all(func(k): return (C.aqua_kinds as Array).has(k)), "only small water monsters near town (no serpents, sharks or eels)")
		check(n_aq <= int(C.aqua_max), "and few at once (%d)" % n_aq)
	Saves.delete_slot(5)
	print("STARTAREATEST ", "OK" if fails == 0 else "FAILED", " (%d failed)" % fails)
	get_tree().quit()
