extends Node
## Storylines: the rumours, the people, decisions, objectives, duels, endings and boons; the crossovers and the
## thirteenth story; the Kingdom page; the quest tracker (U); the Storylines page (O). Run: -- --storytest
var g
var fails = 0

func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok: fails += 1


func frames(n: int) -> void:
	for i in n: await get_tree().process_frame


func station(key: String):
	var L: Array = g.town.stations.filter(func(s): return s.key == key)
	return L[0] if not L.is_empty() else null


## play one storyline through: talk to whoever it names, take the first answer, do what is asked
func drive(St: Story, id: String, limit := 40) -> void:
	var n := 0
	while not St.done(id) and n < limit:
		n += 1
		var q: Dictionary = St.S().s[id]; var step: Dictionary = St.cur(id); var o: Dictionary = step.get("obj", {})
		if int(q.q) == 1:
			if o.has("c"): St.S().c[o.c + ("@" + str(o.land) if o.get("land", "") != "" and o.get("land") != null else "")] = St.C(o.c) + float(o.n) + 1.0
			if o.has("and"): St.S().c[o.and.c] = St.C(o.and.c) + float(o.and.n) + 1.0
			if o.has("duel"): q.q = 2
			if o.has("c") and o.c.begins_with("land:"): St.S().lands[o.c.substr(5)] = 1
			if o.has("c") and o.c in ["level"]: Skills.sk(g).L = maxi(int(Skills.sk(g).L), int(o.n) + 1)
			if o.has("c") and o.c.begins_with("lore:"): g.vast.lore_open(o.c.substr(5))
			if o.has("c") and not St.obj_ok(o, q) and not o.has("duel"): q.q = 2   # facts this test can't easily make
			St.t = 0.0; St.tick(0.01)
		St.talk(step.at)
		if St.dlg.is_empty(): continue
		if o.has("pay"): g.player.coins += int(o.pay)
		St.act(g.stations, "syopt", 0)


func _ready() -> void:
	g = get_parent()
	await get_tree().process_frame
	Saves.delete_slot(5)
	g.new_game(5)
	g.talk_ui.no_intros = true
	await frames(3)
	var p = g.player
	var St: Story = g.story
	p.hp = 1e9; p.max_hp = 1e9
	check(Story.D.STYD.size() == 10 and Story.D.STYX.size() == 8 and Story.D.ALL.has("origin") and Story.D.ALL.size() == 19, "ten storylines, eight crossovers and the thirteenth")
	var nsteps := 0
	for k in Story.D.STYD: nsteps += Story.D.STYD[k].st.size()
	check(nsteps >= 100, "%d steps across the ten" % nsteps)
	check(St.S().s.is_empty(), "nothing has found you yet")
	var ks = station("king")
	var bs = station("bank")
	# the King's errand: a first hour from the castle (the King, the Depths' second floor, back to him, the Treasury)
	check(not St.depths_seen() and St.er_open() and St.lines().any(func(l): return str(l[0]).contains("The King's Errand") and str(l[1]).contains("King Aldric")), "a new knight: the tracker says to see King Aldric")
	g.enter_wild(); await frames(2)
	check(not St.lines().any(func(l): return str(l[0]) == "The Forgeborn Depths" or str(l[0]).begins_with("Floor ")), "out in the wild before the Depths: no Depths or floor line")
	g.enter_town(false); await frames(2)
	ks = station("king"); bs = station("bank")
	g._station_go(ks); await frames(1)
	check(g.stations.mode == "story" and St.dlg.who.contains("King Aldric") and str(St.dlg.lines[1]).contains("Depths"), "he has a first errand: down into the Depths")
	g.stations.act("syopt", 0)
	check(St.er_st() == 1 and St.lines().any(func(l): return str(l[1]).begins_with("Reach floor 2 of the Depths")), "you take it: reach floor 2 (the tracker shows it)")
	g.leave_town(1); await frames(2)
	St.t = 0.0; St.tick(0.01)
	check(St.depths_seen() and St.er_st() == 1, "the first floor is not enough")
	g.leave_town(2); await frames(2)
	St.t = 0.0; St.tick(0.01)
	check(St.er_st() == 2 and St.lines().any(func(l): return str(l[1]).contains("Go back to King Aldric")), "floor 2: go back to the King")
	g.enter_wild(); await frames(2)
	check(St.lines().any(func(l): return str(l[0]) == "The Forgeborn Depths"), "out in the wild, the Depths line shows once you have been down")
	g.enter_town(false); await frames(2)
	ks = station("king"); bs = station("bank")
	g._station_go(ks); await frames(1)
	g.stations.act("syopt", 0)
	check(St.er_st() == 3 and St.lines().any(func(l): return str(l[1]).contains("Treasury")), "he sends you to the Treasury for your pay")
	var cpay: int = p.coins
	g._station_go(bs); await frames(1)
	check(St.dlg.who.contains("Steward"), "the Royal Steward has your purse")
	g.stations.act("syopt", 0)
	check(St.er_st() == 4 and p.coins == cpay + int(Story.D.ERRAND.coins) and not St.lines().any(func(l): return str(l[0]).contains("The King's Errand")), "paid (%d coins), and the errand leaves the tracker" % int(Story.D.ERRAND.coins))
	g.chron.check()
	check(g.chron.C().deeds.has("errand"), "the Chronicle writes it down")
	g._station_go(bs); await frames(1)
	check(g.stations.mode == "bank", "after that the Treasury is the Treasury again")
	g.stations.close()
	# a rumour, when the way you play points at it
	Skills.sk(g).L = 6
	St.hint_t = 0.0; St.t = 0.0; St.tick(0.01)
	check(St.S().s.has("ruler") and int(St.S().s.ruler.st) == 1, "level 6: a rumour about the Crown of Aldmoor")
	check(St.lead_who("ruler") == "k:bank" and St.lines().any(func(l): return str(l[0]).contains("Lead: The Royal Steward")), "the rumour is a lead in the tracker, and it names the one it names (the Royal Steward)")
	g.stations.open("storylines"); St.sel = "ruler"; await frames(1)
	g.stations.close()
	g._station_go(bs); await frames(1)
	check(g.stations.mode == "story" and St.dlg.lines[0].contains("King Aldric") and St.lead_who("ruler") == "k:king", "the Steward was only sent to find you: King Aldric wants you")
	check(St.lines().any(func(l): return str(l[0]).contains("Lead: King Aldric")), "and the lead follows")
	g.stations.close()
	g._station_go(ks); await frames(1)
	check(g.stations.mode == "story" and int(St.S().s.ruler.st) == 2 and St.dlg.who.contains("King Aldric"), "King Aldric has an errand for you")
	g.stations.act("syopt", 0)
	check(int(St.S().s.ruler.q) == 1, "you take it on")
	var lines := St.lines()
	check(lines.any(func(l): return str(l[0]).contains("A knight's errand")), "the quest tracker shows it")
	for i in 15:
		var e = g.spawn(DB.MONS[0], p.x + 2, p.z); e.hp = 0.0; g.kill(e)
	St.t = 0.0; St.tick(0.01)
	check(int(St.S().s.ruler.q) == 2, "fifteen raiders: go back to the King")
	g._station_go(ks); await frames(1)
	check(St.dlg.lines.any(func(l): return str(l).begins_with("Fifteen")), "he hears your report")
	var x0: int = int(Skills.sk(g).get("xp", 0)); var c0: int = p.coins
	g.stations.act("syopt", 0)
	check(int(St.S().s.ruler.i) == 1 and p.coins > c0, "the step is done, with a reward")
	g._station_go(bs); await frames(1)
	check(St.dlg.opts.size() == 4 and St.dlg.who.contains("Steward"), "the Royal Steward: the missing shipment, three answers")
	g.stations.act("syopt", 1)
	check(St.S().dec.ruler.ship == "feed" and float(St.S().e.ruler.people) == 2.0, "you pardon them: it is remembered")
	g.stations.act("syopt", 0)
	check(int(St.S().s.ruler.i) == 2, "and the story goes on")
	# other business still works
	g.stations.close()
	St.S().s.ruler.q = 1
	St.S().s.ruler.q = 1
	g._station_go(ks); await frames(1)
	check(St.dlg.is_empty() and not (g.stations.visible and g.stations.mode == "story"), "while you are busy with it, the King's own business")
	if g.realm_ui.visible: g.realm_ui.close()
	if g.talk_ui.visible: g.talk_ui.close()
	g._station_go(bs); await frames(1)
	check(g.stations.mode == "bank", "and the Treasury, when no story waits there")
	g.stations.close(); St.S().s.ruler.q = 0
	# play the rest of the Ruler's story
	drive(St, "ruler")
	check(St.done("ruler") and St.S().fl.has("kd"), "the Crown of Aldmoor, to the end")
	var endk: String = St.S().s.ruler.end
	check(endk != "" and Story.D.STYD.ruler.ends[endk][0] in St.S().titles, "an ending from what you decided: %s" % Story.D.STYD.ruler.ends[endk][0])
	check(not St.S().boon.is_empty(), "and a lasting boon")
	check(int(g.life.get("stydone", 0)) >= 1 and int(g.life.get("sty_ruler_s", 0)) >= 1, "story achievements count (%d, %d)" % [int(g.life.get("stydone", 0)), int(g.life.get("sty_ruler_s", 0))])
	# the Kingdom page
	check(St.kd_on(), "a Kingdom page")
	var K := St.kd()
	g.sky.dayn = 5; K.day = g.people.day() - 1; c0 = p.coins
	St._kd_tick()
	check(p.coins > c0 and float(K.tre) > 500.0, "a day passes: taxes in, and your share")
	var tre0: float = K.tre
	g.stations.open("kingdom"); await frames(1)
	g.stations.act("syact", "fest")
	check(float(K.tre) == tre0 - 250.0 and float(K.hap) > 50.0, "hold a festival")
	g.stations.act("syadv", "steward"); g.stations.act("syadv", "veyra"); g.stations.act("syadv", "seraphine"); g.stations.act("syadv", "okon")
	check(K.adv.size() == 3, "three advisers at most")
	K.ev = {"t": Story.KEV[0][0], "o": Story.KEV[0][1]}
	g.stations.act("syev", 1)
	check(K.ev == null, "a matter decided")
	g.stations.act("sytax", 2)
	check(int(K.tax) == 2, "heavy taxes")
	g.stations.close()
	# a duel out in the world
	var did := ""; var di := -1
	for id in Story.D.STYD:
		var stp: Array = Story.D.STYD[id].st
		for i in stp.size():
			if stp[i].get("obj", {}).has("duel") and did == "": did = id; di = i
	check(did != "", "some stories end in a duel (%s)" % did)
	St.S().s[did] = {"st": 2, "i": di, "q": 1}
	var dl: Dictionary = Story.D.STYD[did].st[di].obj.duel
	g.enter_wild(); await frames(2)
	var spot := Vector2.ZERO
	for t in 4000:
		var x := randf() * Wild.WSIZE; var z := randf() * Wild.WSIZE
		if Wild.land_at(x, z) == dl.land: spot = Vector2(x, z); break
	p.x = spot.x; p.z = spot.y
	St.t = 0.0; St.tick(0.01)
	check(St.duel != null and St.duel.m.name == dl.n, "%s finds you in %s" % [dl.n, dl.land])
	St.duel.hp = 0.0; g.kill(St.duel)
	check(int(St.S().s[did].q) == 2, "victory: go back")
	# story people in town
	g.enter_town(false); await frames(2)
	var pid := ""
	for k in Story.D.STYN:
		if Story.D.STYN[k].spot.has("town"): pid = k; break
	for id in Story.D.STYD:
		var stp2: Array = Story.D.STYD[id].st
		for i in stp2.size():
			if stp2[i].at == pid: St.S().s[id] = {"st": 2, "i": i, "q": 0}; break
		if St.wanted().has(pid): break
	St.t = 0.0; St.tick(0.01)
	check(station("sty:" + pid) != null, "%s waits for you in town" % Story.D.STYN[pid].n)
	g._station_go(station("sty:" + pid)); await frames(1)
	check(g.stations.mode == "story" and St.dlg.who.begins_with(Story.D.STYN[pid].n), "and talks to you")
	check(Story.D.STYN.values().all(func(N): return (", " if not N.t.begins_with("of ") else " of ") in Story.titled(N)) and St.dlg.who == Story.titled(Story.D.STYN[pid]) and station("sty:" + pid).n == St.dlg.who, "named as one says it, with a comma before what they are (%s)" % St.dlg.who)
	check(DB.said("Mother Silt, the Tidewarden") + " has fallen!" == "Mother Silt, the Tidewarden, has fallen!" and DB.said("Grak the Bat Lord") == "Grak the Bat Lord", "a name with a comma in it takes another behind it")
	g.stations.close()
	# out in the land they walk up behind you (they used to appear 4 m before your eyes), and find you again if you leave them
	St.S().s["conqueror"] = {"st": 2, "i": 0, "q": 0}
	g.enter_wild(); await frames(2)
	for t in 4000:
		var q := Vector2(randf(), randf()) * Wild.WSIZE
		if Wild.land_at(q.x, q.y) == "shattered" and Wild.land_at(q.x + 300.0, q.y) == "shattered" and not g.wild.is_wall(q.x, q.y): p.x = q.x; p.z = q.y; break
	await frames(3)
	var home := Vector2(p.x, p.z)
	var there := func() -> bool:
		St.come_t = 0.0; St._people()
		var m: Dictionary = St.npcs.get("marshal", {})
		return not m.is_empty() and Vector2(m.x - p.x, m.z - p.z).length() < 6.0 and not p.cam.is_position_in_frustum(Vector3(m.x, p.cam.global_position.y, m.z))
	check(there.call(), "Marshal Edda Kray walks up behind you in the Yornlands")
	check(St.lines().any(func(l): return str(l[1]) == "Talk to Marshal Edda Kray · The Yornlands"), "and the quest list says in which land")
	St.S().s["conqueror"] = {"st": 2, "i": 12, "q": 1}
	check(St.prog_text("conqueror") == "Defeat the Rift-Eye in the Yornlands", "a land's name reads right in a sentence")
	St.S().s["conqueror"] = {"st": 2, "i": 0, "q": 0}
	p.x = home.x + 300.0; await frames(3)
	check(there.call(), "and finds you again when you have left her behind")
	# the thirteenth story
	for id in Story.D.STYD: St.S().s[id] = {"st": 3, "i": 99, "q": 0, "end": Story.D.STYD[id].ends.keys()[0]}
	St.hint_t = 0.0; St.t = 0.0; St.tick(0.01)
	var gotx: bool = St.S().s.keys().any(func(k): return str(k).begins_with("x"))
	check(gotx, "two finished stories make a crossover")
	for k in range(8): St.S().s["x%d" % k] = {"st": 3, "i": 9, "q": 0, "end": "done"}
	St.hint_t = 0.0; St.t = 0.0; St.tick(0.01)
	check(St.S().s.has("origin"), "seven finished: What the Stones Remember")
	# the pages
	g.stations.open("storylines"); await frames(2)
	St.sel = "origin"; await frames(1)
	g.stations.act("sykd", null); await frames(1)
	check(g.stations.mode == "kingdom", "from Storylines to the Kingdom page")
	g.stations.close()
	for u in [g.realm_ui, g.talk_ui, g.book, g.inv]:
		if u.visible: u.close()
	print("DBG vis ", g.realm_ui.visible, g.talk_ui.visible, g.stations.visible, g.book.visible, g.inv.visible, g.over)
	var ev := InputEventKey.new(); ev.physical_keycode = KEY_O; ev.pressed = true
	g._unhandled_input(ev); await frames(1)
	check(g.stations.visible and g.stations.mode == "storylines", "O opens the Storylines page")
	g.stations.close()
	St.qt = true
	var ev2 := InputEventKey.new(); ev2.physical_keycode = KEY_U; ev2.pressed = true
	g._unhandled_input(ev2)
	check(not St.qt, "U hides the quest tracker")
	St.toggle_qt()
	# the Chronicles: a finished storyline opens its chapter of the Chronicle of Forgeborn, and has one in yours (chronicle.gd)
	g.chron.check()
	var fin: Array = Story.D.STYD.keys().filter(func(k): return St.done(k))
	var opened: Array = fin.filter(func(k): return g.vast.lore_ok(g.vast.D.RLORE.filter(func(c): return c.id == "sty_" + k)[0]))
	check(fin.size() >= 7 and opened.size() == fin.size(), "every finished storyline opens its chapter of the Chronicle of Forgeborn (%d)" % opened.size())
	var begun: int = St.S().s.keys().filter(func(k): return int(St.S().s[k].st) >= 2 and Story.D.ALL.has(k)).size()
	var CH: Array = g.chron.chapters()
	check(CH.size() == 8 + begun and CH.slice(8).all(func(c): return not (c.rows as Array).is_empty()), "and your own Chronicle has a chapter for each story you began (%d)" % begun)
	check(CH.slice(8).any(func(c): return str(c.rows[-1][1]).begins_with("And so it ended")), "with how it ended")
	# no opening film any more (the owner took it out, 20 Dec 2026)
	check(not ("cine" in g) and not ResourceLoader.exists("res://scripts/cine.gd"), "no opening cutscene")
	g.save_now()
	var prg := Saves.load_prog(5)
	check(prg.get("story", {}).get("s", {}).has("ruler") and prg.get("story", {}).get("fl", {}).has("kd"), "it all saves")
	g.prog.erase("story")
	check(St.S().s.is_empty() and St.lines() is Array, "an old save without stories still loads")
	Saves.delete_slot(5)
	print("STORYTEST ", "OK" if fails == 0 else "FAILED", " (%d failed)" % fails)
	get_tree().quit()
