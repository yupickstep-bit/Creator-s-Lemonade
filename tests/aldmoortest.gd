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


class Body:
	var x := 0.0
	var z := 0.0
	func _init(ax: float, az: float) -> void: x = ax; z = az


## push a body toward a point a little at a time through the dungeon's own move (thin walls and all)
func push(dun: Dungeon, b: Body, to: Vector2, st: float, n: int, r: float) -> void:
	for i in n:
		var d := Vector2(to.x - b.x, to.y - b.z)
		if d.length() < 0.01: return
		var s := d.limit_length(st)
		dun.move(b, s.x, s.y, r)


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
	check(g.town.stations.filter(func(s): return s.key == "person" and s.get("room") is Rect2 and g.town.room_at(s.x, s.z) == "castle").size() == 2, "inside Castle Aldmoor: the court")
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
	# nobody stands in two places (Captain Veyra sat in this hall as well as in the castle, the Royal Steward there as well as in his
	# Treasury), and the board in the hall is a board: talking to it was talking to the Guild Master, who sits in his office
	var who: Array = g.town.stations.filter(func(s): return s.node != null).map(func(s): return str(s.n) if s.key == "person" else str(Talk.KIND.get(s.key, ""))).filter(func(n): return n != "") + g.people.list.map(func(f): return str(f.name))
	var bd: Dictionary = g.town.stations.filter(func(s): return s.n == "the guild board")[0]; var at0 := Vector2(p.x, p.z)
	p.x = bd.x; p.z = bd.z; ct = g.talk_target(); p.x = at0.x; p.z = at0.y
	check(ct == null or ct.key != "n:the Guild Master", "you can't talk to a board (%s)" % (ct.name if ct else "nobody"))
	check(who.has("Captain Veyra") and who.has("the Royal Steward") and who.all(func(n): return who.count(n) == 1), "everyone in Aldmoor is in one place at a time (%s)" % [who.filter(func(n): return who.count(n) > 1)])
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
	# whoever waits for the dark can sleep the day away (play-through, 23 Dec 2026: minutes of standing about): a nap first, then until nightfall
	check(not Aldmoor.tired(g) and Aldmoor.bed_does(g) == "take a nap", "just out of bed you can only nap: no day after day for the wishes")
	g.sky.tod = 0.4; g.people.buffs.rest = 500.0
	check(Aldmoor.bed_does(g) == "take a nap", "in the afternoon you nap")
	msg = Aldmoor.sleep(g)
	check(g.sky.tod == 0.4 and "Lie down again" in msg and Aldmoor.bed_does(g) == "sleep until nightfall", "and may lie down again: \"%s\"" % msg)
	msg = Aldmoor.sleep(g)
	check(g.sky.dayn == d0 + 1 and g.mounts.night() and g.lemon.night() and g.vast._night() and "nightfall" in msg, "to sleep until nightfall, the same day: all that waits for the dark is out (%.2f)" % g.sky.tod)
	msg = Aldmoor.sleep(g)
	check(g.sky.dayn == d0 + 2 and g.sky.tod < 0.1 and "through the night" in msg, "and then until morning")
	g.sky.tod = 0.01; Aldmoor.sleep(g)
	check(g.sky.dayn == d0 + 2 and g.sky.tod > 0.02, "before half past six it is the new day already: sleeping on does not skip one")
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
	for i in 30:   # (one big thing a frame: Game.turn)
		await frames(1)
		if not g.low.is_empty(): break
	check(not g.low.is_empty() and g.low.houses.size() == 10 and g.low.folk.size() == 10, "Lower Aldmoor along the west road: ten walk-in houses and ten people (%d, %d)" % [g.low.get("houses", []).size(), g.low.get("folk", []).size()])
	# every house (package B): its floor stamped over the trees, thin walls that stop you and monsters from both sides,
	# and a doorway you (and a monster of the grid's size) walk in through
	var floor_ok := true; var walls_ok := true; var mon_ok := true; var door_ok := true; var mon_door := true; var lane := true
	for P: Dictionary in Aldmoor.low_plans:
		var r: Rect2 = P.rect
		for j2 in range(int(r.position.y), int(r.end.y)):
			for i2 in range(int(r.position.x), int(r.end.x)):
				if g.wild.tile(i2, j2) != Wild.T_HFLOOR: floor_ok = false
		var c: Vector2 = r.get_center()
		var nv: Vector2 = P.nv
		var back: Vector2 = c - nv * (float(P.deep) / 2.0 + 1.5)
		for rr: float in [0.22, 0.42, 0.7]:
			var b := Body.new(back.x, back.y)
			push(g.wild, b, c, 0.08, 200, rr)
			if Interiors.hit_point(P.foot, b.x, b.z, 0.0):
				if rr < 0.3: walls_ok = false
				else: mon_ok = false
		var b2 := Body.new(c.x, c.y)   # and from inside, out through the back
		push(g.wild, b2, Roads.at_in(P, 0.0, 1.6), 0.08, 200, 0.22)
		push(g.wild, b2, back, 0.08, 200, 0.22)
		if Vector2(b2.x, b2.z).distance_to(back) < 0.5: walls_ok = false
		var deep_in: Vector2 = Roads.at_in(P, 0.0, 1.6)
		for rr: float in [0.22, 0.42]:
			var b3 := Body.new((P.out as Vector2).x + nv.x, (P.out as Vector2).y + nv.y)
			push(g.wild, b3, P.out, 0.08, 100, rr)
			push(g.wild, b3, P["in"], 0.08, 100, rr)
			push(g.wild, b3, deep_in, 0.08, 100, rr)
			if Vector2(b3.x, b3.z).distance_to(deep_in) > 0.05:
				if rr < 0.3: door_ok = false
				else: mon_door = false
		for it: Dictionary in P.items:
			if it.solid and absf(float(it.a)) < 0.6 + 0.2 and float(it.kk) < 1.2: lane = false
	check(floor_ok, "each house's footprint is house floor (no tree grows in a house)")
	var level := 0.0
	for H: Dictionary in g.low.houses:
		var r: Rect2 = (H.P as Dictionary).rect
		for q: Vector2 in [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y), (H.P as Dictionary).out]:
			level = maxf(level, absf(Wild.gy(q.x, q.y) - float(H.y0)))
	check(level < 0.1, "the ground is laid flat under every house: its floor, corners and doorstep agree (%.2f m)" % level)
	check(walls_ok, "its walls are solid from outside and from inside")
	check(mon_ok, "and a monster (radius 0.42 and 0.7) walking at a house from behind is stopped by its wall")
	check(door_ok and lane, "you walk in through every door, and nothing stands in the way in")
	check(mon_door, "a monster of radius 0.42 gets in through a door too")
	var P0: Dictionary = Aldmoor.low_plans[0]
	check(str(P0.side) == "s" and str(Aldmoor.low_plans[4].side) == "n", "the houses north of the road face south, the ones south of it north")
	# the door opens as you come up to it
	var H0: Dictionary = g.low.houses[0]
	p.x = (P0.out as Vector2).x; p.z = (P0.out as Vector2).y
	await frames(60)
	check(float((H0.doors[0] as Dictionary).open) > 0.9, "the Gatehouse Rest's door swings open as you come up to it")
	var beds := 0; var pallets := 0
	for it: Dictionary in P0.items: if str(it.k) == "bed": beds += 1
	for it: Dictionary in (Aldmoor.low_plans[1] as Dictionary).items: if str(it.k) == "pallet": pallets += 1
	check(beds == 3 and pallets == 2, "the Gatehouse Rest has three beds, a cottage two straw pallets (%d, %d)" % [beds, pallets])
	# who lives here, day and night
	var maren: Dictionary = g.low.folk[0]
	g.sky.tod = (10.0 - 6.0) / 24.0
	for k in 500: Aldmoor.low_tick(g, 0.1)
	var day_ok := true
	var corwen: Dictionary = {}
	for v: Dictionary in g.low.folk:
		var HP: Dictionary = (g.low.houses[int(v.hi)] as Dictionary).P
		if str(v.name).begins_with("Corwen"):
			corwen = v
			if Interiors.hit_point(HP.foot, float(v.x), float(v.z), 0.0): day_ok = false
		elif not Interiors.hit_point(HP.room, float(v.x), float(v.z), 0.0) or bool(v.asleep): day_ok = false
	check(day_ok and not corwen.is_empty(), "by day everyone is at work at home, Corwen out by his cart")
	check(Interiors.hit_point(P0.room, float(maren.x), float(maren.z), 0.0) and str(maren.name) == "Old Maren", "Old Maren keeps the Gatehouse Rest from inside, behind her bar")
	p.x = float(maren.x) + 0.6; p.z = float(maren.z)
	var tt = g.talk_target()
	check(tt != null and tt.name == "Old Maren" and tt.key == "n:Old Maren", "talk to Old Maren of the Gatehouse Rest (same key as before)")
	var pell_ok := false
	for v: Dictionary in g.low.folk:
		if str(v.name) == "Sister Pell": pell_ok = int(v.hi) == 3 and Interiors.hit_point((Aldmoor.low_plans[3] as Dictionary).room, float(v.x), float(v.z), 0.0)
	check(pell_ok, "Sister Pell is in her shrine house")
	g.sky.tod = (20.0 - 6.0) / 24.0
	for k in 400: Aldmoor.low_tick(g, 0.1)
	var sat := 0
	for v: Dictionary in g.low.folk: if str(v.pose) == "sit_eat": sat += 1
	check(sat >= 5, "in the evening they sit at table at home (%d seated)" % sat)
	g.sky.tod = (23.0 - 6.0) / 24.0
	for k in 600: Aldmoor.low_tick(g, 0.1)
	var night_ok := true
	for v: Dictionary in g.low.folk:
		var HP: Dictionary = (g.low.houses[int(v.hi)] as Dictionary).P
		if not Interiors.hit_point(HP.room, float(v.x), float(v.z), 0.0) or not bool(v.asleep): night_ok = false; print("  awake or out at 23:00: ", v.name)
	check(night_ok, "at 23:00 all ten are asleep at home (Corwen too, in his house)")
	p.x = float(maren.x) + 0.6; p.z = float(maren.z)
	tt = g.talk_target()
	check(tt != null and tt.name == "Old Maren" and bool(tt.extra.get("asleep", false)), "and you can wake Old Maren in her bed")
	p.x = LA.x + 400.0
	await frames(3)
	check(g.low.is_empty() and not Interiors.houses.has("low"), "and it goes away when you're far off")
	check(g.wild.collide((P0.rect as Rect2).get_center().x, (P0.rect as Rect2).position.y + 0.15, 0.22), "but its walls stay solid while it isn't drawn (they're stamped with the world)")
	# it saves, and old saves load
	g.save_now()
	var prg := Saves.load_prog(5)
	check(int(prg.get("rh", {}).get("tier", 0)) == 2 and prg.rh.f.has("garden"), "your house saves")
	g.prog.erase("rh")
	check(int(Aldmoor.rh(g).tier) == 0, "a save from before houses has none")
	Saves.delete_slot(5)
	print("ALDMOORTEST ", "OK" if fails == 0 else "FAILED", " (%d failed)" % fails)
	get_tree().quit()
