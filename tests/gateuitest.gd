extends Node
## The gates' UI and progression (Phase 7): the room count and the master's marks on the HUD, the clear screen
## (time, kills, loot), the Journal's Gates page, and the gate achievements. Run: -- --gateuitest
var g
var fails := 0

func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok: fails += 1

func frames(n: int) -> void:
	for i in n:
		g.player.hp = g.player.max_hp
		await get_tree().process_frame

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
	for a in GT.R.achievements:
		check(g.quests.ACH.any(func(x): return x[0] == a[0] and x[4] == int(a[4])), "achievement: %s (%s)" % [a[1], a[2]])
	var life0 := int(g.life.get("gates", 0))   # life totals are shared by every save on this computer
	var pts0 := int(g.quests.gd().pts); var rank0: int = g.quests.rank()
	var Q := GT.debug_spawn("S", "riftbreach", none)
	GT.enter(Q)
	await frames(4)
	var N: int = GT.D.rooms.size()
	check(GT.title().begins_with("Rank S Gate · The Riftbreach") and GT.title().contains("rooms 1/%d" % N), "the HUD counts rooms: %s" % GT.title())
	var r1: Dictionary = GT.D.rooms[1]
	p.x = r1.cx + 0.5; p.z = r1.cz + 0.5
	await frames(3)
	check(GT.title().contains("rooms 2/%d" % N) and Q.been.size() == 2, "a new room counts once (%d of %d)" % [Q.been.size(), N])
	await frames(5)
	check(Q.been.size() == 2, "and only once")
	check(GT.phase_marks() == GT.foes().by_rank.S.phases and GT.phase_marks().size() == 2, "the master's bar is notched at its phases %s" % str(GT.phase_marks()))
	check(GT.card_t <= 0.0, "no clear screen yet")
	# a few kills, then the master
	var some: Array = g.enemies.filter(func(e): return e.has_meta("gkey") and not e.has_meta("gboss")).slice(0, 3)
	for e in some: e.dormant = false; e.aggro = true; g.hit(e, 1.0e12, {"name": "ability"}, true)
	await frames(3)
	await get_tree().create_timer(1.2).timeout
	var boss = g.enemies.filter(func(e): return e.has_meta("gboss"))[0]
	GT.debug_to_boss(); await frames(2)
	boss.dormant = false; boss.aggro = true; g.hit(boss, 1.0e12, {"name": "ability"}, true)
	await frames(4)
	check(Q.state == "cleared" and GT.card_t > 0.0 and is_same(GT.card, Q), "the master falls: the clear screen comes up")
	var L: Array = GT.card_lines(Q, GT.stats(Q), N, Q.been.size())
	var txt: String = "\n".join(L.map(func(l): return l[0]))
	print(txt)
	check(txt.contains("Rank S Gate · The Riftbreach") and txt.contains("Kills 4") and txt.contains("Time 0:0") and float(Q.stats.t) >= 1.0, "it shows the gate, the time and the kills")
	check(txt.contains("Coins +") and int(Q.stats.coins) > 0 and txt.contains("Sovereign Gate Heart ×") and txt.contains("Riftshard ×"), "the coins, EXP and materials it paid")
	check(txt.contains("First Rank S clear") and txt.contains("First time through The Riftbreach"), "and the first clears")
	check(GT.phase_marks().is_empty(), "no marks once the master is gone")
	g.hints.cur = "gate"; g.hints.t = 0.0
	check(not g.hints.playing() and not g.hints.plate_rect(g.hud.size).has_area(), "a tip waits while the clear screen is up: it lay across its last line")
	var card := GT.card_t; GT.card_t = 0.0
	check(g.hints.plate_rect(g.hud.size).has_area(), "and stands there once it is gone"); GT.card_t = card; g.hints.cur = ""
	var want_pts := roundi(int(GT.rank_info("S").guild_pts) * float(GT.R.guild.first_pair_mul))
	check(int(g.quests.gd().pts) - pts0 == want_pts and txt.contains("Guild points +%d" % want_pts), "a first Rank S Riftbreach pays %d Guild points" % want_pts)
	check(g.quests.rank() > rank0, "and your Hunter rank rises: %s to %s" % [Quests.GR[rank0], Quests.GR[g.quests.rank()]])
	check(int(g.life.get("gates", 0)) == life0 + 1 and int(g.life.get("gateS", 0)) == 1, "gate clears count toward the achievements")
	var t_clear := float(Q.stats.t)
	await frames(10)
	check(float(Q.stats.t) == t_clear, "the clock stops at the clear")
	# the Journal's page, inside and out
	g.book.open("journal"); g.book.tab = "gates"
	await frames(3)
	check(g.book._h > 100.0, "the Journal has a Gates page (%d high)" % int(g.book._h))
	g.book.close()
	GT.leave(); await frames(3)
	var LS: Dictionary = GT.S().last
	check(LS.rank == "S" and int(LS.stats.kills) == 4 and int(LS.been) == Q.been.size(), "the last clear is kept for the Journal once you are out")
	check(GT.card_t > 0.0, "the clear screen is still up as you step out")
	g.book.open("journal"); g.book.tab = "gates"
	await frames(3)
	check(g.book._h > 100.0, "and the page draws out in the wild too")
	g.book.close()
	g.save_now()
	var pr := Saves.load_prog(4)
	check(pr.gate.last.rank == "S" and int(pr.gate.last.stats.kills) == 4, "it is saved")
	# an old save's gate record (no tally, no room list) is fine
	var Q2 := GT.debug_spawn("E", "rootwarren", none)
	Q2.erase("gen")
	GT.enter(Q2); await frames(4)
	check(GT.title().contains("rooms 1/"), "a gate from before this update still opens and counts")
	# Guild points: a theme's first clear at a rank pays double, the next one once
	var e_pts := int(GT.rank_info("E").guild_pts)
	var gp := int(g.quests.gd().pts)
	var b2 = g.enemies.filter(func(e): return e.has_meta("gboss"))[0]
	b2.dormant = false; b2.aggro = true; g.hit(b2, 1.0e12, {"name": "ability"}, true)
	await frames(4)
	check(int(g.quests.gd().pts) - gp == e_pts * 2, "a first Rank E Rootwarren pays %d Guild points" % (e_pts * 2))
	GT.leave(); await frames(2)
	var Q3 := GT.debug_spawn("E", "rootwarren", none)
	GT.enter(Q3); await frames(4)
	gp = int(g.quests.gd().pts)
	var b3 = g.enemies.filter(func(e): return e.has_meta("gboss"))[0]
	b3.dormant = false; b3.aggro = true; g.hit(b3, 1.0e12, {"name": "ability"}, true)
	await frames(4)
	check(int(g.quests.gd().pts) - gp == e_pts, "the second one pays %d" % e_pts)
	GT.leave(); await frames(2)
	g.life.gates = 10
	await get_tree().create_timer(1.3).timeout
	await frames(2)
	check(g.quests.ach().has("gates") and g.quests.ach().has("gateS"), "Gate Hunter and Sovereign's End unlock")
	Saves.delete_slot(4)
	print("GATEUITEST OK (0 failed)" if fails == 0 else "GATEUITEST FAILED (%d failed)" % fails)
	get_tree().quit()
