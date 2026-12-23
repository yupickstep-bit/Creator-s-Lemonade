extends Node
## the sound kit (tools/sound_kit/sounds.py, scripts/sound_bank.gd, scripts/ambience.gd): 20+ sounds for every
## monster body and every townsperson's voice, footsteps, weather and place loops, and that they play.
## Run: -- --soundtest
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
	var bodies := {}
	for b in DB.KIT: bodies[b] = true
	for b in DB.AI: bodies[b] = true
	var short: Array = []
	for b in bodies:
		var n := 0
		for c in ["chatter", "alert", "attack", "hurt", "death"]: n += SoundBank.count("mon", b + "_" + c)
		if n < 20: short.append("%s %d" % [b, n])
	check(short.is_empty(), "every monster body has at least 20 sounds of its own %s" % [short])
	short = []
	for v in ["man", "woman", "oldman", "oldwoman", "child", "guard"]:
		var n := 0
		for c in ["greet", "talk", "laugh", "think", "bye", "work"]: n += SoundBank.count("folk", v + "_" + c)
		if n < 20: short.append("%s %d" % [v, n])
	check(short.is_empty(), "every kind of townsperson has at least 20 wordless sounds %s" % [short])
	var miss: Array = []
	for s in ["stone", "wood", "grass", "dirt", "snow", "water", "metal"]:
		if SoundBank.count("step", s) < 4: miss.append(s)
	check(miss.is_empty(), "footsteps on every surface %s" % [miss])
	miss = []
	for a in ["rain_light", "rain_heavy", "wind", "blizzard", "forest_day", "forest_night", "town", "dungeon", "cave", "sea", "swamp", "plains", "fire", "stream"]:
		var s := SoundBank.loop(a)
		if not (s is AudioStreamOggVorbis and (s as AudioStreamOggVorbis).loop): miss.append(a)
	check(miss.is_empty(), "every place and weather loop loads and loops %s" % [miss])
	miss = []   # learned by ear: a warning that is missing is a blow out of nowhere
	for c in ["cue_quick", "cue_combo", "cue_heavy", "cue_gap", "cue_around", "cue_shove", "cue_beast_quick", "cue_beast_heavy", "cue_beast_gap", "cue_beast_around",
			"cue_stone_quick", "cue_stone_heavy", "cue_stone_step", "cue_wet_quick", "cue_wet_heavy", "cue_bone_quick", "cue_bone_heavy", "cue_cast", "cue_throw",
			"poise_break", "phase_roar", "swing_huge"]:
		if SoundBank.count("fight", c) != 3 or not (SoundBank.pick("fight", c) is AudioStream): miss.append(c)
	check(miss.is_empty(), "every kind of attack has its own warning, three of each %s" % [miss])
	check(SoundBank.pick("mon", "goblin_chatter") is AudioStream and SoundBank.pick("fx", "thunder") is AudioStream, "sounds load")
	check(SoundBank.folk_voice("guard", {}) == "guard" and SoundBank.folk_voice("villager", {"sex": "f", "hair_colour": "#3a2414"}) == "woman"
		and SoundBank.folk_voice("villager", {"sex": "m", "hair_colour": "#b8b8b8"}) == "oldman", "a townsperson's voice comes from their job and look")
	Saves.delete_slot(5)
	g.new_game(5)
	await frames(3)
	var A = g.ambience
	var p = g.player
	check(A != null, "the surroundings are heard")
	# town
	if not g.in_town: g.enter_town(false, true); await frames(3)
	g.sky.tod = 0.25
	check(A.place_for() == "town" and A.surface_for() == "stone", "Aldmoor's streets: the town's murmur, stone underfoot")
	g.sky.tod = 0.75
	check(A.place_for() == "forest_night", "at night the town falls quiet to crickets")
	g.sky.tod = 0.25
	# footsteps
	var n0: int = A.steps_n
	for i in 40:
		p.x += 0.12; await frames(1)
	check(A.steps_n >= n0 + 1, "walking makes footsteps (%d)" % (A.steps_n - n0))
	# weather
	g.sky.force_wx = "rain"; g.sky.weather = "rain"; g.sky.wx_k = 0.9
	check(A.weather_for() == "rain_heavy", "a downpour is heard")
	g.sky.weather = "snow"; g.sky.wx_k = 0.9; g.sky.force_wx = "snow"
	check(A.weather_for() == "blizzard", "and a blizzard")
	g.sky.force_wx = ""; g.sky.weather = "clear"; g.sky.wx_k = 0.0
	await frames(2)
	check(A.weather_for() == "", "clear skies: no weather sound")
	# the wild
	g.leave_town(3); await frames(3)
	g.enter_wild(); await frames(4)
	var pl: String = A.place_for()
	check(pl in ["plains", "forest_day", "forest_night", "wind", "sea", "swamp"], "the wild sounds like its land (%s)" % pl)
	# a monster speaks
	for e in g.enemies.duplicate(): g.enemies.erase(e); e.queue_free()
	var L: Array = DB.MONS.filter(func(x): return x.get("body", "") == "goblin")
	var e = g.spawn(L[0], p.x + 4.0, p.z)
	e.dormant = false
	await frames(2)
	var heard := 0
	e.voice("alert")
	for q in Sfx._pool3:
		if q.playing and str(q.stream.resource_path).contains("goblin_alert"): heard += 1
	check(heard > 0, "a goblin cries out from where it stands")
	e.hurt_snd = 0.0
	g.hit(e, 1.0, {"name": "test"})
	check(e.hurt_snd > 0.0, "a blow makes it cry out (not every frame)")
	g.enemies.erase(e); e.queue_free()
	print("SOUNDTEST ", "OK" if fails == 0 else "FAILED", " (%d failed)" % fails)
	get_tree().quit()
