extends Node
## Pictures of the two kingdoms of the Yornlands, for checking them: an outpost and its soldiers, a capital from its gate and from its street, both rulers,
## a war band at the walls, a cocoon, the Great Beasts, the ruler's page and the map. Needs a real display:
##   SHOTS_DIR=/tmp/x xvfb-run -a -s "-screen 0 1280x800x24" godot --path . --rendering-driver vulkan --resolution 1280x800 -- --yornshots
## YS=<names, comma separated> takes only those (software Vulkan is slow: minutes a picture; SHOTS_QUALITY=light is much quicker).
## Without a display it only walks through them.
var g
var y: Yornlands
var out := ""
var only: PackedStringArray = []


func _ready() -> void:
	g = get_parent(); y = g.yorn
	out = OS.get_environment("SHOTS_DIR")
	if out == "": out = ProjectSettings.globalize_path("user://shots")
	DirAccess.make_dir_recursive_absolute(out)
	if OS.get_environment("YS") != "": only = OS.get_environment("YS").split(",")
	CombatFeel.D().death.s = 0
	var ql := OS.get_environment("SHOTS_QUALITY")
	if ql != "": Settings.S["quality"] = ql; Settings.apply(g)
	get_viewport().disable_3d = true   # (nothing is drawn while it only waits)
	await _wait(5)
	Saves.delete_slot(4); g.new_game(4)
	await _wait(5)
	get_tree().create_timer(1500.0).timeout.connect(func(): print("YORNSHOTS too slow"); get_tree().quit(1))
	g.prog.creative = true
	g.enter_wild(); await _wait(5)
	g.sky.tod = 0.14; g.sky.force_wx = "clear"
	var Y := y.war()
	if _want("outpost"):
		await _to("thal", Vector2(7, 30)); _look(_free(YornWar.at("thal"), 27.0), YornWar.at("thal"), 0.03); await _shot("outpost")
	if _want("band"):
		await _to("thal", Vector2(8, 24)); y.troops.band("thal")
		for i in 40 * 60:   # until they are at it, before your eyes
			await get_tree().process_frame
			if y.troops.units.any(func(u): return u.side != Y.o.thal.own and Vector2(u.x, u.z).distance_to(YornWar.at("thal")) < 24.0): break
		var U: Array = y.troops.units.filter(func(u): return u.side != Y.o.thal.own)
		if not U.is_empty(): var at := Vector2(U[0].x, U[0].z); _look(at + (at - YornWar.at("thal")).normalized().rotated(0.9) * 7.0, at, -0.02)
		await _wait(90); await _shot("band")
	for k: String in YornWar.KS:
		var id: String = YornWar.kd(k).cap; var c := YornWar.at(id)
		if _want("gate_" + k):
			await _to(id, Vector2(0, 70)); var G: Vector2 = YornHolds.gates(id)[0]
			_look(G + (G - c).normalized() * 16.0 + (G - c).orthogonal().normalized() * 5.0, c, 0.06); await _shot("gate_" + k)
		if _want("street_" + k):
			await _to(id, Vector2(0, 40)); var G: Vector2 = YornHolds.gates(id)[0]
			_look(G + (c - G).normalized() * 11.0, c, 0.04); await _shot("street_" + k)
		if _want("ruler_" + k) or _want("page_" + k):
			await _to(id, Vector2(0, 20)); var r: Vector3 = YornHolds.seats(id).ruler; var at := c + Vector2(r.x, r.z)
			_look(at + Vector2(sin(r.y), cos(r.y)) * 3.4, at, -0.02); await _wait(40)
			if _want("ruler_" + k): await _shot("ruler_" + k)
			if _want("page_" + k): y.court.open(k); await _shot("page_" + k, true); g.stations.close()
	var q: Vector2 = _open_by("gath")
	if _want("cocoon"):
		g.enter_wild(q + Vector2(5, 7)); await _wait(20); _look(q + Vector2(5, 7), q + Vector2(20, 28), 0.0)   # (it never stands up before your eyes)
		Y.c.clear(); var c := YornWar.lay(Y, q, "great", 0.85); await _wait(60)
		y.troops.gather(int(c.id), q.x, q.y, 3); await _wait(400)
		_look(q + Vector2(4.5, 6.5), q, 0.05); await _shot("cocoon"); Y.c.clear()
	for id: String in YornWar.D().beasts:
		if not _want(id): continue
		g.enter_wild(q + Vector2(12, 14)); await _wait(20)
		Y.b = null; y.beasts.clear(); Y.b = {"id": id, "x": q.x, "z": q.y, "hx": q.x, "hz": q.y, "tx": q.x, "tz": q.y, "at": Y.n}; y.beasts.wake(id, q.x, q.y)
		await _wait(150)
		if y.beasts.beast != null: q = Vector2(y.beasts.beast.x, y.beasts.beast.z)
		_look(q + Vector2(11, 13), q, 0.12); await _shot(id); y.beasts.clear(); Y.b = null
	if _want("map"):
		g.worldmap.open(); await _wait(30)
		if g.worldmap.get("zoom") != null: g.worldmap.zoom = 0.16; g.worldmap.set("cx", 6300.0); g.worldmap.set("cz", 6300.0)
		await _shot("map", true); g.worldmap.close()
	print("YORNSHOTS DONE"); get_tree().quit()


func _want(n: String) -> bool: return only.is_empty() or only.has(n)


## you stand by a stronghold, and it and its people have had time to come out
func _to(id: String, off: Vector2) -> void:
	var at := YornWar.at(id) + off
	g.enter_wild(at)
	for i in 240:
		await get_tree().process_frame
		if y.holds.built.has(id): break
	await _wait(120)


## open plateau ground near a stronghold, out of its walls
func _open_by(id: String) -> Vector2:
	var c := YornWar.at(id); var q := YornWar.open_near(c.x, c.y, 80.0, 160.0)
	return q if q != Vector2.INF else c + Vector2(40, 0)


## where to stand so far from a place with nothing right before the eyes
func _free(c: Vector2, r: float) -> Vector2:
	for i in 24:
		var q := c + Vector2.from_angle(PI / 2.0 + i * 0.26) * r; var d := (c - q).normalized()
		if range(0, 12).all(func(k): return range(-1, 2).all(func(w): var v: Vector2 = q + d * k + d.orthogonal() * w * 1.5; return not g.wild.is_wall(v.x, v.y))): return q
	return c + Vector2(6, r)


func _look(from: Vector2, to: Vector2, pitch: float) -> void:
	var p = g.player; p.x = from.x; p.z = from.y; p.pitch = pitch; p.yaw = atan2(-(to.x - from.x), -(to.y - from.y))


func _wait(n: int) -> void:
	for i in n: await get_tree().process_frame


func _shot(n: String, page := false) -> void:
	g.hud.visible = page
	get_viewport().disable_3d = false; await _wait(12)
	if DisplayServer.get_name() == "headless": print("at ", n); return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out.path_join(n + ".png")); print("shot ", n)
	get_viewport().disable_3d = true
