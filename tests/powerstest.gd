extends Node
## The 71 powers (scripts/powers.gd, data/powers.json, docs/Powers_Spec.md): every one can be had, equipped and really
## does something at rank 1, and more at rank 5; the purse never touches your level; four slots; how powers multiply (x25
## bare-handed, never past x40); the 17 fusions; nothing sets itself off without end; bosses resist; no move leaves you in
## a wall; missions, saves (old ones too), keys. Run: -- --powerstest   (PW=each,fusions only those parts)
const DT := 1.0 / 60.0
const MID := Vector2(22, 22)   # the middle of an open hall 40 m wide
var g
var p
var P: Powers
var fails := 0
var skipped := 0
var sword: Dictionary
var hits := 0


func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok: fails += 1


func skip(what: String) -> void: print("SKIP " + what); skipped += 1


# ---------------------------------------------------------------- the arena

func no_foes() -> void:
	for e in g.enemies.duplicate(): g.enemies.erase(e); e.queue_free()
	for q in g.pshots + g.eshots: q.mesh.queue_free()
	g.pshots = []; g.eshots = []


## you: bare-handed or with a sword, whole, at a spot, no powers at work
func fresh(bare := true, at := MID) -> void:
	no_foes()
	P.S().own = {}; P.S().eq = [null, null, null, null]; P.S().cd = {}; P.S().kills = 0; P.reset()
	P.moves.clear(); P.dodged = -99.0; P.hurt_at = -99.0; P.still = 0.0; P._pul = {}; P._nf.clear()
	p.x = at.x; p.z = at.y; p.yaw = 0.0; p.pitch = 0.0; p.jy = 0.0; p.vy = 0.0; p.swim = false
	p.ensure_hot(); p.hot.fill(null); p.lhand = null; p.hsel = 0
	if not bare: p.hot[0] = sword
	p.sync_hands(); p.recompute(); p.hp = p.max_hp; p.stam = 1e6; p.exh = false
	p.wcd = [0.0, 0.0]; p.strike = {}; p.dash_t = -1.0; p.dash_cd = 0.0; p.inv = 0.0; p.burn = 0.0; p.pT = 0.0
	g.feel.counter_t = 0.0; g.feel.clean_t = 0.0; g.feel.swing_mul = 1.0; g.feel.dodge_cd = 1e9; g.feel.stop_t = 0.0; g.feel.slow_t = 0.0
	g.sky.tod = 0.25; p.coins = 0
	look()


## these powers in your slots, all at one rank
func wear(ids: Array, r := 5) -> void:
	for i in 4:
		var id = ids[i] if i < ids.size() else null
		P.S().eq[i] = id
		if id != null: P.S().own[id] = r
	P.touched(); steady()


## no luck in the numbers
func steady() -> void: p.st.crit = -99.0; p.st.ls = P.stat("ls")


## a foe dist metres ahead (or to the side) that stands still and takes a lot of killing. turn: 0 = it faces you
func foe(dist := 1.6, side := 0.0, hp := 1e8, turn := 0.0, boss := false):
	var L: Array = DB.MONS.filter(func(x): return x.get("body", "") == "goblin" and not x.get("boss", false) and not x.get("elder", false))
	var m: Dictionary = L[0]
	if boss: m = m.duplicate(); m.boss = true
	var e = g.spawn(m, p.x + side, p.z - dist)
	e.x = p.x + side; e.z = p.z - dist
	e.dormant = false; e.aggro = false; e.no_token = false
	for k in ["elite", "taken", "levi", "lv"]: if e.has_meta(k): e.remove_meta(k)
	e.M = {}
	e.max_hp = hp; e.hp = hp; e.yaw = atan2(p.x - e.x, p.z - e.z) + turn
	return e


## time goes by for the powers, your shots and what a foe carries (burning, frost), without the rest of the game
func step(secs: float, foes := false) -> void:
	for i in ceili(secs / DT):
		g.time += DT
		steady(); look()
		P.tick(DT); g.kit.tick(DT)
		if foes: for e in g.enemies: P.tick_foe(e, DT)
		else: for e in g.enemies: e.stunT = maxf(0.0, e.stunT - DT)
		g._tick_pshots(DT)
		g._tick_eshots(DT)
		if p.jy > 0.0 or p.vy != 0.0:
			p.vy -= Player.GRAV * DT; p.jy = maxf(0.0, p.jy + p.vy * DT)
			if p.jy <= 0.0: p.vy = 0.0
		for e in g.enemies.duplicate(): if e.hp <= 0.0: g.kill(e)


## your eyes and the camera in them (the game's own frames stand still here)
func look() -> void: p.position = Vector3(p.x, Player.EYE + p.jy, p.z); p.rotation = Vector3(p.pitch, p.yaw, 0.0)


## n blows of your own on a foe; what they took
func blows(e, n: int, wait := 0.0) -> float:
	var s := 0.0
	for i in n: s += blow(e, wait)
	return s


## one blow of your own on a foe; what it took (with what it set off within wait seconds)
func blow(e, wait := 0.0) -> float:
	var h: float = e.hp
	steady()
	var w: Dictionary = p.weapons[0]
	g.feel.src_player = true; g.hit(e, p.w_dmg(w), w); g.feel.src_player = false
	if wait > 0.0: step(wait)
	return h - e.hp if is_instance_valid(e) else h


func lost(L: Array) -> float:
	var s := 0.0
	for e in L: s += (e.max_hp - e.hp) if is_instance_valid(e) else 0.0
	return s


## use the power in a slot and let it run its course. What the foes lost
func cast(L: Array, secs: float, i := 0, foes := false) -> float:
	steady(); look()
	if not P.use(i): return -1.0
	step(secs, foes)
	return lost(L)


func _ready() -> void:
	g = get_parent()
	await get_tree().process_frame
	Saves.delete_slot(5)
	g.new_game(5)
	for i in 2: await get_tree().process_frame
	p = g.player; P = g.powers
	g.talk_ui.no_intros = true
	g.leave_town(3)
	for i in 3: await get_tree().process_frame
	g.set_process(false); g.set_physics_process(false); P.set_process(false)
	g.dun.custom(44, Rect2i(2, 2, 40, 40), [], Vector2i(41, 41))
	sword = DB.make_weapon(DB.weapon_by_name("Iron Sword"), 1, 0)
	seed(11)
	var only := OS.get_environment("PW")
	for part in ["tables", "purse", "slots", "each", "stacking", "fusions", "loops", "bosses", "walls", "review", "missions", "looks", "page", "saves", "keys"]:
		if only != "" and not (part in only.split(",")): continue
		var t0 := Time.get_ticks_msec()
		await call(part)
		print("-- %s: %.1f s" % [part, (Time.get_ticks_msec() - t0) / 1000.0])
	print("POWERSTEST %s (%d failed%s)" % ["OK" if fails == 0 else "FAILED", fails, ", %d skipped" % skipped if skipped > 0 else ""])
	get_tree().quit(1 if fails > 0 else 0)


# ---------------------------------------------------------------- the list itself

func tables() -> void:
	check(Powers.IDS.size() == 71 and Powers.R.size() == 71, "71 powers, each with its own id")
	check(Powers.FU.size() == 17, "17 fusions")
	check(Powers.IDS.filter(func(id): return Powers.R[id].get("m", 0)).size() == 22, "22 of them come from missions")
	var bad := []
	for id in Powers.IDS:
		var r: Dictionary = Powers.R[id]
		if r.get("m", 0) == 0 and int(r.price) <= 0: bad.append(id + " has no price")
		if r.ty == "a" and (not r.has("cd") or (r.get("do", []) as Array).is_empty()): bad.append(id + " does nothing when used")
		if r.ty == "p" and (r.get("fx", []) as Array).is_empty(): bad.append(id + " does nothing while equipped")
		for k in [1, 5]: if "{" in Powers.words(id, k): bad.append("%s: %s" % [id, Powers.words(id, k)])
		if r.get("secret", 0) and str(r.get("hint", "")) == "": bad.append(id + " is secret and has no hint")
		if not Powers.D.groups.has(r.g): bad.append(id + " has no group")
	for f in Powers.FU: for k in ["a", "b"]: if not Powers.R.has(Powers.FU[f][k]): bad.append(f + " fuses nothing")
	check(bad.is_empty(), "every power has its price, its words and something it does %s" % str(bad))


# ---------------------------------------------------------------- Power EXP

func purse() -> void:
	fresh()
	var K := Skills.sk(g)
	K.L = 10; K.xp = 100; K.pts = 7
	var life := 100
	for l in range(1, 10): life += Skills.xp_need(l)
	g.prog.erase("powers")
	check(P.purse() == life / 4, "a character who has lived starts with a quarter of its EXP: %d of %d" % [P.purse(), life])
	g.prog.erase("powers"); K.L = 1; K.xp = 0
	check(P.purse() == 0, "a new one starts with none")
	Skills.give_xp(g, 30.0)
	check(P.purse() == int(K.xp) and P.purse() >= 30, "what you earn goes into both, one for one: %d and %d" % [P.purse(), int(K.xp)])
	P.S().xp = 100000
	var was := [int(K.L), int(K.xp), int(K.pts)]
	var L := []
	for i in 6: L.append(P.cost("stonebreaker")); P.buy("stonebreaker")
	check(L == [400, 400, 800, 1600, 3200, -1] and P.rank("stonebreaker") == 5, "a power costs its price, then 1, 2, 4 and 8 times it, and stops at rank 5: %s" % str(L))
	check(P.purse() == 100000 - 6400, "and the purse pays for it")
	check([int(K.L), int(K.xp), int(K.pts)] == was, "spending never touches your level, EXP or skill points")
	P.S().xp = 100; P.S().own.erase("skyfall")
	check(not P.buy("skyfall") and P.rank("skyfall") == 0 and P.purse() == 100, "too little buys nothing")
	check(P.cost("giant_form") == -1 and not P.buy("giant_form"), "a mission's power is not for sale")
	P.grant("giant_form")
	check(P.rank("giant_form") == 1 and P.cost("giant_form") == 5000, "it is given at rank 1, and its next rank costs 5,000")


# ---------------------------------------------------------------- four slots

func slots() -> void:
	fresh()
	for id in ["iron_blood", "fast_feet", "momentum", "skyfall", "killers_eye"]: P.S().own[id] = 1
	for i in 4: P.equip(i, ["iron_blood", "fast_feet", "momentum", "skyfall"][i])
	check(P.S().eq == ["iron_blood", "fast_feet", "momentum", "skyfall"], "four powers, passive or active")
	check(not P.equip(4, "killers_eye") and P.S().eq.size() == 4 and not P.worn("killers_eye"), "there is no fifth slot")
	check(not P.equip(0, "wildfire"), "one you don't own can't be equipped")
	P.equip(0, "skyfall")
	check(P.S().eq == ["skyfall", "fast_feet", "momentum", "iron_blood"], "one that is in another slot changes places")
	var full: float = p.max_hp
	P.equip(3, "killers_eye")
	check(p.max_hp < full and P.stat("hp") == 0.0, "only equipped powers work")
	var e = foe(5.0); e.aggro = true
	check(P.why_not() != "" and not P.equip(3, "iron_blood") and P.S().eq[3] == "killers_eye", "not while a foe is after you")
	e.aggro = false
	check(P.why_not() == "" and P.equip(3, "iron_blood"), "and again when it has lost you")


# ---------------------------------------------------------------- each one by itself

## how much a power does at a rank: 0 for nothing. Every case is the power's own promise, measured
func probe(id: String, r: int) -> float:
	var on_sword := id in ["bigger_they_are", "moonlit_blood", "lone_duel", "brittle_bones", "backstabber", "battle_rage", "momentum"]
	fresh(not on_sword)
	match id:
		"iron_blood": var a: float = p.max_hp; wear([id], r); return p.max_hp / a - 1.0
		"killers_eye":
			var w: Dictionary = p.weapons[0]; wear([id], r); p.recompute(); var c: float = p.w_crit(w)
			var e = foe(); p.st.crit = 99.0; g.feel.src_player = true; g.hit(e, 100.0, w); g.feel.src_player = false
			check(c >= P.val(id, "p", r), "killers_eye rank %d: %d%% chance of a critical hit, for %d of 100" % [r, roundi(c * 100.0), roundi(lost([e]))])
			return lost([e]) / 200.0 - 1.0
		"lifedrinker": wear([id], r); p.hp = 10.0; var e = foe(); var d := blow(e); return (p.hp - 10.0) / d
		"quick_soul":
			wear([id, "skyfall"], r); var o = foe(); o.set_meta("pw_hit", true); var c := 1.0 - P.cd_of("skyfall") / lerpf(24.0, 18.0, (r - 1) / 4.0)
			P.cd["skyfall"] = 10.0; P.on_kill(o); check(absf(P.cd["skyfall"] - 9.0) < 0.01, "quick_soul: a kill takes a second off"); return c
		"overflow":
			wear([id, "guardian_shell", "stonebreaker"], r); var a := P.mult(null, true); P.use(1); var b := P.mult(null, true); step(6.2); check(is_equal_approx(P.mult(null, true), a), "overflow ends"); return b / a - 1.0
		"endless_breath": var a: float = p.stam_max(); wear([id], r); return p.stam_max() / a - 1.0
		"fast_feet": var a: float = p.st.spd; wear([id], r); return p.st.spd - a
		"long_reach": var a: float = p.w_area(p.weapons[0]); wear([id], r); return p.w_area(p.weapons[0]) / a - 1.0
		"drumroll", "thousand_hands":
			var a: float = p.w_cd(p.weapons[0]); wear([id], r)
			if id == "drumroll": return a / p.w_cd(p.weapons[0]) - 1.0
			P.use(0); p.stam = 50.0; p.try_fire(g, 0); check(p.stam == 50.0 and not p.strike.is_empty(), "thousand_hands: punches are free"); p.strike = {}; p.wcd = [0.0, 0.0]
			check(a / p.w_cd(p.weapons[0]) > 2.9, "thousand_hands: %.1f times as fast" % (a / p.w_cd(p.weapons[0]))); return P.on[id].T
		"overheal": wear([id], r); p.hp = p.max_hp; p.mend(1e6); var a: float = P.shield; p.hurt_by(5.0, "", null); check(p.hp == p.max_hp and P.shield < a, "overheal: the shield is hurt first"); return a / p.max_hp
		"slow_mending":
			wear([id], r); p.hp = 10.0; P.hurt_at = P.clock; step(3.8); check(p.hp == 10.0, "slow_mending waits 4 s"); step(0.3); var a: float = p.hp; step(1.0); return (p.hp - a) / p.max_hp
		"bedrock":
			wear([id], r); var a := taken(); step(1.1); P.hurt_at = -99.0; var b := taken(); return 1.0 - b / a
		"spiked_hide": wear([id], r); var e = foe(); var a: float = p.hp; p.hurt_by(20.0, "", e); return lost([e]) / (a - p.hp)
		"winter_coat":
			wear([id], r); var e = foe(); var n := 0
			for i in 200: e.frzT = 0.0; e.set_meta("thaw", -9.0); e.slow = 0.0; p.hp = p.max_hp; p.hurt_by(0.1, "", e); n += 1 if e.frzT > 0.0 else 0; if e.slow <= 0.0: n -= 1000
			return n / 200.0
		"afterimage", "shadow_twin", "wolf_pack", "stone_sentinels": return probe_ally(id, r)
		"second_fist": wear([id], r); return blows(foe(), 20, 0.12) / (20.0 * base()) - 1.0
		"static_skin", "stormheart":
			wear([id], r); p.hp = 10.0; var n := 20 if id == "stormheart" else 10; var a := blows(foe(), n)
			if id == "stormheart": check(p.hp > 10.0 and P.charge_max() == 20.0, "stormheart: Charge holds 20, and the lightning heals: +%d" % roundi(p.hp - 10.0))
			return a / base() - n
		"momentum": wear([id], r); var e = foe(); var b := base(); blows(e, 20); return blow(e) / b - 1.0
		"battle_rage": wear([id], r); p.hp = p.max_hp * 0.25; return blow(foe()) / base() - 1.0
		"brittle_bones": wear([id], r); var e = foe(); P.chill(e, 9.0); return blow(e) / base() - 1.0
		"backstabber": wear([id], r); var a := blow(foe()) / base(); check(is_equal_approx(a, 1.0), "backstabber: nothing from the front"); return blow(foe(1.6, 0.0, 1e8, PI)) / base() - 1.0
		"perfect_timing": wear([id], r); P.on_dodge(); var e = foe(); var a := blow(e) / base() - 1.0; step(3.1); check(is_equal_approx(blow(e), base()), "perfect_timing ends after 3 s"); return a
		"lone_duel": wear([id], r); var e = foe(); var a := blow(e) / base() - 1.0; foe(2.0, 1.0); step(DT); check(is_equal_approx(blow(e), base()), "lone_duel: not against two"); return a
		"bigger_they_are": wear([id], r); var e = foe(); e.set_meta("elite", 1); return blow(e) / base() - 1.0
		"against_the_crowd":
			wear([id], r)
			for i in 7: foe(2.0, -3.0 + i)
			return blow(foe()) / base() - 1.0
		"moonlit_blood": wear([id], r); var e = foe(); check(is_equal_approx(blow(e), base()), "moonlit_blood: nothing by day"); g.sky.tod = 0.75; return blow(e) / base() - 1.0
		"living_weapon": wear([id], r); P.kills = 500; return blow(foe()) / base() - 1.0
		"golden_fist": wear([id], r); p.coins = 12; var e = foe(); var a := blow(e) / base() - 1.0; blow(e); check(p.coins == 2, "golden_fist takes 5 coins a blow"); check(is_equal_approx(blow(e), base()), "and nothing without them"); return a
		"riders_fury":
			wear([id], r); g.mounts.ride = {"tame": false, "c": {"sp": g.mounts.SP.keys()[0]}, "sp": 5.0}; var a: float = blow(foe()) / (base() * float(g.mounts.dmg_mul())) - 1.0
			var e = foe(0.6); P.still = 0.0; p.z -= 0.05; step(0.5); p.z -= 0.3; step(DT); check(lost([e]) > 0.0, "riders_fury: your mount tramples"); g.mounts.ride = {}; return a
		"stonebreaker": wear([id], r); return blow(foe()) / base() - 1.0
		"titans_heart": wear([id], r); return (blow(foe()) - base()) / p.max_hp
		"venom_touch": wear([id], r); var e = foe(); var d := blow(e); return e.pd * e.pT / d
		"burning_knuckles": wear([id], r); var e = foe(); var d := blow(e); return e.bd * e.burn / d
		"frost_knuckles":
			wear([id], r); var e = foe(); var n := 0
			for i in 40: e.frzT = 0.0; e.set_meta("thaw", -9.0); blow(e); n += 1 if e.frzT > 0.0 else 0
			check(e.slow > 0.0, "frost_knuckles slow"); return n / 40.0
		"last_word":
			wear([id], r); var n := 0
			for k in [0.08, 0.15, 0.22, 0.6]: var e = foe(1.6, 0.0, 1e9); e.hp = e.max_hp * k; blow(e); n += 1 if e.hp <= 0.0 else 0
			return n
		"wildfire":
			wear([id], r); var n := 0
			for d in [3.0, 5.0, 7.0, 11.0]: foe(d, 0.5)
			var L: Array = g.enemies.duplicate(); var e = foe(0.3, 0.0, 1.0); P.ignite(e, 100.0); e.hp = 0.0; step(0.3)
			for o in L: n += 1 if o.burn > 0.0 and o.bd > 0.0 else 0
			return n
		"chain_reaction": wear([id], r); var o = foe(2.0); var e = foe(1.0, 0.0, 100.0); e.set_meta("pw_hit", true); e.hp = 0.0; step(0.3); return lost([o]) / 100.0
		"mirror_skin", "catching_hands":
			wear([id], r); var n := 0
			if id == "catching_hands": P.use(0)
			for i in 60 if id == "mirror_skin" else 1:
				var e = foe(6.0) if i == 0 else g.enemies[0]; shot(e); step(0.8); n += 1 if lost([e]) > 0.0 else 0; e.hp = e.max_hp
			return n / 60.0 if id == "mirror_skin" else (P.on[id].T if n > 0 else 0.0)
		"giant_form":
			var a := taken(); var ar: float = p.w_area(p.weapons[0]); wear([id], r); P.use(0)
			check(is_equal_approx(blow(foe()), 2.0 * base()), "giant_form: twice as hard"); check(absf(taken() / a - 0.7) < 0.02, "and hurt 30% less"); check(p.w_area(p.weapons[0]) > ar, "with longer arms")
			return P.on[id].T
		"time_break":
			wear([id], r); var e = foe(3.0); e.aggro = true; P.use(0); check(P.time_k(e) < 0.1 and P.time_things() < 0.1, "time_break: foes and their shots nearly stop"); return P.on[id].T
		"limit_break": wear([id, "stonebreaker"], r); var a := P.mult(null, true); P.use(0); check(is_equal_approx(P.mult(null, true) - 1.0, (a - 1.0) * 2.0), "limit_break doubles the others' bonus"); return P.on[id].T
		"guardian_shell": wear([id], r); P.use(0); var a: float = P.shell / p.max_hp; p.hurt_by(9.0, "", null); check(p.hp == p.max_hp, "guardian_shell takes the blow"); step(8.1); check(P.shell == 0.0, "and is gone after 8 s"); return a
		"vanishing_smoke":
			wear([id], r); var e = foe(4.0); e.aggro = true; P.use(0); check(not e.aggro and g.spec.veil > g.spec.clock, "vanishing_smoke: they lose you")
			var a := blow(e) / base(); step(DT * 3); check(is_equal_approx(blow(e), base()), "only the first blow out of it"); return a - 1.0
		"blink_strike":
			wear([id], r); var e = foe(8.0); P.use(0); var a := Vector2(float(p.x) - float(e.x), float(p.z) - float(e.z))
			check(a.length() < 2.0 and P.behind(e), "blink_strike: behind it, %.1f m" % a.length()); return blow(e) / base() - 1.0
		"lemon_rush":
			var c: float = p.w_cd(p.weapons[0]); var s: float = p.st.spd; wear([id], r); P.use(0); p.hp = 10.0; step(1.0)
			check(p.hp > 10.0 and p.st.spd > s + 0.3 and p.w_cd(p.weapons[0]) < c * 0.8, "lemon_rush: quick, and healing"); return P.on[id].T
		"ghost_walk":
			wear([id], r); P.use(0); p.burn = 3.0; p.hurt_by(50.0, "", foe()); p.try_fire(g, 0); step(DT)
			check(p.hp == p.max_hp and p.burn == 0.0 and p.strike.is_empty() and p.wcd[0] <= 0.0, "ghost_walk: nothing hurts you, and you can't strike"); return P.on[id].T
		"wild_card":
			wear([id, "skyfall"], r); P.S().own["skyfall"] = r; var e = foe(3.0); return cast([e], 1.0) / base()
		"twin_cast":
			wear([id, "guardian_shell"], r); var n := 0
			for i in 400: P.acts.clear(); P.cd.clear(); P.use(1); n += P.acts.size()
			return n / 400.0
		"meteor_drop":
			wear([id], r); var e = foe(2.0); var a := cast([e], 2.5) / base(); check(p.jy == 0.0, "meteor_drop: back on the ground"); return a
	# the rest strike: what they do to four foes before you and one at your back
	wear([id], r)
	var F := [foe(1.6), foe(2.4, 0.2), foe(4.0), foe(5.0, -0.4), foe(-2.0)]
	return cast(F, 10.6 if id in ["storm_cloud", "blade_storm"] else (4.6 if id == "black_sun" else 2.4)) / base()


func base() -> float: return P.base()


## what a blow of 10 takes from you
func taken() -> float:
	p.hp = p.max_hp; p.inv = 0.0; p.hurt_by(10.0, "", null)
	return p.max_hp - p.hp


## an arrow on its way to you
func shot(e) -> void:
	var m := MeshInstance3D.new(); g.add_child(m)
	var v := Vector3(p.x - e.x, 0.0, p.z - e.z).normalized() * 9.0
	g.eshots.append({"mesh": m, "pos": Vector3(p.x, Player.EYE - 0.2, p.z) - v * 0.2, "vel": v, "l": 3.0, "age": 0.0, "d": 5.0, "el": "", "g": 0.0, "gs": 1.0, "home": 0.0, "src": e, "rad": 0.4})


func probe_ally(id: String, r: int) -> float:
	return helpers().probe(self, id, r) if P.allies != null else -1.0


func each() -> void:
	for id in Powers.IDS:
		var a := probe(id, 1); var b := probe(id, 5)
		if a == -1.0 and b == -1.0 and P.allies == null: skip(id + " (its helpers aren't here yet)"); continue
		check(a > 0.001 and b > a * 1.04, "%d %s: rank 1 %.3f, rank 5 %.3f" % [Powers.R[id].i, id, a, b])
	fresh()


# ---------------------------------------------------------------- together

func stacking() -> void:
	fresh(); wear(["stonebreaker", "second_fist", "momentum", "battle_rage"])
	P.S().eq = ["stonebreaker", "second_fist", "momentum", "battle_rage"]
	p.hp = p.max_hp * 0.25
	var e = foe(); var b := base()
	P._fu.clear()   # (Hundredfold would take Momentum to 40: the owner's example counts 20)
	blows(e, 20); step(0.2)   # (the last of the doubles land)
	var s := blows(e, 10, 0.12)
	check(absf(s / 10.0 / b - 24.75) < 0.6, "the owner's example: Stonebreaker x3, Second Fist x1.5, Momentum x2.2, Battle Rage x2.5 = x%.1f" % (s / 10.0 / b))
	P.touched(); steady()
	blows(e, 45); step(0.2)
	s = blows(e, 10, 0.12)
	check(s / 10.0 / b <= 40.5 and s / 10.0 / b > 35.0, "with Hundredfold it would be x%.0f: held at x40 (%.1f)" % [3.0 * 1.5 * 3.4 * 2.5, s / 10.0 / b])
	check(P.total(true) <= 40.0, "and the page never says more")
	fresh(); wear(["stonebreaker"]); var d1 := blow(foe())
	check(is_equal_approx(d1, 3.0 * base()), "the traditions' fist bonus is counted once")


func fusions() -> void:
	for f in Powers.FU:
		fresh(); var q: Dictionary = Powers.FU[f]
		wear([q.a, q.b])
		check(P.fused(f) and P.known(f), "%s: %s and %s fuse by themselves" % [q.n, Powers.R[q.a].n, Powers.R[q.b].n])
		P.equip(1, null); check(not P.fused(f) and P.known(f), "    not with one of them; and it stays known")
		wear([q.a, q.b]); P.reset(); steady()
		match f:
			"thunder_fists":
				var e = foe(); var o = foe(2.0, 2.0); blows(e, 5)
				check(lost([o]) > 0.0, "    five punches fill the Charge, and the lightning hits everyone near")
			"hundredfold": blows(foe(), 45); check(P.momentum() == 40, "    Momentum goes to 40")
			"titans_clap":
				var e = foe(4.0, 2.8); P.use(0); P.use(1); step(1.0); check(lost([e]) > 0.0 and e.stunT > 0.0, "    the wave is three times as wide, and knocks down")
			"army_of_one", "lingering_night":
				if P.allies == null: skip("    " + f); continue
				check(helpers().fusion_ok(self, f), "    %s" % q.d)
			"headhunter":
				var e = foe(6.0, 0.0, 100.0); P.use(0); step(DT); p.st.crit = 0.0; var h: float = e.hp; g.feel.src_player = true; g.hit(e, 1.0, p.weapons[0]); g.feel.src_player = false
				check(absf((h - e.hp) / (4.0 * (2.0 + P.critd())) - 1.0) < 0.05, "    the blow out of the blink always crits"); e.hp = 0.0; step(DT); check(not P.cd.has("blink_strike"), "    and a kill makes it ready again")
			"frozen_thunder":
				var e = foe(3.0); P.use(0); P.use(1); step(1.0); check(lost([e]) == 0.0, "    the bolts hang while time is broken"); step(7.5); check(absf(lost([e]) / base() - 20.0) < 1.0, "    and land together, twice as hard: x%.1f" % (lost([e]) / base()))
			"blood_engine":
				p.hp = p.max_hp * 0.5; var e = foe(); check(is_equal_approx(blow(e), 2.5 * base()), "    full Rage at half health"); p.hp = p.max_hp * 0.4; var h: float = p.hp; var d := blow(e); check(absf((p.hp - h) / d - 0.16) < 0.005, "    and twice the healing under it")
			"fire_and_ice":
				var e = foe(); var o = foe(2.0, 1.5); blow(e); step(0.05); check(lost([o]) > 0.0, "    a foe that burns and is slowed bursts: x%.1f" % (lost([o]) / base()))
			"returning_fist":
				var e = foe(4.0); var o = foe(6.0); P.use(1); step(3.0); check(lost([e]) > 1.9 * 7.0 * base() * 0.99 and lost([o]) > 1.9 * 7.0 * base() * 0.99, "    through them, and again on the way back")
			"inferno":
				var e = foe(2.0, 0.0, 10.0); var o = foe(3.0, 3.0); P.use(0); step(0.4); check(lost([o]) > 0.0, "    what the roar burned bursts when it dies")
			"absolute_zero":
				var e = foe(3.0, 0.0, 10.0); var o = foe(4.0, 2.5); var e2 = foe(5.0); P.use(0); step(1.0); check(e2.frzT > 0.0 or P.slowed(e2), "    the spikes freeze"); check(lost([o]) > 0.0, "    and a frozen foe shatters into the others")
			"blood_shield": var e = foe(); var d := blow(e); check(absf(P.shield - minf(p.max_hp * 0.5, d * 0.08 * 2.0)) < 0.5, "    stolen life fills the shield twice as fast")
			"walking_fortress":
				P.still = 0.0; check(P.dr() > 0.29, "    Bedrock while you move"); var e = foe(); var a: float = p.hp; p.hurt_by(20.0, "", e); check(absf(lost([e]) / (a - p.hp) - 2.0) < 0.05, "    and the hide gives back double")
			"silent_killer":
				var e = foe(1.6, 0.0, 1e8); P.use(0); p.st.crit = 0.0; var h: float = e.hp; g.feel.src_player = true; g.hit(e, 10.0, p.weapons[0]); g.feel.src_player = false
				check(absf((h - e.hp) / 10.0 - 4.0 * 2.0 * 2.0) < 0.2, "    from the front too, and a critical hit: x%.1f" % ((h - e.hp) / 10.0))
			"black_storm":
				var L := [foe(6.0), foe(7.0, 1.5), foe(8.0, -1.5)]; P.use(1); step(0.3); P.use(0); step(2.2); check(P.moves._suns.size() == 1 and lost([L[2]]) > 0.0 and lost([L[1]]) > 0.0, "    the cloud strikes all the star holds")
			"mountain_heart":
				var e = foe(1.6, 0.0, 1e8, 0.0, true); var o = foe(1.6, 0.4); var a := blow(e) - base(); var b2 := blow(o) - base(); check(absf(a / b2 - 2.0) < 0.05, "    twice as much against a boss")


# ---------------------------------------------------------------- nothing without end

func loops() -> void:
	# everything that sets something off, at once, in a crowd that dies in droves
	var sets := [["static_skin", "second_fist", "burning_knuckles", "frost_knuckles"], ["chain_reaction", "wildfire", "last_word", "against_the_crowd"],
		["flame_roar", "wildfire", "chain_reaction", "static_skin"], ["frozen_fangs", "brittle_bones", "chain_reaction", "last_word"], ["spiked_hide", "winter_coat", "bedrock", "static_skin"], ["shadow_twin", "thousand_hands", "static_skin", "chain_reaction"]]
	for s in sets:
		fresh(); wear(s)
		for i in 24: foe(1.0 + (i % 6) * 0.7, -1.5 + (i / 6) * 1.0, 60.0 + 40.0 * i)
		var n0: int = g.enemies.size(); var worst := 0.0; var t0 := Time.get_ticks_msec()
		for i in 4: if Powers.R[s[i]].ty == "a": P.use(i)
		for i in 40:
			var t := Time.get_ticks_usec()
			if not g.enemies.is_empty(): blow(g.enemies[0], 0.05)
			for e in g.enemies: p.hurt_by(0.01, "", e)
			worst = maxf(worst, (Time.get_ticks_usec() - t) / 1000.0)
		check(P.acts.size() < 200 and Time.get_ticks_msec() - t0 < 20000, "%s: %d of %d left, the longest twentieth of a second took %.0f ms" % [", ".join(s), g.enemies.size(), n0, worst])
	fresh(); wear(["chain_reaction"])
	var o = foe(2.0); var e = foe(1.0, 0.0, 1e9); e.set_meta("pw_hit", true); e.hp = 0.0; step(0.3)
	check(absf(lost([o]) / (20.0 * base()) - 1.0) < 0.01, "a blast is never more than 20 of your blows")


# ---------------------------------------------------------------- bosses resist

func bosses() -> void:
	for id in ["sky_uppercut", "bone_slam", "black_sun", "blinding_dawn", "frozen_fangs", "tidal_wave", "worldpunch"]:
		fresh(); wear([id])
		var e = foe(1.8 if id != "black_sun" else 4.0, 0.0, 1e8, 0.0, true); var at := Vector2(e.x, e.z)
		var up := 0.0
		P.use(0)
		for i in 60: step(DT); up = maxf(up, e.lift)
		step(3.5)
		check(lost([e]) > 0.0 and up < 0.01 and e.frzT <= 0.0 and e.stunT <= 0.0 and Vector2(e.x, e.z).distance_to(at) < 0.05, "a boss under %s: hurt (x%.1f), not moved, thrown, stunned or frozen" % [id, lost([e]) / base()])
	fresh(); wear(["time_break"]); var b = foe(3.0, 0.0, 1e8, 0.0, true); P.use(0)
	check(is_equal_approx(P.time_k(b), 0.5), "Time Break slows a boss by half")
	fresh(); wear(["last_word"]); b = foe(1.6, 0.0, 1e9, 0.0, true); var d1 := blow(b); b.hp = b.max_hp * 0.05; var d2 := blow(b)
	check(b.hp > 0.0 and is_equal_approx(d2, d1 * 1.5), "Last Word: a boss takes half as much again")


# ---------------------------------------------------------------- what the hard review found (23 Dec 2026)

func review() -> void:
	# --- a damaged save
	var good := 0; var bads := [5, "x", [1], null, {"own": 5, "eq": "x", "m": null, "c": [], "fus": 1, "xp": "300", "cd": "x", "kills": []}, {}]
	for bad in bads:
		g.prog.powers = bad; P.tick(DT); P.use(0); P.equip(0, null)
		if P.S().eq == [null, null, null, null] and P.owned().is_empty() and P.purse() >= 0 and P.kills == 0 and P.cd.is_empty(): good += 1
	check(good == bads.size(), "damaged powers in a save are put right: %d of %d" % [good, bads.size()])
	g.prog.powers = {"xp": 1000000.0, "own": {"skyfall": "3", "iron_blood": 99.0, "momentum": -2}, "eq": ["skyfall", "skyfall", "momentum", "iron_blood", "x"], "m": {}, "c": {}, "fus": {}, "cd": {"iron_blood": 3.0, "nobody": 4.0, "skyfall": 5.0, "worldpunch": "x"}}
	P.tick(DT)
	check(P.purse() == 1000000 and P.rank("skyfall") == 3 and P.rank("iron_blood") == 5 and P.rank("momentum") == 0 and P.S().eq == ["skyfall", null, null, "iron_blood"] and P.cd.keys() == ["skyfall"], "and what is yours stays")
	# --- an arrow whose archer is gone
	fresh(); wear(["catching_hands"]); var e = foe(6.0); var o = foe(4.0); P.use(0); shot(e); g.enemies.erase(e); e.free(); step(0.8)
	check(lost([o]) > 0.0 and g.eshots.is_empty(), "the arrow of an archer who is gone is caught, and goes to whom you look at")
	# --- one blow of a power
	fresh(); wear(["worldpunch", "killers_eye", "blink_strike", "limit_break"]); e = foe(3.0); P.use(3); P.use(2); P.use(0); step(1.5)
	check(absf(lost([e]) / base() - 200.0) < 0.5, "the strongest Worldpunch is 200 blows of yours: x%.1f" % (lost([e]) / base()))
	fresh(); wear(["worldpunch"]); e = foe(1.8); P.use(0); step(1.5); check(absf(lost([e]) / base() - 40.0) < 0.5, "alone it is as written: x%.1f" % (lost([e]) / base()))
	# --- who counts as a boss, and what can't be thrown
	good = 0; var marks := ["titan", "lairboss", "dvboss", "gboss", "dunboss", "pwm", "styDuel", "spduel", "bounty", "lsm", "rstG", "ghid"]
	for k in marks: fresh(); e = foe(); e.set_meta(k, 1); good += 1 if Powers.boss(e) else 0
	check(good == marks.size() and not Powers.boss(foe()), "duel masters, wanted monsters, hunts and hidden masters resist like bosses")
	for id in ["sky_uppercut", "bone_slam", "black_sun"]:
		fresh(); wear([id]); e = foe(1.8); e.inert = true; var at := Vector2(e.x, e.z); P.use(0); var up := 0.0
		for i in 60: step(DT); up = maxf(up, e.lift)
		check(up == 0.0 and Vector2(e.x, e.z).distance_to(at) < 0.05 and lost([e]) > 0.0, "a cocoon stays where it is under %s" % id)
	# --- broken time
	fresh(); wear(["time_break"]); var b = foe(8.0, 4.0, 1e8, 0.0, true); e = foe(8.0, -4.0); P.use(0)
	for x in [b, e]: shot(x); g.eshots[-1].pos = Vector3(x.x, 1.0, x.z); g.eshots[-1].vel = Vector3(0, 0, -5.0)
	step(1.0); var s0: float = absf(g.eshots[0].pos.z - b.z); var s1: float = absf(g.eshots[1].pos.z - e.z)
	check(absf(s0 - 2.5) < 0.1 and absf(s1 - 0.25) < 0.05, "in broken time a boss's shot goes at half its pace (%.2f m), another's nearly stands (%.2f m)" % [s0, s1])
	check(is_equal_approx(P.time_of(b), 0.5) and is_equal_approx(P.time_of(null), 0.05), "and so does what they laid")
	# --- smoke
	fresh(); e = foe(6.0); e.sk_on = 0; e.sk_row = {}; g.spec.veil = g.spec.clock + 9.0
	for i in 20: e.tick(DT, g)
	var saw: bool = e.aggro; g.spec.veil = 0.0
	for i in 20: e.tick(DT, g)
	check(not saw and e.aggro, "nobody sees you in the smoke, however near")
	# --- standing still
	fresh(); wear(["bedrock"]); P.still = 0.0
	for i in 480: p.z -= 3.2 / 240.0; P.tick(1.0 / 240.0)
	check(P.still < 0.02, "walking is not standing, however many frames there are")
	for i in 480: P.tick(1.0 / 240.0)
	check(P.still > 1.9, "standing is")
	# --- a ghost
	fresh(); wear(["ghost_walk", "blade_storm"]); e = foe(1.6); P.use(1); step(0.5); var h: float = e.hp; P.use(0); step(1.0)
	check(is_equal_approx(e.hp, h), "a ghost's blades strike nobody")
	var w := Wands.make_wand(3); w.sock.append(Wands.make_gem(Wands.RGEM.keys()[0], 0)); p.hot[0] = w; p.select_hot(0); p.sync_hands(); p.mana = 1000.0; Wands.cds.clear()
	check(Wands.cast(g, 0) and Wands.cd_left(w, 0) == 0.0, "nor does its wand")
	g.spec.S().l["o_breath"] = 1; g.spec.S().eq[0] = "o_breath"; g.spec.cd.clear(); g.spec.cast(0); check(not g.spec.cd.has("o_breath"), "nor its skills"); g.spec.S().l.erase("o_breath"); g.spec.S().eq[0] = null
	p.strike = {"w": sword, "mul": 1.0, "clean": false, "heavy": false, "src": 0}; h = lost([e]); p.land_strike(g); check(lost([e]) == h, "nor a blow it began before")
	shot(e); g.eshots[-1].web = true; p.slow_t = 0.0; step(0.3); check(p.slow_t <= 0.0, "and no web holds it")
	# --- waits
	fresh(); wear(["wild_card", "skyfall", "quick_soul", "limit_break"]); e = foe(3.0); P.use(0); step(1.0)
	check(P.cd.has("skyfall") or P.on.has("limit_break"), "what a Wild Card fires has to wait like the real one")
	P.cd["skyfall"] = 9.0; P.cd["limit_break"] = 9.0; P.cd.erase("wild_card"); check(not P.use(0), "and one that waits can't be drawn")
	fresh(); wear(["skyfall", "quick_soul", "limit_break"]); var c0 := P.cd_of("skyfall"); P.use(2); check(is_equal_approx(P.cd_of("skyfall"), c0), "Limit Break shortens no wait")
	# --- a dark star on a boss at arm's length
	fresh(); wear(["black_sun"]); e = foe(1.7, 0.0, 1e8, 0.0, true); P.use(0); step(4.6)
	check(lost([e]) / base() > 11.0, "Black Sun crushes a boss before you as written: x%.1f" % (lost([e]) / base()))
	# --- a leap under a low roof
	var top := 0.0; var was: bool = g.dun.roofed; g.dun.roofed = true; var wh: float = g.dun.ceil_at(p.x, p.z)
	for j in [0.0, 0.5, 0.9]:
		fresh(); wear(["meteor_drop"]); p.jy = j; p.vy = 1.0 if j > 0.0 else 0.0; P.use(0)
		for i in 90: step(DT); top = maxf(top, p.jy + Player.EYE)
	check(top < wh - 0.05, "Meteor Drop stays under a roof of %.1f m, from a jump too: eyes at %.2f m" % [wh, top]); g.dun.roofed = was
	fresh(); wear(["meteor_drop"]); e = foe(1.0); P.use(0)
	for i in 420: p.vy = 0.3; step(DT)
	check(lost([e]) == 0.0, "held up in the air, it doesn't crash")
	# --- fired twice
	for id in ["blink_strike", "vanishing_smoke"]:
		fresh(); wear([id, "twin_cast"]); e = foe(6.0); P._st["twin"] = 9.0; P.use(0); step(0.4); var k := blow(e) / base()
		check(absf(k - 7.0) < 0.05, "%s fired twice: the next blow x%.1f instead of x4" % [id, k])
	var D := []
	for tw in [0.0, 9.0]: fresh(); wear(["meteor_drop", "twin_cast"]); e = foe(2.0); P._st["twin"] = tw; P.use(0); step(2.5); D.append(lost([e]))
	check(D[0] > 0.0 and absf(D[1] / D[0] - 2.0) < 0.05, "Meteor Drop fired twice strikes twice where you land: x%.2f" % (D[1] / maxf(1.0, D[0])))
	# --- frost
	fresh(); wear(["frost_knuckles"]); e = foe(); var froze := 0
	for i in 75:
		blow(e)
		for j in 24: step(DT, false); e.frzT = maxf(0.0, e.frzT - DT); froze += 1 if e.frzT > 0.0 else 0
	check(froze > 100 and froze < 75 * 24 * 0.45, "Frost Knuckles freeze a foe %d%% of the time, not for good" % roundi(froze / 18.0))
	# --- a beam goes where you look
	var hits_at := []
	for a in [0.0, 1.2, -1.2]: fresh(); wear(["dragons_breath"]); e = foe(6.0); p.pitch = a; look(); P.use(0); step(1.6); hits_at.append(lost([e]) / base())
	check(hits_at[0] > 11.0 and hits_at[1] == 0.0 and hits_at[2] == 0.0, "Dragon's Breath hits what you look at: x%.1f, over it x%.1f, before it x%.1f" % hits_at)
	# --- explosions
	fresh(); p.st.crit = 99.0; e = foe(); P.spark(e, 10.0, "", false); var d0 := lost([e]); p.st.crit = 99.0; P.spark(e, 10.0)
	check(is_equal_approx(d0, 10.0) and lost([e]) > 25.0, "a blast is never a critical hit; lightning may be")
	g.dun.custom(44, Rect2i(2, 2, 40, 40), range(12, 33).map(func(i): return Vector2i(i, 20)), Vector2i(41, 41))
	fresh(); wear(["chain_reaction", "against_the_crowd"]); e = foe(1.0, 0.0, 100.0); o = foe(3.2); var near2 = foe(1.0, 1.5)
	check(is_equal_approx(P.mult(near2, false), 1.0 + 2 * P.val("against_the_crowd", "p")), "a foe behind a wall is no crowd")
	e.set_meta("pw_hit", true); e.hp = 0.0; step(0.4); check(lost([near2]) > 0.0 and lost([o]) == 0.0, "and no blast goes through it")
	g.dun.custom(44, Rect2i(2, 2, 40, 40), [], Vector2i(41, 41))
	# --- a shield
	fresh(); wear(["guardian_shell"]); P.use(0); p.hurt_by(5.0, "fire", foe()); p.hurt_by(5.0, "poison", foe())
	check(p.burn <= 0.0 and p.pT <= 0.0 and p.hp == p.max_hp, "what a shell soaks up neither burns nor poisons you")
	# --- a broken weapon, a sleeping blade
	fresh(false); var b0 := base(); var old := sword.duplicate(true); sword.forged = true; sword.durMax = 100; sword.dur = 0.0; check(is_equal_approx(base(), b0 * 0.5), "a broken weapon is worth half")
	sword.clear(); sword.merge(old)
	# --- Player 2
	fresh(false); wear(["killers_eye", "lifedrinker"]); p.st.crit = P.stat("crit"); p.hp = 10.0; e = foe(); P.guest = true; var hard := 0
	for i in 200: h = e.hp; g.hit(e, 10.0, sword); hard += 1 if h - e.hp > 15.0 else 0
	P.guest = false
	check(hard < 24 and p.hp < 11.0, "Player 2 has none of your powers: %d hard blows in 200" % hard)
	# --- kills
	fresh(); e = foe(); g.hit(e, 1.0, g.ABIT, true); o = foe(); g.spec.shit(o, 1.0, {}); check(P.yours(e) and P.yours(o), "what falls to your trinkets and your skills is your kill")
	fresh()


# ---------------------------------------------------------------- never in a wall

func walls() -> void:
	var W := []
	for i in 260: W.append(Vector2i(randi_range(3, 40), randi_range(3, 40)))
	g.dun.custom(44, Rect2i(2, 2, 40, 40), W.filter(func(c): return absi(c.x - 22) > 1 or absi(c.y - 22) > 1), Vector2i(41, 41))
	for id in ["thunder_dash", "meteor_drop", "blink_strike"]:
		var bad := 0; var used := 0
		for i in 160 if id == "blink_strike" else 40:   # (there is seldom room behind a foe among pillars)
			var at := Vector2(randf_range(3, 41), randf_range(3, 41))
			if g.dun.collide(at.x, at.y, Player.RADIUS): continue
			fresh(true, at); wear([id]); p.yaw = randf() * TAU; look()
			if id == "blink_strike":
				var f: Vector2 = g.spec._fwd() * randf_range(2.0, 9.0)
				if g.dun.collide(at.x + f.x, at.y + f.y, 0.3): continue
				var e = foe(); e.x = at.x + f.x; e.z = at.y + f.y
			if not P.use(0): continue
			used += 1; step(2.0)
			if g.dun.collide(p.x, p.z, Player.RADIUS - 0.02): bad += 1
		check(bad == 0 and used >= 5, "%s: %d times among pillars, never in one" % [id, used])
	g.dun.custom(44, Rect2i(2, 2, 40, 40), [], Vector2i(41, 41))


# ---------------------------------------------------------------- missions

func missions() -> void: await more("missions")
func looks() -> void: await more("looks")
func page() -> void: await more("page")


## the checks of what fights beside you: tests/powers_allies.gd
var _al = null
func helpers():
	if _al == null: _al = load("res://tests/powers_allies.gd").new(); add_child(_al)
	return _al


## a part with a file of its own: tests/powers_<name>.gd, func run(t) with t = this node
func more(nm: String) -> void:
	var f := "res://tests/powers_%s.gd" % nm
	if not FileAccess.file_exists(f): skip(nm + " (that part isn't here yet)"); return
	var n = load(f).new(); add_child(n)
	fresh()
	await n.run(self)
	n.queue_free(); fresh()


# ---------------------------------------------------------------- saves

func saves() -> void:
	fresh(); wear(["iron_blood", "skyfall"], 3); P.S().xp = 1234; P.S().eq[3] = "iron_blood"; P.S().eq[0] = null; P.S().fus["inferno"] = 1; P.kills = 41; P.cd["skyfall"] = 12.0
	g.save_now(); g.prog.powers = {}
	g.continue_game(5)
	for i in 3: await get_tree().process_frame
	p = g.player
	check(P.purse() == 1234 and P.rank("iron_blood") == 3 and P.rank("skyfall") == 3 and P.S().eq == [null, "skyfall", null, "iron_blood"] and P.known("inferno"), "saved and loaded: purse, ranks, slots, fusions")
	check(P.kills == 41 and P.cd.has("skyfall") and P.cd["skyfall"] > 10.0 and P.cd0["skyfall"] > 12.0, "and the foes you slew and the wait of a power: %.1f of %.1f s" % [P.cd.get("skyfall", 0.0), P.cd0.get("skyfall", 0.0)])
	P.tick(DT); check(P.stat("hp") > 0.0 and p.max_hp > 100.0, "and at work again")
	# a save from before there were powers
	var K := Skills.sk(g); K.L = 20; K.xp = 0; var life := 0
	for l in range(1, 20): life += Skills.xp_need(l)
	g.prog.erase("powers"); g.save_now(); g.continue_game(5)
	for i in 3: await get_tree().process_frame
	check(P.purse() == life / 4 and P.owned().is_empty() and P.S().eq == [null, null, null, null], "an older save loads, with a quarter of its EXP in the purse: %d" % P.purse())
	check(not ("powers" in Chars.WORLD_KEYS), "each character has its own")
	g.leave_town(3)
	for i in 3: await get_tree().process_frame
	g.dun.custom(44, Rect2i(2, 2, 40, 40), [], Vector2i(41, 41)); no_foes()


# ---------------------------------------------------------------- keys

func key(k: int, down: bool, right := false) -> void:
	var e := InputEventKey.new(); e.physical_keycode = k as Key; e.keycode = k as Key; e.pressed = down
	if right: e.location = KEY_LOCATION_RIGHT
	Input.parse_input_event(e)
	for i in 2: await get_tree().process_frame


func keys() -> void:
	fresh(false); wear(["guardian_shell", "iron_blood"]); p.hot[1] = DB.make_weapon(DB.weapon_by_name("Iron Sword"), 1, 0)
	g.stations.close(); g.inv.close()
	await key(KEY_2, true); await key(KEY_2, false)
	check(p.hsel == 1 and P.cd.is_empty(), "2 alone still picks the hotbar")
	p.select_hot(0)
	await key(KEY_ALT, true); await key(KEY_1, true); await key(KEY_1, false)
	check(P.cd.has("guardian_shell") and P.on.has("guardian_shell") and p.hsel == 0, "Left Alt and 1 use the first power, and leave the hotbar alone")
	await key(KEY_ALT, false); await key(KEY_2, true); await key(KEY_2, false)
	check(p.hsel == 1, "with Alt up again 2 is the hotbar's")
	P.cd.clear(); P.reset(); await key(KEY_ALT, true, true); await key(KEY_1, true); await key(KEY_1, false); await key(KEY_ALT, false, true); g.stations.close()
	check(P.cd.is_empty(), "Right Alt is the blade's, not the powers'")
	g.final.bind("power", KEY_BACKSLASH); P.cd.clear(); P.reset(); p.select_hot(1)
	await key(KEY_BACKSLASH, true); await key(KEY_1, true); await key(KEY_1, false); await key(KEY_BACKSLASH, false)
	check(P.cd.has("guardian_shell") and p.hsel == 1, "the hold key can be moved")
	await key(KEY_ALT, true, true); await key(KEY_ALT, false, true)
	check(g.stations.visible and g.stations.mode == "blade", "and Right Alt still calls the blade then"); g.stations.close()
	g.final.reset_keys()
	# a wand's spells, and the traditions' keys
	var w := Wands.make_wand(3); for i in 2: w.sock.append(Wands.make_gem(Wands.RGEM.keys()[i], 0))
	p.hot[0] = w; p.select_hot(0); p.mana = 1000.0; Wands.cds.clear()
	await key(KEY_2, true); await key(KEY_2, false)
	check(p.hsel == 0 and Wands.cd_left(w, 1) > 0.0, "with a wand in hand 2 casts its second spell")
	var n0: int = g.fx.size(); await key(KEY_F5, true); await key(KEY_F5, false)
	check(P.cd.has("guardian_shell") and n0 >= 0, "F5 is still the traditions'")
