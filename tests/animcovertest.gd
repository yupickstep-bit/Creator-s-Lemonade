extends Node
## Every moving creature really animates (owner, 21 Dec 2026: "some of the monsters dont have animations").
## Monsters: every body in DB.MONS (plain, elder, every element's wisp, the bosses), every gate theme's kinds (plain
## and elder) and masters, and the Great Beasts of the Yornlands are set down, made to chase you for two seconds, and must: move; play a walk / run / fly
## clip that is set to loop, is still playing at the end and advances every frame; move their bones; keep step with
## the ground or bound along when their legs can't; and have an attack, a hit and a death to play. A second monster
## of a kind after the first is gone, and the lighter Low-quality files, loop too (they once froze after one cycle).
## Old code-built bodies must waddle. Anything within 12 m animates on every frame at every quality.
## Animals: every kind in data/animal_looks.json idles, walks and runs on a looping, advancing clip; the wild's own
## animals (scripts/fauna.gd) step, hop, flap or wriggle while they move. Run: -- --animcovertest
## (Headless nothing is ever "on screen", so the test switches that one check off and steps each model's own
## DistanceAnimLOD by hand; the pictures test --animcovershots runs the untouched path on a real screen.)
var g
var fails := 0
const DT := 0.05
const LOD := preload("res://scripts/quality/distance_anim_lod.gd")
const Deaths := preload("res://tools/anim_kit/deaths.gd")

func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok: fails += 1


func frames(n: int) -> void:
	for i in n: await get_tree().process_frame


func clear_foes() -> void:
	for e in g.enemies.duplicate():
		g.enemies.erase(e); e.queue_free()
	for q in g.eshots.duplicate():
		q.mesh.queue_free(); g.eshots.erase(q)
	for h in g.hazards.duplicate():
		h.mesh.queue_free(); g.hazards.erase(h)


## every monster worth a look: [label, monster]
func defs() -> Array:
	var out: Array = []
	var seen := {}
	for m in DB.MONS:
		if str(m.get("el", "")) != "" and not m.get("boss", false) and m.body != "wisp": continue   # an element only tints the same model (wisps have a kind each)
		var k := "%s%s%s" % [m.body, " elder" if m.get("elder", false) else "", (" boss: " + str(m.name)) if m.get("boss", false) else ""]
		if m.body == "wisp" and str(m.get("el", "")) != "": k += " " + str(m.el)
		if seen.has(k): continue
		seen[k] = true
		out.append([k, m])
	for T in g.gates.TH.get("themes", []):
		for b in T.get("enemies", []):
			for eld in [false, true]:
				var L: Array = DB.MONS.filter(func(x): return x.body == b and not x.get("boss", false) and x.get("elder", false) == eld and (eld or str(x.get("el", "")) == ""))
				if L.is_empty(): continue
				var gm: Dictionary = g.gates.gate_look(T, L[0])
				out.append(["gate %s: %s (%s)" % [T.id, gm.name, b], gm])
		out.append(["gate master: " + str(g.gates.boss_def(str(T.id)).name), g.gates.boss_def(str(T.id))])
	for k in YornWar.D().beasts: out.append(["Great Beast: " + str(YornBeasts.mon(k).name), YornBeasts.mon(k)])
	return out


func skel_of(n: Node) -> Skeleton3D:
	var L := n.find_children("*", "Skeleton3D", true, false)
	return L[0] if not L.is_empty() else null


func pose(sk: Skeleton3D) -> Array:
	var a: Array = []
	if sk == null: return a
	for i in sk.get_bone_count(): a.append(sk.get_bone_pose(i))
	return a


func pose_diff(a: Array, b: Array) -> float:
	var d := 0.0
	for i in mini(a.size(), b.size()):
		d += ((a[i] as Transform3D).origin - (b[i] as Transform3D).origin).length() + (a[i] as Transform3D).basis.get_rotation_quaternion().angle_to((b[i] as Transform3D).basis.get_rotation_quaternion())
	return d


## the model's own DistanceAnimLOD, with the "is it on screen" check off (headless nothing ever is)
func lod_of(n: Node) -> Node:
	for c in n.get_children():
		if c.get_script() == LOD: c.set("on_screen", null); return c
	return null


## set a monster chasing you across the room for two seconds; what went wrong ("" = nothing). thin: it may be more
## than 12 m off at Low quality, where its clip is allowed to step on every other frame
func run_monster(m: Dictionary, secs := 2.0, thin := false) -> String:
	var p = g.player
	p.x = 30.5; p.z = 20.5
	var e = g.spawn(m, 12.5, 20.5)
	e.dormant = false; e.aggro = true; e.cd = 999.0
	await frames(1)
	var bad: Array = []
	var lk: EnemyLook = e.look
	var n := int(secs / DT); var from := n / 3
	var moved_n := 0
	if lk == null:
		# the old puffed body: it waddles from side to side and bobs as it walks (Enemy.animate)
		var waddle := 0.0; var z0: float = 0.0
		for i in n:
			e.cd = 999.0; p.inv = 99.0; g.time += DT
			e.tick(DT, g)
			if i >= from and e.moved:
				moved_n += 1
				waddle = maxf(waddle, absf(e.body_mesh.rotation.z - z0))
			z0 = e.body_mesh.rotation.z
		if moved_n == 0: bad.append("never moved")
		elif waddle < 0.002: bad.append("old body slides without a waddle")
		clear_foes()
		return "; ".join(bad)
	var an: AnimationPlayer = lk.anim if lk.wisp == null else lk.wisp.anim
	if an == null:
		clear_foes(); return "no AnimationPlayer in its model"
	var lod := lod_of(lk)
	if lk.wisp == null and lod == null: bad.append("no far-animation node")
	var sk := skel_of(lk)
	var walk_n := 0; var adv := 0; var posed := 0; var playing := 0; var looped := 0; var tot := 0
	var worst_slip := 0.0; var bounded := false; var clip := ""; var bound_max := 0.0; var lag_n := 0
	var Mo := Enemy.motion()
	for i in n:
		e.cd = 999.0; p.inv = 99.0; g.time += DT
		e.tick(DT, g)
		lk._process(DT)
		var pos0 := an.current_animation_position
		var ps0 := pose(sk)
		if lod != null: lod._process(DT)
		else: an.advance(DT)   # (a wisp's own player runs by itself in the game)
		if i < from: continue
		tot += 1
		if e.moved: moved_n += 1
		if lk.cur in ["walk", "run", "fly_move"] or not e.moved: walk_n += 1
		if an.current_animation != "":
			playing += 1; clip = an.current_animation
			if an.get_animation(an.current_animation).loop_mode == Animation.LOOP_LINEAR: looped += 1
			if absf(an.current_animation_position - pos0) > 1e-5: adv += 1
		if pose_diff(ps0, pose(sk)) > 1e-4: posed += 1
		# legs and ground: a walker keeps step, or bounds when it can't
		if lk.cur in ["walk", "run"] and lk.C.get("steps", true) and (not e.fly or lk.C.get("ground", false)) and lk.wisp == null and lk.vs > 0.5:
			var cv := float(lk.C.get(lk.cur + "_v", Mo.get(lk.cur + "_v", 2.0))) * maxf(0.1, float(m.s))
			var raw: float = lk.vs / cv
			if lk.lag > 0.0:   # faster than its legs can step: past a little, it must bound
				if lk.lag > 0.1: lag_n += 1; bound_max = maxf(bound_max, lk._bound)
				bounded = lag_n >= 8   # (a hop's quick middle is over before a bound could show)
			elif absf(raw - lk.step_k) > 0.05 and raw > float((lk.C.get("speed_k", Mo.speed_k) as Array)[0]): worst_slip = maxf(worst_slip, absf(raw - lk.step_k))
	if moved_n == 0: bad.append("never moved")
	if walk_n < tot: bad.append("moving without a walk/run/fly clip on %d of %d frames (%s)" % [tot - walk_n, tot, lk.cur])
	if playing < tot: bad.append("no clip playing on %d of %d frames" % [tot - playing, tot])
	if looped < playing: bad.append("clip %s is not set to loop" % clip)
	var need := (tot / 2 - 2) if thin else (tot - 1)
	if adv < need: bad.append("clip stood still on %d of %d frames" % [tot - adv, tot])
	if posed < need: bad.append("bones did not move on %d of %d frames" % [tot - posed, tot])
	if worst_slip > 0.0: bad.append("legs out of step with the ground by %.2f" % worst_slip)
	if bounded and bound_max <= 0.05: bad.append("legs too slow for the ground and no bound")
	# an attack, a hit and a death to play
	var kit: Array = DB.KIT.get(str(m.body), ["attack"])
	lk.once_t = 0.0; lk.attack(str(kit[0]))
	if lk.once_t <= 0.0: bad.append("no attack clip for %s" % kit[0])
	if not lk._has(lk._clip_name("hit")): bad.append("no hit clip")
	else:
		lk.once_t = 0.0; lk.play_once("hit")
		if lk.once_t <= 0.0: bad.append("the hit clip did not play")
	if not lk._has(lk._clip_name("death")): bad.append("no death clip")
	clear_foes()
	return "; ".join(bad)


## one of every model dies: how many, and which come to lie badly (where the skin is: tools/anim_kit/deaths.gd; what dies in the water sinks)
func lying(L: Array) -> Array:
	var bodies: Array = []; var bad: Array = []; var seen := {}; var n := 0; var todo := L.duplicate()
	while not todo.is_empty() or not bodies.is_empty():
		await frames(1)
		var d = todo.pop_back(); var id := EnemyLook.resolve(d[1]) if d != null else ""
		if id != "" and not seen.has(id) and id != "wisp" and not id.begins_with("people:") and not id in Deaths.WATER:
			seen[id] = true
			var e = g.spawn(d[1], 5.5 + seen.size() % 30, 6.5 + seen.size() / 30 * 6); await frames(1)
			var lk: EnemyLook = e.look; EnemyLook.corpses = 0
			lk.leave_body(); g.enemies.erase(e); e.queue_free()
			if lk.dead: bodies.append([lk, Deaths.skin_of(lk.model, skel_of(lk), lk.C.get("fall", {})), 0.0])
			else: bad.append(id + " left no body")
		for q in bodies.duplicate():
			var lk: EnemyLook = q[0]; q[2] += get_process_delta_time()
			if lk._dead_t < lk._dead_ln or q[2] < 1.05: continue   # (still falling)
			bodies.erase(q); n += 1
			var gy := Wild.gy(lk.position.x, lk.position.z); var sk := skel_of(lk); var w := Deaths.lows(q[1], sk, sk.global_transform); var H: float = lk.box_h * lk.scale.y
			if w.trunk < gy - 0.14 * H: bad.append("%s: %.2f of its height under the ground" % [lk.id, (gy - w.trunk) / H])
			if w.low > gy + 0.14 * H: bad.append("%s: %.2f of its height over the ground" % [lk.id, (w.low - gy) / H])
			lk.queue_free()
	return [n, bad]


## an animal by itself: idles, walks and runs on looping clips that advance
func run_beast(kind: String) -> String:
	var b := PackBeast.make(kind)
	if b == null: return "no model"
	add_child(b)
	b.global_position = Vector3(g.player.x + 3.0, 0, g.player.z)
	b.auto = false
	await frames(1)
	var bad: Array = []
	if b.wisp != null:
		var wa: AnimationPlayer = (b.wisp as Wisp).anim
		b.speed = 1.0; b._process(DT)
		var w0 := wa.current_animation_position
		wa.advance(DT)
		if wa.current_animation == "" or wa.get_animation(wa.current_animation).loop_mode != Animation.LOOP_LINEAR or wa.current_animation_position == w0: bad.append("the wisp's drift does not loop or advance")
		b.queue_free()
		return "; ".join(bad)
	var lod := lod_of(b)
	if lod == null: bad.append("no far-animation node")
	var K: Dictionary = PackBeast.looks().kinds[kind]
	var flies: bool = kind in ["fauna:bird", "fauna:vulture", "fauna:dove", "pet:bat"]
	var modes: Array = [["idle", 0.0, ""]]
	if not b._gaits.is_empty():
		var sz := b.size * b.parent_k
		modes.append(["walk", float(b._gaits[0][1]) * sz, ""])
		modes.append(["run", float(b._gaits[b._gaits.size() - 1][1]) * sz, ""])
	if flies: modes.append(["fly", 4.0, "fly"])
	for M in modes:
		b.speed = float(M[1]); b.state = str(M[2]); b._one = false
		var adv := 0; var clip := ""
		for i in 30:
			b._process(DT)
			var p0 := b.anim.current_animation_position
			if lod != null: lod._process(DT)
			if i >= 10 and b.anim.current_animation != "" and absf(b.anim.current_animation_position - p0) > 1e-5: adv += 1
			clip = b.anim.current_animation
		if clip == "": bad.append("%s: no clip" % M[0])
		elif adv < 19: bad.append("%s: clip %s stood still on %d of 20 frames" % [M[0], clip, 20 - adv])
		elif b.anim.get_animation(clip).loop_mode != Animation.LOOP_LINEAR: bad.append("%s: clip %s is not set to loop" % [M[0], clip])
		if M[0] in ["walk", "run"] and clip == b._clip("idle") and clip != str(b._gaits[0][0]): bad.append("%s: it stands (%s) while it moves" % [M[0], clip])
	if not b.has_clip("death"): bad.append("no death clip")
	if not b.has_clip("hit"): bad.append("no hit clip")
	if kind.begins_with("pet:") and not b.has_clip("attack"): bad.append("a pet with no attack clip")
	b.queue_free()
	return "; ".join(bad)


func _ready() -> void:
	g = get_parent()
	await get_tree().process_frame
	Saves.delete_slot(5)
	g.new_game(5)
	await frames(2)
	g.leave_town(3)
	await frames(3)
	clear_foes()
	var p = g.player
	p.hp = 1e9
	g.dun.custom(g.dun.N, Rect2i(3, 3, 34, 34), [], Vector2i(4, 4))
	Enemy.set_walls(false)
	# ---- 1. nothing near you is thinned, at any quality
	var near_ok := true
	for lv in [Quality.Level.LOW, Quality.Level.MEDIUM, Quality.Level.HIGH]:
		var R: Array = Quality.PROFILES[lv].anim_ranges
		for d in [0.5, 6.0, 11.9]:
			if LOD.step_for(d, R) != 1: near_ok = false
	check(near_ok and LOD.step_for(30.0, Quality.PROFILES[Quality.Level.LOW].anim_ranges) > 1 and LOD.step_for(500.0, []) == 1,
		"anything within 12 m animates on every frame at Low, Medium and High; far ones are still thinned on Low")
	# ---- 2. every monster
	var L := defs()
	var old_n := 0; var bad_n := 0
	for d in L:
		var why: String = await run_monster(d[1])
		if why != "": bad_n += 1
		check(why == "", "%s%s" % [d[0], (": " + why) if why != "" else " animates while it moves, and has an attack, a hit and a death"])
		await frames(1)
	check(L.size() >= 90, "%d kinds of monster checked (%d failed)" % [L.size(), bad_n])
	# ---- 2b. and every one of them comes to lie on the ground when it dies: neither under it nor in the air
	var lie: Array = await lying(L)
	check(lie[0] >= 80 and lie[1].is_empty(), "%d kinds of monster lie on the ground when they are dead %s" % [lie[0], lie[1]])
	# ---- 3. a second one after the first is gone still loops (people's bodies are unloaded in between)
	for b in ["knight", "cultist", "ghost"]:
		var m: Dictionary = DB.MONS.filter(func(x): return x.body == b and not x.get("boss", false))[0]
		var w1: String = await run_monster(m, 1.0)
		await frames(3)
		var w2: String = await run_monster(m, 4.0)   # longer than any walk cycle: a clip that plays once would have stopped
		check(w1 == "" and w2 == "", "a second %s, after the first is gone, still walks after 4 s%s" % [b, (" (" + w1 + " / " + w2 + ")") if w1 + w2 != "" else ""])
		await frames(2)
	# ---- 4. Low quality wears lighter files: their clips loop too, whichever quality came first
	var lv0: int = Quality.level
	var T0: Dictionary = g.gates.TH.themes[0]
	var gm: Dictionary = g.gates.gate_look(T0, DB.MONS.filter(func(x): return x.body == str(T0.enemies[3]) and not x.get("boss", false))[0])
	var seq_ok := true; var seq_why := ""
	for q in [Quality.Level.LOW, Quality.Level.MEDIUM, Quality.Level.LOW]:
		Quality.level = q
		var w3: String = await run_monster(gm, 4.0, q == Quality.Level.LOW)
		if w3 != "": seq_ok = false; seq_why = w3
		await frames(2)
	Quality.level = lv0
	check(seq_ok, "a gate monster (%s) keeps walking for 4 s at Low, then Medium, then Low again %s" % [gm.name, seq_why])
	# ---- 4b. a monster whose model is missing wears its old code-built body: that one waddles
	var ED: Dictionary = EnemyLook.data()
	var was: String = ED.by_body.rat
	ED.by_body.rat = "old"
	var rat_m: Dictionary = DB.MONS.filter(func(x): return x.body == "rat" and not x.get("elder", false) and str(x.get("el", "")) == "")[0]
	var w_old: String = await run_monster(rat_m)
	ED.by_body.rat = was
	check(w_old == "", "without its model a monster wears its old code-built body, and that waddles as it walks %s" % w_old)
	await frames(2)
	# ---- 5. a fast small body on slow legs bounds instead of sliding
	var hound: Dictionary = g.gates.gate_look(g.gates.TH.themes[0], DB.MONS.filter(func(x): return x.body == "rat" and not x.get("elder", false) and str(x.get("el", "")) == "")[0])
	p.x = 30.5; p.z = 20.5
	var he = g.spawn(hound, 12.5, 20.5); he.aggro = true; he.dormant = false
	await frames(1)
	var y_lo := INF; var y_hi := -INF
	for i in 40:
		he.cd = 999.0; g.time += DT; he.tick(DT, g); he.look._process(DT)
		if i > 20: y_lo = minf(y_lo, he.look.model.position.y); y_hi = maxf(y_hi, he.look.model.position.y)
	check(he.look.lag > 0.0 and y_hi - y_lo > 0.01 and he.look.step_k >= 2.0, "a hound on a rat's quick body steps %.1fx and bounds (rise %.3f)" % [he.look.step_k, y_hi - y_lo])
	he.spd = 0.0
	for i in 30:
		he.cd = 999.0; g.time += DT; he.tick(DT, g); he.look._process(DT)
	check(is_equal_approx(he.look.model.position.y, he.look._ly) and he.look.cur == "idle", "standing still, it stands level")
	clear_foes()
	# ---- 6. the fastest monsters against your own legs (data/monster_speed.json)
	var walk: float = Player.SPEED; var sprint: float = Player.SPEED * 1.55
	var zig := DB.mv("zig_fwd", 1.2) * sqrt(1.0 + pow(DB.mv("zig_side", 0.8), 2.0))
	var top := 0.0; var top_b := ""; var top_to := 0.0
	for b in DB.AI:
		var m2: Array = DB.MONS.filter(func(x): return x.body == b and not x.get("boss", false))
		if m2.is_empty(): continue   # bosses move at 0.8 of their body's speed
		var v: float = float(DB.AI[b][1]) * DB.mv("elder_k", 1.1)
		var over := v * (zig if DB.AI[b][0] in ["skitter", "scurry", "juke"] else 1.0)
		var to := v * (DB.mv("zig_fwd", 1.2) if DB.AI[b][0] in ["skitter", "scurry", "juke"] else 1.0)
		if over > top: top = over; top_b = b
		top_to = maxf(top_to, to)
	check(top < sprint and top_to < walk * 1.2, "no ordinary monster, even an elder, out-runs your sprint (fastest over the ground: elder %s %.2f; fastest toward you %.2f; you walk %.2f, sprint %.2f)" % [top_b, top, top_to, walk, sprint])
	check(float(DB.AI.rat[1]) < 3.4 and float(DB.AI.bat[1]) < 3.6 and float(DB.AI.spider[1]) < 3.0 and float(DB.AI.goblin[1]) < 2.9 and float(DB.AI.golem[1]) == 1.15,
		"rats, bats, spiders and goblins are slower than they were; slow bodies are untouched")
	# ---- 7. every animal kind
	var kinds: Array = PackBeast.looks().kinds.keys()
	var beast_bad := 0
	for k in kinds:
		var why2: String = await run_beast(str(k))
		if why2 != "": beast_bad += 1
		check(why2 == "", "%s%s" % [k, (": " + why2) if why2 != "" else " idles, walks and runs on looping clips"])
	check(kinds.size() >= 30, "%d kinds of animal checked (%d failed)" % [kinds.size(), beast_bad])
	# ---- 8. the wild's own animals move their legs, wings or bodies as they go
	g.enter_wild()
	await frames(6)
	var F: Fauna = g.fauna
	F.clear()
	p.x = 2600.5; p.z = 3100.5
	while g.wild.is_wall(p.x, p.z) or g.wild.in_water(p.x, p.z): p.x += 1.0
	await frames(3)
	for k in ["rabbit", "hare", "deer", "lizard", "bird", "vulture", "dove", "fish"]:
		F.clear()
		var ax: float = p.x + 9.0; var az: float = p.z   # (within 12 m: never thinned; past a deer's 7 m shyness)
		for t in 40:
			if F._free(ax, az): break
			ax += 1.0
		F._add(k, ax, az)
		var a: Dictionary = F.L[0]
		await frames(1)
		var pk: PackBeast = a.pk
		var lod: Node = lod_of(pk) if pk != null else null
		var adv := 0; var wig := 0.0; var went := 0.0; var clip := ""
		var last_rot: Vector3 = a.body.rotation; var last_y: float = a.node.position.y - Wild.gy(a.x, a.z)
		for i in 40:
			if k in ["rabbit", "hare", "deer", "lizard"]:
				a.st = "walk" if i < 20 else "flee"; a.t = 5.0; a.tx = a.x + 6.0; a.tz = a.z   # walking, then bolting
			var x0: float = a.x; var z0: float = a.z
			F._move(a, DT, p)
			went += Vector2(a.x - x0, a.z - z0).length()
			if pk != null:
				pk._process(DT)
				var p0 := pk.anim.current_animation_position
				if lod != null: lod._process(DT)
				if i >= 5 and pk.anim.current_animation != "" and absf(pk.anim.current_animation_position - p0) > 1e-5: adv += 1
				clip = pk.anim.current_animation
			else:
				var hy: float = a.node.position.y - Wild.gy(a.x, a.z)
				wig += (a.body.rotation - last_rot).length() + absf(hy - last_y)
				for w in a.wing: wig += absf((w as Node3D).rotation.z)
				last_rot = a.body.rotation; last_y = hy
		var ok2: bool = (adv >= 33 and clip != "" and pk.anim.get_animation(clip).loop_mode == Animation.LOOP_LINEAR) if pk != null else wig > 0.5
		check(ok2 and (went > 0.5 or k == "fish"), "a wild %s moves %.1f m and %s" % [k, went, ("plays %s (advancing on %d of 35 frames)" % [clip, adv]) if pk != null else ("its code-built body wriggles and bobs (%.2f)" % wig)])
	F.clear()
	print("ANIMCOVERTEST OK (%d failed)" % fails)
	get_tree().quit()
