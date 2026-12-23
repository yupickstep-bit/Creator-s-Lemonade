extends Node
## The world map as a dark atlas (task #50, scripts/atlas.gd): the inked picture is painted and kept, the plain
## picture under it is unchanged (the far view and the settings test read it), the atlas waits for the map to be opened,
## the art loads, the map draws gates, breaks, homes, waystones, bounties and its key as symbols, homes still click,
## the fog takes its colour from data/atlas.json and keeps its save keys, and the HUD minimap draws in the wild and in a
## dungeon, on its own layer the deep-blue theme leaves alone. Run: -- --mapatlastest
var g
var fails := 0

func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok: fails += 1

func frames(n: int) -> void:
	for i in n:
		if g.player: g.player.hp = g.player.max_hp
		await get_tree().process_frame

func _ready() -> void:
	g = get_parent()
	await get_tree().process_frame
	var WM = g.worldmap
	# the art
	for id in Atlas.SYMS:
		check(Atlas.sym(id, 24) != null and Atlas.sym(id, 16) != null, "symbol %s loads at 24 and 16 px" % id)
	for f in ["parchment_tile.png", "map_frame.png", "minimap_frame.png", "cartouche.png", "key_panel.png", "compass.png"]:
		check(Atlas.tex(f) != null, "painted %s loads" % f)
	check(Atlas.C().has("land_tint") and Atlas.C().has("mini"), "data/atlas.json reads")
	# the plain picture and the atlas
	WM.prepare()
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 240000:
		if WM.ready_map(): break
		await get_tree().process_frame
	print("plain map ready after %.1f s" % ((Time.get_ticks_msec() - t0) / 1000.0))
	await frames(5)
	check(WM.ajob < 0 and WM.atlas_img == null, "the atlas is not painted until the map is opened")
	var t1 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t1 < 240000:
		if WM.ready_atlas() != null: break
		await get_tree().process_frame
	print("atlas painted after %.1f s" % ((Time.get_ticks_msec() - t1) / 1000.0))
	check(WM.ready_map(), "the plain map is drawn")
	var A: Image = WM.atlas_img
	check(A != null and A.get_width() == WM.SZ * int(Atlas.C().scale) and A.get_height() == A.get_width(), "the atlas is painted at %d px" % (WM.SZ * int(Atlas.C().scale)))
	check(FileAccess.file_exists(WM.acache()) and FileAccess.file_exists(WM.CACHE), "both pictures are kept for next time (%s)" % WM.acache())
	check(WM.acache().begins_with("user://worldmap_atlas_") and WM.acache() != "user://worldmap_atlas_v1.png", "the atlas's file name follows its data, so new numbers paint it anew")
	var im: Image = WM.img
	check(im.get_width() == WM.SZ and im.get_format() == Image.FORMAT_RGB8, "the plain picture keeps its size for the far view")
	var agree := 0
	for k in 60:
		var i := 40 + (k * 37) % 180; var j := 40 + (k * 53) % 180
		var tx := i * 32 + 16; var tz := j * 32 + 16
		var wet: bool = Wild.land_of_block(tx >> 2, tz >> 2) == 0
		var cc: Color = im.get_pixel(i, j)
		if wet == (cc.b > cc.g and cc.b > cc.r) or not wet: agree += 1
	check(agree >= 55, "the plain picture's sea is still blue (%d/60)" % agree)
	if A != null:
		var K := int(Atlas.C().scale)
		var sea_l := 0.0; var land_l := 0.0; var ns := 0; var nl := 0
		for k in 400:
			var i := 20 + (k * 37) % 350; var j := 20 + (k * 53) % 350
			var tx := i * 32 + 16; var tz := j * 32 + 16
			var l := A.get_pixel(i * K + K / 2, j * K + K / 2).get_luminance()
			if Wild.land_of_block(tx >> 2, tz >> 2) == 0: sea_l += l; ns += 1
			elif Wild.land_at(tx, tz) != "hell": land_l += l; nl += 1
		sea_l /= maxi(1, ns); land_l /= maxi(1, nl)
		check(ns > 10 and nl > 10 and sea_l < land_l * 0.6, "the atlas's sea is a dark ink wash (sea %.2f, land %.2f)" % [sea_l, land_l])
		# mountains: where the ridges stand high there is ink (the hatching)
		var hi := 0; var inked := 0
		var ink := Atlas.col("ink")
		for k in 4000:
			var i := 10 + (k * 37) % 376; var j := 10 + (k * 61) % 376
			var tx := i * 32 + 16; var tz := j * 32 + 16
			if Wild.land_of_block(tx >> 2, tz >> 2) == 0: continue
			if Wild.lat_raw(tx / Wild.LAT, tz / Wild.LAT).y < 8.0: continue
			hi += 1
			var dark := false
			for dy in range(-4, 5):
				for dx in range(-4, 5):
					var px := clampi(i * K + dx, 0, A.get_width() - 1); var py := clampi(j * K + dy, 0, A.get_height() - 1)
					var c := A.get_pixel(px, py)
					if c.get_luminance() < ink.get_luminance() + 0.18: dark = true
			if dark: inked += 1
		check(hi == 0 or inked * 10 >= hi * 6, "high ridges carry hatching (%d of %d)" % [inked, hi])
	# a game with things on the map
	Saves.delete_slot(4)
	g.new_game(4)
	g.enter_wild()
	await frames(8)
	var p = g.player
	p.x = g.wild.gate.x - 30.0; p.z = g.wild.gate.y
	await frames(4)
	var none := {"red": false, "double": false, "mismatch": false}
	if g.gates:
		g.gates.debug_spawn("C", "bone_ossuary", none)
		var Q2: Dictionary = g.gates.debug_spawn("B", "bone_ossuary", none)
		g.gates.break_gate(Q2)
	g.world2.wp.append({"x": roundi(p.x + 40), "z": roundi(p.z)})
	g.quests.gd().q.append({"id": "maptest", "t": "bounty", "nm": "Grim Test", "x": p.x + 60.0, "z": p.z + 20.0, "n": 1, "have": 0, "bk": "plains"})
	if not g.transport.posts.is_empty():   # wake one waystone so it shows lit
		g.transport.S().port["s_" + str(g.transport.posts[0].id)] = true
	var H: Dictionary = Realms.homes[0]
	if not g.prog.has("homes"): g.prog.homes = {}
	g.prog.homes[H.id] = true
	WM.open()
	await frames(3)
	check(WM.visible, "M opens the map")
	WM.zoom = 0.5; WM.ctr = Vector2(H.x, H.z)
	WM.queue_redraw()
	await frames(3)
	var hit := false
	for h in WM.hot:
		if h.home == H: hit = h.rect.has_point(WM.to_screen(Vector2(H.x, H.z)))
	check(hit, "your house is still a click target on the map")
	var FI := Atlas.tex("map_frame.png").get_image(); var edge := 0
	while FI.get_pixel(edge, FI.get_height() / 2).a > 0.1: edge += 1
	check(WM.view().position.x >= edge and WM.view().position.x < edge + 8, "names keep inside the painted frame (it is %d px wide, they start at %d)" % [edge, WM.view().position.x])
	# the lettering: a small window and a big one, menus at their largest and smallest, a new character and one who has found it all
	var win := get_window().size; var ui: float = Settings.S.uiScale; var fog: PackedByteArray = g.world2.fog.duplicate()   # a pictureless run has a 64 px window
	for who in ["new character", "all found"]:
		if who == "all found": found_all()
		for pg in [[Vector2i(1024, 640), 1.0], [Vector2i(1280, 800), 0.6], [Vector2i(1920, 1080), 1.25]]:
			get_window().size = pg[0]; Settings.S.uiScale = pg[1]; await frames(3)
			await letters("%s, %s at size %.2f" % [who, str(pg[0]), pg[1]])
	get_window().size = win; Settings.S.uiScale = ui; g.world2.fog = fog; await frames(2)
	WM.zoom = 0.06; WM.ctr = Vector2(Wild.WC, Wild.WC); WM.queue_redraw()
	await frames(3)
	var D: Dictionary = WM.drawn
	print("drawn: %s" % str(D))
	check(int(D.get("gate", 0)) >= 1, "open gates are drawn")
	check(int(D.get("break", 0)) >= 1, "the gate break is drawn")
	check(int(D.get("quest", 0)) >= 1, "the bounty is drawn as an inked X")
	check(g.transport.posts.is_empty() or int(D.get("waystone", 0)) >= 1, "the woken waystone is drawn")
	check(int(D.get("home_own", 0)) >= 1, "your house is drawn")
	check(int(D.get("kingdom", 0)) >= Realms.K.size(), "every kingdom is drawn with its symbol")
	var keys := 0
	for k in D:
		if str(k).begins_with("key:"): keys += 1
	check(keys >= 11, "the key shows its eleven symbols (%d)" % keys)
	WM.close()
	g.quests.gd().q = g.quests.gd().q.filter(func(q): return q.get("id", "") != "maptest")
	# the fog's save keys still load (rmapE / rmapN / rwp)
	g.world2.fog_store()
	check(g.prog.has("rmapE") and g.prog.has("rmapN") and g.prog.has("rwp"), "the fog keeps its save keys")
	var old_fog = Atlas.C().get("fog")
	Atlas.C()["fog"] = "#40a020"   # a colour no old code would use: the stain must follow data/atlas.json
	g.world2.fog_dirty = true
	g.world2.fog_texture()
	var fi: Image = g.world2.fog_img   # the picture behind the texture (a headless texture keeps its first image)
	var fc := Atlas.col("fog")
	var found := false
	for k in 2000:
		var c: Color = fi.get_pixel((k * 37) % fi.get_width(), (k * 53) % fi.get_height())
		if c.a > 0.5: found = absf(c.r - fc.r) < 0.02 and absf(c.g - fc.g) < 0.02 and absf(c.b - fc.b) < 0.02; break
	check(found, "unseen land takes its stain colour from data/atlas.json")
	Atlas.C()["fog"] = old_fog; g.world2.fog_dirty = true
	# the HUD minimap
	Settings.S["minimap"] = true
	await frames(4)
	check(Atlas.mini_tex != null and Atlas.mini_tex.get_width() == 64, "the wild minimap is drawn in the atlas inks")
	check(Atlas.mini_at.distance_to(Vector2(p.x, p.z)) < 2.0, "and follows you")
	Settings.S["blueTheme"] = true; UiTheme.apply(g)
	check(g.hud.mini_ci != null and g.hud.mini_ci.material != UiTheme.mat and g.hud.material == UiTheme.mat, "the minimap's layer stays off the deep-blue theme (the rest of the HUD keeps it)")
	# inside a gate: the dungeon minimap shows what you have explored
	var Q3: Dictionary = g.gates.debug_spawn("D", "bone_ossuary", none)
	g.gates.enter(Q3)
	await frames(20)
	var d = g.dun
	var nseen := 0
	for k in d.seen.size(): nseen += 1 if d.seen[k] else 0
	var dt: ImageTexture = Atlas.dun_mini(d, false, 1.0)
	var di := dt.get_image()
	var fl: Color = Atlas._mini_pal().dun_floor
	var light := 0
	for j in d.N:
		for i in d.N:
			if d.seen[j * d.N + i] and d.map[j * d.N + i] == 0:
				var c := di.get_pixel(i * 4 + 2, j * 4 + 2)
				if c.get_luminance() > fl.get_luminance() * 0.7: light += 1
	check(nseen > 0 and light > 0, "the dungeon minimap shows explored floor in parchment (%d seen tiles, %d light)" % [nseen, light])
	g.gates.leave()
	await frames(5)
	print("MAPATLASTEST %s (%d failed)" % ["OK" if fails == 0 else "FAILED", fails])
	get_tree().quit()


## the wheel turned from the whole world in to your own feet, a step at a time: no name (lands, kingdoms, towns, gates, marks)
## lies on another, on your arrow, the key, the title or the help line, none runs under the frame, and a land's name stands on
## that land. With the whole world in sight every land you may know of is named.
func letters(who: String) -> void:
	var WM = g.worldmap; WM.open(); await frames(2)
	var e := InputEventMouseButton.new(); e.pressed = true; e.button_index = MOUSE_BUTTON_WHEEL_DOWN; e.position = WM.to_screen(WM._me())
	for k in 30: WM._gui_input(e)
	e.button_index = MOUSE_BUTTON_WHEEL_UP
	var far := 0; var steps := 0; var most := 0; var bad: Array = []
	while steps < 40:
		WM.queue_redraw(); await frames(2)
		var T: Array = WM.taken; var at := " at zoom %.3f" % WM.zoom
		for i in range(4, T.size()):
			if range(i).any(func(k): return T[i].intersects(T[k])): bad.append("a name lies on another thing" + at)
			if not WM.view().encloses(T[i]): bad.append("a name runs under the frame" + at)
		for bk in WM.lands:
			var c: Vector2 = WM.to_map(WM.lands[bk].get_center()); var on := Wild.land_at(c.x, c.y)
			if on != bk and not (bk == "orr" and on.begins_with("orr_")): bad.append("%s is lettered on %s%s" % [bk, on, at])
		if steps == 0: far = WM.lands.size()
		steps += 1; most = maxi(most, T.size() - 4)
		if WM.zoom >= 3.0: break
		e.position = WM.to_screen(WM._me()); WM._gui_input(e)
	var all: int = WM.land_rects().size() - int(not g.world2.known(Wild.ORR_X0 + Wild.ORR_S / 2.0, Wild.ORR_Z0 + Wild.ORR_S / 2.0))   # Orrin's Silence is not told before you find it
	check(bad.is_empty() and steps > 10, "%s: every name on the map has its own place, over %d steps of the wheel (up to %d names)%s" % [who, steps, most, "" if bad.is_empty() else ": %d faults, %s" % [bad.size(), str(bad.slice(0, 5))]])
	check(far == all, "%s: the whole world in sight, and every land in it named (%d of %d)" % [who, far, all])
	WM.close()


func found_all() -> void:
	var p = g.player
	g.world2.fog.fill(1); g.world2.fog_dirty = true
	for q in Vast.giants(): g.vast.st().found[q.id] = 1; g.vast.st().meet[q.id] = 9
	for id in Structs.by: g.prog.get_or_add("rstD", {})[id] = {"ex": true, "lore": true, "puz": true, "fl": 99, "t": 1.0}
	for P in g.transport.posts: g.transport.S().port["s_" + str(P.id)] = true
	for H in Realms.homes: g.prog.homes[H.id] = true
	for r in ["E", "D", "C", "A", "S"]: g.gates.debug_spawn(r, "bone_ossuary", {"red": false, "double": false, "mismatch": false})
	for i in 7: g.world2.wp.append({"x": roundi(p.x + 200.0 * cos(i)), "z": roundi(p.z + 200.0 * sin(i))})
	for i in 3: g.quests.gd().q.append({"id": "maptest", "t": "bounty", "nm": "Grim Test %d" % i, "x": p.x + 160.0 * (i + 1), "z": p.z + 20.0, "n": 1, "have": 0, "bk": "plains"})
