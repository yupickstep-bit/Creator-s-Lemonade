extends Node
## Alpha monsters, water monsters and the Deep Kraken, the Mythical items (Prismpaw, Zephyr Treads, the Riftcaller
## Wand) and the Coin Cave (Part 45). Run: -- --mythtest
var g
var fails = 0

func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok: fails += 1


func frames(n: int) -> void:
	for i in n: await get_tree().process_frame


func kill(e) -> void:
	if e != null and is_instance_valid(e): e.hp = 0.0; g.kill(e)


func _ready() -> void:
	g = get_parent()
	await get_tree().process_frame
	Saves.delete_slot(5)
	g.new_game(5)
	g.talk_ui.no_intros = true
	await frames(3)
	var p = g.player
	var M: Myth = g.myth
	p.hp = 1e9; p.max_hp = 1e9
	# alpha monsters
	g.floor_n = 4; g.start_floor(); await frames(2)
	var com: Dictionary = DB.MONS.filter(func(m): return not m.get("boss", false) and not m.get("elder", false) and m.body != "spawner")[0]
	var e = g.spawn(com, p.x + 3, p.z); var hp0: float = e.hp; var s0: Vector3 = e.body_mesh.scale
	M.alpha(e, true)
	check(e.has_meta("alpha") and str(e.m.name).begins_with("Alpha ") and is_equal_approx(e.hp, hp0 * 1.5) and e.body_mesh.scale.x > s0.x, "an Alpha: stronger and bigger, with red eyes")
	var boss = g.spawn(DB.BOSSES[0], p.x + 5, p.z)
	M.alpha(boss, true)
	check(not boss.has_meta("alpha"), "bosses are never Alphas")
	var n := 0
	for i in 400:
		var t = g.spawn(com, p.x + 6, p.z + 6); M.alpha(t)
		if t.has_meta("alpha"): n += 1
		g.enemies.erase(t); t.queue_free()
	check(n > 10 and n < 60, "about one in twelve (%d of 400)" % n)
	var al0: int = int(g.life.get("alphas", 0))
	kill(e)
	check(int(g.life.get("alphas", 0)) == al0 + 1, "killing one counts, and drops a material")
	# the Mythical items
	var sky := M.make("sky"); var rift := M.make("rift"); var pr := M.make("prism")
	check(sky.name == "Zephyr Treads" and sky.rar == 8 and sky.lock and rift.name == "Riftcaller Wand" and pr.name == "Prismpaw" and pr.pat == "slash", "Prismpaw, the Zephyr Treads and the Riftcaller Wand")
	p.hot[p.hsel] = pr; p.recompute(); p.cur = 0
	var ps0: int = g.pshots.size()
	g.player_fire(pr)
	check(g.pshots.size() == ps0 + 3 and g.pshots.back().get("bounce", 0) == 5, "Prismpaw hurls three bouncing star-cats")
	p.hot[p.hsel] = rift; p.recompute()
	var at := Vector2(p.x, p.z)
	var r0: Dictionary = g.dun.rooms[0]
	p.x = r0.cx + 0.5; p.z = r0.cz + 0.5; p.pitch = 0.0
	var moved := false
	for k in 8:
		p.yaw = k * TAU / 8.0; M.rift_cd = 0.0
		var b0 := Vector2(p.x, p.z)
		M.fire(rift)
		if Vector2(p.x, p.z).distance_to(b0) > 0.5: moved = true; break
	check(moved, "the Riftcaller Wand teleports you where you look")
	check(M.fire(rift) and M.rift_cd > 0.0, "with a short recharge")
	p.hot[p.hsel] = null
	p.sack.append({"it": sky, "x": 0, "y": 0}); p.recompute()
	check(M.wearing("sky"), "the Treads in your sack")
	p.jy = 0.0; p.vy = 0.0; M.fuel = 8.0
	M.fly_step(0.5, true)
	check(p.jy > 0.0 and p.vy > 0.0 and is_equal_approx(M.fuel, 7.5), "hold Space to fly")
	for i in 15: M.fly_step(0.5, true)
	check(M.fuel == 0.0 and M.spd_mul() > 1.5, "eight seconds of flight, faster every second up")
	p.jy = 0.0; M.fly_step(1.0, false)
	check(M.fuel == 1.0 and M.spd_mul() == 1.0, "back on the ground the flight comes back")
	p.sack.pop_back(); p.recompute()
	# water monsters
	g.enter_wild(); await frames(3)
	var wt := Vector2(-1, -1)
	for d in range(10, 900, 6):
		for a in 24:
			var x: float = p.x + cos(a / 24.0 * TAU) * d; var z: float = p.z + sin(a / 24.0 * TAU) * d
			var ok := true
			for dz in range(-3, 4):
				for dx in range(-3, 4):
					if not g.wild.in_water(x + dx, z + dz): ok = false
			if ok: wt = Vector2(x, z); break
		if wt.x >= 0: break
	check(wt.x >= 0, "a lake")
	p.x = wt.x; p.z = wt.y + 1.0
	await frames(2)
	var sh = M.aqua_spawn("shark", wt.x, wt.y, 10)
	check(sh.m.name == "Reef Shark" and sh.has_meta("aq"), "a Reef Shark in the water")
	for i in 60: g.dun.move(sh, 0.3, 0.0, sh.cr)
	check(g.wild.in_water(sh.x, sh.z), "it never leaves the water")
	kill(sh)
	for e2 in g.enemies.duplicate(): g.enemies.erase(e2); e2.queue_free()
	p.swim = true; M.aq_t = 0.0
	for i in 6: M.aq_t = 0.0; M.aqua_tick(0.1)
	check(g.enemies.any(func(q): return q.has_meta("aq")), "swim and things come for you")
	var kr = M.aqua_spawn("kraken", wt.x, wt.y, 30)
	check(g.guard == kr and g.boss_fight and kr.m.boss, "THE DEEP KRAKEN rises")
	var pk: int = g.pickups.size()
	kill(kr)
	check(g.guard == null and not g.boss_fight and g.pickups.size() > pk, "it sinks; something glitters where it fell")
	p.swim = false
	# the Coin Cave
	g.enter_town(false); await frames(2)
	g.prog.erase("caveT")
	check(M.cave_ready(), "the Coin Cave is open")
	g.stations.open("stairs"); await frames(2)
	g.stations.act("coincave", null)
	check(g.in_cave and g.cave.get("coin", false) and M.cave.state == "active", "in the Coin Cave")
	check(M.coin_mul() == 2.0, "double coins")
	check(Vector2(g.cave.x + 0.5, g.cave.z + 7.5).distance_to(g.wild.gate) < 5.0, "whoever falls or stops playing here has their sack, or themselves, outside the West Gate (%s; it was the corner of the world, 4,500 m off)" % Vector2(g.cave.x + 0.5, g.cave.z + 7.5))
	var guard := 0
	while M.cave.get("state", "") == "active" and guard < 400:
		guard += 1
		M.cave_tick(1.0)
		for q in g.enemies.duplicate():
			if q.has_meta("coin"): kill(q)
	check(M.cave.state == "done" and int(M.cave.wave) == 3, "three waves (16, 22, 28)")
	check(g.pickups.filter(func(q): return q.kind == "chest").size() >= 2, "two chests of treasure")
	var A: Dictionary = M.cave.room
	p.x = A.cx + 0.5; p.z = A.cz + 0.5
	check(M.near_station() != null, "the way back up")
	M.leave_cave()
	check(g.in_town and not g.in_cave and M.coin_mul() == 1.0, "back in Aldmoor")
	check(not M.cave_ready() and M.cave_mins() > 25, "it reopens in 30 minutes")
	g.stations.open("stairs"); await frames(2); g.stations.close()
	# Creative mode
	g.stations.open("creative"); await frames(2)
	g.stations.act("mycr", null)
	check(M.creative(), "Creative mode on (F10)")
	var hp1: float = p.hp; p.hurt_by(500.0, "")
	check(p.hp == hp1, "you can't be hurt")
	var c1: int = p.coins; g.stations.act("mycx", "coins")
	check(p.coins == c1 + 10000, "+10,000 coins")
	var nb: int = p.bag.size(); g.stations.act("myrar", 7); g.stations.act("myitem", "atk")
	check(p.bag.size() == nb + 1 and int(p.bag.back().rar) == 7, "any item of any rarity")
	g.stations.act("mycx", "myth")
	check(p.bag.any(func(it): return it.get("myth", "") == "prism"), "and the Mythical ones")
	await frames(2)
	g.stations.act("mycr", null); g.stations.close()
	check(not M.creative(), "and off again")
	g.save_now()
	check(Saves.load_prog(5).has("caveT"), "it saves")
	Saves.delete_slot(5)
	print("MYTHTEST ", "OK" if fails == 0 else "FAILED", " (%d failed)" % fails)
	get_tree().quit()
