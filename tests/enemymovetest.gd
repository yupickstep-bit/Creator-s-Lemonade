extends Node
## Enemies and walls (task 43): no monster ends up inside or beyond a wall. Ghosts no longer drift through rock,
## spawns and alphas are moved off walls (Dungeon.free_spot / unstick), summons need sight of their summoner,
## knockback comes in small steps, blinks and burrow rises keep a big body clear, a wide model keeps its drawn body
## out of the rock (Enemy.wall_r), and a gate's rock pad (landscapes.json wall_pad) still lets a common body through a
## 1-tile corridor. Pond monsters (data/aqua.json) cruise under the surface, never still, breach to bite and dive back,
## take half damage while under unless you dive, and a water body set down on land is unchanged. Enemies turn on a
## spring, walk without flicker and step as fast as they move. Run: -- --enemymovetest
var g
var fails := 0
const DT := 0.05

func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok: fails += 1


func frames(n: int) -> void:
	for i in n: await get_tree().process_frame


func mon(body: String) -> Dictionary:
	var L: Array = DB.MONS.filter(func(x): return x.get("body", "") == body and not x.get("boss", false) and not x.get("elder", false))
	if L.is_empty(): L = DB.MONS.filter(func(x): return x.get("body", "") == body)
	return L[0]


func clear_foes() -> void:
	for e in g.enemies.duplicate():
		g.enemies.erase(e); e.queue_free()
	for q in g.eshots.duplicate():
		q.mesh.queue_free(); g.eshots.erase(q)
	for h in g.hazards.duplicate():
		h.mesh.queue_free(); g.hazards.erase(h)


func foe(body: String, x: float, z: float):
	var e = g.spawn(mon(body), x, z)
	e.dormant = false; e.aggro = true; e.cd = 999.0
	return e


## run its thinking for n ticks (synchronously, so the game's own frame doesn't move it in between); true if it
## never overlapped a wall
func drive(e, n: int, r := -1.0) -> bool:
	var ok := true
	for i in n:
		e.cd = 999.0; g.player.inv = 99.0
		g.time += DT; g.mind.tick(DT)   # (its mind goes by the game's clock, and looks for a few ways a frame)
		e.tick(DT, g)
		if g.dun.collide(e.x, e.z, e.cr if r < 0.0 else r): ok = false
	return ok


## the pieces of a built place at body height that stick out of their solid tiles by more than TOL
const HOLLOW := ["gatehouse", "castle_doors", "hall_doors", "house_doors"]   # an arch or a door frame over a way through: its box covers the way (and its doorstep), so the box check can't judge it
const TOL := 0.25   # footings, doors and shutters stand up to 0.2 proud of a wall: a body pressed to it hides that much
## built: only pieces that stand partly on solid tiles (a building, not a free-standing bench or lamp) count
func overhangs(n: Node, where: String, bad: Array, built := false) -> int:
	var c := 0
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var q: Node = mi; var skip := false
		while q != null and q != n:
			if q is Folk or q is PackBeast or (built and q.name in HOLLOW) or str(q.name).begins_with("leaf_hinge"): skip = true; break   # people and town animals walk about; hinged leaves swing
			q = q.get_parent()
		if str(mi.name).begins_with("fur_"): continue   # a whole room's furniture in one mesh: --interiorstest checks it piece by piece
		if skip or not (mi as MeshInstance3D).visible: continue
		var ab: AABB = (mi as MeshInstance3D).global_transform * (mi as MeshInstance3D).get_aabb()
		var cx := ab.get_center().x; var cz := ab.get_center().z
		var gy := Wild.gy(cx, cz) if g.in_wild else 0.0
		if ab.position.y - gy > 1.99 or ab.end.y - gy < 0.35: continue   # over every head (a doorway's lintel at 2 m too), or a step underfoot
		if ab.size.x < 0.3 and ab.size.z < 0.3: continue                 # posts and poles
		var out := false; var on := false; var free_c := Vector2i(-1, -1)
		# the piece less TOL all round; where it is thinner than that, its middle line (a thin timber wall, 0.3 m)
		var lx := ab.position.x + TOL; var hx := ab.end.x - TOL; var lz := ab.position.z + TOL; var hz := ab.end.z - TOL
		var thin_x := lx > hx; var thin_z := lz > hz
		if thin_x: lx = cx; hx = cx
		if thin_z: lz = cz; hz = cz
		if (thin_x or thin_z) and (g.in_wild or g.dun.thin.is_empty()): continue   # as before: too thin to judge where there are no thin walls
		for j in range(floori(lz), floori(hz) + 1):
			for i in range(floori(lx), floori(hx) + 1):
				# a tile is covered when its solid, or when a thin wall stands where the piece's part of the tile is
				var px := (maxf(lx, i) + minf(hx, i + 1.0)) / 2.0; var pz := (maxf(lz, j) + minf(hz, j + 1.0)) / 2.0
				# the middle of the piece's own footprint on this tile (a thin wall fills only part of one)
				var sx := (maxf(i, ab.position.x) + minf(i + 1, ab.end.x)) / 2.0; var sz := (maxf(j, ab.position.z) + minf(j + 1, ab.end.z)) / 2.0
				var cov: bool = g.dun.is_wall(i + 0.5, j + 0.5) or g.dun.is_wall(px, pz) or g.dun.is_wall(sx, sz)
				if not cov and thin_x: cov = g.dun.is_wall(px - TOL, pz) or g.dun.is_wall(px + TOL, pz)   # a board or shelf against a wall
				if not cov and thin_z: cov = g.dun.is_wall(px, pz - TOL) or g.dun.is_wall(px, pz + TOL)
				if not cov:
					if not out: free_c = Vector2i(i, j)
					out = true
				else: on = true
		if built and not on: continue
		c += 1
		if out: bad.append("%s: %s at (%.1f..%.1f, %.1f..%.1f), open tile %s" % [where, mi.name, ab.position.x, ab.end.x, ab.position.z, ab.end.z, free_c])
	return c


## the top of a water monster's model, in metres above the water surface where it swims
func top_over(e) -> float:
	return e.look.global_position.y + e.look._boxes[e.look.id].end.y * e.look.scale.y - Wild.gy(e.x, e.z)


## 9. pond monsters (data/aqua.json, Enemy._aqua): under the surface, breach and dive, never still, half damage
## while under, and on land the same body as before
func pond() -> void:
	clear_foes()
	var p = g.player
	p.inv = 99.0
	# a lake with room to swim, and the nearest shore to the east of it
	var wt := Vector2(-1, -1)
	for d in range(10, 900, 6):
		for a in 24:
			var x: float = p.x + cos(a / 24.0 * TAU) * d; var z: float = p.z + sin(a / 24.0 * TAU) * d
			var ok := true
			for dz in range(-4, 5):
				for dx in range(-4, 5):
					if not g.wild.in_water(x + dx, z + dz): ok = false
			if ok: wt = Vector2(floorf(x) + 0.5, floorf(z) + 0.5); break
		if wt.x >= 0: break
	check(wt.x >= 0, "9. a lake (%.0f, %.0f)" % [wt.x, wt.y])
	if wt.x < 0: return
	var sx := wt.x
	while g.wild.in_water(sx, wt.y): sx += 1.0
	var shore := Vector2(sx + 0.3, wt.y)
	put(shore.x + 6.0, shore.y)   # well back from the water at first
	p.swim = false
	await frames(2)
	var sh = g.myth.aqua_spawn("shark", wt.x, wt.y, 10)
	check(sh.aq_on and sh.sub and top_over(sh) < 0.0, "a Reef Shark starts under the surface (top %.2f m)" % top_over(sh))
	# cruising for 10 s (no attacks): its top stays under the water, it keeps moving
	var under_ok := true; var hi := -9.0; var path := 0.0; var still := 0
	var win := 0.0
	for i in 200:
		sh.aq_t = 99.0 if sh.aq_st == "cruise" else sh.aq_t; p.inv = 99.0
		var x0: float = sh.x; var z0: float = sh.z
		sh.tick(DT, g)
		sh.look._process(DT)
		hi = maxf(hi, top_over(sh))
		if top_over(sh) >= 0.0: under_ok = false
		var st := Vector2(sh.x - x0, sh.z - z0).length()
		path += st; win += st
		if i % 20 == 19:
			if win < 0.05: still += 1
			win = 0.0
	check(under_ok and g.wild.in_water(sh.x, sh.z), "cruising 10 s, its top stays under the water (highest %.2f m)" % hi)
	check(still == 0 and path > 3.0, "and it never sits still (%.1f tiles swum, %d still seconds)" % [path, still])
	# you on the shore: it rises, breaches above the water, bites at the top and dives back
	# the bit of shore nearest the shark
	var best := Vector2(shore.x, shore.y); var bd := 1e9
	for j in range(-6, 7):
		for i2 in range(-6, 7):
			var c := Vector2(floorf(sh.x) + i2 + 0.5, floorf(sh.z) + j + 0.5)
			if g.wild.in_water(c.x, c.y) or g.wild.is_wall(c.x, c.y): continue
			var wet := false   # open water beside it (a 3x3 of water), not a narrow inlet a big body can't swim up
			for o in [Vector2(2, 0), Vector2(-2, 0), Vector2(0, 2), Vector2(0, -2)]:
				var open := true
				for q in [Vector2(-1, -1), Vector2(0, -1), Vector2(1, -1), Vector2(-1, 0), Vector2(0, 0), Vector2(1, 0), Vector2(-1, 1), Vector2(0, 1), Vector2(1, 1)]:
					if not g.wild.in_water(c.x + o.x + q.x, c.y + o.y + q.y): open = false
				if open and g.wild.in_water(c.x + o.x / 2.0, c.y + o.y / 2.0): wet = true
			var dd := c.distance_to(Vector2(sh.x, sh.z))
			if wet and dd < bd: bd = dd; best = c
	put(best.x, best.y)
	sh.aq_t = 0.5
	var bt := float(sh._aqk().breach_t)
	var seen_breach := false; var peak := -9.0; var t_br := -1.0; var back_t := -1.0
	var still2 := 0; win = 0.0; var moves: Array = []
	for i in 300:
		p.inv = 99.0
		var x0: float = sh.x; var z0: float = sh.z
		sh.tick(DT, g)
		sh.look._process(DT)
		win += Vector2(sh.x - x0, sh.z - z0).length()
		if i % 20 == 19:
			moves.append(snappedf(win, 0.01))
			if win < 0.02: still2 += 1
			win = 0.0
		if sh.aq_st == "breach" and t_br < 0.0: t_br = i * DT; seen_breach = true
		if t_br >= 0.0 and back_t < 0.0:
			peak = maxf(peak, top_over(sh))
			if i * DT > t_br + 0.1 and sh.aq_st != "breach" and sh.sub: back_t = i * DT - t_br
	check(seen_breach and peak > 0.2, "with you on the shore it breaches out of the water (top %.2f m over it)" % peak)
	check(back_t > 0.0 and back_t <= bt + 0.5, "and is back under within %.2f s (%.2f s)" % [bt + 0.5, back_t])
	check(still2 == 0, "attacking too, it moves every second (%s)" % [moves])
	check(g.wild.in_water(sh.x, sh.z), "and stays in the water")
	var hp0: float = p.hp; var bit_at := -1.0
	p.inv = 0.0
	for i in 300:
		sh.tick(DT, g)
		if p.hp < hp0: bit_at = i * DT; break
	check(bit_at >= 0.0 and sh.aq_st == "breach", "standing at the water's edge, a breach bites you (after %.1f s)" % bit_at)
	p.inv = 99.0
	# blows while it is under the water do half, unless you dive too
	var ws := {"name": "ability"}
	var lo_sub := 1e9; var lo_up := 1e9; var lo_dive := 1e9
	for k in 8:
		sh.sub = true; sh.hp = 1e6; sh.max_hp = 1e6; sh.flash = 0.0
		g.hit(sh, 10.0, ws); lo_sub = minf(lo_sub, 1e6 - sh.hp)
		sh.sub = false; sh.hp = 1e6
		g.hit(sh, 10.0, ws); lo_up = minf(lo_up, 1e6 - sh.hp)
		sh.sub = true; sh.hp = 1e6; p.swim = true; p.mv.dv = 2.0
		g.hit(sh, 10.0, ws); lo_dive = minf(lo_dive, 1e6 - sh.hp)
		p.swim = false; p.mv.dv = 0.0
	var sk: float = Enemy.aq_data().sub_dmg
	check(is_equal_approx(lo_sub, lo_up * sk) and is_equal_approx(lo_dive, lo_up), "under the water a blow does %.1fx (%.1f of %.1f), %.1f if you dive too" % [sk, lo_sub, lo_up, lo_dive])
	clear_foes()
	# a shooting kind: its head is up only for a moment
	var eel = g.myth.aqua_spawn("eel", wt.x, wt.y, 10)
	var sm := float(eel._aqk().surf_max)
	var surf_t := 0.0; var longest := 0.0; var surfs := 0
	put(shore.x, shore.y)
	for i in 300:
		p.inv = 99.0
		eel.tick(DT, g)
		if eel.aq_st == "surf":
			if surf_t == 0.0: surfs += 1
			surf_t += DT; longest = maxf(longest, surf_t)
		else: surf_t = 0.0
	check(surfs > 0 and longest <= sm + DT + 0.001, "a Storm Eel surfaces to shoot (%d times) for at most %.1f s (%.2f s)" % [surfs, sm, longest])
	clear_foes()
	# the same shark set down on land behaves as before: stands on the ground and walks to you
	put(shore.x + 6.0, shore.y)
	var ls = g.spawn(g.myth.aqua_def("shark"), shore.x + 2.0, shore.y)
	var bot: float = ls.look.global_position.y + ls.look._boxes["shark"].position.y * ls.look.scale.y - Wild.gy(ls.x, ls.z)
	ls.aggro = true; ls.cd = 999.0
	var d0: float = absf(p.x - ls.x)
	drive(ls, 20)
	check(not ls.has_meta("aq") and not ls.aq_on and absf(bot) < 0.08 and absf(p.x - ls.x) < d0 - 0.5, "a shark set down on land lies on the ground (%.2f) and walks as before" % bot)
	clear_foes()


## 10-12. smooth motion (enemy_models.json "motion", "blend"): a spring turn, walk/run without flicker, steps matched to speed
func motion_checks() -> void:
	var p = g.player
	Strikes.D().tune.on = false   # the plain ways of moving (a Knight has a table of its own now: striketest)
	var Mo := Enemy.motion()
	var tmax := float(Mo.get("turn_max", 6.0))
	# 10. turning: never faster than turn_max, it ends up facing you; frozen it holds still; a charge faces its line
	put(12.5, 30.5)
	var kt = foe("knight", 8.5, 8.5)
	kt.yaw = -PI * 0.5
	var y0: float = kt.yaw; var fast := 0.0
	for i in 30:
		drive(kt, 1)
		fast = maxf(fast, absf(wrapf(kt.yaw - y0, -PI, PI)) / DT); y0 = kt.yaw
	var err := absf(wrapf(atan2(p.x - kt.x, p.z - kt.z) - kt.yaw, -PI, PI))
	check(fast <= tmax + 1e-3 and err < 0.2, "it turns at most %.1f rad/s (fastest %.2f) and comes round to face you (off by %.2f)" % [tmax, fast, err])
	kt.frzT = 1.0; kt.yaw = 2.0; kt.yaw_v = 3.0
	drive(kt, 5)
	check(is_equal_approx(kt.yaw, 2.0), "frozen, it doesn't turn at all (%.3f)" % kt.yaw)
	kt.frzT = 0.0; kt.stk.erase("freeze")
	kt.x = 8.5; kt.z = 8.5; kt.yaw = atan2(p.x - kt.x, p.z - kt.z)
	put(30.5, 8.5)
	kt.yaw = PI * 0.5; kt.yaw_v = 0.0
	for i in 12:
		kt.chargeT = 0.5; kt.cdx = 0.0; kt.cdz = 1.0; kt.chit = true
		drive(kt, 1)
	var cerr := absf(wrapf(kt.yaw - 0.0, -PI, PI))
	check(cerr < 0.25, "charging, it faces along its charge, not at you (off by %.2f)" % cerr)
	clear_foes()
	# 11. a stop-start step (moved on one frame, still the next) doesn't flip the clip every frame
	var fl = foe("goblin", 8.5, 20.5)
	var last: String = fl.look.cur; var flips := 0
	for i in 40:
		fl.moved = i % 2 == 0; fl.vel = 1.5 if fl.moved else 0.0; fl.kb = Vector2.ZERO
		fl.look._process(DT)
		if fl.look.cur != last: flips += 1; last = fl.look.cur
	var walked: bool = fl.look.cur in ["walk", "run"]
	fl.moved = false; fl.vel = 0.0
	for i in 12: fl.look._process(DT)
	check(flips <= 1 and walked and fl.look.cur == "idle", "stepping on every other frame it keeps walking (%d changes in 40 frames), and stands once it stops (%s)" % [flips, fl.look.cur])
	# a knocked-back body slides; it doesn't walk
	fl.moved = false; fl.vel = 0.0; fl.kb = Vector2(-6, 0)
	for i in 4: fl.look._process(DT)
	check(fl.look.cur == "idle", "carried back by a blow, it doesn't walk (%s)" % fl.look.cur)
	clear_foes()
	# 12. walk and run clips play as fast as the body moves: a slowed foe steps slower
	put(12.5, 32.5)
	var sk = foe("knight", 8.5, 6.5)
	for i in 30:
		drive(sk, 1); sk.look._process(DT)
	var k1: float = sk.look.anim.speed_scale / maxf(0.001, EnemyLook.time_k)
	var c1: String = sk.look.cur
	var f1: float = k1 * float(sk.look.C.get(c1 + "_v", 2.0))   # the ground its feet cover a second (it jogs at full pace: the run clip, slowed)
	var v1: float = sk.vel
	sk.slow = 99.0
	for i in 30:
		drive(sk, 1); sk.look._process(DT)
	var k2: float = sk.look.anim.speed_scale / maxf(0.001, EnemyLook.time_k)
	var f2: float = k2 * float(sk.look.C.get(sk.look.cur + "_v", 2.0))
	check(c1 in ["walk", "run"] and sk.look.cur in ["walk", "run"] and f2 < f1 * 0.7 and absf(f1 - v1) < 0.15 and absf(f2 - sk.vel) < 0.15,
		"its steps follow its speed (%s x%.2f = %.2f m/s at %.2f, slowed %s x%.2f = %.2f m/s at %.2f)" % [c1, k1, f1, v1, sk.look.cur, k2, f2, sk.vel])
	clear_foes()
	Strikes.D().tune.on = true


func put(x: float, z: float) -> void:
	g.player.x = x; g.player.z = z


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
	# a test floor: one big room, a 1-tile wall down its middle (x 15, z 4..19), and a 1-tile corridor along z 26
	# (walls on rows 25 and 27 from x 16 to 29)
	var pil: Array = []
	for j in range(4, 20): pil.append(Vector2i(15, j))
	for i in range(16, 30):
		pil.append(Vector2i(i, 25)); pil.append(Vector2i(i, 27))
	g.dun.custom(g.dun.N, Rect2i(4, 4, 30, 30), pil, Vector2i(6, 30))
	Enemy.set_walls(false)
	check(Enemy.wall_cap == float(EnemyLook.data().wall_fit.cap_grid) and Enemy.wall_pad == 0.0, "underground: the grid's wall cap, no pad")
	# 1. a ghost on one side of a wall, you on the other: it presses against the rock but never goes in or through
	put(17.5, 10.5)
	var gh = foe("ghost", 13.0, 10.5)
	var gok := drive(gh, 300, gh.wall_r())
	check(gok and gh.x < 15.0, "a ghost driven at a wall for 15 s never enters it and stays on its side (x %.2f)" % gh.x)
	clear_foes()
	# 2. spawned inside a wall / against one: it ends on open ground; an alpha that grows is pushed back out
	put(10.5, 30.5)
	var w1 = foe("orc", 15.5, 10.5)
	check(not g.dun.collide(w1.x, w1.z, w1.wall_r()), "set down inside a wall, a monster moves to open ground (%.2f, %.2f)" % [w1.x, w1.z])
	var w2 = foe("orc", 14.75, 10.5)
	check(not g.dun.collide(w2.x, w2.z, w2.wall_r()) and w2.x < 15.0, "set down against a wall, it steps clear on its own side (x %.2f)" % w2.x)
	var gr = foe("spider", 14.6, 12.5)
	gr.x = 15.0 - gr.wall_r() - 0.01
	gr.aggro = false
	g.myth.alpha(gr, true)
	var grew: bool = g.dun.collide(gr.x, gr.z, gr.wall_r())
	drive(gr, 12)
	check(gr.has_meta("alpha") and not g.dun.collide(gr.x, gr.z, gr.wall_r()), "an alpha that grew into the wall (%s) is eased back out within 0.6 s" % grew)
	clear_foes()
	# 3. summons beside a wall: every one can see its summoner (none appear on the far side of the rock)
	var seen := true; var made := 0
	for k in 6:
		var su = foe("orc", 14.4, 8.5 + k * 1.5)
		var n0: int = g.enemies.size()
		g.summon(su, "skull", 6)
		for i in range(n0, g.enemies.size()):
			var s = g.enemies[i]
			made += 1
			if not g.dun.los(su.x, su.z, s.x, s.z) or s.x > 15.0: seen = false
		clear_foes()
	check(seen and made > 0, "summoned beside a wall, all %d minions stand on the summoner's side, in its sight" % made)
	# 4. a specialization's knockback towards a wall stops at the wall
	put(11.5, 10.5)
	var t4 = foe("goblin", 13.5, 10.5)
	t4.hp = 1e6; t4.max_hp = 1e6
	g.spec.shit(t4, 0.001, {"kb": 4.0})
	var ok4 := true; var mx4 := 0.0
	for i in 20:
		ok4 = drive(t4, 1) and ok4; mx4 = maxf(mx4, t4.x)
	check(ok4 and mx4 < 15.0 and mx4 > 14.0, "a knockback of 4 into a wall carries it up to the wall, never into or through it (furthest x %.2f)" % mx4)
	clear_foes()
	# 5. stacked pushes (riposte, heavy blow, crit, spec) at once next to a 1-tile wall: no tunnelling
	var t5 = foe("goblin", 14.2, 12.5)
	t5.hp = 1e6; t5.max_hp = 1e6
	put(11.5, 12.5)
	for f in [1.4, 1.1, 0.35, 4.0]: g.feel.push(t5, Vector2(1, 0), f)
	var ok5 := drive(t5, 30)
	check(ok5 and t5.x < 15.0, "four pushes stacked at once (%.1f tiles in all) don't carry it through the wall (x %.2f)" % [6.85, t5.x])
	clear_foes()
	# 6. a big body blinking about you never lands in a wall
	put(16.5, 8.5)
	var bl = foe("lich", 20.5, 12.5)
	bl.cr = 0.83; bl.cr0 = 0.83
	var ok6 := true; var jumps := 0
	for i in 60:
		if bl._blink(g, 3.0, 6.0): jumps += 1
		if g.dun.collide(bl.x, bl.z, 0.83): ok6 = false
	check(ok6 and jumps > 10, "a blinking body of radius 0.83 never lands in rock (%d blinks)" % jumps)
	clear_foes()
	# 7. a worm comes up where you stand, against a wall: it rises beside the wall, not in it
	put(14.7, 14.5)
	var wm = foe("worm", 12.0, 14.5)
	wm.sk_on = 0   # the old digging, of one without a table of attacks (the other's: --strikekindstest)
	wm.wst = "rise"; wm.wT = 0.0001; wm.ex = 14.7; wm.ez = 14.5; wm.under = true
	drive(wm, 1)
	check(wm.wst == "up" and not g.dun.collide(wm.x, wm.z, wm.wall_r()) and wm.x < 15.0, "a burrowing worm rises clear of the wall beside you (x %.2f, r %.2f)" % [wm.x, wm.wall_r()])
	clear_foes()
	# the wall radius: a model's footprint, never smaller than its hitbox, never past the cap
	var wr_ok := true; var wr_s := ""
	for b in ["goblin", "orc", "rat", "spider", "knight", "golem", "worm", "ghost"]:
		var e = foe(b, 10.5, 30.5)
		if e.wall_r() < e.cr - 1e-4 or (e.cr < Enemy.wall_cap and e.wall_r() > Enemy.wall_cap + 1e-4): wr_ok = false
		wr_s += "%s %.2f/%.2f " % [b, e.cr, e.wall_r()]
		clear_foes()
	check(wr_ok, "wall radius >= hitbox and <= the cap (%s)" % wr_s)
	# 8. a gate's rock pad: a common body still gets through a 1-wide corridor
	var WP: Dictionary = GateScape.data().get("wall_pad", {})
	Enemy.set_walls(false, float(WP.get("cave", 0.15)))
	check(Enemy.wall_pad > 0.0, "a cave gate pads its rock (%.2f)" % Enemy.wall_pad)
	var thru := true; var lst := ""
	for b in ["goblin", "kobold", "rat", "skull", "spider"]:
		put(33.0, 26.5)
		var c = foe(b, 16.6, 26.5)
		if b == "goblin": c.gear = "sword"   # (an archer goblin now stops at its range: task 44)
		var okc := drive(c, 200, c.wall_r())
		if not okc or c.x < 33.0 - c.near - float(c.sk_row.get("stand", 1.6)) - 1.5: thru = false   # as near as it likes to stand
		lst += "%s %.2f->x %.1f " % [b, c.wall_r(), c.x]
		clear_foes()
	check(thru, "with the pad, common bodies cross a 1-tile corridor without touching the rock (%s)" % lst)
	# ... and turn a corner in one, and find its mouth from a room at an angle (bodies that head straight for you:
	# a kobold's flanking line or a skull's orbit aims beside you, a slime's hops follow the game clock, which
	# drive() doesn't run, and an orc is boss-sized, too big for any 1-tile corridor, as before). An L floor: a room (x 4..14), a
	# corridor out of it along row 10 (x 15..24) that turns down column 24 (z 10..29)
	var lw: Array = []
	for j in range(4, 34):
		for i in range(15, 34):
			if (j == 10 and i <= 24) or (i == 24 and j >= 10 and j <= 29): continue
			lw.append(Vector2i(i, j))
	g.dun.custom(g.dun.N, Rect2i(4, 4, 30, 30), lw, Vector2i(6, 30))
	var turn := true; var tl := ""
	for b in ["goblin", "spider", "rat", "imp", "knight", "ghost"]:
		put(24.5, 17.3)   # down the far leg: it heads along row 10 and must turn at the corner (without a path to
		var c = foe(b, 16.5, 10.5)   # follow, a body creeps along a wall slowly when you are nearly straight across it)
		if b == "goblin": c.gear = "sword"
		g.tactics.on = b != "imp"   # (an imp now holds its range when it sees you, task 44: its walking is what's checked)
		var okc := drive(c, 600, c.wall_r())
		if not okc or c.z < 12.0: turn = false   # round the corner and down the far leg
		tl += "%s %.2f->(%.2f, %.2f) " % [b, c.wall_r(), c.x, c.z]
		clear_foes()
	check(turn, "with the pad, common bodies turn the corner of an L corridor (%s)" % tl)
	var into := true; var il := ""
	for b in ["goblin", "spider", "rat", "imp", "knight", "ghost"]:
		for st in [Vector2(10.3, 7.2), Vector2(11.6, 13.8), Vector2(13.4, 6.4)]:   # off the mouth's line, above and below
			put(22.5, 10.5)
			var c = foe(b, st.x, st.y)
			if b == "goblin": c.gear = "sword"   # (an archer goblin now stops at its range: task 44, scripts/tactics.gd)
			g.tactics.on = b != "imp"   # (an imp now holds its range: task 44)
			var okc := drive(c, 600, c.wall_r())
			if not okc or c.x < 16.5: into = false   # in through the mouth, well into the corridor
			il += "%s (%.1f,%.1f)->(%.2f, %.2f) " % [b, st.x, st.y, c.x, c.z]
			clear_foes()
	g.tactics.on = true
	check(into, "with the pad, common bodies find a corridor's mouth from a room at an angle (%s)" % il)
	g.dun.custom(g.dun.N, Rect2i(4, 4, 30, 30), pil, Vector2i(6, 30))
	Enemy.set_walls(false)
	clear_foes()
	await motion_checks()
	# 13. towns: every building drawn at body height stands on solid tiles (no monster walks through a wall,
	# a counter or the well), for Aldmoor, roadside towns, every kingdom's market row and the kingdoms themselves
	var bad: Array = []; var nb := 0
	g.enter_town(false)
	await frames(4)
	var na := overhangs(g.town, "Aldmoor", bad, true)
	nb += na
	print("  Aldmoor: %d building pieces checked" % na)
	g.enter_wild()
	await frames(4)
	for i in mini(6, Realms.towns.size()):
		var T: Dictionary = Realms.towns[i]
		if not g.roads.built.has(T.id): g.roads.build_town(T)
		nb += overhangs(g.roads.built[T.id], "town " + str(T.name), bad)
		g.roads.unbuild(T.id)
	for id in Realms.K:
		if Realms.K[id].get("home", false): continue
		if not g.roads.built.has("m:" + id): g.roads.build_market(id)
		nb += overhangs(g.roads.built["m:" + id], "market " + str(id), bad)
		g.roads.unbuild("m:" + id)
		if not g.realm_world.built.has(id): g.realm_world.build(id)
		nb += overhangs(g.realm_world.built[id], "kingdom " + str(id), bad)
	for b in bad.slice(0, 30): print("  ", b)
	check(bad.is_empty() and nb > 100, "every Aldmoor building, town house, shop stall, well and kingdom building stands on its solid tiles (%d pieces, %d overhang)" % [nb, bad.size()])
	await pond()
	print("ENEMYMOVETEST ", "OK" if fails == 0 else "FAILED", " (%d failed)" % fails)
	get_tree().quit()
