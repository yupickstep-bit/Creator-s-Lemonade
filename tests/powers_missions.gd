extends Node
## The 22 missions that earn a power (scripts/power_missions.gd, data/power_missions.json), checked by doing them: go to
## who or what starts each one, find the prompt, use it; do what it asks for in the game's own ways; what you did before
## counts, nothing counts twice, and nothing that wasn't yours. Both fights are fought, with the game's own frames.
## Run: PW=missions -- --powerstest     (PM=signs,gates only those parts)
const DT := 0.05   # (as slow as the game ever lets a frame be)
var t      # the powers test: its hall, its helpers, its count of failures
var g
var p
var P: Powers
var M      # the missions
var D: Dictionary


func run(T) -> void:
	t = T; g = t.g; p = t.p; P = t.P; M = P.mis; D = M.D
	g.autosave_t = 1e12
	var only := OS.get_environment("PM")
	for part in Array(only.split(",")) if only != "" else ["table", "counts", "deeds", "colossus", "masters", "red", "time", "limit", "wild", "people", "signs", "sergeant", "shadow", "saves"]:
		var t0 := Time.get_ticks_msec()
		await call(part)
		print("   %s: %.1f s" % [part, (Time.get_ticks_msec() - t0) / 1000.0])
	g.sky.force_wx = ""
	hall()


## the test's own hall again
func hall() -> void:
	if g.talk_ui.visible: g.talk_ui.close()
	if g.stations.visible: g.stations.close()
	g.leave_town(3); g.dun.custom(44, Rect2i(2, 2, 40, 40), [], Vector2i(41, 41))
	p = g.player; t.p = p; t.fresh()


## a character who has done nothing yet, standing where they stand
func anew(bare := true) -> void:
	t.fresh(bare, Vector2(p.x, p.z))
	P.S().m = {}; P.S().c = {}; g.spec.S().c = {}; g.prog.erase("gate"); g.prog.erase("giants"); g.prog.best = 1
	M._own = null; g.msgs = []; M._look()


func look() -> void: M._look()
func have(id: String) -> int: return M.have(id)
func said(part: String) -> bool: return g.msgs.any(func(m): return part in m.t)


## the game's own frames, by hand: you stay alive unless told otherwise
func run_for(secs: float, until := Callable(), alive := true) -> bool:
	for i in ceili(secs / DT):
		if alive: p.hp = p.max_hp
		g._process(DT)
		if i % 6 == 5: await get_tree().process_frame
		if until.is_valid() and until.call(): return true
	return false


## foes of one health fall to your own hand (or, mine = false, with no hand of yours in it)
func fell(n: int, meta := "", mine := true) -> void:
	for i in n:
		var e = t.foe(1.6, 0.0, 1.0)
		if meta != "": e.set_meta(meta, "x")
		if mine: t.blow(e)
		else: e.hp = 0.0
		if e in g.enemies: g.kill(e)


# ---------------------------------------------------------------- the words

func table() -> void:
	var ids: Array = Powers.IDS.filter(func(id): return Powers.R[id].get("m", 0))
	check(D.missions.keys().size() == 22 and ids.all(func(id): return D.missions.has(id)), "each of the 22 has its row")
	anew()
	var bad := []; var at := {}
	for id in ids:
		var m: Dictionary = D.missions[id]; var r: Dictionary = M.row(id)
		if M.secret(id):
			if r.goal != Powers.R[id].hint or r.need != 0 or r.who + r.where + r.story != "" or Powers.R[id].n in str(r): bad.append(id + " tells its secret")
			continue
		var n: int = str(m.say).replace("? ", ". ").replace("! ", ". ").split(". ").size()
		if n < 3 or n > 6 or str(m.say).length() > 600: bad.append("%s: a story of %d sentences, %d letters" % [id, n, str(m.say).length()])
		if r.started or r.done or r.story != "" or r.goal == "" or r.need < 1 or (r.who + r.where) == "": bad.append(id + ": " + str(r))
		if m.has("by") == D.signs.values().any(func(s): return s is Dictionary and s.m == id): bad.append(id + " is begun by nobody, or twice")
		if m.has("by") and at.has(m.by): bad.append(m.by + " has two")
		at[m.get("by", id)] = 1
		for s in [M.line(id)] + ([m.tr[1]] if m.tr is Array else []) + [m.get("tr_now", ""), m.get("tr_wait", "")]:
			if "{" in M._say(id, s) or s.length() > 56: bad.append("%s in the tracker: %s" % [id, s])
	check(bad.is_empty(), "a story of a few lines, a goal, a place and a short line for the tracker each; the two secrets give away nothing but their hint %s" % str(bad))
	check(M.tracker().is_empty(), "nothing in the tracker until you begin one")
	# the places in the words stand where the words say
	var way := ["east", "south-east", "south", "south-west", "west", "north-west", "north", "north-east"]
	for q in [["Old Market of Gorvane", 370, "south"], ["Silent Engine of Belis", 540, "east"], ["Ashford", 190, "north"], ["Greenhollow", 130, "north-east"]]:
		var at_: Array = (Structs.list + Realms.towns).filter(func(s): return str(s.name).ends_with(q[0])).map(func(s): return Vector2(s.x, s.z) - StartArea.centre())
		var v: Vector2 = at_[0] if at_.size() == 1 else Vector2.ZERO
		check(absf(v.length() - q[1]) < 25.0 and way[posmod(roundi(v.angle() / (TAU / 8.0)), 8)] == q[2] and q[0] in str(D.missions) and "%d paces %s" % [q[1], q[2]] in str(D.missions), "%s: %.0f paces off, as the words have it" % [q[0], v.length()])


func check(ok: bool, what: String) -> void: t.check(ok, what)


# ---------------------------------------------------------------- what counts

## begun after so many, then the last ones: the power comes the moment it is met, once
func one(id: String, doing: Callable, before: int) -> void:
	anew()
	await doing.call(before); look()
	var a := have(id); var quiet: bool = not P.S().m.has(id) and P.rank(id) == 0
	M.begin(id); look()
	var row: Dictionary = M.row(id); var L: Array = M.tracker()
	var told: bool = L.size() == 1 and L[0][0] == Powers.R[id].n and M._num(before) in L[0][1]
	await doing.call(int(row.need) - before - 1); look()
	var b := have(id); var not_yet: bool = P.rank(id) == 0
	await doing.call(1); look()
	var got: bool = P.rank(id) == 1 and M.row(id).done and M.row(id).have == row.need and M.tracker().is_empty()
	P.S().own[id] = 2; await doing.call(1); look()
	check(a == before and quiet and row.started and row.have == before and told and b == int(row.need) - 1 and not_yet and got and P.rank(id) == 2,
		"%s: %d done before it was begun count, %d is not enough, %d is, and it is given once %s" % [Powers.R[id].n, before, b, row.need, "" if got else str([a, quiet, row, told, b, not_yet, M.row(id)])])


func counts() -> void:
	g.sky.tod = 0.25
	# the first half of Thousand Hands: forty with bare hands
	anew(); fell(39); M.begin("thousand_hands"); look()
	var one_short: bool = M.step("thousand_hands") == 0 and have("thousand_hands") == 39
	p.hot[0] = t.sword; p.sync_hands(); p.recompute(); fell(3); look()
	check(one_short and have("thousand_hands") == 39, "Thousand Hands: 39 bare-handed, and three by the sword change nothing")
	p.hot[0] = null; p.sync_hands(); p.recompute(); fell(1); look()
	check(M.step("thousand_hands") == 1 and "Hollow Post" in M.tracker()[0][1] and "Hollow Post" in M.row("thousand_hands").goal and P.rank("thousand_hands") == 0, "the fortieth: now the Hollow Post (%s)" % str(M.tracker()))
	# at night
	g.sky.tod = 0.75
	await one("moonlit_blood", func(n): g.sky.tod = 0.75; fell(n), 9)
	anew(); g.sky.tod = 0.3; fell(3); look()
	check(have("moonlit_blood") == 0, "by day nothing counts for Moonlit Blood")
	anew(); g.sky.tod = 0.75; fell(5, "", false); look()
	check(have("moonlit_blood") == 0 and have("blade_storm") == 0 and P.S().c.get("k", {}).is_empty(), "foes that fell without you count for nothing")
	g.sky.tod = 0.25
	await one("mirror_skin", func(n): for i in n: g.feel.perfect(), 11)
	await one("dragons_breath", func(n): _dragons(n), 1)
	await one("tidal_wave", func(n): fell(n, "aq"), 2)
	await one("golden_fist", func(n): p.coins += n, 41250)
	p.coins = 0
	# held once is enough, begun or not
	anew(); p.coins = 100000; look(); p.coins = 5; look(); M.begin("golden_fist"); look()
	check(P.rank("golden_fist") == 1, "Golden Fist: a hundred thousand held once, and spent, still counts")
	p.coins = 0
	# ten each with six kinds of weapon
	anew()
	var kinds := []
	for nm in ["Iron Sword", "Chipped Spear", "Rusty Longbow", "Bent Warhammer", "Hunter's Dirk", "Noble Whip", "Simple Wand", "Crude Hatchet", "Tempered Blaster"]: kinds.append(DB.make_weapon(DB.weapon_by_name(nm), 1, 0))
	var names := {}
	for w in kinds: names[M.kind_of(w)] = w
	names.erase("")
	print("   kinds of weapon tried: ", names.keys())
	check(names.size() >= 5, "the game tells kinds of weapon apart: %s" % str(names.keys()))
	M.begin("blade_storm")
	var done := 0
	for k in names.keys().slice(0, 5):
		p.hot[0] = names[k]; p.sync_hands(); p.recompute(); fell(9); look()
		if have("blade_storm") != done: check(false, "nine with one kind is not ten")
		fell(4); done += 1; look()
	check(have("blade_storm") == 5 and P.rank("blade_storm") == 0 and "5/6" in M.line("blade_storm"), "Blade Storm: ten with each of five kinds (%s)" % M.line("blade_storm"))
	p.hot[0] = null; p.sync_hands(); p.recompute(); fell(10); look()
	check(P.rank("blade_storm") == 1, "bare hands are the sixth")


func _dragons(n: int) -> void:
	var L: Array = DB.MONS.filter(func(m): return "dragon" in str(m.get("body", "")).to_lower() or "drake" in str(m.name).to_lower())
	for i in n:
		var e = g.spawn(L[0], p.x, p.z - 3.0); e.dormant = false; e.max_hp = 1.0; e.hp = 1.0
		t.blow(e)
		if e in g.enemies: g.kill(e)


## what the game has written down all along
func deeds() -> void:
	await one("wolf_pack", func(n): for i in n: g.spec.on_tame(), 2)
	await one("stone_sentinels", func(n): for i in n: _solve(), 1)
	_undo_puzzles()
	await one("living_weapon", func(n): for i in n: Forge.stat(g, "made", 1), 4)
	g.prog.forgeStats = {}
	# five whispers turned in at the Gilded Lemon
	g.lemon.S().m = {}
	await one("lemon_rush", func(n): _whispers(n), 2)
	g.lemon.S().m = {}
	# floor 15
	anew(); g.prog.best = 9; M.begin("ghost_walk"); look()
	check("9" in M.line("ghost_walk"), "Ghost Walk knows how deep you have been (%s)" % M.line("ghost_walk"))
	g.floor_n = 14; g.start_floor(); look()
	var fourteen: bool = P.rank("ghost_walk") == 0
	g.floor_n = 15; g.start_floor(); look()
	check(fourteen and P.rank("ghost_walk") == 1, "Ghost Walk: floor 14 is not enough, floor 15 is")
	hall()
	# thirty powers: nothing to begin
	anew(); g.msgs = []
	for id in Powers.IDS.filter(func(q): return not Powers.R[q].get("m", 0)).slice(0, 29): P.S().own[id] = 1
	P.touched(); look()
	var before: bool = P.rank("wild_card") == 0 and M.tracker().is_empty()
	P.S().own["wolf_pack"] = 1; P.touched(); look()
	check(before and P.rank("wild_card") == 1, "Wild Card: with the thirtieth power it learns to pick itself, and nobody had to begin it")
	check(P.S().own.size() == 31 and M.row("wild_card").goal == D.missions.wild_card.goal, "and now its page says what it was")


func _whispers(n: int) -> void:
	var L: Array = g.lemon.D.missions.filter(func(m): return str(m.goal.t) != "bring" and g.lemon.st(m.id).is_empty())
	for i in n: g.lemon.S().m[L[i].id] = {"st": "ready"}; g.lemon.turn_in(L[i].id)


var _solved: Array = []
func _solve() -> void:
	var id: String = Structs.list.map(func(q): return q.id).filter(func(q): return not g.structs.mark(q).get("puz", false))[0]
	g.structs.mark(id).puz = true; _solved.append(id)
func _undo_puzzles() -> void:
	for id in _solved: g.structs.mark(id).erase("puz")
	_solved = []


# ---------------------------------------------------------------- the floor 10 Colossus

var told := false
## one more try at it, at its last breath. False: it did not fall
func _colo(spoil: String) -> bool:
	anew(); g.floor_n = 10; g.start_floor()
	var C: Dictionary = g.extras.colo; var e = g.guard
	p.x = 22.5; p.z = 21.5
	await run_for(0.4)
	C.t = C.top; C.st = "idle"; C.cd = 99.0; e.dormant = false
	for o in g.enemies.duplicate(): if o != e: g.enemies.erase(o); o.queue_free()
	g.msgs = []
	for i in 6: t.blow(e)
	match spoil:
		"sword": p.hot[0] = t.sword; p.sync_hands(); p.recompute(); t.blow(e); p.hot[0] = null; p.sync_hands(); p.recompute()
		"ally": g.hit(e, 5.0, {"name": "ability", "elems": [], "pat": "nova"}, true)
		"bomb": var it: Dictionary = g.spec._fist_it(); it.bomb = true; g.hit(e, 5.0, it)
		"fist skill": g.feel.src_player = true; g.hit(e, 5.0, g.spec._fist_it("fire")); g.feel.src_player = false
		"power": g.hit(e, 5.0, P.item("skyfall"))
	told = said(D.words.spoiled); e.hp = 1.0; t.blow(e)
	if e in g.enemies: g.kill(e)
	look()
	return not e in g.enemies


func colossus() -> void:
	check(await _colo("") and P.rank("worldpunch") == 1 and not told, "the floor 10 Colossus, killed with nothing but bare hands: Worldpunch, with nobody to begin it")
	for how in ["fist skill", "power"]: check(await _colo(how) and P.rank("worldpunch") == 1 and not told, "%s thrown bare-handed is a bare hand too" % {"fist skill": "a technique", "power": "a power"}[how])
	for how in ["sword", "ally", "bomb"]:
		var fallen := await _colo(how)
		check(fallen and P.rank("worldpunch") == 0 and told, "%s in it, and that try is spoiled, and one line says so" % {"sword": "one blow of a sword", "ally": "an ally's blow", "bomb": "one flask"}[how])
	anew(); p.hot[0] = t.sword; p.sync_hands(); p.recompute(); g.msgs = []
	g.floor_n = 10; g.start_floor(); await run_for(0.2); t.blow(g.guard)
	check(not said(D.words.spoiled), "who comes with a sword is told nothing of it")
	hall()


# ---------------------------------------------------------------- gates

const PLAIN := {"red": false, "double": false, "mismatch": false}
## a gate opens beside you and you go in
func gate_in(rank: String, flags := PLAIN, theme := "ember_foundry") -> Dictionary:
	var q: Dictionary = g.gates.debug_spawn(rank, theme, flags)
	g.gates.enter(q); await run_for(0.2)
	return q


## its master falls: to you, or with no hand of yours in it
func master(q: Dictionary, mine := true) -> void:
	for e in g.enemies.filter(func(x): return x.has_meta("gboss")).slice(0, 1):
		p.x = e.x; p.z = e.z + 1.5; e.dormant = false; e.under = false; e.hp = 1.0; e.M = {}
		if mine: t.blow(e)
		else: e.hp = 0.0
		if e in g.enemies: g.kill(e)
	look()


func out() -> void:
	g.gates.leave(); await run_for(0.1); p.x += 60.0; await run_for(0.1)


func plains() -> void:
	g.enter_wild(); await run_for(0.3)
	p.x = g.wild.gate.x - 60.0; await run_for(0.3)


## Giant Form: the master of a B or higher
func masters() -> void:
	await plains(); anew(); M.begin("giant_form")
	var q := await gate_in("C"); master(q); check(q.state == "cleared" and P.rank("giant_form") == 0, "a rank C master is not enough for Giant Form"); await out()
	q = await gate_in("B"); master(q, false); check(q.state == "cleared" and P.rank("giant_form") == 0, "a rank B master somebody else brought down is not yours"); await out()
	q = await gate_in("B"); master(q); check(P.rank("giant_form") == 1, "a rank B master brought down by you: Giant Form"); await out()
	# two masters in one hall: a hand in either is enough
	anew(); M.begin("giant_form")
	q = g.gates.merge(g.gates.debug_spawn("B", "rootwarren", PLAIN), g.gates.debug_spawn("B", "ember_foundry", PLAIN))
	g.gates.enter(q); await run_for(0.2)
	var two: int = g.enemies.filter(func(x): return x.has_meta("gboss")).size()
	master(q); var first: bool = q.state != "cleared" and P.rank("giant_form") == 0
	master(q, false); check(first and q.state == "cleared" and P.rank("giant_form") == 1, "%d masters: the gate counts when the second is down, if either was yours (%s %s %d)" % [two, str(first), q.get("state", "?"), P.rank("giant_form")])
	# a character who did it before there were missions
	P.S().own.erase("giant_form"); P.S().c = {}; P.S().m = {}; M._own = null; look()
	check(have("giant_form") == 1, "a rank B gate you cleared before there were missions is found in the gates' own book")
	hall()


## Black Sun: red or double
func red() -> void:
	await plains(); anew(); M.begin("black_sun")
	var q := await gate_in("E", PLAIN); master(q); check(P.rank("black_sun") == 0, "an ordinary gate is not enough for Black Sun"); await out()
	q = await gate_in("E", {"red": true, "double": false, "mismatch": false}); master(q); check(P.rank("black_sun") == 1, "a red gate: Black Sun"); await out()
	anew(); q = await gate_in("E", {"red": false, "double": true, "mismatch": false}); master(q); look(); M.begin("black_sun"); look()
	check(P.rank("black_sun") == 1, "a double dungeon cleared before you ever heard of it: Black Sun at once")
	hall()


## one potion, to the last drop
func potion() -> void:
	p.potions = 3; p.hp = 1.0; p.pot_cd = 0.0; p.drink_potion(g); await run_for(1.0, func(): return p.drink_t <= 0.0)


## Time Break: from walking in to the clear, not a drop and not a fall
func time() -> void:
	await plains(); anew(); M.begin("time_break")
	var q := await gate_in("D"); master(q); check(P.rank("time_break") == 0, "a rank D gate is not enough for Time Break"); await out()
	q = await gate_in("C"); await potion(); look()
	check(p.potions == 2 and said("Time Break"), "a potion drunk behind the gate: one line says it no longer counts")
	await out(); g.gates.enter(q); await run_for(0.2); g.msgs = []; look()
	check(not said("Time Break"), "said once, not again on the way back in")
	master(q); check(q.state == "cleared" and P.rank("time_break") == 0, "out and in again washes nothing off"); await out()
	q = await gate_in("C"); var pid: String = g.lemon.D.potions[0].id; g.lemon.S().bag[pid] = 1; g.lemon.drink_cd = 0.0; g.lemon.drink(pid); look()
	master(q); check(P.rank("time_break") == 0, "a lemonade is a drink too"); await out()
	CombatFeel.D().death.s = 0.0   # (no slow fall here: --feeltest walks through one)
	q = await gate_in("C"); p.hp = 0.0; await run_for(0.1, Callable(), false)
	check(g.in_town, "a fall behind the gate, and you wake in Aldmoor")
	g.enter_wild(); await run_for(0.2); q.state = "open"; g.gates.enter(q); await run_for(0.2); master(q)
	check(q.state == "cleared" and P.rank("time_break") == 0, "that gate no longer counts either"); await out()
	await potion(); q = await gate_in("C"); await out(); g.gates.enter(q); await run_for(0.2); master(q)
	check(P.rank("time_break") == 1, "a potion before the gate is no matter: a rank C gate walked through dry is Time Break")
	hall()


## Limit Break: four at rank 5, then a rank A with four equipped
func limit() -> void:
	await plains(); anew(); M.begin("limit_break")
	for id in ["skyfall", "iron_blood", "stonebreaker"]: P.S().own[id] = 5
	look(); check(M.step("limit_break") == 0 and "3/4" in M.line("limit_break"), "Limit Break: three of four at rank 5 (%s)" % M.line("limit_break"))
	P.S().own["mirror_skin"] = 5; look(); check(M.step("limit_break") == 1 and P.rank("limit_break") == 0, "the fourth: now the gate (%s)" % M.line("limit_break"))
	P.S().eq = ["skyfall", "iron_blood", "stonebreaker", null]; P.touched()
	var q := await gate_in("A"); master(q); check(P.rank("limit_break") == 0, "a rank A gate with three equipped does not count"); await out()
	P.S().eq[3] = "mirror_skin"; P.touched()
	q = await gate_in("B"); master(q); check(P.rank("limit_break") == 0, "nor a rank B with four"); await out()
	q = await gate_in("A"); master(q); check(P.rank("limit_break") == 1, "a rank A gate with four equipped: Limit Break")
	hall()


# ---------------------------------------------------------------- out in the world: rain, the saddle, a Titan

func wild() -> void:
	g.enter_wild(); await run_for(0.3)
	p.x = g.wild.gate.x - 60.0; g.sky.tod = 0.25; await run_for(0.3)
	g.sky.force_wx = "rain"; await run_for(12.0)
	check(M.raining(), "it rains")
	var L: Array = DB.MONS.filter(func(x): return x.get("body", "") == "goblin" and not x.get("boss", false))
	await one("stormheart", func(n): fell(n, "alpha"), 1)
	anew(); fell(2); look(); check(have("stormheart") == 0, "ordinary foes in the rain count for nothing")
	var h: Array = Aldmoor.LOW_HOUSES[0]; var o: Vector2 = g.low_origin() if g.has_method("low_origin") else Vector2(3160, 3200)
	var was := Vector2(p.x, p.z); p.x = o.x + h[0] + h[2] / 2.0; p.z = o.y + h[1] + h[3] / 2.0; await run_for(1.5)
	check(not M.raining(), "under a roof it does not rain on you")
	p.x = was.x; p.z = was.y
	g.sky.force_wx = "snow"; await run_for(12.0); check(not M.raining(), "snow is not rain")
	g.sky.force_wx = "clear"; await run_for(1.0)
	# fifteen from the saddle
	anew(); fell(2); look(); var on_foot := have("riders_fury")
	var w: Dictionary = g.mounts.spawn_near("horse", 1.6); g.mounts.mount(w, false); await run_for(0.2)
	check(on_foot == 0 and g.mounts.riding(), "in the saddle; what fell on foot does not count")
	fell(14); look(); M.begin("riders_fury"); look(); var fourteen: bool = P.rank("riders_fury") == 0 and "14/15" in M.tracker()[0][1]
	fell(1); look(); check(fourteen and P.rank("riders_fury") == 1, "Rider's Fury: fourteen from the saddle, and the fifteenth")
	g.mounts.dismount(true)
	# a wild horse kept in balance
	anew(); g.mounts.mount(g.mounts.spawn_near("horse", 1.6), true); g.mounts.tame_done(); look()
	check(have("wolf_pack") == 1, "a horse you stayed on is one creature tamed"); g.mounts.dismount(true)
	# something out of a pond
	anew(); fell(1); var e = g.myth.aqua_spawn(Myth.AQK.keys()[0], p.x + 2.0, p.z, 1); e.hp = 1.0; e.under = false; t.blow(e); if e in g.enemies: g.kill(e)
	look(); check(have("tidal_wave") == 1, "a pond's own monster counts for Tidal Wave, a goblin does not")
	# a Titan
	anew(); M.begin("titans_heart")
	var T: Dictionary = Realms.TITANS[0]; p.x = T.x + 12.0; p.z = T.z; await run_for(0.5)
	g.realm_world.titan_start(T); e = g.realm_world.fight.boss
	e.hp = 0.0; g.kill(e); look()
	var none: bool = P.rank("titans_heart") == 0
	g.realm_world.fight = {}; t.no_foes(); g.realm_world.titan_start(T); e = g.realm_world.fight.boss
	p.x = e.x; p.z = e.z + 2.0; e.dormant = false; e.under = false; e.hp = 1.0; t.blow(e); if e in g.enemies: g.kill(e)
	look(); check(none and P.rank("titans_heart") == 1, "Titan's Heart: not when %s falls without you, but with your hand in it (%s, %d)" % [T.name, str(none), have("titans_heart")])
	g.realm_world.fight = {}
	hall()


# ---------------------------------------------------------------- who and what begins them

## every place where somebody could be spoken to round here
func spots() -> Array:
	var A: Array = []
	for s in (g.town.stations + g.people.list if g.in_town else g.realm_world.stations + g.roads.stations + g.transport.spots): A.append(Vector2(s.x, s.z))
	for k in Interiors.houses: for H in Interiors.houses[k]: for v in H.res: A.append(Vector2(v.x, v.z))
	return A


## stand where they can be spoken to: on free ground, a step or two from them
func stand_by(key: String) -> bool:
	var was := Vector2(p.x, p.z)
	for c: Vector2 in spots():
		p.x = c.x; p.z = c.y; var tt = g.talk_target()
		if tt == null or tt.key != key: continue
		for r in [0.0, 1.0, 1.6, 2.2]:
			for i in 12:
				p.x = tt.x + cos(i * TAU / 12.0) * r; p.z = tt.z + sin(i * TAU / 12.0) * r
				if g.dun.collide(p.x, p.z, p.RADIUS) or (r > 0.0 and g.dun.seg_wall(p.x, p.z, tt.x, tt.z)): continue
				var q = g.talk_target()
				if q != null and q.key == key: return true
	p.x = was.x; p.z = was.y
	return false


const PLACES := {   # where each of them is to be found, roughly
	"shop:tw2:alch": Vector2(3305, 3128), "guild:cindergate": Vector2(3200, 5300), "home:frosthelm:3": Vector2(3200, 1100), "low:1": Vector2(3146, 3200),
	"n:Sister Pell": Vector2(3123, 3200), "shop:tw1:inn": Vector2(3201, 3033), "post:aldmoor": Vector2(3168.5, 3204)}


func people() -> void:
	g.enter_town(false); await run_for(1.0)
	anew(); g.sky.tod = 8.2 / 24.0   # past two in the afternoon, on a day that has Rosa at her bar and not on an errand
	var F: Array = g.people.list; var rosa: Dictionary = F.filter(func(f): return f.fid == "rosa")[0]
	while g.people.plan(rosa, g.people.day(), 14.0).at != "tavern": g.sky.dayn += 1
	for f in F: f.hr = 14; f.plan = g.people.plan(f, g.people.day(), 14.0); g.people.settle(f)
	var rows: Array = D.missions.keys().filter(func(id): return D.missions[id].has("by"))
	rows.sort_custom(func(a, b): return int(PLACES.has(D.missions[a].by)) < int(PLACES.has(D.missions[b].by)))
	for id in rows:
		var m: Dictionary = D.missions[id]; var key: String = m.by
		if PLACES.has(key):
			if g.in_town: g.enter_wild()
			p.x = PLACES[key].x; p.z = PLACES[key].y; g.sky.tod = 0.25
			await run_for(6.0, func(): return stand_by(key))
		var found := stand_by(key)
		check(found, "%s: %s can be spoken to, %s" % [Powers.R[id].n, m.who, m.at])
		if not found: continue
		var mark: bool = M.knows(key)
		g.talk_open()
		var chip: Array = g.talk_ui.chips.get_children().filter(func(b): return b is Button and not b.is_queued_for_deletion() and b.text == m.ask)
		if chip.is_empty(): check(false, "%s has nothing to say about it" % m.who); g.talk_ui.close(); continue
		chip[0].pressed.emit()
		var heard: String = g.talk_ui.chat.get_parsed_text()
		var told: bool = str(m.say).left(60) in heard and M.begun(id) and not M.knows(key)
		g.talk_ui.send(m.ask)
		var again: bool = "As I said" in g.talk_ui.chat.get_parsed_text()
		g.talk_ui.close(); await run_for(0.3)
		var T: Array = M.tracker().map(func(l): return l[0])
		check(mark and told and again and Powers.R[id].n in T and T.size() <= 2 and M.row(id).story == m.say, "%s: asked and told; it is in the tracker, and asked again they say it short" % Powers.R[id].n)
	# done before you ever heard of it: they say so, and it is yours
	anew(); g.enter_town(false); await run_for(0.5)
	P.S().c.mirror_skin = 30; stand_by("n:Osric Mailwright"); g.talk_open(); g.talk_ui.send("what do you know about powers?")
	var word: String = g.talk_ui.chat.get_parsed_text(); g.talk_ui.close(); await run_for(0.2)
	check(str(D.missions.mirror_skin.done).left(30) in word and P.rank("mirror_skin") == 1 and M.ask("n:Osric Mailwright") == "", "already done: he says so, it is yours at once, and he has nothing more to tell")
	hall()


func signs() -> void:
	anew()
	for k in D.signs:
		if k == "_doc": continue
		var s: Dictionary = D.signs[k]; var id: String = s.m
		if s.at == "town":
			if not g.in_town: g.enter_town(false)
			await run_for(0.4)
		else:
			if not g.in_wild: g.enter_wild()
			p.x = s.x; p.z = s.z + 6.0; await run_for(6.0, func(): return M._signs.has(k)); await run_for(0.5)
		var ok := false
		for r in [1.0, 1.5, 1.9]:
			for i in 12:
				if ok: break
				p.x = s.x + cos(i * TAU / 12.0) * r; p.z = s.z + sin(i * TAU / 12.0) * r
				var st = M.near_station()
				ok = not g.dun.collide(p.x, p.z, p.RADIUS) and st != null and st.key == "pw:" + k and (not g.in_town or g.town.near_station() == null)
		check(ok, "%s: you can stand before it and read it" % s.who)
		if not ok: continue
		g.interact()
		var open: bool = g.stations.visible and g.stations.mode == "story" and g.story.dlg.get("key", "") == "pw:" + k
		var words: String = "\n".join(g.story.dlg.get("lines", []))
		if M.secret(id): check(open and not M.begun(id) and P.rank(id) == 0 and not Powers.R[id].n in words and not D.missions[id].goal in words, "%s: only a hint" % s.who)
		else: check(open and M.begun(id) and M._row(id, "goal") in words, "%s: its words, and what it asks for" % s.who)
		g.stations.close(); await run_for(0.3)
		if not M.secret(id): check(M.tracker().any(func(l): return l[0] == Powers.R[id].n), "and it is in the tracker")
	hall()


# ---------------------------------------------------------------- the two fights

## stand up to whoever fights you and hit back at your weapon's pace, never dodging. [won, seconds, share of your health it cost]
func slug(secs: float, busy := 0.55) -> Array:
	var cost := 0.0; var s := 0.0; var cd: float = p.w_cd(p.weapons[0]) / busy; var next := 0.5
	var arm := 2.2 if Final.REACH.has(p.weapons[0].pat) else 15.0   # (a bow or a wand strikes from where you stand)
	while s < secs and M.foe != null and M.fight.ph != "off":
		var e = M.foe; var h: float = p.hp
		p.yaw = atan2(-(e.x - p.x), -(e.z - p.z)); p.pitch = 0.0
		var d := Vector2(e.x - p.x, e.z - p.z)
		if d.length() > 1.5 and arm < 3.0: var v := d.normalized() * minf(3.0 * DT, d.length() - 1.4); g.dun.move(p, v.x, v.y, p.RADIUS)
		if M.fight.ph == "on" and s >= next and d.length() < arm: t.blow(e); next = s + cd
		h = p.hp
		g._process(DT); s += DT
		cost += maxf(0.0, h - p.hp) / p.max_hp
		if p.hp < p.max_hp * 0.35 and not M.fight.is_empty() and M.fight.ph == "on": p.hp = p.max_hp
		if fmod(s, 0.2) < DT: await get_tree().process_frame
	return [M.foe != null and M.done(M.fight.id) or (M.n(M.fight.id if not M.fight.is_empty() else "") > 0), s, cost]


func sergeant() -> void:
	var s: Dictionary = D.signs.hollow
	g.enter_wild(); p.x = s.x + 1.4; p.z = s.z; g.sky.tod = 0.3
	await run_for(6.0, func(): return M._signs.has("hollow"))
	p.x = s.x + 1.4; p.z = s.z; anew(); p.x = s.x + 1.4; p.z = s.z
	M.begin("thousand_hands"); look()
	g.interact(); check(not g.story.dlg.opts.any(func(o): return o[0] == D.words.knock), "nobody comes to a knock before the fortieth"); g.stations.close()
	g.spec.S().c.ukill = 40; look()
	p.hot[0] = t.sword; p.sync_hands(); p.recompute(); g.interact(); g.story.dlg.opts[0][1].call()
	check(M.foe == null and said("holding"), "nor to a hand that is holding a sword")
	p.hot[0] = null; p.sync_hands(); p.recompute(); g.interact()
	check(g.story.dlg.opts[0][0] == D.words.knock, "now you may knock"); g.story.dlg.opts[0][1].call()
	check(M.foe != null and M.fight.ph == "come" and not M.foe in g.enemies and M.foe.m.name == "Sergeant Ketteridge", "she comes: not a foe on the way")
	var far: float = Vector2(M.foe.x - p.x, M.foe.z - p.z).length()
	await run_for(20.0, func(): return M.fight.ph == "up")
	check(M.fight.ph == "up" and Vector2(M.foe.x - p.x, M.foe.z - p.z).length() < 4.5 and far > 7.0, "she walks up to you (%.1f m, then %.1f)" % [far, Vector2(M.foe.x - p.x, M.foe.z - p.z).length()])
	await run_for(3.0, func(): return M.fight.ph == "on")
	check(M.fight.ph == "on" and M.foe in g.enemies and M.tracker()[0][1] == D.missions.thousand_hands.tr_now, "and it begins")
	# a sword in it: she stops
	p.hot[0] = t.sword; p.sync_hands(); p.recompute(); t.blow(M.foe)
	check(M.fight.ph == "off" and not M.foe in g.enemies and said("not your hand") and P.rank("thousand_hands") == 0, "one blow of a sword, and she lowers her hands")
	p.hot[0] = null; p.sync_hands(); p.recompute()
	check(M.near_station() == null, "no knocking while she goes home")
	await run_for(30.0, func(): return M.foe == null)
	check(M.foe == null and M.near_station() != null, "home again; the post can be knocked at")
	# you lose: nothing but the round
	M.knock(); await run_for(20.0, func(): return M.fight.ph == "on"); p.hp = 2.0
	for i in 40: if M.fight.ph == "on": p.hurt_by(M.foe.dmg, "", M.foe); p.inv = 0.0
	check(M.fight.ph == "off" and p.hp >= 1.0 and g.in_wild and int(M.n("thousand_hands")) == 0, "her last blow stops short: you lose the round, not your life (%.0f health left)" % p.hp)
	p.hp = p.max_hp; await run_for(30.0, func(): return M.foe == null)
	# and you win
	M.knock(); await run_for(20.0, func(): return M.fight.ph == "on")
	var kills: int = p.kills; var xp: int = P.purse()
	var r := await slug(90.0)
	look(); print("   sergeant: ", r)
	check(P.rank("thousand_hands") == 1 and p.kills == kills and r[1] > 12.0 and r[1] < 75.0, "standing toe to toe, bare-handed: Thousand Hands after %.0f s, at the cost of %.0f%% of your health, and nobody died" % [r[1], r[2] * 100.0])
	await run_for(30.0, func(): return M.foe == null)
	hall()


func shadow() -> void:
	g.enter_wild(); var s: Dictionary = D.signs.market; var at := Vector2(s.x, s.z) + Vector2(sin(s.yaw), cos(s.yaw)) * 2.0   # you stand before the stone
	p.x = at.x; p.z = at.y; g.sky.tod = 0.4; g.sky.force_wx = "clear"
	await run_for(8.0, func(): return M._signs.has("market")); await run_for(1.0)
	p.x = at.x; p.z = at.y; anew(false); p.x = at.x; p.z = at.y
	g.wild_spawn_t = 1e9; M.begin("shadow_twin"); g.sky.tod = 0.4; await run_for(1.0)
	check(M.foe == null, "by day your shadow lies where it should")
	var e0 = t.foe(6.0); e0.aggro = true; g.sky.tod = 0.7; await run_for(0.6)
	check(M.foe == null, "nor does it get up while something is after you")
	t.no_foes(); await run_for(1.0, func(): return M.foe != null)
	check(M.foe != null and M.fight.id == "shadow_twin" and said("Your shadow gets up"), "after dark, at the heart of a ruin, it gets up")
	if M.foe == null: hall(); return
	var d: float = Vector2(M.foe.x - p.x, M.foe.z - p.z).length()
	check(d > 3.5 and d < 9.0 and not g.dun.collide(M.foe.x, M.foe.z, 0.3), "a few steps off, on open ground (%.1f m)" % d)
	await run_for(3.0, func(): return M.fight.ph == "on")
	check(M.fight.ph == "on" and M.foe.dmg > 0.0 and M.foe.m.name == "Your Shadow", "and fights")
	e0 = t.foe(7.0); e0.aggro = false; await run_for(2.0); check(not e0.aggro, "one against one: another foe seven steps off takes no notice")
	g.enemies.erase(e0); e0.queue_free()
	# you leave: it is gone, and not back tonight
	p.x += 45.0; await run_for(0.3); check(M.fight.is_empty() or M.fight.ph == "off", "leave it, and it lies down")
	await run_for(2.5); p.x = at.x; p.z = at.y; await run_for(1.0)
	check(M.foe == null and "tomorrow" in M.line("shadow_twin"), "it does not get up twice in one night (%s)" % M.line("shadow_twin"))
	g.sky.dayn += 1; await run_for(1.0, func(): return M.foe != null)
	check(M.foe != null, "the next night it does")
	await run_for(3.0, func(): return M.fight.ph == "on")
	g.sky.tod = 0.02; g.sky.dayn += 1; await run_for(0.2); check(M.fight.ph == "off", "and at dawn it lies down")
	await run_for(2.5); g.sky.tod = 0.7; await run_for(1.0, func(): return M.foe != null); await run_for(3.0, func(): return M.fight.ph == "on")
	# no blow of it takes more than a quarter
	p.hp = p.max_hp; p.inv = 0.0; p.hurt_by(1e6, "", M.foe); var left: float = p.hp / p.max_hp; p.hp = p.max_hp
	check(absf(left - 0.75) < 0.01, "no blow of it takes more than a quarter of your health (%.2f left)" % left)
	var kills: int = p.kills; var r := await slug(90.0, 0.5)
	look(); print("   shadow: ", r)
	check(P.rank("shadow_twin") == 1 and p.kills == kills and r[1] > 12.0 and r[1] < 75.0, "beaten with your own weapon: Shadow Twin after %.0f s, at the cost of %.0f%% of your health for one who never dodged" % [r[1], r[2] * 100.0])
	await run_for(2.5); check(M.foe == null, "and it is gone")
	# whatever you carry, it fights the way that is used: every weapon there is has one of the four tables
	var ways := {}
	for w in DB.WEAPONS + [null]: p.hot[0] = DB.make_weapon(w, 1, 0) if w != null else null; p.sync_hands(); ways[M._way("shadow_twin")] = str(w.name) if w != null else "bare hands"
	check(ways.size() == 4 and ways.keys().all(func(k): return FileAccess.file_exists("res://data/foes/knight.%s.json" % k)), "a way of fighting for every weapon you may hold: %s" % str(ways))
	for q in [["Rusty Longbow", "shade_bow"], ["Simple Wand", "shade_cast"]]:
		anew(); p.x = at.x; p.z = at.y; p.hot[0] = DB.make_weapon(DB.weapon_by_name(q[0]), 1, 0); p.sync_hands(); p.recompute()
		g.sky.tod = 0.7; M.begin("shadow_twin"); await run_for(5.0, func(): return M.fight.get("ph", "") == "on")
		var far := false; var side := [0.0]
		for i in 40:   # (now and then it only stabs for a while)
			p.hp = p.max_hp; p.x = at.x; p.z = at.y
			await run_for(1.0, func(): side[0] = maxf(side[0], M.foe.look._aim); return p.hp < p.max_hp)
			if p.hp < p.max_hp and Vector2(M.foe.x, M.foe.z).distance_to(at) > 3.0: far = true; break
		check(M.foe.gear == q[1] and far and (side[0] > 0.5) == (q[1] == "shade_bow"), "with a %s in your hand it strikes you from afar%s" % [q[0], ", side-on, the bow toward you" if side[0] > 0.5 else ""])
		M._gone()
	g.wild_spawn_t = 0.0; hall()


## only when asked for (PM=levels), for tuning: how long both fights last and what they cost, at other levels
func levels() -> void:
	g.enter_wild(); g.sky.force_wx = "clear"; var s: Dictionary = D.signs.hollow; var L0: float = Skills.sk(g).L
	for lv in [1, 30, 60]:
		Skills.sk(g).L = lv
		for nm in ["", "Iron Sword", "Rusty Longbow", "Simple Wand"]:
			var id := "thousand_hands" if nm == "" else "shadow_twin"
			p.x = s.x + 1.4; p.z = s.z; anew(); p.x = s.x + 1.4; p.z = s.z; g.sky.tod = 0.7
			if nm != "": p.hot[0] = DB.make_weapon(DB.weapon_by_name(nm), lv, 0)
			p.sync_hands(); p.recompute(); p.hp = p.max_hp
			M._raise(id, "x", D.master.look, Vector2(p.x + 4.0, p.z)); await run_for(4.0, func(): return M.fight.get("ph", "") != "up")
			var hp: float = M.foe.max_hp; var r := await slug(120.0)
			print("   level %d %s %s: %.0f s, cost %.1f x your %.0f health, its health %.0f, a blow of yours %.1f, of it %.1f, %s" % [lv, id, nm, r[1], r[2], p.max_hp, hp, P.base(), M.foe.dmg if M.foe != null else 0.0, str(g.strikes.stat) if g.get("strikes") != null else "the old way"])
			if M.foe != null and M.fight.ph != "off": M._over("left")
			M._gone()
	Skills.sk(g).L = L0; hall()


# ---------------------------------------------------------------- saves

func saves() -> void:
	anew(); fell(3); g.sky.tod = 0.75; fell(4); for i in 2: M.on_dodge()
	M.begin("moonlit_blood"); M.begin("mirror_skin"); look()
	var c: Dictionary = P.S().c.duplicate(true); var T: Array = M.tracker().duplicate(true)
	g.save_now(); g.prog.powers = {}
	g.continue_game(5); for i in 3: await get_tree().process_frame
	p = g.player; t.p = p; look()
	check(have("moonlit_blood") == 4 and have("mirror_skin") == 2 and M.begun("moonlit_blood") and str(M.tracker()) == str(T), "saved and loaded: what counts, what is begun, and the tracker as it was (%s)" % str(M.tracker()))
	g.prog.erase("powers"); g.save_now(); g.continue_game(5); for i in 3: await get_tree().process_frame
	p = g.player; t.p = p; look()
	check(P.S().m.is_empty() and M.tracker().is_empty() and have("moonlit_blood") == 0 and M.row("moonlit_blood").need == 25, "a save from before has none of it, and nothing is wrong with that")
	hall()
