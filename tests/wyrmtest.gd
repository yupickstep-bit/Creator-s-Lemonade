extends Node
## The Wyrmreach: its dragons and materials, Anelse and the Last Light, the four God Dragons (their talk, the
## accord, the ten tasks, the fight and the fang), their gifts (Z, X, the rebate, taming dragons). Run: -- --wyrmtest
var g
var fails = 0

func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok: fails += 1


func frames(n: int) -> void:
	for i in n: await get_tree().process_frame


func called() -> int: return g.enemies.filter(func(q): return is_instance_valid(q) and q.has_meta("rgodM")).size()


## you stand by its nest and it rises
func fight_at(id: String):
	var N := Wyrm.poi("gnest", id)
	g.player.x = N.x + 0.5; g.player.z = N.z + 40.0
	g.wyrm.start_fight(id)
	g.strikes.ask(g.wyrm.fight.e)
	return g.wyrm.fight.e


## every dragon, god and Anelse fights by its own real attacks (data/foes), standing on its feet, and bites forward
func attacks(ge) -> void:
	var p = g.player; var none: Array = []; var k := {}
	for t in Wyrm.RWY:
		for age in 3:
			var d = g.spawn(Wyrm.def(t, age), p.x + 30.0, p.z)
			g.strikes.ask(d)
			if d.sk_on != 1 or d.fly: none.append(d.m.name)
			elif t == "fire": k[age] = float(Strikes.find(d.sk_row, "bite").reach)
			g.enemies.erase(d); d.queue_free()
	check(none.is_empty(), "all twelve kinds of dragon, at every age, fight by real attacks, on their feet %s" % [none if not none.is_empty() else ""])
	check(k[0] < k[1] and k[1] < k[2], "the older the dragon, the further it bites (%.1f, %.1f, %.1f m)" % [k[0], k[1], k[2]])
	for m in Wyrm.RGOD.keys().map(func(id): return g.wyrm._god_def(id)) + [Wyrm.anelse_def()]:
		var b = g.spawn(m, p.x + 60.0, p.z)
		g.strikes.ask(b)
		check(b.sk_on == 1 and not b.fly and b.sk_row.attacks.size() >= 14 and b.sk_row.has("phase"), "%s fights by attacks of its own (%d)" % [m.name, b.sk_row.get("attacks", []).size()])
		g.enemies.erase(b); b.queue_free()
	var a: Animation = ge.look.anim.get_animation("attack_bite"); var far := -9.0
	for t in a.get_track_count():
		if a.track_get_type(t) == Animation.TYPE_POSITION_3D and str(a.track_get_path(t)).ends_with(":root"): far = a.position_track_interpolate(t, 0.55).z
	check(far > 1.0, "a God Dragon's body goes with its bite, not back from it (%.1f)" % far)


func _ready() -> void:
	g = get_parent()
	await get_tree().process_frame
	Saves.delete_slot(5)
	g.new_game(5)
	g.talk_ui.no_intros = true
	await frames(3)
	var p = g.player
	var W: Wyrm = g.wyrm
	p.hp = 1e9; p.max_hp = 1e9
	# materials and dragons
	var wm: Array = g.craft.MATS.filter(func(m): return m.b == "wyrm")
	check(wm.size() == 25 and g.craft.WBASE.has("wyrm"), "the Wyrmreach's 25 materials (%d)" % wm.size())
	check(Wyrm.RWY.size() == 12, "twelve kinds of dragon")
	var d0 := Wyrm.def("shadow", 2)
	check(d0.name == "Elder Shadow Dragon" and d0.elder and d0.body == "dragon" and d0.el == "void", "an Elder Shadow Dragon")
	var n := 0; var eld := 0
	for i in 400:
		var m = Wyrm.wild_mon(120)
		if m != null: n += 1; eld += 1 if m.wage == 2 else 0
	check(n > 200 and n < 300 and eld > 40, "most of what lives in the far north is dragons, many of them old (%d, %d elder)" % [n, eld])
	# the places
	Wyrm.ensure()
	var A := Wyrm.poi("anelse")
	check(not A.is_empty() and Wild.land_at(A.x, A.z) == "wyrm", "Anelse's Nest is in the Wyrmreach")
	for id in Wyrm.RGOD:
		var N := Wyrm.poi("gnest", id)
		check(not N.is_empty() and Wild.land_at(N.x, N.z) == "wyrm", "%s's nest is in the Wyrmreach (%d, %d)" % [Wyrm.RGOD[id].n, N.x, N.z])
	var K := Wyrm.poi("vking")
	check(Wild.land_at(K.x, K.z) == "desert", "the Chained King's place is in the desert")
	# a dragon in the wild
	g.enter_wild(); await frames(3)
	p.x = A.x + 0.5; p.z = A.z + 30.0
	for i in 5: W.tick(0.05)
	await frames(2)
	check(W.deco.has("anelse:"), "Anelse stands in her nest")
	var dn: int = g.enemies.size()
	p.z = A.z + 0.5 + Wyrm.ANSC * 0.33
	check(W.anelse_near() != null, "you can reach the Last Light at her feet")
	g._interact_rest()
	check(not W.an.is_empty() and p.bag.any(func(it): return it.get("name", "") == "The Last Light" and it.get("an_bound", false)), "pull the Last Light out: Anelse wakes")
	check(g.guard == W.an.e and W.an.e.m.name.begins_with("Anelse"), "she fights you for it")
	p.z = A.z + 200.0
	W.tick(0.05)
	check(W.an.is_empty() and not p.bag.any(func(it): return it.get("name", "") == "The Last Light"), "run, and the blade goes back to her")
	p.z = A.z + 4.0
	W.pull()
	var e = W.an.e
	e.hp = 0.0; g.kill(e)
	check(int(W.anst().won) == 1 and p.bag.any(func(it): return it.get("name", "") == "The Last Light" and not it.get("an_bound", false)), "beat her and the Last Light is yours")
	check(W.anelse_near() == null, "and she doesn't guard it any more")
	# a God Dragon
	var N2 := Wyrm.poi("gnest", "ruler")
	p.x = N2.x + 0.5; p.z = N2.z + 60.0
	for i in 5: W.tick(0.05)
	await frames(2)
	check(W.gods.has("ruler") and W.gods.ruler.dormant, "Regnathar lies in his nest")
	check(int(W.G().ruler.met) == 1 and g.stations.visible and g.stations.mode == "rgod", "he speaks when you come near")
	check(g.vast.lore_ok(g.vast.D.RLORE.filter(func(c): return c.id == "g_ruler")[0]), "and his chapter of the Chronicle opens")
	check(W.nests().has("ruler"), "you've visited his nest")
	g.stations.act("wyally", "ruler")
	check(int(W.G().ruler.pact) == 0, "an accord costs 30 divine materials")
	var dv: Array = g.craft.MATS.filter(func(m): return m.b in ["divine", "wyrm"] and int(m.rar) >= 5)
	p.mats[dv[0].id] = 40
	var oc: int = W.offer_count()
	g.stations.act("wyally", "ruler")
	check(int(W.G().ruler.pact) == 1 and W.offer_count() == oc - 30, "bring 30 and he takes you into his service")
	g.stations.close()
	# the first task: tame two creatures
	g.life.tames = int(g.life.get("tames", 0))
	W.tick(0.05)
	g.life.tames += 2; W.ts = 0.0; W.tick(0.05)
	check(int(W.G().ruler.q) == 1, "task 1: tame two creatures")
	for i in 10:
		var de = g.spawn(Wyrm.def("fire", 2), p.x + 3, p.z); de.hp = 0.0; g.kill(de)
	check(int(W.G().ruler.q) == 2, "task 2: slay ten Elder Dragons")
	g.prog.giants = {"titan": {"frostdragon": Time.get_unix_time_from_system() + 5}, "lair": {}}
	W.ts = 0.0; W.tick(0.05)
	check(int(W.G().ruler.q) == 3, "task 3: defeat Glacivar")
	for id in Wyrm.RGOD: W.nests()[id] = 1
	W.ts = 0.0; W.tick(0.05)
	check(int(W.G().ruler.q) == 4, "task 4: visit every nest")
	W.G().ruler.q = 6
	p.mats[dv[0].id] = 20
	g.stations.msg = ""
	W.god_page = "ruler"; g.stations.open("rgod"); await frames(1)
	g.stations.act("wygive", "ruler")
	check(int(W.G().ruler.q) == 7, "give the materials he asks for")
	W.G().ruler.q = 9; W.G().ruler.c = 79.0
	var de2 = g.spawn(Wyrm.def("bone", 0), p.x + 3, p.z); de2.hp = 0.0; g.kill(de2)
	check(W.gift("ruler"), "ten tasks: Regnathar gives you his Crown-right")
	g.stations.close()
	# taming a dragon
	var td = g.spawn(Wyrm.def("storm", 1), p.x + 2.0, p.z)
	td.hp = td.max_hp * 0.2
	W.tick(0.05)
	check(W.tame_near() != null, "a weakened dragon can be tamed")
	g._interact_rest()
	check(g.mounts.riding() and g.mounts.ride.tame and g.mounts.ride.c.get("wy", "") == "storm", "you leap onto the Storm Dragon's back")
	g.mounts.dismount(true)
	# the gifts of space, time and wealth
	W.G().space.gift = 1; W.G().time.gift = 1; W.G().wealth.gift = 1
	check(W.space_step(), "Z without the Star tells you what you need")
	W._give_gift("space")
	check(W.has_star(), "Astraveth's Folded Star")
	var x0: float = p.x; var z0: float = p.z
	W.zcd = 0.0; W.space_step()
	check(Vector2(p.x - x0, p.z - z0).length() > 15.0, "Z: step through space (%.1f tiles)" % Vector2(p.x - x0, p.z - z0).length())
	var se = g.spawn(Wyrm.def("wind", 0), p.x + 4, p.z)
	check(W.slow_time() and W.slow_on > 0.0, "X: time slows around you")
	W.tick(0.1)
	check(se.slow > 0.0, "the dragons near you crawl")
	check(W.slow_time() and W.slow_cd > 40.0, "and Chronavar's patience takes 45 s to return")
	W.coins_seen = -1; W.tick(0.01)
	p.coins = 10000; W.coins_seen = 10000
	p.coins -= 1000; W.tick(0.01)
	check(p.coins == 9150, "Aurumvex's Favour: 15 percent of what you spend comes back (%d)" % p.coins)
	# fighting a God Dragon
	var N3 := Wyrm.poi("gnest", "wealth")
	p.x = N3.x + 0.5; p.z = N3.z + 140.0
	for i in 3: W.tick(0.05)
	W.start_fight("wealth")
	var ge = W.fight.e
	check(ge.m.name.begins_with("Aurumvex") and not ge.dormant and g.guard == ge, "fight Aurumvex")
	attacks(ge)
	ge.hp = 0.0; g.kill(ge)
	check(int(W.G().wealth.dead) == 1 and g.pickups.any(func(q): return q.kind == "item" and q.it.get("name", "") == "Aurumvex's Fang"), "she falls, and her fang is yours")
	for i in 3: W.tick(0.05)
	check(not W.gods.has("wealth"), "she never rises again")
	# what the others do besides their attacks
	fight_at("ruler")
	for i in 3: W.fight.sp = 0.0; W._fight_tick(0.01)
	check(called() == 2, "Regnathar has two of his dragons at his side however often he calls (%d)" % called())
	var one = g.enemies.filter(func(q): return q.has_meta("rgodM"))[0]
	g.enemies.erase(one); one.queue_free(); W.fight.sp = 0.0; W._fight_tick(0.01)
	check(called() == 1, "one falls: no other comes while its brother still flies")
	p.z += 400.0; W._fight_tick(0.01)
	check(W.fight.is_empty() and called() == 0, "walk away and they are gone with him")
	var sp = fight_at("space"); var at := Vector2(sp.x, sp.z)
	W.fight.sp = 0.0; W._fight_tick(0.01)
	check(Vector2(sp.x, sp.z) == at, "Astraveth only folds the distance as an attack of its own, never in the middle of one")
	p.z += 400.0; W._fight_tick(0.01)
	# the page, the map, the save
	W.god_page = "time"; g.stations.open("rgod"); await frames(2); g.stations.close()
	g.worldmap.open(); await frames(2); g.worldmap.close()
	g.save_now()
	var prg := Saves.load_prog(5)
	check(prg.get("rgod", {}).get("ruler", {}).get("gift", 0) == 1 and prg.get("ran", {}).get("won", 0) == 1 and prg.get("rgnest", {}).size() == 4, "it all saves")
	check("rgod" in Chars.WORLD_KEYS and "ran" in Chars.WORLD_KEYS, "the God Dragons and Anelse belong to the world")
	g.prog.erase("rgod"); g.prog.erase("ran"); g.prog.erase("rgnest")
	check(not W.gift("ruler") and int(W.anst().won) == 0, "an old save without them still loads")
	Saves.delete_slot(5)
	print("WYRMTEST ", "OK" if fails == 0 else "FAILED", " (%d failed)" % fails)
	get_tree().quit()
