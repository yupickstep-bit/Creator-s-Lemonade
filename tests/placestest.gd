extends Node
## Part 51: secret rooms in the places of the world, sky ring courses, and the houses of the other kingdoms.
## Run: -- --placestest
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
	p.hp = 1e9; p.max_hp = 1e9
	g.enter_wild(); await frames(3)
	# a secret room behind a cracked wall
	var found = null; var fl := -1
	for q in Structs.list:
		var TT: Dictionary = Structs.T.get(q.t, {})
		if not TT.has("in") or float(TT.get("secret", 0.0)) <= 0.0 or TT.has("locked") or TT.has("realm"): continue
		for f in int(q.get("nf", 1)):
			seed(int(q.seed) * 31 + f)
			# the same draw the floor makes: generate, then the chance
			if f == 0: found = q; fl = 0
		if found != null: break
	var tries := 0; var got := false
	while tries < 40 and not got:
		var q = Structs.list.filter(func(s): return Structs.T.get(s.t, {}).has("in") and float(Structs.T[s.t].get("secret", 0.0)) >= 0.5 and not Structs.T[s.t].has("locked") and not Structs.T[s.t].has("realm"))[tries]
		g.structs.enter(q.id, 0); await frames(2)
		if g.extras.secret != null: got = true; found = q
		else: g.structs.back(); await frames(2)
		tries += 1
	check(got, "a place of the world with a secret room (%d tried)" % tries)
	if got:
		var Q = g.extras.secret
		p.x = Q.cx + 0.5 + Q.nx * 0.6; p.z = Q.cz + 0.5 + Q.nz * 0.6
		g.extras.secret_tick()
		check(g.extras.near_crack, "a cracked wall")
		g.extras.break_crack()
		check(g.structs.dd()[found.id].has("sec0"), "break it: the place remembers")
		g.structs.back(); await frames(2)
		g.structs.enter(found.id, 0); await frames(2)
		check(g.extras.secret != null and g.extras.secret.open, "come back: the wall is still open, the treasure still taken")
		g.structs.back(); await frames(2)
	# a sky ring course
	var M = p.mv
	var site = null
	for sj in range(8, 22):
		for si in range(8, 22):
			var s0 = M.site_at("rings", si, sj)
			if s0 != null and site == null: site = s0
	check(site != null, "ring courses stand out in the world")
	p.x = site.x; p.z = site.z + 40.0
	g.wild.stream(p.x, p.z, true); await frames(3)
	M.sites_tick()
	var C = null
	for R in M.rings: if R.key == site.key: C = R
	check(C != null and C.rs.size() == 6, "six golden rings in the sky")
	# fly them on a winged mount
	var c: Dictionary = Mounts.roll("griffin")
	var winged := false
	if not c.is_empty():
		g.mounts.ride = {"c": c, "w": {}, "tame": false}; winged = true
	if winged:
		var coins0: int = p.coins
		for r in C.rs:
			p.x = r.x; p.z = r.z; p.jy = float(r.y) - Wild.gy(p.x, p.z) - 1.0
			M._ring_tick(C)
		check(p.coins >= coins0 + 900 and M.S().sec.has("sky"), "fly them all: coins and Skybound")
		g.mounts.ride = {}
	p.jy = 0.0
	# the houses of another kingdom
	var D: Array = g.world2.house_doors()
	check(D.size() >= 30, "%d doors in the other kingdoms" % D.size())
	var d: Dictionary = D.filter(func(x): return not x.keep)[0]
	p.x = d.x; p.z = d.z
	g.wild.stream(p.x, p.z, true); await frames(2)
	check(g.world2.near_house() != null, "walk up to a door")
	g.world2.enter_house(g.world2.near_house()); await frames(3)
	check(g.in_cave and g.cave.has("room") and g.world2.room_res.size() == 1, "go in: someone lives here")
	var r0: Dictionary = g.world2.room_res[0]
	p.x = r0.x + 1.0; p.z = r0.z
	check(g.world2.near_resident() != null, "and you can talk to them")
	g.world2.talk_resident(g.world2.near_resident())
	p.x = g.dun.stairs.cx + 0.5; p.z = g.dun.stairs.cz + 0.5
	await frames(4)
	check(g.in_wild and Vector2(p.x - d.x, p.z - d.z).length() < 4.0, "the door takes you back out")
	var kd: Dictionary = D.filter(func(x): return x.keep)[0]
	g.world2.enter_house(kd); await frames(3)
	check(g.world2.room_res[0].name.contains("steward"), "and the great hall of the keep")
	p.x = g.dun.stairs.cx + 0.5; p.z = g.dun.stairs.cz + 0.5
	await frames(4)
	Saves.delete_slot(5)
	print("PLACESTEST ", "OK" if fails == 0 else "FAILED", " (%d failed)" % fails)
	get_tree().quit()
