extends Node
## Pictures for the world, towns, travel and gates fixes (batch 3 of the play-through): a gate's start room and its way
## out, an elite up close, Cindergate's north gate, a forest canopy at eye height, riding a coach on its box, a coach
## post, a ruin, King Aldric's dais, the keep's throne, the Hall of Trophies and the coach post's page. Needs a display:
##   SHOTS_DIR=/tmp/x xvfb-run -a -s "-screen 0 1280x800x24" godot --path . --rendering-driver vulkan --resolution 1280x800 -- --worldfixshots
## SHOTS_ONLY=<a,b> takes only those.
var g
var out := ""
var only: PackedStringArray = []

func _want(n: String) -> bool: return only.is_empty() or n in only

func _ready() -> void:
	g = get_parent()
	out = OS.get_environment("SHOTS_DIR")
	if out == "": out = ProjectSettings.globalize_path("user://shots")
	DirAccess.make_dir_recursive_absolute(out)
	if OS.get_environment("SHOTS_ONLY") != "": only = OS.get_environment("SHOTS_ONLY").split(",")
	await _wait(5)
	Saves.delete_slot(4)
	g.new_game(4)
	g.talk_ui.no_intros = true
	await _wait(20)
	var p = g.player
	p.hp = 1e9; p.max_hp = 1e9
	if g.hud: g.hud.visible = false
	var T = g.town
	# the keep's throne, the king's dais, the Hall of Trophies
	if _want("keep_throne"):
		var kr: Rect2 = (T.rooms.filter(func(r): return r.id == "castle")[0] as Dictionary).r
		p.x = kr.get_center().x; p.z = kr.position.y + 9.0; p.yaw = 0.0; p.pitch = -0.05
		await _wait(30); await _shot("keep_throne")
	if _want("king_dais"):
		var ks: Vector2 = AldmoorMap.SPOT.king
		g.town.inside = ""
		p.x = ks.x - 1.0; p.z = ks.y - 4.0; p.yaw = PI + 0.25; p.pitch = -0.05
		await _wait(30); await _shot("king_dais")
	if _want("trophy_hall"):
		g.prog["trophies"] = {"dragon": 1, "orc": 1, "lich": 1}
		g.enter_town(false, true); await _wait(20)
		if g.hud: g.hud.visible = false
		var tr: Rect2 = (T.rooms.filter(func(r): return r.id == "trophies")[0] as Dictionary).r
		p.x = tr.get_center().x; p.z = tr.end.y - 1.2; p.yaw = 0.0; p.pitch = -0.12
		await _wait(30); await _shot("trophy_hall")
	# out in the wild
	g.enter_wild(); await _wait(20)
	if g.hud: g.hud.visible = false
	var TR = g.transport
	if _want("coach_post"):
		var home = TR.post_by_id("aldmoor")
		p.x = home.x + 2.5; p.z = home.z + 7.0; p.yaw = 0.25; p.pitch = -0.1
		g.wild.stream(p.x, p.z, true); TR.t = 0.0
		await _wait(40); await _shot("coach_post")
	if _want("coach_ride"):
		var home2 = TR.post_by_id("aldmoor")
		TR.S().seen["post:thornwood"] = "Thornwood"
		p.x = home2.x + 1.0; p.z = home2.z + 2.0; p.coins = 100000
		TR.ui = {"kind": "post", "o": home2}
		g.stations.open("trn"); await _wait(10)
		await _shot("ui_coach_post")
		g.stations.act("trncoach", "aldmoor|thornwood")
		for i in 260: await get_tree().process_frame
		var r: Dictionary = TR.ride
		if not r.is_empty():
			var b: Dictionary = r.pts[mini(r.i + 1, r.pts.size() - 1)]
			p.yaw = atan2(-(b.x - p.x), -(b.z - p.z)); p.pitch = -0.12
		await _wait(5); await _shot("coach_ride")
		TR.ride_end(true); await _wait(5)
	if _want("forest_canopy"):
		var K: Dictionary = Realms.K.thornwood
		var c := Vector2(float(K.x) + 40.0, float(K.z) + 60.0)
		var found := false
		for r in range(0, 60):
			for k in 16:
				var q := c + Vector2(cos(k * TAU / 16.0), sin(k * TAU / 16.0)) * r
				if g.wild.tile(floori(q.x), floori(q.y)) == Wild.T_TREE and not g.wild.is_wall(q.x + 1.2, q.y):
					p.x = q.x + 1.2; p.z = q.y; found = true; break
			if found: break
		p.yaw = PI / 2.0 - 0.3; p.pitch = 0.1
		g.wild.stream(p.x, p.z, true); await _wait(40); await _shot("forest_canopy")
	if _want("cindergate_north_gate"):
		var C: Dictionary = Realms.K.cindergate
		p.x = float(C.x0) + 22.0; p.z = float(C.z0) - 7.0; p.yaw = PI; p.pitch = -0.02
		g.wild.stream(p.x, p.z, true); await _wait(40); await _shot("cindergate_north_gate")
	if _want("ruin_tower"):
		var best = null; var bd := 1e9
		for s in Structs.list:
			if str(Structs.T.get(s.t, {}).get("cat", "")) != "tower": continue
			var d := Vector2(s.x - g.wild.gate.x, s.z - g.wild.gate.y).length()
			if d < bd: bd = d; best = s
		if best != null:
			p.x = best.x + 0.5; p.z = best.z + 0.5 + 16.0; p.yaw = 0.0; p.pitch = 0.12
			g.wild.stream(p.x, p.z, true)
			for i in 30: g.structs.tick(0.1); await get_tree().process_frame
			await _shot("ruin_tower")
	if _want("village_roofs") or _want("village_inside"):
		var best2 = null; var bd2 := 1e9
		for s in Structs.list:
			if str(Structs.T.get(s.t, {}).get("kit", "")) != "village": continue
			var d := Vector2(s.x - g.wild.gate.x, s.z - g.wild.gate.y).length()
			if d < bd2: bd2 = d; best2 = s
		if best2 != null:
			var c0 := Vector2(best2.x + 0.5, best2.z + 0.5)
			p.x = c0.x + 26.0; p.z = c0.y + 4.0; p.yaw = atan2(-(c0.x - p.x), -(c0.y - p.z)); p.pitch = 0.05
			g.wild.stream(p.x, p.z, true)
			for i in 30: g.structs.tick(0.1); await get_tree().process_frame
			if _want("village_roofs"): await _shot("village_roofs")
			var K2 = Structs.Kit.new(best2, true)
			var hs = null
			for h2: Dictionary in K2.homes:
				if h2.has("P"): hs = h2.P; break
			if hs != null and _want("village_inside"):
				var inn: Vector2 = hs["in"]
				p.x = inn.x; p.z = inn.y; p.yaw = float(hs.yaw) + PI; p.pitch = 0.45
				for i in 20: g.structs.tick(0.1); await get_tree().process_frame
				await _shot("village_inside")
	# a gate: the start room, its way out behind you, and an elite up close
	if _want("gate_start") or _want("elite_close"):
		var none := {"red": false, "double": false, "mismatch": false}
		var Q: Dictionary = g.gates.debug_spawn("C", "rootwarren", none)
		g.gates.enter(Q)
		if g.hud: g.hud.visible = false
		await _wait(30); await _shot("gate_start")
		var yw0: float = p.yaw
		p.yaw = yw0 + PI; await _wait(10); await _shot("gate_way_out")
		p.yaw = yw0
		var e = null
		for en in g.enemies:
			if en.has_meta("elite"): e = en; break
		if e == null and not g.enemies.is_empty():
			e = g.enemies[0]; g.gates.make_elite(e, ["swift", "frenzied"])
		if e != null:
			var f := Vector2(-sin(p.yaw), -cos(p.yaw))
			e.x = p.x + f.x * 2.5; e.z = p.z + f.y * 2.5; e.dormant = true; e.aggro = false
			for k in 20:
				e.dormant = true; e.x = p.x + f.x * 2.5; e.z = p.z + f.y * 2.5
				await get_tree().process_frame
			await _shot("elite_close")
	Saves.delete_slot(4)
	print("WORLDFIXSHOTS DONE -> " + out)
	get_tree().quit()

func _wait(n: int) -> void:
	for i in n: await get_tree().process_frame

func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out.path_join(name + ".png"))
	print("shot " + name)
