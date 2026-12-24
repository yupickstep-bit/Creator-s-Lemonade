extends Node
class_name Powers
## The powers (owner, 23 Dec 2026): 71 of them, bought with Power EXP or earned in missions. Up to four are equipped and
## only those work; different powers multiply each other (up to _tune.cap) and some pairs fuse. Nothing to do with skill
## points or the 13 traditions (spec.gd).
## Every power is a row in data/powers.json built from shared effects. This file holds what is yours (purse, ranks, slots),
## adds the effects up, and is asked by the game at each blow, wound, kill and step. What an active power does when it is
## used is power_moves.gd; what fights beside you power_allies.gd; how it all looks power_looks.gd; the missions
## power_missions.gd; the page and the HUD powers_ui.gd.
##
## fx: what a passive power does while it is equipped, and an active one while it runs. k is one of
##   mul     your blows hit harder. if: on fist momentum rage chilled behind dodged lone big crowd dying night riding gold living
##   stat    s: hp crit critd ls pcd overflow reach fspd (punches) aspd (any weapon) spd stam over twin defl
##   hit     do: burn chill poison execute      on a blow of yours
##   hurt    do: thorns chill                   when you are hurt
##   kill    do: cut fire blast                 when a foe falls
##   pulse   do: zap trample spin               again and again
##   charge twice titan mend dr, and flag s: nostam giant timebreak limit catch cloud shell blades ghost afterimage
## do: what using an active power does: dash wave blink next bolts on summon cone rocket launch grab meteor nova shell veil
##   daggers beam sun wild (power_moves.gd)
##
## There are three kinds of blow (kind): 1 your own weapon, shot or punch; 2 a power's own blow (its item carries "pw");
## 0 a spark of another: lightning, doubles, thorns, shadows, wolves, explosions. Only 1 and 2 set anything off, so nothing
## can loop. The one chain is explosions and fire at a foe's death: a foe dies once, and the next waits _tune.chain_gap.

const HITS := {"cat": "atk", "name": "ability", "pat": "nova", "elems": [], "traits": [], "dmg": 0.0, "ench": [], "sock": [], "rar": 0, "mod": "", "spark": true}

static var D := {}           # data/powers.json
static var R := {}           # power id -> its row (i = its number, 1 to 71)
static var IDS: Array = []   # the ids in the owner's order
static var FU := {}          # fusion id -> its row

var g
var moves: PowerMoves
var allies = null            # power_allies.gd
var looks = null             # power_looks.gd
var mis = null               # power_missions.gd
var ui = null                # powers_ui.gd
var clock := 0.0
var on := {}                 # timed powers at work: id -> {r: rank, t: when it ends, T: how long it lasts, wild: not from a slot}
var cd := {}                 # id -> seconds until it is ready again
var cd0 := {}                # ... of how many
var acts: Array = []         # [when, Callable]: what happens a moment later
var next: Array = []         # what waits for your next blow: {id, m: times, t: until, used: the frame it was spent in}
var chg := 0.0               # Charge
var _half := false           # it has struck at the half of a doubled Charge
var mom := 0                 # Momentum
var mom_t := -99.0
var kills: int:              # foes slain since you last died (Living Weapon); kept with your save
	get: return int(S().get("kills", 0))
	set(v): S().kills = v
var dodged := -99.0          # when your last perfect dodge was
var hurt_at := -99.0         # when you were last hurt
var still := 0.0             # how long you have stood still
var shield := 0.0            # health past full (Overheal)
var shell := 0.0             # what the Guardian Shell can still take
var over := {"id": "", "t": -99.0, "v": 0.0}   # Overflow: until when, and which power began it
var blinked = null           # the foe you last blinked behind (weakref), and when your blow out of it landed
var blink_hit := -99.0
var decoy := false           # a foe fooled by your copy is thinking right now: what it does to you, it does to the copy
var twinned := false         # a Twin Cast's second one is being fired just now
var guest := false           # Player 2 is striking (split.gd): your powers are not theirs
var _seen = null             # the save that was looked through for damage
var _fx: Array = []          # the effects at work: [power id, its fx row, rank]
var _st := {}                # the "stat" ones, added up
var _fl := {}                # the flags: name -> its entry in _fx
var _fu := {}                # the fusions at work
var _acc := {}               # how far along to the next "every Nth" (0..1)
var _pul := {}               # when a pulse comes next
var _d0 := 0.0               # the blow under way, before what the foe does to it (a double or a shadow repeats this)
var _fr := 0                 # frames counted
var _nf := {}                # how many foes are near, this frame
var _pos := Vector2.ZERO
var _own = null              # the save these were added up for
var _none := {"xp": 0, "own": {}, "eq": [null, null, null, null], "m": {}, "c": {}, "fus": {}, "cd": {}}


static func load_data() -> void:
	if not D.is_empty(): return
	var f := FileAccess.open("res://data/powers.json", FileAccess.READ)
	D = JSON.parse_string(f.get_as_text())
	for r in D.powers: IDS.append(r.id); r.i = IDS.size(); R[r.id] = r
	for r in D.fusions: FU[r.id] = r


static func tn(k: String, d := 0.0) -> float: return float(D._tune.get(k, d))


func _init() -> void:
	load_data()


func _ready() -> void:
	moves = PowerMoves.new(); moves.P = self; moves.g = g; add_child(moves)
	for p in [["looks", "res://scripts/power_looks.gd"], ["allies", "res://scripts/power_allies.gd"], ["mis", "res://scripts/power_missions.gd"], ["ui", "res://scripts/powers_ui.gd"]]:
		if not ResourceLoader.exists(p[1]): continue
		var n = load(p[1]).new(); n.P = self; n.g = g; set(p[0], n); add_child(n)


# ---------------------------------------------------------------- what is yours (prog.powers, one per character)

## this character's powers. The first time, one who has already lived starts with a share of all the EXP it has earned
func S() -> Dictionary:
	if not (g.prog is Dictionary): return _none
	if not (g.prog.get("powers") is Dictionary):
		var K := Skills.sk(g); var life := int(K.xp)
		for l in range(1, int(K.L)): life += Skills.xp_need(l)
		g.prog.powers = _none.duplicate(true)
		g.prog.powers.xp = floori(life * tn("start_share", 0.25))
	if not is_same(_seen, g.prog.powers): _seen = g.prog.powers; _tidy(_seen)
	return g.prog.powers


static func _n(v) -> int: return int(v) if v is int or v is float else (int(v.to_float()) if v is String else 0)
## a damaged save: what can't be right is put right once, what is yours stays
static func _tidy(s: Dictionary) -> void:
	for k in ["own", "m", "c", "fus", "cd"]: if not (s.get(k) is Dictionary): s[k] = {}
	for k in ["xp", "kills"]: s[k] = maxi(0, _n(s.get(k)))
	for id in s.own.keys():
		if _n(s.own[id]) < 1: s.own.erase(id)
		else: s.own[id] = mini(_n(s.own[id]), 5)
	for id in s.cd.keys(): if not (s.cd[id] is float or s.cd[id] is int) or not R.has(id) or not R[id].has("cd"): s.cd.erase(id)
	var E := [null, null, null, null]; var L = s.get("eq")
	if L is Array:
		for i in mini(4, L.size()): if L[i] is String and R.has(L[i]) and s.own.has(L[i]) and not (L[i] in E): E[i] = L[i]
	s.eq = E


func purse() -> int: return int(S().xp)
## all EXP you earn also goes in here, one for one (Skills.give_xp)
func earn(n: int) -> void: S().xp = purse() + maxi(0, n)
func rank(id) -> int: return int(S().own.get(id, 0)) if id != null else 0
func owned() -> Array: return IDS.filter(func(id): return rank(id) > 0)
func worn(id) -> bool: return id != null and id in S().eq


## what the power, or its next rank, costs; -1 = can't be bought (a mission's, or as high as it goes)
func cost(id: String) -> int:
	var r: Dictionary = R[id]; var k := rank(id); var ms: bool = r.get("m", 0) != 0
	if k >= 5 or (k == 0 and ms): return -1
	if k == 0: return int(r.price)
	return roundi((tn("mission_price", 5000.0) if ms else float(r.price)) * float(D._tune.rank_cost[k - 1]))


## buy a power, or its next rank
func buy(id: String) -> bool:
	var c := cost(id)
	if c < 0:
		if rank(id) == 0: g.say("%s can't be bought. It has to be earned." % _nm(id), Color("#cbb898"))
		return false
	if purse() < c: g.say("Not enough Power EXP: that costs %d." % c, Color("#cbb898")); return false
	S().xp = purse() - c
	S().own[id] = rank(id) + 1
	g.say(("New power: %s" % R[id].n) if rank(id) == 1 else ("%s is now rank %d" % [R[id].n, rank(id)]), Color(D.groups[R[id].g].c))
	Sfx.play("chest", -8.0)
	touched()
	return true


## a mission is done: its power is yours, for nothing
func grant(id: String) -> bool:
	if rank(id) > 0: return false
	S().own[id] = 1
	g.say("New power: %s" % R[id].n, Color(D.groups[R[id].g].c)); Sfx.play("chest", -6.0)
	if ui: ui.banner(str(R[id].n), "A new power. Open the Powers page to equip it.", id)
	return true


## the name to show: a secret power is only ??? until you have it
func _nm(id: String) -> String: return "???" if R[id].get("secret", 0) and rank(id) == 0 else str(R[id].n)


## why your powers can't be changed right now, or ""
func why_not() -> String:
	var p = g.player
	for e in g.enemies:
		if e.aggro and alive(e) and e.ai != "spawner" and Vector2(e.x - p.x, e.z - p.z).length() < tn("chase_r", 30.0) and not g.yorn.troops.at_war(e): return "Not while a foe is after you."
	return ""


## put a power in a slot (0 to 3; null empties it). One that sits in another slot changes places
func equip(i: int, id) -> bool:
	if i < 0 or i > 3 or (id != null and rank(id) == 0): return false
	var no := why_not()
	if no != "": g.say(no, Color("#ffb070")); return false
	var E: Array = S().eq
	if id != null and id in E: E[E.find(id)] = E[i]
	E[i] = id
	touched()
	return true


# ---------------------------------------------------------------- values

## a value at a rank: a straight line from rank 1 to rank 5 (a Wild Card may reach one further)
static func at(V: Array, r: int) -> float: return lerpf(float(V[1]), float(V[2]), (clampi(r, 1, 6) - 1) / 4.0)


## how much stronger this power is just now: Limit Break doubles what the others add, Overflow lifts them for a while
func boost(id: String) -> float:
	var B := 2.0 if _fl.has("limit") and id != "limit_break" else 1.0
	if clock < float(over.t) and id != over.id and id != "overflow": B *= 1.0 + float(over.v)
	return B


## a power's value: v is a name in its row, or a plain number. r 0 = the rank you have
func val(id: String, v, r := 0) -> float:
	if not (v is String): return float(v)
	var V: Array = R[id].v[v]
	var x := at(V, r if r > 0 else maxi(1, rank(id)))
	var B := boost(id)
	match str(V[0]):
		"x": return 1.0 + (x - 1.0) * B
		"%": return x * B
		"N": return maxf(1.0, x / B)
	return x   # (seconds, metres and counts stay as they are; "times your damage" is lifted in mult)


func stat(k: String) -> float: return float(_st.get(k, 0.0))
func flag(k: String) -> bool: return _fl.has(k)
func fused(k: String) -> bool: return _fu.has(k)
func fusions() -> Array: return _fu.keys()
func known(f: String) -> bool: return S().fus.has(f)


static func num(x: float) -> String:
	return str(roundi(x)) if x >= 10.0 or absf(x - roundf(x)) < 0.05 else "%.1f" % x


## what a power does, in words, at a rank
static func words(id: String, r := 1) -> String:
	var t: String = R[id].d
	for k in R[id].v:
		var V: Array = R[id].v[k]; var x := at(V, r); var s := num(x)
		match str(V[0]):
			"%": s = num(x * 100.0) + "%"
			"x", "k": s = num(x) + "x"
			"s": s = num(x) + " s"
			"m": s = num(x) + " m"
			"n": s = str(floori(x + 0.01))
			"N": s = _th(floori(x)) if is_equal_approx(x, roundf(x)) else "%s or %s" % [_th(floori(x)), _th(ceili(x))]
		t = t.replace("{%s}" % k, s)
	return t


static func _th(n: int) -> String: return "%d%s" % [n, {1: "st", 2: "nd", 3: "rd"}.get(n, "th")]


# ---------------------------------------------------------------- adding them up

## something about your powers changed: add the effects up again
func touched() -> void:
	_own = S()
	var E: Array = _own.eq
	for id in on.keys(): if not (id in E) and not on[id].get("wild", false): _ended(id)
	_fu.clear(); _fx.clear(); _fl.clear()
	for f in FU:
		if FU[f].a in E and FU[f].b in E: _fu[f] = true
	for id in E:
		if id != null and R.has(id) and R[id].ty == "p": for f in R[id].fx: _fx.append([id, f, rank(id)])
	for id in on: for f in R[id].get("fx", []): _fx.append([id, f, int(on[id].r)])
	for q in _fx: if q[1].k == "flag": _fl[q[1].s] = q
	var h := _st.hash()
	_st = {}
	for q in _fx: if q[1].k == "stat": _st[q[1].s] = stat(q[1].s) + val(q[0], q[1].v, q[2])
	if h != _st.hash() and g.player:   # (your share of health stays the same: changing powers is no healing)
		var k: float = g.player.hp / maxf(1.0, g.player.max_hp)
		g.player.recompute(); g.player.hp = g.player.max_hp * k
	shield = minf(shield, g.player.max_hp * stat("over")) if g.player else 0.0
	for f in _fu:
		if known(f): continue
		_own.fus[f] = 1
		g.say("Fusion: %s" % FU[f].n, Color("#ffe08a")); Sfx.play("chest", -6.0, 1.2)
		if ui: ui.banner(str(FU[f].n), str(FU[f].d), "")


func _fresh() -> void:
	if not is_same(_own, S()): reset()   # another character, or another save


## a new game, another save: nothing of the last one stays
func reset() -> void:
	on = {}; cd = S().cd; cd0 = {}; next = []; _acc = {}; chg = 0.0; _half = false; mom = 0   # (the waits belong to the save: saving and loading doesn't end them)
	shield = 0.0; shell = 0.0; over = {"id": "", "t": -99.0, "v": 0.0}; blinked = null; decoy = false
	on_clear()
	touched()
	for id in cd: cd0[id] = maxf(float(cd[id]), cd_of(id))


## you changed place: what stood or flew there is gone, what is in you stays (Game._clear)
func on_clear() -> void:
	acts.clear()
	moves.clear()
	if allies: allies.clear()
	if looks: looks.clear()
	if mis: mis.clear()


func on_die() -> void:
	if g.player: kills = 0; mom = 0; chg = 0.0; _half = false; shield = 0.0; shell = 0.0; next = []; over.t = -99.0
	for id in on.keys(): _ended(id)
	on_clear(); touched()
	if mis: mis.on_die()


# ---------------------------------------------------------------- using them

## the hold key and 1 to 4
func use(i: int) -> bool:
	_fresh()
	var id = S().eq[i]
	if id == null: g.say_now("No power in slot %d. Press {key:skills} and pick Powers to equip one." % (i + 1), Color("#cbb898")); return false
	if R[id].ty != "a": g.say_now("%s works by itself." % R[id].n, Color("#cbb898")); return false
	if float(cd.get(id, 0.0)) > 0.0: g.say_now("%s is ready in %d s." % [R[id].n, ceili(cd[id])], Color("#cbb898")); Sfx.play("hurt", -22.0, 1.6); return false
	if g.over: return false
	if g.transport != null and g.transport.busy(): g.say_now("Not while you are being carried.", Color("#cbb898")); return false
	if flag("ghost"): g.say_now("A ghost can't strike.", Color("#cbb898")); return false
	if not fire(id, rank(id)): return false
	cd[id] = cd_of(id); cd0[id] = cd[id]
	if stat("overflow") > 0.0: over = {"id": id, "t": clock + tn("overflow_t", 6.0), "v": stat("overflow")}; touched()
	if randf() < stat("twin"):
		g.say_p("TWIN CAST", Color("#ffe08a"))
		later(tn("twin_gap", 0.35), func(): twinned = true; fire(id, rank(id)); twinned = false)
	return true


## do what the power does (a Wild Card fires others, one rank higher)
func fire(id: String, r: int, wild := false) -> bool:
	for part in R[id].do:
		if not moves.run(part, id, r, wild): return false
	return true


func cd_of(id: String) -> float:
	var cut := 0.0
	for q in _fx: if q[1].k == "stat" and q[1].s == "pcd": cut += at(R[q[0]].v[q[1].v], q[2])   # (as written: what lifts your powers' strength shortens no wait)
	return maxf(0.5, lerpf(float(R[id].cd[0]), float(R[id].cd[1]), (maxi(1, rank(id)) - 1) / 4.0) * (1.0 - minf(tn("cd_cut_max", 0.6), cut)))


## 0 = ready, 1 = just used
func waiting(id) -> float: return clampf(float(cd.get(id, 0.0)) / maxf(0.01, float(cd0.get(id, 1.0))), 0.0, 1.0) if id != null else 0.0
## how much of a timed power is left, 1 to 0
func running(id) -> float: return clampf((float(on[id].t) - clock) / maxf(0.01, float(on[id].T)), 0.0, 1.0) if id != null and on.has(id) else 0.0


## a timed power begins (again: it lasts that much longer)
func start(id: String, r: int, T: float, wild := false) -> void:
	if on.has(id): on[id].t += T; on[id].T = float(on[id].t) - clock; on[id].r = maxi(r, int(on[id].r))
	else: on[id] = {"r": r, "t": clock + T, "T": T, "wild": wild and not worn(id)}
	if looks: looks.begin(id)
	touched()


func _ended(id: String) -> void:
	if not on.has(id): return
	on.erase(id)
	if looks: looks.end(id)
	moves.ended(id)


func later(t: float, f: Callable) -> void: acts.append([clock + t, f])


func tick(dt: float) -> void:
	if not (g.prog is Dictionary) or g.player == null: return
	_fresh()
	clock += dt; _fr += 1; _nf.clear()
	var p = g.player
	for id in cd.keys():
		cd[id] = float(cd[id]) - dt
		if cd[id] <= 0.0: cd.erase(id)
	if not acts.is_empty():
		var now := acts.filter(func(a): return a[0] <= clock); acts = acts.filter(func(a): return a[0] > clock)
		for a in now: a[1].call()
	var gone := on.keys().filter(func(id): return float(on[id].t) <= clock)
	for id in gone: _ended(id)
	if not gone.is_empty() or (float(over.t) > 0.0 and clock >= float(over.t)): over.t = over.t if clock < float(over.t) else -99.0; touched()
	if not next.is_empty(): next = next.filter(func(n): return clock < float(n.t) and (int(n.used) == 0 or int(n.used) >= _fr - 1))
	if not flag("shell"): shell = 0.0
	if flag("ghost"): p.burn = 0.0; p.pT = 0.0
	var at2 := Vector2(p.x, p.z)
	still = still + dt if at2.distance_to(_pos) < 1.2 * dt + 0.0001 and p.jy <= 0.0 else 0.0   # (under 1.2 m a second: a step is shorter the more frames there are)
	_pos = at2
	for q in _fx:
		var f: Dictionary = q[1]
		match str(f.k):
			"mend": if p.hp > 0.0 and clock - hurt_at > float(f.after): p.mend(p.max_hp * val(q[0], f.v, q[2]) * dt)
			"pulse":
				if clock >= float(_pul.get(q[0], 0.0)):
					_pul[q[0]] = clock + float(f.every)
					moves.pulse(f, q[0], q[2])
	moves.tick(dt)
	if allies: allies.tick(dt)
	if looks: looks.tick(dt)
	if mis: mis.tick(dt)


# ---------------------------------------------------------------- foes

static func alive(e) -> bool: return e != null and is_instance_valid(e) and e.hp > 0.0 and not e.dormant and not e.under
func foes() -> Array: return g.spec.foes()


## one that can't be frozen solid, thrown, grabbed, pulled or knocked down: bosses, and whoever fights you alone or by name
## (a story's or a mission's duel, a wanted monster, a secret hunt, a ruin's guardian, a gate's hidden master)
const BOSS := ["titan", "lairboss", "dvboss", "gboss", "dunboss", "pwm", "styDuel", "spduel", "bounty", "lsm", "rstG", "ghid"]
static func boss(e) -> bool: return e.m.get("boss", false) or e.ai == "colo" or BOSS.any(func(k): return e.has_meta(k))
static func rooted(e) -> bool: return boss(e) or e.inert   # (a cocoon can't be thrown or pulled either)
static func big(e) -> bool: return boss(e) or Spec.big(e) or e.has_meta("elite")


## the foes within r of a spot, nearest first (sees: only those in plain sight of it)
func near(x: float, z: float, r: float, sees := false) -> Array:
	var L := foes().filter(func(e): return Vector2(e.x - x, e.z - z).length() < r + e.cr and (not sees or g.dun.los(x, z, e.x, e.z)))
	L.sort_custom(func(a, b): return Vector2(a.x - x, a.z - z).length_squared() < Vector2(b.x - x, b.z - z).length_squared())
	return L


func _count(r: float) -> int:
	if not _nf.has(r): _nf[r] = near(g.player.x, g.player.z, r, true).size()   # (not one behind a wall)
	return _nf[r]


static func slowed(e) -> bool: return e.slow > 0.0 or e.frzT > 0.0 or e.stk.has("slow") or e.stk.has("freeze")


## is your blow coming from behind it (or did it not see you at all)?
func behind(e) -> bool:
	var v := Vector2(g.player.x - e.x, g.player.z - e.z)
	return v.length() > 0.01 and v.normalized().dot(Vector2(sin(e.yaw), cos(e.yaw))) < -0.35


func ignite(e, dmg: float, T := 3.0) -> void: e.set_meta("pw_hit", true); e.bd = (e.bd * maxf(0.0, e.burn) + dmg) / T; e.burn = T   # (on top of what burns already)
func poison(e, dmg: float, T := 4.0) -> void: e.set_meta("pw_hit", true); e.pd = (e.pd * maxf(0.0, e.pT) + dmg) / T; e.pT = T
func chill(e, T: float) -> void: e.slow = maxf(e.slow, T)
func freeze(e, T: float) -> void:
	chill(e, T + 1.0)
	if boss(e): return
	if e.frzT <= 0.0: g.pop_text(e, "FROZEN", Color("#bfeaff"))
	e.frzT = maxf(e.frzT, T)
## ... by your knuckles or your coat: once it has thawed it can't be frozen so again for a while
func _thawed(e) -> bool: return clock >= float(e.get_meta("thaw", -9.0))
func _frost(e, T: float) -> void: freeze(e, T); e.set_meta("thaw", clock + T + tn("thaw", 3.0))


## you had a hand in it: your blow, your spark or your fire (not only a guard, a pet or another monster)
func yours(e) -> bool: return e.has_meta("pw_hit") or e.has_meta("pw_by")
## what your last blow on it was struck with ({}: none of yours)
func by(e) -> Dictionary: return e.get_meta("pw_by", {})


# ---------------------------------------------------------------- your blows (Game.hit)

func bare() -> bool: return g.player != null and g.player.fists()


## your weapon's damage, or your fists': what "3x" is three times of
func base() -> float:
	var p = g.player
	var w: Dictionary = p.weapons[0] if not p.weapons.is_empty() and p.weapons[0] is Dictionary else DB.make_fist(p.fist_level())
	var k := 1.0
	if w.has("forged") and w.has("durMax") and float(w.get("dur", 1.0)) <= 0.0: k = 0.5   # broken (Forge.weapon_hit)
	if w.has("sb"): k *= g.blades.worth(w)
	return p.w_dmg(w) * k * (1.0 + g.spec.P("fist") if w.get("fist", false) else 1.0)


## the item a power strikes with. Bare-handed, its blows count as bare hands
func item(id: String, el := "", pat := "") -> Dictionary:
	var it := HITS.duplicate()
	it.name = str(R[id].n); it.pat = pat if pat != "" else ("fist" if bare() else "power"); it.elems = [el] if el != "" else []; it.pw = id
	if bare(): it.spfist = true
	return it


func kind(w: Dictionary, no_chain: bool) -> int:
	if no_chain: return 0
	if w.has("pw"): return 2
	return 1 if g.feel != null and g.feel.src_player else 0


func _mul(q: Array, e, fist: bool, best := false) -> float:
	var f: Dictionary = q[1]; var v := val(q[0], f.v, q[2]); var p = g.player
	match str(f["if"]):
		"on": return v
		"fist": return v if fist else 1.0
		"momentum": return 1.0 + v * float(mom_max(f) if best else momentum())
		"rage":
			var full := float(FU.blood_engine.at) if fused("blood_engine") else float(f.full)
			return 1.0 + (v - 1.0) * (1.0 if best else clampf((1.0 - p.hp / maxf(1.0, p.max_hp)) / (1.0 - full), 0.0, 1.0))
		"chilled": return 1.0 + v if best or (e != null and slowed(e)) else 1.0
		"behind": return 1.0 + v if best or (e != null and (behind(e) or _spent("vanishing_smoke") and fused("silent_killer"))) else 1.0
		"dodged": return 1.0 + v if best or clock - dodged < float(f.t) else 1.0
		"lone": return 1.0 + v if best or _count(float(f.r)) == 1 else 1.0
		"crowd": return 1.0 + v * (float(f.max) if best else minf(float(f.max), _count(float(f.r))))
		"big": return 1.0 + v if best or (e != null and big(e)) else 1.0
		"dying": return 1.0 + float(f.boss) if best or (e != null and boss(e) and e.hp < e.max_hp * minf(0.5, v)) else 1.0
		"night": return 1.0 + v if best or g.mounts.night() else 1.0
		"riding": return 1.0 + v if best or g.mounts.riding() else 1.0
		"gold": return 1.0 + v if best or p.coins >= int(f.coins) else 1.0
		"living": return 1.0 + (v if best else minf(v, kills * float(f.step)))
	return 1.0


func mom_max(f: Dictionary) -> int: return int(FU.hundredfold.max) if fused("hundredfold") else int(f.max)
func momentum() -> int: return mom if clock - mom_t < float(R.momentum.fx[0].keep) else 0


## every damage power multiplied together, before the cap. id: a power striking its own blow
func mult(e, fist: bool, id := "") -> float:
	var M := 1.0 if id == "" else boost(id)
	for q in _fx: if q[1].k == "mul": M *= _mul(q, e, fist)
	return M


## the share a punch gains from landing twice now and then
func twice() -> float:
	var t := 1.0
	for q in _fx: if q[1].k == "twice": t += 1.0 / val(q[0], q[1].v, q[2])
	return t


## what your powers multiply your damage by, for the page: right now, or at their best; with what you hold, or bare-handed
func total(best := false, fist := bare()) -> float:
	var M := 1.0; var lone := 1.0; var crowd := 1.0
	var L := _fx.duplicate()
	if best:
		for id in S().eq:   # (what an active power adds while it runs)
			if id != null and R[id].ty == "a" and not on.has(id): for f in R[id].get("fx", []): L.append([id, f, rank(id)])
	for q in L:
		if q[1].k != "mul": continue
		var x := _mul(q, null, fist, best)
		if best and q[1]["if"] == "lone": lone = x
		elif best and q[1]["if"] == "crowd": crowd = x
		else: M *= x
	return minf(tn("cap", 40.0), M * maxf(lone, crowd) * (twice() if fist else 1.0))


## what waits for this blow (Blink Strike, Vanishing Smoke): one swing spends it, whoever it hits
func _spend() -> float:
	var m := 1.0
	for n in next:
		if clock >= float(n.t) or (int(n.used) > 0 and int(n.used) != _fr): continue
		n.used = _fr; m *= float(n.m)
		if n.id == "blink_strike": blink_hit = clock
	return m


func _spent(id: String) -> bool: return next.any(func(n): return n.id == id and int(n.used) == _fr)


## Game.hit: how hard this blow lands
func mul(e, d: float, w: Dictionary, no_chain: bool) -> float:
	if mis: mis.on_blow(e, w)
	if kind(w, no_chain) == 0: return d
	e.set_meta("pw_by", w)
	if _fx.is_empty() and next.is_empty(): _d0 = d; return d
	var fist: bool = w.get("fist", false) or w.get("spfist", false)
	var m1 := _spend()
	for q in _fx: if q[1].k == "titan": d += _titan(q, e)
	var c := tn("cap", 40.0) / (twice() if w.get("fist", false) else 1.0)
	if w.has("pw"): c = minf(c, maxf(1.0, tn("blow_cap", 200.0) * base() / maxf(0.001, d)))   # one blow of a power is never past 200 plain ones (a critical comes on top)
	_d0 = d * minf(c, m1 * mult(e, fist, str(w.get("pw", ""))))
	return _d0


## a share of your own health in every blow, never more than titan_cap times your weapon's damage
func _titan(q: Array, e) -> float:
	var k := float(FU.mountain_heart.k) if fused("mountain_heart") and boss(e) else 1.0
	return minf(g.player.max_hp * val(q[0], q[1].v, q[2]), base() * tn("titan_cap", 6.0)) * k


## Game.hit: added to the chance of a critical hit
func sure(w: Dictionary, no_chain: bool) -> float:
	if next.is_empty() or kind(w, no_chain) == 0: return 0.0
	return 1.0 if (fused("headhunter") and _spent("blink_strike")) or (fused("silent_killer") and _spent("vanishing_smoke")) else 0.0


## Game.hit: the share of the damage you take back as health. Blood Engine doubles it when you are under half
func steal(ls: float) -> float:
	return maxf(ls, minf(0.3, ls * float(FU.blood_engine.heal))) if fused("blood_engine") and g.player.hp < g.player.max_hp * 0.5 else ls
## FoeMind.sip: and this much more of your full health a second may come back that way: as much as Lifedrinker drinks of a blow
func thirst() -> float: return steal(stat("ls"))


## Game.hit, at its end: your blow landed for d. What it sets off
func after_hit(e, d: float, w: Dictionary) -> void:
	var k := kind(w, false)
	if k > 0 and allies: allies.echo(e, _d0)
	if k == 0 or _fx.is_empty(): return
	var d0 := _d0
	var punch: bool = w.get("fist", false); var fist: bool = punch or w.get("spfist", false)
	var ch := false
	for q in _fx:
		var f: Dictionary = q[1]
		match str(f.k):
			"mul":
				if f["if"] == "momentum": mom = mini(mom_max(f), momentum() + 1); mom_t = clock
				elif f["if"] == "gold" and g.player.coins >= int(f.coins): g.player.coins -= int(f.coins)
			"charge": ch = true
			"twice":
				if punch and _nth(q[0], val(q[0], f.v, q[2])): later(0.09, _again.bind([e], d0))
			"hit": if f.get("if", "") != "fist" or fist: _on_hit(q, e, d)
	if ch: _charge(e, punch)
	if fist and e.burn > 0.0 and slowed(e) and fused("fire_and_ice") and clock >= float(e.get_meta("fai", -9.0)):
		e.set_meta("fai", clock + float(FU.fire_and_ice.every))
		burst(e.x, e.z, float(FU.fire_and_ice.r), float(FU.fire_and_ice.x), "fire", e)


## the second fist lands (the foe is handed over in an Array: it may be gone by now)
func _again(one: Array, d: float) -> void:
	if not alive(one[0]): return
	spark(one[0], d)
	if looks: looks.twice(one[0])


func _nth(id: String, n: float) -> bool:
	_acc[id] = float(_acc.get(id, 0.0)) + 1.0 / maxf(1.0, n)
	if _acc[id] < 0.999: return false
	_acc[id] -= 1.0
	return true


func _on_hit(q: Array, e, d: float) -> void:
	var f: Dictionary = q[1]; var v := val(q[0], f.v, q[2])
	match str(f.do):
		"burn": ignite(e, d * v, float(f.t))
		"poison": poison(e, d * v, float(f.t))
		"chill":
			chill(e, float(f.t))
			if _thawed(e) and _nth(q[0], v): _frost(e, float(f.frz))
		"execute":
			if e.hp > 0.0 and not boss(e) and e.hp < e.max_hp * minf(0.5, v): e.hp = 0.0; g.pop_text(e, "LAST WORD", Color("#ffe08a"))


## Charge: at 10 the lightning strikes. One that holds 20 strikes at 10, and twice as hard at 20
func _charge(e, punch: bool) -> void:
	var full := tn("charge_at", 10.0); var hold := charge_max(); var x := 0.0; var heal := 0.0; var id := ""
	for q in _fx:
		if q[1].k != "charge": continue
		if val(q[0], q[1].v, q[2]) > x: x = val(q[0], q[1].v, q[2]); id = q[0]
		if q[1].has("heal"): heal = val(q[0], q[1].heal, q[2])
	chg += 2.0 if punch and fused("thunder_fists") else 1.0
	var hits := 0.0
	if hold > full and chg >= full and not _half: _half = true; hits = 1.0
	if chg >= hold: chg = 0.0; _half = false; hits = 2.0 if hold > full else 1.0
	if hits <= 0.0: return
	var t = e if e.hp > 0.0 else g.nearest(e.x, e.z, 6.0, [e], false)
	if t == null: t = e
	for o in (near(t.x, t.z, float(FU.thunder_fists.r), true) if fused("thunder_fists") else [t]):
		moves.bolt_on(o)
		spark(o, base() * x * hits * minf(tn("cap", 40.0), mult(o, bare(), id)), "")
	if heal > 0.0: g.player.mend(g.player.max_hp * heal)


func charge_max() -> float:
	var h := 0.0
	for q in _fx: if q[1].k == "charge": h = maxf(h, float(q[1].get("hold", tn("charge_at", 10.0))))
	return h


## a blow that is only a spark of another. It lands, and that is all it does (crit: not even hard, when an explosion does it)
func spark(e, d: float, el := "", crit := true) -> void:
	if not alive(e): return
	var it := HITS
	if el != "": it = HITS.duplicate(); it.elems = [el]
	if not crit: it = it.duplicate(); it.nocrit = true
	e.set_meta("pw_hit", true)
	g.hit(e, d, it, true)


## the same, as strong as x of your blows
func spark_x(e, x: float, id: String, el := "") -> void:
	if alive(e): spark(e, base() * x * minf(tn("cap", 40.0), mult(e, bare(), id)), el)


## a small explosion of a fusion's: x of your blows to every foe within r, sparks only
func burst(x: float, z: float, r: float, k: float, lk: String, _from = null) -> void:
	moves.boom(x, z, r, lk)
	for o in near(x, z, r, true): spark(o, base() * k * minf(tn("cap", 40.0), mult(o, bare())), "", false)   # (no wall lets it through)


# ---------------------------------------------------------------- a foe falls (Game.kill)

func on_kill(e) -> void:
	if e.ai == "spawner" or not yours(e): return
	kills += 1
	if mis: mis.on_kill(e)
	if blinked != null and blinked.get_ref() == e and clock - blink_hit < 0.6 and fused("headhunter"): cd.erase("blink_strike"); g.say_p("READY", Color("#a88aff"))
	var x: float = e.x; var z: float = e.z
	for q in _fx:
		if q[1].k != "kill": continue
		var f: Dictionary = q[1]
		match str(f.do):
			"cut": for id in cd: cd[id] = float(cd[id]) - float(f.s)
			"fire":
				if e.burn > 0.0:
					var r := val(q[0], f.v, q[2]); var dm := base() * float(f.x) * minf(tn("cap", 40.0), mult(null, bare(), q[0]))
					later(tn("chain_gap", 0.1), func():
						moves.boom(x, z, r, "fire", 0.6)
						for o in near(x, z, r, true): ignite(o, dm, float(f.burn)))
			"blast":
				var r2 := float(f.r); var d := minf(e.max_hp * val(q[0], f.v, q[2]), base() * tn("blast_cap", 20.0))   # never past 20 blows of yours
				later(tn("chain_gap", 0.1), func():
					moves.boom(x, z, r2, "void")
					for o in near(x, z, r2, true): spark(o, d, "", false))
	if fused("inferno") and float(e.get_meta("roar", -9.0)) > clock:
		later(tn("chain_gap", 0.1), func(): burst(x, z, float(FU.inferno.r), float(FU.inferno.x), "fire"))
	if fused("absolute_zero") and e.frzT > 0.0:
		later(tn("chain_gap", 0.1), func():
			burst(x, z, float(FU.absolute_zero.r), float(FU.absolute_zero.x), "frost")
			for o in near(x, z, float(FU.absolute_zero.r), true): chill(o, 2.0))


# ---------------------------------------------------------------- you (Player, Spec)

## Player.recompute: what the powers add to your numbers (before the game's own caps)
func stats(t: Dictionary) -> void:
	_fresh()
	t.crit += stat("crit"); t.ls += stat("ls"); t.spd += stat("spd"); t.stam *= 1.0 + stat("stam")


func hp_mul() -> float: return 1.0 + stat("hp")
func critd() -> float: return stat("critd")
## Player.w_area: how much further punches (and a giant's arms) reach
func reach(w: Dictionary) -> float:
	return (stat("reach") if w.get("fist", false) else 0.0) + (tn("giant_reach", 0.3) if flag("giant") else 0.0)


## Player.w_cd: the share of a weapon's wait that quicker hands take away (the game's own cap of 75% stands)
func haste(w: Dictionary) -> float:
	var v := 1.0 + stat("aspd")
	if w.get("fist", false):
		v *= 1.0 + stat("fspd")
		for q in _fx: if q[1].k == "fspd": v *= float(q[1].v)
	return 1.0 - 1.0 / v


## Spec.on_hurt: how much less you are hurt
func dr() -> float:
	var k := 1.0
	for q in _fx:
		if q[1].k != "dr": continue
		if q[1].get("if", "") == "still" and still < float(q[1].after) and not fused("walking_fortress"): continue
		k *= 1.0 - val(q[0], q[1].v, q[2])
	return 1.0 - k


## nothing can touch you just now: a ghost, a dash, a leap, or a foe that is after your copy
func safe() -> bool: return decoy or flag("ghost") or moves.busy()


## Player.mend: what went past full
func spill(n: float, stolen: bool) -> void:
	var most: float = g.player.max_hp * stat("over")
	if most > 0.0: shield = minf(most, shield + n * (float(FU.blood_shield.k) if stolen and fused("blood_shield") else 1.0))


## Player.hurt_by: a blow of this much got through your armour. Whoever struck pays for it, your shields take what they
## can, and what is left comes back
func hurt(d: float, src) -> float:
	hurt_at = clock
	if mis: d = mis.blow(d, src)
	if src != null and is_instance_valid(src) and src is Enemy:
		for q in _fx:
			if q[1].k != "hurt": continue
			var v := val(q[0], q[1].v, q[2])
			match str(q[1].do):
				"thorns": spark(src, d * v * (float(FU.walking_fortress.k) if fused("walking_fortress") else 1.0))
				"chill":
					chill(src, float(q[1].t))
					if _thawed(src) and randf() < v: _frost(src, float(q[1].frz))
	var a := minf(shell, d); shell -= a; d -= a
	var b := minf(shield, d); shield -= b
	if a + b > 0.0 and looks: looks.soaked(a > 0.0)
	return d - b


## a perfect dodge (CombatFeel.perfect)
func on_dodge() -> void:
	dodged = clock
	if mis: mis.on_dodge()


## you rolled (Player.try_dash): the copy you leave behind
func on_roll() -> void:
	if allies and flag("afterimage"): allies.copy(val("afterimage", _fl.afterimage[1].v))


## Game._tick_eshots: an enemy's shot reaches you. Caught or bounced it flies back, the same shot
func catches(q: Dictionary) -> bool:
	if q.get("flame", false) or q.get("miss", false): return false
	var c := flag("catch")
	if not c and randf() >= minf(0.75, stat("defl")): return false
	moves.throw_back(q, 2.0 if c else 1.0)
	return true


# ---------------------------------------------------------------- broken time, and foes fooled by your copy

func time_k(e) -> float: return 1.0 if not _fl.has("timebreak") else (tn("time_boss", 0.5) if boss(e) else tn("time_foe", 0.05))
## ... for a thing one of them threw, laid or set going: at its owner's own pace
func time_of(src) -> float: return 1.0 if not _fl.has("timebreak") else (time_k(src) if is_instance_valid(src) and src is Enemy else tn("time_foe", 0.05))
## ... for what they have thrown and laid, and for a fight that runs outside its foe (the Colossus)
func time_things() -> float: return tn("time_foe", 0.05) if _fl.has("timebreak") else 1.0
func time_big() -> float: return tn("time_boss", 0.5) if _fl.has("timebreak") else 1.0


## Game._frame: a foe's turn. While it is fooled by the copy you left, or fights a crown's soldier, that is where you are
func tick_foe(e, dt: float) -> void:
	var k := time_k(e)
	if e.look: e.look.pace = k
	var c := Vector2.INF
	if allies != null and allies.fools(e): c = allies.copy_at()
	elif g.yorn.in_land: c = g.yorn.troops.mark(e)
	if c == Vector2.INF: e.tick(dt * k, g); return
	var p = g.player; var x: float = p.x; var z: float = p.z
	var you := [p.jy, p.inv, p.dash_t, g.strikes.pv]   # it is not you it strikes at: your jump, your roll and your speed are no help there
	p.x = c.x; p.z = c.y; p.jy = 0.0; p.inv = 0.0; p.dash_t = -1.0; g.strikes.pv = Vector2.ZERO; decoy = true
	e.tick(dt * k, g)
	p.x = x; p.z = z; p.jy = you[0]; p.inv = you[1]; p.dash_t = you[2]; g.strikes.pv = you[3]; decoy = false


# ---------------------------------------------------------------- for the HUD

## the small counters: [name, how many, of how many, colour]
func counters() -> Array:
	var L := []
	if charge_max() > 0.0: L.append(["Charge", floori(chg), int(charge_max()), Color("#5ac8ff")])
	for q in _fx: if q[1].k == "mul" and q[1]["if"] == "momentum": L.append(["Momentum", momentum(), mom_max(q[1]), Color("#a88aff")])
	for q in _fx: if q[1].k == "mul" and q[1]["if"] == "living": L.append(["Kills", mini(kills, roundi(val(q[0], q[1].v, q[2]) * 100.0)), roundi(val(q[0], q[1].v, q[2]) * 100.0), Color("#ffe08a")])
	return L


## how brightly your fists burn, 0 to 1: with how hard they hit just now
func glow() -> float: return clampf(log(maxf(1.0, mult(null, true) * twice())) / log(20.0), 0.0, 1.0) if bare() and not _fx.is_empty() else 0.0


func tracker() -> Array: return mis.tracker() if mis else []


# ---------------------------------------------------------------- the hold key

var hold := false

## hold the key (Left Alt unless you moved it) and press 1 to 4. The raw key is watched here: a rebound key's press turns
## into its old one on its way to the game (Final._input). Right Alt is not it: that one calls the blade
func _input(e: InputEvent) -> void:
	if not (e is InputEventKey) or e.echo or g == null or g.get("final") == null: return
	var k: int = g.final.key_of("power")
	if e.physical_keycode == k and (k != KEY_ALT or e.location != KEY_LOCATION_RIGHT): hold = e.pressed


func _notification(w: int) -> void:
	if w == NOTIFICATION_APPLICATION_FOCUS_OUT or w == NOTIFICATION_WM_WINDOW_FOCUS_OUT: hold = false   # (Alt+Tab away: the key never comes up)


## Game._unhandled_input: 1 to 9 while the key is held. true = it was for the powers
func number(i: int) -> bool:
	if not hold: return false
	if i < 4 and not g.over: use(i)
	return true
