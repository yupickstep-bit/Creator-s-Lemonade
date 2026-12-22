extends Node
## the kingdoms: layout, roads, walls and gates, rulers and their panel, pledges, donations, royal tasks,
## growth, diplomacy, the retired dungeons (Dungeon Rework, Phase 1) and old saves that had them, and saving it all.
## Run: -- --kingdomtest
var g
var fails := 0

func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok: fails += 1

func _ready() -> void:
	g = get_parent()
	await get_tree().process_frame
	Saves.delete_slot(4)
	g.new_game(4)
	var p = g.player; var W: Wild = g.wild; var RW: RealmWorld = g.realm_world; var UI = g.realm_ui
	Realms.ensure()
	check(Realms.K.size() == 6, "six kingdoms (%d)" % Realms.K.size())
	for id in Realms.K:
		var k: Dictionary = Realms.K[id]
		if k.get("home", false): continue
		check(Wild.land_at(k.x, k.z) == k.bk and Wild.land_at(k.dun.x, k.dun.z) == k.bk, "%s stands in its land (%s) and so does %s" % [k.name, k.bk, k.dun.n])
	# King Aldric in town
	check(g.town.stations.any(func(s): return s.key == "king"), "King Aldric holds court in Aldmoor")
	var ks = g.town.stations.filter(func(s): return s.key == "king")[0]
	g.story.S().c.errand = 4.0   # the King's first errand (storytest) is done: he opens his court
	p.x = ks.x; p.z = ks.z; g.interact()
	check(UI.visible and UI.realm == "aldmoor", "speaking with the King opens his court")
	UI.close()
	# out to Thornwood along the road
	g.enter_wild()
	var k: Dictionary = Realms.K.thornwood
	var gate := Vector2(k.x + 23, k.z)
	var road := 0
	for x in range(int(k.x) + 24, int(k.x) + 60):
		for z in range(int(k.z) - 8, int(k.z) + 9):
			if W.tile(x, z) == Wild.T_PATH or W.tile(x, z) == Wild.T_BRIDGE: road += 1
	check(road > 20, "a road reaches Thornwood's east gate (%d road tiles)" % road)
	check(W.tile(k.x0, k.z0 + 5) == Wild.T_WALL and W.is_wall(k.x0 + 0.5, k.z0 + 5.5), "Thornwood's walls are solid")
	check(not W.is_wall(k.x0 + 0.5, k.z + 0.5), "its west gate is open")
	check(W.tile(int(k.x), int(k.z)) == Wild.T_PLAZA, "its plaza is open ground")
	var KP: Dictionary = RealmWorld.plans.thornwood[0]   # the great hall: a walk-in keep since package D (task 59)
	var hz: float = (KP.rect as Rect2).position.y   # the hall's north wall (homes_kingdoms.json: 5 m in from the town wall since the halls sit back from the gate)
	check(W.is_wall(k.x - 3, hz + 0.25) and not W.is_wall(k.x + 0.5, hz + 3.5) and Interiors.hit_point(KP.room, k.x + 0.5, hz + 3.5, 0.0), "its keep's walls are solid and its great hall open inside (north wall at z0 + %.1f)" % (hz - k.z0))
	check(abs(W.height(k.x, k.z)) < 0.2 and abs(W.height(gate.x + 5, gate.y)) < 0.5, "the land is flat around it")
	var D: Dictionary = k.dun
	var dt := 0
	for j in range(0, int(D.s), 3):
		for i in range(0, int(D.s), 3):
			var t: int = W.tile(D.x0 + i, D.z0 + j)
			if t == Wild.T_DWALL or t == Wild.T_DFLOOR: dt += 1
	check(not Realms.USE_LEGACY_DUNGEONS and dt == 0, "its old dungeon, %s, is gone: no dungeon walls or floor left (%d)" % [D.n, dt])
	# walk in
	p.x = gate.x - 3.0; p.z = gate.y + 0.5
	for i in 40: await get_tree().process_frame
	check(RW.built.has("thornwood"), "the kingdom is built when you come near")
	check(RW.in_realm == "thornwood", "you are in the Kingdom of Thornwood")
	check(RW.stations.size() >= 3, "a ruler, a crafting table and a trader (%d)" % RW.stations.size())
	for e in g.enemies.duplicate(): g.enemies.erase(e); e.queue_free()
	for i in 120: await get_tree().process_frame
	check(g.enemies.filter(func(e): return e.has_meta("wild")).is_empty(), "no wild monsters inside the walls")
	var rs = RW.stations.filter(func(s): return s.key == "ruler")[0]
	p.x = rs.x; p.z = rs.z; g.interact()
	check(UI.visible and UI.realm == "thornwood", "Queen Elowen gives you an audience")
	# pledge, donate, a slaying task
	p.coins = 5000
	var hp0: float = p.max_hp
	UI.act("pledge")
	check(Realms.rd(g).pledge == "thornwood", "pledged to Thornwood")
	var L0: int = Realms.rk(g, "thornwood").l
	for i in 20: UI.act("donate")
	check(Realms.rk(g, "thornwood").l > L0, "donations grow the kingdom (Lv %d -> %d)" % [L0, Realms.rk(g, "thornwood").l])
	p.recompute()
	check(p.max_hp > hp0, "the pledge makes you stronger (%d -> %d max health)" % [hp0, p.max_hp])
	Realms.rd(g).task = {}
	seed(1)
	while true:
		Realms.rd(g).task = {}
		UI.act("task")
		if Realms.rd(g).task.kind == "slay": break
	var T: Dictionary = Realms.rd(g).task
	check(T.kind == "slay" and T.need >= 25, "a royal task: slay %d" % T.need)
	UI.close()
	# kills in the forest count
	p.x = k.x + 80.0; p.z = k.z
	while W.is_wall(p.x, p.z) or W.in_water(p.x, p.z): p.x += 1.0
	var fake = g.spawn(DB.MONS[0], p.x + 3.0, p.z)
	for i in T.need: Realms.on_kill(g, fake)
	check(T.get("done", false), "the task is done after %d kills" % T.need)
	p.x = rs.x; p.z = rs.z
	for i in 5: await get_tree().process_frame
	g.interact()
	var c0: int = p.coins
	UI.act("claim")
	check(p.coins > c0 and Realms.rd(g).task.is_empty(), "claimed %d coins" % (p.coins - c0))
	UI.close()
	# growth while away
	var xp0: float = float(Realms.rk(g, "frosthelm").xp) + Realms.rk(g, "frosthelm").l * 1000
	Realms.rd(g).t = Time.get_unix_time_from_system() - 3600.0
	Realms.tick(g)
	check(float(Realms.rk(g, "frosthelm").xp) + Realms.rk(g, "frosthelm").l * 1000 > xp0, "kingdoms grow while you're away")
	# diplomacy
	for i in 200: Realms.event(g)
	var DP := Realms.dip(g)
	check(DP.log.size() >= 10 and DP.rel.size() == 15, "the kingdoms trade, feast and quarrel (%d news)" % DP.log.size())
	DP.rel[Realms.pk("cindergate", "lumenspire")] = -95.0
	DP.gr[Realms.pk("cindergate", "lumenspire")] = ["a", "b", "c"]
	var war := false
	for i in 400:
		Realms.event(g)
		if DP.war.size() > 0: war = true; break
	check(war or DP.rel.values().all(func(v): return v >= -100 and v <= 100), "wars can break out (%s)" % war)
	# the retired dungeon: walking where it stood fills nothing, and no master waits
	p.x = D.x0 + D.s / 2.0; p.z = D.z0 + D.s / 2.0
	for e in g.enemies.duplicate(): g.enemies.erase(e); e.queue_free()
	for i in 30: await get_tree().process_frame
	check(RW.in_dun == "" and RW.dun_on.is_empty(), "nothing stirs where %s stood" % D.n)
	check(g.enemies.filter(func(e): return e.has_meta("dun") or e.has_meta("dunboss")).is_empty(), "no dungeon monsters and no master")
	check(not TR_dports_any(), "no dungeon portals")
	# royal tasks are slaying tasks now
	var kinds := {}
	for i in 40:
		Realms.rd(g).task = {}; UI.realm = "thornwood"; UI.act("task"); kinds[Realms.rd(g).task.get("kind", "")] = true
	check(kinds.keys() == ["slay"], "royal tasks never send you to a dungeon (%s)" % str(kinds.keys()))
	Realms.rd(g).task = {}
	# an old save with a dungeon task, a cleared-dungeon time and a paid dungeon portal still loads
	Realms.rd(g).task = {"id": "thornwood", "kind": "dun", "need": 1, "have": 0}
	Realms.rd(g).dun["thornwood"] = Time.get_unix_time_from_system()
	g.transport.S().port["d_thornwood"] = {"id": "d_thornwood", "n": "The Rootdeep Barrows", "t": "Dungeon portal", "d": "", "x": D.x, "z": D.z}
	g.transport.S().port["d_frosthelm"] = {"id": "d_frosthelm", "n": "The Glacier Crypt", "t": "Dungeon portal", "d": "", "x": D.x, "z": D.z}
	var cb: int = g.player.coins
	g.save_now()
	var pr := Saves.load_prog(4)
	check(pr.get("realm", {}).get("pledge", "") == "thornwood" and pr.has("dip"), "pledge and diplomacy are saved")
	g.to_title()
	g.continue_game(4)
	check(Realms.rd(g).pledge == "thornwood", "and load back")
	var T2: Dictionary = Realms.rd(g).task
	check(T2.get("kind", "") == "slay" and int(T2.get("need", 0)) == 25 and T2.get("id", "") == "thornwood", "the old dungeon task became: slay 25 monsters in Thornwood's land")
	check(not g.transport.S().port.keys().any(func(k): return str(k).begins_with("d_")), "the old dungeon portals are taken out of the directory")
	check(g.player.coins == cb + 2 * Realms.DUN_PORTAL_FEE, "and their fee is paid back (%d -> %d)" % [cb, g.player.coins])
	g.save_now(); g.to_title(); g.continue_game(4)
	check(g.player.coins == cb + 2 * Realms.DUN_PORTAL_FEE, "paid back only once")
	# going home clears the kingdoms
	p.x = W.gate.x - 1.0; p.z = W.gate.y
	g.interact()
	check(g.in_town and RW.built.is_empty() and RW.stations.is_empty(), "home in Aldmoor, the kingdoms are put away")
	print("KINGDOMTEST ", "OK" if fails == 0 else "FAILED", " (%d failed)" % fails)
	get_tree().quit()


func TR_dports_any() -> bool:
	return not g.transport._dports().is_empty()
