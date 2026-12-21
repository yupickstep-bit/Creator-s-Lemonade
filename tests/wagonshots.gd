extends Node
## Pictures for the wagons job: a coach post with its coachmaster, a kingdom's trade wagon on the road, an Old Line halt
## (turntable, cart, platform, its board, track). WAGON_ONLY=<post|road|halt> takes one.
##   SHOTS_DIR=/tmp/x xvfb-run -a -s "-screen 0 1280x800x24" godot --path . --rendering-driver vulkan --resolution 1280x800 -- --wagonshots
var g
var out := ""

func _ready() -> void:
	g = get_parent()
	out = OS.get_environment("SHOTS_DIR")
	if out == "": out = ProjectSettings.globalize_path("user://shots")
	DirAccess.make_dir_recursive_absolute(out)
	await _wait(5)
	Saves.delete_slot(4)
	g.new_game(4)
	Settings.S["time"] = 0.4
	await _wait(20)
	g.enter_wild()
	await _wait(20)
	var TR: Transport = g.transport
	var only := OS.get_environment("WAGON_ONLY")
	# the coach post and its coachmaster
	var P: Dictionary = TR.post_by_id("aldmoor")
	if only == "" or only == "post": await _post(P)
	if only == "" or only == "road": await _road()
	if only == "" or only == "halt": await _halt(P)
	print("WAGONSHOTS DONE")
	g.get_tree().quit()


func _post(P: Dictionary) -> void:
	var p = g.player; var TR: Transport = g.transport
	p.x = P.x + 1.5; p.z = P.z + 6.5; TR.t = 0.0
	await _wait(30)
	_look(P.cx + 0.6, P.cz, -0.12)
	await _wait(60)
	await _shot("wagon_post")


func _road() -> void:
	var p = g.player
	p.x = Realms.KX - 50.0; p.z = Realms.KZ + 22.0
	g.wild.stream(p.x, p.z, true)
	await _wait(20)
	var w = g.roads.wagon_spawn(Vector2(p.x, p.z))
	if w != null:
		w.amb = false
		for i in 20: g.roads._wagon_step(w, 0.1)
		var side := Vector2(-sin(w.hd), cos(w.hd))
		p.x = w.x + side.x * 6.5 + cos(w.hd) * 2.0; p.z = w.z + side.y * 6.5 + sin(w.hd) * 2.0
		_look(w.x + cos(w.hd) * 0.8, w.z + sin(w.hd) * 0.8, -0.1)
		await _wait(50)
		await _shot("wagon_road")


func _halt(P: Dictionary) -> void:
	var p = g.player; var TR: Transport = g.transport
	var mv = p.mv; var SS: float = Move.SITE_K["rail"][0]
	var found = null
	var ci := floori(P.x / SS); var cj := floori(P.z / SS)
	for r in 4:
		for sj in range(cj - r, cj + r + 1):
			for si in range(ci - r, ci + r + 1):
				var s = mv.site_at("rail", si, sj) if found == null else null
				if s != null and not g.wild.in_water(s.x, s.z): found = s
		if found != null: break
	if found != null:
		p.x = found.x; p.z = found.z + 8.0
		g.wild.stream(p.x, p.z, true)
		TR.t = 0.0
		await _wait(30)
		var A = TR.sites.filter(func(a): return a.key == found.key)
		var hl = A[0].node.get_node_or_null("halt") if not A.is_empty() else null
		if hl != null:   # stand off the platform's corner, looking at the turntable and cart
			var d := Vector2(hl.position.x, hl.position.z).normalized()
			var side2 := Vector2(-d.y, d.x)
			p.x = found.x + d.x * 5.5 + side2.x * 4.0; p.z = found.z + d.y * 5.5 + side2.y * 4.0
		_look(found.x, found.z, -0.22)
		await _wait(60)
		await _shot("wagon_halt")


func _look(tx: float, tz: float, pitch: float) -> void:
	g.player.yaw = atan2(g.player.x - tx, g.player.z - tz); g.player.pitch = pitch


func _wait(n: int) -> void:
	for i in n:
		g.player.hp = g.player.max_hp
		for e in g.enemies: e.dormant = true
		await get_tree().process_frame

func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out.path_join(name + ".png"))
	print("shot " + name)
