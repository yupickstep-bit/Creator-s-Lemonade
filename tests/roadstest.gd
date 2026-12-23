extends Node
## The roads and towns: towns around the kingdoms, their shops and inns, kingdom market rows, crowds, trade wagons
## and ambushes, war fronts, highstorms. Run: -- --roadstest
var g
var fails = 0

func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok: fails += 1


func frames(n: int) -> void:
	for i in n: await get_tree().process_frame


func _ready() -> void:
	g = get_parent()
	await get_tree().process_frame
	Saves.delete_slot(5)
	g.new_game(5)
	g.talk_ui.no_intros = true
	await frames(3)
	var p = g.player
	var RD: Roads = g.roads
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	# towns
	var T: Array = Realms.towns
	check(T.size() == 13, "thirteen towns: three near Aldmoor, two around each kingdom (%d)" % T.size())
	var ok_land = T.all(func(t): return Wild.land_at(t.x, t.z) == t.bk)
	check(ok_land, "every town stands in its kingdom's land")
	check(T.filter(func(t): return t.k == "aldmoor").map(func(t): return t.name) == ["Millbrook", "Ashford", "Greenhollow"], "Aldmoor's towns: Millbrook, Ashford, Greenhollow")
	g.enter_wild()
	await frames(3)
	var t0: Dictionary = T[0]
	p.x = t0.x; p.z = t0.z + 3.0
	var waited := 4
	await frames(4)
	while not RD.built.has(t0.id) and waited < 60: await frames(1); waited += 1   # heavy builds take turns, one a frame (Game.turn)
	check(RD.built.has(t0.id) and RD.stations.filter(func(s): return s.town == t0.id).size() == 4, "coming near %s builds it: an inn and three shops" % t0.name)
	# the well, a house, and the walk-in inn: its walls and counter solid, the floor by its door open (keepers work indoors)
	# (walk-in houses with thin walls since task 59: the inn's back wall and home A's west wall solid, its doorway and floor open)
	check(g.wild.is_wall(t0.x + 0.5, t0.z + 0.5) and g.wild.is_wall(t0.x - 9, t0.z - 14.85) and g.wild.is_wall(t0.x - 11.85, t0.z + 11) and g.wild.is_wall(t0.x - 7.5, t0.z - 8.15) and not g.wild.is_wall(t0.x - 9, t0.z - 8.15) and not g.wild.is_wall(t0.x - 9, t0.z - 9.0), "its well and houses are solid, their doorways open")
	check(RD.town_at(p.x, p.z) == t0, "the HUD knows you're in %s" % t0.name)
	# crowds
	g.sky.tod = 0.2
	await frames(4)
	check(RD.crowds.has(t0.id) and RD.crowds[t0.id].list.size() >= 8, "villagers go about their day (%d)" % (RD.crowds[t0.id].list.size() if RD.crowds.has(t0.id) else 0))
	g.sky.tod = 0.8
	await frames(2)
	var v0 = RD.crowds[t0.id].list[0]
	check(int(v0.hi) == 4 and str(v0.mode) in ["going", "in"] and not (v0.path as Array).is_empty(), "at night they head home (%s, %s)" % [v0.mode, v0.name])
	g.sky.tod = 0.2
	# shops
	var tr = RD.stations.filter(func(s): return s.town == t0.id and s.shop.sk == "trink")[0]
	var L1: Array = RD.stock(tr.shop); var L2: Array = RD.stock(tr.shop)
	check(L1.size() == 6 and L1[0].name == L2[0].name and L1.all(func(it): return it.cat == "trk" and it.get("custom", "") == "plains"), "the Trinketsmith: six trinkets with the land's blessing, the same for 30 minutes")
	p.coins = 500000
	var bag0: int = p.bag.size()
	var r1: String = RD.buy(tr.shop, 2)
	check(r1.begins_with("Bought") and p.bag.size() == bag0 + 1 and RD.buy(tr.shop, 2) == "Sold.", "buy one, and it's sold")
	var al = RD.stations.filter(func(s): return s.town == t0.id and s.shop.sk == "alch")[0]
	var AL: Array = RD.stock(al.shop)
	check(AL[0].cat == "potion" and AL.slice(1).all(func(it): return it.cat == "elix"), "the Alchemist: a potion and five elixirs")
	var ek: String = AL[1].elix
	p.recompute()
	var s0: float = float(p.st.get(ek, 0.0))
	RD.buy(al.shop, 1)
	check(float(p.st.get(ek, 0.0)) > s0 + 0.001 and g.prog.elix.size() == 1, "an elixir blesses you (%s)" % ek)
	g.prog.elix[0].u = 1.0
	p.recompute()
	check(absf(float(p.st.get(ek, 0.0)) - s0) < 0.001, "and wears off")
	var inn = RD.stations.filter(func(s): return s.town == t0.id and s.key == "inn")[0]
	p.hp = 10.0
	check(RD.inn("rest").begins_with("You sleep") and p.hp == p.max_hp, "the inn: a bed for the night")
	var day0: int = g.sky.dayn; var purse: int = p.coins
	g.sky.tod = 0.3; g.life.slept = -1.0; p.hp = 10.0
	check(RD.inn("sleep").begins_with("You sleep until nightfall") and p.hp == p.max_hp and g.sky.dayn == day0 and g.mounts.night() and p.coins == purse - RD.inn_cost(), "or until nightfall, for the same price")
	check(RD.inn("sleep").begins_with("You sleep until morning") and g.sky.dayn == day0 + 1 and not Aldmoor.tired(g), "and until morning")
	RD.inn("ale")
	check(g.prog.has("inn_talk"), "and a round for the room loosens tongues")
	g.stations.tshop = inn.shop; g.stations.open("inn"); await frames(2); g.stations.close()
	g.stations.tshop = al.shop; g.stations.open("tshop"); await frames(2); g.stations.close()
	var tt = null
	p.x = tr.x; p.z = tr.z
	tt = g.talk_target()
	check(tt != null and tt.key.begins_with("shop:"), "you can talk to the shopkeepers")
	# a kingdom's market row
	var K: Dictionary = Realms.K.thornwood
	p.x = K.x; p.z = K.z + 32.0
	await frames(4)
	check(RD.built.has("m:thornwood") and RD.stations.filter(func(s): return s.town == "m:thornwood").size() == 4, "Thornwood's market row outside the south gate")
	await frames(4)
	check(RD.crowds.has("k:thornwood") and RD.crowds["k:thornwood"].list.size() >= 10, "and crowds in the kingdom")
	# trade wagons
	p.x = Realms.KX - 50.0; p.z = Realms.KZ + 22.0
	await frames(3)
	var w = RD.wagon_spawn(Vector2(p.x, p.z))
	check(w != null and RD.is_road(w.x, w.z) and w.guards.size() == 2, "a trade wagon on the road, with two guards")
	if w != null:
		var x0: float = w.x; var z0: float = w.z
		w.amb = false
		var least := 1e9
		for h in 12:   # whichever way it faces when it sets off
			w.x = x0; w.z = z0; w.hd = h / 12.0 * TAU; w.vis.clear()
			for i in 30: RD._wagon_step(w, 0.1)
			least = minf(least, Vector2(w.x - x0, w.z - z0).length())
		check(least > 1.0 and RD.is_road(w.x, w.z), "it rolls along the road (at least %.1f m in 3 s)" % least)
		w.amb = true; w.ambd = false
		p.x = w.x + 3.0; p.z = w.z
		# by Lower Aldmoor nobody ambushes it (scripts/safe_zone.gd): the ambush waits for the open road
		if SafeZone.near(g, w.x, w.z, 13.0):
			RD._wagon_step(w, 0.05)
			check(not w.ambd and not g.enemies.any(func(e): return e.get_meta("wgt", "") == w.id), "no ambush beside a settlement")
			var open_road = null
			for t in 400:
				var c = RD.road_near(Vector2(Realms.KX - 160.0, Realms.KZ + 22.0), 0.0, 45.0)
				if c != null and not SafeZone.near(g, c.x, c.y, 14.0): open_road = c; break
			check(open_road != null, "the road runs on west, out of the quiet ground")
			if open_road != null: w.x = open_road.x; w.z = open_road.y; w.vis = {}
			p.x = w.x + 3.0; p.z = w.z
		await frames(1)   # the camera comes along: who is in view is judged from where it stands
		RD._wagon_step(w, 0.05)
		var foes: Array = g.enemies.filter(func(e): return e.get_meta("wgt", "") == w.id)
		check(w.ambd and foes.size() >= 3, "an ambush (%d)" % foes.size())
		check(foes.all(func(e): return not g.in_view(e.x, e.z) or Vector2(e.x - p.x, e.z - p.z).length() > 50.0), "nobody of it appears before your eyes")
		var hp0: float = w.hp
		foes[0].x = w.x + 1.0; foes[0].z = w.z; foes[1].x = w.x - 6.0; foes[1].z = w.z; p.x = w.x + 12.0
		RD._wagons(0.1)
		check(w.hp < hp0 and foes[1].led == Vector2(w.x, w.z), "with you out of the way they go for the wagon, and hurt it")
		p.x = w.x + 3.0
		var c0: int = p.coins
		for e in foes: e.hp = 0.0
		RD._wagon_step(w, 0.05)
		check(w.done and Realms.rk(g, w.org).xp >= 0, "drive them off and the wagon is saved")
		w.hp = 0.0
	await frames(2)
	check(RD.wagons.filter(func(x): return x == w).is_empty(), "a wagon that falls is gone")
	# war fronts
	var D := Realms.dip(g)
	D.war["cindergate|lumenspire"] = {"sc": {"cindergate": 0, "lumenspire": 0}, "n": 0, "why": "test"}
	var F := RD.front("cindergate|lumenspire")
	p.x = F.x - 20.0; p.z = F.z
	RD.wf_t = 0.0
	await frames(3)
	var al2 = RD.allies.filter(func(a): return a.war == "cindergate|lumenspire").size()
	var en2 = g.enemies.filter(func(e): return e.get_meta("warK", "") == "cindergate|lumenspire").size()
	check(al2 >= 4 and en2 >= 4, "a war front: both armies in the field (%d and %d)" % [al2, en2])
	var mine := RD.side_of(F)
	check(mine == "lumenspire", "you fight for the side Aldmoor likes better (%s)" % mine)
	var foe = g.enemies.filter(func(e): return e.get_meta("warK", "") == "cindergate|lumenspire")[0]
	foe.hp = 0.0; g.kill(foe)
	check(float(D.war["cindergate|lumenspire"].sc.lumenspire) >= 0.25, "each foe you fell counts for your side")
	p.yaw = -PI / 2.0; RD.allies.filter(func(a): return a.war != "")[0].hp = 0.0   # you look at the front: whoever takes the place of the fallen
	await frames(2)
	var had: Array = g.enemies + RD.allies
	RD.wf_t = 0.0; await frames(1)
	var fresh: Array = (g.enemies + RD.allies).filter(func(e): return not had.has(e))
	check(not fresh.is_empty() and fresh.all(func(e): return not g.in_view(e.x, e.z) or Vector2(e.x - p.x, e.z - p.z).length() > 50.0), "the fallen are replaced, but nobody pops up before your eyes (%d)" % fresh.size())
	D.war.erase("cindergate|lumenspire")
	# an ally walks round a tree on its way
	var tree := Vector2.INF
	for i in range(-40, 40):
		for j in range(-40, 40):
			var c := Vector2(floorf(F.x) + i + 0.5, floorf(F.z) + j + 0.5)
			if tree == Vector2.INF and g.wild.is_wall(c.x, c.y) and [-3, -2, -1, 1, 2, 3].all(func(d): return not g.wild.is_wall(c.x + d, c.y)): tree = c
	var sol := {"x": tree.x - 3.0, "z": tree.y}
	for i in 200: RD._step(sol, (tree + Vector2(3, 0) - Vector2(sol.x, sol.z)).limit_length(0.05))
	check(tree != Vector2.INF and Vector2(sol.x - tree.x, sol.z - tree.y).distance_to(Vector2(3, 0)) < 0.1, "an ally walks round a tree on its way (it stood before it for good)")
	# highstorms
	p.x = Realms.KX - 120.0; p.z = Realms.KZ - 40.0
	await frames(2)
	RD.storm_start(false)
	check(RD.storm.ph == "warn" and RD.storm_hud().contains("COMING"), "a highstorm is coming")
	RD.storm.t = 0.01
	await frames(2)
	check(RD.storm.ph == "storm" and not RD.shelter(), "it hits, and you're out in the open (%s, wild %s, cave %s, tile %d)" % [RD.storm.ph, g.in_wild, g.in_cave, g.wild.tile(floori(p.x), floori(p.z))])
	p.hp = p.max_hp; RD.st_d = 0.0
	var x1: float = p.x
	await frames(5)
	check(p.hp < p.max_hp and p.x < x1, "it batters you and pushes you west")
	p.hp = p.max_hp * 0.11; RD.st_d = 0.0
	await frames(2)
	var low: float = p.hp / p.max_hp; RD.st_d = 0.0
	await frames(2)
	check(low < 0.105 and p.hp >= p.max_hp * 0.1, "it wears you down to a tenth and never kills by itself (%.3f, then %.3f)" % [low, p.hp / p.max_hp])
	p.hp = p.max_hp
	var SK = g.sky; var was: Array = [SK.tod, SK.wx_k, SK.storm_k]; var suns: Array = []
	for k in [0.0, 1.0]: SK.tod = 0.25; SK.wx_k = 0.0; SK.flash = 0.0; SK.storm_k = k; SK.tick(0.0); suns.append(SK.sun.light_energy)
	check(suns[1] < suns[0] * 0.35, "noon goes dark under it (%.2f, else %.2f)" % [suns[1], suns[0]])
	SK.tod = was[0]; SK.wx_k = was[1]; SK.storm_k = was[2]
	p.x = t0.x; p.z = t0.z + 3.0
	check(RD.shelter() and RD.storm_hud().contains("sheltered"), "a town is shelter")
	RD.storm.t = 0.01
	await frames(2)
	check(RD.storm.ph == "none" and RD.st_t > 500.0, "it passes, and the next one is a while off")
	# saves
	g.save_now()
	var prg := Saves.load_prog(5)
	check(prg.get("tbuy", []).size() >= 1, "what you bought saves")
	g.enter_town(false, true)
	await frames(2)
	check(RD.built.is_empty() and RD.wagons.is_empty() and RD.allies.is_empty(), "back in Aldmoor, the roads are cleared away")
	Saves.delete_slot(5)
	print("ROADSTEST ", "OK" if fails == 0 else "FAILED", " (%d failed)" % fails)
	get_tree().quit()
