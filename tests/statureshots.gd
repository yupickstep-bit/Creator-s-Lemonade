extends Node
## Pictures for judging how tall you stand (task 42): your third-person body beside a townsperson, you on a horse and
## other mounts (side view and the third-person view), animals, a coach and a wagon, swimming, and the third-person
## camera under a dungeon roof looking down.
##   (STATURE_EXTRA=1: skip the town and riding pictures) SHOTS_DIR=/tmp/x xvfb-run -a -s "-screen 0 1280x800x24" godot --path . --rendering-driver opengl3 --resolution 1280x800 -- --statureshots
var g
var out := ""
var side: Camera3D


func _ready() -> void:
	g = get_parent()
	out = OS.get_environment("SHOTS_DIR")
	if out == "": out = ProjectSettings.globalize_path("user://shots")
	DirAccess.make_dir_recursive_absolute(out)
	await _wait(5)
	Saves.delete_slot(4)
	g.new_game(4)
	await _wait(10)
	var p = g.player
	side = Camera3D.new(); side.fov = 45; g.add_child(side)
	if not g.tp.on: g.tp.toggle()
	var quick := OS.get_environment("STATURE_EXTRA") == "1"   # only the animals, carriages, swimming and the dungeon
	# 1: you beside a townsperson in Aldmoor
	if not quick: await _town_and_riding(p)
	else: g.enter_wild(); await _wait(10)
	# animals beside you: a deer, a pet wolf, a town cow and dog (all drawn at beast_k), away from Aldmoor's wall
	if not g.tp.on: g.tp.toggle()
	p.x += 90.0; _open(p); await _wait(20)
	p.yaw = 0.0
	var fwd := Vector3(-sin(p.yaw), 0.0, -cos(p.yaw))
	var at := Vector3(p.x, Wild.gy(p.x, p.z), p.z)
	var zoo := Node3D.new(); g.add_child(zoo)
	var off := -3.2
	for k in ["fauna:deer", "pet:wolf", "town:cow", "town:dog", "fauna:hare"]:
		var b := PackBeast.make(k)
		if b == null: print("  no model for ", k); continue
		b.auto = false; zoo.add_child(b)
		if absf(off) < 0.5: off += 1.2
		b.global_position = at + fwd * off; b.rotation.y = p.yaw + PI / 2.0
		off += 1.6
	await _wait(20)
	_side(at + fwd * 1.0, 7.0, 0.9)
	await _wait(4); _shot("stature_animals_side")
	zoo.queue_free()
	# a coach and a trade wagon beside you (their horses and ox stay matched to the carriage)
	var coach: Node3D = g.transport.vmesh("coach"); g.add_child(coach)
	coach.global_position = at + fwd * 2.5 + Vector3(-fwd.z, 0, fwd.x) * 1.4; coach.rotation.y = p.yaw + PI
	var wag: Node3D = g.roads.wagon_mesh("#a05030"); g.add_child(wag)
	wag.global_position = at - fwd * 3.0 + Vector3(-fwd.z, 0, fwd.x) * 1.4; wag.rotation.y = p.yaw + PI / 2.0
	await _wait(20)
	_side(at, 8.0, 1.2)
	await _wait(4); _shot("stature_carriages_side")
	coach.queue_free(); wag.queue_free()
	# swimming: your body in a lake, seen from the side and from behind
	var wt := Vector2(-1, -1)
	for d in range(10, 900, 6):
		for a in 24:
			var x: float = p.x + cos(a / 24.0 * TAU) * d; var z: float = p.z + sin(a / 24.0 * TAU) * d
			var ok := true
			for dz in range(-2, 3):
				for dx in range(-2, 3):
					if not g.wild.in_water(x + dx, z + dz): ok = false
			if ok: wt = Vector2(x, z); break
		if wt.x >= 0: break
	if wt.x >= 0:
		p.x = wt.x; p.z = wt.y; p.pitch = -0.2
		await get_tree().create_timer(2.0).timeout
		_side(Vector3(p.x, Wild.gy(p.x, p.z), p.z), 3.0, 0.6)
		await _wait(4); _shot("stature_swim_side")
		p.cam.make_current(); await _wait(4); _shot("stature_swim_tp")
		p.pitch = 0.0
	p.cam.make_current()
	# 3: the third-person camera under a dungeon roof, looking down
	g.leave_town(3); await _wait(15)
	p.pitch = -1.0
	await _wait(6); _shot("stature_dungeon_tp_down")
	p.pitch = 0.0
	if g.tp.on: g.tp.toggle()
	await _wait(6); _shot("stature_dungeon_fp")
	get_tree().quit()


func _town_and_riding(p) -> void:
	g.enter_town(false); await _wait(10)
	var keeper = null
	for s in g.town.stations:
		if s.get("node") != null and s.key in ["shop", "mtrade", "guild", "bank"]: keeper = s; break
	var pk = g.people.list.filter(func(o): return o.node != null and is_instance_valid(o.node) and o.node.scale.y > 0.79)
	if not pk.is_empty():
		var f: Folk = pk[0].node
		f.set_process(false)
		var fp: Vector3 = f.global_position
		p.x = fp.x + 0.9; p.z = fp.z; p.yaw = f.global_rotation.y
		await _wait(20)
		_side(Vector3((fp.x + p.x) / 2.0, fp.y, fp.z), 3.6, 0.85)
		await _wait(4); _shot("stature_town_side")
		p.cam.make_current(); await _wait(4); _shot("stature_town_tp")
	if keeper != null:
		p.x = keeper.x; p.z = keeper.z; p.yaw = PI if keeper.z < 20 else 0.0; p.pitch = 0.0
		if g.tp.on: g.tp.toggle()
		await _wait(20); _shot("stature_keeper_fp")
		g.tp.toggle()
	# 2: riding, out in the wild
	g.enter_wild(); await _wait(10)
	_open(p)
	await _wait(5)
	var M: Mounts = g.mounts
	var C := M.rhc()
	p.coins = 100000
	M.build_stable("horse"); M.build_stable("beast")
	for k in ["horse", "wolf", "lizard", "griffin"]:
		if not Mounts.SP.has(k): continue
		var c := Mounts.roll(k)
		if k == "horse": C.horse.append(c)
		else: C.beast.append(c)
		C.act = c.id
		M.call_mount(); await _wait(30)
		var gy: float = Wild.gy(p.x, p.z)
		_side(Vector3(p.x, gy, p.z), 4.5, 1.0)
		await _wait(4); _shot("stature_ride_%s_side" % k)
		if k == "horse":
			p.cam.make_current(); await _wait(4); _shot("stature_ride_horse_tp")
			if g.tp.on: g.tp.toggle()
			await _wait(6); _shot("stature_ride_horse_fp")
			g.tp.toggle()
		p.cam.make_current()
		M.dismount(true); await _wait(10)
	# a wild horse beside you, standing
	var w: Dictionary = M.spawn_near("horse", 2.0)
	await _wait(20)
	_side(Vector3(p.x, Wild.gy(p.x, p.z), p.z), 5.0, 0.9)
	await _wait(4); _shot("stature_horse_beside")
	p.cam.make_current()


## a camera off to your right, looking at a point
func _side(at: Vector3, dist: float, h: float) -> void:
	var p = g.player
	var r := Vector3(cos(p.yaw), 0.0, -sin(p.yaw))
	side.global_position = at + r * dist + Vector3(0, h, 0)
	side.look_at(at + Vector3(0, h * 0.9, 0), Vector3.UP)
	side.make_current()


func _open(p) -> void:
	for r in range(0, 160, 3):
		for a in 16:
			var x: float = p.x + cos(a / 16.0 * TAU) * r; var z: float = p.z + sin(a / 16.0 * TAU) * r
			var ok := true
			for t in range(-5, 6):
				for dx in range(-5, 6):
					if g.wild.is_wall(x + dx, z + t) or g.wild.in_water(x + dx, z + t): ok = false; break
				if not ok: break
			if ok: p.x = x; p.z = z; return


func _wait(n: int) -> void:
	for i in n: await get_tree().process_frame


func _shot(name: String) -> void:
	var img := get_viewport().get_texture().get_image()
	img.save_png(out.path_join(name + ".png"))
	print("SHOT ", name)
