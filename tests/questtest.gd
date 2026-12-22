extends Node
## the Adventurers' Guild, quests and bounties, the journal, achievements and the bestiary. Run: -- --questtest
var g
var fails := 0

func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok: fails += 1

func _ready() -> void:
	g = get_parent()
	await get_tree().process_frame
	Saves.delete_slot(5)
	g.new_game(5)
	var p = g.player; var Q: Quests = g.quests; var B = g.book
	# the guild in Aldmoor
	var gs = g.town.stations.filter(func(s): return s.key == "guild" and s.n != "the guild board")   # the Adventurers' Hall's board opens it too
	check(gs.size() == 1, "a Guild Master in Aldmoor")
	p.x = gs[0].x; p.z = gs[0].z
	g.interact()
	check(B.visible and B.tab == "guild" and B.at_guild, "the guild opens at the Guild Master")
	var board: Array = Q.board()
	check(board.size() == 6 and board.all(func(q): return q.coins > 0 and q.pts > 0 and q.txt != ""), "six quests on the board")
	check(Q.rank() == 0, "you start at rank F")
	# a slaying quest
	Q.gd().board = [Q.make_quest(0)]
	var q: Dictionary = Q.gd().board[0]
	while q.t != "slay":
		Q.gd().board = [Q.make_quest(0)]; q = Q.gd().board[0]
	B.act("accept", 0)
	check(Q.gd().q.size() == 1 and Q.jr().has("guild"), "accepted (and the Guild is in your journal)")
	B.close()
	var mm: Array = DB.MONS.filter(func(m): return m.body == q.body and not m.get("boss", false))
	for i in q.n:
		var e = g.spawn(mm[0], p.x + 20, p.z); e.hp = 0.0
	for i in 3: await get_tree().process_frame
	check(q.have >= q.n, "slew %d %s (%d/%d)" % [q.n, q.body, q.have, q.n])
	var c0: int = p.coins
	B.open("guild", true)
	B.act("turnin", 0)
	B.close()
	check(p.coins == c0 + q.coins and Q.gd().pts == q.pts and Q.gd().q.is_empty(), "turned in: +%d coins, +%d points" % [q.coins, q.pts])
	Q.gd().pts = 300
	p.recompute()
	check(Q.rank() == 2 and p.st.dmg >= 0.06, "rank D gives +6%% damage (dmg %.2f)" % p.st.dmg)
	# a gather quest
	var gq := Q.make_quest(1)
	while gq.t != "gather": gq = Q.make_quest(1)
	Q.gd().q.append(gq)
	check(Q.turn_in(0).begins_with("You need"), "a gather quest wants the materials first")
	p.mats[gq.mat] = gq.n
	Q.turn_in(0)
	check(Q.gd().q.is_empty() and not p.mats.has(gq.mat), "the materials are handed over")
	# F and E rank slaying quests ask for what lives round Aldmoor, named properly
	var gentle: Array = StartArea.C().get("gentle_bodies", [])
	var sl: Array = []
	for i in 400:
		var fq := Q.make_quest(i % 2)
		if fq.t == "slay": sl.append(fq)
	check(sl.size() > 5 and sl.all(func(fq): return gentle.has(fq.body) and str(fq.txt).ends_with("near Aldmoor")), "F/E slaying quests are for creatures near Aldmoor (%d)" % sl.size())
	check(sl.all(func(fq): var w: String = str(fq.txt).split(" ")[2]; return w[0] == w[0].to_upper()), "their creatures' names are capitalised")
	# a bounty out in the wild
	var bq := Q.make_quest(3)
	while bq.t != "bounty": bq = Q.make_quest(3)
	Q.gd().q.append(bq)
	g.enter_wild()
	p.max_hp = 1e7; p.hp = p.max_hp
	p.x = bq.x + 10.5; p.z = bq.z + 0.5
	while g.dun.is_wall(p.x, p.z): p.x += 1.0
	Q.t_bounty = 0.0   # (looked for once a second, and 80 quick frames are less)
	for i in 80: await get_tree().process_frame
	var bt: Array = g.enemies.filter(func(e): return e.get_meta("bounty", "") == bq.id)
	check(bt.size() == 1 and bt[0].m.name == bq.nm, "the wanted one appears: %s" % bq.nm)
	if not bt.is_empty(): bt[0].hp = 0.0
	for i in 3: await get_tree().process_frame
	check(bq.have >= 1, "bounty collected")
	# the journal fills as you travel
	for i in 150: await get_tree().process_frame
	check(Q.jr().has("land_" + Wild.land_at(p.x, p.z)), "the land you're in is in your journal")
	var k: Dictionary = Realms.K.thornwood
	p.x = k.x + 0.5; p.z = k.z + 5.5
	for i in 30: await get_tree().process_frame
	Q.t_jr = 0.0
	for i in 5: await get_tree().process_frame
	check(Q.jr().has("realm_thornwood"), "so is Thornwood")
	check(RealmWorldHas(g), "Thornwood has a Guild Master")
	# torn pages from ruins
	Q.jr_page(); Q.jr_page()
	check(Q.jr().has("page0") and Q.jr().has("page1"), "torn pages")
	# achievements
	g.life.kills = 120
	Q.t_ach = 0.0
	for i in 80: await get_tree().process_frame
	check(Q.ach().has("first") and Q.ach().has("slay100"), "First Blood and Slayer unlocked")
	# the bestiary
	if g.codex.is_empty(): g.codex[1] = true   # a fresh save folder has met nothing yet
	B.open("beasts")
	B.bsel = 0
	await get_tree().process_frame
	check(B.visible and g.codex.size() > 0, "the bestiary lists %d creatures you've met" % g.codex.size())
	B.open("journal"); await get_tree().process_frame
	B.open("ach"); await get_tree().process_frame
	B.close()
	# saving
	g.save_now()
	var pr := Saves.load_prog(5)
	check(pr.has("guild") and pr.has("jr") and int(pr.guild.pts) >= 300, "guild and journal saved")
	check(Saves.load_meta().get("life", {}).get("ach", {}).has("slay100"), "achievements saved for life")
	print("QUESTTEST ", "OK" if fails == 0 else "FAILED", " (%d failed)" % fails)
	get_tree().quit()

func RealmWorldHas(g) -> bool:
	return g.realm_world.stations.any(func(s): return s.key == "guild" and s.realm == "thornwood")
