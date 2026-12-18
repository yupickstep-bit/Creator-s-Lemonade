extends Node
## Screenshots of the art-pack animals, pets and mounts, for checking them. Needs a real display (not --headless):
##   SHOTS_DIR=/tmp/x SHOTS_QUALITY=high xvfb-run -a -s "-screen 0 960x600x24" godot --path . --rendering-driver opengl3 --resolution 960x600 -- --animalshots
## Town animals in Aldmoor, then line-ups out in the wild (wildlife, farm animals, pets, mounts), then you riding
## a saddled horse in third person.
var g
var out := ""
var held: Array = []      # line-up nodes: {n, R}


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
	await _wait(10)
	if g.hud: g.hud.visible = false
	var p = g.player
	# town animals: stand beside the first few
	var n := 0
	for a in g.world2.animals:
		if n >= 3 or not is_instance_valid(a.node): continue
		var t: Vector3 = a.node.global_position
		var from := t + Vector3(1.3, 0, 1.3)
		p.x = from.x; p.z = from.z; p.pitch = -0.35
		p.yaw = atan2(-(t.x - from.x), -(t.z - from.z))
		await _wait(6)
		_shot("town_%s_%d" % [a.k, n]); n += 1
	g.enter_wild()
	await _wait(15)
	if g.sky: g.sky.tod = 0.3
	g.fauna.clear(); g.mounts.clear()
	var groups := [
		["fauna:deer", "fauna:rabbit", "fauna:hare", "fauna:fish"],
		["fauna:bird", "fauna:vulture", "fauna:dove", "town:hen", "town:rooster"],
		["town:cow", "town:sheep", "town:goat", "town:pig"],
		["town:dog", "town:cat", "pet:wolf", "pet:bat", "pet:wisp"],
		["mount:horse:#7a4a2a", "mount:horse:#b8b8b4:own", "mount:kelpie", "mount:unicorn"],
		["mount:pegasus", "mount:stag", "mount:wolf", "mount:panther"],
		["mount:drake", "mount:strider", "mount:roc"],
		["mount:dragon", "mount:skyreaver"],
	]
	for gi in groups.size():
		await _lineup(groups[gi])
		_shot("lineup_%d" % gi)
		for h in held: h.queue_free()
		held = []
	# a young horse next to its parent size
	var adult := Mounts.roll("horse"); var foal := Mounts.roll("horse")
	foal.gn = Breed.genes(foal).duplicate(true); foal.gn.bd = 99999; foal.gn.gt = 0.0
	await _lineup_c([adult, foal])
	_shot("foal")
	for h in held: h.queue_free()
	held = []
	# riding a saddled horse, third person
	var M = g.mounts
	p.coins = 100000; M.build_stable("horse")
	var c := Mounts.roll("horse", {"coat": "#7a4a2a", "tamed": 1.0})
	M.rhc().horse.append(c); M.rhc().act = c.id
	M.call_mount()
	g.tp.on = true
	await _wait(8)
	p.pitch = -0.2
	await _wait(6)
	_shot("riding_tp")
	g.tp.on = false
	M.clear()
	Saves.delete_slot(4)
	print("SHOTS DONE ", out)
	get_tree().quit()


## stand a row of animals 3.5 m in front of you (they face to your left so you see their side)
func _lineup(ks: Array) -> void:
	var p = g.player
	p.pitch = -0.25
	var fx := -sin(p.yaw); var fz := -cos(p.yaw)
	var rx := cos(p.yaw); var rz := -sin(p.yaw)
	var big: bool = ks.any(func(k): return "dragon" in k or "skyreaver" in k)
	var d := 7.0 if big else 3.6
	var sp := 3.6 if big else 1.3
	for i in ks.size():
		var o := (i - (ks.size() - 1) / 2.0) * sp
		var x: float = p.x + fx * d + rx * o; var z: float = p.z + fz * d + rz * o
		var parts: PackedStringArray = str(ks[i]).split(":")
		var node: Node3D
		if parts[0] == "mount":
			var extra := {}
			if parts.size() > 2: extra.coat = parts[2]
			if parts.size() > 3: extra.tamed = 1.0
			var R := Mounts.model(Mounts.roll(parts[1], extra), g)
			node = R.root
		else:
			node = PackBeast.make(parts[0] + ":" + parts[1])
			if node == null: print("NO PACK MODEL ", ks[i]); continue
			if parts[0] == "pet" and parts[1] != "wolf": node.position.y = 0.6
		g.add_child(node)
		node.position += Vector3(x, Wild.gy(x, z), z)
		node.rotation.y = p.yaw + PI / 2.0
		held.append(node)
		if parts[0] == "mount" and parts[1] == "pegasus":
			for w in node.find_children("*", "MeshInstance3D", true, false):
				if w.mesh is ArrayMesh and w.get_parent().has_meta("s"): w.get_parent().rotation.z = float(w.get_parent().get_meta("s")) * 0.6   # spread the wings for the picture
	await _wait(12)


func _lineup_c(cs: Array) -> void:
	var p = g.player
	var fx := -sin(p.yaw); var fz := -cos(p.yaw)
	var rx := cos(p.yaw); var rz := -sin(p.yaw)
	for i in cs.size():
		var o := (i - 0.5) * 1.6
		var x: float = p.x + fx * 3.4 + rx * o; var z: float = p.z + fz * 3.4 + rz * o
		var R := Mounts.model(cs[i], g)
		g.add_child(R.root); R.root.position = Vector3(x, Wild.gy(x, z), z); R.root.rotation.y = p.yaw + PI / 2.0
		held.append(R.root)
	await _wait(12)


func _wait(n: int) -> void:
	for i in n: await get_tree().process_frame


func _shot(name: String) -> void:
	var img := get_viewport().get_texture().get_image()
	img.save_png(out.path_join(name + ".png"))
	print("SHOT ", name)
