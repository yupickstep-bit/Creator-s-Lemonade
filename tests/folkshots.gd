extends Node
## Close-up pictures of the art pack's people (scripts/folk.gd), for checking how they look: a line-up of every kind,
## named keepers, your own body in armour, a rider, and the marble statue. Needs a real display (not --headless):
##   SHOTS_DIR=/tmp/x xvfb-run -a -s "-screen 0 960x600x24" godot --path . --rendering-driver opengl3 -- --folkshots
## FOLK_WHO="King Haldor Icebeard:noble,archer" takes only those (who:kind, or a kind), whole and close up.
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
	await _wait(10)
	if g.hud: g.hud.visible = false
	var stage := Node3D.new(); stage.position = Vector3(400, 300, 400); g.add_child(stage)
	var floor_m := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(30, 30); floor_m.mesh = pm; stage.add_child(floor_m)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-40, 30, 0); sun.light_energy = 1.3; stage.add_child(sun)
	var fill := OmniLight3D.new(); fill.position = Vector3(0, 3, 4); fill.omni_range = 12; fill.light_energy = 0.8; stage.add_child(fill)
	var cam := Camera3D.new(); stage.add_child(cam); cam.current = true; cam.fov = 40
	var who := OS.get_environment("FOLK_WHO").split(",", false)
	for i in range(0, who.size(), 5):
		var line: Array = []
		for j in range(i, mini(i + 5, who.size())):
			var a := who[j].split(":"); var kd: String = a[a.size() - 1]
			var f := Folk.make(kd, "#3a6ad0" if kd == "soldier" else "", "", 1.0, 100 + j, a[0] if a.size() > 1 else "")
			f.position = Vector3((j - i - 2) * 1.1, 0, 0); stage.add_child(f); line.append(f)
		cam.fov = 40; cam.position = Vector3(0, 1.1, 5.4); cam.look_at(stage.global_position + Vector3(0, 0.75, 0))
		await _wait(20); _shot("who_%d" % i)
		cam.fov = 24
		for j in line.size():
			cam.position = Vector3((j - 2) * 1.1 + 0.7, 1.35, 2.3); cam.look_at(stage.global_position + Vector3((j - 2) * 1.1, 1.05, 0))
			await _wait(4); _shot("who_%d_%d" % [i, j])
		for f in line: f.queue_free()
	if not who.is_empty(): get_tree().quit(); return
	# 1: every kind of crowd person
	var row: Array = []
	var kinds := ["villager", "merchant", "robe", "guard", "knight", "noble", "soldier", "archer"]
	for i in kinds.size():
		var f := Folk.make(kinds[i], "#3a6ad0" if kinds[i] == "soldier" else "", "", 1.0, 100 + i)
		f.position = Vector3(-4.2 + i * 1.2, 0, 0); stage.add_child(f); row.append(f)
	cam.position = Vector3(0, 1.3, 7.5); cam.look_at(stage.global_position + Vector3(0, 0.9, 0))
	await _wait(20); _shot("folk_kinds")
	cam.position = Vector3(-2.4, 1.4, 2.6); cam.look_at(stage.global_position + Vector3(-2.4, 1.1, 0))
	await _wait(6); _shot("folk_kinds_close_a")
	cam.position = Vector3(2.4, 1.4, 2.6); cam.look_at(stage.global_position + Vector3(2.4, 1.1, 0))
	await _wait(6); _shot("folk_kinds_close_b")
	for f in row: f.queue_free()
	row.clear()
	# 2: named people, the statue, and you in plate on horseback-height
	var named := ["king_aldmoor", "lefisha", "gate_guard", "wren:m", "adv_knight_f", "Harishmal"]
	for i in named.size():
		var f := Folk.make("robe", "", "", 1.0, 7, named[i])
		f.position = Vector3(-3.0 + i * 1.2, 0, 0); stage.add_child(f); row.append(f)
	var st := Folk.make("robe", "#fbf4ff", "#f0d8f8", 0.9, 77, "lefisha"); st.still = true; st.to_stone(Color("#f4f0ea"))
	st.position = Vector3(4.4, 0, 0); stage.add_child(st); row.append(st)
	cam.position = Vector3(0.5, 1.3, 6.5); cam.look_at(stage.global_position + Vector3(0.5, 0.9, 0))
	await _wait(20); _shot("folk_named")
	cam.position = Vector3(3.6, 1.5, 2.4); cam.look_at(stage.global_position + Vector3(3.6, 1.2, 0))
	await _wait(6); _shot("folk_named_close")
	for f in row: f.queue_free()
	row.clear()
	var lk: Dictionary = g.player.gear_look()
	lk.arm = {"chest": "plate", "head": "greathelm", "legs": "cuisses", "feet": "ironboots", "off": "kiteshield"}
	var me := Folk.make_dressed(lk, 11); me.position = Vector3(-1.0, 0, 0); stage.add_child(me)
	var bare := Folk.make_dressed(g.player.gear_look(), 11); bare.position = Vector3(0.2, 0, 0); stage.add_child(bare)
	var rider := Folk.make_dressed(lk, 11); rider.sit = true; rider.position = Vector3(1.4, 0.9, 0); stage.add_child(rider)
	var gd := Folk.make("guard", "", "", 1.0, 5); gd.position = Vector3(2.6, 0, 0); stage.add_child(gd)
	cam.position = Vector3(0.8, 1.3, 4.2); cam.look_at(stage.global_position + Vector3(0.8, 0.9, 0))
	await _wait(20); _shot("folk_you")
	gd.attack(); me.attack()
	await _wait(8); _shot("folk_attack")
	get_tree().quit()


func _wait(n: int) -> void:
	for i in n: await get_tree().process_frame


func _shot(name: String) -> void:
	var img := get_viewport().get_texture().get_image()
	img.save_png(out.path_join(name + ".png"))
	print("SHOT ", name)
