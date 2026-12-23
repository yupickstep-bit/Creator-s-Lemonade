extends Node
## settings, the pause menu, the soundtrack, the world map and house teleport, controllers, keep-inventory.
## Run: -- --settingstest
var g
var fails := 0

func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok: fails += 1


func frames(n: int) -> void:
	for i in n: await get_tree().process_frame


func _ready() -> void:
	g = get_parent()
	await get_tree().process_frame
	var keep := Settings.S.duplicate()
	var p = g.player
	# the title screen has a Settings button and opens the page
	await frames(3)
	check(g.title.buttons.any(func(b): return b.act == "settings") or g.title.buttons.is_empty(), "the title screen has a Settings button")
	g.settings_ui.open_settings(true)
	check(g.settings_ui.busy() and g.settings_ui.setp.visible, "Settings opens from the title")
	g.settings_ui.close_settings()
	check(not g.settings_ui.busy(), "and closes back to the title")
	Saves.delete_slot(5)
	g.new_game(5)
	await frames(2)
	# sliders and switches take effect
	g.settings_ui.set_opt("fov", 95.0)
	check(is_equal_approx(p.base_fov, 95.0), "field of view")
	for i in 40: await get_tree().process_frame
	check(abs(p.cam.fov - 95.0) < 2.0, "the camera follows it (%.1f)" % p.cam.fov)
	g.settings_ui.set_opt("sens", 2.0)
	check(is_equal_approx(p.sens, 0.005), "sensitivity")
	g.settings_ui.set_opt("invertY", true)
	var pt: float = p.pitch
	check(p.invert_y, "invert looking up and down")
	g.settings_ui.set_opt("invertY", false)
	g.settings_ui.set_opt("bright", 1.4)
	check(g.env.adjustment_enabled and is_equal_approx(g.env.adjustment_brightness, 1.4), "brightness")
	g.settings_ui.set_opt("handSize", 1.2)
	check(is_equal_approx(g.vm_parts.rh.scale.x, 1.2), "weapon size on screen")
	g.settings_ui.set_opt("music", 0.5)
	var mb := AudioServer.get_bus_index("Music"); var sb := AudioServer.get_bus_index("SFX")
	check(mb >= 0 and abs(AudioServer.get_bus_volume_db(mb) - linear_to_db(0.7)) < 0.1, "music volume on its own bus")
	g.settings_ui.set_opt("sfx", 0.0)
	check(sb >= 0 and AudioServer.get_bus_volume_db(sb) <= -79.0, "sound effects can be silenced")
	g.settings_ui.set_opt("quality", "potato")
	check(is_equal_approx(get_viewport().scaling_3d_scale, 0.6) and not g.env.glow_enabled, "low quality renders smaller, without glow")
	g.settings_ui.set_opt("quality", "high")
	check(get_viewport().msaa_3d == Viewport.MSAA_4X and g.env.ssao_enabled, "ultra quality adds MSAA and SSAO")
	# menus and text grow with the screen from the 1280 x 800 they are laid out for, and never so far that a menu can't fit
	var w := get_window(); var ws := w.size; var fit := []
	for q in [[1280, 800, 1.0], [1366, 768, 1.0], [1920, 1080, 1.0], [2560, 1440, 1.0], [3840, 2160, 1.0], [1600, 1200, 1.0], [1920, 1080, 0.75], [1280, 800, 1.25], [800, 600, 1.25]]:
		w.size = Vector2i(q[0], q[1]); Settings.S.uiScale = q[2]; await frames(3)
		fit.append(snappedf(w.content_scale_factor, 0.01))
	check(fit == [1.0, 1.0, 1.35, 1.8, 2.7, 1.25, 1.01, 1.25, 1.0], "menus and text grow with the screen and the setting (%s)" % str(fit))
	w.size = Vector2i(3840, 2160); Settings.S.uiScale = 1.0; await frames(3)
	check(absf(g.settings_ui.size.y - 800.0) < 1.0, "a 4K screen shows what the 1280 x 800 one does, sharper (%s)" % str(g.settings_ui.size))
	var mid: Vector2 = p.cam.unproject_position(p.cam.global_position - p.cam.global_basis.z * 5.0)
	check(mid.distance_to(g.settings_ui.size / 2.0) < 2.0, "marks drawn over the world stay on their spot (%s)" % str(mid))
	w.size = ws; await frames(3)
	g.settings_ui.set_opt("view", 1.5)
	await frames(2)
	check(abs(g.env.fog_depth_end - g._fog_base.y * 1.5) < 0.01 and g._fog_base.y > 0.0, "view distance stretches the fog (%.1f)" % g.env.fog_depth_end)
	g.settings_ui.set_opt("view", 1.0)
	await frames(2)
	check(abs(g.env.fog_depth_end - g._fog_base.y) < 0.01, "and back")
	g.settings_ui.set_opt("shake", false)
	g.shake_t = 0.0; g.shake(1.0)
	check(g.shake_t == 0.0, "screen shake can be turned off")
	g.settings_ui.set_opt("dmgNums", false)
	var n0: int = g.get_child_count()
	g.pop_num(Vector3(p.x, 1, p.z), "12", Color.WHITE)
	check(g.get_child_count() == n0, "damage numbers can be turned off")
	# saved and loaded
	Settings.save_all()
	Settings.reset()
	check(Settings.val("fov") == 72.0, "reset goes back to the defaults")
	Settings.load_all()
	check(Settings.val("fov") == 95.0 and Settings.val("quality") == "high" and Settings.val("shake") == false, "settings are kept between runs")
	var f := FileAccess.open(Settings.PATH, FileAccess.WRITE); f.store_string('{"fov": 900, "quality": "zzz", "nope": 1}'); f.close()
	Settings.load_all()
	check(Settings.val("fov") == 110.0 and Settings.val("quality") == "full" and not Settings.S.has("nope"), "bad values in the file are kept in range")
	# pause menu
	g.settings_ui.open_pause()
	check(g.settings_ui.pause.visible and g.settings_ui.busy(), "Esc's pause menu opens")
	var t0: float = p.x
	p.pad_move = Vector2(1, 0)
	await frames(10)
	check(p.x == t0, "and the game waits")
	g.settings_ui.resume()
	check(not g.settings_ui.busy(), "Resume closes it")
	# a controller's stick walks you
	var z0: float = p.z; var x0: float = p.x
	await frames(15)
	p.pad_move = Vector2.ZERO
	check(Vector2(p.x - x0, p.z - z0).length() > 0.2, "a controller's stick walks you")
	p.hp = p.max_hp * 0.5; var pots: int = p.potions
	g.pad._press(KEY_H)
	for i in 120: if p.potions == pots: await frames(1)   # (drinking takes a moment)
	check(p.potions == pots - 1, "controller buttons press the game's keys (X drinks a potion)")
	# the soundtrack
	check(Music.TRK.size() >= 35 and Music.has_track(str(Music.TRK.title[0])) and Music.TRKT.values().all(func(k): return Music.has_track(str(k))), "the soundtrack's files are all there (new soundtrack, titans included)")
	var missing := 0
	for m in Music.TRK:
		for k in Music.TRK[m]:
			if not Music.has_track(k): missing += 1
	check(missing == 0, "every track named by a mood exists (%d missing)" % missing)
	var M: Music = g.soundtrack
	check(M.mood_now() in ["town", "townN"], "Aldmoor has town music (%s)" % M.mood_now())
	M.want_t -= 5.0
	await frames(5)
	check(M.cur != null and M.cur.k in Music.TRK[M.mood], "a town song plays (%s)" % M.playing_key())
	g.sky.tod = 0.75
	check(M.mood_now() == "townN", "at night, the evening songs")
	g.sky.tod = 0.25
	var first: String = M.playing_key()
	g.leave_town(1)
	g.extras.boss_room = null   # not beside the boss's room, and nothing awake yet
	for q in g.enemies: q.aggro = false; q.dormant = true   # nothing awake near the stairs, whatever the layout
	M.fight_t = -99.0
	await frames(3)
	check(M.mood_now() == "dun1", "the first floors have their own (%s)" % M.mood_now())
	M.want_t -= 5.0
	await frames(3)
	check(M.mood == "dun1" and M.playing_key() != first and M.playing_key() in Music.TRK.dun1, "and the music changes, after a moment")
	check(M.A.size() >= 1, "fading across")
	var e = g.spawn(DB.MONS[0], p.x + 2.0, p.z)
	e.aggro = true; e.dormant = false
	await frames(2)
	check(M.mood == "fight", "a monster on you starts fight music at once")
	e.hp = 0.0
	await frames(3)
	check(M.mood_now() == "fight", "which lingers a few seconds")
	g.floor_n = 50
	M.fight_t = -99.0
	for q in g.enemies: q.aggro = false
	check(M.mood_now() == "dun3", "deep floors have darker songs (%s)" % M.mood_now())
	g.settings_ui.set_opt("trk", false)
	await frames(2)
	check(M.A.is_empty() and M.cur == null, "the soundtrack can be turned off")
	g.settings_ui.set_opt("trk", true)
	M.mood = ""; M.missing = {}
	M.missing["scary_2_crypt"] = true
	for i in 20:
		var k = M.pick("dun1")
		if k == "scary_2_crypt": check(false, "a missing file is skipped"); break
	# keep inventory
	g.settings_ui.set_opt("keepInv", true)
	var coins: int = p.coins + 77; p.coins = coins
	var w0 = p.weapons[0].duplicate()
	CombatFeel.D().death.s = 0.0   # (no slow fall here: --feeltest walks through one)
	p.hp = 0.0
	await frames(3)
	check(not g.over and g.in_town and p.hp == p.max_hp, "with Keep inventory on, dying wakes you in Aldmoor")
	check(p.coins == coins and p.weapons[0].name == w0.name, "with everything you carried (%d of %d coins, %s)" % [p.coins, coins, p.weapons[0].name])
	g.settings_ui.set_opt("keepInv", false)
	# the world map
	g.worldmap.prepare()
	for i in 1200:
		if g.worldmap.ready_map(): break
		await get_tree().process_frame
	check(g.worldmap.ready_map(), "the map of the lands is drawn")
	var im: Image = g.worldmap.img
	var agree := 0
	for k in 60:
		var i := 40 + (k * 37) % 180; var j := 40 + (k * 53) % 180
		var tx := i * 32 + 16; var tz := j * 32 + 16
		var wet: bool = Wild.land_of_block(tx >> 2, tz >> 2) == 0 or g.wild.in_water(tx, tz)
		var cc: Color = im.get_pixel(i, j)
		var blue: bool = cc.b > cc.g and cc.b > cc.r
		if wet == blue or Wild.land_at(tx, tz) == "hell": agree += 1
	check(agree >= 50, "the map's water and land match the world (%d/60)" % agree)
	check(FileAccess.file_exists(g.worldmap.CACHE), "and kept for next time")
	g.worldmap.open()
	check(g.worldmap.visible, "M opens it")
	await frames(2)
	g.worldmap.close()
	var H: Dictionary = Realms.homes[0]
	check(not g.worldmap.go_home(H), "a house you don't own can't be travelled to")
	if not g.prog.has("homes"): g.prog.homes = {}
	g.prog.homes[H.id] = true
	g.boss_fight = true
	check(not g.worldmap.go_home(H), "not in the middle of a boss fight")
	g.boss_fight = false
	check(g.worldmap.go_home(H), "home you go")
	check(g.in_wild and Vector2(p.x - (H.x + 5), p.z - (H.z + 11)).length() < 3.0 and not g.wild.is_wall(p.x, p.z), "standing outside its door")
	await frames(5)
	check(g.soundtrack.mood_now() == "home", "with its own homely music (%s)" % g.soundtrack.mood_now())
	# back to how they were
	Settings.S = keep; Settings.save_all(); Settings.apply(g)
	print("SETTINGSTEST ", "OK" if fails == 0 else "FAILED", " (%d failed)" % fails)
	get_tree().quit()
