extends Node
## smart, fair monster fighting (scripts/tactics.gd, data/tactics.json): reading your swing (and the blows that
## can't be read), sidestepping shots, spreading round you with attack tokens, shooters holding their range,
## falling back when hurt and coming back, the off switch, and nothing saved. Run: -- --tacticstest
var g
var fails := 0

func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok: fails += 1


func frames(n: int) -> void:
	for i in n: await get_tree().process_frame


## that much of the game's own time (on a busy machine a frame counts for less than it took)
func wait(s: float) -> void:
	var t: float = g.time + s
	var end := Time.get_ticks_msec() + int(s * 30000.0)
	while g.time < t and Time.get_ticks_msec() < end: await get_tree().process_frame


## one that fights the old way, without a table of attacks (data/foes)
func plain(e):
	g.strikes._ask_t = 1e9; e.sk_on = 0; e.sk_row = {}
	return e


func mon(body: String) -> Dictionary:
	var L: Array = DB.MONS.filter(func(x): return x.get("body", "") == body and not x.get("boss", false) and not x.get("elder", false))
	if L.is_empty(): L = DB.MONS.filter(func(x): return x.get("body", "") == body)
	return L[0]


## a calm monster of this body near you on open ground: it won't attack (cd), and lives through anything
func foe(body: String, dist: float, ang := 0.0, gear := ""):
	var p = g.player
	var at := Vector2(p.x + cos(ang) * dist, p.z + sin(ang) * dist)
	for k in 16:
		var a := ang + k * TAU / 16.0
		var c := Vector2(p.x + cos(a) * dist, p.z + sin(a) * dist)
		if not g.dun.collide(c.x, c.y, 0.6) and g.dun.los(p.x, p.z, c.x, c.y): at = c; break
	var e = g.spawn(mon(body), at.x, at.y)
	e.dormant = false; e.aggro = true; e.cd = 99.0
	e.hp = 99999.0; e.max_hp = e.hp
	if gear != "": e.gear = gear
	return e


func clear_foes() -> void:
	for e in g.enemies.duplicate():
		g.enemies.erase(e); e.queue_free()
	for q in g.eshots + g.pshots:
		q.mesh.queue_free()
	g.eshots.clear(); g.pshots.clear()
	for h in g.hazards.duplicate():
		h.mesh.queue_free(); g.hazards.erase(h)


## open ground round you: the middle of the floor, walls and doors cleared for 10 tiles (the test's own arena)
func arena() -> void:
	var p = g.player
	var D = g.dun
	var c := int(D.N / 2)
	for j in range(c - 10, c + 11):
		for i in range(c - 10, c + 11):
			if Vector2(i - c, j - c).length() <= 10.0:
				D.map[j * D.N + i] = 0
				D.door_at.erase(j * D.N + i)
	p.x = c + 0.5; p.z = c + 0.5


func put(e, dist: float, ang: float) -> void:
	var p = g.player
	e.x = p.x + cos(ang) * dist; e.z = p.z + sin(ang) * dist
	e.kb = Vector2.ZERO; e.dodge_t = 0.0


## you face it, and it faces you
func face(e) -> void:
	var p = g.player
	p.yaw = atan2(-(e.x - p.x), -(e.z - p.z)); p.pitch = 0.0
	p.rotation = Vector3(0.0, p.yaw, 0.0)
	e.yaw = atan2(p.x - e.x, p.z - e.z)


## you face along +x
func face_x() -> void:
	var p = g.player
	p.yaw = atan2(-1.0, 0.0); p.pitch = 0.0; p.rotation = Vector3(0.0, p.yaw, 0.0)


func calm() -> void:
	g.feel.counter_t = 0.0; g.feel.clean_t = 0.0; g.feel.stop_t = 0.0; g.feel.slow_t = 0.0
	g.player.hp = g.player.max_hp; g.player.inv = 0.0


## swing your fists at e (set up to be read: aware, facing you, no cooldown). True if the blow landed
func swing(e, w: Dictionary, ready := true) -> bool:
	calm()
	face(e)
	if ready: e.aware_t = 1.0; e.tac_cd = 0.0
	var h0: float = e.hp
	g.player_fire(w)
	return e.hp < h0


func dist(e) -> float:
	return Vector2(e.x - g.player.x, e.z - g.player.z).length()


func _ready() -> void:
	g = get_parent()
	await get_tree().process_frame
	var T: Tactics = g.tactics
	# 1. data
	var Dd: Dictionary = Tactics.D()
	var B: Dictionary = Dd.get("bodies", {})
	check(Dd.get("on", false) == true and B.size() > 10 and T != null, "the numbers load from data/tactics.json and the layer is wired in")
	var no_row: Array = []
	for b in DB.AI:
		if not B.has(b): no_row.append(b)
	check(no_row.is_empty(), "every body in DB.AI has a row (empty rows take no part) %s" % [no_row])
	var hi: Array = []
	for k in B:
		if not B[k] is Dictionary: continue
		for c in ["melee", "shot"]:
			if float(B[k].get(c, 0.0)) > 0.5: hi.append(k)
	check(hi.is_empty() and Tactics.num("cap", 1.0) <= 0.35, "no dodge chance over 0.5 in a row, and every chance is capped at %.2f" % Tactics.num("cap"))
	check(Settings.DEFAULTS.get("smartFoes", false) == true and Settings.CHECKS.any(func(c): return c[0] == "smartFoes"), "'Smart foes' is a setting, on by default")
	Saves.delete_slot(5)
	g.new_game(5)
	await frames(2)
	var keys0: Array = (g.prog as Dictionary).keys()
	var p = g.player
	g.leave_town(3)
	await frames(3)
	clear_foes()
	arena()
	await frames(1)
	var w: Dictionary = p.weapons[0].duplicate()   # bare fists
	T.force = 1.0
	# a body with no row (a chase fallback) is never slotted or dodging
	var odd = foe("goblin", 1.2)
	odd.m = odd.m.duplicate(); odd.m.body = "nonesuch"
	check(T.row(odd).is_empty() and not T.evade_melee(odd, 0.0) and T.chance(odd, "melee") == 0.0, "a body with no row takes no part, even with the chances forced")
	clear_foes()

	# 2. reading your swing
	var gob = foe("goblin", 1.2, 0.0, "sword")
	await frames(1)
	put(gob, 1.2, 0.0)
	var d0 := dist(gob)
	var nf: int = g.fx.size()
	var landed := swing(gob, w)
	check(not landed and gob.tac_cd > 0.0 and gob.dodge_t > 0.0, "a goblin facing you reads the swing and steps out of it (cooldown %.1f s)" % gob.tac_cd)
	check(g.fx.slice(nf).any(func(f): return f.kind == "num" and f.node.text == "DODGE"), "and 'DODGE' shows over it")
	await wait(0.25)
	check(dist(gob) > d0 + 0.4, "it has stepped away (%.1f -> %.1f)" % [d0, dist(gob)])
	put(gob, 1.2, 0.0)
	check(swing(gob, w, false), "the next blow lands: the try costs it a wait")
	put(gob, 1.2, 0.0); calm(); face(gob)
	gob.yaw += PI
	gob.aware_t = 1.0; gob.tac_cd = 0.0
	var h1: float = gob.hp
	g.player_fire(w)
	check(gob.hp < h1, "a blow from behind always lands")
	put(gob, 1.2, 0.0); gob.tell = 0.6; gob.tell_k = "dagger"
	check(swing(gob, w), "a blow while it winds up an attack always lands")
	gob.tell = 0.0; gob.tell_k = ""
	put(gob, 1.2, 0.0); calm(); face(gob); gob.tac_cd = 0.0
	gob.aware_t = 0.0
	h1 = gob.hp
	g.player_fire(w)
	check(gob.hp < h1, "a blow in its first moments (aware_t 0) always lands")
	put(gob, 1.2, 0.0); calm(); face(gob); gob.aware_t = 1.0; gob.tac_cd = 0.0
	g.feel.clean_t = 0.15
	h1 = gob.hp
	g.player_fire(w)
	check(gob.hp < h1, "a clean strike always lands")
	put(gob, 1.2, 0.0)
	var hw: Dictionary = w.duplicate(); hw.heavy = true
	check(swing(gob, hw), "a heavy blow always lands")
	# a riposte against two goblins in the arc: both hit (the first doesn't use up the 'sure' for the second)
	var gob2 = foe("goblin", 1.2, 0.0, "sword")
	await frames(1)
	put(gob, 1.1, 0.25); put(gob2, 1.1, -0.25)
	calm()
	p.yaw = atan2(-1.0, 0.0); p.rotation = Vector3(0.0, p.yaw, 0.0)   # facing +x
	for e in [gob, gob2]:
		e.yaw = atan2(p.x - e.x, p.z - e.z); e.aware_t = 1.0; e.tac_cd = 0.0; e.tell = 0.0
	g.feel.counter_t = 1.0
	var ha: float = gob.hp; var hb: float = gob2.hp
	g.player_fire(w)
	check(gob.hp < ha and gob2.hp < hb, "a riposte lands on both goblins in the arc")
	clear_foes()
	await frames(1)
	for b in ["slime"]:
		var s = foe(b, 1.2)
		await frames(1); put(s, 1.2, 0.0)
		check(swing(s, w), "a %s (empty row) never dodges" % b)
		clear_foes()
	var bm: Array = DB.MONS.filter(func(x): return x.get("boss", false))
	if not bm.is_empty():
		var bs = g.spawn(bm[0], p.x + 1.4, p.z)
		bs.dormant = false; bs.aggro = true; bs.cd = 99.0; bs.hp = 99999.0; bs.max_hp = bs.hp
		await frames(1); put(bs, 1.2, 0.0)
		check(swing(bs, w), "a boss never dodges")
		clear_foes()
	var sh = foe("spider", 1.2)
	sh.set_meta("aq", "shark")
	await frames(1); put(sh, 1.2, 0.0)
	check(swing(sh, w) and T.skip(sh), "a pond shark on a spider's body is left alone (no spider dodges)")
	clear_foes()
	await frames(1)

	# 3. sidestepping shots
	var tg = foe("goblin", 5.0, 0.0, "sword")
	tg.spd = 0.0
	await frames(1)
	put(tg, 5.0, 0.0); calm(); face(tg); tg.aware_t = 1.0; tg.tac_scd = 0.0
	var th: float = tg.hp
	g._shot(w, 0.0, 11.0, 1, 1.4, 0.12, 5.0)
	T._shots()
	check(tg.tac_scd > 0.0 and tg.dodge_t > 0.0, "a goblin sees a bolt coming from 5 tiles and sidesteps")
	await wait(0.8)
	check(tg.hp == th, "and the bolt goes past (hp %.0f -> %.0f)" % [th, tg.hp])
	clear_foes(); await frames(1)
	tg = foe("goblin", 1.5, 0.0, "sword"); tg.spd = 0.0
	await frames(1)
	put(tg, 1.5, 0.0); calm(); face(tg); tg.aware_t = 1.0; tg.tac_scd = 0.0
	g._shot(w, 0.0, 11.0, 1, 1.4, 0.12, 5.0)
	T._shots()
	check(tg.tac_scd <= 0.0 and tg.dodge_t <= 0.0, "a point-blank shot (under react_min) isn't even tried")
	clear_foes(); await frames(1)
	tg = foe("goblin", 5.0, 0.0, "sword"); tg.spd = 0.0
	await frames(1)
	put(tg, 5.0, 0.0); calm(); face(tg); tg.aware_t = 1.0; tg.tac_scd = 0.0
	g._shot(w, 0.0, 11.0, 1, 1.4, 0.12, 5.0, {"homing": true})
	g._shot(w, 0.0, 16.0, 99, 1.0, 0.16, 5.0)
	T._shots()
	check(tg.tac_scd <= 0.0 and tg.dodge_t <= 0.0, "homing shots and spears (pierce all) are never dodged")
	clear_foes(); await frames(1)

	# 4. surrounding, tokens, and the moves that live inside each style
	var orcs: Array = []
	for i in 4:
		var o = foe("knight", 4.0, 0.0)
		orcs.append(o)
	await frames(1)
	for i in 4: put(orcs[i], 4.0, (i - 1.5) * 0.2)
	T._slot_t = 0.0
	await frames(2)
	var sa: Array = orcs.map(func(o): return o.slot_a)
	var lo := INF; var hi2 := -INF
	for a in sa: lo = minf(lo, a); hi2 = maxf(hi2, a)
	check(rad_to_deg(hi2 - lo) > 180.0, "4 knights on one side are given places spread round you (%.0f deg)" % rad_to_deg(hi2 - lo))
	var held: int = orcs.filter(func(o): return o.no_token).size()
	check(4 - held <= int(Tactics.num("slots.tokens", 2)) and held >= 2, "only %d of them may press in (%d wait their turn)" % [4 - held, held])
	var spread := func() -> float:
		var mid: float = atan2(orcs[0].z - p.z, orcs[0].x - p.x)
		var L: Array = orcs.map(func(o): return wrapf(atan2(o.z - p.z, o.x - p.x) - mid, -PI, PI))
		return rad_to_deg(L.max() - L.min())
	var ts: float = g.time   # (they circle, stand and step as they please: 3 s for most, 6 for the slowest of 24 tries)
	while g.time < ts + 8.0 and spread.call() < 125.0: await wait(0.25)
	check(spread.call() > 120.0, "and after %.1f s they stand round you (%.0f deg apart, were ~35)" % [g.time - ts, spread.call()])
	var waiter = orcs.filter(func(o): return o.no_token)
	if not waiter.is_empty():
		var wt = waiter[0]
		T._slot_t = 99.0
		for o in orcs:
			if o != wt: o.x += 30.0   # out of the way
		put(wt, 0.55, 0.0); calm()
		var php: float = p.hp
		await frames(3)
		check(p.hp >= php, "a knight waiting its turn doesn't hurt you by touch")
		T._slot_t = 0.0
	clear_foes(); await frames(1)
	var bat = plain(foe("bat", 3.0))
	await frames(2)
	bat.back = 0.5
	await frames(5)
	check(bat.back < 0.5, "a bat in a pack still swoops back after a pass (its own move kept)")
	clear_foes(); await frames(1)
	var cu = plain(foe("cultist", 1.5))
	await frames(1)
	put(cu, 1.5, 0.0); cu.t_move = 0.5
	var cx: float = cu.x; var cz: float = cu.z
	await frames(3)
	check(Vector2(cu.x - cx, cu.z - cz).length() > 1.5, "a cultist still blinks away when you get close")
	clear_foes(); await frames(1)

	# 5. holding range
	cu = foe("cultist", 2.0)
	var in_wall := false
	var tk0: float = g.time
	while g.time < tk0 + 3.0:   # (the game's own time: on a busy machine a second of it takes longer)
		await get_tree().process_frame
		if g.dun.collide(cu.x, cu.z, cu.cr * 0.8): in_wall = true
	var cr: Array = T.row(cu).get("range", [4.0, 8.0])
	check(dist(cu) > float(cr[0]) - 1.0 and dist(cu) < float(cr[1]) + 1.0, "a cultist ends up at its range (%.1f, wants %s)" % [dist(cu), cr])
	check(not in_wall, "and never stands in a wall while it keeps away")
	clear_foes(); await frames(1)
	var ar = foe("goblin", 2.0, 0.0, "archer")
	await wait(3.0)
	check(dist(ar) > 3.5 and dist(ar) < 9.0, "an archer goblin backs off to shoot (%.1f tiles)" % dist(ar))
	clear_foes(); await frames(1)
	var sg = foe("goblin", 6.0, 0.0, "sword")
	await wait(2.5)
	check(dist(sg) < 3.0, "a sword goblin closes in (%.1f tiles)" % dist(sg))
	clear_foes(); await frames(1)

	# 6. falling back when hurt, then coming back
	# hurt right next to you, as in a real melee (1.2 tiles): it must still get away, not stop at once
	var rg = foe("goblin", 1.2, 0.0, "sword")
	await frames(1); put(rg, 1.2, 0.0)
	rg.hp = rg.max_hp * 0.2
	var rh: float = rg.hp
	await frames(3)
	check(rg.retreated and rg.retreat_t > 0.0 and rg.cover != Vector2.INF, "a goblin hurt to 20%% hp right beside you falls back (to %s)" % [rg.cover])
	rg.cd = 0.0
	await wait(0.5)
	check(rg.retreat_t > 0.0 and rg.cd == 0.0, "half a second later it is still falling back, and hasn't attacked (%.1f s left)" % rg.retreat_t)
	var far := dist(rg)
	var t0 := Time.get_ticks_msec()
	while rg.retreat_t > 0.0 and Time.get_ticks_msec() - t0 < 30000:
		await get_tree().process_frame
		far = maxf(far, dist(rg))
	check(far > 1.2 + 2.0, "it really got away from you (%.1f tiles at most)" % far)
	check(rg.retreat_t <= 0.0 and rg.cover == Vector2.INF and rg.retreated, "it gives up the fall-back after a while, once a life")
	rg.cd = 99.0
	await wait(2.0)
	check(dist(rg) < far - 1.0, "and comes back for you (furthest %.1f -> %.1f)" % [far, dist(rg)])
	check(rg.hp <= rh, "it never heals while away")
	clear_foes(); await frames(1)
	var gb = foe("goblin", 3.5, 0.0, "sword")
	gb.set_meta("gbreak", "x"); gb.hp = gb.max_hp * 0.2
	await frames(3)
	check(gb.retreat_t <= 0.0, "a gate-break monster never falls back")
	clear_foes(); await frames(1)

	# 6b. pack alert: a foe that spots you wakes the others within pack_alert_r in its sight, with no chains
	var AR := Tactics.num("pack_alert_r", 6.0)
	var caller = foe("goblin", 2.0, 0.0, "sword")
	var nearb = foe("goblin", 2.0, 0.0, "sword")
	var farb = foe("goblin", 2.0, 0.0, "sword")
	var walled = foe("goblin", 2.0, 0.0, "sword")
	var chain = foe("goblin", 2.0, 0.0, "sword")
	var Dn = g.dun
	var c0 := Vector2(p.x, p.z - 5.0)                  # all inside the test's open arena
	caller.x = c0.x; caller.z = c0.y
	nearb.x = c0.x + AR - 1.0; nearb.z = c0.y          # in reach, in sight
	farb.x = c0.x; farb.z = c0.y + AR + 1.0            # a tile too far, in sight
	walled.x = c0.x - 3.0; walled.z = c0.y             # in reach, but a wall between
	chain.x = nearb.x; chain.z = c0.y + 4.0            # near the one it woke, too far from the caller
	var wc: int = int(floor(c0.x - 1.5)) + int(floor(c0.y)) * Dn.N
	var wold: int = Dn.map[wc]
	Dn.map[wc] = 1
	for e in [caller, nearb, farb, walled, chain]: e.aggro = false; e.tac_al = false; e.dormant = false
	caller.aggro = true
	T._alert()
	check(nearb.aggro and not farb.aggro, "a foe that spots you wakes one %.0f tiles off, not one %.0f off" % [AR - 1.0, AR + 1.0])
	check(not walled.aggro, "not one behind a wall")
	check(not chain.aggro, "and the one it woke doesn't wake more (no chains)")
	Dn.map[wc] = wold
	clear_foes(); await frames(1)

	# 7. your side: pets, roads allies (wagon guards, soldiers, the companion), the princes' soldiers
	face_x()
	var idle = foe("goblin", 1.5, 0.0, "sword")
	var wind = foe("goblin", 4.0, PI * 0.5, "sword")
	await frames(1)
	put(idle, 1.5, 0.0); put(wind, 4.0, PI * 0.5)
	for e in [idle, wind]: e.cd = 99.0; e.spd = 0.0
	wind.tell = 0.8; wind.tell_k = "dagger"
	g.prog.pet = {"kind": "wisp", "lvl": 1}
	g.pets.tick(0.016)
	g.pets.px = p.x; g.pets.pz = p.z
	var pick = T.pick_target(p.x, p.z, Pets.PETS.wisp.rng, true, func(e): return e.ai != "spawner")
	check(pick == wind, "a pet goes for the foe winding up a blow at you, not the nearer idle one")
	var hi_ = idle.hp; var hw_ = wind.hp
	seed(5); g.pets.cd = 0.0; g.pets.px = p.x; g.pets.pz = p.z
	g.pets.tick(0.0)
	var on_dmg: float = hw_ - wind.hp
	check(wind.hp < hw_ and idle.hp == hi_, "and zaps it")
	T.on = false
	wind.hp = hw_
	seed(5); g.pets.cd = 0.0; g.pets.px = p.x; g.pets.pz = p.z
	g.pets.tick(0.0)
	var off_dmg: float = hi_ - idle.hp
	T.on = true
	check(absf(on_dmg - off_dmg) < 0.01 and off_dmg > 0.0, "the zap does the same damage as before (%.1f / %.1f; off, it takes the nearest)" % [on_dmg, off_dmg])
	wind.tell = 0.0; wind.tell_k = ""
	# spots: out of your aim and out of danger marks
	face_x()
	var front := Vector2(p.x + 1.5, p.z)
	var s1: Vector2 = T.ally_spot(front)
	check(T.in_aim(front) and not T.in_aim(s1) and s1.distance_to(Vector2(p.x, p.z)) > 1.0, "a spot right in front of you is moved out of your swing (%s)" % [s1 - Vector2(p.x, p.z)])
	g.hz({"x": p.x - 2.0, "z": p.z + 1.0, "R": 1.4, "t": 5.0})
	var s2: Vector2 = T.ally_spot(Vector2(p.x - 2.0, p.z + 1.2))
	check(not T.in_hazard(s2) and not T.in_aim(s2), "a spot inside a danger mark is moved out of it")
	g.prog.pet = {"kind": "wisp", "lvl": 1}
	g.pets.px = INF
	g.pets.tick(0.016)
	var pt_ok := true
	for i in 60:
		await get_tree().process_frame
		if T.in_hazard(Vector2(g.pets.px, g.pets.pz), 0.0) or T.in_aim(Vector2(g.pets.px, g.pets.pz)): pt_ok = false
	check(pt_ok, "the pet keeps out of your swing and off the mark")
	g.prog.erase("pet"); g.pets.tick(0.016)
	# the companion's goal: behind you, off the mark
	var cg := Vector2(p.x + sin(p.yaw) * 1.5, p.z + cos(p.yaw) * 1.5)
	g.hz({"x": cg.x, "z": cg.y, "R": 1.0, "t": 5.0})
	var cg2: Vector2 = T.ally_spot(cg)
	check(not T.in_hazard(cg2) and not T.in_aim(cg2) and (cg2 - Vector2(p.x, p.z)).dot(Vector2(-sin(p.yaw), -cos(p.yaw))) < 0.5, "the companion's place stays behind you, off the mark")
	clear_foes(); await frames(1)
	# a melee ally fights from the foe's far side; a bow keeps its range; a hurt ally falls back and doesn't heal
	var RD = g.roads
	var tf = foe("goblin", 3.0, 0.0, "sword"); tf.set_meta("wild", true); tf.spd = 0.0; tf.cd = 99.0
	await frames(1); put(tf, 3.0, 0.0)
	var fs: Vector2 = T.far_spot(tf, p.x + 3.0, p.z + 2.0)
	check(fs.distance_to(Vector2(p.x, p.z)) > 3.0 and fs.distance_to(Vector2(tf.x, tf.z)) < 1.3, "a melee ally stands on the foe's far side from you (%.1f tiles from you)" % fs.distance_to(Vector2(p.x, p.z)))
	var al = RD.ally("#a0a0ff", "sword", p.x + 3.0, p.z + 2.0)
	var bw = RD.ally("#a0a0ff", "bow", p.x + 3.0, p.z - 2.5)
	bw.cd = 99.0
	var bd0 := Vector2(bw.x - tf.x, bw.z - tf.z).length()
	for i in 30:
		RD._allies(1.0 / 30.0); tf.hp = tf.max_hp
	var bd1 := Vector2(bw.x - tf.x, bw.z - tf.z).length()
	check(bd1 > bd0 or g.wild.is_wall(bw.x + 0.1, bw.z - 0.1), "a bow ally backs off from a foe that is too close (%.1f -> %.1f)" % [bd0, bd1])
	var ad := Vector2(al.x, al.z).distance_to(fs)
	check(ad < 1.0 or g.wild.is_wall(al.x, al.z), "the melee ally walks round to the far side (%.1f from it)" % ad)
	al.hp = al.max * 0.2; al.cd = 0.0
	var ah: float = al.hp; var th2: float = tf.hp
	RD._allies(0.05)
	check(al.get("tac_fb", false) and tf.hp == th2, "a badly hurt ally falls back instead of fighting")
	for i in 120: RD._allies(1.0 / 30.0)
	check(al.hp <= ah, "and doesn't heal")
	for a in [al, bw]:
		a.node.queue_free(); RD.allies.erase(a)
	# the princes' soldiers use the same picks
	var SH = g.shattered
	if SH:
		var sq := {"node": Node3D.new(), "x": p.x - 2.0, "z": p.z + 2.0, "hp": 100.0, "bow": false, "cd": 99.0, "home": Vector2(p.x + 1.5, p.z), "squad": true}
		add_child(sq.node)
		SH.allies.append(sq)
		for i in 60: SH._allies(1.0 / 30.0)
		check(not T.in_aim(Vector2(sq.x, sq.z)), "a squad soldier with nothing to fight keeps out of your swing")
		sq.node.queue_free(); SH.allies.erase(sq)
	clear_foes(); await frames(1)

	# 8. the off switch: a goblin's path is exactly as without the layer
	var paths: Array = []
	for mode in 2:
		seed(77)
		var e = g.spawn(mon("goblin"), p.x + 4.0, p.z)
		g.enemies.erase(e)
		e.dormant = false; e.aggro = true; e.cd = 99.0; e.gear = "sword"
		e.x = p.x + 4.0; e.z = p.z
		var keep = g.tactics
		if mode == 0: T.on = false
		else: g.tactics = null
		var path: Array = []
		for i in 30:
			e.tick(1.0 / 60.0, g); path.append(Vector2(e.x, e.z))
		g.tactics = keep; T.on = true
		paths.append(path)
		e.queue_free()
	var same := true
	for i in 30:
		if paths[0][i].distance_to(paths[1][i]) > 1e-5: same = false
	check(same, "with the layer off a goblin moves exactly as it did before")
	# and the new gates in Enemy.tick stay shut while it is off: nothing waits for a token, dodges or falls back
	T.on = false
	var og = foe("goblin", 1.5, 0.0, "sword")
	og.hp = og.max_hp * 0.2
	await frames(4)
	var gates_shut: bool = not og.no_token and og.dodge_t <= 0.0 and og.retreat_t <= 0.0 and og.slot_a == INF and not T.evade_melee(og, 0.0)
	T.on = true
	check(gates_shut, "off, no foe waits its turn, dodges or falls back (the old Enemy.tick path)")
	clear_foes(); await frames(1)
	Settings.S["smartFoes"] = false
	check(not T.active(), "the 'Smart foes' setting turns it off")
	Settings.S["smartFoes"] = true

	# 9. nothing saved
	T.force = -1.0
	g.save_now()
	var newk: Array = (g.prog as Dictionary).keys().filter(func(k): return not k in keys0)
	var bad: Array = newk.filter(func(k): return str(k).contains("tac") or str(k).contains("dodge") or str(k).contains("retreat") or str(k).contains("slot"))
	check(bad.is_empty(), "no tactics state in the save %s" % [newk])
	print("TACTICSTEST ", "OK" if fails == 0 else "FAILED", " (%d failed)" % fails)
	get_tree().quit()
