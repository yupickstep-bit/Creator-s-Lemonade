extends Node
## Gate breaks (Phase 6, ranks.json "break"): a gate left to run out of time breaks, its theme's monsters come out
## around it a few at a time, the count is kept in the save, killing them all pays a reward, the setting turns
## breaks off, and a cleared gate never breaks. Run: -- --gatebreaktest
var g
var fails := 0

func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok: fails += 1

func frames(n: int) -> void:
	for i in n:
		g.player.hp = g.player.max_hp
		await get_tree().process_frame

## the monsters come out a few metres from you: a level 1 body can die to eight of them in one frame, and dying
## sends you to town and clears them (that was the flake: 0 monsters out, then a hang). The test is about the break,
## not surviving it, so you can't fall. It runs before the game each frame (recompute or a level-up can lower max_hp).
var shield := false
func _process(_dt: float) -> void:
	if shield and g != null and g.player != null: g.player.max_hp = 1e9; g.player.hp = 1e9

func mine(q: Dictionary) -> Array:
	return g.enemies.filter(func(e): return str(e.get_meta("gbreak", "")) == q.id)

func _ready() -> void:
	g = get_parent()
	process_priority = -100
	await get_tree().process_frame
	var GT: Gates = g.gates
	Saves.delete_slot(4)
	g.new_game(4)
	g.enter_wild()
	await frames(5)
	var p = g.player
	shield = true
	GT.rng.seed = 4242; seed(4242)
	p.x = g.wild.gate.x - 30.0; p.z = g.wild.gate.y
	await frames(3)
	Settings.S.gateBreaks = true
	var BK: Dictionary = GT.R["break"]
	var none := {"red": false, "double": false, "mismatch": false}
	var Q := GT.debug_spawn("D", "rootwarren", none)
	await frames(3)
	check(GT.built.has(Q.id), "a rank D gate stands open")
	var f0: int = g.floor_n
	GT.S().t = float(Q.t1) + 1.0
	await frames(2)
	var want := int(BK.count.D)
	check(Q.state == "broken" and int(Q.brk_left) == want and int(Q.brk_total) == want, "its time runs out unbeaten: it breaks, %d monsters to come" % want)
	check(GT.banner == "GATE BREAK" and g.msgs.any(func(m): return str(m.t).contains("has broken")), "with a warning and a banner")
	check(GT.open_gates().all(func(q): return q.id != Q.id) and GT.broken_gates().any(func(q): return q.id == Q.id), "it is no longer an open gate; the map marks it as a break")
	for i in 900:   # by frames, not the clock: a slow machine still gets its spawns
		if mine(Q).size() >= mini(int(BK.alive), want): break
		await frames(1)
	await frames(30)
	var A := mine(Q)
	var T := GT.theme_info("rootwarren")
	check(A.size() == mini(int(BK.alive), want) and A.all(func(e): return e.m.body in T.enemies), "%d of the Rootwarren's monsters are out at once (never more than %d)" % [A.size(), BK.alive])
	if A.is_empty():   # nothing to go on with: stop here rather than hang on an index error, and say why
		print("  none out: in the wild %s, %.0f m from the gate, hp %.0f, enemies %d, game over %s" % [g.in_wild, Vector2(p.x - Q.x, p.z - Q.z).length(), p.hp, g.enemies.size(), g.over])
		print("GATEBREAKTEST FAILED (%d failed)" % fails); get_tree().quit(); return
	check(A.all(func(e): var d := Vector2(e.x - Q.x, e.z - Q.z).length(); return d <= float(BK.ring[1]) + 12.0) and A.all(func(e): return not e.has_meta("wild")), "around where the gate stood, and not the wild's own monsters")
	check(A.all(func(e): return int(e.get_meta("lv")) == int(Q.lv)), "at the gate's level (%d)" % int(Q.lv))
	check(GT.brk_near.get("id", "") == Q.id, "the HUD counts them down while you are near")
	check(g.roads._foe_of({"war": ""}, A[0]), "guards and soldiers will fight them")
	# kills count down; the count is saved; walking away puts them away without counting
	g.hit(A[0], 1.0e12, {"name": "ability"}, true); await frames(3)
	check(int(Q.brk_left) == want - 1, "a kill lowers the count (%d left)" % int(Q.brk_left))
	g.save_now()
	var pr := Saves.load_prog(4)
	var sq: Dictionary = pr.gate.list.filter(func(x): return x.id == Q.id)[0]
	check(sq.state == "broken" and int(sq.brk_left) == want - 1, "the break and its count are saved")
	var px: float = p.x
	p.x += float(BK.far) + 20.0
	await frames(3)
	check(mine(Q).is_empty() and int(Q.brk_left) == want - 1 and GT.brk_near.is_empty(), "far away its monsters are put away; the count stays")
	p.x = px
	await frames(3)
	# kill them all
	var gp0 := int(g.quests.gd().pts)
	var guard := 0
	while Q.state == "broken" and guard < 400:
		guard += 1
		for e in mine(Q): g.hit(e, 1.0e12, {"name": "ability"}, true)
		await get_tree().create_timer(float(BK.spawn_every_s) + 0.05).timeout
		await frames(2)
	var core: String = Gates.loot_data().by_rank.D.core
	check(Q.state == "quelled" and int(Q.brk_left) == 0, "the last one down: the break is quelled")
	check(int(g.quests.gd().pts) - gp0 == roundi(int(GT.rank_info("D").guild_pts) * float(GT.R.guild.break_mul)), "for half a Rank D gate's Guild points (+%d)" % (int(g.quests.gd().pts) - gp0))
	check(int(g.player.mats.get(core, 0)) >= 1 + GT.rank_index("D") and GT.banner == "BREAK QUELLED", "and pays its reward (%d Gatestone)" % int(g.player.mats.get(core, 0)))
	await frames(3)
	check(mine(Q).is_empty() and GT.broken_gates().all(func(q): return q.id != Q.id), "nothing more comes through")
	# a cleared gate never breaks
	var Q2 := GT.debug_spawn("E", "rootwarren", none)
	Q2.state = "cleared"
	GT.S().t = float(Q2.t1) + 1.0
	await frames(3)
	check(Q2.state == "cleared", "a cleared gate doesn't break")
	# the setting: off, an expiring gate just closes, and a standing break scatters
	var Q3 := GT.debug_spawn("E", "rootwarren", none)
	GT.S().t = float(Q3.t1) + 1.0
	await frames(2)
	check(Q3.state == "broken", "another break")
	for i in 900:
		if not mine(Q3).is_empty(): break
		await frames(1)
	var out3 := mine(Q3).size()
	Settings.S.gateBreaks = false
	await frames(3)
	check(Q3.state == "gone" and out3 > 0 and mine(Q3).is_empty(), "the setting switched off: the break scatters, its %d monsters with it" % out3)
	var Q4 := GT.debug_spawn("E", "rootwarren", none)
	GT.S().t = float(Q4.t1) + 1.0
	await frames(3)
	check(Q4.state == "gone", "and with breaks off a gate just closes")
	Settings.S.gateBreaks = true
	# an unanswered break fades in the end
	var Q5 := GT.debug_spawn("E", "rootwarren", none)
	GT.S().t = float(Q5.t1) + 1.0
	await frames(2)
	GT.S().t = float(Q5.brk_t0) + float(BK.fade_s) + 1.0
	await frames(3)
	check(Q5.state == "broken", "a break doesn't fade while you are fighting it")
	p.x += float(BK.far) + 20.0
	await frames(3)
	check(Q5.state == "gone", "left alone, a break scatters after %d minutes" % int(float(BK.fade_s) / 60.0))
	check(g.floor_n == f0 or g.floor_n == Wild.level_at(p.x, p.z), "the wild's own monster level is left alone")
	Saves.delete_slot(4)
	print("GATEBREAKTEST OK (0 failed)" if fails == 0 else "GATEBREAKTEST FAILED (%d failed)" % fails)
	get_tree().quit()
