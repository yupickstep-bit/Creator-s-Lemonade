extends Node
## The eleven new lands: their shapes, levels and biomes, materials, music and journal, their own places, the
## legendary places and blueprints, and the realms below and beyond. Run: -- --landstest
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
	var S: Structs = g.structs
	var NEW := ["thunder", "hour", "verdant", "ashen", "battle", "unwritten", "drowned", "hollow", "worldroot", "archive", "dream"]
	check(NEW.all(func(k): return k in Wild.LANDK and Wild.WNAME.has(k) and Wild.WBIO.has(k) and Wild.WLV.has(k)), "eleven new lands, with names, biomes and levels")
	check(Wild.land_at(Wild.WC, Wild.WC) == "plains" and Wild.LANDK.find("plains") == 1 and Wild.LANDK.find("wyrm") == 8, "the old lands are where they were")
	var cen := {}
	for k in Wild.NEWC:
		var q: Array = Wild.NEWC[k]
		cen[k] = Vector2(Wild.LOFS + (q[0] + 0.25 + q[2] * 0.5) * Wild.WB, Wild.LOFS + (q[1] + 0.5) * Wild.WB)
	check(Wild.NEWC.keys().all(func(k): return Wild.land_at(cen[k].x, cen[k].y) == k), "seven lands rise out of the uncharted sea")
	var sea_left := 0
	for i in 20:
		if Wild.land_at(Wild.LOFS + 20 + i * 2, Wild.LOFS + 3 * Wild.WB + 400 + i * 60) == "sea": sea_left += 1
	check(sea_left > 10, "the south-west keeps its open sea beside the Drowned Kingdom")
	check(Wild.level_at(cen.verdant.x, cen.verdant.y) == 34 and Wild.level_at(cen.unwritten.x, cen.unwritten.y) == 110, "each land has its own level")
	var lvs: Array = []
	for i in 6: lvs.append(Wild.level_at(cen.thunder.x, cen.thunder.y + i * 150))
	check(lvs[5] > lvs[0] and lvs[5] <= 56 + 14, "rising away from the land's heart (%s)" % [lvs])
	# materials, music, journal, weather
	var M: Array = g.craft.MATS
	check(NEW.all(func(k): return M.filter(func(m): return m.b == k).size() == 25), "25 materials in every new land")
	var st0 = g.craft.MATI["thunder.ore.4"]
	check(st0.n == "Heartstorm Metal" and st0.el == "shock" and not Forge.prop(g, "thunder.ore.4").is_empty(), "Heartstorm Metal: shock, and the forge knows it")
	check(NEW.all(func(k): return Music.TRK.has(k) and g.quests.JR.has("land_" + k)), "each land has its music and a journal page")
	check(g.sky._choices("ashen").count("ash") >= 2 and "rain" in g.sky._choices("thunder"), "ash falls on Ashenfall; storms over Thunderreach")
	var lm = g.craft.roll_mat(80.0, "hour")
	check(lm.b == "hour", "monsters there drop the land's own materials")
	# their own places
	var L: Array = Structs.list
	var nl: Array = L.filter(func(q): return q.land in NEW)
	var own: Array = nl.filter(func(q): return Structs.T2.has(q.t))
	check(nl.size() >= 60 and own.size() >= 15, "%d places in the new lands, %d of their own kinds" % [nl.size(), own.size()])
	check(["g_root", "w_door", "g_hollow", "g_dream"].all(func(k): return L.any(func(q): return q.t == k)), "a way into every realm below and beyond")
	var legs: Array = L.filter(func(q): return q.has("leg"))
	check(legs.size() == 8 and legs.all(func(q): return Wild.land_at(q.x, q.z) == q.land), "eight legendary places, each in its land")
	# a legendary place: its guardian and its blueprint
	var P: Dictionary = by_id(L, "L_observ")
	g.enter_wild(); await frames(3)
	var dw := Structs.world_of(P, Structs.door_at(P))
	p.x = dw.x; p.z = dw.y + 1.0
	S.stream_t = 0.0
	for i in 30:   # (one big thing a frame: Game.turn)
		await frames(1)
		if S.built.has(P.id): break
	check(S.built.has(P.id) and not g.wild.is_wall(dw.x, dw.y), "The Lost Observatory stands on its peak, its door open")
	check(S.lore(P)[0].contains("star-readers"), "its own legend")
	var BPf = Forge.bp("astrolabe")
	check(not BPf.is_empty() and not Lands.has_bp(g, "L_observ"), "the Astrolabe Staff is a legendary blueprint you haven't found")
	S.enter(P.id); await frames(2)
	while int(g.cave.fl) < int(P.nf) - 1:
		S.onward(); await frames(2)
	var gd = g.enemies.filter(func(e): return e.get_meta("rstG", "") == P.id)
	check(gd.size() == 1 and gd[0].m.name == "The Last Astronomer", "The Last Astronomer guards the top")
	var bs: Array = S.inside.filter(func(o): return o.key == "legbp")
	check(bs.size() == 1, "and the blueprint")
	S.use(bs[0])
	check(not Lands.has_bp(g, "L_observ"), "not while the guardian stands")
	gd[0].hp = 0.0; g.kill(gd[0])
	S.use(bs[0])
	check(Lands.has_bp(g, "L_observ") and int(p.mats.get("thunder.trophy.4", 0)) == 1, "taken: the blueprint, and the Crown of the Storm")
	while g.in_cave: S.back(); await frames(2)
	# the Hollow Mountain leads into the Hollow Below
	var HM: Dictionary = by_id(L, "L_mountain")
	S.enter(HM.id); await frames(2)
	while int(g.cave.fl) < int(HM.nf) - 1:
		S.onward(); await frames(2)
	var bl: Array = S.inside.filter(func(o): return o.key == "below")
	check(bl.size() == 1 and bl[0].realm == "hollow", "the deepest hall of the Hollow Mountain goes on down")
	S.use(bl[0]); await frames(2)
	check(g.in_cave and g.cave.get("realm", "") == "hollow" and g.floor_n == 74, "into the Hollow Below (level %d)" % g.floor_n)
	check(S.inside.any(func(o): return o.key == "deeper") and g.enemies.size() >= 10, "monsters, chests and a way further in")
	var r0: int = g.floor_n
	S.deeper(); await frames(2)
	check(int(g.cave.depth) == 1 and g.floor_n == r0 + 5 and int(g.prog.realmD.hollow) == 2, "deeper is harder (level %d)" % g.floor_n)
	S.back(); await frames(3)
	check(g.in_wild and not g.in_cave, "the stairs lead back out")
	# the way into each realm from the world
	for kind in [["g_root", "worldroot"], ["w_door", "archive"], ["g_hollow", "hollow"], ["g_dream", "dream"]]:
		var q = L.filter(func(x): return x.t == kind[0])
		if q.is_empty(): continue
		S.enter(q[0].id); await frames(2)
		check(g.in_cave and g.cave.realm == kind[1], "%s leads into %s" % [q[0].name, Wild.WNAME[kind[1]]])
		S.back(); await frames(2)
	# the dream, from your own bed
	g.enter_town(false, true); await frames(2)
	p.coins = 5000; Aldmoor.act(g, "build", "timber")
	S.enter_realm("dream", null); await frames(2)
	check(g.in_cave and g.cave.realm == "dream" and g.cave.bed, "on a deep night, you can walk in the dream")
	S.back(); await frames(3)
	check(g.in_town and g.town.room_at(g.player.x, g.player.z) == "house", "and wake up in your own bed")
	g.worldmap.open(); await frames(2); g.worldmap.close()
	g.save_now()
	var prg := Saves.load_prog(5)
	check(prg.get("rflegBP", {}).has("L_observ") and prg.get("realmD", {}).has("dream"), "it all saves")
	Saves.delete_slot(5)
	print("LANDSTEST ", "OK" if fails == 0 else "FAILED", " (%d failed)" % fails)
	get_tree().quit()


func by_id(L: Array, id: String) -> Dictionary:
	for q in L:
		if q.id == id: return q
	return {}
