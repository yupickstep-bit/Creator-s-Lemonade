class_name YornWar
extends RefCounted
## The eternal war of the Yornlands as numbers: two crowns, ten strongholds, the cocoons and one Great Beast
## (docs/Yornlands_Spec.md). It goes on in the background, one step a minute of real time, and is saved whole in
## prog.yorn (a world key). No nodes here: everything works on that one Dictionary, Y, and the numbers and the news are in
## data/yornlands.json. What stands, walks and fights near you is scripts/yorn/yornlands.gd, which reads Y and changes it
## only through the functions below.
##   Y = {v, t0, last, n (steps so far), cid, sworn, task, st {kingdom: standing}, slain {beast: n}, tamed {beast: 1}, news [[step, text]],
##        k {kingdom: {str, sup, until, won [steps]}}, o {hold: {own ("" = nobody), gar, dmg 0..1, until, ch (times it changed hands)}},
##        c [{id, k, x, z, at, len, cl {kingdom: claim}}], b null or {id, x, z, hx, hz, tx, tz, at, hp (0..1, once you hurt it)}}

const DATA := "res://data/yornlands.json"
const KS: Array[String] = ["varrowmark", "saelith"]
const V := 1

static var _D := {}
static var live: Array = []        # the strongholds near you: what happens there happens before your eyes, not in here
static var beast_live := false     # the Great Beast walks as a real monster near you
static var here := Vector2.INF     # where you stand in the Yornlands (INF: you're not there)
static var shout: Array = []       # news nobody has told you yet
static var events: Array = []      # things to put near you: "merchant", "rumour"
static var gone: Array = []        # cocoons that ended this step: [id, how ("cut", "sealed", "hatch", "dark"), x, z]
static var rng := RandomNumberGenerator.new()
static var _seen: Dictionary       # the war last checked for missing parts


static func D() -> Dictionary:
	if _D.is_empty():
		var f := FileAccess.open(DATA, FileAccess.READ)
		if f:
			var j = JSON.parse_string(f.get_as_text())
			if j is Dictionary: _D = j
	return _D


static func W() -> Dictionary: return D().war
static func kd(k: String) -> Dictionary: return D().kingdoms.get(k, {})
static func foe_of(k: String) -> String: return "saelith" if k == "varrowmark" else "varrowmark"
static func hold_name(id: String) -> String: return str(D().holds.get(id, {}).get("n", id))
static func is_cap(id: String) -> bool: return id == kd("varrowmark").cap or id == kd("saelith").cap
static func beast_d(id: String) -> Dictionary: return D().beasts.get(id, {})
static func days(n: float) -> int: return roundi(n * float(W().day))   # days of the sky, in steps
static func _roll(r: Array) -> float: return rng.randf_range(float(r[0]), float(r[1]))


static func camp(id: String) -> Dictionary:
	for C in Realms.camps:
		if C.id == id: return C
	return {}


static func at(id: String) -> Vector2:
	var C := camp(id)
	return Vector2(C.x + 0.5, C.z + 0.5) if not C.is_empty() else Vector2.INF


## the stronghold nearest a place
static func hold_near(x: float, z: float) -> String:
	var best := ""; var bd := INF
	for C in Realms.camps:
		var d := Vector2(C.x - x, C.z - z).length()
		if d < bd: bd = d; best = C.id
	return best


## whose capital is nearer: how the strongholds are shared out at the start, and which crown a house knelt to
static func crown_near(id: String) -> String:
	var p := at(id)
	return "varrowmark" if p.distance_to(at(kd("varrowmark").cap)) < p.distance_to(at(kd("saelith").cap)) else "saelith"


# ---------------------------------------------------------------- the saved state

static func fresh(now: float) -> Dictionary:
	var w := W()
	var Y := {"v": V, "t0": now, "last": now, "n": 0, "cid": 0, "sworn": "", "task": null, "st": {}, "slain": {}, "tamed": {}, "news": [], "k": {}, "o": {}, "c": [], "b": null}
	for k in KS:
		Y.k[k] = {"str": float(w.start), "sup": 1.0, "until": 0, "won": []}; Y.st[k] = 0
	for C in Realms.camps:
		Y.o[C.id] = {"own": crown_near(C.id), "gar": float(w.cap_garrison if is_cap(C.id) else w.garrison), "dmg": 0.0, "until": 0, "ch": 0}
	for q in [0.35, 0.6]:   # the war was there before you: two cocoons already on their way
		if new_cocoon(Y, false): Y.c[-1].at = -int(float(Y.c[-1].len) * float(q))
	return Y


## the war of this world, made the first time it's asked for. An older save's standing with the ten camps goes to the crown each
## house knelt to
static func of(g) -> Dictionary:
	var Y = g.prog.get("yorn")
	if not (Y is Dictionary) or not Y.has("o"):
		Y = fresh(Time.get_unix_time_from_system()); g.prog.yorn = Y
		_carry(g.prog, Y)
	elif not is_same(Y, _seen): _mend(Y)
	_seen = Y
	return Y


static func _carry(prog: Dictionary, Y: Dictionary) -> void:
	var P = prog.get("prep")
	if not (P is Dictionary) or P.is_empty(): return
	for k in KS:
		var best := 0
		for h in kd(k).houses: best = maxi(best, int(P.get(h, 0)))
		for r in D().old_standing:
			if best >= int(r[0]): Y.st[k] = int(r[1]); break
	Y.old = 1   # you knew the ten camps: the first time you come back, somebody tells you (yornlands.gd)


## what a damaged or older save is missing is put back
static func _mend(Y: Dictionary) -> void:
	var F := fresh(float(Y.get("last", Time.get_unix_time_from_system())))
	for key in F:
		if not Y.has(key) or (F[key] != null and Y[key] == null): Y[key] = F[key]
	for grp in ["k", "o", "st"]:
		if not (Y[grp] is Dictionary): Y[grp] = F[grp]
		for id in F[grp]:
			if not Y[grp].has(id): Y[grp][id] = F[grp][id]
			elif F[grp][id] is Dictionary:
				for q in F[grp][id]:
					if not Y[grp][id].has(q): Y[grp][id][q] = F[grp][id][q]
	Y.c = Y.c.filter(func(c): return c is Dictionary and c.has("x") and c.has("cl"))
	if Y.b is Dictionary and not D().beasts.has(Y.b.get("id", "")): Y.b = null


## every step that is due by now (the war went on while you were away, at most a few hours of it). How many were taken
static func catch_up(Y: Dictionary, now: float) -> int:
	var w := W()
	if now < float(Y.last): Y.last = now   # the clock was set back
	var due := int((now - float(Y.last)) / float(w.step))
	if due <= 0: return 0
	var n := mini(due, int(w.catch))
	for i in n: step(Y)
	Y.last = now if due > n else float(Y.last) + due * float(w.step)
	return n


# ---------------------------------------------------------------- one step of the war

static func step(Y: Dictionary) -> void:
	var w := W()
	Y.n = int(Y.n) + 1
	for k in KS:
		var K: Dictionary = Y.k[k]
		if float(K.sup) < 1.0 and Y.n >= int(K.until): K.sup = 1.0
		K.str = clampf(float(K.str) + float(w.regain) * float(K.sup), float(w.low), float(w.max))
		K.won = K.won.filter(func(t): return Y.n - int(t) < days(D().cocoons.won_days))
	_hold(Y, Y.o.keys()[rng.randi() % Y.o.size()])
	for id in Y.o:
		var o: Dictionary = Y.o[id]
		if o.own == "": continue
		o.gar = minf(float(w.cap_garrison if is_cap(id) else w.garrison), float(o.gar) + float(w.recover))
		o.dmg = maxf(0.0, float(o.dmg) - float(w.repair))
	_guard(Y)
	_cocoons(Y)
	_beast(Y)
	if rng.randf() < float(w.event): _event(Y)


static func near_beast(Y: Dictionary, x: float, z: float) -> bool:
	return Y.b != null and Vector2(float(Y.b.x) - x, float(Y.b.z) - z).length() < float(W().beast_r)


static func _hold(Y: Dictionary, id: String) -> void:
	if id in live: return
	var w := W(); var o: Dictionary = Y.o[id]; var p := at(id)
	if near_beast(Y, p.x, p.y):
		if o.own != "" and not beast_live: maul(Y, id, float(w.beast_gar))
		return
	if o.own == "":
		if Y.n >= int(o.until): settle(Y, id, KS[rng.randi() % 2])
		return
	if rng.randf() >= float(w.battle): return
	var d: String = o.own; var a := foe_of(d)
	var A: float = float(Y.k[a].str) * float(kd(a).att) * _roll(w.roll)
	var P: float = (float(o.gar) * float(w.w_gar) + float(Y.k[d].str) * float(w.w_str)) * float(kd(d).def) * _roll(w.roll)
	var won := A > P and not is_cap(id)
	for k in [a, d]:   # both sides bleed, the loser more
		Y.k[k].str = maxf(float(w.low), float(Y.k[k].str) * (1.0 - float(w.loss.won if (k == a) == won else w.loss.lost)))
	if won: take(Y, id, a); return
	o.gar = maxf(10.0, float(o.gar) - float(w.held_gar)); o.dmg = minf(1.0, float(o.dmg) + float(w.dmg_held))
	note(Y, "capheld" if is_cap(id) else "held", {"a": kd(a).n, "r": kd(d).n, "o": hold_name(id)})


## a stronghold changes hands (a capital never does)
static func take(Y: Dictionary, id: String, k: String, how := "taken") -> bool:
	var o: Dictionary = Y.o[id]; var was: String = o.own
	if is_cap(id) or was == k: return false
	var w := W()
	o.own = k; o.gar = float(w.won_gar); o.dmg = minf(1.0, float(o.dmg) + float(w.dmg_taken)); o.until = 0; o.ch = int(o.ch) + 1
	if how == "taken" and was == "": how = "settled"
	# "stretched" is told from the loser's side: {a} lost it, {r} has it
	note(Y, how, {"a": kd(was).n, "r": kd(k).n, "o": hold_name(id)} if how == "stretched" else {"a": kd(k).n, "r": kd(was).get("n", ""), "o": hold_name(id)})
	return true


static func settle(Y: Dictionary, id: String, k: String) -> void:
	Y.o[id].dmg = 0.0; take(Y, id, k, "settled")
	Y.o[id].dmg = 0.0


## soldiers of a stronghold died: a garrison never falls below nothing. A capital keeps a few whatever happens
static func hurt(Y: Dictionary, id: String, n: float) -> void:
	Y.o[id].gar = maxf(10.0 if is_cap(id) else 0.0, float(Y.o[id].gar) - n)


## a Great Beast at the walls
static func maul(Y: Dictionary, id: String, n: float) -> void:
	hurt(Y, id, n)
	var o: Dictionary = Y.o[id]
	o.dmg = minf(1.0, float(o.dmg) + float(W().beast_dmg))
	if float(o.gar) <= 0.0: leave(Y, id, "overrun", W().overrun_days)
	else: note(Y, "mauled", {"b": beast_d(Y.b.id).n if Y.b != null else "Something", "o": hold_name(id)})


## a stronghold stands empty for some days
static func leave(Y: Dictionary, id: String, how: String, for_days: float) -> void:
	if is_cap(id): return
	var o: Dictionary = Y.o[id]
	note(Y, how, {"a": kd(o.own).get("n", ""), "o": hold_name(id), "b": beast_d(Y.b.id).n if Y.b != null else ""})
	o.own = ""; o.gar = 0.0; o.until = Y.n + days(for_days)


static func held(Y: Dictionary, k: String) -> int:
	return Y.o.values().filter(func(o): return o.own == k).size()


## neither side may win for good: when one is too strong, something happens to it or for the other
static func _guard(Y: Dictionary) -> void:
	var G: Dictionary = W().guard; var s := ""
	for k in KS:
		if held(Y, k) >= int(G.holds): s = k
	if s == "":
		for k in KS:
			if float(Y.k[k].str) > float(G.ratio) * float(Y.k[foe_of(k)].str): s = k
	if s == "" or rng.randf() >= float(G.chance): return
	var r := foe_of(s)
	match rng.randi() % 4:
		0: Y.k[r].str = minf(float(W().max), float(Y.k[r].str) + float(G.levy)); note(Y, "levy", {"a": kd(r).n})
		1: Y.k[s].sup = float(G.supply); Y.k[s].until = Y.n + days(G.supply_days); note(Y, "wagons", {"a": kd(s).n})
		2: Y.k[s].str = maxf(float(W().low), float(Y.k[s].str) * float(G.storm)); note(Y, "storm", {"a": kd(s).n})
		3:
			var far := ""; var fd := 0.0; var c := at(kd(s).cap)
			for id in Y.o:
				if Y.o[id].own == s and not is_cap(id) and not id in live and at(id).distance_to(c) > fd: fd = at(id).distance_to(c); far = id
			if far != "": take(Y, far, r, "stretched")


# ---------------------------------------------------------------- the cocoons

## open plateau ground: firm for a few metres round, and clear of the strongholds
static func open_at(x: float, z: float) -> bool:
	for q: Vector2 in [Vector2.ZERO, Vector2(7, 0), Vector2(-7, 0), Vector2(0, 7), Vector2(0, -7)]:
		if Wild.sp_f(int(x + q.x) >> 2, int(z + q.y) >> 2) != 0 or Wild.land_at(x + q.x, z + q.y) != "shattered": return false
	for C in Realms.camps:
		if Vector2(C.x - x, C.z - z).length() < float(D().cocoons.clear): return false
	return true


## a place on open ground r0..r1 from a point, or INF
static func open_near(x: float, z: float, r0: float, r1: float) -> Vector2:
	for t in 60:
		var a := rng.randf() * TAU; var r := rng.randf_range(r0, r1)
		var q := Vector2(roundf(x + cos(a) * r) + 0.5, roundf(z + sin(a) * r) + 0.5)
		if open_at(q.x, q.y): return q
	return Vector2.INF


static func _pick(T: Dictionary, wk := "w") -> String:
	var sum := 0.0
	for k in T: sum += float(T[k][wk])
	var r := rng.randf() * sum
	for k in T:
		r -= float(T[k][wk])
		if r < 0.0: return k
	return T.keys()[-1]


static func new_cocoon(Y: Dictionary, tell := true) -> bool:
	var c := D().cocoons as Dictionary
	var C: Dictionary = Realms.camps[rng.randi() % Realms.camps.size()]
	var q := open_near(C.x, C.z, float(c.away[0]), float(c.away[1]))
	if q == Vector2.INF or Y.c.any(func(o): return Vector2(float(o.x), float(o.z)).distance_to(q) < 120.0): return false
	var k := _pick(c.kinds)
	lay(Y, q, k)
	if tell: note(Y, "cocoon", {"o": hold_name(hold_near(q.x, q.y)), "k": "" if k == "common" else c.kinds[k].n + " "})
	return true


## a new cocoon on this spot, `p` (0..1) of its way already gone
static func lay(Y: Dictionary, q: Vector2, k := "common", p := 0.0) -> Dictionary:
	var c := D().cocoons as Dictionary
	var n := roundi(days(c.days) * float(c.kinds[k].t) * rng.randf_range(1.0 - float(c.spread), 1.0 + float(c.spread)))
	Y.cid = int(Y.cid) + 1
	Y.c.append({"id": Y.cid, "k": k, "x": q.x, "z": q.y, "at": int(Y.n) - int(n * p), "len": n, "cl": {"varrowmark": 0.0, "saelith": 0.0}})
	return Y.c[-1]


static func cocoon(Y: Dictionary, id: int) -> Dictionary:
	for c in Y.c:
		if int(c.id) == id: return c
	return {}


## how far a cocoon is, 0..1, and its stage 0..3 (Dormant, Awakening, Growing, Critical)
static func ripe(Y: Dictionary, c: Dictionary) -> float: return clampf((int(Y.n) - int(c.at)) / maxf(1.0, float(c.len)), 0.0, 1.0)
static func stage(Y: Dictionary, c: Dictionary) -> int:
	var p := ripe(Y, c); var s := 0
	for i in D().cocoons.at.size():
		if p >= float(D().cocoons.at[i]): s = i
	return s


static func _cocoons(Y: Dictionary) -> void:
	var T: Dictionary = D().cocoons
	for c: Dictionary in Y.c.duplicate():
		var o := hold_name(hold_near(float(c.x), float(c.z)))
		var slow := float(T.near_beast) if near_beast(Y, float(c.x), float(c.z)) else 1.0
		var win := ""
		for k in KS:
			var K: Dictionary = Y.k[k]
			c.cl[k] = float(c.cl[k]) + float(T.claim) * float(K.str) / 100.0 * float(K.sup) / (1.0 + float(T.won_slow) * K.won.size()) * _roll(T.roll) * slow
			if float(c.cl[k]) >= 100.0 and (win == "" or float(c.cl[k]) > float(c.cl[win])): win = k
		if win != "": claim(Y, c, win)
		elif ripe(Y, c) >= 1.0:
			Y.c.erase(c)
			var b := hatch(Y, c)
			gone.append([int(c.id), "hatch" if b != "" else "dark", float(c.x), float(c.z)])
			note(Y, "hatch" if b != "" else "dark", {"o": o, "b": beast_d(b).get("n", "")})
	if Y.c.size() < int(T.max) and rng.randf() < float(T.chance): new_cocoon(Y)


## a crown takes a cocoon: Varrowmark cuts the heart out, Saelith seals it
static func claim(Y: Dictionary, c: Dictionary, k: String) -> void:
	Y.c.erase(c)
	var how := "cut" if k == "varrowmark" else "sealed"
	Y.k[k].str = minf(float(W().max), float(Y.k[k].str) + float(D().cocoons.prize)); Y.k[k].won.append(Y.n)
	gone.append([int(c.id), how, float(c.x), float(c.z)])
	note(Y, how, {"a": kd(k).n, "o": hold_name(hold_near(float(c.x), float(c.z)))})


# ---------------------------------------------------------------- the Great Beast (one at a time)

## what climbs out: by weight, the rare cocoons lean to the rare beasts; a beast you tamed is yours and doesn't come back
static func hatch(Y: Dictionary, c: Dictionary, which := "") -> String:
	if Y.b != null: return ""
	if which == "":
		var P := {}; var fav := float(D().cocoons.kinds[c.k].fav)
		for id in D().beasts:
			if not Y.tamed.has(id): P[id] = {"w": pow(float(D().beasts[id].w), fav)}
		which = _pick(P)
	Y.b = {"id": which, "x": float(c.x), "z": float(c.z), "hx": float(c.x), "hz": float(c.z), "tx": float(c.x), "tz": float(c.z), "at": Y.n}
	beast_goal(Y)
	return which


## where it wants to be next, by its ways
static func beast_goal(Y: Dictionary) -> void:
	var b: Dictionary = Y.b; var q := Vector2.INF
	match str(beast_d(b.id).ways):
		"home": q = open_near(float(b.hx), float(b.hz), 60.0, 420.0)
		"nest": q = open_near(float(b.hx), float(b.hz), 20.0, 200.0)
		"cocoons":
			var bd := INF
			for c in Y.c:
				var d := Vector2(float(c.x) - float(b.x), float(c.z) - float(b.z)).length()
				if d > 40.0 and d < bd: bd = d; q = Vector2(float(c.x) + 12.0, float(c.z))
		"camps": q = at(Realms.camps[rng.randi() % Realms.camps.size()].id)
		"shy":
			for t in 12:
				q = open_near(float(b.x), float(b.z), 200.0, 700.0)
				if q != Vector2.INF and at(hold_near(q.x, q.y)).distance_to(q) > 300.0 and (here == Vector2.INF or q.distance_to(here) > 200.0): break
	if q == Vector2.INF: q = open_near(float(b.x), float(b.z), 120.0, 900.0)
	if q != Vector2.INF: b.tx = q.x; b.tz = q.y


static func _beast(Y: Dictionary) -> void:
	if Y.b == null: return
	var B: Dictionary = D().beast; var b: Dictionary = Y.b; var age: int = int(Y.n) - int(b.at)
	if beast_live: return   # it walks by itself, near you
	if b.has("hp"): b.hp = minf(1.0, float(b.hp) + float(B.heal))   # what you did to it closes slowly
	var p := Vector2(float(b.x), float(b.z)); var to := Vector2(float(b.tx), float(b.tz)); var far := float(B.roam) * float(beast_d(b.id).speed)
	if p.distance_to(to) <= far: b.x = to.x; b.z = to.y; beast_goal(Y)
	else: p += (to - p).normalized() * far; b.x = p.x; b.z = p.y
	if age > days(B.safe_days) and rng.randf() < float(B.hunt):
		var s := float(Y.k.varrowmark.str); var k: String = KS[0] if rng.randf() * (s + float(Y.k.saelith.str)) < s else KS[1]
		Y.k[k].str = minf(float(W().max), float(Y.k[k].str) + float(B.hunt_str))
		note(Y, "hunted", {"a": kd(k).n, "b": beast_d(b.id).n}); Y.b = null
	elif age > days(B.gone_days): note(Y, "gone", {"b": beast_d(b.id).n}); Y.b = null


# ---------------------------------------------------------------- what else happens in a war

static func _event(Y: Dictionary) -> void:
	var E := {}
	for id in D().events:
		if here != Vector2.INF or not D().events[id].get("near", false): E[id] = D().events[id]
	var id := _pick(E); var e: Dictionary = E[id]; var k: String = KS[rng.randi() % 2]; var h: String = Realms.camps[rng.randi() % Realms.camps.size()].id
	var a := {"a": kd(k).n, "o": hold_name(h)}
	match id:
		"feast", "levies": Y.k[k].str = minf(float(W().max), float(Y.k[k].str) + float(e.str))
		"shortage": Y.k[k].sup = float(e.sup); Y.k[k].until = Y.n + days(e.days); a.x = e.of[rng.randi() % e.of.size()]
		"abandon":
			var L: Array = Y.o.keys().filter(func(q): return Y.o[q].own != "" and not is_cap(q) and not q in live and float(Y.o[q].gar) < float(e.below))
			if not L.is_empty(): leave(Y, L[rng.randi() % L.size()], "abandon", e.days)
			return
		"merchant", "rumour": events.append(id)
	note(Y, id, a)


## a line for the news: one of a few ways to say it. Kept, newest last, and told to you if you're in the land
static func note(Y: Dictionary, key: String, a := {}) -> String:
	var L: Array = D().news[key]
	var s := str(L[rng.randi() % L.size()]).format(a)
	Y.news.append([Y.n, s])
	while Y.news.size() > int(W().news): Y.news.pop_front()
	if not key in D().quiet: shout.append(s)
	return s


## the last n lines, newest first: ["Two days ago", text]
static func news(Y: Dictionary, n := 6) -> Array:
	var out: Array = []
	for i in range(Y.news.size() - 1, -1, -1):
		if out.size() >= n: break
		var d := (int(Y.n) - int(Y.news[i][0])) / int(W().day)
		out.append(["Today" if d <= 0 else ("Yesterday" if d == 1 else "%d days ago" % d), str(Y.news[i][1])])
	return out


# ---------------------------------------------------------------- you and the two crowns

static func standing(Y: Dictionary, k: String) -> int: return int(Y.st.get(k, 0))
static func hostile(Y: Dictionary, k: String) -> bool: return k != "" and standing(Y, k) <= int(D().standing.hostile)
static func add_standing(Y: Dictionary, k: String, v: int) -> void:
	if k in KS: Y.st[k] = clampi(standing(Y, k) + v, int(D().standing.min), int(D().standing.max))


static func standing_name(Y: Dictionary, k: String) -> String:
	var s := "a stranger"
	for r in D().standing.names:
		if standing(Y, k) >= int(r[0]): s = str(r[1])
	return s


## swear to a crown ("" = to neither). Its rival takes it badly; walking away from an oath costs what the oath gave. A crown
## that has turned on you ends it itself: that costs nothing more, and nobody says you left
static func swear(Y: Dictionary, k: String, who := "Someone") -> void:
	if k == str(Y.sworn): return
	var S: Dictionary = D().standing
	if str(Y.sworn) != "":
		var cast := hostile(Y, Y.sworn)
		if not cast: add_standing(Y, Y.sworn, int(S.leave))
		if k == "": note(Y, "cast" if cast else "left", {"p": who, "a": kd(Y.sworn).n})
	Y.sworn = k
	if k == "": return
	add_standing(Y, k, int(S.swear)); add_standing(Y, foe_of(k), int(S.rival))
	note(Y, "swore", {"p": who, "a": kd(k).n})


## you broke a cocoon open
static func broke(Y: Dictionary, id: int, who := "Someone") -> void:
	var c := cocoon(Y, id)
	if c.is_empty(): return
	Y.c.erase(c)
	add_standing(Y, "saelith", int(D().standing.cocoon_saelith)); add_standing(Y, Y.sworn, int(D().standing.cocoon_sworn))
	note(Y, "broke", {"p": who, "o": hold_name(hold_near(float(c.x), float(c.z)))})


## you killed the Great Beast, or tamed it
static func beast_done(Y: Dictionary, tamed: bool, who := "Someone") -> void:
	if Y.b == null: return
	var id: String = Y.b.id; var T: Dictionary = Y.tamed if tamed else Y.slain
	T[id] = int(T.get(id, 0)) + 1
	for k in KS: add_standing(Y, k, int(D().beast.standing))
	note(Y, "tamed" if tamed else "slew", {"p": who, "b": beast_d(id).n})
	Y.b = null; beast_live = false


## every Great Beast has been killed or tamed at least once
static func all_beasts(Y: Dictionary) -> bool:
	return D().beasts.keys().all(func(id): return Y.slain.has(id) or Y.tamed.has(id))
