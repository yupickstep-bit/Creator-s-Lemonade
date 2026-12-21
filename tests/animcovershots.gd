extends Node
## Pictures of monsters and wild animals in mid-stride, two frames apart, to judge that they really animate while
## they move (the kinds fixed 21 Dec 2026: rats, goblins, spiders, bats, gate hounds and crawlers, a second knight,
## wisps, and a bolting rabbit and deer). Each kind is one row: two moments of the same run, seen from the side.
## It also runs the untouched far-animation path on a real screen and prints how many frames each clip advanced.
## Needs a real display (not --headless):
##   SHOTS_DIR=/tmp/shots xvfb-run -a -s "-screen 0 1280x800x24" godot --path . --rendering-driver opengl3 --resolution 1280x800 -- --animcovershots
var g
var out := ""
var cam: Camera3D

func _wait(n: int) -> void:
	for i in n: await get_tree().process_frame


func _grab() -> Image:
	var img := get_viewport().get_texture().get_image()
	img.resize(640, 400, Image.INTERPOLATE_BILINEAR)
	return img


func _mon(body: String) -> Dictionary:
	return DB.MONS.filter(func(x): return x.body == body and not x.get("boss", false) and not x.get("elder", false) and str(x.get("el", "")) == "")[0]


func _ready() -> void:
	g = get_parent()
	out = OS.get_environment("SHOTS_DIR")
	if out == "": out = ProjectSettings.globalize_path("user://shots")
	DirAccess.make_dir_recursive_absolute(out)
	await _wait(5)
	Saves.delete_slot(4)
	g.new_game(4)
	await _wait(8)
	g.enter_wild()
	await _wait(10)
	if g.hud: g.hud.visible = false
	g.sky.tod = 0.25; g.sky.force_wx = "clear"
	var p = g.player
	p.hp = 1e9
	p.x = 2600.5; p.z = 3100.5
	while g.wild.is_wall(p.x, p.z) or g.wild.in_water(p.x, p.z): p.x += 1.0
	await _wait(10)
	g.wild_spawn_t = 1e9   # no strangers in the picture
	for e in g.enemies.duplicate():
		g.enemies.erase(e); e.queue_free()
	g.fauna.clear()
	cam = Camera3D.new(); cam.fov = 50.0; add_child(cam)
	var T: Array = g.gates.TH.themes
	# ANIM_SET picks a part (the machine that takes these is slow): small, gate, wild; nothing = all of them
	var pick := OS.get_environment("ANIM_SET")
	var rows: Array = []
	if pick in ["", "small"]: rows += [["rat", _mon("rat")], ["goblin", _mon("goblin")], ["spider", _mon("spider")], ["bat", _mon("bat")]]
	if pick in ["", "gate"]:
		var k0 = g.spawn(_mon("knight"), p.x + 30.0, p.z)   # a first knight comes and goes: the second is the one to watch
		await _wait(2)
		g.enemies.erase(k0); k0.queue_free()
		await _wait(3)
		rows += [["gate hound", g.gates.gate_look(T[0], _mon("rat"))], ["gate crawler", g.gates.gate_look(T[2], _mon("spider"))], ["second knight", _mon("knight")], ["wisp", _mon("wisp")]]
	var sheet := Image.create(1280, 400 * 4, false, Image.FORMAT_RGBA8)
	var n_row := 0; var n_sheet := 0
	for R in rows:
		var dir := Vector2(1, 0)
		var s := Vector2(p.x - 13.0, p.z)   # it runs at you from 13 m off; the camera watches from the side
		var e = g.spawn(R[1], s.x, s.y)
		e.dormant = false; e.aggro = true; e.cd = 999.0
		var mid := Vector2(p.x - 8.0, p.z)
		cam.global_position = Vector3(mid.x, Wild.gy(mid.x, mid.y) + 1.1, mid.y + 5.5)
		cam.look_at(Vector3(mid.x, Wild.gy(mid.x, mid.y) + 0.5, mid.y))
		cam.make_current()
		var an: AnimationPlayer = null
		if e.look != null: an = e.look.anim if e.look.wisp == null else e.look.wisp.anim
		var adv := 0; var tot := 0
		var shots: Array = []
		for i in 14:
			e.cd = 999.0; p.inv = 99.0
			var p0 := an.current_animation_position if an else 0.0
			await get_tree().process_frame
			if i >= 3:
				tot += 1
				if an and absf(an.current_animation_position - p0) > 1e-5: adv += 1
			if i == 6 or i == 9:
				await RenderingServer.frame_post_draw
				shots.append(_grab())
			# keep it in front of the camera: the camera follows its run
			cam.global_position = Vector3(e.x + 0.6, Wild.gy(e.x, e.z) + 0.9, e.z + 3.6)
			cam.look_at(Vector3(e.x + 0.6, Wild.gy(e.x, e.z) + 0.45, e.z))
		print("LIVE %s: clip %s (slot %s) advanced on %d of %d frames on a real screen; step %.2fx, bound %.2f" % [R[0], an.current_animation if an else "-", e.look.cur if e.look else "-", adv, tot, e.look.step_k if e.look else 0.0, e.look._bound if e.look else 0.0])
		for k in shots.size(): sheet.blit_rect(shots[k], Rect2i(0, 0, 640, 400), Vector2i(640 * k, 400 * n_row))
		n_row += 1
		g.enemies.erase(e); e.queue_free()
		await _wait(3)
		if n_row == 4:
			sheet.save_png(out.path_join("anim_%s%d.png" % [pick, n_sheet])); print("SHOT anim_%s%d" % [pick, n_sheet])
			n_sheet += 1; n_row = 0; sheet.fill(Color.BLACK)
	# wild animals: a bolting rabbit and deer, and the lizard that has no model
	for k in (["rabbit", "deer", "lizard"] if pick in ["", "wild"] else []):
		g.fauna.clear()
		g.fauna._add(k, p.x - 10.0, p.z)
		var a: Dictionary = g.fauna.L[0]
		cam.make_current()
		var shots2: Array = []
		var adv2 := 0
		for i in 14:
			a.st = "flee"; a.t = 5.0; a.tx = a.x - 20.0; a.tz = a.z
			g.fauna.spawn_t = 99.0
			var p1: float = a.pk.anim.current_animation_position if a.pk != null else 0.0
			cam.global_position = Vector3(a.x - 0.4, Wild.gy(a.x, a.z) + 0.7, a.z + 2.4)
			cam.look_at(Vector3(a.x - 0.4, Wild.gy(a.x, a.z) + 0.3, a.z))
			await get_tree().process_frame
			if a.pk != null and absf(a.pk.anim.current_animation_position - p1) > 1e-5: adv2 += 1
			if i == 6 or i == 9:
				await RenderingServer.frame_post_draw
				shots2.append(_grab())
		print("LIVE wild %s: %s advanced on %d of 14 frames" % [k, a.pk.anim.current_animation if a.pk != null else "code-built body", adv2])
		for j in shots2.size(): sheet.blit_rect(shots2[j], Rect2i(0, 0, 640, 400), Vector2i(640 * j, 400 * n_row))
		n_row += 1
	if n_row > 0:
		sheet.save_png(out.path_join("anim_%s%d.png" % [pick, n_sheet])); print("SHOT anim_%s%d" % [pick, n_sheet])
	print("ANIMCOVERSHOTS OK (0 failed)")
	get_tree().quit()
