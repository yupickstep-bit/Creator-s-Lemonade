extends Node
class_name Strikes
## A monster's real attacks (owner, 23 Dec 2026: "readable but dangerous, patient, and punishing when the player gets
## greedy"). Every attack is a row of data (data/foes/<monster>.json); nothing here knows a monster by name. When it is
## ready it drops the attacks that don't fit (range, angle, cooldown, phase) and picks one of the rest by weight, the one
## it just used being less likely. The attack draws back and is held, turning with you; its line is set lock_s before the
## blow; it steps or leaps in; it hurts you only during its active moment, once; then it stands open: your chance. A
## combination goes on only while you are in reach. Between attacks it circles, steps in, backs off or stands (pace).
## Your blows drain a hidden bar (struck): empty, it staggers. A giant's row may rear it up as it draws back and lean it into
## the blow ("rear", "tip": degrees), or turn its back on you so that its tail comes round ("tail": true).
##
## Numbers for all: data/foes/_shared.json "tune". What a monster knows and wants (noticing, losing you, answering what
## it sees you do) is scripts/foe_mind.gd. The state lives on the Enemy (sk_*). Enemy.tick asks turn() when its clock
## (cd) runs out, tick_e() while an attack runs and pace() between; EnemyLook.strike() plays the clip so that its contact
## comes on time ("clip", and its seconds "from", "raise", "hit", "open": clip_of). A monster with no table fights the old way
## (touch and kit). Nothing is saved.

const DIR := "res://data/foes/"
static var _D := {}           # _shared.json
static var _tables := {}      # file key -> its table ({} = none)
static var _found := {}       # what a monster is -> its table

var g
var pv := Vector2.ZERO     # how you move over the ground, smoothed (m/s): a blow leads you
var stat := {"begun": 0, "hit": 0, "miss": 0, "dodge": 0, "cut": 0, "broken": 0}   # counted for the tests and the tuning
var tally = null      # a test sets a dictionary here: the same, attack by attack
var force := ""            # tests: the name of the only attack to use
var kinds: StrikeKinds     # shots, charges, breath: whatever is more than a blow at arm's length
var _lp := Vector2.INF
var _ask_t := 0.0
var _crowd_t := 0.0        # nobody of a throng strikes before this (g.time)


func _ready() -> void:
	kinds = StrikeKinds.new(); kinds.g = g; kinds.S = self; add_child(kinds)


# ---------------------------------------------------------------- the data

static func _read(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	var j = JSON.parse_string(f.get_as_text()) if f else null
	return j if j is Dictionary else {}


static func D() -> Dictionary:
	if _D.is_empty():
		_D = _read(DIR + "_shared.json")
		if _D.is_empty(): _D = {"tune": {"on": false}}
	return _D


static func val(path: String, def = null):
	var v = D().get("tune", {})
	for k in path.split("."):
		if not v is Dictionary or not v.has(k): return def
		v = v[k]
	return v


## a number from tune ("foot.side")
static func num(path: String, def := 0.0) -> float:
	return float(val(path, def))


## a random number between a pair of them ("pause")
static func roll(L, def := Vector2(0.5, 1.0)) -> float:
	return randf_range(float(L[0]), float(L[1])) if L is Array and L.size() > 1 else randf_range(def.x, def.y)


## a curve by level, [[level, value], ...], straight between its points
static func at_level(C, lv: float, def := 1.0) -> float:
	if C is float or C is int: return float(C)   # the same at every level
	if not C is Array or C.is_empty(): return def
	var a: Array = C[0]
	for b in C:
		if lv <= float(b[0]):
			var w := float(b[0]) - float(a[0])
			return float(b[1]) if w <= 0.0 else lerpf(float(a[1]), float(b[1]), (lv - float(a[0])) / w)
		a = b
	return float(a[1])


## one monster's file; "like" copies another's under its own keys; "on": false = not ready yet, the old way
static func file_of(key: String) -> String: return key.replace(":", "_").replace(" ", "_").replace(",", "").to_lower()
static func table(key: String) -> Dictionary:
	if not _tables.has(key):
		var r := _read(DIR + file_of(key) + ".json")
		if r.has("like"): r = over(table(str(r.like)), r)
		_tables[key] = r if bool(r.get("on", true)) else {}
	return _tables[key]


## a table with another's keys laid over it. "with": attacks it has besides (one of the same name: only what that one says
## differently), "without": names it leaves out
static func over(base: Dictionary, r: Dictionary) -> Dictionary:
	var o := base.duplicate()
	for k in ["with", "without", "lord"]: o.erase(k)
	o.merge(r, true)
	var L: Array = (o.get("attacks", []) as Array).filter(func(q): return not str(q.name) in r.get("without", []))
	for w in r.get("with", []):
		var i := L.find_custom(func(q): return str(q.name) == str(w.name))
		if i < 0: L.append(w)
		else: L[i] = (L[i] as Dictionary).merged(w, true)
	o.attacks = L
	return o


## a floor lord is its own kind grown big: the same attacks, reaching as much further as it is bigger, drawn back a little
## longer, and what every lord has (_shared.json "lord") and its own kind's table adds ("lord"). DB.boss_hp says its health
static func lord_of(r: Dictionary, body: String, s: float) -> Dictionary:
	var S: Dictionary = val("lord", {})
	var own := float((DB.BODY.get(body, DB.WEAK.get(body, {})) as Dictionary).get("s", 1.0))
	var k := clampf(lerpf(1.0, s / own, float(S.get("grow", 0.5))), 1.0, float(S.get("grow_most", 2.0)))
	var o := over(r, (S.get("table", {}) as Dictionary).merged(r.get("lord", {}), true))
	o.big = true
	o.stand = float(o.get("stand", num("stand", 1.6))) * k
	o.turn = float(o.get("turn", 3.5)) * float(S.get("turn", 0.75))
	var L: Array = []
	for a in o.attacks:
		var q: Dictionary = (a as Dictionary).duplicate()
		var usual := StrikeKinds.usual(str(q.get("kind", "")))   # (what its kind has where the row says nothing grows too)
		var R: Array = q.range; q.range = [float(R[0]) * k, float(R[1]) * k]
		for key in ["reach", "end", "lunge", "R", "ahead", "wide", "creep_to", "len", "step"]: if q.has(key) or usual.has(key): q[key] = float(q.get(key, usual.get(key))) * k
		if q.has("rise"): q.rise = float(q.rise) / k   # it is tall enough by itself
		if not q.has("end") and not q.has("kind"): q.end = num("end", 1.1) * k
		if not q.has("reach") and not q.has("kind"): q.reach = k
		q.windup = float(q.windup) * float(S.get("windup", 1.1)); q.recovery = float(q.recovery) * float(S.get("recovery", 1.15))
		L.append(q)
	o.attacks = L
	return o


static func find(R: Dictionary, name: String) -> Dictionary:
	for q in R.get("attacks", []): if str(q.name) == name: return q
	return {}


## a lord, a master, a Titan: it takes only a table made for it ("big": true). (An elder who only stands guard, in a cave or a
## ruin, is still one of its kind)
static func is_big(e) -> bool:
	return e.m.get("boss", false) or e.m.has("kit")


func _find(e) -> Dictionary:
	var big := is_big(e)
	var id := str(e.look.id).trim_suffix("_elder") if e.look != null else ""   # (a gate monster's elder wears its own model of the same kind)
	var b := str(e.m.get("body", ""))
	var key := "%s|%s|%s|%s|%s" % [big, id, b, e.gear, e.m.get("name", "") if big else ""]
	if not _found.has(key):
		_found[key] = {}
		var L: Array = [id, "gm_" + id.get_slice("_", id.get_slice_count("_") - 1) if id.begins_with("gm_") else "", b + "." + e.gear, b]
		if big:   # its own by name, then by the model it wears (or that family of models: w_), then by its body (a floor's lord is its body's ordinary one, grown)
			L = ["name_" + str(e.m.get("name", "")), "big_" + id, "big_" + id.get_slice("_", 0), "big_" + b] + (L if e.m.get("guardian", false) else [])
		for k in L:
			if str(k) == "" or ":" in str(k): continue   # ("people:knight" is a look, not a file)
			var r := table(str(k))
			if big and not r.is_empty() and not r.get("big", false) and (e.m.get("guardian", false) or r.has("grown")): r = lord_of(r, str(r.get("grown", b)), float(e.m.get("s", 1.0)))
			# a table is written for a body's own movements ("look"): another model on that body doesn't take it
			if r.is_empty() or bool(r.get("big", false)) != big or not id.begins_with(str(r.get("look", ""))): continue
			_found[key] = r; break
	return _found[key]


## does this monster fight by a table? Asked again now and then (what it is can change after it is set down)
func ask(e) -> void:
	var row := {}
	if num("on", 1.0) > 0.0 and not (e.ai in ["spawner", "colo"]) and not e.inert:
		row = _find(e)
		for k in D().get("skip_meta", []):
			if e.has_meta(str(k)): row = {}
	e.sk_row = row
	e.sk_on = 0 if row.is_empty() else 1
	if e.sk_on == 0:
		if e.sk_ph > 0: stop(e)
		return
	if row.get("ground", false) and e.fly:   # it fights standing on its feet
		e.fly = false
		if e.look != null: e.look.come_down()
	if e.pz_max <= 0.0:   # the first time: the health this kind of fight needs, and its hidden bar
		var own: bool = e.minion or (D().get("own_hp_meta", []) as Array).any(func(q): return e.has_meta(str(q)))
		var k := 1.0 if own else at_level(row.get("hp_k", []), lv_of(e))
		e.max_hp *= k; e.hp *= k
		e.pz_max = float(row.get("poise", num("poise.default", 45.0))) * at_level(val("poise.lv_k", []), lv_of(e)) * (num("poise.elite", 1.6) if e.has_meta("elite") or e.has_meta("alpha") or e.m.get("elder", false) else 1.0)
		e.pz = e.pz_max


## the level its numbers are read at: its own, but never far above yours (a newcomer who strays too far still has a chance)
func lv_of(e) -> float:
	return minf(float(Skills.mon_level(g, e)), maxf(1.0, float(Skills.sk(g).L) / num("lv_k", 1.5)))


## how hard a blow is: its own damage, times the attack's, times what its level needs. Your armour and health are weighed against that level
## too (Player.hurt_by's 100 / (100 + armour) lets next to nothing past from floor 20 on), a void blow meets half of it, and no
## blow takes more of your health than most_hit
func blow(e, q: Dictionary) -> float:
	var p = g.player
	var lv := lv_of(e)
	var def := float(p.st.get("def", 0.0))
	var is_void: bool = e.el_now() == "void"
	var past := _past(e.el_now())
	var K := 100.0 * (1.0 + num("armour_lv", 0.12) * (lv - 1.0))
	var dmg: float = e.dmg * float(q.get("damage", 1.0)) * at_level(e.sk_row.get("dmg_k", 1.0), lv, 1.0) * at_level(e.sk_row.get("hit_k", val("hit_k")), lv) * float(e.M.get("out", 1.0)) * (num("crowd.dmg_k", 1.0) if in_crowd(e) or in_band(e) else 1.0)
	dmg *= K / (K + def * (num("void_def", 0.5) if is_void else 1.0)) / past
	dmg *= pow(p.max_hp / at_level(val("body"), lv), at_level(val("body_k"), lv))   # much health helps half as much as it says, little hurts half as much
	return minf(dmg, most(e))


## the most of your health one blow of it may take (most_hit), as Player.hurt_by wants it: before your armour
func most(e) -> float:
	return at_level(e.sk_row.get("most_hit", val("most_hit")), lv_of(e), 0.4) * g.player.max_hp / _past(e.el_now())


## the share of a blow Player.hurt_by will let past your armour: armour is weighed in blow, so every blow is divided by it
func _past(el: String) -> float:
	return 100.0 / (100.0 + float(g.player.st.get("def", 0.0)) * ((g.gates.void_def() if g.gates else 0.0) if el == "void" else 1.0))


## how much health one monster's next blow may take: whatever landed within tune.half's seconds counts against its share
## (a volley, or two blows of a combination, landed whole one after the other). The first is never cut
func _room(src) -> float:
	var H: Array = val("half"); var sum := 0.0
	src.took = src.took.filter(func(o): return g.time - o[0] < float(H[0]))
	for o in src.took: sum += o[1]
	return INF if sum <= 0.0 else maxf(0.0, float(H[1]) * g.player.max_hp - sum)


## once a frame before the monsters think (world time)
## `held` = how fast what they have thrown or laid goes on (Time Break nearly stops it)
func tick(dt: float) -> void:
	kinds.tick(dt)
	var p = g.player
	var at := Vector2(p.x, p.z)
	if dt > 0.0:
		var v := (at - _lp) / dt if _lp != Vector2.INF else Vector2.ZERO
		if v.length() > 20.0: v = Vector2.ZERO   # set down somewhere else
		pv = pv.lerp(v, 1.0 - exp(-dt * num("lead_k", 12.0)))
	_lp = at
	_ask_t -= dt
	if _ask_t <= 0.0:
		_ask_t = 0.5
		for e in g.enemies: if is_instance_valid(e): ask(e)


# ---------------------------------------------------------------- choosing

## its clock ran out. True: it has begun an attack or waits (its clock is set again). False: it has no table, so
## Enemy.fire goes on with its kit, as ever
func turn(e, d: float, ux: float, uz: float) -> bool:
	if e.sk_on != 1 or e.M.get("single", false): return false
	e.cd = randf_range(0.1, 0.25)   # nothing fits, or it isn't its turn: it looks again in a moment
	if not my_turn(e): return true
	if e.M.get("fumble", 0.0) > 0.0 and randf() < e.M.fumble:
		e.cd = 1.0; g.pop_text(e, "fumble", Color("#c0a080")); return true
	var q := choose(e, d - e.near, off_nose(e, ux, uz))
	if q.is_empty(): return true
	if force == "" and "gap" in q.get("use", []) and randf() > num("gap_open", 0.5): e.cd = randf_range(0.4, 0.9); return true   # it doesn't always throw itself at you: it walks up
	begin(e, q)
	return true


static func off_nose(e, ux: float, uz: float) -> float:
	return absf(rad_to_deg(wrapf(atan2(ux, uz) - e.yaw, -PI, PI)))


## is it in the middle of an attack, by its table or the old way?
static func busy(o) -> bool:
	return o.sk_ph in [1, 2] or o.tell > 0.0 or o.bq > 0 or o.wind > 0.0 or o.hold_t > 0.0 or o.lungeW > 0.0 or o.leapT > 0.0 or o.chW > 0.0 or o.chargeT > 0.0 or o.rollW > 0.0 or o.rollT > 0.0 or o.flameT > 0.0 or o.wst == "rise"


## one of a throng: a Titan's horde, the goblins' hundred. They strike by turns, and softer than one you fight by itself
static func in_crowd(e) -> bool: return e.has_meta("horde") or e.has_meta("army")
## raiders on the plateaus, whoever falls on a wagon: many at once too, and as soft; the next begins a moment after the last has begun
static func in_band(e) -> bool: return e.has_meta("goals") or e.has_meta("wgt")


## may it begin an attack now? Only so many strike at once, and never one from outside your view while another is at you
func my_turn(e) -> bool:
	if g.yorn.troops.at_war(e): return g.yorn.troops.may(e)   # it is not you it strikes at
	if e.no_token or ((in_crowd(e) or in_band(e)) and g.time < _crowd_t): return false
	var n := 0; var elite: bool = e.has_meta("elite")
	for o in g.enemies:
		if o == e or not is_instance_valid(o) or not o.aggro: continue
		if busy(o) and not g.yorn.troops.at_war(o):
			n += 1
			if o.has_meta("elite"): elite = true
	if n >= int(num("most_elite", 1.0) if elite else at_level(val("most"), lv_of(e), 2.0)): return false
	return n == 0 or in_view(e)


## the attacks that fit where you stand, each with how much it feels like it: s metres from its skin to you, ang degrees
## off its nose. use: only those for this (["gap", "ranged"])
func fitting(e, s: float, ang: float, use := []) -> Array:
	var heavy := false   # one heavy blow at a time
	var war: bool = g.yorn.troops.at_war(e)
	for o in g.enemies: if o != e and is_instance_valid(o) and o.sk_ph in [1, 2] and o.sk.get("armor", false) and g.yorn.troops.at_war(o) == war: heavy = true
	var O: Array = []
	for q in e.sk_row.get("attacks", []):
		var name := str(q.name)
		if force != "":
			if name == force: O.append([1.0, q])
			continue
		var w := float(q.get("weight", 1.0))
		if w <= 0.0: continue   # it only ever follows another
		if war and str(q.get("kind", "")) in ["wave", "ring", "spikes", "zone", "lob"]: continue   # (these only ever find you: YornTroops._shots)
		var U: Array = q.get("use", [])
		if not use.is_empty() and not U.any(func(u): return u in use): continue
		var R: Array = q.get("range", [0.0, 2.0])
		if s < float(R[0]) or s > float(R[1]): continue
		var A = q.get("angle", 50.0)
		if ang < (float(A[0]) if A is Array else 0.0) or ang > float(A[1] if A is Array else A): continue
		if float(e.sk_cds.get(name, -1.0)) > g.time: continue
		if int(q.get("phase", 1)) > e.bph: continue
		if heavy and q.get("armor", false): continue
		if name == e.sk_last: w *= num("again", 0.4)
		if g.mind != null: w *= g.mind.mood(e, U)
		O.append([w, q])
	return O


## a weighted random pick of them ({} = none fits)
func choose(e, s: float, ang: float, use := []) -> Dictionary:
	var O := fitting(e, s, ang, use)
	var sum := 0.0
	for o in O: sum += o[0]
	var r := randf() * sum
	for o in O:
		r -= o[0]
		if r <= 0.0: return o[1]
	return O[-1][1] if not O.is_empty() else {}


## it answers something it saw you do, at once, with an attack for that (foe_mind.gd). False: none fits here
func answer(e, use: Array) -> bool:
	if e.sk_ph > 0 or e.stunT > 0.0 or e.retreat_t > 0.0 or not my_turn(e): return false
	var to := Vector2(g.player.x - e.x, g.player.z - e.z)
	var d := maxf(0.001, to.length())
	var q := choose(e, d - e.near, off_nose(e, to.x / d, to.y / d), use)
	return not q.is_empty() and begin(e, q)


## can you see it? (from outside your view an attack cries out first and comes later)
func in_view(e) -> bool:
	var p = g.player
	var to := Vector2(e.x - p.x, e.z - p.z)
	return to.length() < 0.01 or absf(Vector2(-sin(p.yaw), -cos(p.yaw)).angle_to(to)) < deg_to_rad(num("view_deg", 55.0))


# ---------------------------------------------------------------- an attack

## the clip of an attack: [its name, the second its drawn-back pose is reached ("raise"), the second of contact ("hit"), the
## second of the spent pose it recovers in ("open", 0 = none), the second it is taken up from ("from", 0 = its start; a word
## there, "hand" or "mouth", is where a throw leaves the body: strike_kinds.gd)]. A fighting move ("fight/...") knows the first
## four itself
static func clip_of(q: Dictionary) -> Array:
	var c := str(q.get("clip", "attack"))
	var F: Dictionary = FolkClips.fight_def(c) if c.begins_with("fight/") else {}
	var h := float(q.get("hit", F.get("hit", 0.4)))
	return [c, float(q.get("raise", F.get("raise", h * 0.55))), h, float(q.get("open", F.get("open", 0.0))), float(q.get("from", 0.0))]


## it begins attack q: the blow lands 'windup' seconds from now
func begin(e, q: Dictionary, combo := false) -> bool:
	var seen := in_view(e); var sp := kinds.span(e, q)
	var T := sp.x + (0.0 if seen or combo else num("behind_wait", 0.3))
	# two monsters never strike you in the same breath
	var gap := at_level(val("gap"), lv_of(e), 0.4)
	var T0 := T; var war: bool = g.yorn.troops.at_war(e)   # (it is a crown's soldier it strikes at)
	for i in 0 if war else 3:
		for o in g.enemies:
			if o != e and is_instance_valid(o) and o.sk_ph in [1, 2] and not g.yorn.troops.at_war(o):
				var L: float = (o.sk_T - o.sk_t) / maxf(0.1, o.sk_v)
				if absf(T - L) < gap: T = L + gap + 0.001
	if T > T0 + num("gap_most", 0.7): return false
	var act := sp.y; var rec := float(q.get("recovery", 0.6))
	kinds.stop(e)   # (what the one before it left)
	e.sk = q; e.sk_ph = 1; e.sk_t = 0.0; e.sk_T = T; e.sk_act = act; e.sk_end = T + act + rec
	e.sk_go = 0.0; e.sk_snd = false; e.sk_let = false; e.sk_spent = false; e.sk_went = false
	e.sk_dir = Vector2(sin(e.yaw), cos(e.yaw))
	var name := str(q.get("name", ""))
	e.sk_last = name; e.sk_took = 0
	if war: g.yorn.troops.began(e)
	elif in_crowd(e): _crowd_t = g.time + e.sk_end + roll(val("crowd").rest)
	elif in_band(e): _crowd_t = g.time + roll(val("crowd").band)
	if q.has("cooldown"): e.sk_cds[name] = g.time + float(q.cooldown)
	e.cd = e.sk_end + roll(e.sk_row.get("pause", val("pause"))) * (num("phase.pause_k", 0.6) if e.bph > 1 else 1.0)
	e.fw = "off" if randf() < num("foot.after_off", 0.35) else ""   # what it does first once it is over: back off, or any of its moves
	e.kite_t = 0.8 if e.fw != "" else 0.0
	var C := clip_of(q)
	if e.look:
		if str(q.get("kind", "")) == "none": e.look.play_once(C[0])   # nothing lands: the clip as it is
		else: e.look.strike(C[0], C[1], C[2], T, act, rec, C[3], C[4])
	var heavy: bool = q.get("armor", false)
	if str(q.get("cue", "")) != "": _say(e, str(q.cue), float(q.get("cue_vol", -5.0)))
	if not combo and (not seen or heavy or randf() < float(SoundBank.tune("mon.attack_chance", 0.55))): e.voice("attack")
	if heavy and g.feel: g.feel.warn(e, "lunge", T * 0.8)
	if str(q.get("kind", "")) == "pound":   # an area blow: its mark on the ground fills until it lands
		var p = g.player
		if q.has("leap") and g.dun.los(e.x, e.z, p.x, p.z):   # it means to come down where you stand now
			var to := Vector2(p.x - e.x, p.z - e.z).limit_length(float(q.leap) + e.near)
			e.sk_at = Vector2(e.x, e.z) + to
		else: e.sk_at = Vector2(e.x, e.z) + e.sk_dir * float(q.get("ahead", 0.0))
		g.hz({"x": e.sk_at.x, "z": e.sk_at.y, "R": float(q.R), "t": T, "dmg": 0.0, "show": true, "el": e.m.el, "lk": StrikeKinds.look(e, q), "src": e, "c": "#d9b38c",
			"ground": true, "grow": true, "need": true, "cn": e.cancel_n})
	_count("begun", q)
	return true


func _count(what: String, q: Dictionary) -> void:
	stat[what] += 1
	if tally != null:
		var k := "%s %s" % [q.get("name", "?"), what]
		tally[k] = int(tally.get(k, 0)) + 1


func _say(e, snd: String, vol: float) -> void:
	Sfx.play_at("fight", snd, Vector3(e.x, e.eye_y(0.0) + Wild.gy(e.x, e.z), e.z), vol, clampf(1.15 - 0.12 * float(e.m.get("s", 1.0)), 0.7, 1.1))


## the attack is over, or lost (cut: staggered, frozen, out of sight)
func stop(e, cut := true) -> void:
	if e.sk_ph <= 0: return
	kinds.stop(e)
	if cut:
		if e.sk_ph < 3: _count("cut", e.sk); e.cancel_n += 1; e.cd = maxf(minf(e.cd, 2.0), 0.5)
	e.sk_ph = 0; e.sk = {}; e.sk_t = 0.0


## one frame of an attack (Enemy.tick, in place of walking). d, ux, uz: how far you are and which way
func tick_e(e, dt: float, d: float, ux: float, uz: float) -> void:
	var q: Dictionary = e.sk
	e.sk_v = num("slow_k", 0.7) if e.slow > 0.0 else 1.0   # chilled: its blows come slower
	e.sk_t += dt * e.sk_v
	var lt := float(q.get("lunge_t", 0.2))
	var lock := maxf(StrikeKinds.lock(q), lt); var other := StrikeKinds.mine(q)
	if e.sk_ph == 1:
		if e.sk_t < e.sk_T - lock:   # it comes with you while it draws back
			var c: float = d - e.near - float(q.get("creep_to", num("creep_to", 1.2)))
			if c > 0.0 and (not q.has("kind") or q.has("creep")):
				var v: float = e.spd * float(q.get("creep", num("creep", 0.6))) * e.sk_v * float(e.M.get("mv", 1.0))
				var st := minf(c, v * dt)
				g.dun.move(e, ux * st, uz * st, e.wall_r())
		else: _set_line(e, q, lock, lt)
	if e.sk_ph == 2:
		if not e.sk_snd and e.sk_t >= e.sk_T - float(q.get("snd_at", 0.08)):
			e.sk_snd = true
			if str(q.get("snd", "")) != "": _say(e, str(q.snd), float(q.get("vol", -4.0)))
			if g.kit != null and str(q.get("streak", "")) != "": g.kit.streak(e, 0.3, str(q.streak))
		if e.sk_t > e.sk_T - lt and e.sk_go > 0.0:   # the step or leap that carries the blow to you
			var st := minf(e.sk_go, e.sk_gv * dt * e.sk_v)
			e.sk_go -= st
			g.dun.move(e, e.sk_dir.x * st, e.sk_dir.y * st, e.wall_r())
		if e.sk_t >= e.sk_T:   # the active moment
			if not e.sk_let: e.sk_let = true; _let_go(e, q)
			if not e.sk_spent and not other: _touch(e, q)
			if e.sk_t >= e.sk_T + e.sk_act:
				if not e.sk_spent: _count("miss", q)
				e.sk_ph = 3; e.sk_rest = num("rest_s", 1.0)   # the others' turn (tactics)
	elif e.sk_ph == 3:
		var after: float = e.sk_t - e.sk_T
		if not e.sk_went and after >= maxf(num("follow", 0.2), e.sk_act):   # the next of its combination, or not
			e.sk_went = true
			if _go_on(e, q, d - e.near, off_nose(e, ux, uz)): return
		var bk := float(q.get("back", 0.0))
		if bk > 0.0 and after < 0.45: g.dun.move(e, -e.sk_dir.x * bk / 0.35 * dt, -e.sk_dir.y * bk / 0.35 * dt, e.wall_r())   # it springs away again
		if e.sk_t >= e.sk_end: stop(e, false)
	_rise(e, q, lt)
	if other and e.sk_ph > 0: kinds.frame(e, q, dt)


## off the ground: small bodies leap at your chest, where you can see them
func _rise(e, q: Dictionary, lt: float) -> void:
	if q.has("rear") or q.has("tip"):   # a giant rears up as it draws back (degrees), its hind feet where they stand, and leans down into its blow: its jaws come to where you are
		var w: float = e.sk_t - e.sk_T; var come := smoothstep(-lt, 0.0, w)
		var up := sin(deg_to_rad(float(q.get("rear", 0.0)))) * smoothstep(0.0, e.sk_T * 0.6, e.sk_t) * (1.0 - come)
		e.pitch = deg_to_rad(float(q.get("tip", 0.0))) * come * (1.0 - smoothstep(0.0, 0.7, w - e.sk_act)) - asin(up)
		e.bob = up * e.cr / 3.0
	var h := float(q.get("rise", 0.0))
	if h <= 0.0 or e.sk_ph < 2: return
	if e.look: h = minf(h, maxf(0.1, g.dun.ceil_at(e.x, e.z) - e.look.half_h * 2.0 - 0.3))   # a big one has no room to leap high under a roof (it stretches, too)
	var k: float = (e.sk_t - (e.sk_T - lt)) / (lt if q.has("lands") or str(q.get("kind", "")) == "pound" else lt / 0.52)   # it hits you at the top of its leap (a low body is in your sight then); a blow on the ground, as it comes down
	if k <= 0.0 or k >= 1.0: return
	e.bob = sin(k * PI) * h
	if e.look and not e.look.fights: e.pitch = -sin(k * TAU) * num("leap_tip", 0.0) * minf(1.0, h)   # a beast springs nose first and comes down head first


## its line is set: from here on you can step out of it. It aims where you will be
func _set_line(e, q: Dictionary, lock: float, lt: float) -> void:
	var p = g.player
	e.sk_ph = 2
	var fw := Vector2(sin(e.yaw), cos(e.yaw))
	e.sk_dir = fw
	if q.get("tail", false): e.sk_dir = -fw; return   # behind it: only where its tail is
	if float(q.get("arc", 50.0)) >= 180.0: return   # a blow all round it has no line
	var to := Vector2(p.x, p.z) + pv * lock * StrikeKinds.num(q, "lead", num("lead", 0.6)) - Vector2(e.x, e.z)
	var L := to.length()
	var off := deg_to_rad(num("snap_deg", 35.0))
	if L > 0.05: e.sk_dir = fw.rotated(clampf(fw.angle_to(to), -off, off))   # never further round than its body can follow
	if str(q.get("kind", "")) == "pound" and e.sk_at.distance_to(Vector2(e.x, e.z)) > 0.1:   # its mark is set: onto that, wherever you are by now
		to = e.sk_at - Vector2(e.x, e.z); e.sk_dir = to.normalized()
		if q.has("leap"): e.sk_go = maxf(0.0, to.length() - e.near - float(q.get("end", 0.0))); e.sk_gv = e.sk_go / maxf(0.05, lt); return   # (`end` = how far short of it, so a big body doesn't land in your face)
	var most := float(q.get("lunge", 0.0 if q.has("kind") else 0.8)) * num("chase", 1.5)   # further if you are backing away
	e.sk_go = clampf(L - e.near - float(q.get("end", num("end", 0.75))), 0.0, most)
	e.sk_gv = minf(e.sk_go / maxf(0.05, lt), num("lunge_v", 13.0))


## the first instant of the active moment: a spell leaves its hand, the ground breaks
func _let_go(e, q: Dictionary) -> void:
	match str(q.get("kind", "")):
		"cast": e.sk_spent = true; g.attack(e, str(q.do))
		"none": e.sk_spent = true
		"pound":
			if AttackFx.on(): g.kit.play("slam", Vector3(e.sk_at.x, 0.0, e.sk_at.y), {"look": StrikeKinds.look(e, q), "k": float(q.R) * 0.7})
			else: g.fx_ring(Vector3(e.sk_at.x, 0.05, e.sk_at.y), float(q.R), Color("#d9b38c"))
			g.shake(0.2 * float(q.R))
		_: if StrikeKinds.mine(q): kinds.let_go(e, q)
	if q.has("land") and not StrikeKinds.mine(q):   # and what the blow leaves lying
		var at: Vector2 = e.sk_at if str(q.get("kind", "")) == "pound" else Vector2(e.x, e.z) + e.sk_dir * (e.near + float(q.get("reach", 1.0)) * 0.7)
		kinds._leave(e, blow(e, StrikeKinds.patch(q.land)), e.el_now(), str(q.land.get("look", StrikeKinds.look(e, q))), q.land, at.x, at.y)


## every frame of the active moment, until it has found you: does it touch you?
func _touch(e, q: Dictionary) -> void:
	var p = g.player
	var pound := str(q.get("kind", "")) == "pound"
	var to: Vector2 = Vector2(p.x, p.z) - (e.sk_at if pound else Vector2(e.x, e.z))
	var d := to.length()
	if p.jy > float(q.get("over", 0.35 if pound else 9.0)): return   # you are in the air over it
	if pound:
		if d >= float(q.R) + 0.2: return
	elif d > e.near + float(q.get("reach", 1.0)) or (d > 0.05 and absf(e.sk_dir.angle_to(to)) > deg_to_rad(float(q.get("arc", 50.0)))): return
	if not g.dun.los(e.x, e.z, p.x, p.z): return   # never through a wall
	if g.feel and g.feel.dodged(e): e.sk_spent = true; _count("dodge", q); return   # (asked once: it also makes the perfect dodge)
	if p.inv > 0.0: return
	e.sk_spent = true
	land(e, blow(e, q), e.el_now(), q, to.normalized() if pound and d > 0.05 else e.sk_dir)


## it has found you: it hurts, it shoves you, and for a breath nothing else can. src: null when its monster has died since
func land(src, dmg: float, el: String, q: Dictionary, way: Vector2) -> void:
	if src != null and g.yorn.in_land and g.yorn.troops.struck(src, q): return   # a soldier stood in your place
	if g.powers.safe(): return   # a ghost, or in the middle of a dash or a leap (or it struck your copy): it neither hurts, shoves nor slows you
	var p = g.player; var po := float(q.get("poise", 30.0))
	_count("hit", q)
	var hp0: float = p.hp
	p.hurt_by(dmg if src == null else minf(dmg, _room(src) / _past(el)), el, src)
	if src != null: src.took.append([g.time, hp0 - p.hp])
	p.jolt(way * float(q.get("push", num("push", 0.45) * po / 100.0)), po)
	if q.has("slow"): p.slow_t = maxf(p.slow_t, float(q.slow)); p.slow0 = p.slow_t
	p.inv = maxf(p.inv, num("p_inv", 0.3))


## after a blow: the next of its combination if you are still in reach; if you slipped away, sometimes a gap closer
func _go_on(e, q: Dictionary, s: float, ang: float) -> bool:
	var N: Array = q.get("next", [])
	if N.is_empty() or (force != "" and not str(q.name).begins_with(force)) or not my_turn(e): return false
	var reach := false
	for n in N:   # [name, chance, from which phase]
		var o := find(e.sk_row, str(n[0]))
		if o.is_empty() or (n.size() > 2 and int(n[2]) > e.bph): continue
		if s > float(o.range[1]) + num("slack", 0.3): continue
		reach = true
		if randf() < float(n[1]) * (num("phase.combo_k", 1.35) if e.bph > 1 else 1.0): return begin(e, o, str(q.get("kind", "")) != "blink")   # (out of a blink it comes like a new attack: later when it stands behind you)
	if reach or randf() >= num("chase_gap", 0.3): return false
	var c := choose(e, s, ang, ["gap"])
	return not c.is_empty() and begin(e, c, true)


# ---------------------------------------------------------------- your blows on it

## you hit a monster with a table (CombatFeel._poise): it drains the hidden bar. Empty: it staggers, open and hurt more.
## Otherwise a solid blow may break off a wind-up, now and then; a heavy attack (armor) goes through anything but a stagger
func struck(e, w: Dictionary, heavy: bool, crit: bool) -> void:
	e.sk_side = g.feel.swing_dir if g.feel else 0.0
	if e.stag > 0.0: return
	var B: Dictionary = val("poise.by", {})
	var P: Array = B.get(str(w.get("pat", "")), B.get("else", [8, 16]))
	var a := float(P[1] if heavy else P[0])
	e.pz -= a * (num("poise.crit", 1.25) if crit else 1.0)
	e.pz_t = 0.0
	if e.pz <= 0.0:
		stat.broken += 1
		var t := float(e.sk_row.get("stagger", num("poise.stagger", 2.5)))
		g.feel.stagger(e, t)
		e.stag = t; e.pz = e.pz_max
		_say(e, "poise_break", -2.0)
	elif not e.sk.get("armor", false) and e.stunT <= 0.0 and (heavy or (a >= num("poise.flinch_from", 8.0) and g.time >= e.flinch_at)):
		e.flinch_at = g.time + num("poise.flinch_every", 3.0)
		if e.sk_ph in [1, 2]: stop(e)
		if e.sk_ph != 3: e.stunT = num("poise.flinch", 0.35); e.big_hit = true
	if e.stag > 0.0 or e.sk_ph > 0: return
	e.sk_took += 1   # you go on and on at it while it gathers itself: it has had enough, and answers
	if e.react_t <= 0.0 and e.sk_took >= int(num("react.greed_n", 2.0)) and randf() < num("react.greed", 0.6): e.react_t = maxf(0.0, e.stunT) + roll(val("react.wait"))


# ---------------------------------------------------------------- between attacks

## between attacks it is patient: it circles, steps in, backs off or stands, always facing you, a little while each.
## False: it is still on its way to you (its own way of moving, and tactics, as ever)
func pace(e, dt: float, d: float, ux: float, uz: float, sp: float, sees: bool) -> bool:
	if e.sk_on != 1 or not sees or e.retreat_t > 0.0 or e.under or not e.sk_row.get("pace", true): return false
	if not e.retreated and e.hp < e.max_hp * Tactics.num("retreat.hp", 0.3) and g.tactics and not g.tactics.skip(e): return false   # badly hurt: tactics says first whether it falls back (once a life)
	var st: float = e.near + (Tactics.num("slots.hold_ring", 2.6) if e.no_token else float(e.sk_row.get("stand", num("stand", 1.3))))
	var own := Vector2.ZERO
	if e.no_token and e.slot_a != INF:   # it waits its turn: about its own place round you (tactics)
		own = Vector2(g.player.x, g.player.z) + Vector2(cos(e.slot_a), sin(e.slot_a)) * st - Vector2(e.x, e.z)
		if own.length() > 1.1: return false
	elif d > st + num("foot.near", 0.5) + (num("foot.off_m", 0.8) if e.fw == "off" else 0.0): return false
	e.sk_pace = true
	e.kite_t -= dt
	if e.kite_t <= 0.0:
		e.kite_t = roll(val("foot.time"))
		var F: Dictionary = e.sk_row.get("moves", val("foot.moves", {}))
		var sum := 0.0
		for k in F: sum += float(F[k])
		var r := randf() * sum
		for k in F:
			r -= float(F[k]); e.fw = str(k)
			if r <= 0.0: break
		e.kside = 1.0 if randf() < 0.5 else -1.0
	if own.length() > 0.3: e.kside = 1.0 if own.dot(Vector2(-uz, ux)) > 0.0 else -1.0   # its circling brings it there
	var ready: bool = e.cd <= 0.3 and not e.no_token
	var want: float = st - (num("foot.in_m", 0.45) if e.fw == "in" or ready else 0.0) + (num("foot.off_m", 0.8) if e.fw == "off" and not ready else 0.0)
	var v := Vector2.ZERO
	if d < want - 0.15: v = Vector2(-ux, -uz) * num("foot.back", 0.45)
	elif d > want + 0.15 and (e.fw != "hold" or d > st + 0.4): v = Vector2(ux, uz) * num("foot.fwd", 0.5)
	if e.fw == "circle":
		var sd: Vector2 = Vector2(-uz, ux) * e.kside
		if g.dun.collide(e.x + sd.x * 0.6, e.z + sd.y * 0.6, e.wall_r()): e.kside = -e.kside; sd = Vector2.ZERO
		v = v * 0.5 + sd * num("foot.side", 0.4)
	if e.ai == "hop":   # a slime goes in hops, whichever way
		var hop: float = fmod(g.time * 1.3 + e.ph, 1.0)
		var air := sin(hop / 0.5 * PI) if hop < 0.5 else 0.0
		v *= DB.mv("hop_k", 2.4) * air; e.bob = air * 0.3
	if v != Vector2.ZERO: g.dun.move(e, v.x * sp, v.y * sp, e.wall_r())
	return true
