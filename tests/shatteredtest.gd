extends Node
## the Yornlands themselves: chasms and bridges, ladders and the chasm floor, the plateaus of the strongholds, the beasts that
## climb out and march on them, Leviathans, and saving down below. The war, its people and its cocoons: --yornlandstest and
## the other yorn tests. Run: -- --shatteredtest
var g
var fails := 0

func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok: fails += 1

## the raid passes right beside you: under load one long frame of a dozen beasts can kill a fresh level 1 body, and dying
## sends you to town. The test is about the land, so you can't fall while it runs. It runs before the game each frame.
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
	check(Realms.camps.size() == 10 and Realms.camps.all(func(c): return Wild.land_at(c.x, c.z) == "shattered"), "ten strongholds in the Yornlands")
	g.enter_wild()
	var C: Dictionary = Realms.camps[1]   # Cinderwatch, an outpost (0 is a capital)
	check(W.tile(C.x, C.z) == Wild.T_PLAZA and range(18, 23).any(func(dx): return W.tile(C.x + dx, C.z + 5) == Wild.T_WALL) and not W.is_wall(C.x + 21, C.z), "an outpost: a plateau with a palisade and a gate")
	var bridges := 0
	for u in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		if W.tile(C.x + u.x * 30, C.z + u.y * 30) == Wild.T_BRIDGE or W.tile(C.x + u.x * 27, C.z + u.y * 27) == Wild.T_BRIDGE: bridges += 1
	check(bridges >= 1, "bridges lead out of it (%d)" % bridges)
	# go there
	p.x = C.x + 0.5; p.z = C.z + 12.5
	for i in 30: await get_tree().process_frame
	check(g.yorn.holds.built.has(C.id), "it stands")
	var PV: Rect2 = Shattered.plans["c:" + str(C.id)].rect
	var mate := {"x": PV.position.x - 1.5, "z": PV.get_center().y}
	for i in 80: g.yorn.troops._step(mate, Vector2(0.05, 0.0))
	check(mate.x < PV.position.x - 0.2 and mate.x > PV.position.x - 0.6, "a soldier stops a body's width off the great tent's cloth (%.2f m)" % (PV.position.x - mate.x))
	# what the ten remember of your talks lies in older saves under the titles they had then
	check(Realms.camps.map(func(c): return Shattered.talk_key(c)) == ["n:Highprince Aldren Vos", "n:Highprince Corvane Thal", "n:Highprince Merrick Dane", "n:Highprince Sorell Gath", "n:Highprince Vashen Kord", "n:Highprince Torvald Reyne",
		"n:Highprincess Isra Calloway", "n:Highprince Brannoc Hale", "n:Highprincess Lysa Venn", "n:Highprince Garrick Moor"], "the ten keep the keys older saves know them by")
	check(Realms.camps.all(func(c): return g.people.name_of(Shattered.talk_key(c)) == c.name) and Realms.camps[0].name == "Warlord Aldren Vos", "and go by today's names on the People page")
	# the land's own beasts climb out of the chasms and march on it
	for e in g.enemies.duplicate(): g.enemies.erase(e); e.queue_free()
	p.x = C.x + 0.5; p.z = C.z + 12.5
	var k := SH.raid(C.x + 0.5, C.z + 0.5, 10, 60)
	var RB: Array = g.enemies.filter(func(e): return e.has_meta("goals"))
	check(k >= 5 and RB.size() == k, "beasts climb out of the chasms (%d)" % k)
	check(RB.all(func(e): return not e.has_meta("void") and e.m.body in YornHolds.N().raid_bodies), "native ones, that belong to nobody (%s)" % [RB.map(func(e): return e.m.body)])
	check(RB.all(func(e): return Vector2(e.x, e.z).distance_to(Vector2(p.x, p.z)) >= g.far_off() - 1.0 or not g.in_view(e.x, e.z)), "none of them appears before your eyes")
	check(RB.all(func(e): return (e.get_meta("goals") as Array).size() == 2 and e.get_meta("goals")[1] == Vector2(C.x + 0.5, C.z + 0.5) and e.get_meta("goals")[0] in YornHolds.gates(C.id)), "each makes for the nearest gate, then for the middle")
	# and they march on it, whether you stand in it or watch from far off
	var mid := Vector2(C.x + 0.5, C.z + 0.5)
	for from in [0.0, 45.0]:
		if from > 0.0:
			for e in g.enemies.duplicate(): g.enemies.erase(e); e.queue_free()
			var off = SH.spot(C.x, C.z, from - 5.0, from + 1.0); p.x = off.x; p.z = off.y
			SH.raid(mid.x, mid.y, 10, 60); RB = g.enemies.filter(func(e): return e.has_meta("goals"))
		var far0 := {}
		for e in RB: far0[e] = Vector2(e.x, e.z).distance_to(mid)
		var t0: float = g.time
		while g.time - t0 < 5.0: await get_tree().process_frame
		var nearer: int = RB.filter(func(e): return not is_instance_valid(e) or Vector2(e.x, e.z).distance_to(mid) < far0[e] - 1.0 or g.yorn.troops.at_war(e)).size()
		check(RB.size() >= 5 and nearer * 10 >= RB.size() * 7, "and they march on it%s (%d of %d nearer after 5 s, or at blows with its men)" % ["" if from == 0.0 else ", you being %.0f m off" % Vector2(p.x, p.z).distance_to(mid), nearer, RB.size()])
	for e in g.enemies.duplicate(): g.enemies.erase(e); e.queue_free()
	p.x = C.x + 0.5; p.z = C.z + 12.5; p.recompute(); p.hp = p.max_hp
	check(not g.over and Wild.land_at(p.x, p.z) == "shattered", "you are still in the Yornlands")
	# from outside a stronghold they come for you
	SH.raid(p.x + 60.0, p.z, 3, 60)
	check(g.enemies.filter(func(e): return e.has_meta("goals")).all(func(e): return (e.get_meta("goals") as Array).size() == 1), "out on the open plateau they have only you in mind")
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
	print("SHATTEREDTEST ", "OK" if fails == 0 else "FAILED", " (%d failed)" % fails)
	get_tree().quit()
