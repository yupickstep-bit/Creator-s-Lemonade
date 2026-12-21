extends Node
## Pictures for judging Aldmoor by eye, with the game's real renderer (walking out of the keep, its forecourt and bailey,
## the plaza, the walk-in buildings, the corner towers, homes at night, the eleven marks). Needs a display:
##   SHOTS_DIR=/tmp/x xvfb-run -a -s "-screen 0 1280x800x24" godot --path . --rendering-driver vulkan --resolution 1280x800 -- --townshots
## TOWN_SHOTS=<name starts, comma separated> takes only those (wild = a road town and a kingdom); TOWN_WAIT=<frames> settles
## longer before each picture.
var g
var out := ""
var only: Array = []
var wait_n := 18

## [name, place ("" = the streets by day, "night" = the streets at 23:00, "kings" = inside the Old Kings' Hall, "marks" =
## round the rune stone), where you stand (x, z), what you look at (x, y, z)]. Aldmoor is 80x80 (AldmoorMap).
const SHOTS := [
	["keep_walk_out", "", Vector2(65.0, 31.4), Vector3(65.0, 1.3, 42.0)],
	["keep_doors_in", "", Vector2(65.0, 20.0), Vector3(65.0, 1.8, 30.0)],
	["in_keep", "", Vector2(65.0, 26.0), Vector3(65.0, 2.2, 6.0)],
	["forecourt", "", Vector2(59.0, 37.5), Vector3(65.0, 3.0, 28.5)],
	["forecourt_far", "", Vector2(62.0, 46.0), Vector3(65.0, 4.5, 28.0)],
	["bailey_arch", "", Vector2(46.0, 40.5), Vector3(54.0, 2.4, 40.5)],
	["plaza", "", Vector2(31.0, 49.0), Vector3(40.5, 1.6, 40.0)],
	["plaza_north", "", Vector2(40.5, 47.0), Vector3(40.5, 2.0, 30.0)],
	["gate_far", "", Vector2(13.0, 40.5), Vector3(3.0, 3.0, 40.5)],
	["works_row", "", Vector2(12.0, 40.5), Vector3(14.0, 1.6, 35.0)],
	["market_row", "", Vector2(20.5, 9.5), Vector3(22.0, 1.6, 4.6)],
	["kings_far", "", Vector2(34.5, 9.0), Vector3(34.5, 1.8, 3.0)],
	["hall_out", "", Vector2(65.0, 51.3), Vector3(65.0, 1.6, 56.0)],
	["in_hall", "", Vector2(65.0, 57.0), Vector3(65.0, 1.4, 72.0)],
	["lemon_out", "", Vector2(41.0, 58.5), Vector3(41.0, 1.6, 63.0)],
	["in_lemon", "", Vector2(41.0, 64.5), Vector3(41.0, 1.3, 72.0)],
	["house_out", "", Vector2(16.5, 61.6), Vector3(21.0, 1.6, 65.0)],
	["stairs_door", "", Vector2(45.5, 48.0), Vector3(45.5, 0.6, 53.0)],
	["tower_nw", "", Vector2(11.0, 9.0), Vector3(2.5, 6.0, 2.5)],
	["tower_sw", "", Vector2(11.0, 71.0), Vector3(2.5, 6.0, 77.5)],
	["home_night", "night", Vector2(12.0, 58.4), Vector3(17.5, 0.6, 53.5)],
	["home_night_2", "night", Vector2(17.5, 23.0), Vector3(17.5, 0.6, 28.4)],
	["street_night", "night", Vector2(31.0, 49.0), Vector3(40.5, 1.6, 40.0)],
	["in_kings", "kings", Vector2(20.2, 33.2), Vector3(20.0, 1.4, 37.0)],
	["marks_n", "marks", Vector2(0.3, -2.6), Vector3(0, 0.0, 0)],
	["marks_far", "marks", Vector2(-3.2, 4.2), Vector3(0, 0.2, 0)],
]


func _ready() -> void:
	g = get_parent()
	out = OS.get_environment("SHOTS_DIR")
	if out == "": out = ProjectSettings.globalize_path("user://shots")
	DirAccess.make_dir_recursive_absolute(out)
	for s in OS.get_environment("TOWN_SHOTS").split(",", false): only.append(s.strip_edges())
	if OS.get_environment("TOWN_WAIT") != "": wait_n = int(OS.get_environment("TOWN_WAIT"))
	await _wait(5)
	Saves.delete_slot(4)
	g.new_game(4)
	Settings.S["time"] = 0.4
	Aldmoor.rh(g).tier = 2   # a Townhouse on your plot
	g.lemon.S().seen = true   # no first-visit pages over the pictures
	await _wait(10)
	if g.hud: g.hud.visible = false
	var now := "?"
	for s in SHOTS:
		var nm: String = s[0]
		if not only.is_empty() and not only.any(func(o): return nm.begins_with(o)): continue
		var place: String = s[1]
		var from: Vector2 = s[2]; var at: Vector3 = s[3]
		var want := "" if place == "marks" else place
		if want != now:
			g.sky.tod = (23.0 - 6.0) / 24.0 if want == "night" else (10.0 - 6.0) / 24.0
			g.enter_town(false)
			if want == "kings": g.town.go_inside(want)
			now = want
			await _wait(6)
		if place == "marks":
			var mk: Array = g.town.stations.filter(func(q): return q.key == "dv:marks")
			if mk.is_empty(): continue
			from += Vector2(mk[0].x, mk[0].z); at += Vector3(mk[0].x, 0, mk[0].z)
			print("  the rune stone's turn at %s: %.4f rad" % [nm, mk[0].node.rotation.y])   # a statue: always 0
		var p = g.player
		p.x = from.x; p.z = from.y
		var d := at - Vector3(from.x, Player.EYE, from.y)
		p.yaw = atan2(-d.x, -d.z); p.pitch = atan2(d.y, Vector2(d.x, d.z).length())
		for i in wait_n:   # hold still while doors swing and people settle
			p.x = from.x; p.z = from.y
			await _wait(1)
		await _shot(nm)
	await _wild_shots()
	Saves.delete_slot(4)
	print("TOWNSHOTS DONE ", out)
	get_tree().quit()


## a road town's and a kingdom's shop doors (names wild_*): each from across the street, close on its sill, and
## from inside looking at the floor by the doorway
func _wild_shots() -> void:
	if not only.is_empty() and not only.any(func(o): return o.begins_with("wild")): return
	g.enter_wild()
	await _wait(10)
	var p = g.player
	var RT: Dictionary = Realms.towns[0]
	p.x = RT.x + 0.5; p.z = RT.z + 2.5
	await _wait(20)
	g.roads.tick(0.1)
	await _doors_of(g.roads.stations.filter(func(q): return q.get("town", "") == RT.id), "wild_road", 1)
	await _look("wild_road_street", Vector2(RT.x + 0.5, RT.z + 2.5), Vector3(RT.x + 6.0, 1.5, RT.z - 3.0))
	var kid := ""
	for id in Realms.K:
		if not Realms.K[id].get("home", false): kid = id; break
	var K: Dictionary = Realms.K[kid]
	p.x = K.x + 0.5; p.z = K.z + 0.5
	await _wait(30)
	g.realm_world.tick(0.1); g.roads.tick(0.1)
	await _doors_of(g.realm_world.stations.filter(func(q): return q.realm == kid and q.get("room") is Rect2), "wild_king", 1)
	await _doors_of(g.roads.stations.filter(func(q): return q.get("town", "") == "m:" + kid), "wild_market", 1)
	await _look("wild_king_plaza", Vector2(K.x + 0.5, K.z + 7.5), Vector3(K.x + 0.5, 0.0, K.z + 0.5))
	await _look("wild_king_street", Vector2(K.x + 8.5, K.z + 0.5), Vector3(K.x + 20.5, 0.3, K.z + 0.9))
	await _look("wild_king_gate", Vector2(K.x + 0.5, K.z + 14.0), Vector3(K.x + 0.5, 2.2, K.z + 22.5))
	await _look("wild_king_wall", Vector2(K.x + 12.0, K.z + 16.0), Vector3(K.x + 21.5, 2.5, K.z + 21.5))


func _doors_of(sts: Array, tag: String, most: int) -> void:
	var k := 0
	for q in sts:
		if k >= most or not (q.get("room") is Rect2): continue
		var room: Rect2 = q.room
		var h := room.grow(1.0)
		var door := Vector2.INF; var nv := Vector2.ZERO
		for j in range(floori(h.position.y), floori(h.end.y)):
			for i in range(floori(h.position.x), floori(h.end.x)):
				var e := Vector2(-1.0 if i == floori(h.position.x) else (1.0 if i == floori(h.end.x) - 1 else 0.0), -1.0 if j == floori(h.position.y) else (1.0 if j == floori(h.end.y) - 1 else 0.0))
				if e != Vector2.ZERO and (e.x == 0.0 or e.y == 0.0) and not g.dun.is_wall(i + 0.5, j + 0.5): door = Vector2(i + 0.5, j + 0.5); nv = e
		if door == Vector2.INF: continue
		var side := Vector2(-nv.y, nv.x)
		var gy := Wild.gy(door.x, door.y)
		await _look("%s%d_far" % [tag, k], door + nv * 5.5 + side * 0.8, Vector3(door.x, gy + 1.4, door.y))
		await _look("%s%d_sill" % [tag, k], door + nv * 1.9 + side * 0.4, Vector3(door.x, gy + 0.0, door.y))
		await _look("%s%d_in" % [tag, k], door - nv * 1.3, Vector3(door.x - nv.x * 2.6 + side.x * 1.2, gy + 0.2, door.y - nv.y * 2.6 + side.y * 1.2))
		k += 1


func _look(nm: String, from: Vector2, at: Vector3) -> void:
	if not only.is_empty() and not only.any(func(o): return nm.begins_with(o)): return
	var p = g.player
	var d := at - Vector3(from.x, Wild.gy(from.x, from.y) + Player.EYE, from.y)
	for i in wait_n:
		p.x = from.x; p.z = from.y
		p.yaw = atan2(-d.x, -d.z); p.pitch = atan2(d.y, Vector2(d.x, d.z).length())
		await _wait(1)
	await _shot(nm)


func _wait(n: int) -> void:
	for i in n:
		g.player.hp = g.player.max_hp
		if g.view_model: g.view_model.scale = Vector3.ONE * 0.0001   # your own arms out of the picture
		await get_tree().process_frame


func _shot(nm: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out.path_join("town_" + nm + ".png"))
	print("shot " + nm)
