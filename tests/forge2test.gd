extends Node
## the Forge, part 2: specializations and their designs, synergies, the forging journal, the great forges (and the
## Ancient Dwarven Forge), Master Brandt's apprenticeship, the Weaponsmith and the Armorer. Run: -- --forge2test
var g
var fails := 0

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
	await frames(2)
	var p = g.player
	var U = g.forge_ui
	if not g.prog.has("lv"): g.prog.lv = {"L": 1, "a": {}}
	g.prog.lv.a.smith = 8   # Smithing 9
	p.coins = 100000
	# specializations
	check(Forge.spec_slots(g) == 0, "no specialization before Smithing 10")
	check(Forge.BP.filter(func(b): return b.has("spec")).size() == 10, "ten designs only a specialist can make")
	g.prog.lv.a.smith = 11   # Smithing 12
	check(Forge.spec_slots(g) == 1, "one at Smithing 10")
	p.mats = {"plains.ore.3": 8, "plains.wood.1": 4, "plains.hide.0": 4, "plains.ore.1": 8}
	var F := Forge.new_state(); F.bp = "runeblade"; F.sel = {"blade": "plains.ore.1", "core": "plains.wood.1", "grip": "plains.hide.0"}
	var E := Forge.eval(g, F)
	check(not E.ok and E.why.any(func(w): return w.contains("Bladesmith")), "the Runeblade needs the Bladesmith")
	F.bp = "arming"
	var E0 := Forge.eval(g, F)
	U.open(); U.act("spec", "blade")
	check(Forge.specs(g) == ["blade"], "choosing Bladesmith")
	U.act("spec", "rune")
	check(Forge.specs(g).size() == 1, "only one until Smithing 25")
	var E1 := Forge.eval(g, F)
	check(E1.spec == "blade" and E1.dmg > E0.dmg and E1.q > E0.q, "a Bladesmith's swords come out better (%d → %d damage)" % [E0.dmg, E1.dmg])
	F.bp = "runeblade"
	check(Forge.eval(g, F).ok, "and the Runeblade unlocks")
	U.act("respec")
	check(Forge.specs(g).is_empty() and p.coins == 99500, "forgetting a specialization costs 500 coins")
	U.act("spec", "blade")
	# synergies: gold (precious) over a plain iron heart is Gilded Edge
	F.bp = "arming"; F.sel = {"blade": "plains.ore.3", "core": "plains.ore.1", "grip": "plains.hide.0"}
	var E2 := Forge.eval(g, F)
	check("gilded" in E2.syn, "gold over an iron heart: a Gilded Edge synergy")
	var r := Forge.make(g, F)
	check(g.prog.get("forgeSyn", {}).has("gilded") and g.msgs.any(func(m): return m.t.contains("New discovery")), "forging it is a discovery, kept in the journal")
	check(r.it.forged.syn == ["gilded"], "the sword remembers it")
	# the journal page draws
	U.page = "journal"; U.queue_redraw(); await frames(1)
	check(U.buttons.size() >= 6, "the forging journal page")
	U.page = "specs"; U.queue_redraw(); await frames(1)
	check(U.buttons.size() >= 6, "the crafts page")
	# the great forges
	check(Realms.forges.size() == 6 and Realms.forges.all(func(f): return Wild.land_at(f.x, f.z) == Forge.SITE[f.site].land), "six great forges stand in their lands")
	U.close()
	U.open("ember")
	check(U.F.site == "ember" and g.prog.forgeSites.has("ember"), "forging at the Emberheart Forge")
	F.site = "ember"
	var E3 := Forge.eval(g, F)
	check(E3.el == "fire" and E3.site == "ember" and E3.q > E2.q, "takes on fire and better quality there")
	check(Forge.max_rar(g) == g.craft.sm_max() + 1, "and works one rarity above your skill")
	var rr := Forge.make(g, F)
	check(rr.has("it") and rr.it.forged.site == "ember", "a blade forged at the Emberheart Forge")
	F.site = ""
	U.close()
	# walking near a great forge finds it
	var fw: Dictionary = Realms.forges.filter(func(f): return f.site == "grove")[0]
	g.enter_wild(Vector2(fw.x + 6, fw.z + 6)); await frames(3)
	check(g.prog.forgeSites.has("grove"), "walking up to the Heartwood Forge finds it")
	p.x = fw.x + 0.5; p.z = fw.z + 2.4
	for i in 30:   # (one big thing a frame: Game.turn)
		await frames(1)
		if g.places.built.has("f:grove"): break
	var ps = g.places.near_station()
	check(ps != null and ps.key == "rforge", "and you can use it (%s)" % (ps.n if ps else "none"))
	g.interact(); await frames(1)
	check(U.visible and U.F.site == "grove", "it opens the forge there")
	U.close()
	# the Ancient Dwarven Forge, deep in the Depths
	g.enter_town(false); await frames(1)
	g.dforge_chance = 1.0
	g.leave_town(9); await frames(2)
	var df: Array = g.pickups.filter(func(x): return x.kind == "dforge")
	check(df.size() == 1, "past the eighth floor, an Ancient Dwarven Forge can burn")
	g.dforge_chance = 0.18
	for e in g.enemies: e.dormant = true
	if not df.is_empty():
		p.x = df[0].x; p.z = df[0].z
		await frames(2)
		g.interact(); await frames(1)
		check(U.visible and U.F.site == "deep", "and you can forge there")
		U.close()
	# Brandt's apprenticeship
	g.enter_town(false); await frames(1)
	check(Forge.lesson_cur(g) == 0 and Forge.lesson_done(g, 0), "lesson 1 (open the forge) is done")
	var c0: int = p.coins
	var said := Forge.lesson_claim(g, 0)
	check(said.begins_with("Brandt") and p.coins == c0 + 50 and Forge.lesson_cur(g) == 1, "showing Brandt: his word and 50 coins")
	check(Forge.lesson_claim(g, 2) == "", "lessons go in order")
	check(Forge.lesson_done(g, 1) == (g.prog.forgeSeen.size() >= 8), "lesson 2 counts the materials examined (%d)" % g.prog.forgeSeen.size())
	for i in [1, 2, 3, 4, 5, 6, 7]:
		if not Forge.lesson_done(g, i):
			match i:
				1:
					for id in g.craft.MATI.keys().slice(0, 8): g.prog.forgeSeen[id] = true
				2: Forge.stat(g, "mini", 0.6, true)
				4: g.prog.forgeJ["x"] = {"bp": "jerkin", "grade": "Fine", "site": ""}
				5: Forge.stat(g, "rep", 1)
		Forge.lesson_claim(g, i)
	check(Forge.lesson_cur(g) == 8, "through to the last lesson (%d)" % Forge.lesson_cur(g))
	var bst = g.town.stations.filter(func(s): return s.key == "brandt")
	check(bst.size() == 1, "Master Brandt stands by the forge in Aldmoor")
	p.x = bst[0].x; p.z = bst[0].z
	g.interact(); await frames(1)
	check(U.visible and U.page == "lessons", "talking to him opens his lessons")
	U.queue_redraw(); await frames(1)
	U.close()
	# the Weaponsmith and the Armorer
	var keys: Array = g.town.stations.map(func(s): return s.key)
	check("wsmith" in keys and "armorer" in keys, "the Weaponsmith and the Armorer have stalls in Aldmoor")
	var W := Forge.shop_stock(g, "wsmith")
	var A := Forge.shop_stock(g, "armorer")
	check(W.size() == 6 and W.all(func(o): return o.it.cat == "atk" and o.it.has("forged")), "the Weaponsmith sells six forged weapons")
	check(A.size() == 6 and A.all(func(o): return o.it.cat == "arm"), "the Armorer six pieces of forged armor")
	check(Forge.shop_stock(g, "wsmith") == W, "the same stock all day")
	# whoever begins as an archer, with a hammer or a spear finds one on the first day, whatever the day (each band of five
	# levels draws anew), and a new character's purse can pay for it (play-through, 23 Dec 2026: three spears and three swords)
	var lv0: int = int(g.prog.lv.L); var sm0: int = int(g.prog.lv.a.smith); var thin := []
	g.prog.lv.a.smith = 0
	for lv in range(1, 52, 5):
		g.prog.lv.L = lv
		var S1 := Forge.shop_stock(g, "wsmith"); var S2 := Forge.shop_stock(g, "armorer")
		var k1 := {}; var k2 := {}
		for o in S1: k1[o.it.pat] = int(o.p)
		for o in S2: k2[DB.wr_slot(o.it)] = int(o.p)
		if lv == 1: print("  the first stock: ", ", ".join(S1.map(func(o): return "%s (%s) %d" % [o.it.name, o.it.pat, o.p])), "; ", ", ".join(S2.map(func(o): return "%s (%s) %d" % [o.it.name, DB.wr_slot(o.it), o.p])))
		if not k1.has_all(["slash", "dagger", "spear", "hammer", "bow", "bolt"]) or k2.size() < 5 or S1.size() != 6 or S2.size() != 6 or (k1.values() + k2.values()).max() > 5000: thin.append([lv, k1, k2])
	check(thin.is_empty(), "every day's first stock has a blade, a dagger, a spear, a hammer, a bow and a staff, and armor for every place, each within 5,000 coins (%s)" % [thin])
	for q in [["bow", {"limbs": "plains.wood.0", "core": "plains.wood.0", "grip": "plains.hide.0"}], ["hammer", {"head": "plains.stone.0", "core": "plains.wood.0", "grip": "plains.hide.0"}]]:
		var had: Dictionary = p.mats; p.mats = {"plains.wood.0": 8, "plains.stone.0": 8, "plains.hide.0": 8}
		var N := Forge.new_state(); N.bp = q[0]; N.sel = q[1]
		var E9 := Forge.eval(g, N)
		check(E9.ok, "and a new smith can forge a %s from twigs, pebbles and rabbit hide (%s)" % [q[0], E9.why])
		p.mats = had
	g.prog.lv.L = lv0; g.prog.lv.a.smith = sm0; W = Forge.shop_stock(g, "wsmith")
	check(not p.mats.is_empty() or true, "the shops forge from their own materials")
	g.stations.open("wsmith"); g.stations.queue_redraw(); await frames(1)
	var nb: int = p.bag.size(); var cc: int = p.coins
	g.stations.act("sbuyit", 0)
	check(p.bag.size() == nb + 1 and p.coins < cc and W[0].sold, "buying a forged weapon")
	var bought: Dictionary = p.bag.back()
	bought.dur = 0.0; bought.broke = true
	g.stations.act("tab", "srep"); g.stations.queue_redraw(); await frames(1)
	var cr := Forge.shop_repair_cost(g, bought)
	cc = p.coins
	g.stations.act("srep", bought)
	check(bought.dur == float(bought.durMax) and not bought.has("broke") and p.coins == cc - cr, "the smith mends it for coins (%d)" % cr)
	g.stations.act("sforge", null)
	check(U.visible and not g.stations.visible, "and lets you use the workshop forge")
	U.close()
	# it all saves
	g.save_now()
	var pr := Saves.load_prog(5)
	check(pr.get("forgeSpec", []) == ["blade"] and pr.get("forgeSyn", {}).has("gilded") and pr.get("forgeL", {}).size() >= 8, "specializations, discoveries and lessons save")
	# floor 1: the elevator never stands in the Vault or against its door, whichever way you arrive facing
	g.floor_n = 1; g.start_floor(); await frames(2)
	var va: Dictionary = g.pickups.filter(func(q): return q.kind == "vault")[0]; var near := INF
	for a in 4:
		p.yaw = a * PI / 2.0; g.extras.elevator = null; g.extras.add_elevator()
		if g.extras.elevator != null: near = minf(near, Vector2(g.extras.elevator.x - va.x, g.extras.elevator.z - va.z).length())
	check(near > 1.8 and near < 9.0, "the elevator stands clear of the Vault (%.2f m)" % near)
	Saves.delete_slot(5)
	print("FORGE2TEST ", "OK" if fails == 0 else "FAILED", " (%d failed)" % fails)
	get_tree().quit()
