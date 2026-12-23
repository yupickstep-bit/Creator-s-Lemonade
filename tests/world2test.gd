extends Node
## Part 49: the map you uncover and waypoints, the far view, seeded rain that people react to, danger warnings, the
## signpost, Aldmoor's swinging gate, animals in town, warcamps that fall and are won back, a hired companion,
## and the gates standing open from the start.
## Run: -- --world2test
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
	var W: World2 = g.world2
	p.hp = 1e9; p.max_hp = 1e9
	check(g.deep.gates_open(), "the gates of Aldmoor stand open from the start")
	# the map you uncover
	W.tick(0.1)
	check(W.fog_n == 396 and W.known(Wild.KX + 24, Wild.KZ + 22) and not W.known(Wild.KX + 2000, Wild.KZ + 2000), "you know Aldmoor; the rest of the world is dark")
	W.reveal(Wild.KX + 2000, Wild.KZ + 2000, 80.0); W.fog_store()
	var e64: String = g.prog.rmapE
	W.fog_n = 0; W.fog_init()
	check(W.known(Wild.KX + 2000, Wild.KZ + 2000) and str(g.prog.rmapE) == e64, "what you've seen is kept, in the original's format")
	check(W.waypoint_at(5000, 5000, 10).begins_with("Waypoint 1") and W.wp.size() == 1, "right-click the map: a waypoint")
	check(W.waypoint_at(5003, 5002, 10) == "Waypoint removed." and W.wp.is_empty(), "right-click it again: gone")
	W.waypoint_at(Wild.KX - 40, Wild.KZ + 22, 10)
	g.enter_wild(); await frames(4)
	W.tick(0.1); await frames(1)
	check(W.beams.size() == 1, "a beam of light marks it in the world")
	g.worldmap.open(); await frames(3)
	check(g.worldmap.visible, "the big map draws with its fog")
	g.worldmap.close()
	# the far view
	for i in 4: W.tick(0.1); await frames(1)
	if W.far_job >= 0: WorkerThreadPool.wait_for_task_completion(W.far_job); W.far_job = -1; await frames(2)
	check(W.far_root != null and W.far_root.visible and W.far_trees.values().any(func(f): return f.multimesh.instance_count > 100) and W.far_boxes.multimesh.instance_count > 40, "the far view: the land, tree clumps, castles and towns")
	await frames(3)   # as it is drawn: the sky's own tick set the end back to 95 m after it was pushed out
	check(g.env.fog_depth_end >= 700.0 and p.cam.far >= g.env.fog_depth_end and g.env.fog_depth_begin < g.env.fog_depth_end * 0.3, "the haze is pushed far out (%d to %d)" % [roundi(g.env.fog_depth_begin), roundi(g.env.fog_depth_end)])
	WorkerThreadPool.wait_for_task_completion(W.far_paint); W.far_paint = -1; await frames(2)
	var fi: Image = W.far_mat.get_shader_parameter("map").get_image(); var fp: Color = fi.get_pixel(4400 / g.worldmap.TPP, 2300 / g.worldmap.TPP); var fw := Color(str(WorldArt.land("desert").far))
	check(absf(fp.r - fw.r) + absf(fp.g - fw.g) + absf(fp.b - fw.b) < 0.15, "and the far desert has the colour of the desert's ground (%s, %s)" % [fp.to_html(false), fw.to_html(false)])
	var fd: Image = W.far_mat.get_shader_parameter("dry").get_image(); var lakes := 0; var climbs := 0   # a lake's colour climbed the hills beside it
	for j in range(0, fi.get_height(), 4):
		for i in range(0, fi.get_width(), 4):
			var k := Wild.land_at(g.worldmap.X0 + (i + 0.5) * g.worldmap.TPP, g.worldmap.X0 + (j + 0.5) * g.worldmap.TPP)
			if not Wild.WBIO.has(k) or not fi.get_pixel(i, j).is_equal_approx(Color(Color(Wild.WBIO[k].water).to_html(false))): continue
			lakes += 1; climbs += int(fd.get_pixel(i, j).is_equal_approx(fi.get_pixel(i, j)))
	check(lakes > 50 and climbs == 0, "the hills far off wear their land's colour, not that of the lake beside them (%d lakes, %d climb)" % [lakes, climbs])
	# its hills are the world's own, and its groves stand on them, never in water, a road or a settlement
	var hv: PackedVector3Array = W.far_land.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]; var off := 0; var top := 0.0
	for v in hv:
		var lr := Wild.lat_raw(int(v.x) / Wild.LAT, int(v.z) / Wild.LAT); top = maxf(top, v.y)
		if maxf(absf(v.x - W.far_c.x), absf(v.z - W.far_c.y)) < World2.FAR_R * 0.8 and absf(v.y + 0.4 - lr.x - lr.y) > 0.01: off += 1
	check(hv.size() > 4000 and off == 0 and top > 2.0, "the far hills are where the world has them (%d points, up to %.1f m)" % [hv.size(), top])
	var wet := 0; var many := 0
	for k in W.far_trees:
		var b: PackedFloat32Array = W.far_trees[k].multimesh.buffer
		for i in range(0, b.size(), 16):
			many += 1; var bi := int(b[i + 3]) >> 2; var bj := int(b[i + 11]) >> 2; var BB: Dictionary = Wild.WBIO[Wild.LANDK[Wild.land_of_block(bi, bj)]]
			if Wild.fbm(bi / 22.0, bj / 22.0, BB.seed) < float(BB.wet) - 0.08: wet += 1
	check(many > 500 and wet == 0, "the far groves keep out of the lakes (%d of them)" % many)
	var hole: Vector4 = W.far_mat.get_shader_parameter("hole")
	check(hole.x < p.x and hole.z > p.x and hole.y < p.z and hole.w > p.z, "with a hole where the detailed ground is")
	# the signpost and the gate
	check(W.sign != null and W.sign.get_child_count() > 6, "a signpost outside the gate names the way")
	p.x = Wild.KX - 0.5; p.z = Wild.KZ + 22.5
	for i in 30: W.gate_tick(0.05)
	check(W.gate_open > 0.9 and absf(g.wild.gate_leaves[0].rotation.y) > 1.0, "the gate swings open as you walk up")
	p.x = Wild.KX - 30.0
	for i in 40: W.gate_tick(0.05)
	check(W.gate_open < 0.1, "and closes behind you")
	# a land far above you
	var far_land := ""
	for b in ["hell", "shattered", "wyrm", "divine"]:
		if W.land_lv(b) > 30: far_land = b; break
	var found := false
	for j in 4:
		for i in 4:
			if not found and Wild.LANDK[Wild.LGRID[j][i]] == far_land:
				p.x = Wild.LOFS + (i + 0.5) * Wild.WB; p.z = Wild.LOFS + (j + 0.5) * Wild.WB; found = true
	# P3#9: not inside a town's quiet ground; it comes when you step out of it
	var ZF: Array = SafeZone.zones(g).filter(func(z): return z.has("rect") and Wild.land_at((z.rect as Rect2).get_center().x, (z.rect as Rect2).get_center().y) == far_land)
	check(not ZF.is_empty(), "%s has a town" % far_land)
	p.x = ZF[0].rect.get_center().x; p.z = ZF[0].rect.get_center().y
	W.last_land = ""; W.warn_tick()
	check(not W.warned.has(far_land), "no danger warning inside %s" % ZF[0].id)
	var cx: float = p.x
	for k in 60:
		p.x = cx + 20.0 + k * 10.0
		if not SafeZone.near(g, p.x, p.z) and Wild.land_at(p.x, p.z) == far_land: break
	W.warn_tick()
	check(W.warned.has(far_land), "crossing into %s: a danger warning once you step out of town" % far_land)
	# seeded rain
	var d := 0
	while W.rain_plan(d) == null and d < 400: d += 1
	var pl: Dictionary = W.rain_plan(d)
	g.sky.dayn = d; g.sky.tod = (float(pl.a) + 0.5 - 6.0) / 24.0
	check(W.rain_want() and W.weather_for("plains") == "rain" and W.weather_for("desert") == "", "day %d: rain from %d o'clock, the same for everyone" % [d, int(pl.a)])
	g.enter_town(false); await frames(3)
	g.sky.dayn = d; g.sky.tod = (float(pl.a) + 0.5 - 6.0) / 24.0
	for i in 30: W.tick(0.5)
	g.sky.tick(0.02)
	check(W.raining() and g.sky.weather == "rain", "it rains in Aldmoor (hour %.1f day %d want %s k %.2f)" % [g.people.hour(), g.people.day(), W.rain_want(), W.rain_k])
	var f: Dictionary = g.people.list[0]
	var sp: Dictionary = g.people.plan(f, d, g.people.hour())
	var ro: Dictionary = g.people.list.filter(func(o): return o.fid == "rosa")[0]
	check(sp.k in ["shelter", "home", "away", "goal"] and g.people.plan(ro, d, 12.5).at == "tavern", "people go under a roof (%s), and Rosa stays under hers" % sp.k)
	check(W.rain_line("plain") != "", "and talk about it")
	# animals in town
	check(W.animals.size() >= 10, "%d animals in Aldmoor" % W.animals.size())
	var a0: Vector2 = Vector2(W.animals[0].x, W.animals[0].z)
	for i in 120: W.animals_tick(0.1)
	check(W.animals.any(func(a): return Vector2(a.x, a.z).distance_to(Vector2(a.hx, a.hz)) < 6.0), "they wander near home")
	var indoors: Array = W.animals.filter(func(a): return g.town.room_at(a.x, a.z) != "" or g.dun.is_wall(a.x, a.z)).map(func(a): return "%s %.1f,%.1f" % [a.k, a.x, a.z])
	var hb: Array = AldmoorMap.ANIMALS.filter(func(h: Vector2):
		for k in 16:
			var q: Vector2 = h + Vector2.from_angle(k * TAU / 16.0) * 2.0
			if g.town.room_at(q.x, q.y) != "" or g.dun.is_wall(q.x, q.y): return true
		return false)
	check(indoors.is_empty() and hb.is_empty(), "no animal stands in a house or a wall, and every haunt is open street 2 m round (P1#14; %s %s)" % [indoors, hb])
	# a warcamp falls
	g.enter_wild(); await frames(3)
	var C: Dictionary = Realms.camps[0]
	var st: Dictionary = g.shattered.camp_state(C.id)
	st.g = 0; W.camp_ra[C.id] = 0.0
	if g.shattered.built.has(C.id): g.shattered.unbuild(C.id)
	W.camp_tick(0.1)
	check(float(st.get("fall", 0.0)) > 0.0, "a raid you weren't there to stop: the warcamp falls")
	p.x = C.x + 30.0; p.z = C.z
	g.wild.stream(p.x, p.z, true); await frames(3)
	g.shattered.build(C)
	var occ: Array = g.enemies.filter(func(e): return e.get_meta("occ", "") == C.id)
	check(occ.size() >= 3, "%d Voidbringers hold it" % occ.size())
	var pr0: int = g.shattered.prep(C.id)
	for e in occ: e.hp = 0.0; g.kill(e)
	check(float(st.get("fall", 0.0)) <= 0.0 and g.shattered.prep(C.id) > pr0, "you win it back: the prince remembers")
	# a companion from the guild
	p.coins = 100000
	var m: Dictionary = World2.members()[0]
	check(World2.members().size() == 30, "thirty guild members")
	g.stations.open("hire"); await frames(2)
	check(g.stations.visible and g.stations.mode == "hire", "the hire page")
	g.stations.act("w2hire", m.id); g.stations.close()
	check(W.hired() != null and W.hired().id == m.id, "hired: %s" % m.n)
	p.x = Wild.KX - 40.0; p.z = Wild.KZ + 22.5
	W.comp_t = 0.0
	W.comp_tick(0.1)
	check(W.comp != null and g.roads.allies.has(W.comp) and float(W.comp.dm) >= 1.2, "they walk with you out in the world")
	W.comp.hp = 0.0; g.roads._allies(0.1); W.comp_tick(0.1)
	check(W.comp == null and float(g.quests.gd().ko) > 0.0, "knocked out: back in two minutes")
	g.save_now()
	check(Saves.load_prog(5).has("rmapE") and Saves.load_prog(5).guild.get("hire") == m.id, "it saves")
	Saves.delete_slot(5)
	print("WORLD2TEST ", "OK" if fails == 0 else "FAILED", " (%d failed)" % fails)
	get_tree().quit()
