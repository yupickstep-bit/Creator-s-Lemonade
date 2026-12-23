extends Node
## getting about: coach posts, fares, your wagon and cargo, portals (settlement, dungeon, ancient, hidden, your own
## stone), boats and ferries, cable lifts, the Old Line, caravans. Run: -- --transporttest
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
	await frames(2)
	var p = g.player
	var TR: Transport = g.transport
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	g.prog.erase("trn")
	var T = TR.S()
	check(T.port.is_empty() and T.seen.is_empty() and T.wagon == null and T.boat == null, "an old save loads with no routes known")
	p.coins = 100000
	g.enter_wild(); await frames(4)
	var P = TR._posts()
	check(P.size() == Realms.K.size() and P.size() >= 6, "a coach post outside every realm (%d)" % P.size())
	var home = TR.post_by_id("aldmoor")
	check(home != null and Vector2(home.x - g.wild.gate.x, home.z - g.wild.gate.y).length() < 30.0, "Aldmoor's post stands by its gate")
	p.x = home.x + 1.0; p.z = home.z + 2.0
	TR.t = 0.0; await frames(3)
	check(T.seen.has("post:aldmoor") and home.node != null, "walking up to it, you find it")
	check(TR.spots.any(func(s): return s.kind == "post") and TR.spots.any(func(s): return s.kind == "portal"), "a coachmaster and a waystone")
	# the coach
	T.seen["post:thornwood"] = "Thornwood"
	var thorn = TR.post_by_id("thornwood")
	var fare: int = TR.fare(home, thorn)
	var c0: int = p.coins
	TR.ui = {"kind": "post", "o": home}
	g.stations.open("trn"); await frames(2)
	g.stations.act("trncoach", "aldmoor|thornwood")
	check(TR.busy() and TR.ride.kind == "coach" and p.coins == c0 - fare, "a coach to Thornwood (%d coins)" % fare)
	await frames(10)
	check(p.jy > 0.0 and TR.ride.left > 10.0, "you ride along the road (%d paces to go)" % roundi(TR.ride.left))
	var seat: Array = Transport.cfg().coach.seat.coach
	var ahead := Vector2(p.x - TR.ride.node.position.x, p.z - TR.ride.node.position.z).length()
	check(absf(TR.cam_h() - (float(seat[1]) - Player.EYE)) < 0.01 and absf(ahead - float(seat[0])) < 0.05, "P2#18: you sit up on the driver's box, not inside the cabin (eye %.2f m, %.2f m ahead of the middle)" % [TR.cam_h() + Player.EYE, ahead])
	var hp0: float = p.hp
	TR.ride_end(true)
	check(not TR.busy() and p.jy == 0.0, "and can get down early")
	# P2#9: the coach takes the roads, round the houses, not a straight line through trees, walls and water
	var t0 := Time.get_ticks_msec()
	var rt: Array = TR.coach_route(home, thorn)
	var rms := Time.get_ticks_msec() - t0
	var off := 0; var Lr := 0.0
	for i in range(1, rt.size()):
		var a := Vector2(rt[i - 1].x, rt[i - 1].z); var b := Vector2(rt[i].x, rt[i].z); Lr += a.distance_to(b)
		var q := (a + b) / 2.0
		if TR._blocked(q) or g.wild.in_water(q.x, q.y): off += 1
	check(rt.size() > 100 and Lr > Vector2(home.x - thorn.x, home.z - thorn.z).length() and off == 0 and Vector2(rt[-1].x - thorn.x, rt[-1].z - thorn.z).length() < 0.1,
		"the coach takes the road to Thornwood: %d points, %.0f m, %d over walls, trees, house floors or water (worked out in %d ms)" % [rt.size(), Lr, off, rms])
	# and drives it smoothly: no zigzag round the post, no driving out and back (it had turns of 90-180 degrees)
	var rp := PackedVector2Array(rt.map(func(q): return Vector2(q.x, q.z)))
	rp = Transport.along(rp, 0.0, Lr, roundi(Lr))
	var worst := 0.0
	for i in range(3, rp.size() - 3): worst = maxf(worst, absf(rad_to_deg((rp[i] - rp[i - 3]).angle_to(rp[i + 3] - rp[i]))))
	check(worst < 60.0, "the coach's sharpest bend, 3 m before to 3 m after: %.0f degrees" % worst)
	# a short route all the way
	var ended = [false]
	TR.start_ride({"kind": "cart", "pts": [{"x": p.x, "z": p.z}, {"x": p.x, "z": p.z - 12.0}], "v": 18.0, "hop": true, "name": "test", "end": func(): ended[0] = true})
	var z0: float = p.z
	for i in 200:
		if not TR.busy(): break
		await frames(1)
	check(not TR.busy() and ended[0] and absf(p.z - (z0 - 12.0)) < 0.5, "a ride runs to its end")
	# your own wagon and cargo
	TR.act("trnwbuy", null)
	check(T.wagon != null and TR.fare(home, thorn) == 0, "your own wagon: no fares (2500 coins)")
	var cw: int = p.coins
	TR.act("trnwup", "ax")
	check(T.wagon.ax == 1 and p.coins == cw - 800, "better axles (800)")
	TR.act("trncargo", "aldmoor|thornwood")
	check(T.cargo != null and T.cargo.to == "thornwood" and TR.ride.kind == "wagon", "carrying cargo to Thornwood for %d coins" % (T.cargo.pay if T.cargo else 0))
	TR.ride_end(true)
	var cp: int = p.coins
	var pay: int = T.cargo.pay
	TR.act("trncargodone", "thornwood")
	check(T.cargo == null and p.coins == cp + pay, "handing it over pays")
	# portals
	var SP = TR.post_portal(home)
	TR.ui = {"kind": "portal", "o": SP}
	TR.act("trnpwake", null)
	check(T.port.has("s_aldmoor"), "waking the waystone (300 coins): it joins your Portal Directory")
	T.port["s_old"] = {"id": "s_old", "n": "Fenwick Gate", "t": "Settlement portal", "d": "", "x": 0.0, "z": 0.0}   # as an older save has it
	TR.S()
	check(T.port.s_old.n == "Fenwick Waystone" and T.port.s_old.t == "Waystone" and T.port.has("s_old"), "an older save's settlement portal shows as a waystone, same id")
	T.port.erase("s_old")
	# a long directory turns pages: every portal is on one of them, and every page fits its window
	for i in 34: T.port["t_%d" % i] = {"id": "t_%d" % i, "n": "The Ancient Arch of Somewhere %d" % i, "t": "Ancient portal", "d": "", "x": i * 37.0, "z": 60.0}
	TR.ui = {"kind": "portal", "o": SP}
	get_window().size = Vector2i(1280, 800); await frames(2)
	g.stations.open("trn")
	var on_pages := {}; var turned := 0; var fits := true
	while turned < 9:
		for i in 4: g.stations.queue_redraw(); await frames(1)   # the window settles on its height
		var tl := UIKit.unscale(g.stations, Vector2.ZERO)
		var view := Rect2(tl, UIKit.unscale(g.stations, g.stations.size) - tl)   # the screen, in the page's own space
		for b in g.stations.buttons:
			if b.act == "trnpgo": on_pages[b.arg] = 1
			fits = fits and view.encloses(b.rect)
		var nx: Array = g.stations.buttons.filter(func(b): return b.act == "trnppage" and b.arg == 1 and b.on)
		if nx.is_empty(): break
		g.stations.act("trnppage", 1); turned += 1
	check(on_pages.size() == 34 and turned == 2 and fits, "34 portals: %d of them over %d pages, all inside the screen (%s)" % [on_pages.size(), turned + 1, g.stations.size])
	g.stations.close()
	for i in 34: T.port.erase("t_%d" % i)
	check(TR._dports().is_empty(), "no dungeon portals: the kingdom dungeons are retired")
	TR.act("trnpgo", "s_aldmoor")
	await frames(2)
	check(Vector2(p.x - SP.x, p.z - SP.z).length() < 30.0, "stepping through a woken portal takes you there (%.0f away)" % Vector2(p.x - SP.x, p.z - SP.z).length())
	for post in TR._posts():   # P2#16: beside each waystone, facing open ground
		var W2s = TR.post_portal(post)
		TR.port_to(W2s.x, W2s.z, "")
		var fw := Vector2(-sin(p.yaw), -cos(p.yaw))
		var d2 := Vector2(p.x - W2s.x, p.z - W2s.z).length()
		check(d2 > 1.0 and d2 < 3.0 and range(1, 7).all(func(k): return TR._free(p.x + fw.x * k * 0.5, p.z + fw.y * k * 0.5)), "  at %s's waystone you step out beside it, facing 3 m of open ground (%.1f m off)" % [post.n, d2])
	TR.port_to(SP.x, SP.z, ""); await frames(2)   # back by Aldmoor's for what follows
	TR.ui = {"kind": "portal", "o": {"id": "h_t", "n": "A half-buried arch", "t": "Hidden portal", "one": true, "tx": home.x - 40.0, "tz": home.z + 20.0, "d": ""}}
	TR.act("trnpone", null)
	await frames(2)
	check(Vector2(p.x - home.x + 40.0, p.z - home.z - 20.0).length() < 30.0 and T.seen.has("hid:h_t"), "a hidden arch throws you far away, one way")
	var fs = TR.spot(p.x, p.z, 10); p.x = fs.x; p.z = fs.y
	var msg: String = TR.own_set()
	print("own: ", msg)
	check(T.own != null and msg.begins_with("Your portal stone"), "your own portal stone (1500 coins)")
	TR.t = 0.0; await frames(3)
	check(TR.own_node != null, "it stands where you set it")
	# boats
	var wt = Vector2.INF
	for r in range(0, 400, 6):
		for a in 12:
			var x: float = home.x + cos(a / 12.0 * TAU) * r; var z: float = home.z + sin(a / 12.0 * TAU) * r
			if g.wild.in_water(x, z) and TR.water_near(x, z, 2) != Vector2.INF:
				var c = TR.spot(x, z, 8)
				if c != Vector2.INF: wt = Vector2(x, z); break
		if wt != Vector2.INF: break
	check(wt != Vector2.INF, "found a lake")
	if wt != Vector2.INF:
		var shore = TR.spot(wt.x, wt.y, 8)
		var w = TR.water_near(shore.x, shore.y, 8)
		p.x = shore.x; p.z = shore.y; g.wild.stream(p.x, p.z, true)
		var D = {"key": "dock:99:99", "n": "Testmere Landing", "x": shore.x, "z": shore.y, "wx": w.x, "wz": w.y}
		TR.use({"kind": "dock", "o": D})
		check(T.seen.has("dock:99:99") and g.stations.mode == "trn", "a landing: it remembers you were here")
		await frames(2)
		g.stations.act("trnboat", "row")
		check(T.boat != null and T.boat.k == "row", "buying a rowboat (600 coins)")
		var low := 9.0; var eye := Player._stat("boat_eye", 1.15) + 0.18
		for k: String in Boats.HULL: low = minf(low, Boats.meshes(k).sail.get_aabb().position.y if k != "row" else 9.0)
		check(low > eye, "a boat's sail hangs over your head, the water ahead in view (%.2f m over the seat's eye)" % (low - eye))
		g.stations.act("trnlaunch", null)
		check(not TR.boat.is_empty() and g.wild.in_water(p.x, p.z), "casting off onto the water")
		await frames(3)
		check(not p.swim, "you sit in the boat, not in the water")
		var dvec = Vector2(w.x - shore.x, w.y - shore.y).normalized()
		p.yaw = atan2(-dvec.x, -dvec.y)
		var b0 = Vector2(p.x, p.z)
		p.pad_move = Vector2(1, 0)
		await frames(120)
		p.pad_move = Vector2.ZERO
		check(Vector2(p.x, p.z).distance_to(b0) > 0.5 or TR.boat.is_empty(), "W rows the boat across the water (%.1f)" % Vector2(p.x, p.z).distance_to(b0))
		if TR.boat.is_empty(): TR.boat_on("row", w.x, w.y)
		TR.boat_land(true)
		if TR.boat.is_empty():
			check(T.boat.get("x") != null and not g.wild.in_water(p.x, p.z), "stepping ashore: the boat waits")
			TR.t = 0.0; await frames(3)
			check(TR.parked != null and TR.spots.any(func(s): return s.kind == "boat"), "and you can see it moored")
		else:
			check(true, "no shore close enough here (the boat stays put)"); TR.boat.node.queue_free(); TR.boat = {}
		# a ferry
		T.seen["dock:98:98"] = "Farshore Landing"; T.seen["xdock:98:98"] = [floori(w.x), floori(w.y), w.x, w.y]
		TR.ui = {"kind": "dock", "o": D}
		TR.act("trnferry", "dock:98:98")
		check(TR.busy() and TR.ride.kind == "sail", "a ferry to a landing you know")
		TR.ride_end(false)
	# a cable lift
	var lift = {"st": [{"x": p.x, "z": p.z, "n": "Testfall Foot"}, {"x": p.x + 30.0, "z": p.z, "n": "Testfall Head"}], "H": 7.8, "key": "lift:0:0"}
	TR.ui = {"kind": "lift", "o": {"lift": lift, "li": 0}}
	TR.act("trnlift", 1)
	var top := 0.0
	for i in 240:   # however fast the frames run: the highest you rode
		if not TR.busy() or TR.ride.kind != "gondola": break
		top = maxf(top, p.jy)
		if top > 1.0: break
		await frames(1)
	check(TR.busy() and TR.ride.kind == "gondola" and top > 1.0, "a cable lift carries you high over the land (%.1f up)" % top)
	TR.ride_end(true)
	# the Old Line
	var rs = null
	for sj in range(-6, 7):
		for si in range(-6, 7):
			var s = p.mv.site_at("rail", floori(p.x / 300.0) + si, floori(p.z / 300.0) + sj)
			if s != null:
				for nb in [[1, 0], [0, 1], [-1, 0], [0, -1]]:
					var o = TR.rail_at(s.si + nb[0], s.sj + nb[1])
					if o != null and TR.link_ok(s, o): rs = s; break
			if rs != null: break
		if rs != null: break
	check(rs != null, "Old Line halts linked to their neighbours")
	if rs != null:
		var A = TR.build_site("rail", rs)
		check(A != null and A.rail.n.ends_with("Halt"), "the halt: " + A.rail.n)
		# P2#8: its track is laid as the ground under it is made, never at a guessed height; no piece stands up steeply
		check(not TR.track_q.is_empty(), "its track waits for the ground under it (%d chunks of it)" % TR.track_q.size())
		p.x = rs.x + 3.0; p.z = rs.z + 3.0
		for i in 240:
			g.wild.stream(p.x, p.z, i % 20 == 0); TR._track_tick()
			if TR.track_q.is_empty(): break
			await frames(1)
		var laid := 0; var steep := 0.0
		for mi in A.node.find_children("track", "MultiMeshInstance3D", true, false):
			var mm: MultiMesh = (mi as MultiMeshInstance3D).multimesh
			for i in mm.instance_count:
				laid += 1; steep = maxf(steep, rad_to_deg(asin(clampf(mm.get_instance_transform(i).basis.z.normalized().y, -1.0, 1.0))))
		check(laid > 10 and absf(steep) < 35.0, "laid as you come near: %d lengths, the steepest %.0f degrees" % [laid, steep])
		# a cart never drives through a tree or a rock
		var hit := 0; var far := 0
		for e in TR.lines_of(rs):
			var ln := Transport.way_len(e.way)
			for q: Vector2 in Transport.along(e.way, 0.0, ln, roundi(ln)):
				far += 1
				if g.wild.tile(floori(q.x), floori(q.y)) in [Wild.T_TREE, Wild.T_ROCK]: hit += 1
		check(far > 100 and hit == 0, "no tree or rock on the track out of it (%d of %d m)" % [hit, far])
		check(Transport.lift(PackedFloat32Array([0, 0, 0, 0]), 4.0, 0.25) == 0.0 and Transport.lift(PackedFloat32Array([0, 0, 12, 0, 0]), 4.0, 0.25) > 3.0, "a line over a sharp hill would stand high over the ground: it isn't laid")
		var TW: Dictionary = Realms.towns[0]
		check(not TR.link_ok({"key": "t:a", "x": float(TW.x) - 70.0, "z": float(TW.z)}, {"key": "t:b", "x": float(TW.x) + 70.0, "z": float(TW.z)}), "P2#7: no line runs through %s" % TW.name)
		# a halt whose straight lines are all refused gets one way round; one with none left isn't built
		var W0: Dictionary = Transport.ways(); var bad := 0; var bent = null
		for c in W0:
			var h = TR.rail_at(c.x, c.y)
			if h == null: bad += 1; continue
			var LN: Array = TR.lines_of(h)
			if LN.is_empty() or LN.any(func(e): return not TR.way_ok(e.way)): bad += 1
			if bent == null and LN.size() == 1 and LN[0].way.size() > 4: bent = h
		check(W0.size() > 60 and bad == 0, "every way round still keeps off settlements, ruins and cliffs (%d halts on one, %d bad)" % [W0.size(), bad])
		var PL: Dictionary = Transport.plan(); var thru := 0
		for k: Vector4i in PL.straight:
			if k.x > k.z or k.y > k.w: continue
			var ln := PackedVector2Array([PL.halts[Vector2i(k.x, k.y)], PL.halts[Vector2i(k.z, k.w)]]); var lm := Transport.way_len(ln)
			if Array(Transport.along(ln, 0.0, lm, ceili(lm))).any(Realms._in_way): thru += 1
		check(PL.straight.size() > 1000 and thru == 0, "no straight line runs through a cave's mound, a house for sale or a camp's wall (%d do)" % thru)
		if bent != null:
			var q0: int = TR.track_q.size(); var B = TR.build_site("rail", bent)
			check(B != null and TR.track_q.size() > q0, "a halt with only a way round is built and its bent track laid")
			if B != null:
				TR.ui = {"kind": "rail", "o": B.rail}; var L1: Dictionary = TR.lines_of(bent)[0]
				TR.act("trnrail", "%d:%d" % [L1.o.si - bent.si, L1.o.sj - bent.sj])
				check(TR.busy() and TR.ride.pts.size() == L1.way.size() + 1, "and the cart follows the bends")
				TR.ride_end(true); B.node.queue_free(); TR._spots_drop(B)
			p.x = rs.x + 3.0; p.z = rs.z + 3.0
		var none = null
		for sj in range(1, 24):
			for si in range(1, 24):
				var h = TR.rail_at(si, sj)
				if none == null and h != null and TR.lines_of(h).is_empty(): none = h
		check(none != null and TR.build_site("rail", none) == null and TR.bare.has(none.key), "a halt no line reaches isn't built")
		TR.ui = {"kind": "rail", "o": A.rail}
		g.stations.open("trn"); await frames(2); g.stations.close()
		for nb in [[1, 0], [0, 1], [-1, 0], [0, -1]]:
			var o5 = TR.rail_at(rs.si + nb[0], rs.sj + nb[1])
			if o5 != null and TR.link_ok(rs, o5): TR.act("trnrail", "%d:%d" % nb); break
		check(TR.busy() and TR.ride.kind == "cart" and TR.ride.v == 18.0, "a cart down the line")
		TR.ride_end(true)
		TR.act("trncartup", null)
		check(T.get("cartUp", false), "a greased axle-box (1200)")
	# a trading caravan
	var cpos = TR.spot(p.x + 6.0, p.z, 10)
	TR.spawn_caravan(cpos)
	check(not TR.car.is_empty() and TR.spots.any(func(s): return s.kind == "caravan"), "a trading caravan on the road")
	# (it rolled on while you walked up: twelve times in a row nothing opened, because it had left again)
	p.x = TR.car.x - 9.0; p.z = TR.car.z; var car0 := Vector2(TR.car.x, TR.car.z)
	for i in 10: TR._caravan_tick(0.05)
	var car1 := Vector2(TR.car.x, TR.car.z); p.x = TR.car.x - 3.0; p.z = TR.car.z
	for i in 60: TR._caravan_tick(0.05)
	check(car1.distance_to(car0) > 0.3 and Vector2(TR.car.x, TR.car.z) == car1, "it travels, and stops while you stand by it")
	TR.use(TR.car.spot)
	check(g.stations.mode == "move" and p.mv.caravan_shop, "it sells traversal gear out here")
	check(p.mv.buy("b_spike").begins_with("You bought"), "and you can buy from it")
	await frames(2)
	g.stations.close()
	check(not p.mv.caravan_shop, "leaving the page ends the trade")
	# it saves in the shared world
	g.save_now()
	var W2: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Saves.world_path(5)))
	check(W2.has("trn") and W2.trn.port.has("s_aldmoor") and W2.trn.wagon != null, "routes, portals, wagon and boat live in the shared world")
	g.enter_town(false, true); await frames(3)
	check(not TR.busy() and TR.spots.is_empty(), "back in Aldmoor: nothing of the road is left out")
	Saves.delete_slot(5)
	print("TRANSPORTTEST ", "OK" if fails == 0 else "FAILED", " (%d failed)" % fails)
	get_tree().quit()
