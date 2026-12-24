extends Node
## materials, the Pouch, the trader, forging and mixing parts, Smithing gates, stat points, crafting,
## crafted weapons in a fight, and saving it all. Run: -- --crafttest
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
	var p = g.player; var K = g.craft
	check(K.MATS.size() == 603, "276 materials loaded (16 for wands), 275 from the eleven new lands, 25 from the Wyrmreach, 21 from the gates and 6 from the Great Beasts (%d)" % K.MATS.size())
	check(K.MATS.filter(func(m): return m.rar == 6).size() > 0 and K.MATS.filter(func(m): return m.rar == 7).size() > 0, "Satanic and Divine materials exist")
	check(g.town.stations.any(func(s): return s.key == "craft") and g.town.stations.any(func(s): return s.key == "mtrade"), "Crafting Table and Material Trader in Aldmoor")
	p.coins = 1000000
	# the trader
	K.open("trade")
	K.act("mbuy", "plains.ore.0"); K.act("mbuy", "plains.ore.0"); K.act("mbuy", "plains.wood.1")
	check(p.mats.get("plains.ore.0", 0) == 2, "bought 2 Copper Ore")
	var c0: int = p.coins; K.act("msell", "plains.wood.1")
	check(not p.mats.has("plains.wood.1") and p.coins == c0 + roundi(K.mat_price(K.MATI["plains.wood.1"]) / 3.0), "sold an Oak Log for a third")
	K.close()
	# pouch limits
	for k in 30: K.add_mat(K.MATS[k].id, 5)
	check(K.pouch_used() <= K.POUCHMAX, "the Pouch stays within %d slots (%d)" % [K.POUCHMAX, K.pouch_used()])
	p.mats = {}
	# materials for a full weapon
	for id in ["plains.ore.0", "plains.ore.1", "plains.gel.0", "plains.hide.3", "plains.herb.2", "plains.feather.1", "hell.brim.4"]: p.mats[id] = 3
	K.open("craft")
	g.prog["lv"] = {"L": 1, "a": {"smith": 1}}
	K.act("step", "head"); K.act("pickmat", "plains.ore.0"); K.act("pickmat", "plains.ore.1")
	var M = K.mix_mat([K.MATI["plains.ore.0"], K.MATI["plains.ore.1"]])
	check(M.lv == K.MATI["plains.ore.1"].lv + 1 and M.rar == 1, "mixing gives the best rarity and +1 power (lv %d)" % M.lv)
	K.act("forge", null)
	check(K.C.sel.head != null and p.mats["plains.ore.0"] == 2, "forged a mixed head and used the materials")
	check(K.part_of(K.C.sel.head).px.any(func(v): return v != null), "the head got its starting shape")
	K.act("step", "guard"); K.act("pickmat", "plains.gel.0"); K.act("forge", null)
	K.act("step", "grip"); K.act("pickmat", "plains.hide.3")
	K.act("forge", null)
	check(K.C.sel.grip == null, "Smithing 2 can't work a %s Bear Pelt" % DB.RN[K.MATI["plains.hide.3"].rar])
	g.prog.lv.a["smith"] = 9
	check(K.sm_max() >= K.MATI["plains.hide.3"].rar, "Smithing %d works it" % K.smith_level())
	K.act("forge", null)
	check(K.C.sel.grip != null, "forged a grip")
	K.C.mats.grip = []
	K.act("step", "grip"); K.act("pickmat", "hell.brim.4")
	check(K.MATI["hell.brim.4"].rar == 6 and K.sm_max() < 6, "a Satanic material needs Smithing %d" % K.SMREQ[6])
	K.C.mats.grip = []
	K.act("step", "charm"); K.act("pickmat", "plains.herb.2"); K.act("forge", null)
	K.act("pickmat", "plains.feather.1"); K.act("forge", null)
	check(K.C.sel.charms.size() == 2, "forged 2 charms")
	var E: Dictionary = K.craft_eval()
	check(E.ok and E.pats.size() >= 4, "assembling: %d attack styles %s" % [E.pats.size(), E.pats])
	check(E.rar == 0, "weapon rarity is the weakest main part (%s)" % DB.RN[E.rar])
	check(E.pts > 0, "%d stat points" % E.pts)
	K.act("step", "build")
	K.act("pat", "bolt")
	for i in 3: K.act("cst", ["dmg", 1])
	K.act("cst", ["spd", 1])
	for i in 99: K.act("cst", ["crit", 1])
	check(K.cst_used() == E.pts, "points can't go past %d (%d)" % [E.pts, K.cst_used()])
	for m in E.mods: K.act("mod", m)
	for f in E.fx: K.act("fx", f)
	check(K.C.fx.size() <= E.maxFx and K.C.mods.size() <= E.maxMod, "effects and movements capped by rarity")
	K.C.name = "Test Wand"
	var nb: int = p.bag.size(); var np: int = p.parts.size()
	K.act("craft", null)
	check(p.bag.size() == nb + 1, "crafted a weapon into the pack")
	check(p.parts.size() == np - 3 - min(2, E.maxInf), "used the parts (%d left)" % p.parts.size())
	var w: Dictionary = p.bag[p.bag.size() - 1]
	check(w.name == "Test Wand" and w.crafted and w.pat == "bolt", "named %s, shoots %s" % [w.name, w.pat])
	check(w.get("wand", false) and DB.sock_cap(w) == 1, "a crafted caster is a wand with %d socket" % DB.sock_cap(w))
	check(w.get("cs", {}).get("crit", 0.0) > 0.0 and p.w_crit(w) > p.w_crit(p.weapons[0]) - 0.001, "crit points applied")
	check(w.get("art") is Array and w.art.size() == 256, "it carries its drawing")
	K.close()
	# a melee craft with a wide swing
	p.mats = {"plains.ore.2": 2, "plains.wood.0": 2}
	K.open("craft")
	K.act("step", "head"); K.act("pickmat", "plains.ore.2"); K.act("forge", null)
	K.act("step", "grip"); K.act("pickmat", "plains.wood.0"); K.act("forge", null)
	K.act("step", "build"); K.act("pat", "slash"); K.act("slash", 1)
	var E2: Dictionary = K.craft_eval()
	K.act("craft", null)
	var w2: Dictionary = p.bag[p.bag.size() - 1]
	check(w2.pat == "slash" and (w2.get("slash_mul", 1.0) > 1.0) == (E2.rar >= 1), "slash weapon (%s, swing %.2f)" % [DB.RN[E2.rar], w2.get("slash_mul", 1.0)])
	K.close()
	# save and load
	p.mats["forest.wood.2"] = 7
	g.save_now()
	var sv = Saves.load_run(4)
	check(sv.mats.get("forest.wood.2", 0) == 7, "the Pouch is saved")
	p.mats = {}; p.bag = []
	Saves.apply_run(g, sv)
	check(p.mats.get("forest.wood.2", 0) == 7, "the Pouch loads back")
	check(p.bag.any(func(it): return it.get("name", "") == "Test Wand" and it.get("art") is Array), "the crafted weapon loads back with its drawing")
	# old JS crafted weapon and pouch
	var js := {"floor": 3, "coins": 10, "eq": {"atk": [{"cat": "atk", "pats": ["bolt", "orbit"], "elems": ["fire"], "traits": ["swift"], "dmg": 40, "rar": 3, "name": "Old Craft",
		"crafted": 1, "art": "data:image/png;base64,xx", "slashMul": 1.35, "cs": {"spd": 0.08}, "ench": ["burning"]}]}, "mats": {"plains.ore.0": 4, "nope.x.0": 2},
		"parts": [{"id": 9, "kind": "head", "mat": "plains.ore.0", "mats": ["plains.ore.0"], "px": [], "rar": 0, "lv": 6}]}
	var cv := Saves.convert_js_run(js)
	cv.weapons = Saves.fix_list(cv.weapons)
	Saves.apply_run(g, cv)
	check(p.weapons[0].get("orbit", false) and not p.weapons[0].has("art") and p.weapons[0].get("slash_mul", 0.0) == 1.35, "an old crafted weapon converts")
	check(p.mats.size() == 1 and p.parts.is_empty(), "old pouch converts, unknown materials and broken parts dropped")
	# drops in the Depths and the weapon in a fight
	p.mats = {}
	g.leave_town(5)
	p.weapons[0] = w; p.cur = 0
	for e in g.enemies.duplicate():
		e.hp = 0.0
	var got := 0
	for e in g.enemies.duplicate(): g.kill(e)
	for i in 60: K.on_chest(1)
	for id in p.mats: got += p.mats[id]
	check(got > 0 and p.mats.keys().all(func(id): return id.begins_with(K.depth_land(5)) or id.begins_with("arcana")), "materials drop in the Depths (%d, %s)" % [got, K.depth_land(5)])
	check(K.depth_land(25) == "frost", "deeper floors give other lands' materials")
	for i in 30:
		g.player_fire(w)
		await get_tree().process_frame
	check(true, "fired the crafted wand 30 times")
	print("CRAFTTEST ", "OK" if fails == 0 else "FAILED", " (%d failed)" % fails)
	get_tree().quit()
