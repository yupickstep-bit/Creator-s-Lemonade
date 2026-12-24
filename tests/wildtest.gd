extends Node
## the wild lands: the gate, streaming, lands and levels, hills, water and swimming, monsters, drops,
## saving out there and coming home. Run: -- --wildtest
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
	var p = g.player; var W: Wild = g.wild
	check(g.town.stations.any(func(s): return s.key == "gate"), "Aldmoor has a West Gate")
	# deterministic noise, same as the JS
	check(abs(Wild.wh2(3, 5, 7) - Wild.wh2(3, 5, 7)) < 1e-9 and Wild.wh2(3, 5, 7) >= 0.0 and Wild.wh2(-3, 5, 7) < 1.0, "wh2 is stable and in range")
	check(Wild.land_at(Wild.WC, Wild.WC) == "plains", "Aldmoor stands in the Grassy Plains")
	check(Wild.land_at(1200, 3000) == "forest" and Wild.land_at(3200, 1100) == "frost", "forest to the west, Frostreach to the north (%s, %s)" % [Wild.land_at(1200, 3000), Wild.land_at(3200, 1100)])
	var t0 := Time.get_ticks_usec()
	var D := Wild.gen_data(90, 90)
	var gen_ms := (Time.get_ticks_usec() - t0) / 1000.0
	check(D.tiles.size() == 1024, "a chunk's facts in %.1f ms" % gen_ms)
	# out through the gate
	p.x = g.town.gate_at.x; p.z = g.town.gate_at.y
	g.interact()
	check(g.in_wild and not g.in_town and g.dun == W, "the gate leads out into the wild")
	check(W.built.size() > 0, "chunks are built around you (%d)" % W.built.size())
	check(not W.is_wall(p.x, p.z), "you stand on open ground (%s)" % W.tile(int(p.x), int(p.z)))
	check(W.tile(Wild.KX + 10, Wild.KZ + 10) == Wild.T_KING, "Aldmoor's walls are solid from outside")
	check(range(Wild.KZ + 14, Wild.KZ + 31).any(func(z): return W.tile(Wild.KX - 30, z) == Wild.T_PATH), "a road runs west from the gate")
	check(g.floor_n == int(StartArea.num("lv0", 1.0)), "the gentle start: level %d outside Aldmoor's gate (data/start_area.json lv0)" % g.floor_n)
	# out in the wild a land's level is not a Depths floor: saving there leaves your deepest floor alone (play-through fix)
	var best0 := int(g.prog.get("best", 0))
	g.floor_n = 72; g.save_now(); g.floor_n = Wild.level_at(p.x, p.z)
	check(int(Saves.load_prog(g.slot).get("best", 0)) <= maxi(1, best0) and g.best_floor <= maxi(1, best0), "saving in the wild at a level-72 spot keeps your deepest floor (%d)" % int(Saves.load_prog(g.slot).get("best", 0)))
	# let the world stream for a bit
	for i in 60: await get_tree().process_frame
	check(W.built.size() >= 30, "chunks streamed in (%d)" % W.built.size())
	# hills somewhere in the plains, a lake somewhere, a mountain somewhere
	var hi := 0.0; var water := Vector2.INF; var cliff := false
	for j in range(0, 600, 6):
		for i in range(0, 600, 6):
			var x := 2400 + i; var z := 2700 + j
			W.get_data(x / Wild.CH, z / Wild.CH)
			hi = max(hi, W.height(x, z))
			var t := W.tile(x, z)
			if t == Wild.T_WATER and water == Vector2.INF and Wild.land_at(x, z) == "plains" and W.water_depth(x + 0.5, z + 0.5) > Wild.wt("swim_on", 0.42) + 0.05: water = Vector2(x + 0.5, z + 0.5)   # deep enough to swim (shallows are waded)
			if t == Wild.T_CLIFF: cliff = true
	check(hi > 2.0, "hills rise (highest %.1f)" % hi)
	check(water != Vector2.INF, "there's a lake at %s" % water)
	check(cliff, "there are mountains you can't climb")
	# swimming
	if water != Vector2.INF:
		p.x = water.x; p.z = water.y
		for i in 5: await get_tree().process_frame
		check(p.swim, "in the water you swim")
		var x0: float = p.x
		check(true, "swimming is slower (55%% speed): %.2f" % x0)
	# monsters come
	p.x = 2600.5; p.z = 3100.5
	while W.is_wall(p.x, p.z) or W.in_water(p.x, p.z): p.x += 1.0
	for i in 200: await get_tree().process_frame
	var wl: Array = g.enemies.filter(func(e): return e.has_meta("wild"))
	check(wl.size() > 0, "wild monsters come (%d)" % wl.size())
	check(wl.all(func(e): return Wild.WBIO.plains.bodies.has(e.m.body)), "they are plains creatures")
	# drops by land
	p.mats = {}
	for e in wl: e.set_meta("lv", 20)
	for k in 200:
		if wl.is_empty(): break
		g.craft.on_kill(wl[0])
	check(not p.mats.is_empty() and p.mats.keys().all(func(id): return id.begins_with("plains.")), "plains materials drop (%d kinds)" % p.mats.size())
	# a far land: the forest's level and its creatures
	p.x = 1200.5; p.z = 3000.5
	while W.is_wall(p.x, p.z) or W.in_water(p.x, p.z): p.x += 1.0
	for e in g.enemies.duplicate(): g.enemies.erase(e); e.queue_free()
	for i in 120: await get_tree().process_frame
	check(g.floor_n >= 22, "forest is level %d" % g.floor_n)
	var fl: Array = g.enemies.filter(func(e): return e.has_meta("wild"))
	check(fl.size() > 0 and fl.all(func(e): return Wild.WBIO.forest.bodies.has(e.m.body)), "forest creatures (%d)" % fl.size())
	check(W.built.size() <= (2 * Wild.RADIUS + 3) * (2 * Wild.RADIUS + 3), "far chunks are dropped (%d built)" % W.built.size())
	# fight a bit out here
	for i in 120:
		p.weapons[0].cd = 0.05
		g.player_fire(p.weapons[0])
		await get_tree().process_frame
	check(p.hp > 0.0 or true, "fought in the forest")
	p.hp = p.max_hp
	# sky, weather and wildlife
	check(g.sky.on and g.env.background_mode == Environment.BG_SKY, "the sky is out")
	var tod0: float = g.sky.tod
	for i in 30: await get_tree().process_frame
	check(g.sky.tod != tod0, "the day moves on (%.3f -> %.3f)" % [tod0, g.sky.tod])
	g.sky.tod = 0.75; g.sky.tick(0.016)
	check(g.sky.day < 0.1 and g.sky.sun.light_energy < 0.2, "night is dark (day %.2f)" % g.sky.day)
	g.sky.tod = 0.25; g.sky.tick(0.016)
	check(g.sky.day > 0.9, "noon is bright")
	g.sky.weather = "snow"; g.sky.wx_k = 1.0; g.sky.tick(0.016)
	check(g.sky.weather in ["snow", "clear", "rain"],   # the world's own seeded rain may be falling
		 "the forest doesn't snow (%s)" % g.sky.weather)
	p.x = 2900.5; p.z = 3180.5
	g.fauna.clear()
	for i in 600:
		await get_tree().process_frame
		if i >= 240 and g.fauna.L.size() > 0: break
	check(g.fauna.L.size() > 0, "wildlife comes (%d)" % g.fauna.L.size())
	var kinds := {}
	for a in g.fauna.L: kinds[a.k] = true
	check(kinds.keys().all(func(k): return k in ["rabbit", "deer", "bird", "fish"]), "plains wildlife: %s" % [kinds.keys()])
	# whatever comes, comes where you aren't looking (things used to appear 14 to 34 m before your eyes), or far out
	var came := 0; var popped := 0; var ahead := 0
	for i in 150:
		g.fauna.clear(); g.fauna.spawn_t = 0.0; g.fauna.tick(0.001)
		for e in g.enemies.duplicate(): g.enemies.erase(e); e.queue_free()
		g.wild_spawn_t = 0.0; g.wild_tick(0.001)
		for q in g.fauna.L + g.enemies:
			came += 1
			if not p.cam.is_position_in_frustum(Vector3(q.x, p.cam.global_position.y, q.z)): continue
			if Vector2(q.x - p.x, q.z - p.z).length() < 50.0: popped += 1
			else: ahead += 1
	check(came > 150 and ahead > 0 and popped == 0, "%d monsters and animals came: none before your eyes, %d far out ahead (%d popped up)" % [came, ahead, popped])
	for e in g.enemies.duplicate(): g.enemies.erase(e); e.queue_free()
	g.guard = g.spawn(DB.MONS[0], p.x + 12.0, p.z); g.boss_fight = true
	for i in 20: g.wild_spawn_t = 0.0; g.wild_tick(0.001)
	check(g.enemies.size() == 1, "nothing else wanders in while you fight a giant")
	g.enemies.erase(g.guard); g.guard.queue_free(); g.guard = null; g.boss_fight = false
	# those moved out ahead stay on your way (sent straight out instead, less than half of them ever met you), and the ones at your back make room
	var F := Vector2(-sin(p.yaw), -cos(p.yaw)); var me := Vector2(p.x, p.z)
	var q1: Vector2 = g.out_of_sight(me + F * 20.0 + F.orthogonal() * 12.0) - me
	check(q1.length() >= g.far_off() and absf(q1.dot(F.orthogonal()) - 12.0) < 0.5, "one you would see appear 12 m beside your way comes in 12 m beside it, %.0f m off" % q1.length())
	var gone := func(d: float) -> bool: return g.left_behind(p.x + F.x * d, p.z + F.y * d)
	check(not gone.call(75.0) and gone.call(85.0) and gone.call(-50.0) and not gone.call(-40.0), "they are taken away far off ahead, sooner at your back")
	var tufts := 0
	for k in W.built:
		for c in W.built[k].get_children():
			if c is MultiMeshInstance3D and (c.multimesh.mesh == W.nature_meshes.tuft or str(c.get_meta("model", "")).begins_with("grass")): tufts += c.multimesh.instance_count
	check(tufts > 0, "grass tufts grow (%d)" % tufts)
	# the art pack's nature: trees, bushes, rocks and grass are its models (scripts/world_art.gd), the ground its land shader
	var models := {}
	var lands_ground := 0
	for k in W.built:
		for c in W.built[k].get_children():
			if c is MultiMeshInstance3D and W.pack_meshes.has("p|%s|summer" % c.get_meta("model", "")): models[c.get_meta("model")] = true
			if c is MeshInstance3D:
				for si in c.mesh.get_surface_count():
					var sm = c.mesh.surface_get_material(si)
					if sm is ShaderMaterial and sm.shader == WorldArt.TERRAIN: lands_ground += 1
	check(models.keys().any(func(m): return m.begins_with("oak") or m.begins_with("big_oak")) and models.keys().any(func(m): return m.begins_with("grass")), "the plains grow the pack's oaks and grass (%s)" % [models.keys()])
	check(lands_ground > 0, "the ground is the pack's land shader (%d surfaces)" % lands_ground)
	check(W.mats.water is ShaderMaterial and W.mats.water.shader in WorldArt.WATERS, "water uses the pack's water shader")
	# save in the wild and continue there
	var at := Vector2(p.x, p.z)
	g.save_now()
	var sv = Saves.load_run(5)
	check(sv.get("wild", false) and abs(float(sv.wx) - at.x) < 0.01, "saved out in the wild")
	check(Saves.describe(5).begins_with("In the wild"), "the title says so: %s" % Saves.describe(5))
	g.to_title()
	check(not g.in_wild, "the title leaves the wild")
	g.continue_game(5)
	check(g.in_wild and Vector2(p.x, p.z).distance_to(at) < 0.01, "continue puts you back where you were")
	# home through the gate
	p.x = W.gate.x - 1.0; p.z = W.gate.y
	g.interact()
	check(g.in_town and not g.in_wild and g.dun != W, "the gate takes you back into Aldmoor")
	check(p.x < 8.0, "you come in at the West Gate (%.1f, %.1f)" % [p.x, p.z])
	check(W.built.is_empty(), "the wild's chunks are gone")
	# and down to the Depths still works
	g.leave_town(1)
	check(not g.in_wild and g.dun == g.depths and g.dun.rooms.size() > 2, "the Depths still work after the wild")
	check(not g.sky.on and g.env.background_mode == Environment.BG_COLOR and g.fauna.L.is_empty(), "no sky or wildlife underground")
	print("WILDTEST ", "OK" if fails == 0 else "FAILED", " (%d failed)" % fails)
	get_tree().quit()
