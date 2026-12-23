extends Node
## Kingdom towns and camps walk-in (task 59, package D; scripts/realm_world.gd, roads.gd, shattered.gd, orrin.gd,
## data/homes_kingdoms.json). In one kingdom: the great hall, the six houses, the Guild office and the Material Trader are
## thin-walled walk-in houses you enter from the street through hinged doors on the real collision, walls hold from both
## sides, the two works serve you from inside; the old [G] rooms are gone; the ruler's dais stands 2 m out from the hall's
## doors; the four big corner towers stand on solid ground. Its people: the six named residents (keys home:<realm>:<i>,
## HOUSEL's lines) work inside by day and sleep in their beds at night, the steward keeps the hall, the eighteen strollers go
## home at night (three guards to the hall) and come out by day; the camera stays under each roof. Camps: a Shattered
## warcamp's pavilion is walked into and its tents are solid; the same at the Measurers' camp. An old save standing in a
## new wall loads free. Run: -- --kingdomhomestest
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
		for i in 400:
			var d := Vector2(to.x - b.x, to.y - b.z)
			if d.length() < 0.03: break
			var st := d.limit_length(0.08)
			g.wild.move(b, st.x, st.y, Player.RADIUS)
	var last: Vector2 = pts[pts.size() - 1]
	return Vector2(b.x, b.z).distance_to(last) < 0.1


## walk into a plan's house from out in the street to `to` inside, and back out; then push at its back wall from both sides
func walk_in(P: Dictionary, to: Vector2, what: String) -> void:
	var nv: Vector2 = P.nv
	var street: Vector2 = (P.out as Vector2) + nv * 0.5
	var b := Body.new(street.x, street.y)
	var ok_in := walk(b, [P.out, P.door, P["in"], to])
	var inside := Interiors.hit_point(P.room, b.x, b.z, 0.0)
	if not (ok_in and inside): print("  stuck at (%.2f, %.2f) on the way to %s" % [b.x, b.z, to])
	var ok_out := walk(b, [P["in"], P.door, P.out, street])
	check(ok_in and inside and ok_out, "%s: in from the street through the door, and out again" % what)
	var back_in: Vector2 = Roads.at_in(P, 0.0, float(P.DP) - 0.4)
	b = Body.new(back_in.x, back_in.y)
	walk(b, [back_in - nv * 4.0])
	var still_in := Interiors.hit_point(P.room, b.x, b.z, 0.0)
	var back_out: Vector2 = Roads.at_in(P, 0.0, float(P.DP) + float(P.t) + 1.0)
	b = Body.new(back_out.x, back_out.y)
	walk(b, [back_out + nv * 4.0])
	check(still_in and not Interiors.hit_point(P.foot, b.x, b.z, 0.0), "%s: its back wall holds from inside and from outside" % what)


func _ready() -> void:
	g = get_parent()
	await get_tree().process_frame
	Saves.delete_slot(6)
	g.new_game(6)
	g.talk_ui.no_intros = true
	await frames(3)
	var p = g.player
	var RW: RealmWorld = g.realm_world
	var RD: Roads = g.roads
	var W: Wild = g.wild
	g.enter_wild()
	await frames(3)
	var kid := ""
	for id in Realms.K:
		if not Realms.K[id].get("home", false): kid = id; break
	var K: Dictionary = Realms.K[kid]
	var x0: float = float(K.x0); var z0: float = float(K.z0)
	g.sky.tod = (9.0 - 6.0) / 24.0
	p.x = K.x + 0.5; p.z = K.z + 3.0
	W.stream(p.x, p.z, true)
	await frames(4)
	RW.tick(0.1); RD._crowds(0.1)
	check(RW.built.has(kid), "%s is built" % K.name)
	var L: Array = RealmWorld.plans.get(kid, [])
	var Hs: Array = Interiors.houses.get("k:" + kid, [])
	check(L.size() == 9 and Hs.size() == 9, "its great hall, six houses and two works are walk-in houses (%d plans, %d drawn)" % [L.size(), Hs.size()])
	check(not K.has("houses"), "no house list kept on the kingdom's own record (layouttest hashes it)")
	check(not g.world2.has_method("near_house") and not g.world2.has_method("enter_house"), "the old [G] rooms are gone")
	var KS: Array = RW.stations.filter(func(s): return s.realm == kid)
	for i in L.size():
		var P: Dictionary = L[i]
		var to: Vector2 = P["in"]
		var st = null
		for s in KS:
			if s.has("room") and (s.room as Rect2).has_point(Roads.at_in(P, 0.0, 1.0)): st = s
		if st != null: to = Vector2(st.x, st.z)
		walk_in(P, to, "%s %s" % [K.name, RealmWorld.room_name(str(P.id))])
		if st != null:
			p.x = st.x; p.z = st.z
			check(RW.near_station() == st, "%s: the %s serves you from inside" % [K.name, st.n])
	check(((Hs[0].node as Node).find_children("leaf_hinge*", "", true, false)).size() == 2 and ((Hs[1].node as Node).find_children("leaf_hinge*", "", true, false)).size() == 2, "the great hall and the inn have double doors")
	check(RealmWorld.room_name("k:%s:2" % kid) == "Weaver's Home" and RealmWorld.room_name("k:%s:0" % kid) == "the Great Hall", "the HUD names the house you stand in")
	# the hinged door opens for you and shuts behind you
	var H2: Dictionary = Hs[2]
	var P2: Dictionary = H2.P
	for H: Dictionary in Hs:
		for v in H.res: v.vis = false   # nobody else about for this (anyone near swings a door)
	p.x = (P2.out as Vector2).x; p.z = (P2.out as Vector2).y
	Interiors.frame(g, 0.5); Interiors.frame(g, 0.5)
	var dr: Dictionary = (H2.doors as Array)[0]
	var opened: float = float(dr.open)
	p.x = K.x + 0.5; p.z = K.z + 3.0
	for i in 4: Interiors.frame(g, 0.5)
	check(opened > 0.9 and float(dr.open) < 0.05, "the weaver's door opens as you come up and shuts once you've gone (%.2f, %.2f)" % [opened, float(dr.open)])
	for H: Dictionary in Hs:
		for v in H.res: v.vis = true
	# the ruler's dais, 2 m out from the great hall's doors
	var rs = RW.stations.filter(func(s): return s.realm == kid and s.key == "ruler")[0]
	var KP: Dictionary = L[0]
	check(absf(float(rs.z) - (z0 + float((RealmWorld.kd().ruler as Dictionary).station_z))) < 0.01 and float(rs.z) - (KP.out as Vector2).y > 3.0 and not W.is_wall((KP.out as Vector2).x, (KP.out as Vector2).y), "the ruler holds court 2 m further out, clear of the hall's doors")
	# the big corner towers on solid ground
	var tr := RealmWorld.tower_r()
	var tok := tr >= 2.0
	for c: Vector2 in RealmWorld.tower_at(K):
		var inw := (Vector2(K.x, K.z) - c).normalized()
		for d: float in [1.0, tr * 1.05]:
			var q := c + inw * d
			if not W.is_wall(q.x, q.y): tok = false
		var outq := c - inw * tr
		if not W.is_wall(outq.x, outq.y): tok = false
	check(tok, "four big corner towers (radius %.1f), the ground round each solid inside and out" % tr)
	# every gate of every kingdom: firm ground outside (no lava), and a way through from 6 m out to the ruler's dais (P2#10:
	# the north gate opened on the great hall's back wall, and Cindergate's on a lava field)
	var shut: Array = []
	for id2 in Realms.K:
		var K2: Dictionary = Realms.K[id2]
		if K2.get("home", false): continue
		var bx0: int = int(K2.x0) - 12; var bz0: int = int(K2.z0) - 12
		var goal := Vector2(float(K2.x) + 0.5, float(K2.z0) + float((RealmWorld.kd().ruler as Dictionary).station_z) + 1.0)
		for gc: Vector2 in [Vector2(K2.x, K2.z - 23), Vector2(K2.x, K2.z + 23), Vector2(K2.x - 23, K2.z), Vector2(K2.x + 23, K2.z)]:
			var outw: Vector2 = (gc - Vector2(K2.x, K2.z)).normalized()
			var lava := 0
			for k2 in range(1, 13):
				for sd2 in [-1, 0, 1]:
					var q2: Vector2 = gc + outw * k2 + Vector2(-outw.y, outw.x) * sd2
					if W.tile(floori(q2.x), floori(q2.y)) == Wild.T_LAVA: lava += 1
			var st2: Vector2 = gc + outw * 6.0
			var a2 := Vector2i(floori(st2.x), floori(st2.y))
			var seen2 := {a2: true}; var q3: Array = [a2]; var got := false
			while not q3.is_empty() and not got:
				var c3: Vector2i = q3.pop_front()
				if Vector2(c3.x + 0.5, c3.y + 0.5).distance_to(goal) < 1.6: got = true
				for dv in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					var nb: Vector2i = c3 + dv
					if seen2.has(nb) or nb.x < bx0 or nb.y < bz0 or nb.x > bx0 + 68 or nb.y > bz0 + 68: continue
					if W.collide(nb.x + 0.5, nb.y + 0.5, 0.3) or W.tile(nb.x, nb.y) == Wild.T_LAVA: continue
					seen2[nb] = true; q3.append(nb)
			if lava > 0 or not got: shut.append("%s %s (lava %d, through %s)" % [id2, outw, lava, got])
	check(shut.is_empty(), "every kingdom gate opens on firm ground and leads to the ruler's dais (%s)" % [shut])
	# ---------------------------------------------------------------- its people
	var C: Dictionary = RD.crowds.get("k:" + kid, {})
	var F: Array = C.get("list", [])
	var named: Array = F.filter(func(v): return str(v.key).begins_with("home:" + kid + ":"))
	var strollers: Array = F.filter(func(v): return str(v.key).begins_with("tv:k:" + kid + ":"))
	check(named.size() == 7 and strollers.size() == 18, "eighteen townsfolk and seven who live in the houses (%d, %d)" % [strollers.size(), named.size()])
	check(named.all(func(v): return str(v.name) != "") and named.any(func(v): return str(v.name).ends_with("the Weaver")) and named.any(func(v): return str(v.name).ends_with("the Steward")), "with names: %s" % ", ".join(named.map(func(v): return str(v.name))))
	var at_work := 0
	for v in named:
		var H: Dictionary = Hs[int(v.hi)]
		if Interiors.hit_point((H.P as Dictionary).room, float(v.x), float(v.z), 0.0) and not bool(v.asleep): at_work += 1
	check(at_work == 7, "at 09:00 each is up and about in their own house (%d of 7)" % at_work)
	var wv: Dictionary = named.filter(func(v): return str(v.name).ends_with("the Weaver"))[0]
	p.x = float(wv.x) + 0.6; p.z = float(wv.z)
	var tt = g.talk_target()
	check(tt != null and str(tt.key) == str(wv.key), "you can talk to %s at home (%s)" % [wv.name, tt.name if tt != null else "nobody"])
	if tt != null:
		var PS: Dictionary = Talk.persona(str(tt.key), str(tt.name), tt.extra)
		check((PS.get("lines", []) as Array) == World2.HOUSEL["Weaver's Home"], "and the weaver's own sayings are hers")
	# the same people next visit
	var names := F.map(func(v): return str(v.name))
	RD._crowds(0.1)
	for v in F:
		if is_instance_valid(v.node): v.node.queue_free()
	for H: Dictionary in Hs: (H.res as Array).clear()
	RD.crowds.erase("k:" + kid)
	RD._crowds(0.1)
	F = RD.crowds["k:" + kid].list
	check(F.map(func(v): return str(v.name)) == names, "the same people next time you come")
	# 19:30: everyone walks home; 23:00: in bed (the guards on watch in the hall)
	g.sky.tod = (19.5 - 6.0) / 24.0
	for i in 900: RD._crowds(0.1)
	g.sky.tod = (23.0 - 6.0) / 24.0
	for i in 300: RD._crowds(0.1)
	var abed := 0; var want := 0; var bad: Array = []; var watch := 0
	for v in F:
		var H: Dictionary = Hs[int(v.hi)] if int(v.hi) >= 0 else {}
		if H.is_empty(): bad.append("%s has no home" % v.name); continue
		var inroom := Interiors.hit_point((H.P as Dictionary).room, float(v.x), float(v.z), 0.0)
		if v.has("post"):
			if inroom and not bool(v.asleep) and Vector2(v.x, v.z).distance_to(v.post) < 0.1: watch += 1
			else: bad.append("%s (%s, %s)" % [v.name, v.mode, v.pose])
			continue
		want += 1
		var sp: Dictionary = Interiors.night_spot(H, int(v.ri), 23.0)
		if bool(v.asleep) and Vector2(v.x, v.z).distance_to(sp.at) < 0.1 and inroom: abed += 1
		else: bad.append("%s (%s, %s)" % [v.name, v.mode, v.pose])
	check(abed == want and want == 21 and watch == 4, "at 23:00 all twenty-one are in bed in their own houses and the steward and three guards keep the hall (%d of %d, %d) %s" % [abed, want, watch, bad])
	var sleeper: Dictionary = F.filter(func(v): return bool(v.asleep))[0]
	p.x = float(sleeper.x) + 0.9; p.z = float(sleeper.z)
	tt = g.talk_target()
	check(tt != null and bool(tt.extra.get("asleep", false)), "you can wake someone in bed to talk (%s)" % [tt.name if tt != null else "nobody"])
	# 09:00: out again
	g.sky.tod = (9.0 - 6.0) / 24.0
	for i in 600: RD._crowds(0.1)
	var outs := 0
	var S2: Array = F.filter(func(v): return str(v.key).begins_with("tv:"))
	for v in S2:
		var indoors := false
		for H: Dictionary in Hs:
			if Interiors.hit_point((H.P as Dictionary).foot, v.x, v.z, 0.0): indoors = true
		if not indoors and str(v.mode) == "out" and not bool(v.asleep): outs += 1
		else: print("  still in: %s (%s, %s) at (%.2f, %.2f), home %d" % [v.name, v.mode, v.pose, v.x, v.z, int(v.hi)])
	check(outs == S2.size(), "at 09:00 the townsfolk are all out in the streets (%d of %d)" % [outs, S2.size()])
	# ---------------------------------------------------------------- the camera under each roof
	var cam_ok := true
	for i in 7:
		var P: Dictionary = L[i]
		var q: Vector2 = Roads.at_in(P, 0.0, 1.0)
		var want_c: float = 4.0 if i == 0 else 3.0
		if absf(W.ceil_at(q.x, q.y) - want_c) > 0.01: cam_ok = false; print("  ceiling at %s: %.2f" % [P.id, W.ceil_at(q.x, q.y)])
	check(cam_ok and W.ceil_at(K.x + 0.5, K.z + 3.0) > 90.0, "the third-person camera stays under each roof (great hall 4 m, houses 3 m) and the plaza is open sky")
	# P2#16: every kingdom gate opens onto a clear way (no tree or rock in the 5 m before it for 18 m)
	var blocked_ways: Array = []
	for KK: Dictionary in Realms.K.values():
		if KK.get("home", false): continue   # Aldmoor has its own West Gate (AldmoorMap)
		for gc: Vector2 in [Vector2(KK.x, KK.z - 23), Vector2(KK.x, KK.z + 23), Vector2(KK.x - 23, KK.z), Vector2(KK.x + 23, KK.z)]:
			var ov := (gc - Vector2(KK.x, KK.z)).normalized(); var sv := Vector2(-ov.y, ov.x)
			for a in range(1, 19):
				for b in range(-2, 3):
					var q := gc + ov * a + sv * b
					if g.wild.tile(floori(q.x), floori(q.y)) in [Wild.T_TREE, Wild.T_ROCK]: blocked_ways.append("%s %s" % [KK.id, ov])
	check(blocked_ways.is_empty(), "no tree or rock stands in the way out of any kingdom gate (%s)" % [blocked_ways.slice(0, 6)])
	# ---------------------------------------------------------------- camps
	var CP: Dictionary = Realms.camps[1]   # an outpost (0 is a capital)
	var PV: Dictionary = Shattered.plans.get("c:" + str(CP.id), {})
	check(not PV.is_empty(), "%s's warcamp has its pavilion" % CP.name)
	if not PV.is_empty():
		var b := Body.new((PV.out as Vector2).x + (PV.nv as Vector2).x, (PV.out as Vector2).y + (PV.nv as Vector2).y)
		var inn := walk(b, [PV.out, PV["in"]])
		var back: Vector2 = Roads.at_in(PV, 0.0, float(PV.DP) - 0.3)
		check(inn and Interiors.hit_point(PV.room, b.x, b.z, 0.0) and W.is_wall(back.x + (PV.nv as Vector2).x * -0.45, back.y + (PV.nv as Vector2).y * -0.45), "you walk into the pavilion's open front; its back is cloth you can't pass")
	var tsolid := 0
	var TL := Shattered.tents()
	for k in TL:
		var q := Shattered.tent_at(k)
		if W.is_wall(float(CP.x) + 0.5 + q.x, float(CP.z) + 0.5 + q.z): tsolid += 1
	var tclear := true   # no tent stands in the pavilion or its open front
	if not PV.is_empty():
		for k in TL:
			var q := Shattered.tent_at(k)
			var tp := Vector2(float(CP.x) + 0.5 + q.x, float(CP.z) + 0.5 + q.z)
			if (PV.rect as Rect2).grow(1.5).has_point(tp): tclear = false
	check(TL.size() == 10 and tsolid == TL.size() and tclear, "its ten small tents are solid and none stands in the pavilion (%d of %d)" % [tsolid, TL.size()])
	var TM: TriangleMesh = (Pavilion.tent(4, 1.5, 2.4).cloth as ArrayMesh).generate_triangle_mesh(); var way := func(d: Vector3) -> bool: return TM.intersect_ray(Vector3(0, 0.5, 0), d).is_empty()
	check(way.call(Vector3.BACK) and not way.call(Vector3.FORWARD) and not way.call(Vector3.LEFT) and not way.call(Vector3.RIGHT), "each stands open at its front, with cloth on the other sides")
	if not PV.is_empty():   # P2#16: the soldiers guarding it stand clear of the pavilion's cloth and the tents
		var gin: Array = []
		for k in 10:
			var gq := Shattered.guard_at(k)
			var gp := Vector2(float(CP.x) + 0.5 + gq.x, float(CP.z) + 0.5 + gq.y)
			if (PV.rect as Rect2).grow(0.8).has_point(gp) or W.is_wall(gp.x, gp.y): gin.append(k)
		check(gin.is_empty(), "the ten soldiers guarding the camp stand clear of the pavilion and the tents (%s)" % [gin])
	check(not Orrin.camp_plan.is_empty(), "the Measurers' camp: Halewyn's tent is a pavilion")
	var Hm := Orrin.mk("helm")
	var OC: Dictionary = (Interiors.data().get("camps", {}) as Dictionary).get("orrin", {})
	var osolid := 0
	for q: Array in OC.get("tents", []):
		var cq := Vector2(float(Hm.x) + float(q[0]), float(Hm.z) + float(q[1]))
		if W.collide(cq.x + 2.1, cq.y, Player.RADIUS) and W.collide(cq.x, cq.y - 2.1, Player.RADIUS) and W.is_wall(cq.x - 2.3, cq.y): osolid += 1
	check(osolid == 3, "and its other three tents are solid (%d)" % osolid)
	# ---------------------------------------------------------------- an old save standing in a new wall
	var IP: Dictionary = L[1]
	var wall_pt: Vector2 = Roads.at_in(IP, 1.5, float(IP.DP) + float(IP.t) / 2.0)
	check(W.is_wall(wall_pt.x, wall_pt.y), "a spot inside the inn's new back wall")
	g.enter_town(false)
	await frames(2)
	g.enter_wild(wall_pt)
	await frames(2)
	check(not g.wild.collide(p.x, p.z, Player.RADIUS) and Vector2(p.x, p.z).distance_to(wall_pt) < 4.0, "a save made there loads you free (%.2f m off)" % Vector2(p.x, p.z).distance_to(wall_pt))
	Saves.delete_slot(6)
	print("KINGDOMHOMESTEST OK (0 failed)" if fails == 0 else "KINGDOMHOMESTEST FAILED (%d failed)" % fails)
	get_tree().quit()
