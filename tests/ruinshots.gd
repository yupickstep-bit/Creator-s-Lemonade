extends Node
## Pictures of the ruins and the huge things close to: SHOTS_ONLY names them (needs a display, see worldfixshots.gd):
##   floor_<look> (data/ruin_floors.json looks: two rooms of a place that has it), ruin_<type>_<condition> (outside),
##   wall_<type>_<condition> (its wall at arm's length), king / court (the Chained King, Orrin's Standing Court) from afar
##   and at the foot, leaves (a crown at eye height), colossus (the Broken Colossus: inside, and where you come out)
##   SHOTS_ONLY=floor_keep,king SHOTS_DIR=/tmp/x xvfb-run -a -s "-screen 0 1280x800x24" godot --path . --rendering-driver vulkan --resolution 1280x800 -- --ruinshots
var g
var out := ""


func _ready() -> void:
	g = get_parent()
	out = OS.get_environment("SHOTS_DIR")
	if out == "": out = ProjectSettings.globalize_path("user://shots")
	DirAccess.make_dir_recursive_absolute(out)
	var only := OS.get_environment("SHOTS_ONLY").split(",", false)
	await _wait(5)
	if OS.get_environment("SHOTS_QUALITY") != "":
		Settings.S["quality"] = OS.get_environment("SHOTS_QUALITY"); Settings.apply(g)
	Saves.delete_slot(4)
	g.new_game(4)
	g.talk_ui.no_intros = true
	await _wait(5)
	g.enter_wild()
	await _wait(10)
	if g.hud: g.hud.visible = false
	if g.sky: g.sky.tod = 0.2; g.sky.force_wx = "clear"
	g.player.hp = 1e9; g.player.max_hp = 1e9
	for w in only:
		if w.begins_with("floor_"): await _floor(w.trim_prefix("floor_"))
		elif w.begins_with("ruin_") or w.begins_with("wall_"): await _ruin(w)
		elif has_method("_" + w): await call("_" + w)
	print("RUINSHOTS DONE")
	get_tree().quit()


func _floor(look: String) -> void:
	var p = g.player
	for q: Dictionary in Structs.list:
		if not Structs.T[q.t].has("in") or Structs.T[q.t].has("realm") or Structs.T[q.t].has("locked") or q.has("leg") or RuinFloor.look_of(q) != look: continue
		g.structs.enter(q.id, 0)
		for e in g.enemies.duplicate(): e.hp = 0.0; e.queue_free()
		g.enemies.clear()
		if g.hud: g.hud.visible = false
		var L: Array = g.dun.rooms.duplicate(); L.sort_custom(func(a, b): return a.w * a.h > b.w * b.h)
		for i in 2:
			var r: Dictionary = L[i]
			# from the corner with the longest clear look
			for c in [Vector2(r.x + 0.8, r.z + 0.8), Vector2(r.x + r.w - 0.8, r.z + r.h - 0.8), Vector2(r.x + r.w - 0.8, r.z + 0.8), Vector2(r.x + 0.8, r.z + r.h - 0.8)]:
				if g.dun.collide(c.x, c.y, 0.3): continue
				p.x = c.x; p.z = c.y; break
			_look(Vector2(r.x + r.w / 2.0, r.z + r.h / 2.0), -0.1)
			await _wait(14); await _shot("floor_%s_%d" % [look, i + 1])
		g.structs.leave() if g.structs.has_method("leave") else g.leave_cave()
		await _wait(6)
		return


func _king() -> void:
	var K: Dictionary = g.king.K; var f := Vector2(sin(K.yaw), cos(K.yaw)); var c := Vector2(K.x, K.z)
	await _go(c + f * 420.0, c, 0.3); await _wait(60); await _shot("king_far")
	await _foot("king", c + f * 170.0, c)


func _court() -> void:
	var m: Dictionary = Orrin.marks().filter(func(q): return q.k == "statue" and not q.fallen)[1]
	var c := Vector2(m.x, m.z); var f := Vector2(sin(float(m.yaw)), cos(float(m.yaw)))
	await _go(c + f * 200.0, c, 0.35); await _wait(60); await _shot("court_far")
	await _foot("court", c + f * 90.0, c)


## walk in toward c until the nearest carved panel is 7 m off, then 2.5 m
func _foot(nm: String, from: Vector2, c: Vector2) -> void:
	await _go(from, c, 0.05); await _wait(60)
	var best := Vector3.INF; var bd := INF
	for mi: MultiMeshInstance3D in get_tree().root.find_children("foot_frieze*", "MultiMeshInstance3D", true, false):
		for i in mi.multimesh.instance_count:
			var x := mi.global_transform * mi.multimesh.get_instance_transform(i); var d := Vector2(x.origin.x - from.x, x.origin.z - from.y).length()
			if d < bd: bd = d; best = x.origin; set_meta("n", Vector2(x.basis.z.x, x.basis.z.z).normalized())
	if best == Vector3.INF: print("NONE foot ", nm); return
	var at := Vector2(best.x, best.z); var n: Vector2 = get_meta("n")
	await _go(at + n * 9.0, at, 0.3); await _shot(nm + "_near")
	await _go(at + n * 2.6 + n.orthogonal() * 1.2, at, 0.0); await _shot(nm + "_eye")


## a crown at eye height: beside a tree in the Thornwood, looking into its branches (worldfixshots' forest_canopy)
func _leaves() -> void:
	var p = g.player; var K: Dictionary = Realms.K.thornwood
	var c := Vector2(float(K.x) + 40.0, float(K.z) + 60.0)
	await _go(c, c + Vector2(0, -1), 0.0)
	var at := Vector2.INF
	for r in range(0, 60):
		for k in 16:
			var q := c + Vector2.from_angle(k * TAU / 16.0) * r
			if at == Vector2.INF and g.wild.tile(floori(q.x), floori(q.y)) == Wild.T_TREE and not g.wild.is_wall(q.x + 1.2, q.y): at = q
	if at == Vector2.INF: print("NONE tree"); return
	await _go(at + Vector2(1.2, 0), at + Vector2(1.2, 0) + Vector2(-0.95, 0.3), 0.1); await _shot("leaves_1")
	p.pitch = 0.45; await _shot("leaves_2")
	p.yaw += PI; p.pitch = 0.3; await _shot("leaves_3")


func _colossus() -> void:
	var q: Dictionary = Structs.by["L_colossus"]
	var e := Structs.world_of(q, Structs.entry_at(q)); var s := Structs.world_of(q, Structs.exit_at(q)); var c := Structs.world_of(q, Vector2(8, -11.6))
	await _go(e + (e - c).normalized() * 12.0, c, 0.15); await _wait(40); await _shot("colossus_out")
	await _go(e, c, 0.05); await _shot("colossus_door")
	await _go(s, e, 0.0); await _shot("colossus_in")
	g.player.yaw += 2.4; await _wait(10); await _shot("colossus_in2")


func _ruin(w: String) -> void:
	var a := w.split("_"); var cond := a[-1]; var t := "_".join(a.slice(1, -1))
	for q: Dictionary in Structs.list:
		if str(q.t) != t or str(q.cond) != cond: continue
		var c := Vector2(q.x, q.z)
		var e := Structs.world_of(q, Structs.entry_at(q)) if Structs.has_way(Structs.T[q.t]) else c + Vector2(0, float(Structs.T[q.t].r))
		var n := (e - c).normalized().rotated(0.5 if w.begins_with("ruin_") else 0.0)
		await _go(c + n * (float(Structs.T[q.t].r) + (15.0 if str(Structs.T[q.t].kit) == "tower" else 7.0) if w.begins_with("ruin_") else (e - c).length() + 1.8), c, 0.2 if w.begins_with("ruin_") else 0.05)
		await _shot(w); return
	print("NONE ", w)


func _look(to: Vector2, pitch: float) -> void:
	var p = g.player
	p.yaw = atan2(-(to.x - p.x), -(to.y - p.z)); p.pitch = pitch


func _go(from: Vector2, to: Vector2, pitch: float) -> void:
	g.player.x = from.x; g.player.z = from.y; g.structs.stream_t = 0.0
	g.wild.stream(from.x, from.y, true)
	await _wait(60)
	g.player.x = from.x; g.player.z = from.y; _look(to, pitch)
	await _wait(20)


## the 3D view is off while things load (the software renderer draws a frame in a second or so), on again for the picture
func _wait(n: int) -> void:
	get_viewport().disable_3d = n > 12
	for i in n: await get_tree().process_frame
	get_viewport().disable_3d = false


func _shot(name: String) -> void:
	for i in 5: await get_tree().process_frame
	if DisplayServer.get_name() == "headless": print("SHOT ", name, " (no display)"); return
	get_viewport().get_texture().get_image().save_png(out.path_join(name + ".png"))
	print("SHOT ", name)
