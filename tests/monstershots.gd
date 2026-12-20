extends Node
## Screenshots of the monsters, bosses and dragons in their art-pack models (scripts/creatures/enemy_look.gd),
## lined up in the wild in front of the camera. Needs a real display (not --headless):
##   SHOTS_DIR=/tmp/shots xvfb-run -a -s "-screen 0 960x600x24" godot --path . --rendering-driver opengl3 --resolution 960x600 -- --monstershots
## SHOTS_QUALITY picks the quality setting first (potato, light, full or high). SHOTS_NOHUD=1 hides the HUD.
var g
var out := ""
var live: Array = []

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
	if OS.get_environment("SHOTS_NOHUD") != "" and g.hud: g.hud.visible = false
	g.leave_town(1)
	await _wait(8)
	g.enter_wild()
	await _wait(20)
	var W = g.wyrm
	var groups := [
		["small", 3.2, [_mon("slime"), _mon("bat"), _mon("rat"), _mon("beetle"), _mon("goblin"), _mon("kobold"), _mon("gnome"), _mon("spider")]],
		["mid", 4.5, [_mon("imp"), _mon("shroom"), _mon("skull"), _mon("eye"), _mon("wisp"), _mon("wisp", "fire"), _mon("worm")]],
		["people", 4.5, [_mon("cultist"), _mon("knight"), _mon("ghost"), _mon("golem"), _mon("eye", "", true), _mon("spider", "poison")]],
		["boss1", 6.0, [DB.BOSSES[1], DB.BOSSES[2], DB.BOSSES[3], DB.BOSSES[4]]],
		["boss2", 6.5, [DB.BOSSES[5], DB.BOSSES[6], DB.BOSSES[7], DB.BOSSES[0]]],
		["wyrm", 8.0, [W.def("fire", 0), W.def("ice", 1), W.def("bone", 1), W.def("crystal", 0)]],
		["sea", 6.0, [g.myth.aqua_def("shark"), g.myth.aqua_def("crab"), g.myth.aqua_def("jelly"), g.myth.aqua_def("eel")]],
		["god", 22.0, [W._god_def("ruler")]],
	]
	var p = g.player
	if OS.get_environment("GEAR_ONLY") != "":   # what monsters hold and throw (MonsterGear)
		g.sky.tod = 0.25; g.sky.force_wx = "clear"
		groups = [["gear1", 2.2, [_mon("goblin"), _mon("goblin"), _mon("goblin"), _mon("goblin"), _mon("kobold"), _mon("gnome")]],
			["gear2", 3.6, [_any("orc"), _any("troll"), _any("minotaur"), _any("lich"), _mon("cultist")]]]
	for G in groups:
		var A: Vector3 = Vector3(-sin(p.yaw), 0, -cos(p.yaw))
		var Rt := Vector3(-A.z, 0, A.x)
		var L: Array = G[2]
		var d: float = G[1]
		for i in L.size():
			var off: float = (i - (L.size() - 1) / 2.0) * d * 0.42
			var e = g.spawn(L[i], p.x + A.x * d + Rt.x * off, p.z + A.z * d + Rt.z * off)
			e.ai = "colo"; e.yaw = atan2(p.x - e.x, p.z - e.z)
			if G[0] == "gear1" and i < 4: _regear(e, ["sword", "archer", "bomb", "shaman"][i])
			live.append(e)
		await _wait(30)
		_shot("mon_" + G[0])
		# the same line walking, then attacking
		for e in live: e.moved = true
		await _wait(20)
		_shot("mon_" + G[0] + "_walk")
		for e in live:
			e.moved = false
			if e.look: e.look.attack("slash")
		await _wait(4)
		_shot("mon_" + G[0] + "_attack")
		for e in live:
			if e.look: e.look.play_once("hit")
		for e in live:
			g.enemies.erase(e); e.queue_free()
		live.clear()
		await _wait(3)
	if OS.get_environment("GEAR_ONLY") != "":   # shots in the air
		var A2: Vector3 = Vector3(-sin(p.yaw), 0, -cos(p.yaw))
		var Rt2 := Vector3(-A2.z, 0, A2.x)
		var kinds := [["skull", "bone"], ["spider", "web"], ["kobold", "sling"], ["shroom", "spores"], ["orc", "axe"], ["golem", "boulder"]]
		for i in kinds.size():
			var off := (i - 2.5) * 1.6
			var e = g.spawn(_mon(kinds[i][0]), p.x + A2.x * 7.0 + Rt2.x * off, p.z + A2.z * 7.0 + Rt2.z * off)
			e.ai = "colo"; e.cd = 99.0; live.append(e)
		await _wait(20)
		for i in kinds.size(): g.attack(live[i], kinds[i][1])
		var gb = g.spawn(_mon("goblin"), p.x + A2.x * 6.0 - Rt2.x * 3.0, p.z + A2.z * 6.0 - Rt2.z * 3.0)
		gb.ai = "colo"; gb.cd = 99.0; live.append(gb)
		gb.gear = "archer"; g.goblin_attack(gb); gb.gear = "shaman"; g.goblin_attack(gb)
		await _wait(14)
		_shot("mon_shots")
		for e in live:
			g.enemies.erase(e); e.queue_free()
		live.clear()
		get_tree().quit(); return
	# a death: the body stays and plays its clip
	var dm = g.spawn(_mon("goblin"), p.x - sin(p.yaw) * 2.5, p.z - cos(p.yaw) * 2.5)
	dm.ai = "colo"; dm.yaw = atan2(p.x - dm.x, p.z - dm.z)
	await _wait(10)
	dm.hp = 0.0; g.kill(dm)
	await _wait(8)
	_shot("mon_death")
	Saves.delete_slot(4)
	print("SHOTS DONE ", out)
	get_tree().quit()


func _regear(e, kind: String) -> void:
	e.gear = kind
	if e.look == null or e.look.model == null: return
	var old = e.look.model.find_child("gear", true, false)
	if old: old.free()
	MonsterGear.hold(e.look.model, "goblin", kind, e.look.box_h)


func _any(body: String) -> Dictionary:
	for m in DB.MONS + DB.BOSSES:
		if m.get("body", "") == body: return m
	return DB.MONS[0]


func _mon(body: String, el := "", elder := false) -> Dictionary:
	for m in DB.MONS:
		if m.body == body and str(m.get("el", "")) == el and bool(m.get("elder", false)) == elder and not m.get("boss", false): return m
	return DB.MONS[0]


func _wait(n: int) -> void:
	for i in n: await get_tree().process_frame


func _shot(name: String) -> void:
	var img := get_viewport().get_texture().get_image()
	img.save_png(out.path_join(name + ".png"))
	print("SHOT ", name)
