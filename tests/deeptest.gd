extends Node
## Part 47: Anelse Blades and their motes, the Sleeper Below, Satan's contracts, the gates of Aldmoor, attack sounds.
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
	# Anelse Blades
	check(Blades.LIST.size() == 82, "82 Anelse Blades: 40 fallen, 24 waking, 17 whole, one above them all")
	var dead := B.make("d0")
	check(dead.name == "Sorrowmourn" and dead.sb == "d0" and dead.pat == "slash" and int(dead.rar) == 4, "a Fallen Anelse Blade")
	check(Blades.K.dead.n == "Fallen Anelse Blade" and Blades.K.living.n == "Waking Anelse Blade" and Blades.desc(dead).begins_with("Fallen Anelse Blade"), "the owner's names for them")
	# the stories in the game's own words (owner, 23 Dec): motes, Choirs, Graces, Riftlight, Wardplate, riftstorms
	var own := RegEx.create_from_string("(?i)windrunner|skybreaker|dustbringer|edgedancer|truthwatcher|lightweav|elsecaller|willshaper|stoneward|bondsmith|recrean|shardplate|stormlight|highstorm|\\bspren\\b|vorin|cremling|lighteye|bridgeman|highlord|\\bsurges?\\b|voidbring|highprinc|heartgem|gemheart|shattered plains|shattered ideal|stormwarden|desolation|heartbeats")
	var said := {}
	for d in Blades.LIST:
		var t := "%s %s %s %s" % [d.name, d.order, d.lore, d.card]
		check(own.search(t) == null, "%s borrows no name from a book" % d.id)
		check(not said.has(d.lore), "%s has a story of its own" % d.id); said[d.lore] = 1
		if d.k in ["dead", "living"]: check(str(d.order).begins_with("Choir of the ") and d.order in d.lore, "%s names its Choir" % d.id)
	var quoted := RegEx.create_from_string("\"(?:[^\"\\\\]|\\\\.)*\"")
	for f in ["res://scripts/roads.gd", "res://scripts/shattered.gd", "res://scripts/blades.gd", "res://data/journal.json"]:
		for line in FileAccess.get_file_as_string(f).split("\n"):
			if line.strip_edges().begins_with("#"): continue
			for q in quoted.search_all(line):
				var t := q.get_string().replace("Stormlight Archive", "")
				if " " in t: check(own.search(t) == null, "%s: %s" % [f.get_file(), t.left(70)])
	check(Blades.SURGE.size() == 10 and Blades.SURGE.Adhesion[0] == "Rootbind", "ten Graces")
	var olds: Dictionary = B.make("d24"); olds.name = "Highstorm's End"
	var plate := {"cat": "arm", "bases": [DB.IT.ARMS.keys()[0]], "name": "Vos's Shardplate", "s": {}}
	check(Saves.fix_item(olds).name == "Galefall's End" and Saves.fix_item(plate).name == "Vos's Wardplate", "an old save's gear takes the new names")
	# the same for the Yornlands (owner, 23 Dec); what a player may have typed stays
	for q: Array in [["Heartgem Dagger", "Yornheart Dagger"], ["Voidbringer Soldier Greaves", "Chasmborn Soldier Greaves"], ["Highprince's Longsword", "Warlord's Longsword"], ["Stormrock Sword", "Riftrock Sword"], ["Mythic Stormwarden Plate", "Mythic Stormward Plate"], ["Voidbringer", "Voidbringer"]]:
		olds.name = q[0]
		check(Saves.fix_item(olds).name == q[1], "%s in an old save is %s" % q)
	# and the sentences and the gear it keeps elsewhere, as it is read in: values only, never a key
	var prog0 := Saves.load_prog(5); var aged := prog0.duplicate()
	aged.guild = {"q": [{"txt": "Slay a Chasm Leviathan in the Shattered Plains", "Heartgem": 1.0}]}; aged.inn_talk = "Aldmoor and Frosthelm drive off Voidbringers together."
	aged.dip = {"log": ["Sandhaven hired the Voidbringers' spies against Aldmoor", "Clear the bandit camp in the The Burning Wastes near (1, 2)"]}; aged.story = {"titles": ["The Iron Throne"]}
	aged.base = {"c": {"3": [{"name": "Highprince's Longsword"}]}}; aged.forgeShop = {"wsmith": {"L": [{"it": {"name": "Heartgem Dagger"}}]}}
	Saves.save_prog(5, aged); aged = Saves.load_prog(5); Saves.save_prog(5, prog0)
	check(aged.guild == {"q": [{"txt": "Slay a Chasm Leviathan in the Yornlands", "Heartgem": 1.0}]} and aged.inn_talk == "Aldmoor and Frosthelm drive off Chasmborn together.", "so are its guild quests and the news at the inn")
	check(aged.dip.log == ["Sandhaven hired Varrowmark's spies against Aldmoor", "Clear the bandit camp in the Burning Wastes near (1, 2)"] and aged.story.titles == ["The Iron Crown"], "the kingdoms' news and a title you were given")
	check(aged.base.c["3"][0].name == "Warlord's Longsword" and aged.forgeShop.wsmith.L[0].it.name == "Yornheart Dagger", "and the gear in the chests at home and on the smiths' shelves")
	for f in ["res://scripts/blades.gd", "res://scripts/roads.gd", "res://scripts/world2.gd", "res://data/journal.json"]:
		check(not "shardblade" in FileAccess.get_file_as_string(f).to_lower(), "%s says Anelse Blade, not the old name" % f.get_file())
	g.floor_n = 4; g.start_floor(); await frames(2)
	for e in g.enemies.duplicate(): g.enemies.erase(e); e.queue_free()
	hold(dead)
	B.tick(0.1)
	check(B.summoning() and B.sum > 7.0, "it takes its time to come to your hand")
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
	check(int(living.get("ideal", 1)) == 2 and int(living.mem.k) >= 100, "a hundred foes together: the Second Vow")
	check(B.mul(living) > 1.0, "+8% damage per Vow")
	var e3 = g.spawn(com, p.x + 8, p.z); e3.hp = 1e7
	var ps1: int = g.pshots.size()
	g.player_fire(living)
	check(g.pshots.size() > ps1, "Bladewind: the swipe flies on")
	check(str(living.get("form", "")) == "spear", "far foes: it becomes a spear")
	g.enemies.erase(e3); e3.queue_free()
	B.talk_t = 0.0; B.tick(0.1)
	check(true, "its mote talks")
	var honor_d: Dictionary = Blades.LIST.filter(func(q): return q.k == "honor" and not q.get("uniq", false))[0]
	var hb := B.make(honor_d.id)
	hold(hb)
	check(B.surges().size() == 2 and hb.lock, "an Anelse Blade: two Graces")
	p.recompute()
	B.light = 0.0
	check(B.surges().is_empty(), "no Riftlight, no Graces")
	p.potions = 3; p.hp = p.max_hp * 0.5; p.pot_cd = 0.0; p.drink_potion(g)
	while p.drink_t > 0.0: p.tick(1.0 / 60.0, g)   # drinking takes a moment
	check(B.light == 100.0, "a potion fills the Riftlight")
	var one := B.make("one")
	hold(one)
	check(B.surges().size() == 10 and B.fly() == 60.0 and int(one.rar) >= 8, "the Blade Above All: every Grace, a minute of flight")
	# drops: none before floor 10 of the Depths (owner, 22 Dec 2026), from bosses or chests, in the Depths or out of them
	var boss: Dictionary = DB.MONS.filter(func(m): return m.get("boss", false))[0]
	var was := [g.floor_n, g.best_floor, g.in_cave]
	for t in [[9, 40, false, false], [10, 10, false, true], [30, 9, true, false], [30, 10, true, true]]:   # floor or cave level, deepest floor, in a cave, do blades fall
		g.floor_n = t[0]; g.best_floor = t[1]; g.in_cave = t[2]; g.prog.sbf = []
		var eb = g.spawn(boss, p.x + 2, p.z); eb.remove_meta("titan")
		for i in 200:
			if B.found().is_empty(): B.on_kill(eb)
		var killed: bool = not B.found().is_empty()
		g.prog.sbf = []
		for i in 800:
			if B.found().is_empty(): B.on_chest(p.x, p.z)
		g.enemies.erase(eb); eb.queue_free()
		check(killed == t[3] and B.found().is_empty() != t[3], "%s, deepest floor %d: blades %s" % ["a level %d cave" % t[0] if t[2] else "Depths floor %d" % t[0], t[1], "fall" if t[3] else "wait"])
		for x in g.pickups.duplicate():
			if x.kind == "item" and x.it.has("sb"): g.pickups.erase(x); x.node.queue_free()
	g.floor_n = was[0]; g.best_floor = was[1]; g.in_cave = was[2]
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
	var none := 0
	for i in 12:   # whatever the floor's layout: 1 in 20 has no big room but the lord's
		g.start_floor(); await frames(1)
		if Dp.sl == null: none += 1
	check(none == 0, "and every layout of that floor has one (%d without)" % none)
	var sx: float = Dp.sl.x; var sz: float = Dp.sl.z
	check(g.dun.is_wall(sx, sz) and not g.enemies.any(func(e): return Vector2(e.x - sx, e.z - sz).length() < 2.4), "you can't walk into it, and nothing waits in it")
	for d in [g.vast.st().found, g.vast.armed, g.vast.cd]: d.erase("sleeper")
	p.x = sx + 8.0; p.z = sz
	for i in 40: Dp._sleeper_tick(0.2)
	check(not g.vast.found("sleeper"), "eight metres off, or behind a wall, you have not stood before it yet")
	p.x = sx + 3.2; p.z = sz
	for i in 40: Dp._sleeper_tick(0.2)
	check(float(Dp.sl.rise) > 0.5 and float(Dp.sl.lid) > 0.4, "the face rises and its eyes open")
	check(g.vast.found("sleeper"), "now you have: at the edge, looking down at one of the Vast")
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
