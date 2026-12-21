extends Node
## Aldmoor in full: districts, walking into the keep, the Adventurers' Hall and your house, the Royal Housing
## Office, furnishing, Well Rested, the garden, waking at home, Lower Aldmoor and the Outer Ward. Run: -- --aldmoortest
var g
var fails = 0

func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok: fails += 1


func frames(n: int) -> void:
	for i in n: await get_tree().process_frame


func has_st(k) -> bool:
	return g.town.stations.any(func(s): return s.key == k)


## walk in a straight line, a little at a time, as you would: false if a wall stops you
func walk(a: Vector2, b: Vector2) -> bool:
	var p = g.player
	p.x = a.x; p.z = a.y
	var n := ceili(a.distance_to(b) / 0.08)
	for i in range(1, n + 1):
		var q := a.lerp(b, float(i) / n)
		if g.dun.collide(q.x, q.y, 0.3): return false
		p.x = q.x; p.z = q.y
		g.town.tick(1.0 / 30.0)
	return true


func _ready() -> void:
	g = get_parent()
	await get_tree().process_frame
	Saves.delete_slot(5)
	g.new_game(5)
	g.talk_ui.no_intros = true
	await frames(3)
	var p = g.player
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	# districts
	check(Aldmoor.district(20.0, 5.0) == "Market Row" and Aldmoor.district(10.0, 40.0) == "the Gate Ward" and Aldmoor.district(62.0, 40.0) == "Castle Square" and Aldmoor.district(40.0, 40.0) == "the Plaza" and Aldmoor.district(20.0, 66.0) == "the South Ward", "Aldmoor has five districts")
	check(not has_st("door:castle") and not has_st("door:hall") and not has_st("door:house") and has_st("housing"), "the keep and the Hall are walked into (no door stations), the Housing Office, and no house yet")
	var S0: Array = AldmoorMap.STALLS[0]
	check(g.dun.is_wall(float(S0[0]), float(S0[1])), "market stalls stand in Market Row")
	# the keep: walk up the forecourt and in through its doors
	var dx: float = AldmoorMap.KEEP_DOOR.get_center().x
	var dz: float = float(AldmoorMap.KEEP_DOOR.end.y)
	var folk0: Array = g.people.list.map(func(f): return f.node)
	check(walk(Vector2(dx, dz + 5.0), Vector2(dx, dz - 6.0)) and g.town.room == "castle" and g.town.inside == "", "walk up the forecourt and in through the keep's doors")
	check(g.town.stations.filter(func(s): return s.key == "person" and s.get("room") is Rect2 and g.town.room_at(s.x, s.z) == "castle").size() == 3, "inside Castle Aldmoor: the court")
	var ct = null
	for s in g.town.stations:
		if s.key == "person": p.x = s.x; p.z = s.z; break
	ct = g.talk_target()
	check(ct != null and ct.key.begins_with("n:"), "you can talk to the court (%s)" % (ct.name if ct else "-"))
	check(walk(Vector2(dx, dz - 6.0), Vector2(dx, dz + 5.0)) and g.town.room == "", "and back out the keep's doors onto the forecourt")
	var folk1: Array = g.people.list.map(func(f): return f.node)
	check(g.town.inside == "" and g.people.list.size() == 14 and folk0 == folk1, "back in the streets with everyone, the same people (nothing rebuilt)")
	# the Adventurers' Hall: its doors face north onto the bailey
	var HR: Dictionary = g.town.rooms.filter(func(r): return r.id == "hall")[0]
	var hd: Vector2 = HR.door; var hn: Vector2 = HR.nv
	check(walk(hd + hn * 3.0, hd - hn * 4.0) and g.town.room == "hall", "walk in through the Adventurers' Hall's doors")
	check(g.town.stations.filter(func(s): return s.key == "person" and g.town.room_at(s.x, s.z) == "hall").size() == 6 and has_st("guild"), "the Adventurers' Hall: six adventurers and the guild board")
	check(not g.dun.is_wall(p.x, p.z), "you stand inside on open floor")
	check(walk(hd - hn * 4.0, hd + hn * 3.0) and g.town.room == "", "and out again")
	# the Housing Office
	p.coins = 100
	check(Aldmoor.act(g, "build", "stone") == "Not enough coins." and int(Aldmoor.rh(g).tier) == 0, "a house costs money")
	p.coins = 100000
	g.stations.open("housing")
	g.stations.act("hbuild", "elven")
	var R = Aldmoor.rh(g)
	check(int(R.tier) == 1 and R.style == "elven" and p.coins == 100000 - 1500 and has_st("hbed") and g.town.rooms.any(func(r): return r.id == "house"), "build an Elven Cottage: it stands on your plot at once, with a bed")
	check(Aldmoor.act(g, "buy") == "", "you can't buy a second house")
	g.stations.act("hup", null)
	check(int(R.tier) == 2, "grow it into a Townhouse")
	for k in ["chest", "chest", "chest", "chest", "forge", "garden", "fire", "rug", "plant", "banner"]: Aldmoor.act(g, "furn", k)
	check(int(R.f.chest) == 3 and int(R.f.forge) == 1 and int(R.f.fire) == 1, "furnish it: chests up to the Townhouse's limit, a forge, a garden, a fire")
	g.stations.act("hstyle", "dwarven")
	check(R.style == "dwarven", "restyle it")
	g.stations.close()
	# inside your house: walk in through its door
	var HO: Dictionary = g.town.rooms.filter(func(r): return r.id == "house")[0]
	var od: Vector2 = HO.door; var on: Vector2 = HO.nv
	check(walk(od + on * 3.0, od - on * 2.5) and g.town.room == "house", "walk in through your Townhouse's door")
	for k in ["hbed", "hchest", "hforge", "hgarden", "hfire"]: check(has_st(k), "your house has " + k)
	# Well Rested
	p.hp = 5.0
	g.sky.tod = 0.7
	var d0: int = g.sky.dayn
	var msg := Aldmoor.sleep(g)
	check(p.hp == p.max_hp and g.people.buffs.has("rest") and g.sky.dayn == d0 + 1 and g.sky.tod < 0.1, "sleep through the night and wake Well Rested")
	check(absf(g.people.dmg_mul() - 1.08) < 0.001 and g.people.regen_add() >= 2.0, "Well Rested: +8% damage and +2 regen")
	Aldmoor.warm(g)
	check(g.people.regen_add() >= 4.0, "and the fire adds +2 regen")
	var m0: int = p.mats.values().reduce(func(a, b): return a + b, 0)
	Aldmoor.harvest(g)
	var m1: int = p.mats.values().reduce(func(a, b): return a + b, 0)
	check(m1 > m0 and Aldmoor.harvest(g).begins_with("Nothing"), "the garden gives a harvest every 20 minutes")
	# you wake at home
	p.hp = 0.0
	g.die()
	await frames(3)
	check(g.in_town and g.town.room_at(p.x, p.z) == "house", "after a fall you wake up in your own house")
	# the Outer Ward and Lower Aldmoor
	g.enter_wild()
	await frames(5)
	check(Aldmoor.in_ward(g, p.x, p.z), "outside the gate: the Outer Ward")
	var LA := Aldmoor.low_at(g)
	p.x = LA.x - 25.0; p.z = LA.y
	await frames(3)
	check(not g.low.is_empty() and g.low.boxes.size() == 10 and g.low.folk.size() == 3, "Lower Aldmoor along the west road: ten houses and three people")
	var B: Rect2 = g.low.boxes[0]
	p.x = B.get_center().x; p.z = B.get_center().y
	Aldmoor.low_collide(p, g.low.boxes)
	check(not B.has_point(Vector2(p.x, p.z)), "its houses are solid")
	var f0 = g.low.folk[0]
	p.x = f0.x + 0.5; p.z = f0.z
	var tt = g.talk_target()
	check(tt != null and tt.name == "Old Maren", "talk to Old Maren of the Gatehouse Rest")
	p.x = LA.x + 400.0
	await frames(3)
	check(g.low.is_empty(), "and it goes away when you're far off")
	# it saves, and old saves load
	g.save_now()
	var prg := Saves.load_prog(5)
	check(int(prg.get("rh", {}).get("tier", 0)) == 2 and prg.rh.f.has("garden"), "your house saves")
	g.prog.erase("rh")
	check(int(Aldmoor.rh(g).tier) == 0, "a save from before houses has none")
	Saves.delete_slot(5)
	print("ALDMOORTEST ", "OK" if fails == 0 else "FAILED", " (%d failed)" % fails)
	get_tree().quit()
