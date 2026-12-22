extends Node
## Pictures for the world, towns, travel and gates fixes (batch 3 of the play-through): a gate's start room and its way
## out, an elite up close, Cindergate's north gate, a forest canopy at eye height, riding a coach on its box, a coach
## post, a ruin, King Aldric's dais, the keep's throne, the Hall of Trophies and the coach post's page. Needs a display:
##   SHOTS_DIR=/tmp/x xvfb-run -a -s "-screen 0 1280x800x24" godot --path . --rendering-driver vulkan --resolution 1280x800 -- --worldfixshots
## SHOTS_ONLY=<a,b> takes only those; SHOTS_QUALITY=<potato|light|full|high> sets the quality first. Batch 2 of the play-through
## added castle_door, castle_lantern, coach_ / wagon_ / trade_ + side, front or box, directory, colossus10, gate_<outdoor or cave scene> (gate_<a>+<b> a combined gate)
## and crypt (the built Drowned Crypt), or SHOTS_AT="name:x:z:yaw degrees:pitch;..." (any place out in the wild, SHOTS_HUD=1 with the HUD), all off the default list (name them).
var g
var out := ""
var only: PackedStringArray = []

func _want(n: String) -> bool: return only.is_empty() or n in only
func _asked(n: String) -> bool: return n in only


## one gate of a landscape ("" = the built Drowned Crypt; "a+b" = a combined gate, with the twin masters' bars), always the same
## seed: its start room, its biggest room across, the master's hall
func _gate(scape: String) -> void:
	var p = g.player
	var two := scape.get_slice("+", 1) if scape.contains("+") else ""
	scape = scape.get_slice("+", 0)
	var SC := GateScape.scene_by_id(scape)
	var th := "drowned_crypt" if scape == "" else (str(SC.themes[0]) if SC.has("themes") else "bone_ossuary")
	if OS.get_environment("SHOTS_THEME") != "": th = OS.get_environment("SHOTS_THEME")
	var Q: Dictionary = g.gates.debug_spawn("D", th, {"red": false, "double": false, "mismatch": false, "scape": scape})
	Q.seed = 424242
	if two != "": Q.mix = 1; Q.scape2 = two; Q.theme2 = str(GateScape.scene_by_id(two).themes[0])
	g.gates.enter(Q); if g.hud: g.hud.visible = false
	var nm := ("gate_" + scape if scape != "" else "crypt") + ("_" + two if two != "" else "")
	await _wait(20); await _shot(nm + "_1")
	var best: Dictionary = g.gates.D.rooms[1]; var hall: Dictionary = best
	for r in g.gates.D.rooms:
		if r.kind in ["combat", "elite"] and r.w * r.h >= best.w * best.h: best = r
		if r.kind == "boss": hall = r
	p.x = best.cx + 0.5; p.z = best.z + best.h - 1.5; p.yaw = 0.0; p.pitch = 0.12
	await _wait(12); await _shot(nm + "_2")
	p.yaw = PI / 2.0; p.x = best.x + best.w - 1.5; p.z = best.cz + 0.5; p.pitch = 0.05
	await _wait(12); await _shot(nm + "_3")
	p.x = hall.cx + 0.5; p.z = hall.z + hall.h - 1.5; p.yaw = 0.0; p.pitch = 0.2
	await _wait(12); await _shot(nm + "_4")
	if two != "":
		g.hud.visible = true; g.boss_fight = true
		await _wait(6); await _shot(nm + "_5_bars")
		g.boss_fight = false; g.hud.visible = false
	g.gates.leave(); await _wait(15)

func _ready() -> void:
	g = get_parent()
	out = OS.get_environment("SHOTS_DIR")
	if out == "": out = ProjectSettings.globalize_path("user://shots")
	DirAccess.make_dir_recursive_absolute(out)
	if OS.get_environment("SHOTS_ONLY") != "": only = OS.get_environment("SHOTS_ONLY").split(",")
	await _wait(5)
	if OS.get_environment("SHOTS_QUALITY") != "":
		Settings.S["quality"] = OS.get_environment("SHOTS_QUALITY"); Settings.apply(g)
	Saves.delete_slot(4)
	g.new_game(4)
	g.talk_ui.no_intros = true
	await _wait(20)
	var p = g.player
	p.hp = 1e9; p.max_hp = 1e9
	if g.hud: g.hud.visible = false
	var T = g.town
	var TR = g.transport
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
	if _asked("castle_door"):
		Settings.S["time"] = 0.4
		p.x = 65.0; p.z = 38.5; p.yaw = 0.0; p.pitch = 0.12
		await _wait(30); await _shot("castle_door")
	if _asked("castle_lantern"):
		p.x = 63.6; p.z = 32.6; p.yaw = 0.18; p.pitch = 0.5
		await _wait(30); await _shot("castle_lantern")
	# the coach and a trade wagon with their teams, stood in the forecourt: from the side, from ahead, and from the driver's box
	for K in [["coach", 0.0], ["wagon", 0.0], ["trade", -PI / 2.0]]:
		if not Array(only).any(func(o): return o.begins_with(K[0] + "_")): continue
		p.x = 64.5; p.z = 36.0; await _wait(5)
		var nd: Node3D = g.roads.wagon_mesh(Realms.RCOL["thornwood"]) if K[0] == "trade" else TR.vmesh(K[0])
		var hold := Node3D.new(); g.add_child(hold); hold.position = Vector3(64.5, 0.0, 31.6); hold.rotation.y = PI / 2.0
		if nd.get_parent() != null: nd.get_parent().remove_child(nd)
		hold.add_child(nd); nd.rotation.y = K[1]   # every one faces +Z in hold
		var seat: Array = Transport.cfg().coach.seat.get(K[0], [0.95, 2.0])
		var cam := Camera3D.new(); add_child(cam); cam.fov = 70.0
		for sh in [["side", Vector3(-3.6, 1.5, 2.2), Vector3(0, 0.75, 1.5)], ["front", Vector3(-1.7, 1.5, 4.6), Vector3(0, 0.75, 1.9)], ["box", Vector3(0, seat[1], seat[0]), Vector3(0, float(seat[1]) - 0.9, float(seat[0]) + 1.6)]]:
			if not _asked(K[0] + "_" + sh[0]): continue
			cam.global_position = hold.to_global(sh[1]); cam.look_at(hold.to_global(sh[2])); cam.make_current()
			await _wait(6); await _shot(K[0] + "_" + sh[0])
		cam.queue_free(); hold.queue_free(); g.player.cam.make_current()
	if _asked("colossus10"):
		g.floor_n = 10; g.start_floor()
		if g.hud: g.hud.visible = false
		await _wait(30); await _shot("colossus10")
		for q in [Vector2(17.0, 25.0), Vector2(28.0, 25.0)]:
			p.x = q.x; p.z = q.y; p.yaw = atan2(p.x - 22.5, p.z - 15.5); p.pitch = 0.2
			await _wait(10); await _shot("colossus10_%d" % int(q.x))
		g.enter_town(false, true); await _wait(20)
		if g.hud: g.hud.visible = false
	# out in the wild
	g.enter_wild(); await _wait(20)
	if g.hud: g.hud.visible = false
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
	if _asked("directory"):
		var home4 = TR.post_by_id("aldmoor")
		TR.S().port["s_aldmoor"] = TR.post_portal(home4)
		for i in 34: TR.S().port["t_%d" % i] = {"id": "t_%d" % i, "n": "The Ancient Arch of Somewhere %d" % i, "t": "Ancient portal", "d": "Old stones.", "x": 100.0 + i * 37.0, "z": 60.0 * i}
		TR.ui = {"kind": "portal", "o": TR.post_portal(home4)}
		g.stations.open("trn"); await _wait(10); await _shot("directory")
		g.stations.close(); await _wait(5)
	for sc in only:
		if not sc.begins_with("gate_") or sc == "gate_start": continue
		await _gate(sc.trim_prefix("gate_"))
	if _asked("crypt"): await _gate("")
	# anywhere at all: SHOTS_AT="name:x:z:yaw degrees:pitch;..."
	var places := OS.get_environment("SHOTS_AT")
	if places == "" and FileAccess.file_exists(out.path_join("at.txt")): places = FileAccess.get_file_as_string(out.path_join("at.txt")).replace("\n", "")
	if places != "":
		if g.hud: g.hud.visible = OS.get_environment("SHOTS_HUD") != ""
		for a in places.split(";", false):
			var P := a.split(":")
			p.x = float(P[1]); p.z = float(P[2]); p.yaw = deg_to_rad(float(P[3])); p.pitch = float(P[4])
			g.wild.stream(p.x, p.z, true)
			if P[0].begins_with("portal"): g.gates.debug_spawn("C", "rootwarren", {"red": false, "double": false, "mismatch": false})
			for i in 16: g.structs.tick(0.3); await get_tree().process_frame
			p.x = float(P[1]); p.z = float(P[2]); p.yaw = deg_to_rad(float(P[3])); p.pitch = float(P[4]); g.enemies.clear()
			await _wait(8); await _shot(P[0])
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

## nothing is drawn while things settle: a software renderer takes seconds a frame
func _wait(n: int) -> void:
	RenderingServer.render_loop_enabled = false
	for i in n: await get_tree().process_frame

func _shot(name: String) -> void:
	RenderingServer.render_loop_enabled = true
	for i in 4: await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out.path_join(name + ".png"))
	print("shot " + name)
