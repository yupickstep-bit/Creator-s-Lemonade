extends Node
## The final pass (Part 46): the loading screen, key rebinding, save backups, the reach arc and the Special items.
## Run: -- --finaltest
var g
var fails = 0

func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok: fails += 1


func frames(n: int) -> void:
	for i in n: await get_tree().process_frame


func _raw(path: String, txt: String) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE); f.store_string(txt); f.close()


func _ready() -> void:
	g = get_parent()
	await get_tree().process_frame
	Saves.delete_slot(5)
	g.new_game(5)
	g.talk_ui.no_intros = true
	await frames(3)
	var p = g.player
	var F: Final = g.final
	var M: Myth = g.myth
	p.hp = 1e9; p.max_hp = 1e9
	var keep_keys: Dictionary = F.map.duplicate()
	# the loading screen
	g.enter_wild(); await frames(2)
	F.load_show()
	check(F.load_on and F.lay.visible and F.tip.text != "", "the loading screen, with a tip")
	for i in 14: F._load_tick(1.0)
	check(not F.load_on and not F.lay.visible, "it goes when the land is ready (or after a while)")
	F.load_show(); F.load_t = 1.0
	var ev := InputEventKey.new(); ev.physical_keycode = KEY_Q; ev.pressed = true
	F._input(ev)
	check(not F.load_on, "any key skips it")
	# key rebinding
	F.reset_keys()
	F.bind("map", KEY_F9)
	check(F.key_of("map") == KEY_F9 and F.key_to(KEY_F9) == KEY_M and F.key_of("skills") == KEY_M and F.key_to(KEY_M) == KEY_F9, "Map on F9: F9 opens the map, and M the skills that were on F9")
	check(F.bind("journal", KEY_F9) == "map" and F.key_of("journal") == KEY_F9 and F.key_of("map") == KEY_J, "a key belongs to one action: the map takes the journal's old one")
	var kept: Dictionary = F.map.duplicate()
	F.load_keys()
	check(F.map == kept, "your keys are kept")
	# keys saved before they swapped could leave two actions on one key, and one of them dead; and one with no name ("Hold  move the mouse")
	var kf := FileAccess.open(Final.KEYS_PATH, FileAccess.WRITE); kf.store_string('{"talk": %d, "nonsense": 5, "sprint": 0}' % KEY_G); kf.close(); F.load_keys()
	check(F.key_of("talk") == KEY_G and F.key_of("use") == KEY_T and not F.map.has("nonsense"), "a talk key saved on G leaves T for using things")
	check(F.key_name("sprint") == "Ctrl", "a key without a name is no key: sprint is on its own again (%s)" % F.key_name("sprint"))
	check(Final.keys("[{key:use}] {key:walk}") == "[T] WASD", "what the screen tells you to press follows (%s)" % Final.keys("[{key:use}] {key:walk}"))
	F.reset_keys(); F.bind("inv", KEY_J)
	check(F.key_name("inv") == "J" and F.key_name("journal") == "E", "the inventory takes the journal's J, and the journal its E")
	F.waiting = "journal"
	for k in [KEY_NONE, KEY_UNKNOWN, KEY_J]:
		var en := InputEventKey.new(); en.physical_keycode = k; en.pressed = true
		F._input(en)
		if k != KEY_J: check(F.waiting == "journal" and F.key_name("journal") == "E", "a key with no name is not taken: it goes on waiting")
	check(F.waiting == "" and F.key_name("journal") == "J" and F.key_name("inv") == "E" and F.bmsg.ends_with("Inventory on E."), "J given back: the inventory is on E again (%s)" % F.bmsg)
	F.reset_keys()
	F.bind("map", KEY_F8)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	var e8 := InputEventKey.new(); e8.physical_keycode = KEY_F8; e8.keycode = KEY_F8; e8.pressed = true
	Input.parse_input_event(e8); await frames(3)
	var e8u := e8.duplicate(); e8u.pressed = false; Input.parse_input_event(e8u); await frames(2)
	check(g.worldmap.visible, "pressing F8 opens the map")
	g.worldmap.close(); await frames(2)
	F.reset_keys()
	check(F.map.is_empty() and F.key_to(KEY_M) == -1, "reset all keys")
	# save backups
	p.coins = 1234; g.save_now()
	var nm := F.backup(5)
	check(nm != "" and F.list_backups().has(nm), "a world backed up to a file")
	p.coins = 99; g.save_now()
	check(F.restore(nm, 5) and int(Saves.load_run(5).get("coins", -1)) == 1234, "restored exactly as it was")
	DirAccess.remove_absolute(F.backup_dir() + "/" + nm)
	# a power cut or a virus scanner leaves a save file cut short, empty or gone: the copy before it loads
	g.codex[3] = true; g.codex[4] = true; g.save_now(); g.save_now()
	for path in [Saves.run_path(5), Saves.prog_path(5), Saves.world_path(5), "user://meta.json", Chars.PATH]:
		Saves.put(path, FileAccess.get_file_as_string(path))   # (the list of characters may not have been written twice yet)
		var good := FileAccess.get_file_as_string(path); var got: Array = []
		for bad in [good.left(good.length() / 2), ""]: _raw(path, bad); got.append(Saves._read(path, null))
		DirAccess.remove_absolute(path); got.append(Saves._read(path, null))
		_raw(path, good)
		check(got.all(func(v): return v is Dictionary), "%s broken or gone: the copy before it loads" % path.get_file())
	for i in 3: g.save_now()
	check(Saves.load_meta().codex.size() == g.codex.size(), "the list of creatures you know doesn't grow at every save")
	# a backup made while a file is broken takes the copy the game goes by; one made before it did still brings back the rest
	var whole := {}
	for path in ["user://meta.json", Chars.PATH]: whole[path] = FileAccess.get_file_as_string(path); _raw(path, whole[path].left(9))
	var bak := F.backup(5); var bk: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(F.backup_dir() + "/" + bak))
	for path in whole: _raw(path, whole[path])
	check(bk.files.values().all(func(v): return JSON.parse_string(v) is Dictionary), "a backup takes the copy that reads, not the broken file (%s)" % [bk.files.keys()])
	bk.files["meta.json"] = "{"; bk.files["chars.json"] = ""; _raw(F.backup_dir() + "/" + bak, JSON.stringify(bk))
	p.coins = 7; g.save_now()
	check(F.restore(bak, 5) and int(Saves.load_run(5).coins) != 7, "a backup with two files that can't be read brings back all the others")
	DirAccess.remove_absolute(F.backup_dir() + "/" + bak)
	# the reach arc
	p.coins = 0
	await frames(2)
	for e in g.enemies.duplicate(): g.enemies.erase(e); e.queue_free()
	p.swing = 0.0; p.lswing = 0.0
	for i in 30: F._arc_tick(0.05)
	check(F.arc == null or not F.arc.visible, "no reach arc while nothing is near")
	var fm: Dictionary = DB.MONS.filter(func(m): return not m.get("boss", false) and m.body != "spawner")[0]
	var A0: Vector3 = p.aim_dir()
	var fe = g.spawn(fm, p.x + A0.x * 3.0, p.z + A0.z * 3.0); fe.aggro = true; fe.hp = 1e7; fe.max_hp = 1e7
	F._arc_tick(0.05); var a1: float = F.arc_a
	for i in 3: F._arc_tick(0.05)
	check(F.arc != null and F.arc.visible and F.arc_a > a1, "your weapon's reach on the ground in a fight, fading in")
	g.enemies.erase(fe); fe.queue_free()
	# the Special items
	g.floor_n = 3; g.start_floor(); await frames(2)
	for e in g.enemies.duplicate(): g.enemies.erase(e); e.queue_free()
	var r0: Dictionary = g.dun.rooms[0]
	p.x = r0.cx + 0.5; p.z = r0.cz + 0.5; p.yaw = 0.0; p.pitch = -atan2(Player.EYE, 2.0)   # look at the ground 2 m ahead: level, the spells fly on to the room's far wall
	await frames(2)
	var com: Dictionary = DB.MONS.filter(func(m): return not m.get("boss", false) and m.body != "spawner")[0]
	var names: Array = M.SPECIAL.keys().map(func(k): return M.make(k).name)
	check(names.size() == 6 and "Meteor Gauntlet" in names and "Black Hole Orb" in names, "six Special items")
	var tgt: Vector2 = M.aim_point(25.0)
	var e1 = g.spawn(com, tgt.x, tgt.y); e1.hp = 1e7; e1.max_hp = 1e7
	var met := M.make("meteor")
	check(M.fire(met) and M.mets.size() == 1, "the Meteor Gauntlet calls a meteor")
	for i in 20: M.special_tick(0.05)
	check(M.mets.is_empty() and e1.hp < 1e7, "it lands and burns")
	var h0: float = e1.hp
	check(M.fire(M.make("storm")) and e1.hp < h0, "the Stormcaller's lightning")
	e1.x = tgt.x + 3.0; e1.z = tgt.y
	h0 = e1.hp
	check(M.fire(M.make("hole")) and M.holes.size() == 1, "a black hole")
	for i in 22: M.special_tick(0.1)
	check(M.holes.is_empty() and e1.hp < h0, "it drags them in and collapses")
	p.sack.append({"it": M.make("magnet"), "x": 0, "y": 0}); p.sack.append({"it": M.make("cloak"), "x": 0, "y": 0}); p.sack.append({"it": M.make("lantern"), "x": 0, "y": 0}); p.recompute()
	g.add_pickup("heart", p.x + 6.0, p.z, {})
	var pk = g.pickups.back(); var d0: float = Vector2(pk.x - p.x, pk.z - p.z).length()
	M._lantern_f = -1
	for i in 20: M.special_tick(0.1)
	check(not is_instance_valid(pk.node) or Vector2(pk.x - p.x, pk.z - p.z).length() < d0, "the Treasure Magnet pulls things to you")
	check(g.dun.seen.count(0) == 0, "the Lantern of Truth shows the whole floor")
	e1.aggro = true
	for i in 15: M.special_tick(0.1)
	check(M.hidden() and not e1.aggro, "stand still in the Shadow Cloak and they lose you")
	g.stations.open("creative"); g.stations.act("mycr", null); var nb: int = p.bag.size(); g.stations.act("mycx", "special")
	check(p.bag.size() == nb + 6, "the Special items on the Creative page")
	g.stations.act("mycr", null); g.stations.close()
	# the pages
	F.open("keys"); await frames(2); F.open("backups"); await frames(2); g.stations.close()
	g.settings_ui.open_pause(); await frames(1); g.settings_ui._pause_act("options"); await frames(2)
	check(g.stations.visible and g.stations.mode == "options", "Controls & save backups from the pause menu")
	g.stations.close()
	F.map = keep_keys; F.save_keys()
	# from the title into a world: the loading picture is up before the building starts
	g.save_now(); g.to_title(); await frames(2)
	for i in 2: g.title._act("cont", 5)   # clicked twice
	check(F.load_on and F.lay.visible and g.in_title, "Continue: the loading picture first")
	await frames(4)
	check(not g.in_title and g.slot == 5, "then the world")
	g.to_title(); await frames(2)
	Chars.me().chosen = true; g.title._act("new", 5)
	check(F.load_on and g.in_title, "a new game: the loading picture first too")
	await frames(4)
	check(not g.in_title and Vector2(g.player.x, g.player.z).distance_to(AldmoorMap.SPOT.start) < 1.0, "then the castle's hall")
	Saves.delete_slot(5)
	print("FINALTEST ", "OK" if fails == 0 else "FAILED", " (%d failed)" % fails)
	get_tree().quit()
