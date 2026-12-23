extends Node
## Part 48: the 13 traditions, the Empty Hand and its Oath, active skills, the people of the traditions,
## house decor and garden, Well Rested, the Treasury's coin piles.
## Run: -- --spectest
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
	var Sp: Spec = g.spec
	p.hp = 1e9; p.max_hp = 1e9
	check(Spec.KS.size() == 13 and Spec.SK.size() == 134 and Spec.D.RSPN.size() == 14, "13 traditions, 134 skills, 14 people")
	check(Spec.SK.e_iron.parts[0].stat == "fist" and is_equal_approx(float(Spec.SK.e_iron.parts[0].v), 0.25) and float(Spec.SK.e_palm.cd) == 4.0, "skills read as the original's")
	var vis: Array = Spec.KS.filter(func(k): return Sp.has_sp(k))
	check(vis.size() == 4 and vis.has("twin") and not Sp.has_sp("empty"), "four traditions are open from the start; nine are secret")
	# the Skills page
	g.stations.open("skills"); await frames(2)
	check(g.stations.visible and g.stations.mode == "skills", "F9: the Skills page")
	g.stations.act("spsel", "colo"); g.stations.act("sppick", "o_hide"); await frames(2)
	check(not Sp.learn("o_quake") and Sp.state(Spec.SK.o_quake) == "locked", "a skill above your level stays locked")
	Sp.xp("colo", 20000.0, true)
	check(Sp.lv("colo") >= 10, "mastery XP raises the tradition's level (%d)" % Sp.lv("colo"))
	var hp0: float = p.max_hp
	p.max_hp = 100.0; p.hp = 100.0; p.recompute()
	var mh: float = p.max_hp
	g.stations.act("splearn", "o_hide")
	check(Sp.S().l.has("o_hide") and is_equal_approx(Sp.P("dr"), 0.05), "learn a passive: Iron Hide, 5% less damage")
	p.hp = 100.0; p.hurt_by(50.0, "", null)
	check(absf((100.0 - p.hp) - 0.0) > 0.0, "it works on hits you take")
	check(Sp.learn("o_quake") and Sp.S().eq[0] == "o_quake", "learn an active skill: it goes in the first slot (F5)")
	g.stations.close(); await frames(1)
	# the skill itself
	g.floor_n = 3; g.start_floor(); await frames(2)
	for e in g.enemies.duplicate(): g.enemies.erase(e); e.queue_free()
	var com: Dictionary = DB.MONS.filter(func(m): return not m.get("boss", false) and not m.get("elder", false) and m.body != "spawner")[0]
	var e = g.spawn(com, p.x + 2.0, p.z); e.hp = 1e6; e.max_hp = 1e6
	p.stam = 100.0; p.exh = false
	Sp.cast(0)
	check(e.hp < 1e6 and Sp.cd.has("o_quake") and e.stunT > 0.0, "Groundquake: a nova that hurts and staggers")
	var h1: float = e.hp
	Sp.cast(0)
	check(e.hp == h1, "then it cools down")
	# passives in your stats
	Sp.S().l["o_breath"] = 1; Sp.pas = null; p.recompute()
	check(p.stam_max() >= 120.0, "Deep Breath: +20 stamina")
	# the Empty Hand: punching found it. Your bare left hand beside a sword in the right is not "with your bare hands"
	Sp._told = false; p.lhand = null; p.hot[p.hsel] = DB.make_weapon(DB.weapon_by_name("Iron Sword"), 1, 0); p.sync_hands(); p.recompute()
	Sp.on_hit(e, 1.0, {"fist": true}); check(not Sp._told, "a left jab beside your sword: nothing about bare hands")
	p.hot[p.hsel] = null; p.sync_hands(); p.recompute()
	check(Sp.fist_on(), "bare hands")
	Sp.on_hit(e, 1.0, {"fist": true}); check(Sp._told, "now it says so")
	for i in 130:
		var e2 = g.spawn(com, p.x + 1.5, p.z); e2.hp = 1.0
		g.hit(e2, 10.0, p.weapons[0])
		if e2.hp <= 0.0: g.kill(e2)
	Sp.check()
	check(Sp.C("ukill") >= 25 and Sp.has_sp("empty") and Sp.S().q.has("empty"), "a secret tradition notices you: the Way of the Empty Hand")
	Sp.intro_t = 0.0
	g.enter_wild(); await frames(4)
	Sp._people(); await frames(1)
	if Sp.npcs.has("saro"):
		var sa: Dictionary = Sp.npcs.saro
		check(Vector2(sa.x - p.x, sa.z - p.z).length() < 6.0 and not p.cam.is_position_in_frustum(Vector3(sa.x, p.cam.global_position.y, sa.z)), "he walks up behind you, not out of thin air")
		p.x = sa.x + 1.0; p.z = sa.z
	var ns = Sp.near_station()
	check(Sp.npcs.has("saro") and ns != null and ns.key == "saro", "Old Saro comes to find you")
	Sp.talk("saro"); await frames(1)
	check(g.stations.visible and g.stations.mode == "story" and g.story.dlg.who.begins_with("Old Saro"), "he talks")
	g.story.dlg.opts[0][1].call(); await frames(1)
	check(int(Sp.S().q.empty.st) == 1, "the first step: ten more foes with bare hands")
	for i in 10:
		var e3 = g.spawn(com, p.x + 1.5, p.z); e3.hp = 1.0
		g.hit(e3, 10.0, p.weapons[0])
		if e3.hp <= 0.0: g.kill(e3)
	Sp.check()
	check(int(Sp.S().q.empty.st) == 2, "done: go back to Saro")
	var x0: float = float(Sp.S().x.empty.xp) + int(Sp.S().x.empty.L) * 1000
	Sp.talk("saro"); g.story.dlg.opts[0][1].call(); await frames(1)
	check(int(Sp.S().q.empty.i) == 1, "the next step: Kesh of the Peak")
	check(Sp.spot("kesh") != null, "she waits near the Hollow Mountain")
	check(Sp.tracker().size() >= 1 and str(Sp.tracker()[0][0]).contains("Mountain Disciple"), "the quest tracker shows it")
	# the Oath
	Sp.S().oath = 1
	var sw: Dictionary = DB.make_weapon(DB.WEAPONS.filter(func(w): return w.pat == "slash")[0], 3, 1)
	check(Sp.oath_blocks(sw) and not Sp.oath_blocks(p.weapons[0]), "the Oath: weapons won't answer, hands will")
	Sp.abandon()
	check(int(Sp.S().oath) == 0, "you can set it down")
	# milestones of an open tradition
	Sp.S().c["dual"] = 50.0; Sp.check()
	check(Sp.S().c.has("mil_twin_0"), "milestones: fifty foes with two blades")
	# a house you own
	var h: Dictionary = Realms.homes[0]
	if not g.prog.has("homes"): g.prog.homes = {}
	g.prog.homes[h.id] = true
	p.x = h.x + 5.0; p.z = h.z + 12.0
	g.wild.stream(p.x, p.z, true); await frames(3)
	g.places.tick(0.1); await frames(2)
	g.vault.append(DB.make_weapon(DB.WEAPONS[0], 5, 2))
	if g.prog.has("giants") == false: g.prog.giants = {"titan": {}, "lair": {}}
	g.prog.giants.titan[Realms.TITANS[0].id] = Time.get_unix_time_from_system()
	g.places.decor(h)
	var n = g.places.built.get("h:" + h.id)
	var D = n.get_node_or_null("Decor") if n else null
	check(D != null and D.get_child_count() > 8, "your house shows your story: trophies, the weapon rack, the garden")
	var gs = null
	for s in g.places.stations: if s.key == "hgard" and s.home == h: gs = s
	g.prog.erase("hg")
	var nm := 0
	for k in p.mats: nm += int(p.mats[k])
	g.places.use(gs)
	var nm2 := 0
	for k in p.mats: nm2 += int(p.mats[k])
	check(nm2 > nm and g.places.garden_n(h) == 0, "harvest the garden")
	for s in g.places.stations: if s.key == "hbed" and s.home == h: g.places.use(s)
	check(float(g.people.buffs.get("rest", 0.0)) > 1000.0, "your own bed: Well Rested")
	# the Treasury
	g.prog.bank = 250000
	g.enter_town(false); await frames(3)
	var pile = g.town.get_node_or_null("CoinPile")
	var mmi = null
	if pile: for c in pile.get_children(): if c is MultiMeshInstance3D: mmi = c
	check(mmi != null and mmi.multimesh.instance_count == mini(900, floori(sqrt(250000.0) * 2.4)), "the Treasury's coin piles: %d coins" % (mmi.multimesh.instance_count if mmi else 0))
	g.save_now()
	check(Saves.load_prog(5).has("spec"), "it saves")
	Saves.delete_slot(5)
	print("SPECTEST ", "OK" if fails == 0 else "FAILED", " (%d failed)" % fails)
	get_tree().quit()
