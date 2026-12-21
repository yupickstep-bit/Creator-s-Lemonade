extends Node
## Pictures of Lower Aldmoor's walk-in houses (task 59, package B), for checking them: the street from the road, inside
## the Gatehouse Rest with Old Maren at her bar, and a cottage at night with its folk asleep. Needs a real display:
##   SHOTS_DIR=/tmp/x xvfb-run -a -s "-screen 0 1280x800x24" godot --path . --rendering-driver vulkan --resolution 1280x800 -- --lowershots
## LOW_SHOTS=<names, comma separated> takes only those (software Vulkan is slow: several minutes a picture).
var g
var out := ""
var only: PackedStringArray = []


func _ready() -> void:
	g = get_parent()
	out = OS.get_environment("SHOTS_DIR")
	if out == "": out = ProjectSettings.globalize_path("user://shots")
	DirAccess.make_dir_recursive_absolute(out)
	var want := OS.get_environment("LOW_SHOTS")
	if want != "": only = want.split(",")
	await _wait(5)
	Saves.delete_slot(4)
	g.new_game(4)
	await _wait(5)
	g.enter_wild()
	await _wait(10)
	if g.hud: g.hud.visible = false
	var p = g.player
	var L := Aldmoor.low_at(g)
	if g.sky: g.sky.tod = 0.2; g.sky.force_wx = "clear"
	p.x = L.x - 20.0; p.z = L.y
	g.wild.stream(p.x, p.z, true)
	await _wait(40)
	for i in 20: Aldmoor.low_tick(g, 0.5)
	# the street, from the road, looking west along both rows
	if _want("lower_street"):
		_look(p, Vector2(L.x + 1.0, L.y + 0.5), Vector2(L.x - 30.0, L.y - 2.0), 0.02)
		await _wait(60)
		_shot("lower_street")
	# inside the Gatehouse Rest, from by the door
	var P0: Dictionary = Aldmoor.low_plans[0]
	if _want("lower_rest_inside"):
		_look(p, Roads.at_in(P0, 0.6, 0.4), Roads.at_in(P0, -0.4, 5.0), -0.18)
		await _wait(60)
		_shot("lower_rest_inside")
	# a cottage at night, its two asleep on their pallets
	if _want("lower_cottage_night"):
		g.sky.tod = (23.0 - 6.0) / 24.0
		for i in 400: Aldmoor.low_tick(g, 0.1)
		var P1: Dictionary = Aldmoor.low_plans[4]
		_look(p, Roads.at_in(P1, 0.5, 0.4), Roads.at_in(P1, -0.5, 4.5), -0.3)
		await _wait(60)
		_shot("lower_cottage_night")
	print("LOWERSHOTS DONE")
	get_tree().quit()


func _want(name: String) -> bool:
	return only.is_empty() or only.has(name)


func _look(p, from: Vector2, to: Vector2, pitch: float) -> void:
	p.x = from.x; p.z = from.y; p.pitch = pitch
	p.yaw = atan2(-(to.x - from.x), -(to.y - from.y))


func _wait(n: int) -> void:
	for i in n: await get_tree().process_frame


func _shot(name: String) -> void:
	var img := get_viewport().get_texture().get_image()
	img.save_png(out.path_join(name + ".png"))
	print("SHOT ", name)
