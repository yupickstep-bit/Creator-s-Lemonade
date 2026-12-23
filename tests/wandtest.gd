extends Node
## wand gemstones and spells, the eight wand woods, the Wand Shop and its magic anvil, wand-making materials,
## old saves' gems. Run: -- --wandtest
var g
var fails := 0

func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok: fails += 1


func frames(n: int) -> void:
	for i in n: await get_tree().process_frame


func key(k: Key) -> void:
	var e := InputEventKey.new(); e.physical_keycode = k; e.keycode = k; e.pressed = true
	g._unhandled_input(e)


func _ready() -> void:
	g = get_parent()
	await get_tree().process_frame
	# the data
	check(DB.IT.SHK.ember.n == "Ruby" and DB.IT.SHK.frost.n == "Sapphire", "gems are gemstones now (Ruby, Sapphire...)")
	check(Wands.RWANDS.all(func(W): return DB.weapon_by_name(W[0]).get("wand", false)), "the eight wand woods are weapons")
	var gm := Wands.make_gem("ember", 0)
	check(gm.name == "Ruby" and Wands.spell_of(gm)[0] == "Firebolt", "a Common Ruby teaches Firebolt")
	check(Wands.spell_of(Wands.make_gem("ember", 3))[0] == "Flame Wave" and Wands.spell_of(Wands.make_gem("ember", 4))[0] == "Meteor", "rarer gems teach stronger spells")
	check(DB.make_gem(2).cat == "shd" and Wands.RGEM.has(DB.make_gem(2).sk), "found gems are gemstones")
	var w0 := Wands.make_wand(0); var w4 := Wands.make_wand(4)
	check(Wands.is_wand(w0) and Wands.slots(w0) == 1 and Wands.slots(w4) == 5, "a Willow Wand has 1 slot, a Starwood Wand 5")
	check(g.craft.MATI.has("arcana.wwood.0") and g.craft.MATI["arcana.wcore.7"].n == "World Core", "wand-wood and spell cores are materials")
	check(str(Wands.gem_icon(gm).resource_path).contains("assets/icons/gems/"), "gems have the art pack's cut-stone picture")
	Saves.delete_slot(5)
	g.new_game(5)
	await frames(2)
	var p = g.player
	# the Wand Shop and its anvil stand in Aldmoor
	var keys: Array = g.town.stations.map(func(s): return s.key)
	check("wshop" in keys and "manvil" in keys, "Aldmoor has the Wand Shop and a magic anvil")
	var ws = g.town.stations.filter(func(s): return s.key == "wshop")[0]
	check(not g.dun.is_wall(ws.x, ws.z), "you can walk up to it (inside the shop, 21 Dec 2026)")
	# a beginner's purse: a wand with its gem, another gem and three potions, and most of the 5000 coins are left
	var first: Dictionary = Wands.for_sale(g, 0)
	var cost: int = roundi((first.p + Wands.GEMP[0]) * Wands.price_mul(g)) + 3 * g.stations.price({"cat": "potion", "rar": 0})
	check(first.w.sock.size() == 1 and cost < 2500, "a beginner's wand with its gem, one gem more and three potions cost %d" % cost)
	check(Wands.craft_cost(g, 0) < first.p, "and making the plainest wand is cheaper than buying it (%d, %d)" % [Wands.craft_cost(g, 0), first.p])
	# and it holds its own: ten seconds of its bolts (mana and what comes back of it) against ten of the sword everybody starts with
	var bolt: Dictionary = DB.PATS.bolt; var iron := DB.make_weapon(DB.weapon_by_name("Iron Sword"), 0)
	var plain := DB.make_weapon(DB.weapon_by_name("Willow Wand"), 0)
	var casts := minf(10.0 / float(bolt.cd), (float(p.mana_max()) + 10.0 * float(p.st.manaR)) / Skills.mana_cost(g, "bolt"))
	var magic := casts * float(plain.dmg); var steel := 10.0 / float(iron.cd) * float(iron.dmg)
	check(magic > steel * 0.75, "ten seconds of a Willow Wand's bolts do %.0f, of an Iron Sword %.0f" % [magic, steel])
	# buying
	p.coins = 2000000
	g.stations.open("wands"); g.stations.queue_redraw(); await frames(2)
	var stock := Wands.stock(g)
	check(stock.size() == 4 and stock.all(func(o): return o.w.sock.size() == Wands.slots(o.w)), "four wands for sale, gems set")
	var c0: int = p.coins
	g.stations.act("wbuy", 1)
	check(p.bag.size() == 1 and Wands.is_wand(p.bag[0]) and p.coins < c0, "buying a wand")
	check(Wands.stock(g)[1].w != p.bag[0] and Wands.stock(g)[1].w.sock.size() == 2, "the next one on the shelf has its gems too")
	g.stations.act("wgem", ["frost", 1])
	check(p.bag.back().cat == "shd" and p.bag.back().sk == "frost" and p.bag.back().rar == 1, "buying a gem")
	for t in ["gems", "anvil", "craft"]:
		g.stations.act("tab", t); g.stations.queue_redraw(); await frames(1)
	check(g.stations.tab == "craft", "every tab draws")
	# the anvil: take gems out, set them in
	var w: Dictionary = p.bag[0]
	g.stations.act("tab", "anvil"); g.stations.act("wsel", 0)
	var n0: int = w.sock.size()
	g.stations.act("wout", 0)
	check(w.sock.size() == n0 - 1 and p.bag.back().cat == "shd", "taking a gem out")
	var gi: int = -1
	for i in p.bag.size():
		if p.bag[i].cat == "shd" and p.bag[i].sk == "frost": gi = i
	g.stations.act("wset", gi)
	check(w.sock.size() == n0 and w.sock.back().sk == "frost", "setting a gem in: it goes on the next key")
	# crafting
	p.mats["arcana.wwood.2"] = 3; p.mats["arcana.wcore.2"] = 1
	var nb: int = p.bag.size()
	g.stations.act("wcraft", 2)
	check(p.bag.size() == nb + 1 and p.bag.back().name == "Ironwood Wand" and not p.mats.has("arcana.wwood.2"), "crafting an Ironwood Wand from 3 wood and a core")
	g.stations.close()
	# gems no longer go into weapons
	var sw := DB.make_weapon(DB.weapon_by_name("Iron Sword"), 1)
	check(p.sock_fx(sw).size() == 1, "gems give weapons nothing now")
	# casting: hold the wand, keys 1-5
	g.leave_town(2); await frames(2)
	for e in g.enemies: e.dormant = true
	w.sock = [Wands.make_gem("ember", 0), Wands.make_gem("keen", 2)]
	p.hot[0] = w; p.bag.erase(w); p.select_hot(0); p.sync_hands()
	check(not Wands.held(p).is_empty(), "holding the wand")
	var foe = g.spawn(DB.MONS.filter(func(x): return not x.get("boss", false))[0], p.x - sin(p.yaw) * 2.0, p.z - cos(p.yaw) * 2.0)
	foe.dormant = false; foe.hp = 9000.0
	await frames(1)
	p.mana = 100.0
	var shots0: int = g.pshots.size()
	key(KEY_1)
	check(g.pshots.size() > shots0 and p.mana < 100.0, "key 1 casts Firebolt for mana (%.1f left)" % p.mana)
	check(p.hsel == 0, "and doesn't change the hotbar slot")
	check(Wands.cd_left(w, 0) > 0.5, "the spell has a cooldown")
	var m1: float = p.mana
	key(KEY_1)
	check(p.mana == m1, "it can't be cast again until it's ready")
	p.hp = 40.0
	key(KEY_2)
	check(p.hp > 40.0, "Heal heals (%.0f)" % p.hp)
	key(KEY_3)
	check(p.hsel == 0, "an empty slot says so and casts nothing")
	p.mana = 1.0; Wands.cds.clear()
	var hs: int = g.pshots.size()
	key(KEY_1)
	check(g.pshots.size() == hs, "no mana, no spell")
	# not holding a wand, the keys pick hotbar slots again
	p.hot[1] = sw
	g._hot_pick(1)   # the mouse wheel
	key(KEY_3)
	check(p.hsel == 2, "without a wand in hand, the number keys pick hotbar slots")
	# a weapon that lets two fly at once: both find a foe that stands there, and the second does half (a lord fell in two seconds)
	var two := DB.make_weapon(DB.weapon_by_name("Willow Wand"), 0); two.traits = ["multi"]; two.nocrit = true
	foe.x = p.x - sin(p.yaw) * 2.0; foe.z = p.z - cos(p.yaw) * 2.0; foe.hp = 9000.0; foe.aggro = true
	p.pitch = atan2(foe.eye_y(g.time) - Player.EYE - p.jy, 2.0); p.rotation = Vector3(p.pitch, p.yaw, 0.0)
	g.pshots.clear(); g.player_fire(two)
	var pair: int = g.pshots.size()
	for i in 60: g._tick_pshots(1.0 / 60.0)
	var did: float = (9000.0 - foe.hp) / p.w_dmg(two)
	check(pair == 2 and did > 1.4 and did < 1.6, "two bolts in one foe do %.2f times one" % did)
	g.enemies.erase(foe); foe.queue_free()
	# wand-making materials drop from monsters (5%)
	var got := 0
	for i in 400:
		var e2 = g.spawn(DB.MONS[3], p.x + 40, p.z)
		var before: int = p.mats.keys().filter(func(k): return k.begins_with("arcana")).size() + p.mats.values().reduce(func(a, b): return a + b, 0)
		Wands.mat_drop(g, e2)
		if p.mats.values().reduce(func(a, b): return a + b, 0) + p.mats.keys().filter(func(k): return k.begins_with("arcana")).size() > before: got += 1
		g.enemies.erase(e2); e2.queue_free()
	check(got > 5 and got < 50, "wand-wood and cores drop from about 1 kill in 20 (%d of 400)" % got)
	# an old save: gems in a sword come out into the pack
	var old := {"floor": 3, "coins": 10, "kills": 1, "hot": [{"cat": "atk", "name": "Iron Sword", "pat": "slash", "rar": 1, "dmg": 16, "cd": 0.8, "sock": [{"cat": "shd", "sk": "might", "rar": 2, "name": "Rare Might Gem"}]}], "hsel": 0, "bag": [{"cat": "shd", "sk": "twin", "rar": 0, "name": "Twin Gem"}], "sack": []}
	Saves.apply_run(g, old)
	check(p.hot[0].sock.is_empty() and p.bag.size() == 2, "an old save's socketed gems come out into the pack")
	check(p.bag.all(func(x): return x.name in ["Rare Onyx", "Opal"]), "and are renamed as gemstones (%s)" % str(p.bag.map(func(x): return x.name)))
	# a wand saves with its gems
	p.hot[2] = w; g.save_now()
	var sv = Saves.load_run(5)
	var hw = sv.hot[2] if sv != null else null
	check(hw != null and hw.get("wand", false) and hw.sock.size() == 2, "a wand saves with its gems")
	print("WANDTEST ", "OK" if fails == 0 else "FAILED", " (%d failed)" % fails)
	get_tree().quit()
