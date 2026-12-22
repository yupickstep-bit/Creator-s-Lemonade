extends Node
## The Gilded Lemon: its own house in Aldmoor (sign, solid walls, a door), the inside (Tansy at the counter, Pip, Quiet
## Wren, the shop's story the first time), lemonade potions (buy, satchel limit, drink with R: heal, mana, timed
## blessings through prog.elix, no stacking), rumours (one at a time, prices, the guild board, what Aldmoor says, a boast
## that falls flat), whispers and secret missions (21+ with goal, place and reward; every place exists; hunt, visit,
## slay, bring and floor goals finish; turn-in pays; the Chronicle writes them down), the shop's own mission and the
## Creator's Lemonade, the quest tracker, the page's buttons, saving, and an older save without any of it.
## Run: -- --lemonadetest
var g
var fails = 0

func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok: fails += 1


func frames(n: int) -> void:
	for i in n: await get_tree().process_frame


func station(key: String):
	for s in g.town.stations:
		if s.key == key: return s
	return null


func _ready() -> void:
	g = get_parent()
	await get_tree().process_frame
	Saves.delete_slot(5)
	g.new_game(5)
	g.talk_ui.no_intros = true
	await frames(3)
	var Lm: Lemonade = g.lemon
	var p = g.player
	var N: int = g.town.N
	# ---- the house in the street
	g.enter_town(false)
	await frames(2)
	var LR: Array = AldmoorMap.LEMON.r
	var lx := int(LR[0]); var lz := int(LR[1]); var lw := int(LR[2]); var ld := int(LR[3])
	var dx := float(lx) + float(lw) / 2.0
	check(g.town.rooms.any(func(r): return r.id == "lemon") and not g.town.stations.any(func(s): return s.key == "door:lemon"), "the Gilded Lemon stands in Aldmoor, a real house you walk into (no door station)")
	var solid := true
	for z in range(lz, lz + ld): solid = solid and g.dun.map[z * N + lx] != 0 and g.dun.map[z * N + lx + lw - 1] != 0
	for x in range(lx, lx + lw): solid = solid and g.dun.map[(lz + ld - 1) * N + x] != 0
	check(solid and g.dun.map[(lz - 1) * N + floori(dx)] == 0 and g.dun.map[(lz - 2) * N + floori(dx)] == 0, "its walls are solid and the way to its door is clear")
	var signs := 0
	for c in g.town.get_children():
		for l in c.find_children("*", "Label3D", true, false):
			if (l as Label3D).text == "The Gilded Lemon": signs += 1
	check(signs >= 2, "a sign with its name over the door (%d faces)" % signs)
	# ---- inside: walk in through the door
	var walked := true
	var LRm: Dictionary = g.town.rooms.filter(func(r): return r.id == "lemon")[0]
	var ld0: Vector2 = LRm.door; var ln: Vector2 = LRm.nv
	var a0: Vector2 = ld0 + ln * 3.0; var a1: Vector2 = ld0 - ln * 3.0
	p.x = a0.x; p.z = a0.y
	for i in range(1, 76):
		var q: Vector2 = a0.lerp(a1, i / 75.0)
		if g.dun.collide(q.x, q.y, 0.3): walked = false; break
		p.x = q.x; p.z = q.y; await frames(1)
	check(walked and g.town.room == "lemon" and g.town.inside == "" and station("lemon") != null and station("lemon_rum") != null and station("lemon_info") != null, "walk in through its door: Tansy's counter, Pip's table, Quiet Wren's booth")
	check(g.talk_ui.visible and bool(Lm.S().get("seen", false)), "the first time in, the shop's story is told")
	g.talk_ui.intro_end(); await frames(1)
	var counter := 0
	var crow := lz + ld - 5   # the counter, three tiles in from the back wall
	for x in range(lx + 2, lx + lw - 2): counter += 1 if g.dun.map[crow * N + x] != 0 else 0
	check(counter >= 6, "the counter is solid (%d tiles)" % counter)
	check(g.soundtrack.mood_now() == "lemonade", "the shop plays its own tune (%s)" % g.soundtrack.mood_now())
	# ---- the lemonade
	g._station_go(station("lemon")); await frames(2)
	check(g.stations.visible and g.stations.mode == "lemon" and Lm.tab == "lemon", "Tansy opens the shop page")
	check(g.stations.buttons.filter(func(b): return b.act == "lmbuy").size() == 8, "eight lemonades on the shelf (the Creator's is not, yet)")
	p.coins = 5000
	var c0: int = p.coins
	var pr := Lm.price(Lm.potion("sunburst"))
	g.stations.act("lmbuy", "sunburst")
	check(Lm.have("sunburst") == 1 and p.coins == c0 - pr and str(Lm.S().pick) == "sunburst", "buying a Lemon Sunburst: %d coins, in the satchel, marked ready" % pr)
	for i in 4: g.stations.act("lmbuy", "sunburst")
	check(Lm.have("sunburst") == 3, "the satchel holds three of a kind")
	g.stations.act("lmbuy", "bitterpeel"); g.stations.act("lmbuy", "ashfizz")
	g.stations.close(); await frames(1)
	p.hp = p.max_hp * 0.3; p.mana = 0.0
	var hp0: float = p.hp
	Lm.drink_cd = 0.0
	Lm.drink_next()
	check(p.hp > hp0 + p.max_hp * 0.5 and Lm.have("sunburst") == 2, "R drinks the ready bottle: it heals (%d -> %d)" % [hp0, p.hp])
	check((g.prog.elix as Array).any(func(e): return e.n == "Lemon Sunburst" and e.k == "regen"), "and keeps mending for a while (an elixir blessing)")
	Lm.drink_cd = 0.0; Lm.drink_next()
	check((g.prog.elix as Array).filter(func(e): return e.n == "Lemon Sunburst").size() == 1, "a second cup refreshes the blessing, it does not stack")
	var dmg0 := float(p.st.get("dmg", 0.0))
	Lm.drink("bitterpeel")
	check(float(p.st.get("dmg", 0.0)) > dmg0 + 0.1, "Bitterpeel Tonic: harder blows (%.2f -> %.2f)" % [dmg0, float(p.st.get("dmg", 0.0))])
	Lm.drink("ashfizz")
	check(is_equal_approx(p.mana, p.mana_max()), "Ashlemon Fizz fills your mana")
	check(ResourceLoader.exists("res://assets/ui/lemon/sunburst.png") and load("res://assets/ui/lemon/creator.png") is Texture2D, "every lemonade has its own icon")
	# ---- rumours
	g._station_go(station("lemon_rum")); await frames(2)
	check(g.stations.mode == "lemon_rum" and Lm.tab == "rum" and g.stations.buttons.filter(func(b): return b.act == "lmrum").size() >= 6, "Pip offers the rumours")
	var sp0: int = g.stations.price({"cat": "potion", "name": "Healing Potion", "rar": 1})
	var rc0: int = g.quests.refresh_cost()
	g.stations.act("lmrum", "watered")
	var sp1: int = g.stations.price({"cat": "potion", "name": "Healing Potion", "rar": 1})
	check(not Lm.rum().is_empty() and sp1 < sp0, "spreading \"the traders water their wares\": merchants drop their prices (%d -> %d)" % [sp0, sp1])
	g.stations.act("lmrum", "titan")
	check(str(Lm.S().rum.id) == "watered", "one rumour at a time")
	var P: Dictionary = Talk.people(g).filter(func(q): return not q.divine)[0]
	var gos := ""
	for i in 40:
		gos = Talk.gossip(g, P, {"n": 1})
		if gos.contains("water"): break
	check(gos.contains("water"), "the town passes it on (%s)" % gos.left(60))
	var said := ""
	for i in 20:
		said = g.chron.remark({"d": {"k": "guard"}})
		if said.contains("merchant") or said.contains("Watered"): break
	check(said.contains("merchant") or said.contains("Watered"), "and the guards mention it as you pass")
	Lm.S().rum.u = Lm.now() - 1.0
	Lm.t = 0.0; Lm.tick(0.1)
	check(Lm.rum().is_empty() and Lm.S().rum.is_empty() and g.stations.price({"cat": "potion", "name": "Healing Potion", "rar": 1}) == sp0, "it wears off, and prices go back")
	g.stations.act("lmrum", "titan")
	check(g.quests.refresh_cost() == 0 and rc0 > 0, "a Titan seen from the walls: the guild board's refresh costs nothing")
	Lm.S().rum = {}
	g.chron.ren = 0
	g.stations.act("lmrum", "oldblood")
	check(bool(Lm.S().rum.flop) and Lm.price_k(g) > 1.0, "a nobody claiming Aldren's blood: it falls flat and the traders charge more")
	var gl := ""
	for i in 20:
		gl = g.chron.greet_line(true)
		if gl.contains("Aldren") or gl.contains("bold") or gl.contains("Bold"): break
	check(gl.contains("Aldren") or gl.contains("Bold"), "people laugh about it (%s)" % gl.left(50))
	Lm.S().rum = {}
	var cl0: int = p.coins
	g.stations.act("lmrum", "lemonrush")
	check(p.coins > cl0 and Lm.lemon_k() > 1.0, "\"lemons are running out\": Tansy pays you a cut, and her prices go up")
	Lm.S().rum = {}
	g.stations.close()
	# ---- secret missions: the list
	var MS: Array = Lemonade.D.missions
	check(MS.size() >= 21, "%d secret missions (and the shop's own)" % MS.size())
	var good := true; var bad := []
	var kinds := {}
	for m in MS + [Lemonade.D.creator]:
		var G: Dictionary = Lm.goal(m) if m.has("goal") else m.steps[0]
		kinds[str(G.t)] = true
		var at := str(G.get("at", m.get("at", "")))
		var ok: bool = str(m.get("n", "")) != "" and str(m.get("info", "")) != "" and (m.get("rw", {}) as Dictionary).size() > 0
		if str(G.t) in ["hunt", "visit"]: ok = ok and not Lm.place(at).is_empty()
		if str(G.t) == "bring": ok = ok and g.craft.MATI.has(str(G.mat))
		if str(G.t) in ["hunt", "slay"]: ok = ok and (DB.BODY.has(str(G.body)) or DB.WEAK.has(str(G.body)))
		if m.has("rw") and m.rw.has("potion"): ok = ok and not Lm.potion(str(m.rw.potion)).is_empty()
		if not ok: good = false; bad.append(m.id)
	check(good, "every mission has a goal, a real place, a real foe or material, and a reward %s" % str(bad))
	check(kinds.has("hunt") and kinds.has("visit") and kinds.has("slay") and kinds.has("bring") and kinds.has("floor"), "hunts, visits, slayings, errands and the Depths")
	# ---- whispers
	g._station_go(station("lemon_info")); await frames(2)
	check(g.stations.mode == "lemon_info" and Lm.tab == "info" and g.stations.buttons.filter(func(b): return b.act == "lminfo").size() == 5, "Quiet Wren sells five whispers at a time")
	var ci: int = p.coins
	var ip := Lm.info_price(Lm.mission("millbrook"))
	g.stations.act("lminfo", "millbrook")
	check(str(Lm.st("millbrook").get("st", "")) == "on" and p.coins == ci - ip and Lm.tab == "miss", "a whisper bought (%d coins): The Short Measure is on" % ip)
	g.prog.best = 12
	for id in ["ashford", "greenhollow", "mossdale"]: g.stations.act("lminfo", id)
	check(Lm.active().size() == 4, "four missions at once")
	var nwh: int = Lm.whispers().size()
	g.stations.act("lminfo", "oakmere")
	check(Lm.active().size() == 4 and Lm.st("oakmere").is_empty(), "but no more than four (%d whispers left to buy)" % nwh)
	await frames(2)
	check(g.stations.buttons.filter(func(b): return b.act == "lmturn").size() == 4, "the missions page lists them with a turn-in each")
	g.stations.close()
	var TL: Array = g.story.lines()
	check(TL.any(func(l): return str(l[0]).begins_with("Secret: ")), "the quest tracker shows them")
	# ---- bring: Clover for Greenhollow
	var GH := Lm.mission("greenhollow")
	check(not Lm.ready(GH), "Greenhollow's clover: not yet")
	p.mats["plains.herb.0"] = 7
	check(Lm.ready(GH), "with seven Clover in your pouch, it can be turned in")
	var cg: int = p.coins
	var r1 := Lm.turn_in("greenhollow")
	check(str(Lm.st("greenhollow").st) == "done" and int(p.mats.get("plains.herb.0", 0)) == 1 and p.coins == cg + 180 and Lm.have("honeylemon") == 1, "turned in: the clover goes, 180 coins and a Honeylemon Draught come (%s)" % r1.left(50))
	# ---- slay: spiders in the forest
	var MD := Lm.mission("mossdale")
	var spider_m: Dictionary = DB.MONS.filter(func(q): return q.body == "spider" and not q.get("boss", false))[0]
	g.in_wild = true
	Lm.on_kill(_fake_enemy(spider_m, Wild.WC, Wild.WC))
	check(int(Lm.st("mossdale").get("have", 0)) == 0, "a spider on the plains does not count")
	var fz := _forest_spot()
	for i in 12: Lm.on_kill(_fake_enemy(spider_m, fz.x, fz.y))
	check(str(Lm.st("mossdale").st) == "ready" and int(Lm.st("mossdale").have) >= 12, "twelve spiders: The Webs are done")
	g.in_wild = false
	# ---- the real world: a hunt and a visit
	g.enter_wild()
	await frames(5)
	var hs := Lm.hunt_spot(Lm.mission("millbrook"))
	check(hs != Vector2.INF, "Tallyman Grisk waits by Millbrook (%d, %d)" % [hs.x, hs.y])
	var badh: Array = []; var nh := 0
	for m in Lm.all_missions():
		if str(Lm.goal(m).get("t", "")) != "hunt": continue
		nh += 1
		var q := Lm.hunt_spot(m)
		if q == Vector2.INF or not Lm.open_at(q) or SafeZone.near(g, q.x, q.y): badh.append("%s (%d, %d)" % [m.id, q.x, q.y])
	check(nh >= 8 and badh.is_empty(), "all %d hunted foes wait on open ground you can walk to: no cliff, rock or water under or round them (icemere, emberfall and halo were in the cliffs) %s" % [nh, str(badh)])
	# the shelf's pictures are kept between frames (loaded inside _draw and dropped, a texture is freed before the frame is drawn: white squares)
	check(Lm.on_shelf().all(func(pp): return Lm.icon(str(pp.id)) != null and Lm.icon(str(pp.id)) == Lm._icons.get(str(pp.id))), "every potion on the shelf has its picture, kept by the shop")
	p.x = hs.x + 20.0; p.z = hs.y
	await frames(3)
	Lm.t = 0.0; Lm.tick(0.1)
	await frames(2)
	var grisk = null
	for e in g.enemies:
		if e.get_meta("lsm", "") == "millbrook": grisk = e
	check(grisk != null and str(grisk.m.name) == "Tallyman Grisk", "come near and he is there, named")
	if grisk != null:
		check(grisk.max_hp > 0 and grisk.m.body == "goblin", "a goblin, tougher than most (%d hp)" % grisk.max_hp)
		check(int(grisk.get_meta("lv")) <= Wild.level_at(hs.x, hs.y) + 1, "the first hunt is a fair fight for a new knight: level %d (the land's %d), %d hp" % [int(grisk.get_meta("lv")), Wild.level_at(hs.x, hs.y), grisk.max_hp])
		g.quests.on_kill(grisk)
	check(str(Lm.st("millbrook").st) == "ready", "kill him and the mission is done")
	var AS := Lm.place("town:Ashford")
	p.x = AS.x + 3.0; p.z = AS.z
	g.sky.tod = 0.25   # noon
	Lm.t = 0.0; Lm.tick(0.1)
	check(str(Lm.st("ashford").st) == "on", "Ashford's bell rings at night, not at noon")
	g.sky.tod = 0.7
	Lm.t = 0.0; Lm.tick(0.1)
	check(str(Lm.st("ashford").st) == "ready", "standing at Ashford's well after dark does it")
	# ---- turn the rest in; the Chronicle notices
	var dn0 := Lm.done_n()
	var ib: int = p.bag.size()
	for id in ["millbrook", "ashford", "mossdale"]: Lm.turn_in(id)
	check(Lm.done_n() == dn0 + 3 and int(Lm.S().get("credit", 0)) == 60 and p.bag.size() == ib + 1 and Lm.have("moonrind") == 1, "rewards: coins, Wren's goodwill, an item, a Moonrind Cordial")
	g.chron.check()
	check(g.chron.C().deeds.has("lemon1") and not g.chron.C().deeds.has("lemon10"), "the Chronicle writes it down")
	var ren0: int = g.chron.renown()
	Lm.S().fame = int(Lm.S().get("fame", 0)) + 5
	check(g.chron.renown() == ren0 + 5, "and word of your missions adds to your renown")
	check(Lm.info_price(Lm.mission("oakmere")) < roundi(float(Lm.mission("oakmere").rw.coins) * 0.35 / 10.0) * 10, "Wren's goodwill comes off the next whisper")
	# ---- the Depths
	g.prog.best = 9
	Lm.S().m["warden"] = {"st": "on", "have": 0, "step": 0, "day": 0}   # Wren sells it later in her list
	Lm.t = 0.0; Lm.tick(0.1)
	check(str(Lm.st("warden").st) == "on", "the warden's page: not yet at floor 9")
	g.prog.best = 10
	Lm.t = 0.0; Lm.tick(0.1)
	check(str(Lm.st("warden").st) == "ready", "floor 10 does it")
	# ---- the shop's own mission
	check(Lm.done_n() == 4 and not Lm.whispers().any(func(m): return m.id == "creator"), "the shop's own mission waits until you have done %d" % int(Lm.shop().creator_after))
	Lm.turn_in("warden")
	for m in MS:
		if Lm.done_n() >= 5: break
		if Lm.st(m.id).is_empty(): Lm.S().m[m.id] = {"st": "done", "have": 0, "step": 0, "day": 0}
	check(Lm.whispers()[0].id == "creator" and Lm.info_price(Lm.whispers()[0]) == 0, "then Tansy has something to tell you, for free")
	for id in Lm.active().map(func(m): return m.id): Lm.drop(id)
	check(Lm.buy_info("creator").begins_with("Wren leans") and str(Lm.goal(Lm.mission("creator")).t) == "hunt", "The Creator's Last Page: first, the Sour Warden")
	var cs := Lm.hunt_spot(Lm.mission("creator"))
	p.x = cs.x + 10.0; p.z = cs.y
	Lm.t = 0.0; Lm.tick(0.1)
	await frames(2)
	var warden = null
	for e in g.enemies:
		if e.get_meta("lsm", "") == "creator": warden = e
	check(warden != null and str(warden.m.name) == "the Sour Warden", "the Sour Warden guards the old stones")
	if warden != null: Lm.on_kill(warden)
	check(int(Lm.st("creator").step) == 1 and str(Lm.st("creator").st) == "ready", "the page is yours: take it back to Tansy")
	p.x += 400.0
	Lm.t = 0.0; Lm.tick(0.1)
	g.enter_town(false); await frames(2)
	p.x = station("lemon").x; p.z = station("lemon").z; await frames(2)
	g._station_go(station("lemon")); await frames(1)
	g.stations.act("lmtab", "miss"); await frames(2)
	check(g.stations.buttons.any(func(b): return b.act == "lmturn" and b.arg == "creator" and b.on), "Tansy will take the page")
	g.stations.act("lmturn", "creator"); await frames(2)
	check(bool(Lm.S().get("creator", false)) and Lm.have("creator") == 1 and g.talk_ui.visible, "she reads it to you, and the Creator's Lemonade is back")
	g.talk_ui.intro_end(); await frames(1)
	check(Lm.on_shelf().any(func(q): return q.id == "creator"), "on the shelf for good")
	g.chron.check()
	check(g.chron.C().deeds.has("lemonshop"), "and in your Chronicle")
	p.hp = 1.0
	Lm.drink("creator")
	check(is_equal_approx(p.hp, p.max_hp) and (g.prog.elix as Array).filter(func(e): return e.n == "The Creator's Lemonade").size() == 3, "it does everything at once")
	# ---- the R key and its binding
	check(Final.ACTIONS.any(func(a): return a[0] == "lemon" and a[2] == KEY_R), "R is a rebindable action: Drink lemonade")
	# ---- saving, and an older save
	g.save_now()
	var prg := Saves.load_prog(5)
	check(prg.get("lemon", {}).get("creator", false) and (prg.lemon.m as Dictionary).size() >= 6 and prg.lemon.has("bag"), "it all saves (prog.lemon)")
	g.prog.erase("lemon")
	Lm.t = 0.0; Lm.tick(0.1)
	check(Lm.done_n() == 0 and Lm.active().is_empty() and is_equal_approx(Lemonade.price_k(g), 1.0) and g.stations.price({"cat": "potion", "name": "Healing Potion", "rar": 1}) > 0, "an older save without the shop: nothing breaks, nothing owed")
	Saves.delete_slot(5)
	print("LEMONADETEST ", "OK" if fails == 0 else "FAILED", " (%d failed)" % fails)
	get_tree().quit()


func _fake_enemy(m: Dictionary, x: float, z: float):
	var o := FakeFoe.new(); o.m = m; o.x = x; o.z = z
	return o


func _forest_spot() -> Vector2:
	for c in Realms.caves:
		if c.bk == "forest": return Vector2(c.x, c.z)
	return Vector2(Wild.WC, Wild.WC)


class FakeFoe extends RefCounted:
	var m := {}
	var x := 0.0
	var z := 0.0
	var minion := false
