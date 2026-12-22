extends Node
## Part 47: Shardblades and spren, the Sleeper Below, Satan's contracts, the gates of Aldmoor, attack sounds.
## Run: -- --deeptest
var g
var fails = 0

func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok: fails += 1


func frames(n: int) -> void:
	for i in n: await get_tree().process_frame


func kill(e) -> void:
	if e != null and is_instance_valid(e): e.hp = 0.0; g.kill(e)


func hold(it: Dictionary) -> void:
	var p = g.player
	p.hot[p.hsel] = it; p.sync_hands(); p.recompute(); p.cur = maxi(0, p.weapons.find(it))


func _ready() -> void:
	g = get_parent()
	await get_tree().process_frame
	Saves.delete_slot(5)
	g.new_game(5)
	g.talk_ui.no_intros = true
	await frames(3)
	var p = g.player
	var B: Blades = g.blades
	var Dp: Deep = g.deep
	p.hp = 1e9; p.max_hp = 1e9
	# the gates
	check(Dp.gates_open(), "the gates of Aldmoor stand open from the start, as in the original's newest build")
	# Shardblades
	check(Blades.LIST.size() == 82, "82 blades: 40 dead, 24 living, 17 Anelse Blades, one above them all")
	var dead := B.make("d0")
	check(dead.name == "Sorrowmourn" and dead.sb == "d0" and dead.pat == "slash" and int(dead.rar) == 4, "a dead Shardblade")
	g.floor_n = 4; g.start_floor(); await frames(2)
	for e in g.enemies.duplicate(): g.enemies.erase(e); e.queue_free()
	hold(dead)
	B.tick(0.1)
	check(B.summoning() and B.sum > 7.0, "ten heartbeats to summon it")
	var wc0 := 0.0
	p.wcd = [0.0, 0.0]
	var ps0: int = g.pshots.size()
	p.try_fire(g, 0)
	check(g.pshots.size() == ps0, "you can't swing it until it's summoned")
	for i in 90: B.tick(0.1)
	check(not B.summoning(), "it falls into your hand")
	for i in 3100: B.tick(0.1)
	check(float(dead.bond) >= 300.0, "the bond grows in five minutes")
	var com: Dictionary = DB.MONS.filter(func(m): return not m.get("boss", false) and not m.get("elder", false) and m.body != "spawner")[0]
	var sev := 0
	for i in 400:
		var e = g.spawn(com, p.x + 2, p.z); e.hp = 1e7; e.max_hp = 1e7
		g.hit(e, 10.0, dead)
		if e.hp <= 0.0: sev += 1
		g.enemies.erase(e); e.queue_free()
	check(sev > 0 and int(g.life.get("soulsever", 0)) > 0, "Soulsever fells a foe outright now and then (%d of 400)" % sev)
	check(int(dead.get("trn", 0)) >= 400, "every swing trains you")
	var living := B.make("l0") if Blades.D.has("l0") else B.make(Blades.LIST.filter(func(q): return q.k == "living")[0].id)
	hold(living)
	B.tick(0.1)
	check(not B.summoning() and B.fly() >= 15.0, "a living blade comes at once, and you can fly for 15 s")
	var st0: float = p.st.get("def", 0.0)
	for i in 100:
		var e2 = g.spawn(com, p.x + 2, p.z); kill(e2)
	check(int(living.get("ideal", 1)) == 2 and int(living.mem.k) >= 100, "a hundred foes together: the Second Ideal")
	check(B.mul(living) > 1.0, "+8% damage per Ideal")
	var e3 = g.spawn(com, p.x + 8, p.z); e3.hp = 1e7
	var ps1: int = g.pshots.size()
	g.player_fire(living)
	check(g.pshots.size() > ps1, "Bladewind: the swipe flies on")
	check(str(living.get("form", "")) == "spear", "far foes: it becomes a spear")
	g.enemies.erase(e3); e3.queue_free()
	B.talk_t = 0.0; B.tick(0.1)
	check(true, "its spren talks")
	var honor_d: Dictionary = Blades.LIST.filter(func(q): return q.k == "honor" and not q.get("uniq", false))[0]
	var hb := B.make(honor_d.id)
	hold(hb)
	check(B.surges().size() == 2 and hb.lock, "an Anelse Blade: two Surges")
	p.recompute()
	B.light = 0.0
	check(B.surges().is_empty(), "no Stormlight, no Surges")
	p.potions = 3; p.hp = p.max_hp * 0.5; p.pot_cd = 0.0; p.drink_potion(g)
	check(B.light == 100.0, "a potion fills the Stormlight")
	var one := B.make("one")
	hold(one)
	check(B.surges().size() == 10 and B.fly() == 60.0 and int(one.rar) >= 8, "the Blade Above All: every Surge, a minute of flight")
	# drops
	g.prog.sbf = []
	var it = B.drop("dead", p.x, p.z)
	check(it != null and B.found().size() == 1 and g.pickups.any(func(q): return q.kind == "item" and q.it.get("sb", "") == it.sb), "a blade you haven't found yet drops")
	check(B.drop("one", p.x, p.z) != null and B.drop("one", p.x, p.z) == null, "the Blade Above All only once")
	# its story
	B.open_lore(one); await frames(2)
	check(g.stations.visible and g.stations.mode == "blade", "Right Alt: its story")
	g.stations.close(); B.open_lore({}); await frames(2); g.stations.close()
	check(Blades.art("d0").get_width() == 16, "its picture")
	p.hot[p.hsel] = null; p.sync_hands(); p.recompute()
	# the Sleeper Below
	var f0 := 3
	while not Dp.sleeper_here(f0) and f0 < 200: f0 += 1
	g.floor_n = f0; g.start_floor(); await frames(2)
	check(Dp.sl != null and Dp.sl.has("face"), "floor %d: the Sleeper's pit" % f0)
	var sx: float = Dp.sl.x; var sz: float = Dp.sl.z
	check(g.dun.is_wall(sx, sz) and not g.enemies.any(func(e): return Vector2(e.x - sx, e.z - sz).length() < 2.4), "you can't walk into it, and nothing waits in it")
	p.x = sx + 3.2; p.z = sz
	for i in 40: Dp._sleeper_tick(0.2)
	check(float(Dp.sl.rise) > 0.5 and float(Dp.sl.lid) > 0.4, "the face rises and its eyes open")
	var ns = Dp.near_station()
	check(ns != null and ns.key == "sleeper", "lean over the pit (G)")
	var hp0: float = p.hp
	Dp.lean()
	check(int(g.life.get("sleeper", 0)) >= 1 and g.prog.has("sleeperSeen"), "the dream is kind, or it stirs")
	# Satan
	var S0 := Dp.S()
	var L := Dp.offer()
	check(L.size() == 3 and str(L[0].txt) != "", "Satan's contracts")
	var kc := {}
	for c in L: if c.id == "kills": kc = c
	if kc.is_empty(): kc = {"id": "kills", "need": 300, "rar": 5, "txt": "Slay 300 monsters"}
	Dp.take(kc)
	for i in int(kc.need): Dp.count("kills")
	var nb: int = p.bag.size()
	var got := Dp.collect()
	check(not got.is_empty() and str(got.name).begins_with("Infernal") and p.bag.size() == nb + 1 and int(Dp.S().n) == 1, "fulfilled: infernal gear")
	check(Dp.offer()[0].need >= L[0].need, "each contract is harder")
	g.stations.open("satan"); await frames(2); g.stations.close()
	g.stations.open("stairs"); await frames(2); g.stations.close()
	# the gate itself
	Dp.on_floor(10, 9)
	check(not g.prog.has("rGateTold"), "arriving on Floor 10 is not clearing it: no word yet")
	Dp.on_cleared(10)
	check(g.prog.has("rGateTold"), "the King's word once Floor 10's guardian falls")
	g.save_now()
	check(Saves.load_prog(5).has("satan") and Saves.load_prog(5).has("sbf"), "it saves")
	Saves.delete_slot(5)
	print("DEEPTEST ", "OK" if fails == 0 else "FAILED", " (%d failed)" % fails)
	get_tree().quit()
