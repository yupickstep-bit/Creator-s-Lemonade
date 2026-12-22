extends Node
## Pictures from inside real buildings of the game (scripts/interiors.gd, home_kit.gd, work_rooms.gd), for checking the
## furniture: from the doorway in, and from the back of the room toward the door. HOMES is a list of ids: a house in
## Aldmoor ("home:fenn", "house" for your own with every purchase, HOUSE_T its tier, a shop's or work's station key), a
## road town's or market's ("tw0:0", "m:thornwood:3"), a kingdom's ("k:thornwood:1"), Lower Aldmoor's ("low:0"), "lift"
## (the Depths' elevator). HOUR sets the clock. Needs a real display:
##   HOMES=home:fenn,tw0:0 SHOTS_DIR=/tmp/x xvfb-run -a -s "-screen 0 1280x800x24" godot --path . --rendering-driver vulkan --resolution 1280x800 -- --homeshots
var g
var out := ""


func _ready() -> void:
	g = get_parent()
	out = OS.get_environment("SHOTS_DIR")
	if out == "": out = ProjectSettings.globalize_path("user://shots")
	DirAccess.make_dir_recursive_absolute(out)
	if OS.get_environment("SHOTS_QUALITY") != "": Settings.S["quality"] = OS.get_environment("SHOTS_QUALITY")
	Settings.S["hints"] = false
	Settings.apply(g)
	await _wait(3)
	Saves.delete_slot(4)
	g.new_game(4)
	await _wait(5)
	var ids := OS.get_environment("HOMES")
	if ids == "": ids = "home:fenn,tw0:0,tw0:2,tw0:3,house,lift"
	for id in ids.split(","): await _one(id)
	print("HOMESHOTS DONE")
	get_tree().quit()


func _one(id: String) -> void:
	if g.hud: g.hud.visible = false
	var p = g.player
	if id == "lift":
		g.floor_n = 1; g.start_floor()
		await _wait(10)
		var e: Dictionary = g.extras.elevator
		var at := Vector2(float(e.x), float(e.z))
		var fr := Vector2(p.x, p.z)
		var d := (fr - at).normalized() * 2.6
		_look(at + d, at, -0.12)
		await _wait(20); _shot("lift"); return
	var hr := OS.get_environment("HOUR")
	if g.sky: g.sky.tod = fposmod((float(hr) if hr != "" else 13.0) - 6.0, 24.0) / 24.0; g.sky.force_wx = "clear"
	var P := {}
	var wild := true
	for k in Roads.plans: for q: Dictionary in Roads.plans[k]: if q.id == id: P = q
	for k in RealmWorld.plans: for q: Dictionary in RealmWorld.plans[k]: if q.id == id: P = q
	for q: Dictionary in Aldmoor.low_plans: if q.id == id: P = q
	if P.is_empty():
		wild = false
		if id == "house":
			var R := Aldmoor.rh(g); R.tier = int(OS.get_environment("HOUSE_T")) if OS.get_environment("HOUSE_T") != "" else 2; R.f = {}
			if OS.get_environment("HOUSE_BARE") == "": for k in ["chest", "forge", "garden", "fire", "shelf", "rack", "rug", "banner", "plant", "trophy"]: R.f[k] = 1
		if g.in_wild or not g.in_town: g.enter_town(false)
		elif id == "house": g.town.rebuild_house()
		await _wait(5)
		for H: Dictionary in Interiors.houses.get(Town.OWNER, []): if str(H.id) == id: P = H.P
	elif not g.in_wild: g.enter_wild()
	if P.is_empty(): print("no such building: ", id); return
	var nv: Vector2 = P.nv; var u: Vector2 = P.u
	var c := Vector2(P.room[0], P.room[1])
	for v in 2:
		var from: Vector2 = (P.door as Vector2) - nv * 0.75 if v == 0 else c - nv * (float(P.DP) / 2.0 - 0.6) + u * float(P.S) * 0.1
		var to: Vector2 = c - nv * 0.6 if v == 0 else (P.door as Vector2) - nv * 1.2
		if v == 1 and OS.get_environment("FROM") != "":
			var F := OS.get_environment("FROM").split_floats(",")   # a, k to stand at; a, k to look at
			from = Roads.at_in(P, F[0], F[1]); to = Roads.at_in(P, F[2], F[3])
		if v == 0: _look(from, to, -0.18); await _wait(60 if wild else 30)
		_look(from, to, -0.2)
		await _wait(8)
		_shot(id.replace(":", "_") + ("_in" if v == 0 else "_back"))
	for H: Dictionary in Interiors.all():   # what drawing its furniture costs
		if str(H.id) != id or H.fur == null: continue
		var t0 := Time.get_ticks_usec(); Interiors.undress(H); Interiors.dress(H)
		var tri := 0
		for mi: MeshInstance3D in (H.fur as Node).find_children("*", "MeshInstance3D", true, false):
			for q in mi.mesh.get_surface_count(): tri += maxi((mi.mesh as ArrayMesh).surface_get_array_index_len(q), (mi.mesh as ArrayMesh).surface_get_array_len(q)) / 3
		print("DRESSED %s in %.1f ms: %d meshes, %d triangles" % [id, (Time.get_ticks_usec() - t0) / 1000.0, (H.fur as Node).get_child_count(), tri])


func _look(from: Vector2, to: Vector2, pitch: float) -> void:
	var p = g.player
	p.x = from.x; p.z = from.y; p.pitch = pitch
	p.yaw = atan2(-(to.x - from.x), -(to.y - from.y))


func _wait(n: int) -> void:
	for i in n: await get_tree().process_frame


func _shot(name: String) -> void:
	get_viewport().get_texture().get_image().save_png(out.path_join(name + ".png"))
	print("SHOT ", name)
