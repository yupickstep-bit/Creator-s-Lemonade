extends Node
## caves you walk into, ruins with chests and guardians, and houses you can claim. Run: -- --cavetest
var g
var fails := 0

func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok: fails += 1

func _ready() -> void:
	g = get_parent()
	await get_tree().process_frame
	Saves.delete_slot(5)
	g.new_game(5)
	var p = g.player; var W: Wild = g.wild; var PL: Places = g.places
	check(Realms.caves.size() == 140 and Realms.ruins.size() == 84 and Realms.homes.size() == 18, "140 caves, 84 ruins, 18 houses")
	check(Realms.caves.all(func(c): return Wild.land_at(c.x, c.z) == c.bk), "each cave in its land")
	g.enter_wild()
	p.max_hp = 1e7; p.hp = p.max_hp
	# a cave
	var c: Dictionary = Realms.caves.filter(func(q): return q.bk == "plains")[0]
	check(W.is_wall(c.x - 4, c.z) and not W.is_wall(c.x + 0.5, c.z + 3.5), "a rocky mound with an open tunnel")
	p.x = c.x + 0.5; p.z = c.z + 9.0
	for i in 20: await get_tree().process_frame
	check(PL.built.has("c:" + c.id), "the cave mouth is built")
	# a cart that rolls past the tunnel's mouth takes you on (a ride down the Old Line ended in a cave)
	g.transport.start_ride({"kind": "cart", "pts": [{"x": p.x, "z": p.z}, {"x": p.x, "z": c.z - 14.0}], "v": 18.0, "hop": true, "name": "test"})
	var tr := Time.get_ticks_msec(); var swallowed := false
	while g.transport.busy() and Time.get_ticks_msec() - tr < 20000:
		await get_tree().process_frame
		swallowed = swallowed or g.in_cave
	check(not swallowed and g.in_wild and not g.transport.busy() and Vector2(p.x - c.x - 0.5, p.z - c.z + 14.0).length() < 8.0, "a cart that rolls past a cave's mouth takes you on, not inside")
	p.z = c.z - 1.0
	for i in 3: await get_tree().process_frame
	check(g.in_cave and not g.in_wild and g.cave.id == c.id, "walking in takes you inside")
	check(g.enemies.size() >= 10 and g.enemies.all(func(e): return e.m.body in Wild.WBIO.plains.bodies), "the land's monsters live in it (%d)" % g.enemies.size())
	check(g.pickups.filter(func(q): return q.kind == "chest").size() == 2, "two chests")
	check(g.floor_n == g.cave.lv, "at the land's level (%d)" % g.floor_n)
	g.save_now()
	check(Saves.load_run(5).get("wild", false), "a save in a cave puts you at its mouth")
	var t0 := Time.get_ticks_msec()
	var ready := func() -> int: return W.done_q.filter(func(r: Array) -> bool: return r[3] == W.epoch).size()   # (a piece begun before you went in doesn't count)
	while ready.call() < 49 and Time.get_ticks_msec() - t0 < 60000: await get_tree().process_frame
	check(ready.call() >= 49, "the land outside is made ready while you are inside (%d pieces)" % ready.call())
	p.x = g.dun.stairs.cx + 0.5; p.z = g.dun.stairs.cz + 0.5
	for i in 3: await get_tree().process_frame
	check(g.in_wild and not g.in_cave and Vector2(p.x - c.x, p.z - c.z).length() < 10.0, "the way out leads back to the cave mouth")
	check(Vector2(p.x - c.x - 0.5, p.z - c.z - 7.5).length() < 1.0 and W.built.size() >= 49, "and it stands there at once (%d pieces)" % W.built.size())
	# a ruin
	var r: Dictionary = Realms.ruins.filter(func(q): return q.bk == "plains")[0]
	check(W.tile(r.x, r.z) == Wild.T_PLAZA, "a ruin's stone floor")
	p.x = r.x + 0.5; p.z = r.z + 30.0
	for i in 5: await get_tree().process_frame
	check(g.pickups.any(func(q): return q.get("ruin", "") == r.id), "its chest waits")
	var gd: Array = g.enemies.filter(func(e): return e.get_meta("ruin", "") == r.id)
	check(gd.size() >= 2, "guarded (%d)" % gd.size())
	p.x = r.x + 0.5; p.z = r.z + 1.2
	for i in 3: await get_tree().process_frame
	g.interact()
	check(not g.pickups.any(func(q): return q.get("ruin", "") == r.id and q.kind == "chest") and g.prog.get("ruins", {}).has(r.id), "opened, and remembered")
	p.x = r.x + 0.5; p.z = r.z + 120.0
	for i in 3: await get_tree().process_frame
	p.x = r.x + 0.5; p.z = r.z + 30.0
	for i in 3: await get_tree().process_frame
	check(not g.pickups.any(func(q): return q.get("ruin", "") == r.id and q.kind == "chest"), "it stays empty for a while")
	# a house
	var h: Dictionary = Realms.homes.filter(func(q): return q.bk == "plains")[0]
	check(W.is_wall(h.x + 0.85, h.z + 0.85) and not W.is_wall(h.x + 4.5, h.z + 9.5) and not W.is_wall(h.x + 5.5, h.z + 5.5), "a house with a door")
	p.x = h.x + 5.0; p.z = h.z + 10.8
	for i in 5: await get_tree().process_frame
	check(PL.near_station() != null and PL.near_station().key == "hclaim", "you can claim it")
	g.interact()
	check(PL.home_owned(h.id), "claimed %s" % h.name)
	p.x = h.x + 5.0; p.z = h.z + 2.5
	g.interact()
	check(g.inv.visible and g.inv_vault, "its chest opens your Vault")
	g.inv.close()
	p.x = h.x + 2.2; p.z = h.z + 3.4; p.hp = 10.0; g.sky.tod = 0.6
	g.interact()
	check(p.hp == p.max_hp and g.sky.tod < 0.05, "sleeping heals you and brings the morning")
	g.save_now()
	check(Saves.load_prog(5).get("homes", {}).has(h.id), "the house is yours in the save")
	print("CAVETEST ", "OK" if fails == 0 else "FAILED", " (%d failed)" % fails)
	get_tree().quit()
