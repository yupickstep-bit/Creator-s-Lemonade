extends Node
## The structure framework: placement, kits, discovery, writings, interiors with floors, puzzles and guardians,
## the Sealed Door, the Discovery Journal. Run: -- --structstest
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
	var S: Structs = g.structs
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	var L: Array = Structs.list
	var cats = {}
	for q in L: cats[Structs.T[q.t].cat] = true
	check(L.size() >= 80 and cats.size() >= 7, "%d places across all seven kinds of place" % L.size())
	check(L.all(func(q): return Wild.land_at(q.x, q.z) == q.land), "every place stands in its own land")
	var far_ok := true
	for i in L.size():
		for j in range(i + 1, L.size()):
			if Vector2(L[i].x - L[j].x, L[i].z - L[j].z).length() < 60.0: far_ok = false
	check(far_ok, "no two places crowd each other")
	check(L.all(func(q): return q.has("leg") or (Structs.name_of(Structs.T[q.t], q.seed) == q.name and q.name.length() > 4)), "names from the old tongues, the same every time")
	# a place with an interior and a puzzle
	var cand: Array = L.filter(func(q): return Structs.T[q.t].has("in") and Structs.T[q.t].has("puz") and not Structs.T[q.t].has("locked") and not q.has("leg") and int(q.nf) >= 2)
	check(not cand.is_empty(), "some places go deeper than one floor and hold a puzzle")
	var cs: Array = cand.filter(func(q): var K0 := Structs.Kit.new(q, true); return K0.solid.size() + K0.strips.size() > 10)
	var P: Dictionary = cs[0] if not cs.is_empty() else cand[0]
	var TT: Dictionary = Structs.T[P.t]
	var K := Structs.Kit.new(P, true)
	var solid_hits := 0
	for c in K.solid:
		var w := Structs.world_of(P, Vector2(c.x + 0.5, c.y + 0.5))
		if g.wild.is_wall(w.x, w.y): solid_hits += 1
	g.enter_wild()
	await frames(3)
	var dw := Structs.world_of(P, Structs.door_at(P))
	p.x = dw.x; p.z = dw.y + 60.0
	S.stream_t = 0.0
	for i in 30:   # (one big thing a frame: Game.turn)
		await frames(1)
		if S.built.has(P.id): break
	check(S.built.has(P.id), "coming near %s builds it" % P.name)
	solid_hits = 0
	for c in K.solid:
		var w2 := Structs.world_of(P, Vector2(c.x + 0.5, c.y + 0.5))
		if g.wild.is_wall(w2.x, w2.y): solid_hits += 1
	var thin_hits := 0
	var BX: Array = Structs.boxes_of(P, K)
	for b: PackedFloat32Array in BX:
		if g.wild.is_wall(b[0], b[1]): thin_hits += 1
	check(K.solid.is_empty() or solid_hits >= K.solid.size() / 2, "its walls are solid (%d of %d tiles)" % [solid_hits, K.solid.size()])
	check(thin_hits == BX.size(), "and its thin walls and furniture too (%d of %d)" % [thin_hits, BX.size()])
	S.stream_t = 0.0
	await frames(2)
	check(S.dd().has(P.id) and not S.known(P.id), "seen from afar: an unknown landmark")
	p.x = dw.x; p.z = dw.y + 1.0
	S.stream_t = 0.0
	await frames(2)
	check(S.known(P.id), "up close it has a name")
	check(not g.wild.is_wall(dw.x, dw.y), "the way in is open")
	var st = S.near_station()
	check(st != null and st.key == "door", "a way in (%s)" % (st.n if st else "-"))
	var lore: Array = S.lore(P)
	check(lore.size() == 3 and lore[0].contains(P.name), "its history: who built it and what happened")
	S.read(P.id); await frames(2); g.stations.close()
	check(S.dd()[P.id].get("lore", false), "reading it copies it into the journal")
	# inside
	# a signpost by its way in, no words in the air; how dangerous it is inside is said outside, and is true
	var B0: Dictionary = S.built[P.id]
	var door: Array = B0.st.filter(func(s): return s.key == "door")
	check(B0.has("sign") and B0.sign.find_children("*", "Label3D", true, false).all(func(l): return l.billboard == BaseMaterial3D.BILLBOARD_DISABLED and l.text == (P.name if S.known(P.id) else "Way in")), "a signpost by the way in, no floating words")
	check(S.here(P.x, P.z).get("id", "") == P.id and S.here(P.x + 90.0, P.z).is_empty(), "the HUD names the ruin you stand at")
	S.enter(P.id)
	check(not door.is_empty() and str(door[0].n).ends_with("Danger %d" % g.floor_n), "the danger said outside is the danger inside: \"%s\", first floor %d" % [door[0].n, g.floor_n])
	await frames(3)
	check(g.in_cave and g.cave.get("st", "") == P.id and int(g.cave.fl) == 0, "inside %s, floor 1 of %d" % [P.name, P.nf])
	var nx: Array = S.inside.filter(func(o): return o.key == "next")
	check(nx.size() == 1, "stairs lead on")
	var rooms0: int = g.dun.rooms.size()
	S.onward()
	await frames(2)
	check(int(g.cave.fl) == 1, "onward to floor 2")
	S.back()
	await frames(2)
	check(int(g.cave.fl) == 0 and g.dun.rooms.size() == rooms0, "back the way you came, to the same floor as before")
	while int(g.cave.fl) < int(P.nf) - 1:
		S.onward(); await frames(2)
	check(S.inside.filter(func(o): return o.key == "next").is_empty(), "the last floor: as far as it goes")
	var pz: Array = S.inside.filter(func(o): return o.key == "puz")
	check(pz.size() == 3 and S.inside.any(func(o): return o.key == "clue"), "a puzzle (%s) and its clue" % S.puz.get("k", "-"))
	if pz.size() == 3:
		if Structs.PZ[S.puz.k].m == "match":
			for i in 3:
				while S.puz.set[i] != S.puz.tgt[i]: S.puz_use(pz[i])
		else:
			S.puz_use(pz[S.puz.order[1]])
			check(S.puz.hit.is_empty(), "bells struck out of order clash")
			for i in 3: S.puz_use(pz[S.puz.order[i]])
		check(S.puz.done and S.dd()[P.id].get("puz", false) and g.pickups.any(func(q): return q.get("rst", "") == "rst_%s_puz" % P.id), "solved: a hidden compartment opens")
	var gd = g.enemies.filter(func(e): return e.get_meta("rstG", "") == P.id)
	if TT.has("guard"):
		check(gd.size() == 1, "the place's guardian waits on the last floor")
		if gd.size() == 1:
			gd[0].hp = 0.0; g.kill(gd[0])
			check(S.dd()[P.id].get("guard", false), "and remembers being beaten")
	var ch = g.pickups.filter(func(q): return q.get("rst", "") != "")
	if not ch.is_empty():
		var cid: String = ch[0].rst
		g.near_pick = ch[0]; g._interact_rest()
		check(S.opened(cid), "chests are never opened twice")
	# out again
	while int(g.cave.fl) > 0: S.back(); await frames(2)
	S.back()
	await frames(3)
	check(g.in_wild and not g.in_cave and Vector2(p.x - dw.x, p.z - dw.y).length() < 3.0, "the stairs out lead back to the door")
	# the Sealed Door
	var SD: Array = L.filter(func(q): return q.t == "x_door")
	if not SD.is_empty():
		var have: int = S.dd().values().filter(func(e): return e.get("puz", false)).size()
		S.enter(SD[0].id)
		check(not g.in_cave and have < 3, "the Sealed Door won't open for someone who has solved %d puzzles" % have)
		for q in L.slice(0, 3): S.mark(q.id).puz = true
		S.enter(SD[0].id)
		await frames(2)
		check(g.in_cave and S.dd()[SD[0].id].get("unsealed", false), "three solved, and it grinds open")
		S.back(); await frames(2)
		while g.in_cave: S.back(); await frames(2)
	# the journal and the map
	g.stations.open("discover"); await frames(2)
	g.stations.jf = "tower"; await frames(2); g.stations.close()
	check(S.dd().size() >= 2, "the Discovery Journal lists what you've found (%d)" % S.dd().size())
	g.worldmap.open(); await frames(2); g.worldmap.close()
	g.save_now()
	var prg := Saves.load_prog(5)
	check(prg.get("rstD", {}).has(P.id) and prg.rstD[P.id].get("puz", false), "it all saves")
	g.enter_town(false, true)
	await frames(2)
	check(S.built.is_empty(), "and goes away when you leave the wilds")
	Saves.delete_slot(5)
	print("STRUCTSTEST ", "OK" if fails == 0 else "FAILED", " (%d failed)" % fails)
	get_tree().quit()
