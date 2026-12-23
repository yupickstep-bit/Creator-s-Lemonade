extends Node
## the admin menu: Pause -> Enter a code -> "admin". Only the word opens it; every button is a fixed test action.
## Run: -- --admintest
var g
var fails := 0

func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok: fails += 1

func _ready() -> void:
	g = get_parent()
	await get_tree().process_frame
	Saves.delete_slot(3)
	g.new_game(3)
	for i in 5: await get_tree().process_frame
	var S = g.settings_ui
	var p = g.player
	S.open_pause()
	S._pause_act("code")
	check(S.code_row.visible, "the pause menu has a code box")
	S.code_box.text = "print('x')"; S._code_enter()
	check(not S.admin.visible, "any other code does nothing (it is never run)")
	S._pause_act("code"); S.code_box.text = "  Admin "; S._code_enter()
	var A = S.admin
	check(A.visible and not S.pause.visible, "typing admin opens the admin menu")
	# items
	var n0: int = p.bag.size() + g.vault.size()
	A.item_kind.select(0); A._fill_items()
	check(A.shown.size() == DB.WEAPONS.size(), "every weapon is listed (%d)" % A.shown.size())
	A.item_find.text = "sword"; A._fill_items()
	check(A.shown.size() > 0 and A.shown.all(func(e): return "sword" in str(e[2]).to_lower()), "the search narrows the list (%d)" % A.shown.size())
	A.item_rar.select(4); A.run("items_all")
	check(p.bag.size() + g.vault.size() == n0 + A.shown.size(), "taking everything shown gives each one (pack first, then the Vault)")
	check(p.bag.back().rar == 4 or g.vault.back().rar == 4, "at the rarity chosen")
	for k in [1, 2, 3]:
		A.item_find.text = ""; A.item_kind.select(k); A._fill_items()
		var m0: int = p.bag.size() + g.vault.size()
		A.items.select(0); A.run("items_sel")
		check(p.bag.size() + g.vault.size() == m0 + 1, "a %s can be taken" % A.KINDS[k])
	# materials
	var id: String = g.craft.MATS[0].id; var c0: int = int(p.mats.get(id, 0))
	A.mats.select(0); A.mat_n.value = 5; A.run("mats_sel")
	check(int(p.mats.get(id, 0)) == c0 + 5, "materials go into the Pouch")
	# you
	p.hp = 1.0; A.run("heal"); check(p.hp == p.max_hp, "heal")
	var coins: int = p.coins; A.run("coins"); check(p.coins == coins + 10000, "+10,000 coins")
	var L0: int = int(Skills.sk(g).L); A.run("level", 1); check(int(Skills.sk(g).L) == L0 + 1, "+1 level (%d -> %d)" % [L0, int(Skills.sk(g).L)])
	A.run("gear"); check(p.mv.S().gear.size() == p.mv.GEAR.size(), "all travel gear")
	# world
	A.run("time", 0.75); check(absf(g.sky.tod - 0.75) < 0.01, "time set to midnight")
	A.run("weather", "snow"); g.sky.tick(0.1) if g.sky.has_method("tick") else null
	check(g.sky.force_wx == "snow", "the weather is held")
	A.run("weather", ""); check(g.sky.force_wx == "", "and let go")
	A.run("gate", "C"); check(A.note.text.begins_with("Gates open"), "no gates in town")
	A.run("go_wild"); for i in 5: await get_tree().process_frame
	check(g.in_wild, "travel: outside Aldmoor's gate")
	A.run("weather", "snow"); g.sky.wx_k = 1.0; g.sky.tick(0.1)
	check(g.sky.snow.visible and g.sky.snow.multimesh.instance_count >= 60, "and it snows all round you (%d flakes)" % g.sky.snow.multimesh.instance_count)
	A.run("weather", ""); g.sky.tick(0.1); check(not g.sky.snow.visible, "till it stops")
	var before: int = g.gates.open_gates().size()
	A.run("gate", "E"); check(g.gates.open_gates().size() == before + 1, "an E gate opens beside you")
	A.run("gate_break"); check(g.gates.S().list.any(func(q): return q.state == "broken"), "the nearest gate breaks")
	A.run("gate_clear"); check(g.gates.open_gates().is_empty(), "every gate closed")
	var kid: String = Realms.K.keys().filter(func(k): return k != "aldmoor")[0]
	A.run("go_realm", kid); for i in 5: await get_tree().process_frame
	check(g.in_wild and Vector2(p.x - float(Realms.K[kid].x), p.z - float(Realms.K[kid].z)).length() < 60.0, "travel: to %s" % kid)
	A.run("go_floor", 5); for i in 5: await get_tree().process_frame
	check(not g.in_wild and not g.in_town and g.floor_n == 5, "travel: the Depths, floor 5")
	var wide: Array = range(A.tabs.get_tab_count()).filter(func(i): A.tabs.current_tab = i; var m: Vector2 = A.get_combined_minimum_size(); return m.x > 1024.0 or m.y > 640.0)
	check(wide.is_empty(), "every page fits the smallest screen (too big: %s)" % [wide.map(func(i): return A.tabs.get_tab_title(i))])
	# the war of the Yornlands
	var Y: Dictionary = g.yorn.war(); var n1: int = Y.n
	A.run("yo_step", 1); check(int(Y.n) == n1 + 1 and A.note.text != "", "the war takes a step (%s)" % A.note.text)
	A.run("yo_cocoon", 0.0); check(A.note.text.begins_with("That happens"), "down in the Depths nothing of it can be made")
	var st: int = YornWar.standing(Y, "saelith"); A.run("yo_st", ["saelith", 25]); check(YornWar.standing(Y, "saelith") == st + 25, "standing with Saelith (%s)" % A.note.text)
	A.run("yo_go", "thal"); for i in 40: await get_tree().process_frame
	check(g.in_wild and YornHolds.at(p.x, p.z) == "thal", "travel: into Cinderwatch")
	for k in ["saelith", "varrowmark", ""]:
		A.run("yo_take", k); check(str(Y.o.thal.own) == k, "it goes to %s (%s)" % [k if k != "" else "nobody", A.note.text])
	var nc: int = Y.c.size(); A.run("yo_cocoon", 0.98); check(Y.c.size() == nc + 1 and YornWar.stage(Y, Y.c[-1]) == 3, "a cocoon about to open (%s)" % A.note.text)
	A.run("yo_beast", "strider"); check(Y.b != null and Y.b.id == "strider", "a Great Beast (%s)" % A.note.text)
	A.run("yo_raid"); check(g.enemies.any(func(e): return e.has_meta("goals")), "a raid of beasts (%s)" % A.note.text)
	for act in ["yo_band", "yo_hunt"]: A.run(act); check(A.note.text != "", "%s answers (%s)" % [act, A.note.text])
	A.run("go_town"); for i in 5: await get_tree().process_frame
	check(g.in_town, "travel: home to Aldmoor")
	print("ADMINTEST %s (%d failed)" % ["OK" if fails == 0 else "FAILED", fails])
	Saves.delete_slot(3)
	get_tree().quit()
