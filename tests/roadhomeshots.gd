extends Node
## Pictures of a road town's walk-in houses (task 59, package C), for checking them: the square by day, the inn's room,
## a home at night with its folk in bed and at the table, and a kingdom's market row. Needs a real display:
##   SHOTS_DIR=/tmp/x xvfb-run -a -s "-screen 0 1280x800x24" godot --path . --rendering-driver vulkan --resolution 1280x800 -- --roadhomeshots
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
	await _wait(5)
	g.enter_wild()
	await _wait(10)
	if g.hud: g.hud.visible = false
	var p = g.player
	var T: Dictionary = Realms.towns[0]
	if g.sky: g.sky.tod = 0.12; g.sky.force_wx = "clear"
	p.x = T.x + 0.5; p.z = T.z + 3.0
	await _wait(30)
	g.roads.tick(0.1)
	var L: Array = Roads.plans[T.id]
	# the square by day, looking north at the inn and the Trinketsmith
	_look(p, Vector2(T.x - 2.0, T.z + 4.0), Vector2(T.x - 4.0, T.z - 12.0), -0.05)
	await _wait(60)
	_shot("road_square")
	# inside the inn, from by the door
	var IP: Dictionary = L[0]
	_look(p, Roads.at_in(IP, 0.8, 0.6), Roads.at_in(IP, -1.0, 4.5), -0.18)
	await _wait(60)
	_shot("road_inn")
	# a home at night: in bed, and one at the table before bed
	g.sky.tod = (21.0 - 6.0) / 24.0
	for i in 900: g.roads._crowds(0.1)
	var HP: Dictionary = L[4]
	_look(p, Roads.at_in(HP, 1.6, 0.35), Roads.at_in(HP, -0.8, 4.0), -0.3)
	await _wait(60)
	_shot("road_home_evening")
	g.sky.tod = (23.0 - 6.0) / 24.0
	for i in 100: g.roads._crowds(0.1)
	await _wait(30)
	_shot("road_home_night")
	# a kingdom's market row by day
	g.sky.tod = 0.12
	var kid := ""
	for id in Realms.K:
		if not Realms.K[id].get("home", false): kid = id; break
	var K: Dictionary = Realms.K[kid]
	p.x = K.x + 0.5; p.z = K.z + 24.0
	await _wait(30)
	g.roads.tick(0.1)
	_look(p, Vector2(K.x - 1.0, K.z + 22.5), Vector2(K.x - 9.0, K.z + 29.0), -0.08)
	await _wait(60)
	_shot("road_market")
	print("ROADHOMESHOTS DONE")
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
