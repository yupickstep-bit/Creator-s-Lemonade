extends Node
## Orrin's Silence and The Ninth Name (Part 43): the four grounds, the wonders (drawn far off, solid near),
## the footprints, the Measurers, the three dungeons, the Burrower Queen, the Warden and the Ninth, all three
## endings, Orrel's errands, Stonebacks and Burrowers; and the other quest rows done with it:
## escort quests, your standing with a warlord, the storylines' achievements, story pages and Endless mode. Run: -- --orrintest
var g
var fails = 0

func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok: fails += 1


func frames(n: int) -> void:
	for i in n: await get_tree().process_frame


func opt(label: String) -> void:
	for o in g.story.dlg.get("opts", []):
		if o[0] == label: o[1].call(); return
	print("  (no option '%s' in %s)" % [label, str(g.story.dlg.get("opts", []).map(func(o): return o[0]))])


func kill(e) -> void:
	if e != null and is_instance_valid(e): e.hp = 0.0; g.kill(e)


func _ready() -> void:
	g = get_parent()
	await get_tree().process_frame
	Saves.delete_slot(5)
	g.new_game(5)
	g.talk_ui.no_intros = true
	await frames(3)
	var p = g.player
	var O: Orrin = g.orrin
	p.hp = 1e9; p.max_hp = 1e9
	# the land
	var Hm := Orrin.mk("helm"); var Hd := Orrin.mk("hand"); var St := Orrin.mk("stair")
	check(Orrin.marks().size() == 16 + 1 + 13 + 1 + 21 + 11 + 2, "sixty-five wonders laid out (%d)" % Orrin.marks().size())
	check(Wild.land_at(Hm.x, Hm.z) == "orr_plain" and Wild.land_at(Orrin.mk("st5").x, Orrin.mk("st5").z) == "orr_court" and Wild.land_at(Orrin.mk("rb6").x, Orrin.mk("rb6").z) == "orr_ribs" and Wild.land_at(Hd.x, Hd.z) == "orr_sea",
		"the Footfall Plain, the Standing Court, the Ribfields and the Leaning Sea")
	check(Wild.level_at(Orrin.X0 + 30, Orrin.Z0 + 2000) <= 62 and Wild.level_at(Orrin.X0 + Orrin.S - 30, Orrin.Z0 + 2000) >= 100, "it gets harder from 60 to 104 going east (%d → %d)" % [Wild.level_at(Orrin.X0 + 30, Orrin.Z0 + 2000), Wild.level_at(Orrin.X0 + Orrin.S - 30, Orrin.Z0 + 2000)])
	check(Wild.LANDK.size() == 24 and Wild.WNAME.orr_court.begins_with("Orrin's Silence"), "four new lands with names")
	g.enter_wild(); await frames(3)
	var fp: Array = Orrin.foot_prints()
	check(fp.size() == 26 and g.wild.tile(int(fp[3][0]), int(fp[3][1])) == Wild.T_WATER, "the footprints are lakes")
	check(not g.wild.is_wall(Hm.x + 66, Hm.z + 6), "clear ground at the Measurers' camp")
	# arriving: the Helm, the camp, the people, the first wonder
	p.x = Hm.x + 64.0; p.z = Hm.z + 2.0
	for i in 3: O.tick(0.6)
	await frames(2)
	check(O.act.has("helm") and O.act.has("st0") and O.act.has("stair"), "the Helm close by and the Court and the Stair far off are drawn (%d wonders)" % O.act.size())
	check(O.act.st15.node.scale.x < 1.0, "far wonders are drawn nearer and smaller")
	check(O.far_need() > 2000.0 and g.player.cam.far >= 60.0, "the camera sees far in Orrin's Silence")
	check(O.O().f.has("helm") and int(g.life.get("orrfound", 0)) >= 1, "you find the Helm")
	check(O.people.has("halewyn") and O.people.has("orrel") and O.people.has("quart") and O.camp_n != null, "the Measurers' camp")
	g.quests._ach_tick()
	check(g.quests.ach().has("orr_1"), "achievement: Something Larger")
	# The Ninth Name
	p.x = O.people.halewyn.x + 1.0; p.z = O.people.halewyn.z
	var ns = O.near_station()
	check(ns != null and ns.key == "orr:halewyn", "talk to Halewyn")
	O.use(ns)
	check(g.stations.visible and g.stations.mode == "story" and g.story.dlg.who.begins_with("Surveyor-Prime Halewyn"), "her talk opens on the story page")
	await frames(2)
	opt("I will look")
	check(int(O.O().q.i) == 1 and O.goal() == "Find five wonders of Orrin's Silence", "step 1: find five wonders")
	var L: Array = g.story.lines()
	check(L.size() > 0 and L[0][0] == "The Ninth Name", "the quest tracker shows The Ninth Name")
	for k in ["statue", "stair", "rib", "skull"]: O._found(k)
	check(O.goal() == "Go back to Halewyn at the Helm", "five found: go back to Halewyn")
	O.halewyn(); opt("Go on")
	check(int(O.O().q.i) == 2, "step 2: the heart of the Fallen One")
	# the Fallen One
	var da := Orrin.door_at("orrd_statue")
	p.x = da.x + 1.0; p.z = da.y
	O.t = 0.0; O.tick(0.1)
	var ds = O.near_station()
	check(ds != null and ds.key == "orrdoor" and ds.realm == "orrd_statue", "the broken neck is a door")
	O.use(ds); opt("Go in")
	await frames(2)
	check(g.in_cave and g.cave.realm == "orrd_statue" and int(g.cave.lv) == 78, "Inside the Fallen One (level 78)")
	check(g.enemies.any(func(e): return e.m.name in Orrin.OD.orrd_statue.foes), "its own foes")
	g.structs.deeper(); g.structs.deeper(); await frames(2)
	var heart = null
	for q in g.structs.inside: if q.key == "orqheart": heart = q
	check(heart != null and not g.structs.inside.any(func(q): return q.key == "deeper"), "two floors down: the Hollow Heart, and no further in")
	g.structs.use(heart); opt("Goodbye")
	check(O.O().dn.has("statue"), "you take a rubbing of the struck-out law")
	g.structs.back(); await frames(2)
	check(g.in_wild and not g.in_cave, "back out into Orrin's Silence")
	O.halewyn(); opt("Go on")
	check(int(O.O().q.i) == 3, "step 3: the Burrower Queen")
	# the Burrower Queen
	var N := Orrin.nest()
	p.x = N.x + 10.5; p.z = N.y
	O.t = 0.0; O.tick(0.1)
	var nst = O.near_station()
	check(nst != null and nst.key == "orrnest", "the collapsed burrow")
	O.use(nst); opt("Stamp on the edge")
	var qn = O.bosses.get("queen")
	check(qn != null and is_instance_valid(qn) and qn.m.name == "The Burrower Queen" and qn.m.boss, "the Burrower Queen comes up")
	var c0: int = p.coins
	kill(qn)
	check(O.O().b.has("queen") and p.coins >= c0 + 6000 and int(g.life.get("orrqueen", 0)) >= 1, "she dies: the plain stops trembling")
	O.halewyn(); opt("Go on")
	check(int(O.O().q.i) == 4, "step 4: the Warden of the Wall")
	# the Warden of the Wall
	g.structs.enter_realm("orrd_wall", Vector2(p.x, p.z)); await frames(2)
	g.structs.deeper(); g.structs.deeper(); await frames(2)
	var wd = O.bosses.get("warden")
	check(wd != null and is_instance_valid(wd) and wd.get_meta("orrB") == "warden", "deep in the Wall, the Warden turns round")
	kill(wd)
	check(O.O().b.has("warden"), "the Warden is still: \"Not back.\"")
	g.structs.back(); await frames(2)
	O.halewyn(); opt("Go on")
	check(int(O.O().q.i) == 5, "step 5: the ninth room under the Stair")
	g.structs.enter_realm("orrd_under", Vector2(p.x, p.z)); await frames(2)
	check(g.cave.realm == "orrd_under" and int(g.cave.lv) == 90, "the Undercity of the Stair")
	g.structs.deeper(); g.structs.deeper(); await frames(2)
	for q in g.structs.inside: if q.key == "orqroom": g.structs.use(q)
	opt("Goodbye")
	check(O.O().dn.has("under"), "the ninth plinth, its name filled with lead")
	g.structs.back(); await frames(2)
	O.halewyn(); opt("Go on")
	check(int(O.O().q.i) == 6, "step 6: find the Lowered Hand")
	p.x = Hd.x - 8.0; p.z = Hd.z + 30.0
	O.t = 0.0; O.tick(0.1); O.t = 0.0; O.tick(0.1)
	check(O.O().f.has("hand") and O.act.has("hand") and O.people.has("ysolde"), "the Lowered Hand, and Ysolde")
	O.halewyn(); opt("Go on")
	check(int(O.O().q.i) == 7, "step 7: decide what to do with the name")
	# the ending: keep the silence
	var save_q: Dictionary = O.O().q.duplicate(true)
	c0 = p.coins
	O.ysolde()
	check(g.story.dlg.opts.size() == 4, "Ysolde tells you the story and asks")
	opt("Keep the silence.")
	check(O.O().q.get("end", "") == "silent" and p.coins >= c0 + 15000 and int(g.life.get("orrend", 0)) >= 1, "ending: Keeper of the Silence")
	check(g.pickups.any(func(q): return q.kind == "item" and q.it.get("name", "") == "Orrin's Unspoken Word"), "Orrin's Unspoken Word")
	check("Keeper of the Silence" in g.prog.get("titles", []), "a title")
	check(O.goal() == "" and not g.story.lines().any(func(l): return l[0] == "The Ninth Name"), "the story is over")
	O.halewyn()
	check(str(g.story.dlg.lines[0]).begins_with("You will not tell me"), "Halewyn remembers what you did")
	g.story.close_dlg()
	# the other endings: say it, or write it down
	for k in ["wake", "written"]:
		O.O().q = save_q.duplicate(true); O.O().b.erase("ninth")
		O.choose(k)
		var nt = O.bosses.get("ninth")
		check(nt != null and is_instance_valid(nt) and nt.m.name == "The Ninth of the Vast" and O.goal() == "Face the Ninth of the Vast at the Lowered Hand", "%s: the Ninth wakes" % k)
		kill(nt)
		check(O.O().q.get("end", "") == k, "%s: the ending (%s)" % [k, Orrin.ENDS[k][0]])
	g.quests._ach_tick()
	check(g.quests.ach().has("orr_end") and g.quests.ach().has("orr_q") and g.quests.ach().has("orr_b3"), "achievements: The Ninth Name, The Queen Is Dead, Larger Things")
	# walls, Stonebacks, Orrel, Burrowers
	var wl := Orrin.mk("wl3")
	p.x = wl.x + 5.0; p.z = wl.z; p.jy = 0.0
	O.t = 0.0; O.tick(0.1); p.x = wl.x + 5.0; p.z = wl.z; O.tick(0.1)
	check(absf(p.x - wl.x) >= 17.0, "you can't walk through the Unfinished Wall")
	var gp := Orrin.mk("wl10")
	p.x = gp.x + 5.0; p.z = gp.z; O.t = 0.0; O.tick(0.1)
	check(absf(p.x - gp.x - 5.0) < 0.01, "but you can go through its gates")
	p.x = St.x + 100.0; p.z = St.z; p.jy = 0.0; O.t = 0.0; O.tick(0.1)
	p.x = St.x + 100.0; p.z = St.z; p.jy = 0.0; O.lp = Vector2(St.x - 420.0, St.z); O.tick(0.1)
	check(absf(p.x - (St.x - 420.0)) < 0.01, "a step of the Hollow Stair is higher than a house")
	p.x = St.x + 540.0; p.z = St.z; p.jy = 308.2; p.vy = -1.0; O.t = 0.0; O.tick(0.1)
	check(absf(p.jy - 308.0) < 0.01 and O.O().m.has("stair"), "you can stand on top of it")
	var b0: Dictionary = Orrin.backs()[0]
	p.x = b0.x + 60.0; p.z = b0.z; p.jy = 0.0; O.tick(0.1)
	check(p.mv.spires.any(func(q): return q.key == "stoneback:sb0"), "a Stoneback is a hill you can climb")
	p.x = b0.x; p.z = b0.z; p.jy = 19.0; O.tick(0.1)
	check(O.O().m.has("back"), "you stand on a Stoneback")
	p.jy = 0.0
	O.O().m.tw = {"tw0": 1, "tw1": 1, "tw2": 1, "tw3": 1}
	c0 = p.coins
	O.orrel(); opt("Hand over the figures")
	check(p.coins == c0 + 7500 and O.O().m.has("p_stair") and O.O().m.has("p_towers") and O.O().m.has("p_back"), "Orrel pays for the figures (7500)")
	p.x = Hm.x - 200.0; p.z = Hm.z; p.jy = 0.0
	check(Wild.land_at(p.x, p.z) == "orr_plain", "out on the Footfall Plain")
	O.bur = null; O.bur_t = 0.0; O.warn = 0.0
	O._burrow(0.1, p)
	check(O.warn > 0.0, "the ground shivers under your feet")
	O._burrow(3.0, p)
	check(O.bur != null and is_instance_valid(O.bur) and O.bur.m.name == "Burrower", "a Burrower comes up under you")
	kill(O.bur)
	if g.in_wild: g.leave_wild()
	O.tick(0.1)
	check(O.act.is_empty() and O.people.is_empty(), "nothing is left behind when you go")
	# escort quests
	var eq := {}
	for i in 200:
		var q: Dictionary = g.quests.make_quest(1)
		if q.t == "escort": eq = q; break
	check(not eq.is_empty() and eq.txt.begins_with("Save 1 trade wagon") and Quests.GQT.has("escort"), "escort quests on the guild board")
	g.quests.gd().q.append(eq)
	g.quests.event("escort")
	check(int(eq.have) == 1, "a saved wagon counts")
	# your standing with a warlord
	var camp: Dictionary = Realms.camps[0]
	var sh = g.shattered
	c0 = p.coins
	sh.pr_add(camp.id, 80)
	check(sh.pr_tier(camp.id) == 2 and p.coins == c0 + 500, "a warlord's Friend (+500 coins)")
	sh.pr_add(camp.id, 300)
	check(sh.pr_tier(camp.id) == 4 and g.pickups.any(func(q): return q.kind == "item" and str(q.it.get("name", "")).ends_with("'s Wardplate")), "his Sworn Shield: a suit of Wardplate")
	g.prog.prep[camp.id] = 30
	sh.talk({"camp": camp.id})
	check(sh.pr_task(camp.id).has("n"), "the warlord's errand")
	sh.pr_task(camp.id).have = sh.pr_task(camp.id).n
	c0 = p.coins
	sh.talk({"camp": camp.id})
	check(p.coins > c0 and sh.prep(camp.id) >= 45, "he pays for it and remembers")
	# the storylines' achievements, story pages, Endless mode
	check(g.quests.ACH.any(func(a): return a[0] == "sty_ruler_s") and g.quests.ACH.any(func(a): return a[0] == "stydone7") and g.quests.ACH.filter(func(a): return str(a[0]).begins_with("sty_")).size() == 50, "five achievements per storyline on the achievements page")
	g.quests.life_add("sty_dragon_s"); g.quests._ach_tick()
	check(g.quests.ach().has("sty_dragon_s"), "Dragon Slayer: a beginning")
	var im := StoryPages.paint("castle")
	check(im.get_width() == 160 and im.get_height() == 90 and im.get_pixel(80, 45) != im.get_pixel(5, 5), "a story page's picture")
	var ended := [false]
	check(not StoryPages.STORY.has("intro"), "no intro pages: the owner took them out")
	g.pages.show_story("end", func(): ended[0] = true)
	check(g.pages.on and g.pages.txt.text.begins_with("On the twentieth floor"), "the ending's first page")
	g.pages.next(); g.pages.next()
	check(g.pages.on and g.pages.btn.text == "Begin", "page 3 of 3")
	g.pages.next()
	check(not g.pages.on and ended[0], "then the game goes on")
	g.first_steps()
	check(g.town.room_at(g.player.x, g.player.z) == "castle", "a new game starts inside the castle's Great Hall")
	# the pages, the map, the save
	O.dlg("Test", ["a line"], []); await frames(2); g.stations.close()
	g.worldmap.open(); await frames(2); g.worldmap.close()
	g.save_now()
	var prg := Saves.load_prog(5)
	check(prg.get("orr", {}).get("q", {}).get("end", "") != "" and prg.get("prep", {}).has(camp.id), "it all saves")
	check("orr" in Chars.WORLD_KEYS and "prep" in Chars.WORLD_KEYS, "Orrin's Silence and the warlords belong to the world")
	g.prog.erase("orr"); g.prog.erase("prep")
	check(O.goal() == "" and int(O.O().q.i) == 0 and sh.prep(camp.id) == 0, "an old save without them still loads")
	Saves.delete_slot(5)
	print("ORRINTEST ", "OK" if fails == 0 else "FAILED", " (%d failed)" % fails)
	get_tree().quit()
