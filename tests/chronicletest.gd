extends Node
## Your Chronicle and the deeper Chronicle of Forgeborn: the book in chapter order with the newer chapters, the
## deeds written down as chapters, renown and the merchant discount, greetings and rumours in the talk system,
## passers-by and guards in Aldmoor, the storyline chapters, the L book's two tabs, saving and older saves.
## Run: -- --chronicletest
var g
var fails = 0

func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok: fails += 1


func frames(n: int) -> void:
	for i in n: await get_tree().process_frame


func lore(id: String) -> Dictionary:
	var L: Array = Vast.D.RLORE.filter(func(c): return c.id == id)
	return L[0] if not L.is_empty() else {}


func _ready() -> void:
	g = get_parent()
	await get_tree().process_frame
	Saves.delete_slot(5)
	g.new_game(5)
	g.talk_ui.no_intros = true
	await frames(3)
	var p = g.player
	var Ch: Chronicle = g.chron
	# ---- the Chronicle of Forgeborn: every chapter, in order, the old ones kept
	var RL: Array = Vast.D.RLORE
	var nums: Array = RL.map(func(c): return Chronicle.roman(str(c.t)))
	var inorder := true
	for i in range(1, nums.size()): inorder = inorder and int(nums[i]) == int(nums[i - 1]) + 1
	check(RL.size() == 33 and int(nums[0]) == 1 and inorder, "thirty-three chapters, I to XXXIII, none missing (%d)" % RL.size())
	check(RL[0].id == "forge" and RL[7].id == "g_space" and RL[18].id == "bells" and RL[19].id == "eleven_s", "the old chapters keep their places; XIX fills the gap before the Sanctum")
	var paras := 0
	for c in RL.slice(0, 18): paras += (c.p as Array).size()
	check(paras >= 80, "the first eighteen chapters are deeper (%d paragraphs, were 56)" % paras)
	check(str(lore("aldmoor").p).contains("Ser Maren Holt") and str(lore("aldmoor").p).contains("Orrin") and str(lore("depths").p).contains("Sleeper Below"), "the bible tells Ashenfall, the Old Kings and the Sleeper as the storylines do")
	check(not str(lore("king").p).contains("Four hundred years before Aldmoor") and str(lore("king").p).contains("Four hundred years ago"), "Vashar's date agrees with the Chained King's four hundred years")
	var all_sty := true
	for id in Story.D.STYD:
		all_sty = all_sty and not lore("sty_" + id).is_empty() and not g.vast.lore_ok(lore("sty_" + id))
	check(all_sty and not lore("sty_origin").is_empty(), "every storyline has its chapter, blank until it is finished")
	check(g.vast.lore_ok(lore("bells")), "XIX, the Year of the Open Ground, is open to everyone")
	# ---- your Chronicle starts
	Ch.check()
	check(Ch.C().deeds.has("start") and int(Ch.C().deeds.start[0]) >= 0 and Ch.ren == 0, "the Chronicle begins the day you come up the stair; renown 0")
	check(is_equal_approx(Chronicle.price_f(g), 1.0), "a stranger pays full price")
	var pr0: int = g.stations.price({"cat": "potion", "name": "Healing Potion", "rar": 1})
	# ---- deeds
	g.msgs.clear()
	g.prog.best = 11   # floor 11 reached: ten cleared
	Ch.check()
	check(Ch.C().deeds.has("best1") and Ch.C().deeds.has("best5") and Ch.C().deeds.has("best10") and not Ch.C().deeds.has("best20"), "floors one, five and ten are written down")
	check(g.msgs.any(func(m): return str(m.t).begins_with("The Chronicle:")), "and the Chronicle says so")
	g.story.add("kill", 1000); Skills.sk(g).L = 16
	g.story.S().lands["wyrm"] = 1
	Ch.check()
	check(Ch.C().deeds.has("kill1000") and Ch.C().deeds.has("lv15") and Ch.C().deeds.has("l_wyrm"), "a thousand foes, level fifteen, the Wyrmreach")
	var CH: Array = Ch.chapters()
	check(CH.size() == 8 and (CH[1].rows as Array).size() == 3 and str(CH[1].rows[2][1]).contains("tenth floor"), "eight chapters; the Depths chapter has three lines, oldest first")
	# ---- a world fact: only written if it happens while you play
	g.prog.vast = {"found": {"walkers": 1}}
	Ch._ref = null; Ch.check()
	check(not Ch.C().deeds.has("vast1"), "a giant someone else in this world found is not your deed")
	g.prog.giants = {"titan": {"t0": 1.0}, "lair": {}}
	Ch.check()
	check(Ch.C().deeds.has("titan1"), "a Titan that falls while you play is")
	# ---- renown and what it buys
	check(Ch.ren >= 12 and Ch.tier_i() >= 1, "renown %d: %s" % [Ch.ren, Ch.tier().get("name", "")])
	var pr1: int = g.stations.price({"cat": "potion", "name": "Healing Potion", "rar": 1})
	check(Chronicle.price_f(g) < 1.0 and pr1 < pr0, "merchants ask less of a known name (%d, was %d)" % [pr1, pr0])
	# ---- what people say
	var P: Dictionary = Talk.people(g).filter(func(q): return not q.divine)[0]
	var nm := Talk.char_name()
	var gl := ""
	for i in 30:
		gl = Ch.greet_line(true)
		if gl != "": break
	check(gl != "" and not gl.contains("$pname"), "a greeting that knows your deeds: \"%s\"" % gl)
	check(Ch.rumours().any(func(r): return str(r).contains(nm)), "rumours about you, by name")
	var heard := false
	for i in 300:
		if Talk.gossip(g, P, Talk.rel(g, P.key)).contains(nm): heard = true; break
	check(heard, "the talk system passes them on")
	var greeted := false
	for i in 40:
		var R: Dictionary = Talk.reply(g, P, "hello")
		var txt := str(R.get("text", R))
		for e in Ch.latest().slice(0, 3):
			for s in e.get("g", []): greeted = greeted or txt.contains(str(s).replace("$pname", nm).left(20))
		for s in Ch.tier().get("greet", []): greeted = greeted or txt.contains(str(s).replace("$pname", nm).left(20))
		if greeted: break
	check(greeted, "and someone greets you by them")
	# ---- passers-by and guards in Aldmoor
	if g.town.inside != "": g.town.go_out()
	await frames(2)
	var guard: Array = g.people.list.filter(func(f): return str(f.d.get("k", "")) == "guard")
	check(not guard.is_empty() and Ch.remark(guard[0]) != "", "a guard has a word for a known knight: \"%s\"" % (Ch.remark(guard[0]) if not guard.is_empty() else ""))
	if not g.people.list.is_empty():
		var f: Dictionary = g.people.list[0]
		f.vis = true; p.x = float(f.x) + 1.0; p.z = float(f.z)
		g.msgs.clear(); Ch._said = {}
		var said := false
		for i in 40:
			Ch.rem_t = 0.0; Ch._remarks(0.1)
			if g.msgs.any(func(m): return str(m.t).begins_with(str(f.name).split(" ")[-1])): said = true; break
		check(said, "someone you walk past remarks on you")
	# ---- a finished storyline: its chapter here and in the old book, and how the town takes it
	var S: Dictionary = g.story.S()
	S.s.ruler = {"st": 3, "i": 13, "q": 0, "end": "iron"}
	S.dec.ruler = {"ship": "feed"}
	Ch.check()
	check(g.vast.lore_ok(lore("sty_ruler")), "finishing the Crown of Aldmoor opens chapter XXIII of the Chronicle of Forgeborn")
	CH = Ch.chapters()
	var rc: Dictionary = CH[-1]
	check(str(rc.t).contains("The Crown of Aldmoor") and (rc.rows as Array).size() == 14, "your Chronicle has a chapter for it: every step and the ending")
	check((rc.rows as Array).any(func(r): return str(r[1]).contains("Pardon them")) and str(rc.rows[-1][1]).contains("The Iron Throne"), "with what you decided, and how it ended")
	check(Ch.wary() and Ch.rumours().any(func(r): return str(r).contains("Nobody argues")), "an iron throne: people are careful, and say so")
	# ---- the L book: two tabs
	for u in [g.realm_ui, g.talk_ui, g.book, g.inv]:
		if u.visible: u.close()
	g.stations.close()
	var ev := InputEventKey.new(); ev.physical_keycode = KEY_L; ev.pressed = true
	g._unhandled_input(ev); await frames(2)
	check(g.stations.visible and g.stations.mode == "vbook" and g.vast.bk == "forge", "L opens the Chronicle of Forgeborn")
	check(g.stations.buttons.any(func(b): return b.act == "vxtab" and b.arg == "mine"), "with a tab for your own Chronicle")
	g.stations.act("vxtab", "mine"); await frames(2)
	check(g.vast.bk == "mine" and g.stations.buttons.filter(func(b): return b.act == "vxcch").size() == 9, "Your Chronicle: nine chapters so far")
	g.stations.act("vxcch", 8); await frames(2)
	check(Ch.cp == 8, "a storyline's chapter reads")
	if g.stations.buttons.any(func(b): return b.act == "vxcmore"):
		g.stations.act("vxcmore", 3); await frames(2)
		check(Ch.co == 3, "a long chapter pages on")
	g.stations.act("vxtab", "forge"); await frames(1)
	g.stations.act("vxpg", 22); await frames(2)
	check(g.vast.bk == "forge" and g.vast.bp == 22, "and back to the history")
	g.stations.close()
	# ---- saving, and an older save without a Chronicle
	g.save_now()
	var prg := Saves.load_prog(5)
	check(prg.get("chron", {}).get("deeds", {}).has("best10") and prg.get("chron", {}).get("sty", {}).has("ruler"), "it all saves")
	g.prog.erase("chron")
	g.msgs.clear()
	Ch.check()
	check(Ch.C().deeds.has("best10") and int(Ch.C().deeds.best10[0]) == -1 and not g.msgs.any(func(m): return str(m.t).begins_with("The Chronicle:")), "an older save: what you already did goes in quietly, as Before")
	Saves.delete_slot(5)
	print("CHRONICLETEST ", "OK" if fails == 0 else "FAILED", " (%d failed)" % fails)
	get_tree().quit()
