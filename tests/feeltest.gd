extends Node
## combat feel (scripts/combat_feel.gd, data/combat_feel.json): hit-stop, knockback, staggers, what a foe is made
## of, warnings before attacks (the tell, the pounce's crouch, the slam's ground mark), rolling through shots, the
## perfect dodge and its riposte, clean strikes, the new sounds and settings. Run: -- --feeltest
var g
var fails := 0

func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok: fails += 1


func frames(n: int) -> void:
	for i in n: await get_tree().process_frame


func wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


## wait s seconds of the game's clock (a slow headless frame counts as at most 0.05 s of it), at most 15 s for real
func wait_game(s: float) -> void:
	var t0: float = g.time; var r0 := Time.get_ticks_msec()
	while g.time - t0 < s and Time.get_ticks_msec() - r0 < 15000:
		await get_tree().process_frame


## a monster of this body near you, on open ground
func foe(body: String, dist: float):
	var p = g.player
	var L: Array = DB.MONS.filter(func(x): return x.get("body", "") == body and not x.get("boss", false) and not x.get("elder", false))
	if L.is_empty(): L = DB.MONS.filter(func(x): return x.get("body", "") == body)
	var at := Vector2(p.x + dist, p.z)
	for k in 16:
		var a := k * TAU / 16.0
		var c := Vector2(p.x + cos(a) * dist, p.z + sin(a) * dist)
		if not g.dun.collide(c.x, c.y, 0.6) and g.dun.los(p.x, p.z, c.x, c.y): at = c; break
	var e = g.spawn(L[0], at.x, at.y)
	e.dormant = false; e.aggro = true
	return e


func clear_foes() -> void:
	for e in g.enemies.duplicate():
		g.enemies.erase(e); e.queue_free()
	for q in g.eshots.duplicate():
		q.mesh.queue_free(); g.eshots.erase(q)
	for h in g.hazards.duplicate():
		h.mesh.queue_free(); g.hazards.erase(h)


func my_hit(e, d: float, w: Dictionary) -> void:
	g.feel.src_player = true
	g.hit(e, d, w)
	g.feel.src_player = false


func _ready() -> void:
	g = get_parent()
	await get_tree().process_frame
	var F: Dictionary = CombatFeel.D()
	check(F.has("hitstop") and F.has("windup") and F.has("dodge") and F.get("materials", {}).size() >= 9, "the numbers load from data/combat_feel.json")
	check(Settings.val("hitstop") == true and Settings.val("rumble") == true, "hit-stop and controller rumble are settings, on by default")
	var no_snd: Array = []
	for k in F.materials:
		if not Sfx._lazy.has(F.materials[k].snd): no_snd.append(k)
	check(no_snd.is_empty() and Sfx._lazy.has("potion") and Sfx._lazy.has("deny") and Sfx._lazy.has("perfect"), "every material has its own hit sound, and 'potion' and 'deny' finally exist %s" % [no_snd])
	Sfx.play("hit_metal"); Sfx.play("potion")
	check(Sfx._snd.has("hit_metal") and Sfx._snd.has("potion"), "the sounds are made the first time they play")
	Saves.delete_slot(5)
	g.new_game(5)
	await frames(2)
	var p = g.player
	g.leave_town(3)
	await frames(3)
	clear_foes()
	await frames(1)
	var w: Dictionary = p.weapons[0].duplicate()
	w.pat = "slash"; w.erase("elems"); w.erase("ench"); w.erase("sb")
	var wh: Dictionary = w.duplicate(); wh.heavy = true
	# what a foe is made of
	var mats := {}
	for b in ["skull", "golem", "knight", "slime", "ghost", "spider"]:
		var e = foe(b, 8.0)
		mats[b] = g.feel.mat_of(e)
		g.enemies.erase(e); e.queue_free()
	check(mats.skull == "bone" and mats.golem == "stone" and mats.knight == "metal" and mats.slime == "ooze" and mats.ghost == "spirit" and mats.spider == "chitin", "bone, stone, armour, ooze, spirit and shell each sound like themselves %s" % [mats])
	var gm = foe("skull", 8.0)
	gm.m = gm.m.duplicate(); gm.m.gmodel = "gm_rime_hound"; gm.remove_meta("mat")
	check(g.feel.mat_of(gm) == "ice", "a gate monster's model decides it (a rime hound rings like ice)")
	g.enemies.erase(gm); gm.queue_free()
	# a heavy blow: freeze, knockback, stagger, lean
	var e = foe("knight", 2.0)
	e.cd = 99.0
	g.feel.stop_t = 0.0
	my_hit(e, 5.0, wh)
	check(g.feel.stop_t > 0.05, "a heavy blow freezes the fight for a moment (%.3f s)" % g.feel.stop_t)
	check(e.kb.length() > 1.0, "and knocks the foe back")
	check(e.stunT > 0.3 and e.tell <= 0.0, "and staggers it")
	check(e.tilt > 0.1, "it leans back from the blow")
	check(g.feel.mark_t > 0.0, "a hit marker shows on the crosshair")
	var k: float = g.feel.tick(0.001)
	check(k < 0.1 and EnemyLook.time_k < 0.1, "while it lasts the world crawls (x%.2f), you don't" % k)
	await wait(0.3)
	check(g.feel.stop_t <= 0.0 and EnemyLook.time_k == 1.0, "then it runs on")
	g.feel.stop_t = 0.0
	g.hit(e, 3.0, wh)
	check(g.feel.stop_t <= 0.0, "a blow that isn't yours (a pet's, a companion's) doesn't freeze anything")
	Settings.S.hitstop = false
	my_hit(e, 3.0, wh)
	check(g.feel.stop_t <= 0.0, "with hit-stop off in Settings nothing freezes")
	Settings.S.hitstop = true
	e.poise_imm = 0.0; e.stunT = 0.0; e.stag = 0.0; e.pz = e.pz_max
	my_hit(e, 1.0, w)
	check(e.stag <= 0.0 and e.stunT < 0.4, "a light blow doesn't stagger it: a flinch at the most")
	g.enemies.erase(e); e.queue_free()
	# warnings before attacks: a shot waits for its tell
	clear_foes()
	var s = foe("skull", 4.0)
	s.set_meta("colo", true)   # one without a table of attacks (Strikes skip_meta); the others' warnings: --striketest
	s.cd = 0.001; s.tell = 0.0
	var n0: int = g.eshots.size()
	for i in 30:
		await frames(1)
		if s.tell > 0.0: break
	check(s.tell > 0.0 and s.tell_k != "" and g.eshots.size() == n0, "a monster's attack starts with a warning (its swing and a glint): nothing flies yet")
	for i in 20:   # the tell runs on the game's clock: wait up to 2 s for it, not a fixed 0.5 s
		await wait(0.1)
		if g.eshots.size() > n0 or s.tell_k == "": break
	check(g.eshots.size() > n0 or s.tell_k == "", "then it lands")
	s.cd = 0.001; s.tell = 0.0
	for i in 30:
		await frames(1)
		if s.tell > 0.0: break
	g.feel.stagger(s, 0.6)
	var n1: int = g.eshots.size()
	await wait_game(0.5)
	check(g.eshots.size() <= n1, "staggering a monster mid-warning loses it its attack")
	clear_foes()
	# a pounce crouches first
	var r = foe("rat", 3.0)
	r.cd = 99.0
	g.attack(r, "pounce")
	check(r.lungeW > 0.3 and r.leapT <= 0.0, "a pounce crouches first (a glint), it doesn't spring at once")
	for i in 12:   # up to 1.2 s: a slow headless frame or a stray hit-stop can stretch the 0.42 s crouch
		await wait(0.1)
		if r.lungeW <= 0.0: break
	check(r.lungeW <= 0.0, "then it springs")
	clear_foes()
	# a slam: a ground mark fills, then it lands
	var gl = foe("skull", 2.2)   # (not a golem: its own brute swing would muddle the count)
	gl.cd = 99.0
	p.hp = p.max_hp * 0.9; p.dash_t = -1.0; p.inv = 0.0; p.jy = 0.0
	var hp0: float = p.hp
	g.attack(gl, "slam")
	var hzs: Array = g.hazards.filter(func(h): return h.has("slam"))
	check(hzs.size() == 1 and hzs[0].has("mark") and gl.hold_t > 0.0, "a slam puts a mark on the ground first, and the monster holds still")
	check(is_equal_approx(p.hp, hp0), "and nothing hurts yet")
	var fill: Array = []   # how full the mark was, each time we looked
	for i in 20:   # the mark fills in game time (0.62 s); a slow headless frame (the foe's model loading) counts as
		await wait(0.1)   # only 0.05 s of it, so wait up to 2 s for the mark to finish rather than a fixed 0.9 s
		hzs = g.hazards.filter(func(h): return h.has("slam"))
		if hzs.is_empty(): break
		fill.append(float((hzs[0].mesh.material_override as ShaderMaterial).get_shader_parameter("show")))
	var up := fill.duplicate(); up.sort()
	check(fill.size() > 1 and fill == up and fill[-1] > fill[0], "the mark fills as the blow comes nearer (%s)" % [fill.map(func(q): return snappedf(q, 0.01))])
	check(p.hp < hp0 - 1.0, "when the mark is full the slam lands (%.0f -> %.0f)" % [hp0, p.hp])
	for q0 in g.eshots.duplicate():   # (the first slam's flying shards)
		q0.mesh.queue_free(); g.eshots.erase(q0)
	p.hp = p.max_hp * 0.9; hp0 = p.hp; p.inv = 0.0
	gl.hold_t = 0.0
	g.attack(gl, "slam")
	g.feel.stagger(gl, 0.5)
	await wait(0.9)
	check(p.hp >= hp0 - 0.5, "a monster staggered before its mark fills never slams")
	clear_foes()
	# rolling through a shot: it flies past, no web; in the roll's first moment it's a perfect dodge
	var sh = foe("slime", 6.0)
	sh.cd = 99.0
	p.hp = p.max_hp * 0.8; hp0 = p.hp
	p.dash_cd = 0.0; p.stam = p.stam_max(); p.exh = false; p.slow_t = 0.0
	g.feel.dodge_cd = 0.0; g.feel.slow_t = 0.0; g.feel.counter_t = 0.0
	p.try_dash()
	check(p.dash_t > 0.0, "(rolling)")
	p.dash_dir = Vector2.ZERO   # roll on the spot, so the frame's length can't carry you clear first
	var q = g.e_proj(sh, Vector3(p.x, Player.EYE - 0.25, p.z), Vector3(0.5, 0, 0), {"web": true})
	await frames(2)
	check(p.hp >= hp0 - 0.01 and p.slow_t <= 0.0, "a shot you roll through doesn't hurt or web you")
	check(q != null and q.get("miss", false) and q in g.eshots, "it flies on past you")
	check(g.feel.slow_t > 0.0 and g.feel.counter_t > 0.0, "a last-moment roll is a perfect dodge: the world slows and your next blow is a riposte")
	my_hit(sh, 1.0, w)
	check(g.feel.riposte and g.feel.counter_t <= 0.0, "the next blow is the riposte (harder, a big freeze)")
	await wait(0.6)
	# clean strikes: a fresh click as the weapon comes ready costs less
	if not Skills.magic(str(p.weapons[0].get("pat", "slash"))):
		p.stam = p.stam_max(); var s0: float = p.stam
		p.wcd[0] = 0.0; p.rdy[0] = 0.05; p.clean_buf = 0.2
		p.try_fire(g, 0)
		var paid_clean: float = s0 - p.stam
		await wait(0.7)
		p.stam = p.stam_max(); s0 = p.stam
		p.wcd[0] = 0.0; p.rdy[0] = 1.0; p.clean_buf = 0.0
		p.try_fire(g, 0)
		var paid: float = s0 - p.stam
		check(paid_clean > 0.0 and paid_clean < paid * 0.7, "a clean strike (clicked on time, not held) costs less stamina (%.1f vs %.1f)" % [paid_clean, paid])
		check(is_equal_approx(g.feel.swing_mul, 1.0), "and the swing's bonus is used up")
	# the left hand punches when it is empty (the owner, 20 Dec 2026), with a burst, not a slash streak
	clear_foes()
	p.lhand = null; p.hot[p.hsel] = null; p.sync_hands()
	check(p.fists() and p.weapons.size() == 1 and p.left_free(), "bare hands: one 'weapon' (your fists) and a free left hand")
	var lf = foe("slime", 1.2)
	lf.cd = 99.0; lf.hp = 999999.0; lf.max_hp = lf.hp
	p.yaw = atan2(-(lf.x - p.x), -(lf.z - p.z)); p.pitch = 0.0
	p.rotation = Vector3(0.0, p.yaw, 0.0)
	await frames(1)
	p.rotation = Vector3(0.0, p.yaw, 0.0)
	var lhp0: float = lf.hp
	p.stam = p.stam_max(); p.exh = false; p.wcd[1] = 0.0; p.swing = 0.0
	p.try_fire(g, 1)
	check(p.lswing > 0.0 and p.swing == 0.0 and p.wcd[1] > 0.0, "the right button: a punch with the left hand (its own timer; the right hand doesn't move)")
	p.land_strike(g)   # (when it lands is --playfix2test's; one slow frame here outlived the 0.2 s burst)
	check(lf.hp < lhp0, "and it lands (%.0f -> %.0f)" % [lhp0, lf.hp])
	check(g.fx.any(func(f): return f.kind == "punch") and not g.fx.any(func(f): return f.kind == "fade" and f.node.mesh is ImmediateMesh and f.T == 0.18), "a punch shows a burst of air, not a long slash")
	var one: Dictionary = {}
	for kk in 40:
		var it: Dictionary = DB.make_item(2, 3, "atk")
		if it.get("cat", "") == "atk" and not DB.is_two(it): one = it; break
	if not one.is_empty():
		p.hot[p.hsel] = one; p.sync_hands()
		check(p.weapons.size() == 1 and p.hand(1) != null and p.hand(1).get("left", false), "a one-handed weapon and an empty left hand: the left still punches")
	p.hot[p.hsel] = null; p.sync_hands()
	await wait(0.5)
	# your blow kills: a longer freeze and a red marker
	clear_foes()
	var kf = foe("slime", 2.0)
	kf.cd = 99.0
	my_hit(kf, 99999.0, w)
	await frames(2)
	check(not (kf in g.enemies) and g.feel.mark_c == Color("#ff5a4a"), "a kill shows a red hit marker")
	await _hurt()
	await _blows()
	await _bodies()
	await _words()
	await _near()
	_seen()
	await _dying()
	print("FEELTEST ", "OK" if fails == 0 else "FAILED", " (%d failed)" % fails)
	get_tree().quit()


## a blow of this share of your health from e, armour and all, and what it did to you
func _blow(share: float, e) -> Dictionary:
	await wait_game(1.3)   # the last one is over
	var p = g.player; var f = g.feel
	p.hp = p.max_hp; p.shove = Vector2.ZERO; p.dash_t = -1.0; f.hurts.clear(); f.kick = Vector2.ZERO; f._dull = 0.0
	p.hurt_by(share * p.max_hp * (100.0 + float(p.st.get("def", 0.0))) / 100.0, "", e)
	return {"k": f.hurts[0].k if f.hurts else 0.0, "red_s": f.hurts[0].T if f.hurts else 0.0, "kick": f.kick, "push": p.shove / Player.SHOVE, "hands": f._jolt.x, "dull": f._dull, "lost": (p.max_hp - p.hp) / p.max_hp}


## being hurt: everything by the share of your health the blow took (data/combat_feel.json "hurt")
func _hurt() -> void:
	clear_foes()
	var p = g.player; var f = g.feel
	var e = foe("slime", 1.8); e.cd = 99.0; e.spd = 0.0
	p.yaw = atan2(-(e.x - p.x), -(e.z - p.z)); p.pitch = 0.0
	var a: Dictionary = await _blow(0.03, e); var b: Dictionary = await _blow(0.3, e)
	check(absf(a.lost - 0.03) < 0.005 and absf(b.lost - 0.3) < 0.02, "(a blow that takes 3 %% of your health, one that takes 30 %%: %.3f, %.3f)" % [a.lost, b.lost])
	check(b.k > a.k * 4.0 and b.kick.length() > a.kick.length() * 3.0 and b.hands > a.hands * 4.0 and b.red_s > a.red_s * 2.0, "a big blow is felt many times as hard: %s against %s" % [b, a])
	check(a.push == Vector2.ZERO and a.dull == 0.0, "a light blow neither pushes you nor dulls the world")
	check(b.push.length() > 0.3 and b.push.length() <= 0.7 and b.push.dot(Vector2(p.x - e.x, p.z - e.z)) > 0.0 and b.dull > 0.5, "a heavy one pushes you %.2f m away from it and dulls the world for a moment" % b.push.length())
	check(b.kick.x > 0.05 and absf(b.kick.y) < 0.02, "from ahead: your head goes back")
	p.yaw += PI / 2.0   # now it stands on your right
	var c: Dictionary = await _blow(0.3, e)
	check(c.kick.y > 0.05 and absf(c.kick.x) < 0.02 and absf(f._screen_angle(f.hurts[0].a) - PI / 2.0) < 0.2, "from the right: your head goes over to the left, and the red is strongest on the right (%s)" % [c.kick])
	p.yaw -= PI / 2.0
	# a flame, a pool, a volley's later shots: many small ones run into each other
	await wait_game(1.3)
	var felt := 0; var last: float = f._felt_at; var t0: float = g.time
	while g.time - t0 < 2.0:
		p.hp = p.max_hp; p.hurt_by(p.max_hp * 0.01, "", null)
		if f._felt_at != last: last = f._felt_at; felt += 1
		await wait_game(0.05)
	check(felt >= 2 and felt <= 8, "twenty small blows a second are felt %d times in two seconds, not as a buzz" % felt)
	# two monsters at once: the second blow is not lost in the first, though nothing comes after it
	var arm: float = p.max_hp * (100.0 + float(p.st.get("def", 0.0))) / 100.0
	await wait_game(1.3); p.hp = p.max_hp; f.hurts.clear(); f._dull = 0.0; p.shove = Vector2.ZERO
	p.hurt_by(0.04 * arm, "", null); p.hurt_by(0.3 * arm, "", e); await wait_game(0.25)
	check(f.hurts.any(func(h): return h.k > 0.9 and h.a != INF) and f._dull > 0.5, "a heavy blow in the same moment as a light one is felt as heavy as it is: %s" % [f.hurts])
	await wait_game(1.3); p.hp = p.max_hp; _heard()
	for i in 2: p.hurt_by(0.1 * arm, "", e); await wait_game(0.2)
	await wait_game(0.4); var hits := _heard().filter(func(n): return str(n).begins_with("hurt_"))
	check(hits.size() == 2, "two solid blows a fifth of a second apart are heard as two: %s" % [hits])
	p.burn = 0.0; p.pT = 0.0; f._felt_at = -10.0; f._seep = 0.0; f.hurts.clear()
	for i in 5: f.seep(p.max_hp * 0.01)
	check(f.hurts.size() == 1 and f._jolt.y < 0.4, "burning and poison show faintly once they took 3 %")
	# the push never goes into a wall
	var at := Vector2(p.x, p.z); var W := _wall(); var way: Vector2 = W[0]; var free: float = W[1]
	p.x = at.x + way.x * (free - 0.45); p.z = at.y + way.y * (free - 0.45)
	p.thrown(way * 3.0); var n := 0
	while p.shove.length() > 0.01 and n < 400: n += 1; p.tick(0.016, g)
	var went := (Vector2(p.x, p.z) - at).dot(way)
	check(went < free and not g.dun.is_wall(p.x, p.z), "a push of 3 m into a wall 0.45 m off stops at it (%.2f of %.2f m)" % [went, free])
	p.x = at.x; p.z = at.y
	clear_foes()


## the nearest wall: [which way, how far]
func _wall() -> Array:
	var best := [Vector2.ZERO, INF]
	for q in [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN]:
		var L := 0.0
		while L < 40.0 and not [-0.6, 0.0, 0.6].all(func(k): return g.dun.is_wall(g.player.x + q.x * L - q.y * k, g.player.z + q.y * L + q.x * k)): L += 0.05   # (as broad as you: round a pillar you would slip)
		if L < best[1]: best = [q, L]
	return best


## the sounds that were started since you last asked, by name
func _heard() -> Array:
	var out := []
	for L in [Sfx._pool, Sfx._pool3]:
		for q in L:
			if q.stream == null: continue
			out.append(q.stream.resource_path.get_file().get_basename() if q.stream.resource_path != "" else str(Sfx._snd.find_key(q.stream)))
			q.stop(); q.stream = null
	return out


## one blow from start to finish, by hand: {air: seconds from its sound to the moment it lands, heard, hands}
func _swing(w: Dictionary) -> Dictionary:
	var p = g.player
	for i in 9: p.hot[i] = null
	p.lhand = null; p.hsel = 0
	if not w.is_empty(): p.hot[0] = w
	p.sync_hands(); p.stam = p.stam_max(); p.exh = false; p.tired_t = 0.0; p.clean_buf = 0.0
	p.wcd[0] = 0.0; p.swing = 0.0; p.strike = {}; g.feel._jolt = Vector3.ZERO; g.feel._snd_t.clear(); _heard()
	p.try_fire(g, 0)
	var t := 0.0; var air := -1.0
	while not p.strike.is_empty() and t < 2.0:
		t += 0.01; p.tick(0.01, g)
		if air < 0.0 and not p.strike.is_empty() and not p.strike.has("air"): air = t
	return {"air": t - air if air >= 0.0 else -1.0, "heard": _heard(), "hands": g.feel._jolt.x}


## your own blows are heard as they go; one that meets nothing is only air, a blade into a wall rings, a hammer cracks it
func _blows() -> void:
	clear_foes()
	var p = g.player; var at := Vector2(p.x, p.z); var yaw0: float = p.yaw; var by := {}
	for pat in ["slash", "dagger", "hammer"]: by[pat] = DB.make_weapon(DB.WEAPONS.filter(func(x): return x.pat == pat)[0], 3, 0)
	var has := func(L: Array, pre: String) -> bool: return L.any(func(n): return str(n).begins_with(pre))
	p.pitch = 0.0
	for k in 16:   # (a way with room before you)
		p.yaw = k * TAU / 16.0
		if g.dun.los(p.x, p.z, p.x - sin(p.yaw) * 3.5, p.z - cos(p.yaw) * 3.5): break
	for pat in by:
		var m: Dictionary = await _swing(by[pat])
		check(has.call(m.heard, "swing_") and m.air > 0.05 and m.air < 0.4 and m.hands == 0.0 and not ["slash", "stab", "smash", "hit"].any(func(q): return q in m.heard), "a %s that meets nothing is only heard in the air, %.2f s before it would land: %s" % [pat, m.air, m.heard])
	check(CombatFeel.air_of(by.dagger, false).pitch > CombatFeel.air_of(by.hammer, false).pitch and CombatFeel.air_of(by.slash, true).nm == "swing_heavy", "a heavier weapon, a heavier swing")
	var W := _wall()
	p.x = at.x + W[0].x * (W[1] - 0.7); p.z = at.y + W[0].y * (W[1] - 0.7); p.yaw = atan2(-W[0].x, -W[0].y)
	var a: Dictionary = await _swing(by.slash); var b: Dictionary = await _swing(by.hammer); var c: Dictionary = await _swing({})
	check(has.call(a.heard, "parry") and a.hands > 0.0, "a blade into a wall rings, throws sparks and jumps in your hand: %s" % [a.heard])
	check(has.call(b.heard, "crack") and has.call(c.heard, "hit_stone") and not has.call(c.heard, "parry"), "a hammer cracks chips out of it, a fist thuds: %s, %s" % [b.heard, c.heard])
	var e = foe("skull", 1.2); e.cd = 99.0; e.hp = 1e6; e.max_hp = 1e6; e.tac_cd = 99.0   # (it may not step out of it)
	p.x = at.x; p.z = at.y; e.x = p.x + 1.1; e.z = p.z; p.yaw = -PI / 2.0
	var d: Dictionary = await _swing(by.slash)
	check(e.hp < 1e6 and "slash" in d.heard and has.call(d.heard, "hit_") and not has.call(d.heard, "parry"), "one that lands has the blade's bite and what it struck: %s" % [d.heard])
	p.yaw = yaw0; clear_foes()


## the dead have weight: a body lands with a thud by what it weighs, not in the moment it is struck
func _bodies() -> void:
	clear_foes()
	for q in [["goblin", "body_light"], ["golem", "body_heavy"], ["ghost", ""]]:
		var e = foe(q[0], 3.0); e.cd = 99.0
		for i in 40:   # (until its model stands there)
			await frames(1)
			if e.look != null and e.look.model != null: break
		var F: Dictionary = g.feel.fall_of(e); var lk = e.look
		_heard(); g.kill(e)
		var early := _heard().any(func(n): return str(n).begins_with("body_"))
		var n := ""; var at := 0.0; var H := []   # H: [when, how high its chest is]
		var bone: int = lk._fall.get("bone", -1); var sk = lk._fall.get("sk")
		var t := 0.0; var step := get_process_delta_time()   # (a body falls in real time; g.time counts a slow frame as .05 s)
		while t < 1.8:
			await frames(1); t += step; step = get_process_delta_time()
			for h in _heard(): if n == "" and str(h).begins_with("body_"): n = str(h); at = t
			if is_instance_valid(sk) and bone >= 0: H.append([t, (sk.global_transform * sk.get_bone_global_pose(bone).origin).y])
		if q[1] == "": check(n == "" and F.w == 0.0, "nothing of a %s falls" % q[0]); continue
		check(n.begins_with(q[1]) and not early and at > 0.05, "a dead %s (weight %.1f) lands with a sound of its weight: %s" % [q[0], F.w, n])
		var lo: float = H.map(func(k): return k[1]).min(); var hi: float = H[0][1]
		var land: float = H.filter(func(k): return k[1] < lo + (hi - lo) * 0.15)[0][0]; at += CombatFeel.at("fall.lead", float(F.heavy))   # (it is seen within three frames)
		check(lo < hi * 0.5 and absf(at - land) < 0.1 + 5.4 / H.size(), "its chest goes down from %.2f to %.2f m in %.2f s, and the thump comes with it (%+.2f s)" % [hi, lo, land, at - land])
	var coins: Array = g.pickups.filter(func(d): return d.kind == "coin")
	check(not coins.is_empty() and g.fx_kept.get_children().any(func(n): return n is Sprite3D and n.texture == coins[0].node.texture), "the look of the coins it drops was made behind the title: the first kill doesn't hold up the picture")
	clear_foes()


## fewer words in the air: one with a table shows its attacks by itself, words about you stand small beside the crosshair, and
## the switch for damage numbers never hides a warning that has no other sign
func _words() -> void:
	clear_foes()
	var e = foe("goblin", 3.0); e.cd = 99.0; await frames(2)
	var over := func(txt: String) -> bool:
		var n: int = g.fx.size(); g.pop_text(e, txt, Color.WHITE)
		return g.fx.slice(n).any(func(q): return q.kind == "num" and q.node.text == txt)
	check(e.sk_on == 1 and not over.call("!") and not over.call("CHARGE!") and not over.call("STAGGERED") and over.call("FROZEN"), "no '!', 'CHARGE!' or 'STAGGERED' over a monster that shows it by itself; what lies on it still shows")
	e.sk_on = 0; Settings.S.dmgNums = false
	var nn: int = g.fx.size(); g.pop_num(Vector3(e.x, 1.0, e.z), "12", Color.WHITE)
	check(g.fx.size() == nn and not over.call("FROZEN") and over.call("GROUND SLAM"), "without damage numbers: a warning that has no other sign still shows")
	Settings.S.dmgNums = true
	nn = g.fx.size(); g.feel.words.clear()
	g.say_p("PERFECT DODGE", Color.WHITE); g.say_p("blocked", Color.WHITE); g.say_p("blocked", Color.WHITE)
	check(g.fx.size() == nn and g.feel.words.map(func(q): return q.txt) == ["Perfect dodge", "Blocked"], "words about you stand beside the crosshair, not in the air: %s" % [g.feel.words.map(func(q): return q.txt)])
	await wait_game(1.4)
	check(g.feel.words.is_empty(), "and are soon gone")
	clear_foes()


## close to death: a heart that quickens, colour that drains, and all of it gone once you are healed
func _near() -> void:
	var p = g.player; var f = g.feel
	p.burn = 0.0; p.pT = 0.0
	p.hp = p.max_hp; await wait_game(1.6)
	check(f.near_k == 0.0 and g.env.adjustment_saturation == 1.0 and not AudioServer.is_bus_effect_enabled(AudioServer.get_bus_index("SFX"), 0), "in good health: no sign of it, full colour, clear sound")
	var beats := []
	for hs in [0.27, 0.07]:
		p.hp = p.max_hp * hs; await wait_game(1.0)
		var m := 0; var t0: float = g.time; var was: float = f._beat
		while g.time - t0 < 3.0:
			p.hp = p.max_hp * hs; await frames(1)
			if f._beat > was + 0.2: m += 1
			was = f._beat
		beats.append(m)
	check(beats[0] >= 2 and beats[1] > beats[0], "below 30 %% your heart is heard, and faster the nearer death is (%d beats in 3 s at 27 %%, %d at 7 %%)" % beats)
	check(f.near_k > 0.9 and g.env.adjustment_saturation < 0.45 and AudioServer.is_bus_effect_enabled(AudioServer.get_bus_index("SFX"), 0), "at 7 %% the colour is nearly gone (%.2f) and the world's sounds are muffled" % g.env.adjustment_saturation)
	check(AudioServer.get_bus_index("Body") >= 0 and AudioServer.get_bus_effect_count(AudioServer.get_bus_index("Body")) == 0, "(your own body's sounds stay clear)")
	Settings.S.shake = false; await frames(2)
	check(g.env.adjustment_saturation > 0.6, "with 'Screen shake' off half as much of the colour goes (%.2f)" % g.env.adjustment_saturation)
	Settings.S.shake = true
	p.hp = p.max_hp; await wait_game(0.4)
	check(f.near_k > 0.0 and f.near_k < 1.0, "healed: it lets go of you slowly")
	await wait_game(1.6)
	check(f.near_k == 0.0 and g.env.adjustment_saturation == 1.0, "and then it is gone")
	var dull := func() -> bool: return AudioServer.is_bus_effect_enabled(AudioServer.get_bus_index("SFX"), 0)
	f._dull = 0.9; await frames(2); var was: bool = dull.call()
	g.pages.on = true; await frames(2); var under: bool = dull.call(); g.pages.on = false; f._dull = 0.0
	check(was and not under, "a story page opens while your ears ring: they are clear for it")


## in the dark you see what is after you: a light of its own falls on every part of a monster, and on nothing else
func _seen() -> void:
	clear_foes()
	var e = foe("goblin", 3.0); g._process(0.016)
	var L: Array = e.body_mesh.find_children("*", "GeometryInstance3D", true, false)
	check(L.size() > 1 and L.all(func(q): return q.layers & Enemy.LAYER and q.layers & 1), "all of a goblin and what it holds stands in the light you see monsters by (%d parts)" % L.size())
	check(g.foe_light.light_energy > 0.5 and g.foe_light.light_cull_mask == Enemy.LAYER, "it burns in the Depths (%.2f) and falls on nothing else" % g.foe_light.light_energy)
	var pale = foe("golem", 3.0)
	check(pale.body_mesh.find_children("*", "GeometryInstance3D", true, false).all(func(q): return not q.layers & Enemy.LAYER), "a pale golem is left out of it (it turned white)")
	var on: bool = g.sky.on; var day: float = g.sky.day
	g.sky.on = true; g.sky.day = 1.0; g._flicker(); var noon: float = g.foe_light.light_energy
	g.sky.day = 0.0; g._flicker()
	check(noon == 0.0 and g.foe_light.light_energy > 0.5, "under the open sky it goes with the dark (%.2f at noon, %.2f by night)" % [noon, g.foe_light.light_energy])
	g.sky.on = on; g.sky.day = day; clear_foes()


## a death you live through: you go down for a moment before death brings anything, and nothing can hurt, heal, move or save you
func _dying() -> void:
	clear_foes()
	var p = g.player; var f = g.feel; var died: int = int(g.life.get("deaths", 0)); var sacks: int = g.graves.list().size()
	var e = foe("goblin", 1.8); e.cd = 99.0
	p.hp = p.max_hp * 0.2; p.inv = 0.0; p.dash_t = -1.0; p.potions = 2; p.coins = 50; await wait_game(0.6); _heard()
	p.inv = 0.0; p.hurt_by(p.max_hp * 5.0, "", e)
	p.sh_down = true; p.sh_t = 0.1; g._go_down(0.0); await frames(1)   # (Shift was down: a roll had begun)
	check(g.dying >= 0.0 and p.hp == 0.0 and not g.in_town and g.death_t <= 0.0 and int(g.life.get("deaths", 0)) == died, "the blow that kills you: you go down, and are not in Aldmoor yet")
	var key := InputEventKey.new(); key.physical_keycode = KEY_H; key.pressed = true
	var rolls: int = int(g.life.get("dashes", 0)); g.pad.dev = 0   # a controller's roll, the Build page, a blade's story
	var b0 := InputEventJoypadButton.new(); b0.button_index = JOY_BUTTON_B; b0.pressed = true; b0.pressure = 1.0; Input.parse_input_event(b0)
	for q in [[KEY_B, 0], [KEY_ALT, KEY_LOCATION_RIGHT]]:
		var e1 := InputEventKey.new(); e1.physical_keycode = q[0]; e1.keycode = q[0]; e1.location = q[1]; e1.pressed = true; Input.parse_input_event(e1)
		e1 = e1.duplicate(); e1.pressed = false; Input.parse_input_event(e1)
	var t0: float = g.time; var y0: float = p.down.from.y; var at := Vector2(p.x, p.z); var low := y0; var dark := 0.0; var heard := []; var held := true
	while g.dying >= 0.0 and g.time - t0 < 4.0:
		low = minf(low, p.position.y); dark = maxf(dark, f.dark)
		p.mend(p.max_hp); p.hurt_by(5.0, "", e); g._unhandled_input(key); p.try_jump()
		await frames(1); heard.append_array(_heard())
		if g.dying >= 0.0 and (p.hp > 0.0 or p.drink_t > 0.0 or Vector2(p.x, p.z) != at): held = false
	var took: float = g.time - t0
	check(took > 1.5 and took < 2.1, "it takes %.2f s, and the world goes on meanwhile" % took)
	check(held and p.potions == 2, "no potion, no healing and no step gets you out of it")
	b0 = b0.duplicate(); b0.pressed = false; b0.pressure = 0.0; Input.parse_input_event(b0); await frames(3); g.pad.dev = -1
	check(not g.paused() and int(g.life.get("dashes", 0)) == rolls and p.roll_t < 0.0, "nor does a controller or a page; and you don't wake up rolling (%d rolls)" % (int(g.life.get("dashes", 0)) - rolls))
	check(y0 > 1.0 and low < 0.4 and dark > 0.9, "your eye sinks from %.2f to %.2f m, and it goes dark (%.2f)" % [y0, low, dark])
	check(heard.any(func(n): return str(n).begins_with("body_light")) and heard.count("heart_1") >= 2, "you hear your body land and your heart's last beats: %s" % [heard.filter(func(n): return n != "" and not str(n).begins_with("goblin"))])
	check(g.in_town and g.death_t > 0.0 and p.hp == p.max_hp and int(g.life.get("deaths", 0)) == died + 1 and g.graves.list().size() == sacks + 1, "and only then the sack, Aldmoor and the card")
	check(f.dark > 0.5, "your eyes open again there"); await wait_game(1.7)
	check(f.dark == 0.0 and absf(p.position.y - p.ground_y(g) - Player.EYE) < 0.1 and absf(p.rotation.z) < 0.01, "you stand again (%.2f m)" % p.position.y)
	# seen from behind it is your body that lies there; and leaving the game as you fall is no way out
	g.leave_town(3); g.tp.toggle(); p.hot[p.hsel] = DB.make_weapon(DB.weapon_by_name("Iron Sword"), 1, 0); p.sync_hands()
	await frames(8); p.inv = 0.0; p.hp = 1.0
	g.tp.body.get_node("AnimLOD").on_screen = null   # (nothing is drawn here: its clips would stand still)
	var blade := func() -> Transform3D: return (g.tp.moves.grips.R as Node3D).global_transform.orthonormalized() if g.tp.moves != null and g.tp.moves.grips.has("R") else Transform3D()
	var a: Transform3D = blade.call()
	p.hurt_by(p.max_hp * 5.0, "", null); await wait_game(1.3)
	var b: Transform3D = blade.call()
	check(g.dying >= 0.0 and g.tp.body.down and a.origin.y > 0.5 and b.origin.y < 0.3 and absf(b.basis.y.y) < 0.2, "in third person your body falls and the sword with it: its grip from %.2f to %.2f m, the blade flat (%.2f)" % [a.origin.y, b.origin.y, b.basis.y.y])
	g.save_now(); g.to_title(); g.tp.toggle()
	check(g.dying < 0.0 and int(g.life.get("deaths", 0)) == died + 2 and g.in_title, "to the title in the middle of it: the death comes first")
	g.continue_game(5); await frames(3)
	check(g.in_town and p.hp > 0.0 and g.dying < 0.0, "and the save knows it")
	g.leave_town(3); await frames(2); p.hp = 0.0; g.die()
	check(g.in_town and g.dying < 0.0, "Game.die() itself takes no time")
	# in a gate, standing in its way out
	g.enter_wild(); await frames(3)
	g.gates.enter(g.gates.debug_spawn("E", "rootwarren", {"red": false, "double": false, "mismatch": false})); await frames(3); clear_foes()
	p.x = g.gates.exits[0].x + 0.5; p.z = g.gates.exits[0].y + 0.5; p.inv = 0.0; p.hurt_by(p.max_hp * 9.0, "", null); await wait_game(1.0)
	check(g.dying >= 0.0 and g.in_cave, "you go down in a gate's way out: it doesn't carry you off as you fall"); await wait_game(1.0)
	check(g.in_town and "gate" in str(g.death_msg), "and it was in there that you died: %s" % [str(g.death_msg).left(60)])
	# climbing a spire
	g.leave_town(3); await frames(2); clear_foes()
	p.mv.cl = {"fx": 1.0, "fz": 0.0, "t": 0.0, "leap": 0.0, "hang": 0.0, "spire": {"x": p.x + 60.0, "z": p.z, "r": 1.5, "h": 22.0, "ledges": []}}
	p.inv = 0.0; p.hurt_by(p.max_hp * 9.0, "", null); await frames(1)
	while g.dying >= 0.0: await frames(1)
	var bed := Vector2(p.x, p.z); await frames(3)
	check(g.in_town and Vector2(p.x, p.z).distance_to(bed) < 0.1, "what you climbed has let go of you: you stay where you woke (%.1f m off)" % Vector2(p.x, p.z).distance_to(bed))
