extends Node
## The Chained King and the Crown Range, the gold mirage, Yusoshi's wishes in your own words, and the Eleventh
## Divinity: the marks, the Sanctum, the domains, the Gods, the Covenant, Harishmal, the Haven. Run: -- --kingtest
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
	var Kg: King = g.king
	p.hp = 1e9; p.max_hp = 1e9
	# the place
	var K: Dictionary = King.K
	check(not K.is_empty() and Wild.land_at(K.x, K.z) == "desert", "the Chained King sits in the Sunscorch Desert (%d, %d)" % [K.x, K.z])
	check(King.peaks.size() == 7 and King.peaks.filter(func(q): return q.hollow).size() == 1, "the Crown Range: seven mountains, one hollow")
	check(King.anch.size() == 6, "six chains, six pillars")
	var H := King.hollow()
	g.enter_wild(); await frames(3)
	p.x = K.x + 300.0; p.z = K.z
	for i in 3: Kg.tick(0.05)
	check(Kg.body != null and g.vast.far_need() > 1000.0, "he towers over the desert, seen from far off")
	check(not g.vast.lore_ok(g.vast.D.RLORE.filter(func(c): return c.id == "king2")[0]), "seen from afar, his chapter stays blank: you have not stood in his shadow yet")
	Kg.yell = 0.0; Kg.tick(0.05)
	check(Kg.vi == 1 and g.vast.lore_ok(g.vast.D.RLORE.filter(func(c): return c.id == "king4")[0]), "\"Kneel, servant. Your king is speaking.\"")
	check(g.vast.lore_ok(g.vast.D.RLORE.filter(func(c): return c.id == "king2")[0]), "and he called you servant: now the Chronicle opens his chapter (it said so before he ever spoke)")
	Kg.tick(0.05)
	check(Kg.near_n != null, "his chains and the pillars they hang from")
	# the hollow mountain's way in lies on the mountain's own face, and rocks stand where its solid ground begins
	var gash: MeshInstance3D = null; var shell: MeshInstance3D = null; var rocks := 0; var astray := 0
	for m: MeshInstance3D in Kg.near_n.find_children("*", "MeshInstance3D", true, false):
		if m.mesh is BoxMesh and (m.mesh as BoxMesh).size.y == 5.5: gash = m
		if m.mesh is CylinderMesh and (m.mesh as CylinderMesh).height == H.h: shell = m
	var tri := shell.mesh.generate_triangle_mesh(); var off := 0.0
	for c: Vector2 in [Vector2(-1.2, -2.0), Vector2(1.2, -2.0), Vector2(-1.2, 2.7), Vector2(1.2, 2.7)]:
		var a := gash.global_transform * Vector3(c.x, c.y, 5.0); var b := gash.global_transform * Vector3(c.x, c.y, 0.0)
		var hit: Dictionary = tri.intersect_ray(shell.global_transform.affine_inverse() * a, shell.global_basis.inverse() * (b - a).normalized())
		off = maxf(off, 99.0 if hit.is_empty() else (shell.global_transform * (hit.position as Vector3)).distance_to(b))
	check(off < 0.2, "the hollow mountain's way in lies on its face (%.2f m off at most)" % off)
	for mm: MultiMeshInstance3D in Kg.near_n.find_children("*", "MultiMeshInstance3D", true, false):
		if not mm.multimesh.mesh in [GateScape.land_mesh("stalagmite_a"), GateScape.land_mesh("stalagmite_b")]: continue
		rocks += mm.multimesh.instance_count
		for i in mm.multimesh.instance_count:
			var o := mm.multimesh.get_instance_transform(i).origin; astray += int(not g.wild.is_wall(o.x, o.z))
	check(rocks > 80 and astray == 0, "rocks line its tunnel and its chamber, none in your way (%d, %d astray)" % [rocks, astray])
	var gaps := 0; var flat := 0; var ends := 0
	for i in Kg.links.size() - 1:
		var q0 := Kg.links[i]; var q1 := Kg.links[i + 1]; var dd := q0.origin.distance_to(q1.origin)
		if dd > 20.0: ends += 1; continue   # on to the next chain
		gaps += int(dd > King.LINK + 0.01); flat += int(absf(q0.basis.y.dot(q1.basis.y)) > 0.3)
	check(Kg.links.size() > 100 and gaps == 0 and flat == 0 and ends == 5, "each link hangs in the last, a quarter turn on (%d links, %d chains)" % [Kg.links.size(), ends + 1])
	p.x = K.x + 210.0; p.z = K.z + 80.0   # open sand ahead: 20 m on you stood inside a crag, where now and then every heap fell in rock
	Kg.mirage()
	check(not Kg.mirs.is_empty(), "gold glitters on the sand")
	var m0: Dictionary = Kg.mirs[0]
	p.x = m0.x; p.z = m0.z; Kg._mir_tick(0.05)
	check(Kg.mirs.is_empty(), "and it was never there")
	# the hollow mountain
	check(not g.wild.is_wall(H.x + 0.5, H.z + 0.5) and g.wild.is_wall(H.x + 0.5 + sin(H.ea + PI) * (H.r - 4.0), H.z + 0.5 + cos(H.ea + PI) * (H.r - 4.0)), "the hollow mountain: rock all round, a chamber in the middle")
	p.x = H.x + 0.5; p.z = H.z + 1.5
	Kg.tick(0.05)
	check(Kg.fog_cap() > 0.0, "it is dark inside")
	check(Kg.lamp_near() != null, "a lamp on a stone pedestal")
	g._interact_rest(); await frames(2)
	check(g.stations.visible and g.stations.mode == "lamp" and Kg.input.visible, "rub it: Yusoshi comes out, and you can type")
	check(g.vast.lore_ok(g.vast.D.RLORE.filter(func(c): return c.id == "yusoshi")[0]) and g.vast.lore_ok(g.vast.D.RLORE.filter(func(c): return c.id == "king3")[0]), "two more chapters")
	var W: Dictionary = Kg.wst()
	check(int(W.ch) == 3, "three wishes")
	# wishes, in your own words
	Kg.send("I wish for unlimited gold and to live forever")
	check(Kg.prop != null and Kg.prop.refused and Kg.prop.opts.size() == 1, "\"unlimited gold\": no, but a fair purse")
	Kg.send("can I have more wishes")
	check(Kg.prop == null, "wishing for wishes: no")
	Kg.send("make Rosa fall in love with me")
	check(Kg.prop == null and Kg.log.back()[1].contains("heart"), "another person's heart: no")
	Kg.send("a simple sword please")
	check(Kg.prop != null and Kg.prop.cat == "weapon" and Kg.prop.opts[0].acts[0].a == "item", "\"a simple sword\": a weapon")
	var pk0: int = g.pickups.size()
	Kg.confirm(0)
	check(g.pickups.size() == pk0 + 1 and int(W.ch) == 2, "granted: it lies at your feet, two wishes left")
	Kg.send("i'm hungry, could I get a pie")
	Kg.confirm(0)
	check(int(W.ch) == 2 and W.once.has("pie"), "a pie is on the house")
	var c0: int = p.coins
	Kg.send("some coins")
	Kg.confirm(0)
	check(p.coins > c0 and int(W.ch) == 1, "a few coins (%d)" % (p.coins - c0))
	Kg.send("I want a legendary blade worthy of a god")
	check(Kg.prop != null and Kg.prop.opts[0].has("task"), "a legendary blade costs a task")
	Kg.confirm(0)
	check(W.task != null and int(W.ch) == 0, "a bargain struck")
	Kg.task_claim()
	check(W.task != null and Kg.log.back()[1].begins_with("Not yet"), "not done yet")
	Kg.send("let the king rest")
	Kg.confirm(0)
	check(int(W.ch) == 0 and Kg.log.back()[1].contains("lamp is cold"), "no wishes left")
	g.sky.dayn += 3; Kg.regen()
	check(int(W.ch) == 1, "one comes back after three days")
	Kg.send("let the king rest, let him sleep")
	Kg.confirm(0)
	check(W.once.has("king") and int(W.kind) == 1, "one night of sleep for the Chained King (a wish for someone else)")
	Kg.send("asdf qwer zxcv")
	check(Kg.prop == null and Kg.log.back()[1].length() > 20, "words with no wish in them: he asks again")
	check((g.prog.get("rwish", {}) as Dictionary).get("used", []).size() >= 3, "the God Dragons' \"wish\" task can see a spent wish")
	g.stations.close(); await frames(1)
	check(not Kg.input.visible, "the text box goes away")
	# ---------------- the Eleventh Divinity
	var V: Divinity = g.div
	g.enter_town(false); await frames(2)
	var ms = g.town.stations.filter(func(s): return s.key == "dv:marks")
	check(ms.size() == 1, "the eleven marks, by Lefisha's shrine")
	check(not g.dun.is_wall(ms[0].x, ms[0].z), "you can reach them")
	g._station_go(ms[0])
	check(int(V.S().rem) == 0, "not ready to understand them yet")
	Skills.sk(g).L = 20
	g._station_go(ms[0]); await frames(2)
	check(int(V.S().rem) == 1 and g.in_cave and g.cave.realm == "dv_sanctum", "the Divine Remnant: stairs go down to the Sanctum of Eleven")
	check(g.structs.inside.any(func(o): return o.key == "dvaltar") and not g.structs.inside.any(func(o): return o.key == "deeper") and g.enemies.is_empty(), "eleven statues and an altar, and nothing to fight")
	var al = g.structs.inside.filter(func(o): return o.key == "dvaltar")[0]
	g.structs.use(al); await frames(1)
	check(g.stations.mode == "dvaltar", "the altar's page")
	g.stations.act("dvgo", "lefisha"); await frames(2)
	check(g.cave.realm == "dv_lefisha" and g.enemies.size() > 5 and g.enemies.any(func(e): return e.m.name.contains("Bloom Warden") or e.m.name.contains("Thorn Husk") or e.m.name.contains("Petal Wisp")), "the Garden Beyond Time, and the Gardener's own foes")
	var ws = g.structs.inside.filter(func(o): return o.key == "dvward")
	check(ws.size() == 1, "a ward stone")
	g.structs.use(g.structs.inside.filter(func(o): return o.key == "deeper")[0])
	check(int(g.cave.depth) == 0, "the ward bars the stairs")
	g.structs.use(ws[0])
	g.structs.use(g.structs.inside.filter(func(o): return o.key == "deeper")[0])
	check(int(g.cave.depth) == 1, "touch it, and the way is open")
	g.structs.use(g.structs.inside.filter(func(o): return o.key == "dvward")[0])
	g.structs.use(g.structs.inside.filter(func(o): return o.key == "deeper")[0])
	check(int(g.cave.depth) == 2 and not V.boss.is_empty() and V.boss.e.m.name == "The Gardener Who Stayed", "The Gardener Who Stayed guards her prison")
	var be = V.boss.e; be.hp = 0.0; g.kill(be)
	var pr = g.structs.inside.filter(func(o): return o.key == "dvprison")
	check(pr.size() == 1 and int(V.S().shards) >= 5, "the guardian falls: the prison cracks, and divine shards")
	var hp0: float = p.max_hp
	g.structs.use(pr[0])
	check(V.S().free.has("lefisha") and V.S().ess.has("lefisha"), "Lefisha is free: the First Light's essence")
	for k in ["vaelthor", "nymara", "othryx", "aurelith", "dravok", "sylvaris", "gorath"]: V.free_god(k)
	check(V.free_n() == 8 and V.free_god("elyndra") == "full", "eight free; the other two seals wait for the Haven")
	check(V.goal().contains("Last Horizon"), "next: the Last Horizon")
	p.recompute()
	check(p.st.dmg > 0.05 and p.st.luck >= 0.0, "the freed Gods' boons (damage %.2f)" % p.st.dmg)
	V.enter("horizon"); await frames(2)
	check(g.structs.inside.any(func(o): return o.key == "dvmem"), "a frozen memory at the Last Horizon")
	g.structs.use(g.structs.inside.filter(func(o): return o.key == "dvmem")[0])
	g.structs.use(g.structs.inside.filter(func(o): return o.key == "deeper")[0])
	g.structs.use(g.structs.inside.filter(func(o): return o.key == "dvmem")[0])
	check(int(V.S().hor) == 1, "the last memory")
	g.structs.use(g.structs.inside.filter(func(o): return o.key == "deeper")[0])
	check(not V.boss.is_empty() and V.boss.e.m.name == "The Guardian of the Last Horizon", "the Guardian of the Last Horizon")
	be = V.boss.e; be.hp = 0.0; g.kill(be)
	check(int(V.S().guard) == 1, "defeated")
	V.enter_root(); g.cave.depth = 2; g.structs._realm_floor(); await frames(1)
	var hh = g.structs.inside.filter(func(o): return o.key == "dvheart")
	check(hh.size() == 1, "the Origin Heart beats in the Worldroot's third depth")
	g.structs.use(hh[0])
	check(int(V.S().heart) == 1 and V.covenant_ready(), "the Covenant is ready")
	V.enter("sanctum"); await frames(2)
	check(V.ritual() and not V.rit.is_empty(), "the Divine Covenant begins")
	for w in 4:
		if V.rit.is_empty(): break
		V.rit.t = 0.0; V._rit_tick(0.1)
		for e in g.enemies.duplicate():
			if e.has_meta("dvRit"): e.hp = 0.0; g.kill(e)
	check(int(V.S().risen) == 1 and V.rit.is_empty(), "three waves held: Harishmal opens his eyes")
	check(g.vast.lore_ok(g.vast.D.RLORE.filter(func(c): return c.id == "dv_return")[0]), "The Forsaken Return")
	g.structs.back(); await frames(2)
	check(g.in_town and absf(p.x - ms[0].x) < 3.0, "up the stairs into the chapel yard")
	g.enter_wild(); await frames(2)
	V.tick(0.1)
	check(V.comp != null, "Harishmal walks with you")
	V.S().mode = "aggressive"
	var foe = g.spawn(DB.MONS[0], p.x + 3.0, p.z); foe.aggro = true; var fh: float = foe.hp
	V.ccd = {}; V.tick(0.1)
	check(foe.hp < fh, "Divine Judgment")
	# the Haven
	V.S().shards = 500; p.coins = 200000
	V.tab = "haven"; g.stations.open("dvaltar"); await frames(1)
	for i in 8: g.stations.act("dvup", null)
	check(int(V.S().hav) == 9, "the Haven, nine levels built")
	g.stations.act("dvup", null)
	check(int(V.S().hav) == 9, "the Throne of Eleven waits for the Null King")
	check(V.free_god("elyndra") == "ok" and V.free_n() == 9, "the Ancient God Chambers: another God freed")
	g.stations.act("dvmant", "harish")
	p.recompute()
	check(V.dr() >= 0.08, "the mantle of Harishmal's Legacy")
	g.stations.act("dvcn", "free:yes")
	check(V.S().cn.get("free", "") == "yes", "the Council abides by your choice")
	for tb in ["statues", "cov", "haven", "harish", "council"]:
		V.tab = tb; await frames(1)
	g.stations.close()
	V.S().nullk = 1; V.S().hav = 9; g.stations.open("dvaltar"); g.stations.act("dvup", null)
	V.final("ask")
	check(V.S().get("end", "") == "ask" and "The Twelfth" in g.prog.get("titles", []), "the Final Covenant: you are remembered as the Twelfth")
	g.stations.close()
	g.save_now()
	var prg := Saves.load_prog(5)
	check(prg.get("dv", {}).get("risen", 0) == 1 and prg.get("rwish", {}).get("once", {}).has("king"), "it all saves")
	g.prog.erase("dv"); g.prog.erase("rwish")
	check(V.free_n() == 0 and int(Kg.wst().ch) == 3, "an old save without them still loads")
	Saves.delete_slot(5)
	print("KINGTEST ", "OK" if fails == 0 else "FAILED", " (%d failed)" % fails)
	get_tree().quit()
