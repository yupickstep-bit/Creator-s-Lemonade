extends Node
## Monsters that fight by a table of their own (scripts/strikes.gd, scripts/foe_mind.gd, data/foes): what an attack may
## be chosen for, that it hurts only in its active moment, what stops it, how a monster notices you, loses you and goes
## home, what it does about what it sees, its hidden poise bar, a boss's second phase, taking turns. Run: -- --striketest
const Foe := preload("res://tests/foemon.gd")
var g
var p
var fails := 0
const DT := 1.0 / 60.0
const MID := Vector2(22, 22)   # the middle of an open hall 40 m wide, a wall 8 m east of it


func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok: fails += 1


func clear_foes() -> void:
	for e in g.enemies.duplicate():
		g.enemies.erase(e); e.queue_free()
	for h in g.hazards.duplicate():
		if h.get("mesh") != null: h.mesh.queue_free()
		g.hazards.erase(h)
	g.strikes.force = ""
	p.x = MID.x; p.z = MID.y; p.yaw = 0.0; p.inv = 0.0; p.dash_t = -1.0; p.roll_t = -1.0; p.drink_t = 0.0
	p.max_hp = 1e6; p.hp = 1e6
	g.strikes.pv = Vector2.ZERO; g.strikes._lp = Vector2.INF
	g.feel.dodge_cd = 99.0   # no perfect dodge: its slow motion belongs to feeltest


## a Knight dist metres before you (or at a spot), turned to you. awake: it is after you, its clock run out
func foe(dist: float, awake := true, at := Vector2.INF, turn := 0.0):
	var L: Array = DB.MONS.filter(func(x): return x.get("body", "") == "knight" and not x.get("boss", false) and not x.get("elder", false))
	var c := at if at != Vector2.INF else Vector2(p.x - sin(p.yaw) * dist, p.z - cos(p.yaw) * dist)
	var e = g.spawn(L[0], c.x, c.y)
	e.x = c.x; e.z = c.y
	e.dormant = false; e.yaw = atan2(p.x - e.x, p.z - e.z) + turn; e.yaw_v = 0.0; e.no_token = false
	g.strikes.ask(e)
	e.max_hp = 1e5; e.hp = 1e5
	if awake:
		e.aggro = true
		g.mind.sense(e, 0.0, dist, true)
		e.cd = 0.0
	return e


## one step of the fight's own clock, without the rest of the game (so a slow machine changes nothing)
func step() -> void:
	g.time += DT
	p.inv = maxf(0.0, p.inv - DT); p.dash_t -= DT
	g.strikes.tick(DT); g.mind.tick(DT)
	for e in g.enemies: e.tick(DT, g)
	g._tick_hazards(DT)


## run for a while; meddle(t, e) each step. Gives when you were hurt, how much, when its attacks began (name, time, windup)
func run(e, secs: float, meddle := Callable()) -> Dictionary:
	var R := {"at": [], "lost": 0.0, "near": 99.0, "begun": []}
	var t := 0.0; var was: Dictionary = {}; var t0 := 99.0
	while t < secs:
		var h0: float = p.hp
		if meddle.is_valid(): meddle.call(t, e)
		step()
		t += DT
		if e.sk_ph > 0 and (was != e.sk or e.sk_t < t0): R.begun.append([str(e.sk.name), t, e.sk_T, e.sk_act])
		was = e.sk; t0 = e.sk_t if e.sk_ph > 0 else 99.0
		if p.hp < h0 - 0.0001: R.at.append(t); R.lost += h0 - p.hp
		R.near = minf(R.near, Vector2(e.x - p.x, e.z - p.z).length())
	return R


func names(O: Array) -> Array: return O.map(func(o): return str(o[1].name))


func _ready() -> void:
	g = get_parent()
	await get_tree().process_frame
	Saves.delete_slot(5)
	g.new_game(5)
	for i in 2: await get_tree().process_frame
	p = g.player
	if g.talk_ui: g.talk_ui.no_intros = true
	g.leave_town(3)
	for i in 3: await get_tree().process_frame
	g.set_process(false); g.set_physics_process(false)
	var wall: Array = []
	for z in range(12, 34): wall.append(Vector2i(30, z))
	g.dun.custom(44, Rect2i(2, 2, 40, 40), wall, Vector2i(41, 41))
	clear_foes()
	seed(7)
	tables(); everyone(); led(); numbers(); choosing(); landing(); stopped(); combos(); pauses()
	senses(); losing(); answers(); poise(); phases(); pack(); fair(); potion(); off()
	print("STRIKETEST %s (%d failed)" % ["OK" if fails == 0 else "FAILED", fails])
	get_tree().quit(1 if fails > 0 else 0)


# ---------------------------------------------------------------- the tables themselves

## every table as the game reads it (its own rows and what it takes over from another), on the body that fights by it.
## FOES=rat,big_orc: only these
func tables() -> void:
	var only := OS.get_environment("FOES").split(",", false)
	for f in DirAccess.get_files_at(Strikes.DIR):
		f = f.trim_suffix(".json")
		if f.begins_with("_") or not (only.is_empty() or f in only): continue
		var R := Strikes.table(f)
		if R.is_empty(): check(Strikes._read(Strikes.DIR + f + ".json").get("on", true) == false, "%s: a table" % f); continue
		if R.has("grown"): R = Strikes.lord_of(R, str(R.grown), 3.0)   # an ordinary body's table, grown: as its Titan fights by it
		var bad: Array = []; var uses := {}; var phases: bool = R.has("phase")
		for q in R.attacks:
			for k in ["name", "range", "windup", "active", "recovery", "damage", "poise", "weight"]: if not q.has(k): bad.append("%s has no %s" % [q.get("name", "?"), k])
			for u in q.get("use", []): uses[u] = true
			for n in q.get("next", []): if Strikes.find(R, str(n[0])).is_empty(): bad.append("%s goes on to %s, which isn't there" % [q.name, n[0]])
			if float(q.get("windup", 0.0)) < 0.35: bad.append("%s: %.2f s is no visible wind-up" % [q.name, q.windup])
			if q.get("armor", false) and (float(q.windup) < 0.9 or float(q.recovery) < 1.2): bad.append("%s: a heavy blow needs 0.9 s before and 1.2 s after" % q.name)
			if int(q.get("phase", 1)) > 1 and not phases: bad.append("%s waits for a second phase that never comes" % q.name)
			if q.has("kind") and not StrikeKinds.mine(q) and not str(q.kind) in ["pound", "cast", "none"]: bad.append("%s: no such kind as %s" % [q.name, q.kind])
			for k in ["cue", "snd"]: if q.has(k) and str(q[k]) != "" and not SoundBank.has("fight", str(q[k])): bad.append("%s: no sound called %s" % [q.name, q[k]])
		check(bad.is_empty(), "%s: every attack is whole %s" % [f, bad if not bad.is_empty() else ""])
		var most := 0.0; var hole := -1.0   # somewhere in front of it where nothing fits, and it could only stand and look
		var first: Array = R.attacks.filter(func(q): return float(q.get("weight", 1.0)) > 0.0 and int(q.get("phase", 1)) < 2 and not q.get("angle", 50.0) is Array)
		for q in first: most = maxf(most, float(q.range[1]))
		for i in int(most / 0.05):
			if hole < 0.0 and not first.any(func(q): return i * 0.05 >= float(q.range[0]) and i * 0.05 <= float(q.range[1])): hole = i * 0.05
		check(hole < 0.0, "%s: something fits at every distance up to %.1f m%s" % [f, most, "" if hole < 0.0 else ", but nothing at %.2f" % hole])
		check(R.attacks.size() >= 5 and uses.has_all(["quick", "delayed", "around"]) and (uses.has("gap") or uses.has("ranged")), "%s: a quick one, a delayed one, one behind it and one for whoever keeps away %s" % [f, uses.keys()])
		if phases: check(R.attacks.filter(func(q): return int(q.get("phase", 1)) > 1).size() >= 2, "%s: two new attacks when it is half beaten" % f)
		# whoever fights by it: finds it, and has every movement in it
		clear_foes()
		var e = Foe.put(g, Foe.who(g, f), p.x + 4.0, p.z, 5)
		if e == null:   # only what others build on
			check(Array(DirAccess.get_files_at(Strikes.DIR)).any(func(o): return Strikes._read(Strikes.DIR + o).get("like", "") == f), "%s: somebody fights by it" % f)
			continue
		check(e.sk_on == 1 and e.pz_max > 0.0 and e.sk_row.attacks.size() == R.attacks.size(), "%s: %s fights by it" % [f, e.m.get("name", "?")])
		var lost: Array = R.attacks.filter(func(q): return e.look == null or not e.look._has(Strikes.clip_of(q)[0])).map(func(q): return "%s (%s)" % [q.name, Strikes.clip_of(q)[0]])
		check(lost.is_empty(), "%s: its body has every movement %s" % [f, lost if not lost.is_empty() else ""])
	clear_foes()


# ---------------------------------------------------------------- nobody is forgotten

## every place in scripts/ that sets a monster down (file:function). A new one: write it here, let comes() know what comes there
## if it isn't a monster of the lists in it, and give that a table in data/foes
const PLACES := """divinity:_boss divinity:_rit_tick enemy:_spawner_tick extras:add_spawner extras:colo_floor extras:rush_tick game:enter_cave game:start_floor game:summon game:wild_tick
	gates:_adds gates:_break_spawn gates:_mon lemonade:_hunt myth:aqua_spawn myth:cave_tick myth:creative_act orrin:_burrow orrin:boss places:_ruin_start power_missions:_raise
	quests:_bounties realm_world:_wspawn realm_world:dun_start roads:_mon roads:bandit roads:soldier shattered:levi_spawn shattered:native shattered:vb_spawn
	spec:start story:_duel structs:_floor structs:_realm_floor vast:_rise_bones wyrm:_fight_tick wyrm:_gods_tick wyrm:pull wyrm:start_fight yorn_beasts:_spawn yorn_troops:_turn_on"""
## who has no table of attacks, and why
const NONE := {"spawner": "a portal in a wall: it only lets others out", "cocoon": "it lies there until it hatches", "colo": "the Colossus: a controller of its own moves it and strikes (extras.gd)",
	"aq": "whatever swims keeps to its water (Enemy._aqua)"}


## everything a place can set down that has a definition of its own (the rest are ordinary bodies under other names, sizes and marks)
func comes() -> Array:
	var L: Array = DB.MONS + DB.BOSSES.map(func(m): return m.merged({"name": str(m.name) + ", Rush Champion"}, true))
	for b in DB.BODY.keys() + DB.WEAK.keys(): L.append(Foe.mon(g, b + "+lord", 8))
	for k in Realms.K.values(): if k.has("boss"): L.append(DB.BOSSES[int(k.boss.b) % DB.BOSSES.size()].merged({"name": k.boss.name, "s": 3.6}, true))   # a realm dungeon's master
	for T in g.gates.TH.themes:
		L.append_array([g.gates.boss_def(T.id), g.gates.echo_def(T.id)])
		for m in DB.MONS: if not m.get("boss", false): L.append(g.gates.gate_look(T, m))
	for T in Realms.TITANS: L.append(RealmWorld.titan_def(T))
	for k in ["goblin", "orc", "dragon", "devil"]: L.append(RealmWorld.lair_def(k))
	L.append_array(g.shattered.VOID.values() + [g.shattered.LEVI, Orrin.BURROWER] + Orrin.BOSS.values().map(func(m): return m.merged({"boss": true})))
	for k in YornWar.D().beasts: L.append(YornBeasts.mon(k))
	for k in Myth.AQK: L.append(g.myth.aqua_def(k))
	for k in Wyrm.RWY: for a in Wyrm.RAGE.size(): L.append(Wyrm.def(k, a))
	for k in Wyrm.RGOD: L.append(g.wyrm._god_def(k))
	for k in YornWar.D().troops.kinds: L.append(YornTroops.as_foe(k, YornWar.D().troops.kinds[k].look + "_1"))   # the two crowns' soldiers
	return L + [Wyrm.anelse_def()]


## what Strikes._find reads of a monster, without the monster
class Who:
	var m := {}
	var gear := ""
	var look = null


func everyone() -> void:
	var rx := RegEx.create_from_string("(?<![\\w.])(g\\.)?spawn\\("); var known := PLACES.replace("\n", " ").replace("\t", " ").split(" ", false); var new := {}
	for d in [""] + Array(DirAccess.get_directories_at("res://scripts")):
		for f in DirAccess.get_files_at("res://scripts/" + d):
			if not f.ends_with(".gd"): continue
			var fn := ""
			for l in FileAccess.get_file_as_string("res://scripts/" + d + "/" + f).split("\n"):
				if l.begins_with("func ") or l.begins_with("static func "): fn = l.get_slice("func ", 1).get_slice("(", 0)
				if fn != "spawn" and not l.strip_edges().begins_with("#") and rx.search(l) != null and not f.trim_suffix(".gd") + ":" + fn in known: new[f.trim_suffix(".gd") + ":" + fn] = true
	check(new.is_empty(), "every place that sets a monster down is on the list %s" % [new.keys()])
	var bare := {}; var n := {}
	for m in comes():
		var w := Who.new(); w.m = m; var id := EnemyLook.resolve(m); w.look = {"id": id} if id != "" else null
		if m.has("aq") or m.body == "spawner": continue
		n["%s %s" % [m.get("name", m.body), id]] = true
		for gear in (["sword", "archer", "bomb", "shaman"] if m.body == "goblin" and not m.get("boss", false) else [MonsterGear.kind_for(m)]):
			w.gear = gear
			if g.strikes._find(w).is_empty(): bare["%s (%s)" % [m.get("name", m.body), id if gear == "" else gear]] = true
	check(bare.is_empty(), "each of the %d kinds the game can set down has attacks %s" % [n.size(), bare.keys()])
	check(Strikes.D().skip_meta.all(func(k): return NONE.has(k)), "no mark keeps one on the old way without a reason %s" % [Strikes.D().skip_meta])
	for T in g.gates.TH.themes:
		var M: Dictionary = g.gates.boss_def(T.id); var E: Dictionary = g.gates.echo_def(T.id)
		check(EnemyLook.resolve(E) == EnemyLook.resolve(M) and E.name != M.name, "%s has the master's own shape" % E.name)
	# an old one that stands guard in a cave or a ruin is still one of its kind
	clear_foes()
	var e = g.spawn(Foe.plain("goblin", "", true), MID.x - 4.0, MID.y)
	g.guard = e; Strikes._found.clear(); g.strikes.ask(e)
	check(e.sk_on == 1 and g.mind.stays(e), "an old goblin on guard in a cave fights like a goblin, and doesn't leave its post")
	g.guard = null


## a script leads them (Enemy.led): raiders on the march, whoever ambushed a wagon. Never while you are near, and never in the middle of a blow
func led() -> void:
	clear_foes()
	var e = g.shattered.vb_spawn("soldier", MID.x - 14.0, MID.y - 8.0, 5)
	e.x = MID.x - 14.0; e.z = MID.y - 8.0; e.aggro = true; e.cd = 0.0; e.set_meta("goals", [Vector2(e.x, e.z + 30.0)])
	g.strikes.ask(e)
	var at := Vector2(e.x, e.z); var march := func(_t, _e): g.shattered._march()
	var R := run(e, 2.0, march)
	check(e.sk_on == 1 and R.begun.is_empty() and e.z - at.y > 2.0 and absf(e.x - at.x) < 0.4 and absf(wrapf(e.yaw, -PI, PI)) < 0.4, "you 16 m off: a raider marches on its goal, looking where it goes (%.1f m in 2 s)" % (e.z - at.y))
	p.x = e.x + 3.0; p.z = e.z
	var z := [INF, 0.0]   # where it stood as its blow began, with you suddenly far away again: how far it was carried along
	R = run(e, 6.0, func(t, ee):
		march.call(t, ee)
		if ee.sk_ph > 0 and z[0] == INF: z[0] = ee.z; p.x = ee.x + 18.0   # (a lunge brings it five metres nearer)
		if ee.sk_ph > 0 and z[0] != INF: z[1] = maxf(z[1], absf(ee.z - z[0])))
	check(not R.begun.is_empty() and z[1] < 0.3, "within ten metres it turns on you (%s), and nothing drags it along in the middle of a blow (%.2f m)" % [R.begun[0][0] if not R.begun.is_empty() else "never", z[1]])
	check(e.z - z[0] > 2.0, "... then it marches on (%.1f m)" % (e.z - z[0]))
	# two of a band at you: a raid of seven used to kill whoever it came for in twelve seconds
	clear_foes()
	var way := Vector2(-sin(p.yaw), -cos(p.yaw)); var two: Array = []
	for i in 2:
		var q = g.shattered.vb_spawn("soldier", p.x, p.z, 5)
		q.x = p.x + way.x * 2.0 + way.y * (i - 0.5); q.z = p.z + way.y * 2.0 - way.x * (i - 0.5)
		q.aggro = true; q.set_meta("goals", []); g.strikes.ask(q); two.append(q)
	var cut: Dictionary = Strikes.find(two[0].sk_row, "swipe")
	var soft: float = g.strikes.blow(two[0], cut)
	g.strikes.begin(two[0], cut); two[0].sk_ph = 0   # (over at once: nobody waits for one who is busy here, only for the band's pace)
	var waits: bool = not g.strikes.my_turn(two[1])
	g.time += 2.5
	check(waits and g.strikes.my_turn(two[1]), "one of a band has begun: the next waits its moment")
	two[0].remove_meta("goals")
	check(soft < g.strikes.blow(two[0], cut) * 0.8, "and each hits softer than one that comes alone")
	clear_foes()


## what a blow costs you: armour always helps, and none takes more than its share of your health
func numbers() -> void:
	clear_foes()
	var e = foe(1.6); e.cd = 99.0
	var got := func(name: String) -> float: return g.strikes.blow(e, Strikes.find(e.sk_row, name)) * 100.0 / (100.0 + float(p.st.def))   # what Player.hurt_by lets past
	var def0: float = p.st.def; var dmg0: float = e.dmg
	p.max_hp = 100.0
	p.st.def = 0.0; var bare: float = got.call("swipe")
	p.st.def = 100.0; var clad: float = got.call("swipe")
	check(bare > 5.0 and clad < bare * 0.6 and clad > bare * 0.3, "armour halves a swipe, it doesn't swallow it (%.1f, in armour %.1f of 100)" % [bare, clad])
	e.dmg = 1e6; p.st.def = 0.0
	check(is_equal_approx(got.call("heavy"), 100.0 * Strikes.at_level(Strikes.val("most_hit"), 1.0)), "no blow takes more than its share of your health (%.0f of 100)" % got.call("heavy"))
	e.dmg = dmg0
	# floor 1 stays kind; from floor 2 on a plain goblin's cut is felt. [floor, level, health, armour] of the middling one of 20
	# simulated players there (23 Dec 2026)
	var K := Skills.sk(g); var L0 = K.L; var F0: int = g.floor_n; var share: Array = []
	for q in [[1, 2, 127.0, 5.0], [2, 4, 141.0, 9.0], [3, 5, 156.0, 18.0], [4, 6, 187.0, 49.0], [5, 8, 215.0, 70.0]]:
		clear_foes()
		g.floor_n = q[0]; K.L = q[1]; p.max_hp = q[2]; p.st.def = q[3]
		var gob = Foe.put(g, "goblin.sword", p.x + 4.0, p.z, q[0])
		share.append(snappedf(g.strikes.blow(gob, {"damage": 1.0}) * 100.0 / (100.0 + p.st.def) / p.max_hp, 0.001))
	check(share[0] < 0.09 and share.slice(1).all(func(s): return s > 0.1 and s < 0.17), "a goblin's cut takes a tenth to a sixth of your health on floors 2 to 5, less on floor 1 (%s)" % [share])
	# a breastplate that doubles your health halves no blow: it takes seven tenths of the share
	g.floor_n = 3; K.L = 5; p.st.def = 0.0; clear_foes()
	var cut = Foe.put(g, "goblin.sword", p.x + 4.0, p.z, 3)
	p.max_hp = 130.0; var thin: float = g.strikes.blow(cut, {"damage": 1.0}) / p.max_hp
	p.max_hp = 260.0; var thick: float = g.strikes.blow(cut, {"damage": 1.0}) / p.max_hp
	check(absf(thick / thin - sqrt(0.5)) < 0.01 and thin < 0.19, "twice the health: %.1f %% of it a blow for %.1f %%" % [thick * 100.0, thin * 100.0])
	K.L = L0; g.floor_n = F0; p.st.def = def0
	# nor does the touch of one that fights the old way (the raiders of a wagon took 44 % at once)
	clear_foes()
	var raider = foe(0.6); raider.sk_on = 0; raider.ai = "chase"; raider.dmg = 1e6
	p.hp = p.max_hp; p.inv = 0.0
	raider.tick(1.0 / 60.0, g)
	check(p.hp < p.max_hp and p.hp > p.max_hp * 0.7, "a raider's touch neither (%.0f of %.0f left)" % [p.hp, p.max_hp])
	p.hp = p.max_hp
	clear_foes()


# ---------------------------------------------------------------- the choice

func choosing() -> void:
	clear_foes()
	var e = foe(3.0)
	var S = g.strikes
	e.sk_row = {"attacks": [
		{"name": "near", "range": [0.0, 1.5], "angle": 40, "weight": 1.0},
		{"name": "far", "range": [3.0, 6.0], "angle": 40, "weight": 1.0, "use": ["gap"]},
		{"name": "back", "range": [0.0, 1.5], "angle": [90, 180], "weight": 1.0, "use": ["around"]},
		{"name": "late", "range": [0.0, 1.5], "angle": 40, "weight": 1.0, "phase": 2, "use": ["delayed"]},
		{"name": "after", "range": [0.0, 1.5], "angle": 180, "weight": 0}]}
	e.sk_last = ""; e.sk_cds = {}
	check(names(S.fitting(e, 1.0, 10.0)) == ["near"], "close and in front: only what reaches there %s" % [names(S.fitting(e, 1.0, 10.0))])
	check(names(S.fitting(e, 4.0, 10.0)) == ["far"], "far off: only the gap closer")
	check(names(S.fitting(e, 2.2, 10.0)).is_empty(), "between the two: nothing, so it walks")
	check(names(S.fitting(e, 1.0, 140.0)) == ["back"], "at its back: only the sweep behind")
	check(names(S.fitting(e, 4.0, 70.0)).is_empty(), "far off and to the side: nothing until it has turned")
	e.sk_cds["near"] = g.time + 2.0
	check(names(S.fitting(e, 1.0, 10.0)).is_empty(), "not again before its cooldown is over")
	g.time += 2.1
	check(names(S.fitting(e, 1.0, 10.0)) == ["near"], "... and again after it")
	e.bph = 2
	check("late" in names(S.fitting(e, 1.0, 10.0)), "a second phase's attack: only in the second phase")
	e.rolls = 3.0
	var w: Dictionary = {}
	for o in S.fitting(e, 1.0, 10.0): w[o[1].name] = o[0]
	check(w.late > w.near * 1.8, "you roll a lot: its delayed attacks more often (%.1f to %.1f)" % [w.late, w.near])
	e.rolls = 0.0; e.back_t = 2.0
	check(S.fitting(e, 1.0, 140.0)[0][0] > 2.0, "you stay at its back: its sweep more often (%.1f)" % S.fitting(e, 1.0, 140.0)[0][0])
	# the real table, picked many times
	clear_foes(); e = foe(1.4)
	var n: Dictionary = {}; var again := 0; var last := ""
	for i in 3000:
		e.sk_cds = {}
		var q: Dictionary = S.choose(e, 0.9, 10.0)
		n[q.name] = n.get(q.name, 0) + 1
		if q.name == last: again += 1
		last = q.name; e.sk_last = last
	print("  a Knight at arm's length, 3000 picks: ", n, ", the same twice running %d%%" % roundi(again / 30.0))
	check(n.size() >= 3 and not n.has("combo_2") and not n.has("lunge") and not n.has("sweep"), "a real mix of what fits, never a follow-up alone")
	check(again < 3000 * 0.27, "rarely the same twice running (%d%%)" % roundi(again / 30.0))


# ---------------------------------------------------------------- the blow

func landing() -> void:
	var L: Array = Strikes.table("knight").attacks
	for q in L:
		if q.name in ["combo_2", "combo_3"]: continue
		clear_foes()
		g.strikes.force = q.name
		var behind: bool = q.name == "sweep"
		var e = foe({"lunge": 4.0, "shove": 1.0, "sweep": 1.3}.get(q.name, 1.7), true, Vector2.INF, PI if behind else 0.0)
		var R := run(e, 2.6, func(_t, ee): if ee.sk_ph == 3: ee.sk_went = true; ee.cd = 99.0)
		var B: Array = R.begun[0] if not R.begun.is_empty() else ["none", 0.0, 0.0, 0.0]
		check(R.at.size() == 1, "%s: lands exactly once (%d times)" % [q.name, R.at.size()])
		if R.at.is_empty(): continue
		var after: float = R.at[0] - B[1]
		check(after > B[2] - 0.03 and after < B[2] + B[3] + 0.05, "... only in its active moment: %.2f s after it began (%.2f to %.2f)" % [after, B[2], B[2] + B[3]])
		var want: float = e.dmg * float(q.damage) * Strikes.at_level(Strikes.val("hit_k"), g.strikes.lv_of(e)) * sqrt(p.max_hp / 120.0)   # (weighed against a million health here)
		check(R.lost > 0.0 and R.lost <= want * 1.35, "... for about what the table says (%.1f of %.1f before armour)" % [R.lost, want])
		check(R.near >= e.near + 0.3, "... and it never stood inside you (%.2f m)" % R.near)
	# half a second of active time still hurts once
	clear_foes(); g.strikes.force = "swipe"
	var e2 = foe(1.6)
	e2.sk_row = e2.sk_row.duplicate(true)
	Strikes.find(e2.sk_row, "swipe").active = 0.6
	check(run(e2, 1.6, func(_t, ee): if ee.sk_ph == 3: ee.cd = 99.0).at.size() == 1, "a long active moment still hurts only once")
	# you step into it late: it can still find you, for as long as it is active
	clear_foes(); g.strikes.force = "swipe"
	e2 = foe(1.6); e2.sk_row = e2.sk_row.duplicate(true)
	Strikes.find(e2.sk_row, "swipe").active = 0.4
	var R3 := run(e2, 1.6, func(_t, ee):
		p.x = MID.x + (0.0 if ee.sk_ph == 2 and ee.sk_t > ee.sk_T + 0.2 else 6.0 if ee.sk_ph == 2 else 0.0)
		if ee.sk_ph == 3: ee.cd = 99.0)
	check(R3.at.size() == 1 and R3.at[0] - R3.begun[0][1] > R3.begun[0][2] + 0.15, "walk into a blow that is still going and it finds you")
	# its line is set shortly before the blow: until then it turns with you
	clear_foes(); g.strikes.force = "swipe"
	e2 = foe(1.7)
	var yaws: Array = [0.0, 0.0, 0.0]
	run(e2, 0.75, func(t, ee):
		if ee.sk_ph in [1, 2]: p.x = MID.x + sin(t * 1.4) * 1.7; p.z = MID.y - 1.7 + cos(t * 1.4) * 1.7
		if ee.sk_ph == 1 and yaws[0] == 0.0: yaws[0] = ee.yaw
		if ee.sk_ph == 2 and yaws[1] == 0.0: yaws[1] = atan2(ee.sk_dir.x, ee.sk_dir.y)
		if ee.sk_ph == 2: yaws[2] = atan2(ee.sk_dir.x, ee.sk_dir.y))
	check(absf(wrapf(yaws[1] - yaws[0], -PI, PI)) > 0.15 and is_equal_approx(yaws[1], yaws[2]), "it turns with you while it draws back, then its line is set (%.0f degrees, then still)" % rad_to_deg(absf(wrapf(yaws[1] - yaws[0], -PI, PI))))


func stopped() -> void:
	for how in ["roll", "just hurt", "stagger", "stun", "out of reach", "no token", "calm", "a wall"]:
		clear_foes()
		g.strikes.force = "swipe"
		var e = foe(1.7)
		var put := [false]
		var R := run(e, 1.4, func(t, ee):
			match how:
				"roll": p.dash_t = 0.3
				"just hurt": p.inv = 0.4
				"stagger": if t > 0.25 and t < 0.28: g.feel.stagger(ee, 0.5)
				"stun": if t > 0.25 and t < 0.28: ee.stunT = 0.6
				"out of reach": if ee.sk_ph == 2: p.x = MID.x + 4.0
				"no token": ee.no_token = true
				"calm": ee.cd = 99.0
				"a wall":
					if ee.sk_ph == 1 and not put[0]: put[0] = true; g.dun.map[21 * 44 + 22] = 1; p.x = 22.5; p.z = 22.3; ee.x = 22.5; ee.z = 20.6
			if ee.sk_ph == 3: ee.cd = 99.0)
		g.dun.map[21 * 44 + 22] = 0
		check(R.at.is_empty(), "%s: the blow does not hurt you" % how)
		if how in ["no token", "calm"]: check(R.begun.is_empty(), "... it never even begins")
	# standing still it lands; stepping back at once takes you out of it; a roll in the last moment too
	clear_foes(); g.strikes.force = "swipe"
	check(run(foe(1.7), 1.2, func(_t, ee): if ee.sk_ph == 3: ee.cd = 99.0).at.size() == 1, "standing still, it lands")
	clear_foes(); g.strikes.force = "swipe"
	check(run(foe(1.7), 1.2, func(_t, ee):
		if ee.sk_ph in [1, 2]: p.z += 3.2 * DT
		if ee.sk_ph == 3: ee.cd = 99.0).at.is_empty(), "walking back from the moment it draws back takes you out of its reach")
	clear_foes(); g.strikes.force = "heavy"
	var early: int = run(foe(1.6), 2.6, func(_t, ee):
		if ee.sk_ph == 1 and ee.sk_t > 0.35 and ee.sk_t < 0.35 + 0.34: p.z += 13.0 * DT * 0.3; p.dash_t = 0.1   # a short roll, too soon
		if ee.sk_ph == 3: ee.cd = 99.0).at.size()
	check(early == 1, "the slow heavy blow finds whoever rolls too soon (%d)" % early)


# ---------------------------------------------------------------- combinations and pauses

func combos() -> void:
	var len_n := {}
	for i in 40:
		clear_foes(); g.strikes.force = "combo"
		var e = foe(1.6)
		var R := run(e, 3.4, func(_t, ee): if ee.sk_ph == 0 and ee.sk_last != "": ee.cd = 99.0)
		len_n[R.begun.size()] = len_n.get(R.begun.size(), 0) + 1
	print("  40 combinations at arm's length, blows in each: ", len_n)
	check(len_n.get(2, 0) > 5 and len_n.get(3, 0) > 5 and not len_n.has(4), "two or three blows, not always the same")
	var gone := 0; var gap := 0
	for i in 40:
		clear_foes()
		var e = foe(1.6)
		g.strikes.begin(e, Strikes.find(e.sk_row, "combo"))
		var R := run(e, 1.3, func(_t, ee): if ee.sk_ph == 3 and ee.sk_last == "combo": p.z = MID.y + 2.6)
		if R.begun.any(func(b): return b[0] == "combo_2"): gone += 1
		if R.begun.any(func(b): return b[0] == "lunge"): gap += 1
	check(gone == 0, "you slipped away: the combination stops (%d of 40 went on)" % gone)
	check(gap > 2 and gap < 26, "... or sometimes it comes after you with its lunge (%d of 40)" % gap)


func pauses() -> void:
	clear_foes()
	var e = foe(1.8)
	var ends: Array = []; var P: Array = []; var was := 0; var end := -1.0; var ways := {}; var D: Array = []
	var feet := {}; var slid := 0.0
	var t := 0.0
	while t < 90.0:
		step(); p.inv = 0.0; t += DT
		e.look._process(DT)
		if e.sk_ph == 0 and e.sk_pace and not e.look.sk_on:
			feet[e.look.cur] = feet.get(e.look.cur, 0.0) + DT
			if e.look.cur.begins_with("fight/step"): slid = maxf(slid, e.look.raw_k)
		if was == 3 and e.sk_ph == 0: end = t
		if was == 0 and e.sk_ph == 1 and end > 0.0: P.append(t - end); end = -1.0
		if e.sk_ph == 0 and e.sk_pace: ways[e.fw] = ways.get(e.fw, 0.0) + DT; D.append(Vector2(e.x - p.x, e.z - p.z).length())
		was = e.sk_ph
	P.sort()
	D.sort()
	print("  90 s before one Knight: %d pauses, %.2f to %.2f s, the middle one %.2f; it circles, steps in, off, stands: %s; it keeps %.2f to %.2f m away" % [P.size(), P[0], P[-1], P[P.size() / 2], ways, D[int(D.size() * 0.05)], D[int(D.size() * 0.95)]])
	check(P[0] > 0.45 and P[P.size() / 2] < 2.6, "between attacks it waits 0.5 to 2 s and a little")
	check(P[-1] - P[0] > 0.7, "... never the same beat")
	check(ways.has_all(["circle", "hold", "in", "off"]), "... circling, stepping in, backing off, standing")
	check(D[0] > e.near + 0.5, "... and it never walks into you (%.2f m)" % D[0])
	print("  its feet meanwhile: %s; its steps at most %.2f times as quick as they were made" % [feet, slid])
	check(feet.has_all(["fight/guard_shield", "fight/step_l", "fight/step_r", "fight/step_b", "fight/step_f"]) and not feet.has("walk") and not feet.has("run"), "... on guard behind its shield, stepping the way it goes")
	check(slid < 2.0, "... and its feet keep up with the ground")
	# it turns no faster than its table says
	clear_foes(); e = foe(1.8, true, Vector2.INF, PI); e.cd = 99.0
	var quick := [0.0, e.yaw]
	run(e, 1.2, func(_tt, ee): ee.cd = 99.0; quick[0] = maxf(quick[0], absf(wrapf(ee.yaw - quick[1], -PI, PI)) / DT); quick[1] = ee.yaw)
	check(quick[0] > 1.5 and quick[0] <= float(e.sk_row.turn) + 0.01, "you can get round it: it turns at %.1f radians a second at most" % quick[0])


# ---------------------------------------------------------------- noticing you, losing you

func senses() -> void:
	# at its back, you standing still: nothing
	clear_foes()
	var e = foe(6.0, false, Vector2.INF, PI)
	run(e, 2.5, func(_t, ee): ee.gaze = ee.home_yaw; ee.ms_t = 0.0)
	check(not e.aggro and e.ms == "idle", "behind its back and quiet: it doesn't notice you (%s)" % e.ms)
	# before its eyes
	clear_foes(); e = foe(6.0, false)
	var at := [-1.0]
	run(e, 2.0, func(t, ee): if ee.aggro and at[0] < 0.0: at[0] = t)
	check(at[0] > 0.2 and at[0] < 1.2, "before its eyes at 6 m: it needs a moment (%.2f s)" % at[0])
	check(e.aggro and e.ms in ["chase", "combat"], "... then it comes (%s)" % e.ms)
	clear_foes(); e = foe(6.0, false)
	var still := [0.0, 0.0, Vector2.INF]   # (from where it notices you: it may have strolled a step before that)
	run(e, 2.5, func(_t, ee):
		if ee.aggro and still[2] == Vector2.INF: still[2] = Vector2(ee.x, ee.z)
		if ee.aggro: still[1 if Vector2(ee.x, ee.z).distance_to(still[2]) > 0.02 else 0] += DT)
	check(still[0] > 0.4 and still[0] < 0.75 and still[1] > 0.5, "... after a start: it stands and stares for %.2f s" % still[0])
	clear_foes(); e = foe(2.2, false)
	run(e, 0.1)
	check(e.aggro, "right before it: at once")
	# hidden behind a wall; heard through it only from near by
	clear_foes(); p.x = 32.0
	e = foe(0.0, false, Vector2(28.0, 22.0)); e.yaw = PI / 2.0; e.gaze = PI / 2.0
	run(e, 2.0)
	check(not e.aggro and e.note <= 0.0, "a wall between: it doesn't see you")
	# a sprint within earshot: it looks round, then goes to see
	clear_foes(); e = foe(6.0, false, Vector2.INF, PI)
	var y0: float = e.yaw
	run(e, 0.9, func(_t, _ee): p.sprint = true; g.strikes.pv = Vector2(5, 0))
	p.sprint = false
	check(e.ms == "suspicious" and not e.aggro, "a sprint behind it: suspicious (%s, %.2f)" % [e.ms, e.note])
	run(e, 1.2, func(_t, ee): p.x = MID.x; ee.note = minf(ee.note, 0.5))
	check(absf(wrapf(e.yaw - y0, -PI, PI)) > 2.0, "... it turns to the noise")
	# a blow wakes it whichever way it looks
	clear_foes(); e = foe(1.5, false, Vector2.INF, PI)
	g.hit(e, 5.0, p.weapons[p.cur] if not p.weapons.is_empty() else {"name": "x", "pat": "slash", "elems": [], "traits": [], "rar": 1, "dmg": 5.0, "ench": [], "sock": [], "mod": ""})
	run(e, 0.1)
	check(e.aggro and e.ms in ["chase", "combat", "staggered"], "a blow in its back wakes it (%s)" % e.ms)
	# a shut door keeps you out of its sight
	clear_foes(); e = foe(6.0, false)
	g.dun.doors.append({"x": 21, "z": 18, "open": 0.0, "lock": false}); g.dun.doors.append({"x": 22, "z": 18, "open": 0.0, "lock": false})
	run(e, 1.5)
	check(not e.aggro, "a shut door between: it doesn't see you")
	g.dun.doors.clear()


func losing() -> void:
	clear_foes()
	var e = foe(4.0)
	var home := Vector2(e.x, e.z)
	e.hp = e.max_hp * 0.5; e.pz = 5.0
	run(e, 0.6, func(_t, ee): ee.cd = 99.0)
	# round the corner of the wall, and quiet
	p.x = 32.5; p.z = 20.0
	var S: Array = []; var gave := [-1.0]; var far := [0.0]
	run(e, 40.0, func(t, ee):
		if S.is_empty() or S[-1] != ee.ms: S.append(ee.ms)
		if ee.ms == "home" and gave[0] < 0.0: gave[0] = t
		far[0] = maxf(far[0], Vector2(ee.x, ee.z).distance_to(home)))
	print("  out of its sight: %s, gave up after %.1f s, went %.1f m from home" % [S, gave[0], far[0]])
	check(gave[0] > 5.5 and gave[0] < 7.5, "out of its sight about 6 s: it gives you up (%.1f s)" % gave[0])
	check(far[0] > 1.0, "... after going to look where it last saw you (%.1f m)" % far[0])
	check(Vector2(e.x, e.z).distance_to(home) < 5.2 and e.ms in ["idle", "patrol"], "... walks home (%.1f m off, %s)" % [Vector2(e.x, e.z).distance_to(home), e.ms])
	check(e.hp >= e.max_hp and is_equal_approx(e.pz, e.pz_max), "... and heals")
	# led too far from home
	clear_foes(); e = foe(4.0)
	home = Vector2(e.x, e.z)
	e.home = home + Vector2(0, -20.0)
	run(e, 0.5, func(_t, ee): ee.cd = 99.0)
	check(e.ms == "home" and not e.aggro, "too far from its home: it turns back (%s)" % e.ms)
	# one that a wave sent after you never does
	clear_foes(); e = foe(4.0); e.set_meta("hunt", true); e.home += Vector2(0, -30.0)
	p.x = 32.5; p.z = 20.0
	run(e, 8.0, func(_t, ee): ee.cd = 99.0)
	check(e.aggro, "one sent after you never gives up")
	check(Vector2(e.x - p.x, e.z - p.z).length() < 3.5, "... and finds the way round the wall (%.1f m off)" % Vector2(e.x - p.x, e.z - p.z).length())


# ---------------------------------------------------------------- what it does about what it sees

func answers() -> void:
	var said := 0; var when: Array = []
	for i in 120:
		clear_foes()
		var e = foe(3.4); e.cd = 50.0
		run(e, 0.05)
		p.drink_t = 0.75
		var R := run(e, 0.7)
		p.drink_t = 0.0
		if not R.begun.is_empty(): said += 1; when.append(R.begun[0][1])
	when.sort()
	print("  you drink before it, 120 times: it answers %d%%, after %.2f to %.2f s" % [roundi(said / 1.2), when[0], when[-1]])
	check(said > 58 and said < 88, "drinking in its sight: a gap closer about 60%% of the time (%d%%)" % roundi(said / 1.2))
	check(when[0] >= 0.18 and when[-1] <= 0.42, "... 0.2 to 0.35 s later, never at once")
	var blind := 0
	for i in 30:
		clear_foes()
		var e = foe(3.4, true, Vector2.INF, PI); e.cd = 50.0; e.yaw_v = 0.0
		g.mind.tick(DT)
		p.drink_t = 0.75; g.mind.tick(DT); p.drink_t = 0.0
		if e.react_t > 0.0: blind += 1
	check(blind == 0, "with its back to you it can't have seen it")
	# one blow and away: it keeps its patience. Go on and on at it: it answers
	var w := {"cat": "atk", "name": "Iron Sword", "pat": "slash", "elems": [], "traits": [], "rar": 1, "dmg": 10.0, "ench": [], "sock": [], "mod": ""}
	var ans := {1: 0, 3: 0}
	for n in ans:
		for i in 40:
			clear_foes()
			var e = foe(1.6); e.cd = 50.0
			for k in n: g.strikes.struck(e, w, false, false); if not run(e, 0.45).begun.is_empty(): ans[n] += 1; break
	check(ans[1] == 0 and ans[3] > 24, "swing at it once and it bides its time, three times running and it answers at once (%d, %d of 40)" % [ans[1], ans[3]])


# ---------------------------------------------------------------- its hidden bar

func poise() -> void:
	var w := {"cat": "atk", "name": "Iron Sword", "pat": "slash", "elems": [], "traits": [], "rar": 1, "dmg": 10.0, "ench": [], "sock": [], "mod": ""}
	clear_foes()
	var e = foe(1.6); e.cd = 99.0
	var n := 0
	while e.stag <= 0.0 and n < 20:
		n += 1; g.strikes.struck(e, w, false, false); run(e, 0.45, func(_t, ee): ee.cd = 99.0)
	print("  a Knight's bar %d: breaks after %d light sword blows" % [roundi(e.pz_max), n])
	check(n >= 4 and n <= 6, "about five light sword blows break it (%d)" % n)
	check(e.ms == "staggered" and e.stunT > 1.8, "... staggered (%s, %.1f s left)" % [e.ms, e.stunT])
	var h0: float = e.hp; seed(3); g.hit(e, 100.0, w, true); var weak: float = h0 - e.hp
	e.stag = 0.0; e.stunT = 0.0; h0 = e.hp; seed(3); g.hit(e, 100.0, w, true); var plain: float = h0 - e.hp
	check(weak > plain * 1.2, "... and takes more meanwhile (%.0f to %.0f)" % [weak, plain])
	# it fills again when you leave it alone
	clear_foes(); e = foe(1.6); e.cd = 99.0
	for i in 3: g.strikes.struck(e, w, false, false)
	var low: float = e.pz
	run(e, 2.5, func(_t, ee): ee.cd = 99.0)
	var still: float = e.pz
	run(e, 1.0, func(_t, ee): ee.cd = 99.0)
	check(low < e.pz_max and is_equal_approx(still, low) and is_equal_approx(e.pz, e.pz_max), "left alone for 3 s its bar is full again (%d, then %d of %d)" % [roundi(low), roundi(e.pz), roundi(e.pz_max)])
	# a deeper Knight, met by a grown character, holds longer
	var lv0: int = Skills.sk(g).L; var fl0: int = g.floor_n; var bar: float = e.pz_max
	clear_foes(); Skills.sk(g).L = 40; g.floor_n = 20; e = foe(1.6)
	check(e.pz_max > bar * 1.5, "on floor 20 its bar is longer (%d, %d on the first floors)" % [roundi(e.pz_max), roundi(bar)])
	Skills.sk(g).L = lv0; g.floor_n = fl0
	# a heavy blow goes through light hits, not through a broken bar
	clear_foes(); g.strikes.force = "heavy"
	e = foe(1.6)
	var hit := [0]
	var R := run(e, 2.0, func(t, ee):
		if ee.sk_ph in [1, 2] and hit[0] < 3 and t > 0.2 + hit[0] * 0.25: hit[0] += 1; g.strikes.struck(ee, w, false, false)
		if ee.sk_ph == 3: ee.cd = 99.0)
	check(hit[0] == 3 and R.at.size() == 1, "three light blows don't stop its heavy one (%d)" % R.at.size())
	clear_foes(); g.strikes.force = "heavy"; e = foe(1.6); e.pz = 9.0
	hit[0] = 0
	R = run(e, 2.0, func(t, ee):
		if ee.sk_ph == 1 and hit[0] < 1 and t > 0.4: hit[0] += 1; g.strikes.struck(ee, w, false, false)
		if ee.sk_ph == 3: ee.cd = 99.0)
	check(R.at.is_empty() and e.stag > 0.0, "... but the blow that breaks its bar does")
	# a light one may be knocked out of its wind-up, not again and again
	clear_foes(); g.strikes.force = "swipe"; e = foe(1.6); e.pz = 1000.0; e.pz_max = 1000.0
	var cut := [0]
	run(e, 6.0, func(t, ee):
		if ee.sk_ph == 1 and ee.sk_t > 0.2:
			var c0: int = g.strikes.stat.cut
			g.strikes.struck(ee, w, false, false)
			if g.strikes.stat.cut > c0: cut[0] += 1)
	check(cut[0] >= 1 and cut[0] <= 3, "light blows knock it out of a light wind-up only now and then (%d times in 6 s)" % cut[0])


# ---------------------------------------------------------------- a boss's second half

func phases() -> void:
	clear_foes()
	var K: Dictionary = Strikes.table("knight")
	var T: Dictionary = K.duplicate(true); T.phase = {}
	T.attacks.append({"name": "new", "use": ["quick"], "range": [0.0, 2.0], "windup": 0.5, "active": 0.1, "recovery": 0.6, "damage": 1.0, "poise": 20, "weight": 1.0, "phase": 2, "clip": "attack_slash"})
	Strikes._tables["knight"] = T; Strikes._found.clear()
	var e = foe(1.6)
	var dmg0: float = e.dmg
	run(e, 0.2, func(_t, ee): ee.cd = 99.0)
	check(e.bph == 1 and not "new" in names(g.strikes.fitting(e, 1.0, 0.0)), "above half its health: its first attacks")
	e.hp = e.max_hp * 0.49
	var R := run(e, 1.0)
	check(e.bph == 2 and R.begun.size() == 1 and R.begun[0][0] == "phase" and R.at.is_empty(), "at half its health a short beat that hurts nobody %s" % [R.begun])
	run(e, 2.0, func(_t, ee): ee.cd = 99.0)
	check("new" in names(g.strikes.fitting(e, 1.0, 0.0)), "... then its new attacks")
	check(e.dmg == dmg0 and is_equal_approx(e.hp, e.max_hp * 0.49), "... no more health, no harder blows")
	Strikes._tables["knight"] = K; Strikes._found.clear()


# ---------------------------------------------------------------- a pack

func pack() -> void:
	clear_foes()
	for k in 6:
		var a := k * TAU / 6.0
		var e = foe(0.0, true, p_at() + Vector2(cos(a), sin(a)) * 3.0); e.cd = randf() * 2.0
	var land: Array = []; var who := {}; var most := 0
	var t := 0.0; var ph := {}; var behind := 0
	while t < 24.0:
		if int(t / DT) % 15 == 0: g.tactics._slots()
		step(); p.inv = 0.0; t += DT
		var n := 0
		for e in g.enemies: if e.sk_ph in [1, 2]: n += 1
		for e in g.enemies:
			if e.sk_ph == 1 and ph.get(e, 0) in [0, 3] and n > 1 and not g.strikes.in_view(e): behind += 1
			if e.sk_ph == 3 and ph.get(e, 0) == 2: land.append(t); who[e] = who.get(e, 0) + 1
			ph[e] = e.sk_ph
		most = maxi(most, n)
	var gap := 99.0
	for i in range(1, land.size()): gap = minf(gap, land[i] - land[i - 1])
	print("  six Knights, 24 s: %d blows, nearest two %.2f s apart, %d of the six struck, at most %d at once" % [land.size(), gap, who.size(), most])
	check(land.size() >= 10, "a pack keeps the pressure up (%d blows)" % land.size())
	check(most <= 2, "one or two at a time (%d)" % most)
	check(gap > 0.3, "no two land in the same breath (%.2f s)" % gap)
	check(who.size() >= 4, "they take turns (%d of six)" % who.size())
	check(behind == 0, "none begins out of your sight while another is at you (%d)" % behind)


func p_at() -> Vector2: return Vector2(p.x, p.z)


# ---------------------------------------------------------------- fair to you

func fair() -> void:
	p.jy = 0.0; p.stam = p.stam_max(); p.exh = false; p.dash_cd = 0.0; p.inv = 0.0
	p.try_dash()
	check(p.dash_t > 0.3 and p.inv >= 0.35 and p.inv <= 0.6, "your roll: untouchable for about 0.4 s (%.2f)" % p.inv)
	check(p.dash_dir.dot(Vector2(-sin(p.yaw), -cos(p.yaw))) < -0.9, "with no way held it carries you back, not into the blow")
	# from outside your view: later, and with a cry
	clear_foes(); g.strikes.force = "swipe"
	var e = foe(1.7, true, Vector2(p.x, p.z + 1.7))
	run(e, 0.1)
	check(e.sk_T > 0.75, "from behind you it waits longer (%.2f s)" % e.sk_T)


func potion() -> void:
	clear_foes()
	p.max_hp = 100.0; p.hp = 30.0; p.potions = 3; p.pot_cd = 0.0
	p.drink_potion(g)
	check(p.hp == 30.0 and p.potions == 3 and p.drink_t > 0.0, "a potion takes a moment")
	var t := 0.0
	while p.hp < 31.0 and t < 2.0: p.tick(DT, g); t += DT
	check(t > 0.35 and t < 0.55 and p.potions == 2 and p.hp > 69.0, "... it goes down after %.2f s and gives 40%%" % t)
	while p.drink_t > 0.0: p.tick(DT, g)
	p.pot_cd = 0.0; p.hp = 30.0
	p.drink_potion(g); p.tick(DT, g)
	p.jolt(Vector2(0, 0.1), 40.0)
	check(p.drink_t <= 0.0 and p.potions == 2 and p.hp < 31.0, "a solid blow knocks it away, and you keep it")
	p.shove = Vector2.ZERO; p.max_hp = 1e6; p.hp = 1e6


func off() -> void:
	clear_foes()
	Strikes.D().tune.on = false
	var e = foe(0.9)
	var R := run(e, 2.0)
	check(e.sk_on == 0 and not R.at.is_empty(), "turned off, it hurts by touch and rush as before (%d)" % R.at.size())
	Strikes.D().tune.on = true
