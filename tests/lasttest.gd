extends Node
## Part 50: two players on one screen, the creative menu's pictures, and the import of the original's forge,
## traditions and map.
## Run: -- --lasttest
var g
var fails = 0

func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok: fails += 1


func frames(n: int) -> void:
	for i in n: await get_tree().process_frame


func _ready() -> void:
	g = get_parent()
	await get_tree().process_frame
	Saves.delete_slot(5)
	g.new_game(5)
	g.talk_ui.no_intros = true
	await frames(3)
	var p = g.player
	var S: Split = g.split
	p.hp = 1e9; p.max_hp = 1e9
	g.floor_n = 3; g.start_floor(); await frames(2)
	for e in g.enemies.duplicate(): g.enemies.erase(e); e.queue_free()
	# Player 2 joins
	S.fake = {"mx": 0.0, "mz": 0.0, "lx": 0.0, "ly": 0.0, "atk": false, "jump": false, "pot": false, "start": false}
	S.join(-1); await frames(3)
	check(S.on and get_viewport().disable_3d and S.cam1 != null and S.cam2 != null and S.cam1.get_viewport() != S.cam2.get_viewport(), "Player 2 joins: the screen splits in two")
	check(S.cam1.global_position.distance_to(p.cam.global_position) < 0.01, "the left half sees what Player 1 sees")
	check(Vector2(S.p2.x - p.x, S.p2.z - p.z).length() < 2.0 and S.body != null, "Player 2 stands beside Player 1")
	# walking
	var z0: float = S.p2.z; var x0: float = S.p2.x
	S.fake.mz = -1.0
	for a in 4:   # a wall can stand right in front of where they join
		S.p2.yaw = a * PI / 2.0
		for i in 20: S.step(0.05)
		if Vector2(S.p2.x - x0, S.p2.z - z0).length() > 1.0: break
	S.fake.mz = 0.0; S.p2.yaw = 0.0
	check(Vector2(S.p2.x - x0, S.p2.z - z0).length() > 1.0, "the left stick walks")
	# the sword, in the middle of the room: a wall beside Player 2 would hide the monster
	S.p2.x = g.dun.rooms[0].cx + 0.5; S.p2.z = g.dun.rooms[0].cz + 0.5
	var com: Dictionary = DB.MONS.filter(func(m): return not m.get("boss", false) and not m.get("elder", false) and m.body != "spawner")[0]
	var e = g.spawn(com, S.p2.x, S.p2.z - 1.6); e.hp = 1e6; e.max_hp = 1e6
	S.fake.atk = true; S.p2.cd = 0.0; S.step(0.05); S.fake.atk = false
	check(e.hp < 1e6 and e.aggro, "RT swings Player 2's sword")
	var k0: int = p.kills
	var e2 = g.spawn(com, S.p2.x, S.p2.z - 1.4); e2.hp = 1.0
	S.fake.atk = true; S.p2.cd = 0.0; S.step(0.05); S.fake.atk = false
	check(p.kills > k0 and int(S.p2.kills) >= 1, "and fells monsters (kills count for both)")
	# getting hurt, a potion
	var h0: float = S.p2.hp
	e.aggro = true; e.x = S.p2.x; e.z = S.p2.z - 0.5
	for i in 10: S.step(0.05)
	check(float(S.p2.hp) < h0, "monsters up close hurt Player 2")
	var h1: float = S.p2.hp
	S.fake.pot = true; S.step(0.05); S.fake.pot = false; S.step(0.05)
	check(float(S.p2.hp) > h1 and int(S.p2.pot) == 1, "X drinks a potion")
	# down, and back up
	S.p2.hp = 0.1; e.dmg = 1e4
	S.step(0.05)
	check(float(S.p2.dead) > 0.0, "Player 2 goes down")
	g.enemies.erase(e); e.queue_free()
	for i in 140: S.step(0.05)
	check(float(S.p2.dead) <= 0.0 and float(S.p2.hp) > 0.0, "and gets back up beside Player 1")
	# tethered
	S.p2.x = p.x + 100.0; S.step(0.05)
	check(Vector2(S.p2.x - p.x, S.p2.z - p.z).length() < 3.0, "too far: brought back")
	g.enter_town(false); await frames(3)
	S.step(0.05)
	check(Vector2(S.p2.x - p.x, S.p2.z - p.z).length() < 3.0, "a new place: Player 2 comes along")
	await frames(2)
	S.fake.start = true; S.step(0.05); S.fake.start = false
	check(not S.on and not get_viewport().disable_3d and S.cam2 == null, "Start leaves: one screen again")
	# the creative menu's pictures
	g.stations.open("creative"); await frames(2)
	check(g.stations.visible, "the creative menu draws, with monster pictures")
	g.stations.close()
	# importing the original's forge, traditions and map
	Saves.delete_slot(4)
	var imp := {"keys": {"fd-prog-4": {"forgeJ": {"longsword:a+b": {"n": "Test Blade", "bp": "longsword", "mats": {}, "grade": 2, "rar": 3, "d": 1734000000000.0, "site": null}},
		"forgeXP": 30, "spec": {"x": {"colo": {"xp": 10, "L": 3}}, "d": {}, "l": {"o_hide": 1}, "q": {}, "c": {}, "m": {}, "lands": {}, "met": {}, "eq": [null, null, null, null], "oath": 0},
		"rmapE": Marshalls.raw_to_base64(PackedByteArray([255, 1])), "rmapN": 264}}}
	var fa := FileAccess.open("user://import.json", FileAccess.WRITE); fa.store_string(JSON.stringify(imp)); fa.close()
	var rep := Saves.import_electron()
	var pr: Dictionary = Saves.load_prog(4)
	check(rep.contains("4") and pr.get("forgeJ", {}).has("longsword:a+b") and float(pr.forgeJ["longsword:a+b"].d) < 1e11 and int(pr.get("forgeXP", 0)) == 30, "the forge journal comes over from the original")
	check(pr.get("spec", {}).get("l", {}).has("o_hide") and pr.has("rmapE"), "and the traditions and the map you uncovered")
	Saves.delete_slot(4)
	if FileAccess.file_exists("user://import_done.json"): DirAccess.remove_absolute("user://import_done.json")
	Saves.delete_slot(5)
	print("LASTTEST ", "OK" if fails == 0 else "FAILED", " (%d failed)" % fails)
	get_tree().quit()
