extends Node
## Road towns, market rows and claimable homes walk-in (task 59, package C; scripts/roads.gd, places.gd, realms.gd,
## data/homes_roads.json). In one road town: all seven houses are thin-walled walk-in houses you enter from the street
## through a hinged door on the real collision, walls hold from both sides, shops and the inn serve you from inside,
## no counter is a floor-to-ceiling block any more; the four shops of a kingdom's market row the same; a claimable home
## keeps its 8x8 room and stations behind a double door. The townsfolk have names and homes: at 23:00 they are in bed in
## their houses (the guards on watch), can be talked to and are known to be asleep; at 09:00 they are out in the square.
## An old save standing where a new wall is loads free. Run: -- --roadhomestest
var g
var fails := 0


class Body:
	var x := 0.0
	var z := 0.0
	func _init(ax: float, az: float) -> void: x = ax; z = az


func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok: fails += 1


func frames(n: int) -> void:
	for i in n: await get_tree().process_frame


## walk b to each point in turn on the wild's collision, in 8 cm steps; true when it gets to the last
func walk(b, pts: Array) -> bool:
	for to: Vector2 in pts:
		for i in 300:
			var d := Vector2(to.x - b.x, to.y - b.z)
			if d.length() < 0.03: break
			var st := d.limit_length(0.08)
			g.wild.move(b, st.x, st.y, Player.RADIUS)
	var last: Vector2 = pts[pts.size() - 1]
	return Vector2(b.x, b.z).distance_to(last) < 0.1


## walk into a plan's house from 2.5 m out in the street to `to` inside, and back out; then push at a wall from both sides
func walk_in(P: Dictionary, to: Vector2, what: String) -> void:
	var nv: Vector2 = P.nv
	var street: Vector2 = (P.out as Vector2) + nv * 0.5   # (a 2 m alley runs between two of a town's homes)
	var b := Body.new(street.x, street.y)
	var ok_in := walk(b, [P.out, P.door, P["in"], to])
	var inside := Interiors.hit_point(P.room, b.x, b.z, 0.0)
	if not (ok_in and inside):
		var tl: Array = []
		for dj in range(-1, 2):
			for di in range(-1, 2): tl.append(g.wild.tile(floori(b.x) + di, floori(b.z) + dj))
		print("  stuck at (%.2f, %.2f) on the way to %s; tiles round it %s; thin %d" % [b.x, b.z, to, tl, g.wild.thin_at(floori(b.x), floori(b.z)).size()])
	var ok_out := walk(b, [P["in"], P.door, P.out, street])
	check(ok_in and inside and ok_out, "%s: in from the street through the door (%.2f, %.2f), and out again" % [what, b.x, b.z])
	# the back wall from inside, and from outside
	var back_in: Vector2 = Roads.at_in(P, 0.6, float(P.DP) - 0.4)
	b = Body.new(back_in.x, back_in.y)
	walk(b, [back_in - nv * 4.0])
	var still_in := Interiors.hit_point(P.room, b.x, b.z, 0.0)
	var back_out: Vector2 = Roads.at_in(P, 0.6, float(P.DP) + float(P.t) + 1.0)
	b = Body.new(back_out.x, back_out.y)
	walk(b, [back_out + nv * 4.0])
	check(still_in and not Interiors.hit_point(P.foot, b.x, b.z, 0.0), "%s: its back wall holds from inside and from outside" % what)


func _ready() -> void:
	g = get_parent()
	await get_tree().process_frame
	Saves.delete_slot(5)
	g.new_game(5)
	g.talk_ui.no_intros = true
	await frames(3)
	var p = g.player
	var RD: Roads = g.roads
	g.enter_wild()
	await frames(3)
	var T: Dictionary = Realms.towns[0]
	p.x = T.x + 0.5; p.z = T.z + 2.5
	g.sky.tod = 0.125   # 09:00
	await frames(4)
	RD.tick(0.1)
	check(RD.built.has(T.id), "%s is built" % T.name)
	var L: Array = Roads.plans.get(T.id, [])
	check(L.size() == 7 and (Interiors.houses.get(T.id, []) as Array).size() == 7, "its seven houses are walk-in houses (%d plans, %d drawn)" % [L.size(), (Interiors.houses.get(T.id, []) as Array).size()])
	check(not T.has("doors") and not T.has("houses"), "no new keys on the town's own record (layouttest hashes it)")
	var blank: Array = []   # every road town's front doors have 2.2 m of open ground before them (P2#15: house 6 faced house 5's wall)
	for T2: Dictionary in Realms.towns:
		var L2: Array = Roads.plans.get(T2.id, [])
		for hi2 in L2.size():
			var P2: Dictionary = L2[hi2]
			var dq: Vector2 = (P2.door as Vector2) + (P2.nv as Vector2) * 2.2
			if g.wild.collide(dq.x, dq.y, 0.25): blank.append("%s %d" % [T2.name, hi2])
	check(blank.is_empty(), "every road-town door opens on 2.2 m of open ground (%d towns; %s)" % [Realms.towns.size(), blank])
	var TS: Array = RD.stations.filter(func(s): return s.get("town", "") == T.id)
	for hi in L.size():
		var P: Dictionary = L[hi]
		var to: Vector2 = P["in"]
		var st = null
		for s in TS:
			if (s.room as Rect2).has_point(Roads.at_in(P, 0.0, 1.0)): st = s
		if st != null: to = Vector2(st.x, st.z)
		walk_in(P, to, "%s house %d" % [T.name, hi])
		if st != null:
			p.x = st.x; p.z = st.z
			var ns = RD.near_station()
			check(ns == st, "%s house %d: %s serves you from inside" % [T.name, hi, st.n])
	check(TS.size() == 4, "an inn and three shops (%d)" % TS.size())
	var pillars := 0
	for c in Realms.counters:
		if Vector2(c.x - T.x, c.y - T.z).length() < 26.0: pillars += 1
	check(pillars == 0, "no shop counter here is a solid house tile drawn as a 3 m block (%d)" % pillars)
	# the hinged door opens for you and shuts behind you
	for H: Dictionary in Interiors.houses[T.id]:   # nobody else about for this (anyone near swings a door)
		for v in H.res: v.vis = false
	var H0: Dictionary = (Interiors.houses[T.id] as Array)[1]
	var P1: Dictionary = H0.P
	p.x = (P1.out as Vector2).x; p.z = (P1.out as Vector2).y
	Interiors.frame(g, 0.5); Interiors.frame(g, 0.5)
	var dr: Dictionary = (H0.doors as Array)[0]
	var opened: float = float(dr.open)
	p.x = T.x + 0.5; p.z = T.z + 2.5
	for i in 4: Interiors.frame(g, 0.5)
	check(opened > 0.9 and float(dr.open) < 0.05, "the shop's door opens as you come up and shuts once you've gone (%.2f, %.2f)" % [opened, float(dr.open)])
	var inn_H: Dictionary = (Interiors.houses[T.id] as Array)[0]
	check(((inn_H.node as Node).find_children("leaf_hinge*", "", true, false)).size() == 2, "the inn has a double door")
	# ---------------------------------------------------------------- the townsfolk
	var C: Dictionary = RD.crowds.get(T.id, {})
	var F: Array = C.get("list", [])
	check(F.size() == 12, "twelve townsfolk (%d)" % F.size())
	var keys := F.map(func(v): return str(v.key))
	var names := F.map(func(v): return str(v.name))
	check(keys.all(func(k): return k.begins_with("tv:" + T.id + ":")) and names.all(func(n): return n != ""), "each has a key and a name: %s" % ", ".join(names))
	check(F.filter(func(v): return int(v.hi) >= 0).size() == 10, "ten have a home here (the two guards keep watch)")
	# the same names and faces next visit
	RD.unbuild(T.id)
	RD.build_town(T); RD.town_crowd(T)
	var names2: Array = (RD.crowds[T.id].list as Array).map(func(v): return str(v.name))
	check(names2 == names, "the same people next time you come")
	# 19:30: everyone walks home; 23:00: in bed
	F = RD.crowds[T.id].list
	g.sky.tod = (19.5 - 6.0) / 24.0
	for i in 900: RD._crowds(0.1)
	g.sky.tod = (23.0 - 6.0) / 24.0
	for i in 300: RD._crowds(0.1)
	var Hs: Array = Interiors.houses[T.id]
	var abed := 0; var homed := 0; var bad: Array = []
	for v in F:
		if int(v.hi) < 0: continue
		homed += 1
		var H: Dictionary = Hs[int(v.hi)]
		var sp: Dictionary = Interiors.night_spot(H, int(v.ri), 23.0)
		if bool(v.asleep) and Vector2(v.x, v.z).distance_to(sp.at) < 0.1 and Interiors.hit_point((H.P as Dictionary).room, v.x, v.z, 0.0): abed += 1
		else: bad.append("%s (%s, %s)" % [v.name, v.mode, v.pose])
	check(abed == homed and homed == 10, "at 23:00 all ten are in bed in their own houses (%d of %d) %s" % [abed, homed, bad])
	var guards: Array = F.filter(func(v): return int(v.hi) < 0)
	check(guards.all(func(v): return Vector2(v.x, v.z).distance_to(Vector2(T.x, T.z)) < 10.0 and not bool(v.asleep)), "the guards keep watch by the lamps")
	var v0: Dictionary = F[0]
	p.x = float(v0.x) + 0.9; p.z = float(v0.z)
	var tt = g.talk_target()
	check(tt != null and str(tt.key).begins_with("tv:" + T.id) and bool(tt.extra.get("asleep", false)), "you can wake someone in bed to talk (%s)" % [tt.name if tt != null else "nobody"])
	check((v0.node as Folk).visible and (v0.node as Folk).still, "and %s is there to see, lying still in bed" % v0.name)
	# 09:00: out again
	g.sky.tod = (9.0 - 6.0) / 24.0
	for i in 600: RD._crowds(0.1)
	var outs := 0
	for v in F:
		var indoors := false
		for H: Dictionary in Hs:
			if Interiors.hit_point((H.P as Dictionary).foot, v.x, v.z, 0.0): indoors = true
		if not indoors and str(v.mode) == "out" and not bool(v.asleep): outs += 1
	check(outs == F.size(), "at 09:00 they are all out in the square (%d of %d)" % [outs, F.size()])
	# you arrive on top of someone: they step aside, and nobody wanders into your face after that
	p.x = float(F[0].x); p.z = float(F[0].z)
	for i in 30: RD._crowds(0.05)
	var gap0 := Vector2(F[0].x - p.x, F[0].z - p.z).length(); var closest := 9.0
	for i in 1200:
		RD._crowds(0.05)
		for v in F: closest = minf(closest, Vector2(v.x - p.x, v.z - p.z).length())
	# someone sent straight through you stands still instead
	F[0].x = p.x + 1.4; F[0].z = p.z; F[0].tx = p.x - 4.0; F[0].tz = p.z
	RD._make_room(F[0]); closest = minf(closest, float(F[0].tx) - p.x)
	check(gap0 > Roads.YOUR_ROOM and closest > 1.0, "whoever you arrive on top of steps aside, and nobody walks into you (%.2f m, then never nearer than %.2f)" % [gap0, closest])
	# ---------------------------------------------------------------- a kingdom's market row
	var kid := ""
	for id in Realms.K:
		if not Realms.K[id].get("home", false): kid = id; break
	var K: Dictionary = Realms.K[kid]
	if not RD.built.has("m:" + kid): RD.build_market(kid)
	var ML: Array = Roads.plans.get("m:" + kid, [])
	var MS: Array = RD.stations.filter(func(s): return s.get("town", "") == "m:" + kid)
	check(ML.size() == 4 and MS.size() == 4, "%s's market: four walk-in shops (%d, %d)" % [K.name, ML.size(), MS.size()])
	for i in ML.size():
		var P: Dictionary = ML[i]
		var st = null
		for s in MS:
			if (s.room as Rect2).has_point(P["in"]): st = s
		walk_in(P, Vector2(st.x, st.z) if st != null else P["in"], "%s market shop %d" % [K.name, i])
	# ---------------------------------------------------------------- a claimable home
	var hm: Dictionary = Realms.homes[0]
	var HP: Dictionary = Places.plans.get("h:" + hm.id, {})
	check(not HP.is_empty() and (HP.room as PackedFloat32Array)[2] > 3.95 and (HP.room as PackedFloat32Array)[2] < 4.05, "a claimable home keeps its 8x8 room")
	if not HP.is_empty():
		walk_in(HP, Vector2(hm.x + 5.0, hm.z + 2.5), hm.name)
		p.x = hm.x + 5.0; p.z = hm.z + 2.5
		await frames(3)
		check(g.places.built.has("h:" + hm.id) and (Interiors.houses.get("h:" + hm.id, [{}])[0].node as Node).find_children("leaf_hinge*", "", true, false).size() == 2, "it is drawn with a double door")
		var ns = g.places.near_station()
		check(ns != null and ns.key == "hchest", "its chest is where it was")
	# ---------------------------------------------------------------- an old save standing in a new wall
	var IP: Dictionary = L[0]
	var wall_pt: Vector2 = Roads.at_in(IP, 1.5, float(IP.DP) + float(IP.t) / 2.0)
	check(g.wild.is_wall(wall_pt.x, wall_pt.y), "a spot inside the inn's new back wall")
	g.enter_town(false)
	await frames(2)
	g.enter_wild(wall_pt)
	await frames(2)
	check(not g.wild.collide(p.x, p.z, Player.RADIUS) and Vector2(p.x, p.z).distance_to(wall_pt) < 4.0, "a save made there loads you free (%.2f m off)" % Vector2(p.x, p.z).distance_to(wall_pt))
	Saves.delete_slot(5)
	print("ROADHOMESTEST OK (0 failed)" if fails == 0 else "ROADHOMESTEST FAILED (%d failed)" % fails)
	get_tree().quit()
