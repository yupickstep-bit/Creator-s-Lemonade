extends Node
## the Forge, part 1: material properties, blueprints, preparation, the anvil, reinforcing, enchanting, forging
## weapons and armor, Smithing from forging, wear, breaking and repair. Run: -- --forgetest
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
	var K = g.craft
	if not g.prog.has("lv"): g.prog.lv = {"L": 1, "a": {}}
	g.prog.lv.a.smith = 0
	p.mats = {"plains.ore.1": 2, "plains.wood.1": 1, "plains.hide.0": 1}
	var F0 := Forge.new_state(); F0.ty = "Sword"; F0.bp = "arming"; F0.sel = {"blade": "plains.ore.1", "core": "plains.wood.1", "grip": "plains.hide.0"}
	check(not Forge.eval(g, F0).ok and Forge.eval(g, F0).why[0].contains("Smithing is too low"), "a beginner can't work Uncommon iron yet")
	g.prog.lv.a.smith = 3
	# material properties
	var iron := Forge.prop(g, "plains.ore.1"); var mithril := Forge.prop(g, "plains.ore.4"); var twig := Forge.prop(g, "plains.wood.0")
	check(iron.cat == "metal" and mithril.cat == "raremetal" and twig.cat == "wood", "materials know what they are (iron is metal, mithril rare metal, a twig wood)")
	check(mithril.hard > iron.hard and twig.flex > iron.flex and twig.wt < iron.wt, "and behave like it: mithril harder, wood lighter and more flexible")
	check(Forge.prop(g, "plains.ore.1") == iron, "the same every time")
	var all_ok := true
	for m in K.MATS:
		var P := Forge.prop(g, m.id)
		for k in Forge.PROPK:
			if P[k] < 0 or P[k] > 100: all_ok = false
	check(all_ok, "every one of the %d materials has properties from 0 to 100" % K.MATS.size())
	# blueprints
	check(Forge.BP.size() >= 34 and Forge.slots(Forge.bp("arming"))[0][0] == "blade" and Forge.slots(Forge.bp("bow"))[0][0] == "limbs", "blueprints with their parts (a sword's blade, a bow's limbs)")
	check(DB.IT.ARMS.has("fchest_H") and DB.IT.ARMS.fchest_H.special and DB.wr_slot({"cat": "arm", "bases": ["fboots_L"]}) == "feet", "forged armor's kinds are known, and never rolled as loot")
	# a sword: choose, check what's missing
	var F := Forge.new_state()
	F.ty = "Sword"; F.bp = "arming"
	var E := Forge.eval(g, F)
	check(not E.ok and E.why[0].begins_with("Choose"), "a blueprint wants its parts chosen")
	p.mats = {"plains.ore.1": 6, "plains.wood.1": 4, "plains.hide.0": 3, "plains.ore.0": 3, "plains.gel.0": 2}
	F.sel = {"blade": "plains.ore.1", "core": "plains.wood.1", "grip": "plains.hide.0"}
	E = Forge.eval(g, F)
	check(E.ok and E.dmg > 0 and E.durMax > 60 and E.mats["plains.ore.1"] == 2, "iron blade, oak core, rabbit-hide grip: ready (%d damage, %d durability)" % [E.dmg, E.durMax])
	F.sel.blade = "plains.wood.1"
	check(not Forge.eval(g, F).ok, "wood isn't allowed for a blade")
	F.sel.blade = "plains.ore.1"
	# preparation raises purity and quality
	var q0: float = E.q
	F.prep = {"blade": "smelt", "core": "season", "grip": "tan"}
	var E2 := Forge.eval(g, F)
	check(E2.pur > E.pur and E2.q > q0 and E2.cost > E.cost, "preparing materials makes it purer and better (quality %.2f → %.2f)" % [q0, E2.q])
	# the anvil
	var U = g.forge_ui
	U.open(); U.F = F; U.F.step = 5
	U.anvil_start()
	for i in 200:
		if U.M.phase != "heat": break
		if U.M.heat < 0.6: U.anvil_act()
		U._anvil_tick(0.05)
	check(U.M.phase == "strike" and U.M.tGood >= 2.9, "keep the metal glowing for 3 seconds (%.1f)" % U.M.tGood)
	for s in 5:
		U.M.mark = 0.5
		U.anvil_act()
	check(U.M.phase == "done" and U.M.q > 0.9 and F.construct.q > 0.9, "five strikes in the gold: well shaped (%d%%)" % roundi(F.construct.q * 100))
	var E3 := Forge.eval(g, F)
	check(E3.q > E2.q, "good shaping makes better work (%.2f)" % E3.q)
	# a bad hand at the anvil
	var F2: Dictionary = F.duplicate(true); F2.construct = {"q": 0.05}
	check(Forge.eval(g, F2).q < E3.q, "and poor shaping worse")
	# reinforce and enchant
	F.reinf = "plains.ore.0"; F.reinfN = 2
	var E4 := Forge.eval(g, F)
	check(E4.durMax > E3.durMax and E4.mats["plains.ore.0"] == 2, "two bands of copper make it last longer (%d → %d)" % [E3.durMax, E4.durMax])
	p.bag.append(Wands.make_gem("ember", 2))
	F.gem = {"t": "item", "i": p.bag.size() - 1}
	check(not Forge.eval(g, F).ok, "enchanting needs Smithing 6 or Intelligence 10")
	Skills.sk(g).a.int = 10
	var E5 := Forge.eval(g, F)
	check(E5.ok and E5.el == "fire", "a Ruby set in it makes it a fire weapon")
	# forging it
	p.coins = 5000
	var nb: int = p.bag.size()
	var sm0 := Forge.smith(g)
	F.name = "Ember Tooth"
	var r := Forge.make(g, F)
	var it: Dictionary = r.get("it", {})
	check(not it.is_empty() and it.name == "Ember Tooth" and it.elems == ["fire"] and it.has("forged"), "forged: Ember Tooth, a fire sword")
	check(p.bag.size() == nb and not p.bag.any(func(x): return x.get("cat", "") == "shd"), "the gem went into it (the pack has the sword instead)")
	check(int(p.mats.get("plains.ore.1", 0)) == 4 and int(p.mats.get("plains.ore.0", 0)) == 1 and p.coins < 5000, "the materials and coins were used")
	check(int(g.prog.get("forgeXP", 0)) > 0 or Forge.smith(g) > sm0, "Smithing grows from forging")
	check(g.prog.get("forgeJ", {}).size() == 1 and it.forged.get("first", false), "the design goes in the forging journal")
	# not enough left for another
	F.gem = {}
	p.mats.erase("plains.hide.0")
	check(not Forge.eval(g, F).ok, "not enough materials: it won't forge")
	# armor
	p.mats = {"plains.hide.2": 6, "forest.silk.0": 2, "plains.hide.1": 2}
	var FA := Forge.new_state(); FA.ty = "Chestpiece"; FA.bp = "jerkin"
	FA.sel = {"shell": "plains.hide.2", "lining": "forest.silk.0", "bind": "plains.hide.1"}
	var EA := Forge.eval(g, FA)
	check(EA.ok and EA.s.def > 0 and EA.s.hp > 0, "a leather jerkin: %.1f armor, %.1f health" % [EA.s.get("def", 0), EA.s.get("hp", 0)])
	var ra := Forge.make(g, FA)
	var arm: Dictionary = ra.get("it", {})
	check(arm.get("bases", [""])[0] == "fchest_L" and DB.wr_slot(arm) == "chest", "forged into a chestpiece you can wear")
	p.bag.erase(arm); p.wear(arm); p.recompute()
	var def0: float = p.st.def
	check(def0 >= EA.s.def - 0.01, "wearing it gives its armor")
	# wear and breaking
	p.bag.erase(it)
	p.hot[0] = it; p.select_hot(0); p.sync_hands()
	g.leave_town(2); await frames(2)
	for e in g.enemies: e.dormant = true
	var foe = g.spawn(DB.MONS.filter(func(x): return not x.get("boss", false))[0], p.x + 20, p.z); foe.dormant = false; foe.hp = 1e6
	var d0: float = it.dur
	g.hit(foe, 10.0, it)
	check(it.dur < d0, "a forged weapon wears as it strikes (%.2f left)" % it.dur)
	it.dur = 0.1
	g.hit(foe, 10.0, it)
	check(it.dur == 0.0 and it.get("broke", false), "and breaks")
	var dealt_broken := INF
	for k in 6:   # the least of a few hits, so a lucky crit doesn't count
		var h0: float = foe.hp
		g.hit(foe, 100.0, it)
		dealt_broken = minf(dealt_broken, h0 - foe.hp)
	check(dealt_broken > 0 and dealt_broken < 80.0, "a broken weapon hits for half (%.0f of 100)" % dealt_broken)
	var ad0: float = arm.dur
	p.inv = 0.0; p.dash_t = -1.0
	p.hurt_by(40.0, "")
	check(arm.dur < ad0, "forged armor wears as you are hurt (%.1f left)" % arm.dur)
	arm.dur = 0.0; Forge.broke(g, arm)
	check(p.st.def < def0, "broken armor protects half as much (%.1f → %.1f)" % [def0, p.st.def])
	g.enemies.erase(foe); foe.queue_free()
	# repair
	g.enter_town(false); await frames(1)
	p.mats = {"plains.ore.1": 4, "plains.hide.2": 3}
	p.coins = 1000
	var C := Forge.repair_cost(g, it)
	check(C.n == 2 and C.opts == ["plains.ore.1"], "repairing it takes 2 iron (its own kind)")
	var rm := Forge.repair(g, it)
	check(it.dur == float(it.durMax) and not it.has("broke") and int(p.mats.get("plains.ore.1", 0)) == 2 and p.coins < 1000, "repaired: " + rm)
	Forge.repair(g, arm)
	check(arm.dur == float(arm.durMax) and absf(p.st.def - def0) < 0.01, "the jerkin too, back to full armor")
	check(Forge.repair_cost(g, it).is_empty(), "nothing left to mend")
	# the window draws every step
	U.open(); U.F = F
	for st in range(1, 11):
		U.F.step = st; U.queue_redraw(); await frames(1)
	U.page = "repair"; U.queue_redraw(); await frames(1)
	check(U.buttons.size() >= 3, "the forge window draws every step and the repair page")
	U.act("classic")
	check(not U.visible and g.craft.visible, "the old Crafting Table is one click away")
	g.craft.close()
	# the crafting table in Aldmoor opens the forge
	var cs = g.town.stations.filter(func(s): return s.key == "craft")[0]
	p.x = cs.x; p.z = cs.z
	g.interact(); await frames(1)
	check(g.forge_ui.visible, "the Crafting Table in Aldmoor opens the Forge")
	g.forge_ui.close()
	# forged things save
	g.save_now()
	var sv = Saves.load_run(5)
	var hs = sv.hot[0]
	check(hs.get("forged", {}).get("bp", "") == "arming" and int(hs.durMax) == it.durMax, "forged things save with their durability")
	Saves.apply_run(g, sv)
	check(p.hot[0].has("forged") and p.worn_item("chest") != null and p.worn_item("chest").bases[0] == "fchest_L", "and load back")
	Saves.delete_slot(5)
	print("FORGETEST ", "OK" if fails == 0 else "FAILED", " (%d failed)" % fails)
	get_tree().quit()
