extends Node
## Pictures of one walk-in house from the shared kit (scripts/interiors.gd), for checking it: the street front, the way in
## with the leaf open, and the room from inside. Needs a real display (not --headless):
##   SHOTS_DIR=/tmp/x xvfb-run -a -s "-screen 0 1280x800x24" godot --path . --rendering-driver vulkan --resolution 1280x800 -- --interiorshots
var g
var out := ""


func _ready() -> void:
	g = get_parent()
	out = OS.get_environment("SHOTS_DIR")
	if out == "": out = ProjectSettings.globalize_path("user://shots")
	DirAccess.make_dir_recursive_absolute(out)
	var q := OS.get_environment("SHOTS_QUALITY")
	if q != "":
		Settings.S["quality"] = q; Settings.apply(g)
	await _wait(5)
	Saves.delete_slot(4)
	g.new_game(4)
	await _wait(5)
	g.enter_wild()
	await _wait(20)
	if g.hud: g.hud.visible = false
	if g.sky: g.sky.tod = 0.12; g.sky.force_wx = "clear"
	var W: Wild = g.wild
	var at := Vector2.INF
	for k in range(40, 160):   # clear of Lower Aldmoor's houses outside the gate
		var c := Vector2(floorf(W.gate.x) - 8.0 - k, floorf(W.gate.y) - 3.0)
		var free := true
		for j in range(-2, 12):
			for i in range(-2, 10):
				if W.tile_wall(floori(c.x) + i, floori(c.y) + j) or W.in_water(c.x + i, c.y + j): free = false
		if free: at = c; break
	if at == Vector2.INF: at = Vector2(W.gate.x - 20.0, W.gate.y)
	var P := Interiors.plan("shots:home", at.x, at.y, 7.0, 6.0, "s", {"t": 0.3, "set": "home", "beds": 1, "seed": 5})
	for b in Interiors.boxes(P): Interiors.add_box(Interiors.wild, Wild.WSIZE, b)
	Interiors._add_room(P, true)
	var cw: Vector2 = (P.rect as Rect2).get_center()
	var par := Node3D.new(); g.add_child(par)
	var H: Dictionary = Interiors.shell(par, P, Wild.gy(cw.x, cw.y), {"wall": Color("#d8cbb0"), "roof": Color("#8a3a22")})
	Interiors.add("shots", H)
	var p = g.player
	var nv: Vector2 = P.nv
	var outp: Vector2 = (P.door as Vector2) + nv * 8.0 + (P.u as Vector2) * 2.5
	_look(p, outp, cw, -0.1)
	await _wait(40)
	_shot("interior_street")
	var dp: Vector2 = (P.door as Vector2) + nv * 1.6
	_look(p, dp, cw - nv * 2.0, -0.12)
	await _wait(40)
	_shot("interior_doorway")
	var inp: Vector2 = (P["in"] as Vector2) + (P.u as Vector2) * 0.4
	_look(p, inp, cw - nv * 2.4 + (P.u as Vector2) * 0.5, -0.25)
	await _wait(40)
	_shot("interior_room")
	_look(p, cw - nv * 1.2 - (P.u as Vector2) * 1.6, P.door, -0.05)
	await _wait(40)
	_shot("interior_back_to_door")
	print("INTERIORSHOTS DONE")
	get_tree().quit()


func _look(p, from: Vector2, to: Vector2, pitch: float) -> void:
	p.x = from.x; p.z = from.y; p.pitch = pitch
	p.yaw = atan2(-(to.x - from.x), -(to.y - from.y))


func _wait(n: int) -> void:
	for i in n: await get_tree().process_frame


func _shot(name: String) -> void:
	var img := get_viewport().get_texture().get_image()
	img.save_png(out.path_join(name + ".png"))
	print("SHOT ", name)
