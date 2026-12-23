extends Node
## the Yornlands: chasms and bridges, ladders and the chasm floor, warcamps, warlords and their soldiers,
## Chasmborn raids, cocoons, Leviathans and saving down below. Run: -- --shatteredtest
var g
var fails := 0

func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok: fails += 1

## the raid fights right beside you: under load one long frame of a dozen Chasmborn can kill a fresh level 1
## body, and dying sends you to town (the flake: no plateau to raise a cocoon on). The test is about the camp, so you
## can't fall while it runs. It runs before the game each frame.
var shield := false
func _process(_dt: float) -> void:
	if shield and g != null and g.player != null: g.player.max_hp = 1e9; g.player.hp = 1e9

func _ready() -> void:
	g = get_parent()
	process_priority = -100
	await get_tree().process_frame
	Saves.delete_slot(5)
	g.new_game(5)
	seed(4711)   # the same raids, spots and dice every run
	shield = true
	var p = g.player; var W: Wild = g.wild; var SH: Shattered = g.shattered
	# the noise: plateaus, chasms and bridges
	var n := [0, 0, 0]
	for j in 120:
		for i in 120: n[Wild.sp_f(1200 + i, 1200 + j)] += 1
	check(n[0] > n[1] and n[1] > 0 and n[2] > 0, "plateaus %d, chasm %d, bridge %d blocks" % n)
	check(Realms.camps.size() == 10 and Realms.camps.all(func(c): return Wild.land_at(c.x, c.z) == "shattered"), "ten warcamps in the Yornlands")
	g.enter_wild()
	var C: Dictionary = Realms.camps[0]
	check(W.tile(C.x, C.z) == Wild.T_PLAZA and range(18, 23).any(func(dx): return W.tile(C.x + dx, C.z + 5) == Wild.T_WALL) and not W.is_wall(C.x + 21, C.z), "a camp: a plateau with a palisade and a gate")
	var bridges := 0
	for u in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		if W.tile(C.x + u.x * 30, C.z + u.y * 30) == Wild.T_BRIDGE or W.tile(C.x + u.x * 27, C.z + u.y * 27) == Wild.T_BRIDGE: bridges += 1
	check(bridges >= 1, "bridges lead out of the camp (%d)" % bridges)
	# go there
	p.x = C.x + 0.5; p.z = C.z + 12.5
	for i in 30: await get_tree().process_frame
	check(SH.built.has(C.id) and SH.stations.size() >= 1, "the camp is built with its warlord")
	check(SH.allies.filter(func(a): return a.camp == C.id).size() >= 5, "soldiers guard it (%d)" % SH.allies.size())
	var PV: Rect2 = Shattered.plans["c:" + str(C.id)].rect
	var mate := {"x": PV.position.x - 1.5, "z": PV.get_center().y}
	for i in 80: SH._step(mate, Vector2(0.05, 0.0))
	check(mate.x < PV.position.x - 0.2 and mate.x > PV.position.x - 0.6, "a soldier stops a body's width off the great tent's cloth (%.2f m)" % (PV.position.x - mate.x))
	var ps = SH.stations[0]
	p.x = ps.x; p.z = ps.z + 0.5
	g.msgs.clear()   # the list holds only the last few lines, so count from empty
	var nm := 0
	g.interact()
	check(g.msgs.size() > nm and g.msgs[-1].t.begins_with(C.name), "the warlord speaks: %s" % g.msgs[-1].t.substr(0, 60))
	# what they remember of your talks lies in older saves under the title they had then
	check(Realms.camps.map(func(c): return Shattered.talk_key(c)) == ["n:Highprince Aldren Vos", "n:Highprince Corvane Thal", "n:Highprince Merrick Dane", "n:Highprince Sorell Gath", "n:Highprince Vashen Kord", "n:Highprince Torvald Reyne",
		"n:Highprincess Isra Calloway", "n:Highprince Brannoc Hale", "n:Highprincess Lysa Venn", "n:Highprince Garrick Moor"], "the ten keep the keys older saves know them by")
	var tk: Dictionary = g.talk_target()
	check(tk.key == Shattered.talk_key(C) and tk.name == "Warlord Aldren Vos" and g.people.name_of(tk.key) == tk.name, "and go by today's name when you talk and on the People page")
	# a raid on the camp; the soldiers fight
	p.x = C.x + 0.5; p.z = C.z + 12.5
	var k := SH.raid(C.x + 0.5, C.z + 0.5, 10, 60)
	check(k >= 5, "the Chasmborn raid the camp (%d)" % k)
	var vb: Array = g.enemies.filter(func(e): return e.has_meta("void"))
	check(vb.all(func(e): return e.m.el == "void" and e.m.name.begins_with("Chasmborn ")), "they are Chasmborn")
	# they have the health of a real fight once their attacks have been looked up (Strikes.ask, each half second)
	for i in 300:
		if vb.all(func(e): return not is_instance_valid(e) or e.pz_max > 0.0): break
		await get_tree().process_frame
	var hp0 := 0.0
	for e in vb:
		if is_instance_valid(e): hp0 += e.hp
	p.max_hp = 1e9
	for i in 900:
		p.hp = p.max_hp
		await get_tree().process_frame
	var hp1 := 0.0
	for e in vb:
		if is_instance_valid(e): hp1 += max(0.0, e.hp)
	check(hp1 < hp0, "the soldiers fight them (%.0f -> %.0f)" % [hp0, hp1])
	for e in g.enemies.duplicate(): g.enemies.erase(e); e.queue_free()
	p.recompute(); p.hp = p.max_hp
	check(not g.over and Wild.land_at(p.x, p.z) == "shattered", "you held the line (still in the Yornlands)")
	# a cocoon
	SH.cocoons = []
	SH.cocoon_spawn()
	check(SH.cocoons.size() == 1 and SH.cocoons[0].inert, "a yornheart cocoon rises")
	if SH.cocoons.is_empty():   # say why, so a new flake can be told apart from the old one
		print("  no cocoon: in the wild %s, land '%s', hp %.0f, game over %s" % [g.in_wild, Wild.land_at(p.x, p.z), p.hp, g.over])
		print("SHATTEREDTEST FAILED (%d failed)" % fails); get_tree().quit(); return
	var co = SH.cocoons[0]
	p.mats = {}
	co.hp = 0.0
	for i in 3: await get_tree().process_frame
	check(p.mats.keys().any(func(id): return id.begins_with("shattered.gemheart")), "cracking it gives yornhearts")
	SH.cocoons = SH.cocoons.filter(func(e): return is_instance_valid(e) and e.hp > 0.0)
	var n0: int = SH.cocoons.size()
	for t in 6:
		SH.cocoon_spawn()
		if SH.cocoons.size() > n0: break
	check(SH.cocoons.size() > n0, "another cocoon rises")
	var co2 = SH.cocoons[-1]
	co2.set_meta("born", g.time - 300.0)
	for i in 30:   # no soldier may stand guard (they walk back on their own, so keep them away every frame)
		for a in SH.allies: a.x = 99999.0
		await get_tree().process_frame
		if not is_instance_valid(co2) or co2.has_meta("hatched"): break
	for i in 2: await get_tree().process_frame
	check(g.enemies.any(func(e): return e.has_meta("levi") or (e.has_meta("void") and e.m.name == "Chasmborn Lord")), "left alone, it hatches")
	for e in g.enemies.duplicate(): g.enemies.erase(e); e.queue_free()
	# a ladder down into a chasm
	var lad = null
	for j in range(-300, 300, 2):
		for i in range(-300, 300, 2):
			var x: int = C.x + i; var z: int = C.z + j
			W.get_data(x / 32, z / 32)
			if W.tile(x, z) == Wild.T_CHASM and W.ladder_at(x, z) != Vector2i.ZERO: lad = Vector2i(x, z); break
		if lad != null: break
	check(lad != null, "a ladder down into a chasm at %s" % lad)
	var d: Vector2i = W.ladder_at(lad.x, lad.y)
	p.x = lad.x + 0.5 + d.x; p.z = lad.y + 0.5 + d.y
	for i in 30: await get_tree().process_frame
	check(SH.near_ladder() != null and SH.near_ladder().down, "you can climb down")
	g.interact()
	check(Wild.deep and not W.is_wall(p.x, p.z) and W.height(p.x, p.z) < -5.0, "down in the chasm (ground at %.1f)" % W.height(p.x, p.z))
	check(W.is_wall(lad.x + d.x + 0.5, lad.y + d.y + 0.5), "the plateau is a wall from below")
	for i in 120: await get_tree().process_frame
	check(g.enemies.all(func(e): return e.has_meta("deep")), "only chasm creatures down here (%d)" % g.enemies.size())
	var lv = SH.levi_spawn(p.x + 3.0, p.z, 70)
	check(lv.m.name == "Chasm Leviathan", "a Chasm Leviathan")
	p.mats = {}
	lv.hp = 0.0
	for i in 3: await get_tree().process_frame
	check(p.mats.has("shattered.gemheart.3"), "its yornheart and carapace")
	# saving down here
	g.save_now()
	check(Saves.load_run(5).get("deep", false), "saved in the chasm")
	g.to_title()
	check(not Wild.deep, "the title puts the chasms away")
	g.continue_game(5)
	check(Wild.deep and g.in_wild and not W.is_wall(p.x, p.z), "and continue puts you back down there")
	# and back up
	for i in 5: await get_tree().process_frame
	p.x = lad.x + 0.5; p.z = lad.y + 0.5
	check(SH.near_ladder() != null and not SH.near_ladder().down, "the ladder leads up")
	g.interact()
	check(not Wild.deep and not W.is_wall(p.x, p.z), "back on the plateau")
	# the same face every time you come back (it was drawn by lot whenever a camp was built)
	var changed: Array = Realms.camps.filter(func(c):
		var seen := {}
		for i in 2:
			SH.unbuild(c.id); SH.build(c)
			seen[JSON.stringify(SH.stations.filter(func(s): return s.camp == c.id)[0].node.model.get_meta("look"))] = true
		SH.unbuild(c.id)
		return seen.size() > 1)
	check(changed.is_empty(), "each warlord has one face, however often you come back (%d of 10 changed)" % changed.size())
	print("SHATTEREDTEST ", "OK" if fails == 0 else "FAILED", " (%d failed)" % fails)
	get_tree().quit()
