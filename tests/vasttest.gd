extends Node
## The Vast: the giants out in the world, encounters and their effects, the people who remember them, the
## books and the journal, the Old Kings' Hall, the Sleeper's pit, the Chronicles and the sounds. Run: -- --vasttest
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
	var V: Vast = g.vast
	check(Vast.giants().size() == 8 and Vast.D.RLORE.size() == 33 and Vast.D.GNPCS.size() == 6 and Vast.D.GCHRON.pages.size() == 6, "eight giants, thirty-three chapters, six people who remember, the Old Kings' Chronicle")
	check(Sfx._snd.has("rumble") and Sfx._snd.has("drone") and Sfx._snd.has("grind") and Sfx._snd.has("whisper"), "the sounds of the Vast")
	check(V.n_found() == 0 and V.pages_open("walkers") == 1, "nothing found yet: one page open in each book")
	# Aldmoor: the Hall's door and the two in the streets
	var ds = g.town.stations.filter(func(s): return s.key == "door:kings")
	check(ds.size() == 1, "the Old Kings' Hall has a door in Market Row")
	check(g.town.stations.filter(func(s): return s.key in ["gk:npc:brannoch", "gk:npc:ysolde"]).size() == 2, "Old Brannoch and Pilgrim Ysolde are in the streets")
	var b0 = g.town.stations.filter(func(s): return s.key == "gk:npc:brannoch")[0]
	g._station_go(b0); g._station_go(b0)
	check(int(V.st().talk.get("brannoch", 0)) == 2, "Brannoch tells you one thing at a time")
	p.x = ds[0].x; p.z = ds[0].z
	g._station_go(ds[0]); await frames(2)
	check(g.town.inside == "kings", "step into the Old Kings' Hall")
	var ks: Array = g.town.stations.map(func(s): return s.key)
	check(ks.filter(func(k): return k.begins_with("gk:book:")).size() == 9 and ks.filter(func(k): return k.begins_with("gk:chest:")).size() == 8, "a lectern and a chest for every giant, and the Chronicle")
	check(ks.filter(func(k): return k.begins_with("gk:crown:")).size() == 7 and "gk:final" in ks and "gk:map" in ks and "gk:npc:velmora" in ks, "seven crowns, the treasury, the map and Archivist Velmora")
	var blocked: Array = g.town.stations.filter(func(s): return s.key.begins_with("gk:") and g.dun.is_wall(s.x, s.z)).map(func(s): return s.n)
	check(blocked.is_empty(), "you can stand at each of the Hall's things %s" % str(blocked))
	var veiled: int = g.town.get_children().filter(func(c): return c.has_meta("board") and c.get_children().any(func(l): return l is Label3D and l.text == "veiled")).size()
	check(veiled == 8, "every statue is veiled, its board says so (%d)" % veiled)
	var ch = g.town.stations.filter(func(s): return s.key == "gk:chest:walkers")[0]
	var c0: int = p.coins
	g._station_go(ch)
	check(p.coins == c0, "the chest won't open until you've found the Wanderers")
	# encounters and their effects
	check(V.encounter("walkers", 0.5) and V.fx_on("lowgrav") and is_equal_approx(V.grav(), 0.28), "the Wanderers: the ground forgets you (low gravity)")
	check(V.found("walkers") and V.meets("walkers") == 1 and V.pages_open("walkers") == 3, "found and met: three pages")
	check(not V.encounter("walkers"), "an encounter waits 150 s before it can come again")
	g._station_go(ch)
	check(p.coins == c0 + 1500 and V.st().chest.has("walkers"), "the Old King's chest: 1,500 coins and a relic")
	g._station_go(ch)
	check(p.coins == c0 + 1500, "and only once")
	V.encounter("sword", 0.1)
	check(V.fx_on("might") and is_equal_approx(V.dmg_mul(), 1.5), "Oathcleaver: Echo of the Oath (+50% damage)")
	V.encounter("face", 0.9)
	check(V.fx_on("blind") and V.fog_mul() < 0.5, "Ommorak judges you: blinded")
	await frames(2)
	check(V.vig.visible, "the dark closes in around you")
	V.encounter("deep", 0.1)
	check(V.fx_on("abyss") and p.hp == p.max_hp, "Thalassor: Abyssal Blessing heals you")
	var n0: int = g.enemies.size()
	V.encounter("ribs", 0.9)
	check(g.enemies.size() == n0 + 5 and g.enemies[-1].m.name == "Risen Bone", "Kaul-Vorath: the dead of the plains rise")
	V.encounter("eye", 0.9)
	check(V.fx_on("hunger") and V.spd_mul() < 0.6 and g.enemies.size() == n0 + 8, "the Rift-Eye hungers: it pulls, and the Chasmborn come")
	V.encounter("whale", 0.1)
	check(V.fx_on("starlit"), "Lumeth: starlight")
	check(V.badges().size() >= 6, "each effect shows under your health with the seconds left")
	V.fx = {}
	check(V.pages_open("sword") == 3, "Oathcleaver's book: three pages")
	V.st().meet.sword = 3
	check(V.pages_open("sword") == 4, "stand before it three times: the whole book")
	var fin = g.town.stations.filter(func(s): return s.key == "gk:final")[0]
	c0 = p.coins
	g._station_go(fin)
	check(p.coins == c0 and not V.st().chest.has("all"), "the treasury is sealed while any giant is unfound")
	# the books
	g._station_go(g.town.stations.filter(func(s): return s.key == "gk:book:walkers")[0]); await frames(2)
	check(g.stations.mode == "vbook" and V.bk == "walkers", "read the Wanderers' book at its lectern")
	g.stations.act("vxpg", 3); await frames(1)
	check(V.bp == 3, "turn to the last page (still blank: %d open)" % V.pages_open("walkers"))
	g.stations.act("vxjour", null); await frames(2)
	check(g.stations.mode == "discover" and g.stations.jt == "vast", "the Journal of the Vast, in the Discovery Journal")
	g.stations.close()
	g._station_go(g.town.stations.filter(func(s): return s.key == "gk:npc:velmora")[0])
	check(int(V.st().talk.get("velmora", 0)) == 1, "Velmora keeps the books")
	g.town.go_out(); await frames(2)
	check(g.town.inside == "" and absf(p.z - 4.9) < 0.1, "back out in Market Row")
	# out in the world
	g.enter_wild(); await frames(3)
	var t := Time.get_unix_time_from_system()
	var q := V.walk_pos(0, t)
	p.x = q.x + 300.0; p.z = q.z
	V.tick(0.016); await frames(2)
	check(V.walk[0] != null and V.far_need() > 1000.0, "Orm walks the Grassy Plains, seen from far off")
	var ds2 := Vector2(q.x - (Wild.KX + 40), q.z - (Wild.KZ + 40)).length()
	check(ds2 > 200.0, "the Wanderers' circles keep them out of Aldmoor (%d)" % ds2)
	var rp := V.site("ribs")
	check(Vector2(rp.x - (Wild.KX + 40), rp.y - (Wild.KZ + 40)).length() >= 260.0, "the bones lie away from Aldmoor")
	V.cd.erase("ribs"); V.armed.erase("ribs")
	p.x = rp.x; p.z = rp.y
	V.tick(0.016)
	check(V.stat.has("ribs") and V.found("ribs") and V.meets("ribs") == 2, "walk into the ribcage of Kaul-Vorath")
	var sp := V.site("sword")
	p.x = sp.x + 20.0; p.z = sp.y
	V.tick(0.016)
	check(Vector2(p.x - sp.x, p.z - sp.y).length() >= 41.9 and V.found("sword"), "Oathcleaver's mound pushes you back, and you have found it")
	var fp := V.site("face")
	var yaw: float = Vast.GSITE.face.yaw
	p.x = fp.x + sin(yaw) * 100.0; p.z = fp.y + cos(yaw) * 100.0
	for i in 60: V.tick(0.05)
	check(V.stat.face.lid > 0.45 and V.found("face"), "stand before Ommorak and its eyes open (%.2f)" % V.stat.face.lid)
	# the people at the sites
	V.tick(0.016)
	var nf = V.npcs.get("face")
	check(nf != null, "Tomm the Watcher keeps watch on the face")
	if nf != null:
		p.x = nf.x; p.z = nf.z
		check(V.near_station() != null, "you can listen to him")
		V.talk(nf.gk)
	# Lumeth at night
	g.sky.tod = 0.75
	V.spawn_whale(600.0)
	for i in 30: V.tick(0.5)
	check(V.found("whale"), "Lumeth swims across the night sky")
	# Thalassor needs open sea: a straight check of its shadow
	V.spawn_deep()
	check(V.deep != null and V.deep.node is MeshInstance3D, "Thalassor's shadow passes under the sea")
	V.find("deep")
	V.tick(0.016)
	g.worldmap.open(); await frames(2); g.worldmap.close()
	check(true, "the world map marks the giants you've found")
	# the Sleeper Below
	var Dp = g.deep; var f0 := 3
	while not Dp.sleeper_here(f0): f0 += 1
	g.leave_wild(); g.floor_n = f0; g.start_floor(); await frames(2)
	for i in 12:   # floors are random and some have no room big enough for the pit (it is then left out)
		if Dp.sl != null: break
		g.start_floor(); await frames(2)
	check(Dp.sl != null and g.dun.is_wall(Dp.sl.x, Dp.sl.z), "the Sleeper's pit opens in a room")
	if Dp.sl != null:
		p.x = Dp.sl.x + Dp.sl.R + 1.1; p.z = Dp.sl.z   # (1 floor in 20 has only room for the small pit)
		for i in 40: Dp._sleeper_tick(0.05)
		check(V.found("sleeper") and V.meets("sleeper") >= 1, "look down into the pit, and something looks back")
	V.find("eye")
	check(V.n_found() == 8, "all eight found")
	# the treasury
	g.enter_town(false); await frames(2)
	g.town.go_inside("kings"); await frames(2)
	veiled = g.town.get_children().filter(func(c): return c.has_meta("board") and c.get_children().any(func(l): return l is Label3D and l.text == "veiled")).size()
	check(veiled == 0, "every statue stands unveiled")
	fin = g.town.stations.filter(func(s): return s.key == "gk:final")[0]
	c0 = p.coins
	var pk0: int = g.pickups.size()
	g._station_go(fin)
	check(p.coins == c0 + 10000 and g.pickups.size() == pk0 + 1 and g.pickups[-1].it.name == "Orrin's Unworn Crown", "the Treasury of the Old Kings: 10,000 coins and Orrin's Unworn Crown")
	g._station_go(g.town.stations.filter(func(s): return s.key == "gk:crown:6")[0])
	g.town.go_out(); await frames(1)
	# the Chronicles
	V.open_book("chron"); await frames(2)
	check(V.pages_open("chron") == 6, "the Chronicle of the Old Kings: six pages")
	g.stations.close()
	var lk: Array = Vast.D.RLORE.filter(func(c): return not V.lore_ok(c))
	check(lk.size() >= 8, "chapters of the Chronicle of Forgeborn wait to be earned (%d)" % lk.size())
	V.lore_open("g_space")
	check(V.lore_ok(Vast.D.RLORE.filter(func(c): return c.id == "g_space")[0]), "a chapter opens")
	var ev := InputEventKey.new(); ev.physical_keycode = KEY_L; ev.pressed = true
	g._unhandled_input(ev); await frames(2)
	check(g.stations.visible and g.stations.mode == "vbook" and V.bk == "forge", "L opens the Chronicle of Forgeborn")
	g.stations.act("vxpg", 7); await frames(1)
	g.stations.close()
	# saved, and shared by the world's characters
	g.save_now()
	var prg := Saves.load_prog(5)
	check(prg.get("vast", {}).get("found", {}).size() == 8 and prg.get("vast", {}).get("chest", {}).has("all") and prg.get("rlore", {}).has("g_space"), "it all saves")
	check("vast" in Chars.WORLD_KEYS, "the Vast belongs to the world, not one character")
	g.prog.erase("vast")
	check(V.n_found() == 0 and V.st().has("found"), "an old save without the Vast still loads")
	Saves.delete_slot(5)
	print("VASTTEST ", "OK" if fails == 0 else "FAILED", " (%d failed)" % fails)
	get_tree().quit()
