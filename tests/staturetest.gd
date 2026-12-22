extends Node
## How tall you stand (task 42, owner: "meet in the middle"): your eye, your third-person body, the townsfolk,
## swimming, riding, the third-person camera under a roof, cave roof spikes, shots at small foes and the hook.
## Numbers from data/stature.json. Run: -- --staturetest
var g
var fails := 0

func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok: fails += 1


func frames(n: int) -> void:
	for i in n: await get_tree().process_frame


## a body's eye height in the world (its eye bone if the skeleton has one, else a little above the head bone)
func eye_y(f: Folk) -> float:
	if f.model == null: return -1.0
	var sks := f.model.find_children("*", "Skeleton3D", true, false)
	if sks.is_empty(): return -1.0
	var sk: Skeleton3D = sks[0]
	var b := -1; var off := 0.0
	for i in sk.get_bone_count():
		if sk.get_bone_name(i).to_lower().begins_with("eye"): b = i; break
	if b < 0: b = sk.find_bone("head"); off = 0.1 * f.scale.y
	return (sk.global_transform * sk.get_bone_global_pose(b)).origin.y + off


func bone_y(f: Folk, bn: String) -> float:
	var sk: Skeleton3D = f.model.find_children("*", "Skeleton3D", true, false)[0]
	return (sk.global_transform * sk.get_bone_global_pose(sk.find_bone(bn))).origin.y


func foe(body: String, dist: float):
	var p = g.player
	var L: Array = DB.MONS.filter(func(x): return x.get("body", "") == body and not x.get("boss", false) and not x.get("elder", false) and not x.get("fly", false))
	if L.is_empty(): return null
	for k in 16:
		var a := k * TAU / 16.0
		var c := Vector2(p.x + cos(a) * dist, p.z + sin(a) * dist)
		if not g.dun.collide(c.x, c.y, 0.6) and g.dun.los(p.x, p.z, c.x, c.y):
			var e = g.spawn(L[0], c.x, c.y)
			e.dormant = false; e.aggro = true; e.cd = 99.0; e.spd = 0.0   # it stands where it is put
			return e
	return null


func clear_foes() -> void:
	for e in g.enemies.duplicate():
		g.enemies.erase(e); e.queue_free()
	for q in g.pshots.duplicate():
		q.mesh.queue_free(); g.pshots.erase(q)
	for q in g.eshots.duplicate():
		q.mesh.queue_free(); g.eshots.erase(q)


## face a foe, look level (or pitch up by pt), fire; true when it was hurt
func level_shot(w: Dictionary, e, pt := 0.0) -> bool:
	var p = g.player
	p.yaw = atan2(-(e.x - p.x), -(e.z - p.z)); p.pitch = pt
	await frames(2)
	p.yaw = atan2(-(e.x - p.x), -(e.z - p.z)); p.pitch = pt; p.rotation = Vector3(pt, p.yaw, 0.0)
	var h0: float = e.hp
	g.player_fire(w)
	for i in 40:
		await frames(1)
		if not is_instance_valid(e) or e.hp < h0 or not (e in g.enemies): return true
	return false


func _ready() -> void:
	g = get_parent()
	await get_tree().process_frame
	var f := FileAccess.open("res://data/stature.json", FileAccess.READ)
	var J = JSON.parse_string(f.get_as_text()) if f != null else null
	check(J is Dictionary and absf(Player.EYE - float(J.eye)) < 0.001 and Player.EYE > 1.0, "your eye height comes from data/stature.json (%.2f)" % Player.EYE)
	Saves.delete_slot(5)
	g.new_game(5)
	await frames(3)
	var p = g.player
	# 1. the townsfolk: a typical adult's eye is about level with yours, a child's is lower
	var ad := Folk.make("villager", "", "", 1.0, 41); add_child(ad)
	var kid := Folk.make("villager", "", "", 0.75, 42); add_child(kid)
	await frames(2)
	var ae := eye_y(ad); var ke := eye_y(kid)
	check(absf(ae - Player.EYE) < 0.25, "an adult townsperson's eye (%.2f) is about level with yours (%.2f)" % [ae, Player.EYE])
	check(ke > 0.0 and ke < ae - 0.1, "a child's eye is lower (%.2f)" % ke)
	var tot := 0.0; var n := 0
	for o in g.people.list:
		if o.node != null and is_instance_valid(o.node) and o.node.model != null and o.node.is_inside_tree():
			var e := eye_y(o.node)
			if e > 0.0 and float(o.node.scale.y) > 0.75: tot += e - o.node.global_position.y; n += 1
	if n > 0: check(absf(tot / n - Player.EYE) < 0.2, "Aldmoor's grown-ups average an eye of %.2f over %d people" % [tot / n, n])
	ad.queue_free(); kid.queue_free()
	# 2. your third-person body: its eye where your eye is
	var was: bool = g.tp.on
	if not g.tp.on: g.tp.toggle()
	await frames(4)
	var B: Folk = g.tp.body
	check(B != null and absf(B.scale.y - Player._stat("body_k", 0.0)) < 0.001, "your third-person body is drawn at body_k (%.2f)" % B.scale.y)
	var lh: float = 1.0
	if B.model != null: lh = B.model.scale.y
	var be: float = (eye_y(B) - B.global_position.y) / lh
	check(absf(be - Player.EYE) < 0.06, "your body's eye (%.2f at height 1) is where your camera is (%.2f)" % [be, Player.EYE])
	# 3. the third-person camera under a dungeon roof, looking down and at the top of a jump
	g.leave_town(3)
	await frames(4)
	clear_foes()
	check(g.dun.roofed and absf(g.dun.WH - 2.6) < 0.01, "a dungeon floor with a 2.6 m roof")
	# stand in the middle of a room, facing so the wall behind you is past the camera's reach (wherever leave_town put
	# you, a wall right behind cuts the camera in, which is right, but not what this checks)
	var clear_ok := false
	for r in g.dun.rooms:
		for k in 4:
			var yw := k * PI / 2.0; var cx: float = float(r.cx) + 0.5; var cz: float = float(r.cz) + 0.5
			var free := true; var t := 0.3
			while t <= ThirdP.DIST + 0.4:   # the camera's reach behind you, and a little room
				if g.dun.is_wall(cx + sin(yw) * t, cz + cos(yw) * t): free = false; break
				t += 0.1
			if free: p.x = cx; p.z = cz; p.yaw = yw; clear_ok = true; break
		if clear_ok: break
	check(clear_ok, "(a room with %.1f m clear behind you to stand in)" % (ThirdP.DIST + 0.4))
	var hi := -99.0; var d06 := -1.0
	for jy in [0.0, 0.74]:
		for pt in [0.0, -0.6, -1.2]:
			p.pitch = pt; p.jy = jy
			p.position = Vector3(p.x, Player.EYE + jy, p.z); p.rotation = Vector3(pt, p.yaw, 0.0)
			g.tp.place_cam(p)
			hi = maxf(hi, p.cam.global_position.y)
			if jy == 0.0 and pt == -0.6: d06 = p.cam.position.z
	p.jy = 0.0; p.pitch = 0.0
	check(hi < g.dun.WH - 0.05, "the third-person camera stays under the roof, looking down or jumping (highest %.2f)" % hi)
	check(d06 > 1.0, "looking down a little (pitch -0.6) under a 2.6 m roof, the camera stays well behind your head (%.2f m)" % d06)
	check(Player.EYE + 0.74 < g.dun.WH - 0.3, "your eye at the top of a jump (%.2f) stays under a 2.6 m roof" % (Player.EYE + 0.74))
	if g.tp.on != was: g.tp.toggle()
	await frames(2)
	# 4. shots: looking level at small walkers still hits, a bolt and a beam
	var w: Dictionary = p.weapons[0].duplicate()
	w.erase("elems"); w.erase("ench"); w.erase("sb"); w.erase("myth")
	w.traits = []
	for body in ["goblin", "slime"]:
		for pat in ["bolt", "beam"]:
			clear_foes(); await frames(1)
			var e = foe(body, 3.0)
			if e == null: check(false, "a %s to shoot at" % body); continue
			e.hp = 1e6; e.max_hp = 1e6
			var w2 := w.duplicate(); w2.pat = pat
			var hit: bool = await level_shot(w2, e)
			if not hit: print("  shot debug: foe at %.2f,%.2f eye %.2f, you %.2f,%.2f, shots %d" % [e.x, e.z, e.eye_y(g.time), p.x, p.z, g.pshots.size()])
			check(hit, "a level %s at a %s 3 m away (size %.2f) hits" % [pat, body, float(e.m.s)])
	# aiming clearly up at a goblin still misses, as it did from the old eye (the help keeps difficulty, not adds aim)
	for pat in ["bolt", "beam"]:
		clear_foes(); await frames(1)
		var e2 = foe("goblin", 3.0)
		if e2 == null: check(false, "a goblin to miss"); continue
		e2.hp = 1e6; e2.max_hp = 1e6
		var w3 := w.duplicate(); w3.pat = pat
		var hit2: bool = await level_shot(w3, e2, 0.3)
		check(not hit2, "a %s aimed well up (pitch 0.3) at a goblin 3 m away flies over it, as before" % pat)
	# and with the crosshair on a foe the shot crosses it where the crosshair does (play-through fix, 22 Dec 2026: the
	# old help kept the old eye's crossing height, 0.65 m under the crosshair, so shots at small foes hit the ground)
	clear_foes(); await frames(1)
	var e3 = foe("goblin", 3.0)
	if e3 != null:
		var ht: float = Vector2(e3.x - p.x, e3.z - p.z).length()
		var ey: float = e3.eye_y(g.time)
		var pt := atan2(ey - Player.EYE, ht)
		p.yaw = atan2(-(e3.x - p.x), -(e3.z - p.z)); p.pitch = pt; p.rotation = Vector3(pt, p.yaw, 0.0)
		var A: Vector3 = p.aim_dir()
		var want2: float = (ey - (Player.EYE - 0.15)) / ht
		var got = g.aim_help_vy(A)
		check(got != null and absf(float(got) - want2) < 0.02, "a shot with the crosshair on a goblin crosses it at the crosshair (slope %s, want %.3f)" % [str(got), want2])
		p.pitch = 0.0
	clear_foes()
	# 5. the hook: a level throw pulls you up just as before
	p.mv.hook = {}
	p.mv._latch(p.x + 3.0, Player.EYE - 0.15, p.z, false)
	var want: float = minf(9.0, 3.4 + 0.65 * 1.6 + 3.0 * 0.12)
	check(absf(p.vy - want) < 0.1, "a level hook throw lifts you as it always did (vy %.2f, was %.2f)" % [p.vy, want])
	p.mv.hook = {}; p.mv.grap = {}; p.vy = 0.0; p.jy = 0.0
	await frames(3)
	# 6. cave roof spikes clear your eye at the top of a jump
	var LS = JSON.parse_string(FileAccess.get_file_as_string("res://data/gates/landscapes.json"))
	var low := 99.0; var low_id := ""
	for sc in LS.scenes:
		if str(sc.style) != "cave": continue
		var top: float = float(sc.wall_h[0]) + 0.05
		for rf in sc.get("land", {}).get("roof", []):
			var lm: Mesh = GateScape.land_mesh(str(rf.model))
			var mh: float = lm.get_aabb().end.y if lm != null else 9.0   # hung upside down: its top becomes its tip
			var tip: float = top - float(rf.get("size", [0.8, 1.3])[1]) * mh
			if tip < low: low = tip; low_id = str(sc.id)
	check(low > Player.EYE + 0.74 + 0.05, "the lowest cave roof spike (%.2f, %s) clears your eye at the top of a jump (%.2f)" % [low, low_id, Player.EYE + 0.74])
	# 7. out in the wild: swimming and riding
	g.enter_wild(); await frames(4)
	var wt := Vector2(-1, -1)
	for d in range(10, 900, 6):
		for a in 24:
			var x: float = p.x + cos(a / 24.0 * TAU) * d; var z: float = p.z + sin(a / 24.0 * TAU) * d
			var ok := true
			for dz in range(-2, 3):
				for dx in range(-2, 3):
					if not g.wild.in_water(x + dx, z + dz): ok = false
			if ok: wt = Vector2(x, z); break
		if wt.x >= 0: break
	if wt.x >= 0:
		p.x = wt.x; p.z = wt.y
		await get_tree().create_timer(2.0).timeout   # the view sinks smoothly
		var above: float = p.position.y - Wild.gy(p.x, p.z)
		check(p.swim and absf(above - Player._stat("swim_eye", 0.45)) < 0.06, "swimming, your eye is %.2f above the water (swim_eye %.2f)" % [above, Player._stat("swim_eye", 0.45)])
	else: check(false, "a lake to swim in")
	# riding a horse: the eye is above your seated body's, and well above standing
	var M: Mounts = g.mounts
	var C := M.rhc()
	p.coins = 100000
	M.build_stable("horse")
	C.horse.append(Mounts.roll("horse")); C.act = C.horse[-1].id
	p.x = wt.x + 40.0 if wt.x >= 0 else p.x
	for r in range(0, 200, 3):
		var ok2 := false
		for a in 16:
			var x2: float = p.x + cos(a / 16.0 * TAU) * r; var z2: float = p.z + sin(a / 16.0 * TAU) * r
			if not g.wild.is_wall(x2, z2) and not g.wild.in_water(x2, z2) and not g.wild.in_water(x2 + 2, z2) and not g.wild.in_water(x2 - 2, z2):
				p.x = x2; p.z = z2; ok2 = true; break
		if ok2: break
	await get_tree().create_timer(2.0).timeout   # out of the water: the view rises back smoothly
	var stand: float = p.position.y - Wild.gy(p.x, p.z)
	if not g.tp.on: g.tp.toggle()
	M.call_mount(); await frames(6)
	await get_tree().create_timer(0.5).timeout
	check(M.riding(), "riding your horse")
	if M.riding():
		var ride_eye: float = p.position.y - Wild.gy(p.x, p.z) - p.cam.position.y * 0.0
		var B2: Folk = g.tp.body
		var body_eye: float = eye_y(B2) - Wild.gy(p.x, p.z)
		var hips: float = bone_y(B2, "hips") - Wild.gy(p.x, p.z)
		check(ride_eye > stand + 0.2, "in the saddle your eye (%.2f) is well above standing (%.2f)" % [ride_eye, stand])
		check(ride_eye > body_eye - 0.02, "and not below your seated body's own eye (%.2f)" % body_eye)
		check(absf(hips - M.seat_h()) < 0.08, "your body's hips (%.2f) sit on the saddle (%.2f)" % [hips, M.seat_h()])
		var R: Dictionary = M.ride.w.R
		if R.has("pk"):
			var sw: Vector3 = (R.root as Node3D).to_global((R.pk as PackBeast).seat())
			var sk: Skeleton3D = B2.model.find_children("*", "Skeleton3D", true, false)[0]
			var hw: Vector3 = sk.global_transform * sk.get_bone_global_pose(sk.find_bone("hips")).origin
			var fwd := Vector3(-sin(p.yaw), 0, -cos(p.yaw))
			print("  seat %s hips %s you %.2f,%.2f  hips ahead of the saddle by %.2f" % [sw, hw, p.x, p.z, (hw - sw).dot(fwd)])
			check(absf((hw - sw).dot(fwd)) < 0.15, "your hips sit over the saddle, not on the neck (%.2f m off)" % (hw - sw).dot(fwd))
		var top: float = M.ride.w.R.root.scale.y
		var base: float = float(PackBeast.looks().kinds["mount:horse"].get("scale", 0.55)) if R.has("pk") else float(Mounts.SH[Mounts.SP["horse"].shape].scale)
		var want3: float = base * float(M.ride.c.get("size", 1.0)) * Player._stat("beast_k", 1.0)
		check(absf(top - want3) < 0.03 and Player._stat("beast_k", 1.0) > 1.3, "the horse is drawn at beast_k (scale %.2f, want %.2f)" % [top, want3])
		M.dismount(true); await frames(2)
	if g.tp.on != was: g.tp.toggle()
	# 8. a boat, a gondola and a coach keep their old seated eye
	var T = g.transport
	if T != null:
		T.boat = {"k": 0}
		check(absf(T.cam_h() + Player.EYE - Player._stat("boat_eye", 0.0)) < 0.001 and absf(Player._stat("boat_eye", 0.0) - 1.15) < 0.001, "in a boat your eye stays at 1.15")
		T.boat = {}
		T.ride = {"kind": "gondola"}
		check(absf(T.cam_h() + Player.EYE - 0.9) < 0.001, "in a gondola your eye stays at 0.9")
		T.ride = {"kind": "coach"}
		check(absf(T.cam_h() + Player.EYE - 1.55) < 0.001, "in a coach your eye stays at 1.55")
		T.ride = {}
	print("STATURETEST %s (%d failed)" % ["OK" if fails == 0 else "FAILED", fails])
	get_tree().quit()
