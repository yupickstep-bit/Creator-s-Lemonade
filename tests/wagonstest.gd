extends Node
## Wagons, coachmasters and the Old Line (owner, 21 Dec 2026): every wheeled thing is one of our own models with
## turning wheels (coach, your wagon, the trading caravan, the kingdoms' trade wagons, the mine cart), a coachmaster
## stands at every coach post (turns to you, name tag, the post's prompt and talk are his), and every Old Line piece
## (track, trestle, turntable, halt, cart) is our own art. Run: -- --wagonstest
var g
var fails = 0

func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok: fails += 1


func frames(n: int) -> void:
	for i in n: await get_tree().process_frame


## no plain box or cylinder drawn straight under a node (the old builds were made of them)
func _no_boxes(n: Node) -> bool:
	for c in n.get_children():
		if c is MeshInstance3D and (c.mesh is BoxMesh or c.mesh is CylinderMesh): return false
	return true


func _ready() -> void:
	g = get_parent()
	await get_tree().process_frame
	Saves.delete_slot(5)
	g.new_game(5)
	g.talk_ui.no_intros = true
	await frames(3)
	var p = g.player
	var TR: Transport = g.transport
	var RD: Roads = g.roads
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	p.coins = 100000
	g.enter_wild(); await frames(4)
	# ---- (a) every vehicle kind from our own models
	for kind in ["coach", "wagon", "caravan", "cart"]:
		var n: Node3D = TR.vmesh(kind)
		var wh: Array = n.get_meta("wheels", [])
		check(str(n.get_meta("model", "")) == Transport.MODELS[kind] and n.get_node_or_null("model") != null and wh.size() == 4 and _no_boxes(n),
			"the %s is the %s model with four wheels of its own (%d)" % [kind, Transport.MODELS[kind], wh.size()])
		check(wh.all(func(w): return str(w.name).begins_with("wheel_")), "  its wheels are the model's wheel parts")
		if kind == "cart": check(n.find_children("*", "PackBeast", true, false).is_empty() and n.get_child_count() == 1, "  the mine cart has no horses")
		n.free()
	# the kingdoms' trade wagons on the roads
	var col: String = Realms.RCOL["thornwood"]
	var wm: Node3D = RD.wagon_mesh(col)
	var body = wm.get_meta("body", null)
	check(str(wm.get_meta("model", "")) == "caravan_v2" and body is MeshInstance3D and wm.get_meta("wheels", []).size() == 4 and wm.get_node_or_null("bed") == null,
		"a trade wagon is the covered wagon model, not the old box bed")
	var canvas_ok := false
	if body is MeshInstance3D:
		for s in body.mesh.get_surface_count():
			var sm = body.get_surface_override_material(s)
			if str(body.mesh.surface_get_material(s).resource_name).begins_with("canvas") and sm is StandardMaterial3D and sm.albedo_texture != null:
				canvas_ok = sm.albedo_color.is_equal_approx(Color(col).lerp(Color("#efe6d2"), 0.55))
	check(canvas_ok, "  its canvas wears the linen texture in the realm's colour")
	# a team is tied to its carriage: straps on a coach and on the trade wagon, and they follow a nodding head
	for rig in [["coach", TR.vmesh("coach")], ["trade wagon", wm]]:
		var nd: Node3D = rig[1]
		if nd.get_parent() == null: g.add_child(nd)
		var hs: Array = nd.find_children("harness", "", true, false)
		check(hs.size() == 1, "the %s's team is harnessed" % rig[0])
		if hs.is_empty(): continue
		var h: Harness = hs[0]
		h.draw()
		var worst := 0.0; var short := 9.0
		for s in h.straps:
			var L: float = s[0].global_position.distance_to(s[1].global_position); worst = maxf(worst, L); short = minf(short, L)
		check(h.straps.size() >= 9 and worst < 2.6 and short > 0.02, "  traces, reins and pole straps, each between two real spots (%d, %.2f to %.2f m)" % [h.straps.size(), short, worst])
		var tie: Node3D = h.straps[0][1] if h.necks.is_empty() else h.necks[0]   # the ring on the first animal's neck
		var at0 := nd.to_local(tie.global_position); var most := 0.0
		for i in 6:
			for b: PackBeast in nd.find_children("*", "PackBeast", true, false):   # stepping out (off screen their clips stand still)
				b.set_process(false); b.anim.play("walk"); b.anim.advance(0.15)
			await get_tree().process_frame
			most = maxf(most, nd.to_local(tie.global_position).distance_to(at0))
		check(most > 0.001, "  and the %s's moves with the animals' necks (%.3f m)" % [rig[0], most])
		if nd != wm: nd.queue_free()
	wm.queue_free()
	p.x = Realms.KX - 50.0; p.z = Realms.KZ + 22.0
	await frames(3)
	var w = RD.wagon_spawn(Vector2(p.x, p.z))
	check(w != null, "a trade wagon on the road")
	if w != null:
		w.amb = false
		var wl: Array = w.node.get_meta("wheels", [])
		var r0: float = wl[0].rotation.x if not wl.is_empty() else 0.0
		for i in 30: RD._wagon_step(w, 0.1)
		check(not wl.is_empty() and absf(wl[0].rotation.x - r0) > 0.5, "  its wheels turn as it rolls (%.2f rad)" % (wl[0].rotation.x - r0 if not wl.is_empty() else 0.0))
		w.flash = 0.1; RD._wagons(0.0)
		var bd = w.node.get_meta("body")
		check(bd != null and bd.material_overlay != null, "  struck, it glows red over its own surfaces")
	# the trading caravan
	TR.spawn_caravan(Vector2(p.x + 6.0, p.z))
	check(not TR.car.is_empty() and str(TR.car.node.get_meta("model", "")) == "caravan_v2", "the trading caravan is the caravan model")
	TR.car.node.queue_free(); TR.spots.erase(TR.car.spot); TR.car = {}
	# ---- (b) a coachmaster at every coach post
	var posts: Array = TR._posts()
	check(posts.size() == Realms.K.size(), "a coach post for every realm (%d)" % posts.size())
	for P in posts:
		p.x = P.x + 1.0; p.z = P.z + 6.0
		g.wild.stream(p.x, p.z, true)
		TR.t = 0.0; await frames(3)
		var f = P.get("cm")
		var ok: bool = f is Folk and is_instance_valid(f) and f.get_parent() == P.node
		check(ok, "%s: the coachmaster stands at the post" % P.n)
		if not ok: continue
		var tag: Array = f.find_children("*", "Label3D", true, false).filter(func(l): return l.text == "Coachmaster")
		check(not tag.is_empty(), "  with his name tag")
		check(f.player_ref == p and (f.model == null or str(f.job_id).begins_with("coachmaster")), "  in his own look (%s), lively" % f.job_id)
		var sp: Array = TR.spots.filter(func(s): return s.kind == "post" and is_same(s.o, P))
		check(sp.size() == 1 and Vector2(sp[0].x - P.cx, sp[0].z - P.cz).length() < 0.1, "  the post's prompt is where he stands")
		var gp := Vector3(P.cx, 0, P.cz)
		check(Vector2(f.global_position.x - gp.x, f.global_position.z - gp.z).length() < 0.05, "  and he is drawn there")
		var lx: float = P.cx - P.x; var lz: float = P.cz - P.z
		var in_coach := lx > 1.6 and lx < 3.4 and lz > -1.4 and lz < 3.9   # the coach and its team
		var in_board := absf(lx) < 1.0 and absf(lz - 1.55) < 0.3            # the sign pole and board
		check(not in_coach and not in_board, "  clear of his coach, its horses and the sign (%.1f, %.1f)" % [lx, lz])
		p.x = P.cx; p.z = P.cz + 1.0
		var t = g.talk_target()
		for i in 40:   # a passer-by may be nearer than he is for a moment
			if t != null and str(t.key) == "post:" + str(P.id): break
			await frames(5); t = g.talk_target()
		check(t != null and str(t.key) == "post:" + str(P.id) and t.extra.get("g", "") == "m", "  T talks to him (%s)" % (str(t.key) if t != null else "nobody"))
		# walk round behind him: he turns to you
		var y0: float = f.rotation.y
		p.x = P.cx; p.z = P.cz - 3.0
		await frames(40)
		check(absf(wrapf(f.rotation.y - y0, -PI, PI)) > 0.5, "  he turns to face you (%.2f rad)" % wrapf(f.rotation.y - y0, -PI, PI))
	var home = TR.post_by_id("aldmoor")
	TR.clear()
	check(home.cm == null and not TR.spots.any(func(s): return s.kind == "post"), "he goes with the post when you leave")
	# ---- (c) the Old Line in our own art
	var mv = p.mv
	var found = null
	var SS: float = Move.SITE_K["rail"][0]
	var ci := floori(home.x / SS); var cj := floori(home.z / SS)
	for r in 4:
		for sj in range(cj - r, cj + r + 1):
			for si in range(ci - r, ci + r + 1):
				if found != null: break
				var s = mv.site_at("rail", si, sj)
				if s == null: continue
				var nb := 0
				for d in [[1, 0], [0, 1], [-1, 0], [0, -1]]:
					var o1 = mv.site_at("rail", si + d[0], sj + d[1])
					if o1 != null and TR.link_ok(s, o1): nb += 1   # lines that run (P2#7, P2#8)
				if nb >= 2: found = s
		if found != null: break
	check(found != null, "found an Old Line halt with two lines or more")
	if found != null:
		p.x = found.x; p.z = found.z + 4.0
		g.wild.stream(p.x, p.z, true); await frames(2)
		var A = TR.build_site("rail", found)
		TR.sites.append(A)
		var n: Node3D = A.node
		check(_no_boxes(n), "the halt has none of the old box platform, posts or rails")
		var tt = n.get_node_or_null("turntable"); var hl = n.get_node_or_null("halt"); var cart = n.get_node_or_null("cart")
		check(tt != null and hl != null, "a turntable with its switch, and a platform with its shelter and lamp")
		check(cart != null and str(cart.get_meta("model", "")) == "minecart_v2", "a mine cart (our model) stands on the turntable")
		var lab: Array = hl.find_children("*", "Label3D", true, false) if hl != null else []
		check(lab.any(func(l): return l.text == str(A.rail.n)), "the halt's name is on a board under the shelter")
		_lay_all(TR)
		var mms: Array = n.get_children().filter(func(c): return c is MultiMeshInstance3D)
		var track := PropKit.baked_mesh("rail_track"); var tres := PropKit.baked_mesh("rail_trestle")
		var tb := track.get_aabb()
		check(absf(tb.get_center().x) < 0.01 and absf(tb.get_center().z) < 0.01 and absf(tb.end.y - 0.15) < 0.01, "a length of track lies where its model does: rails 15 cm up, its ends a length apart (%s)" % tb)
		var cnt := 0
		var all_ours := not mms.is_empty()
		for mi in mms:
			if mi.multimesh.mesh != track and mi.multimesh.mesh != tres: all_ours = false
			cnt += mi.multimesh.instance_count
		var want := 0.0
		for e in TR.lines_of(found): want += (minf(Transport.way_len(e.way) / 2.0, 170.0) - Transport.TRACK_R0) / Transport.TRACK_LEN
		check(all_ours and absi(cnt - roundi(want)) <= 4, "every line is laid with our track to halfway (%d lengths, %d expected)" % [cnt, roundi(want)])
		# the pieces lie on the ground and follow the line
		var on_ground := true
		for mi in mms:
			for i in mi.multimesh.instance_count:
				var tf: Transform3D = mi.multimesh.get_instance_transform(i)
				var wp: Vector3 = n.global_transform * tf.origin
				if absf(wp.y - Wild.gy(wp.x, wp.z)) > 0.6: on_ground = false
		check(on_ground, "the track lies on the ground (pitched to its slope)")
		var sp2: Array = TR.spots.filter(func(s): return s.kind == "rail" and is_same(s.o, A.rail))
		check(sp2.size() == 1 and hl != null and Vector2(sp2[0].x - (found.x + hl.position.x), sp2[0].z - (found.z + hl.position.z)).length() < 0.1, "you use the halt from its platform")
		var lines: Array = TR.lines_of(found).map(func(e): return e.way[1] - e.way[0])
		var clear: float = TR._halt_clear(Vector2(hl.position.x, hl.position.z), hl.rotation.y - PI, lines) if hl != null else -1.0
		check(clear > 0.0, "the platform stands clear of every line (%.2f m)" % clear)
		# riding a cart: our cart, wheels turning
		p.x = found.x; p.z = found.z
		TR.start_ride({"kind": "cart", "pts": [{"x": p.x, "z": p.z}, {"x": p.x + 30.0, "z": p.z}], "v": 18.0, "wheels": true, "hop": true, "name": "test"})
		var rw: Array = TR.ride.node.get_meta("wheels", [])
		var a0: float = rw[0].rotation.x if not rw.is_empty() else 0.0
		await frames(10)
		check(str(TR.ride.node.get_meta("model", "")) == "minecart_v2" and not rw.is_empty() and absf(rw[0].rotation.x - a0) > 0.3, "the cart you ride is our mine cart, its wheels turning")
		TR.ride_end(true)
	# ---- (d) across a chasm of the Yornlands it goes on a tall trestle, level with the rim: its rails and the cart went down one wall and up the other
	TR.clear()
	var cross = null; var way := PackedVector2Array(); var mid := 0.0
	for sj in range(floori(4600.0 / SS), floori(8000.0 / SS)):
		for si in range(floori(4600.0 / SS), floori(8000.0 / SS)):
			var s = mv.site_at("rail", si, sj) if cross == null else null
			if s == null: continue
			for e in TR.lines_of(s):
				var L := minf(Transport.way_len(e.way) / 2.0, 120.0) - 10.0
				for r in range(16, maxi(16, int(L))):
					var q: Vector2 = Transport.along(e.way, float(r), float(r) + 1.0, 1)[0]
					if cross == null and Wild.sp_f(floori(q.x / 4.0), floori(q.y / 4.0)) == 1 and g.wild.tile(floori(q.x), floori(q.y)) == Wild.T_CHASM: cross = s; way = e.way; mid = r
	check(cross != null, "the Old Line crosses a chasm somewhere in the Yornlands")
	if cross != null:
		var P := Transport.along(way, mid - 14.0, mid + 14.0, 14); p.x = P[0].x; p.z = P[0].y
		g.wild.stream(p.x, p.z, true); await frames(2)
		var A = TR.build_site("rail", cross); TR.sites.append(A)
		_lay_all(TR)
		var high := 0; var steep := 0.0; var off := 0.0
		for mi in A.node.get_children().filter(func(c): return c is MultiMeshInstance3D):
			for i in mi.multimesh.instance_count:
				var tf: Transform3D = mi.multimesh.get_instance_transform(i); var wp: Vector3 = A.node.global_transform * tf.origin
				if mi.multimesh.mesh == PropKit.baked_mesh("rail_viaduct"): high += 1
				elif Wild.gy(wp.x, wp.z) < -1.0: high = -999   # (rails without a trestle in a chasm)
				steep = maxf(steep, absf(tf.basis.z.normalized().y)); off = maxf(off, absf(wp.y - Wild.rim(wp.x, wp.z)))
		check(high > 1 and steep < 0.3 and off < 0.6, "there it stands on a trestle down to the floor, level with the rim (%d lengths, steepest %.2f, %.2f m off)" % [high, steep, off])
		check(absf(PropKit.baked_mesh("rail_viaduct").get_aabb().position.y + Wild.CD) < 0.3, "whose piles reach the floor (%.2f m)" % PropKit.baked_mesh("rail_viaduct").get_aabb().position.y)
		TR.start_ride({"kind": "cart", "pts": [{"x": P[0].x, "z": P[0].y}, {"x": P[-1].x, "z": P[-1].y}], "v": 14.0, "wheels": true, "name": "test"})
		var low := 0.0; var tilt := 0.0; var over := 0
		for i in 400:
			await frames(1)
			if TR.ride.is_empty(): break
			if Wild.gy(p.x, p.z) < -1.0: over += 1
			low = minf(low, minf(p.ground_y(g) + p.jy, TR.ride.node.position.y)); tilt = maxf(tilt, absf(TR.ride.node.rotation.x))
		check(over > 2 and low > -0.6 and tilt < 0.3, "and you ride across it on the level (%d frames over it, lowest %.2f m, leaning %.2f)" % [over, low, tilt])
	print("WAGONSTEST OK (%d failed)" % fails)
	get_tree().quit()


## its track is laid as the ground under it is made (P2#8): make all that ground here, then let it be laid
func _lay_all(TR) -> void:
	for Q in TR.track_q:
		for k in 5:
			var q: Vector2 = (Q[4][Q[5]] as Vector2).lerp(Q[4][Q[5] + Q[6]], k / 4.0)
			Wild._shape(g.wild.get_data(floori(q.x) / Wild.CH, floori(q.y) / Wild.CH))
	for i in 200:
		if TR.track_q.is_empty(): break
		TR._track_tick()
