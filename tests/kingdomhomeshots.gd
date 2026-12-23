extends Node
## Pictures of a kingdom's walk-in houses and camps (task 59, package D), for checking them: the plaza looking at the great
## hall and the ruler's dais, inside the great hall, the weaver's home at night, a big corner tower, and a Shattered
## warcamp's pavilion. Needs a real display:
##   SHOTS_DIR=/tmp/x xvfb-run -a -s "-screen 0 1280x800x24" godot --path . --rendering-driver vulkan --resolution 1280x800 -- --kingdomhomeshots
## KH_SHOTS=<names, comma separated> takes only those (software Vulkan is slow: several minutes a picture).
var g
var out := ""
var only: PackedStringArray = []


func _ready() -> void:
	g = get_parent()
	out = OS.get_environment("SHOTS_DIR")
	if out == "": out = ProjectSettings.globalize_path("user://shots")
	DirAccess.make_dir_recursive_absolute(out)
	var want := OS.get_environment("KH_SHOTS")
	if want != "": only = want.split(",")
	await _wait(5)
	Saves.delete_slot(4)
	g.new_game(4)
	await _wait(5)
	g.enter_wild()
	await _wait(10)
	if g.hud: g.hud.visible = false
	var p = g.player
	var kid := ""
	for id in Realms.K:
		if not Realms.K[id].get("home", false): kid = id; break
	var K: Dictionary = Realms.K[kid]
	var x0: float = float(K.x0); var z0: float = float(K.z0)
	if g.sky: g.sky.tod = 0.14; g.sky.force_wx = "clear"
	p.x = K.x + 0.5; p.z = K.z + 3.0
	g.wild.stream(p.x, p.z, true)
	await _wait(40)
	g.realm_world.tick(0.1); g.roads.tick(0.1)
	var L: Array = RealmWorld.plans[kid]
	# the plaza, looking north at the great hall and the ruler on the dais
	if _want("kingdom_hall_front"):
		_look(p, Vector2(K.x - 3.0, z0 + 24.0), Vector2(K.x + 0.5, z0 + 6.0), 0.02)
		await _wait(60)
		_shot("kingdom_hall_front")
	# inside the great hall, from by the doors toward the throne
	var HP: Dictionary = L[0]
	if _want("kingdom_hall_inside"):
		_look(p, Roads.at_in(HP, -1.4, 0.5), Roads.at_in(HP, 0.4, 6.5), -0.1)
		await _wait(60)
		_shot("kingdom_hall_inside")
	# the weaver's home in the evening, folk at home
	if _want("kingdom_weaver_evening"):
		g.sky.tod = (20.0 - 6.0) / 24.0
		for i in 900: g.roads._crowds(0.1)
		var WP: Dictionary = L[2]
		_look(p, Roads.at_in(WP, 1.4, 0.4), Roads.at_in(WP, -0.8, 5.5), -0.3)
		await _wait(60)
		_shot("kingdom_weaver_evening")
	# a big corner tower, from inside the walls
	if _want("kingdom_tower"):
		g.sky.tod = 0.14
		_look(p, Vector2(x0 + 9.0, z0 + 8.0), Vector2(x0 + 0.5, z0 + 0.5), 0.12)
		await _wait(60)
		_shot("kingdom_tower")
	# an outpost's pavilion in the Yornlands
	if _want("camp_pavilion"):
		var C: Dictionary = Realms.camps[1]
		var PV: Dictionary = Shattered.plans["c:" + str(C.id)]
		var at: Vector2 = (PV.out as Vector2) + (PV.nv as Vector2) * 4.5 + (PV.u as Vector2) * 2.5
		p.x = at.x; p.z = at.y
		g.wild.stream(p.x, p.z, true)
		await _wait(60)
		_look(p, at, PV["in"], -0.05)
		await _wait(60)
		_shot("camp_pavilion")
	print("KINGDOMHOMESHOTS DONE")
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
