extends Node
## Pictures of Varrowhold and Lanmere Court, for checking them: each from outside its main gate, its main street, the hall from
## the doors toward the throne, and the market. Needs a real display:
##   SHOTS_DIR=/tmp/x xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-driver vulkan --resolution 1280x720 -- --yorncityshots
## YC_SHOTS=<names, comma separated> takes only those, and is the only way to the extra ones ("extra" below). SHOTS_QUALITY
## picks the quality setting first (potato, light, full or high).
const SHOTS := [   # name, city, from and to in metres from its middle, pitch, how high (0 on foot)
	["varrowhold_gate", "calloway", Vector2(6, 62), Vector2(9, 36), 0.08, 0.0], ["varrowhold_street", "calloway", Vector2(9, 33), Vector2(9, 0), 0.1, 0.0],
	["varrowhold_hall", "calloway", Vector2(8, -8.9), Vector2(9.3, -24), 0.02, 0.0], ["varrowhold_market", "calloway", Vector2(13.2, 27), Vector2(22, 14), 0.02, 0.0],
	["lanmere_gate", "vos", Vector2(62, -4), Vector2(36, -7), 0.08, 0.0], ["lanmere_street", "vos", Vector2(32, -7), Vector2(0, -7), 0.1, 0.0],
	["lanmere_hall", "vos", Vector2(-8.9, -6), Vector2(-24, -7.3), 0.02, 0.0], ["lanmere_market", "vos", Vector2(27.5, -11.5), Vector2(15, -26), 0.02, 0.0]]
const EXTRA := [["varrowhold_above", "calloway", Vector2(-20, 62), Vector2(4, 0), -0.75, 48.0], ["lanmere_above", "vos", Vector2(62, 30), Vector2(-4, -4), -0.75, 48.0],
	["varrowhold_yard", "calloway", Vector2(-12, 5), Vector2(-32, -8), 0.02, 0.0], ["lanmere_yard", "vos", Vector2(5, -23.5), Vector2(-9, -33), 0.02, 0.0],
	["varrowhold_front", "calloway", Vector2(14, 6), Vector2(8, -10), 0.22, 0.0], ["lanmere_front", "vos", Vector2(8, -2), Vector2(-9, -8), 0.22, 0.0],
	["varrowhold_home", "calloway", Vector2(-10.5, 16.3), Vector2(-13, 21), -0.12, 0.0], ["lanmere_stables", "vos", Vector2(-32, 32.2), Vector2(-37, 29.5), -0.05, 0.0],
	["varrowhold_barracks", "calloway", Vector2(-32.4, -9.3), Vector2(-33.5, -20), -0.1, 0.0], ["varrowhold_west", "calloway", Vector2(-36, 13), Vector2(0, 10), 0.05, 0.0],
	["varrowhold_far", "calloway", Vector2(-40, 330), Vector2(0, 0), -0.08, 60.0], ["lanmere_far", "vos", Vector2(330, -60), Vector2(0, 0), -0.08, 60.0],
	["varrowhold_board", "calloway", Vector2(9, 50.5), Vector2(9, 40), 0.14, 0.0], ["lanmere_board", "vos", Vector2(50.5, -7), Vector2(40, -7), 0.14, 0.0],
	["varrowhold_night", "calloway", Vector2(9, 24), Vector2(9, 0), 0.08, 0.0], ["lanmere_night", "vos", Vector2(27.5, -11.5), Vector2(8, -14), 0.05, 0.0]]
var g


func _ready() -> void:
	g = get_parent()
	var out := OS.get_environment("SHOTS_DIR"); var only := OS.get_environment("YC_SHOTS").split(",", false)
	if out == "": out = ProjectSettings.globalize_path("user://shots")
	DirAccess.make_dir_recursive_absolute(out)
	RenderingServer.render_loop_enabled = false   # drawn only for the picture itself: a frame takes seconds without a graphics card
	await _wait(5)
	if OS.get_environment("SHOTS_QUALITY") != "": Settings.S["quality"] = OS.get_environment("SHOTS_QUALITY"); Settings.apply(g)
	Saves.delete_slot(4); g.new_game(4)
	await _wait(5)
	var p = g.player; var here := ""; var cam: Camera3D = null
	for S: Array in SHOTS + EXTRA:
		if (only.is_empty() and S in EXTRA) or (not only.is_empty() and not S[0] in only): continue
		var c := YornWar.at(S[1]); var a: Vector2 = c + S[2]; var b: Vector2 = c + S[3]
		if here != S[1]:
			here = S[1]; g.enter_wild(a); g.wild.stream(c.x, c.y, true)
			if g.hud: g.hud.visible = false
			g.sky.force_wx = "clear"
			for i in 600:
				await get_tree().process_frame
				if YornCity._live.has(here) and YornCity._live[here].L.is_empty(): break
			print("BUILT ", here, " ", Time.get_ticks_msec() / 1000.0); _planes(YornCity._live[here].n)
		g.sky.tod = 0.66 if S[0].ends_with("night") else 0.14   # (ten in the evening, half past nine in the morning)
		p.x = a.x; p.z = a.y; p.pitch = S[4]; p.yaw = atan2(-(b.x - a.x), -(b.y - a.y))
		if S[5] > 0.0:
			cam = Camera3D.new(); cam.position = Vector3(a.x, S[5], a.y); cam.rotation = Vector3(S[4], p.yaw, 0); cam.fov = 70; cam.far = 400; g.add_child(cam); cam.make_current()
		await _wait(40)
		RenderingServer.render_loop_enabled = true
		for i in 4: g.view_model.scale = Vector3.ONE * 0.001; await _wait(1)   # (your hand out of the picture)
		var img := get_viewport().get_texture().get_image()
		img.save_png(out.path_join(S[0] + ".png")); print("SHOT %s %.1f: %d draws, %d k triangles" % [S[0], Time.get_ticks_msec() / 1000.0, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1000])
		RenderingServer.render_loop_enabled = false
		if cam != null: cam.queue_free(); cam = null
	print("YORNCITYSHOTS DONE")
	get_tree().quit()


## no two faces in one plane, among what is drawn many at once as well (--yorncitytest asks the rest: without a graphics card
## nobody remembers where those stand)
func _planes(n: Node3D) -> void:
	var Z = load("res://tests/zfighttest.gd").new(); Z.g = g; var L: Array = Z.boxes(n)
	for mi: MultiMeshInstance3D in n.find_children("*", "MultiMeshInstance3D", true, false):
		var flat := mi.multimesh.mesh is PlaneMesh
		if not (flat or mi.multimesh.mesh is BoxMesh): continue
		for i in mi.multimesh.instance_count:
			var X := mi.global_transform * mi.multimesh.get_instance_transform(i); var ab := X * mi.multimesh.mesh.get_aabb()
			if [X.basis.x, X.basis.y, X.basis.z].all(func(a: Vector3) -> bool: return a.normalized().abs()[a.abs().max_axis_index()] > 0.9999):
				L.append({"ab": ab, "n": "%s of many at %s size %s" % [mi.multimesh.mesh.get_class(), ab.get_center(), ab.size], "m": mi.material_override.get_instance_id() if mi.material_override else 0, "flat": flat, "up": Vector3.UP, "two": false})
	var F: Array = Z.fights(L); print("PLANES %d pieces, %d pairs share one" % [L.size(), F.size()])
	for f: Array in F.slice(0, 12): print("  ", f[0].n, " <> ", f[1].n, " ", f[5], " m2 at ", f[6])
	Z.free()


func _wait(n: int) -> void:
	for i in n: await get_tree().process_frame
