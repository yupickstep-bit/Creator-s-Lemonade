extends Node
## Pictures for judging Aldmoor by eye, with the game's real renderer (the castle forecourt, every big door open from
## outside and from inside, the stair area, the eleven marks, the plaza, wall joins). Needs a display:
##   SHOTS_DIR=/tmp/x xvfb-run -a -s "-screen 0 1280x800x24" godot --path . --rendering-driver vulkan --resolution 1280x800 -- --townshots
## TOWN_SHOTS=<name starts, comma separated> takes only those (wild = a road town and a kingdom); TOWN_WAIT=<frames> settles
## longer before each picture.
var g
var out := ""
var only: Array = []
var wait_n := 18

## [name, place ("" = the streets, or the building you are inside), where you stand (x, z), what you look at (x, y, z)]
const SHOTS := [
	["castle_out", "out:castle", Vector2.ZERO, Vector3.ZERO],
	["castle_far", "", Vector2(28.6, 14.5), Vector3(37.0, 2.8, 14.5)],
	["castle_open", "", Vector2(33.3, 14.5), Vector3(37.0, 1.9, 14.5)],
	["castle_open_near", "", Vector2(34.9, 14.9), Vector3(37.6, 1.5, 14.4)],
	["castle_steps", "", Vector2(34.4, 11.6), Vector3(36.6, 0.2, 14.0)],
	["castle_steps_far", "", Vector2(30.5, 10.5), Vector3(36.6, 0.6, 14.5)],
	["forecourt", "", Vector2(29.0, 18.7), Vector3(35.5, 1.2, 13.5)],
	["forecourt_edge", "", Vector2(29.5, 12.4), Vector3(27.8, 0.0, 13.6)],
	["gate_far", "", Vector2(12.0, 20.5), Vector3(3.0, 3.0, 20.0)],
	["gate_open", "", Vector2(7.2, 20.3), Vector3(3.0, 1.8, 20.0)],
	["gate_join", "", Vector2(8.0, 19.0), Vector3(3.0, 3.0, 17.0)],
	["hall_far", "", Vector2(26.5, 31.0), Vector3(26.5, 1.8, 37.0)],
	["hall_open", "", Vector2(26.3, 34.2), Vector3(26.5, 1.4, 37.0)],
	["hall_open_side", "", Vector2(24.6, 35.6), Vector3(26.6, 1.2, 37.3)],
	["house_open", "", Vector2(12.7, 34.2), Vector3(12.5, 1.3, 37.0)],
	["kings_far", "", Vector2(15.5, 8.5), Vector3(15.5, 1.8, 3.0)],
	["kings_open", "", Vector2(15.7, 5.8), Vector3(15.5, 1.4, 3.0)],
	["lemon_open", "", Vector2(29.9, 34.6), Vector3(32.2, 1.2, 35.25)],
	["lemon_far", "", Vector2(27.0, 33.6), Vector3(33.0, 1.6, 35.25)],
	["in_castle", "castle", Vector2(20.0, 27.6), Vector3(20.0, 1.6, 32.0)],
	["in_castle_far", "castle", Vector2(20.0, 21.0), Vector3(20.0, 2.0, 32.0)],
	["in_hall", "hall", Vector2(20.2, 30.2), Vector3(20.0, 1.4, 34.0)],
	["in_kings", "kings", Vector2(20.2, 33.2), Vector3(20.0, 1.4, 37.0)],
	["in_house", "house", Vector2(20.2, 20.2), Vector3(20.0, 1.3, 24.0)],
	["in_lemon", "lemon", Vector2(20.2, 22.3), Vector3(20.0, 1.3, 26.0)],
	["stairs_door", "", Vector2(30.5, 26.0), Vector3(31.6, 0.3, 30.6)],
	["stairs_in", "", Vector2(30.5, 29.6), Vector3(32.5, -0.6, 31.0)],
	["stairs_near", "", Vector2(31.5, 30.2), Vector3(32.5, -1.6, 31.3)],
	["stairs_back", "", Vector2(29.2, 31.4), Vector3(32.5, 0.0, 30.6)],
	["marks_n", "marks", Vector2(0.3, -2.6), Vector3(0, 0.0, 0)],
	["marks_e", "marks", Vector2(2.4, 0.6), Vector3(0, 0.0, 0)],
	["marks_far", "marks", Vector2(-3.2, 4.2), Vector3(0, 0.2, 0)],
	["plaza_graves", "", Vector2(15.0, 18.5), Vector3(18.5, 0.2, 19.3)],
	["plaza_graves_side", "", Vector2(22.5, 18.3), Vector3(17.0, 0.4, 19.6)],
	["shop_sill", "", Vector2(10.9, 13.6), Vector3(10.5, 0.1, 11.4)],
	["shop_sill_far", "", Vector2(11.5, 16.5), Vector3(10.5, 0.6, 11.4)],
	["shop_floor", "", Vector2(10.5, 10.6), Vector3(9.0, 0.0, 9.0)],
	["wall_east", "", Vector2(33.0, 22.5), Vector3(37.0, 3.0, 27.0)],
	["wall_east_far", "", Vector2(24.0, 24.5), Vector3(37.0, 3.5, 24.0)],
	["wall_north", "", Vector2(20.0, 5.6), Vector3(26.0, 2.6, 3.0)],
	["wall_south", "", Vector2(17.5, 34.0), Vector3(21.0, 2.6, 37.0)],
	["corner_ne", "", Vector2(33.5, 7.0), Vector3(37.0, 4.5, 3.0)],
	["corner_sw", "", Vector2(7.0, 33.0), Vector3(3.0, 4.5, 37.0)],
	["sign_shop", "", Vector2(20.5, 14.5), Vector3(20.5, 2.6, 11.5)],
	["works_row", "", Vector2(20.0, 21.5), Vector3(19.5, 1.6, 15.0)],
	["vault", "", Vector2(31.5, 21.2), Vector3(36.5, 1.4, 20.5)],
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
	Aldmoor.rh(g).tier = 2   # a Townhouse, so your own door stands in the south wall
	g.lemon.S().seen = true   # no first-visit pages over the pictures
	await _wait(10)
	if g.hud: g.hud.visible = false
	var now := "?"
	for s in SHOTS:
		var nm: String = s[0]
		if not only.is_empty() and not only.any(func(o): return nm.begins_with(o)): continue
		var place: String = s[1]
		var from: Vector2 = s[2]; var at: Vector3 = s[3]
		if place == "out:castle":   # walk out of the castle as a new game does
			g.enter_town(false); g.town.go_inside("castle"); g.town.go_out(); now = ""
			await _wait(wait_n)
			await _shot(nm)
			continue
		var want := "" if place == "marks" else place
		if want != now:
			g.enter_town(false)
			if want != "": g.town.go_inside(want)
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
