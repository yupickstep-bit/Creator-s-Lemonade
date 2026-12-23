extends Node
## What fights beside you: your shadow, which makes your blows again (two of them with Army of One), ghost wolves, stone sentinels,
## and the shape of you a roll leaves for your foes to strike at. scripts/powers.gd calls in here. How hard they hit is each power's
## own row in data/powers.json; how they move and look is its _allies. All they do to a foe is a spark (Powers.spark): it sets
## nothing off. To the game they are no bodies: nobody bumps into them, no shot stops at them. The bodies you see are built ahead,
## once their power sits in a slot, and kept: calling them again costs nothing.

const OF := {"shadow": "shadow_twin", "copy": "afterimage", "wolf": "wolf_pack", "sentinel": "stone_sentinels"}
const FX := {"shadow": [["burst", "void"], ["cast", "void"]], "copy": [["burst", "holy"]], "wolf": [["burst", "ghost"], ["cast", "ghost"]], "sentinel": [["slam", "stone"], ["wall", "stone"], ["puff", "stone"]]}   # the effects each comes with (AttackFx)
const R := 0.25            # how wide they are to walls

var P: Powers
var g
var mine: Array[Ally] = []
var _pool := {"shadow": [], "copy": [], "wolf": [], "sentinel": []}   # bodies put by
var _warm: Array = []      # new bodies, drawn unseen for a few frames so that no fight waits for them: [body, frames left]
var _check := 0.0
var _stones := {}          # what the sentinels are cut from
var _sw := 0.0             # last frame's swing of your weapon, and of your left fist
var _lsw := 0.0
var _at := Vector2.ZERO    # where the foe that fools() was last asked about goes


static func D() -> Dictionary: return Powers.D._allies


## one of them
class Ally extends RefCounted:
	var who := ""              # shadow, copy, wolf, sentinel
	var id := ""               # the power it came by, and its rank
	var r := 1
	var n: Node3D = null       # the body you see
	var i := 0                 # which one of its kind
	var side := 1.0            # the side of you that is its own: 1 right, -1 left
	var m := 0.0               # how hard it hits, in times your weapon
	var x := 0.0
	var z := 0.0
	var y := 0.0
	var yaw := 0.0
	var v := Vector2.ZERO      # how fast it goes
	var age := 0.0
	var T := 0.0               # a copy: how long it stands
	var gone := -1.0           # seconds since its time was over
	var there := 0.0           # how much of it is to be seen, and what was last drawn
	var shown := -1.0
	var foe = null
	var cr := 0.3              # how wide that foe is
	var spot := Vector2.ZERO   # where it is off to
	var cd := 0.0              # till its next blow
	var act := 0.0             # what its blow still takes
	var think := 0.0
	var stuck := 0.0
	var ang := 0.0             # a wolf: which way round its foe
	var blows: Array = []      # a shadow: blows of yours it has yet to make, [when, heavy, left hand, how long]
	var from := Vector2.ZERO   # ... where it set out from, when its blow lands, how long it stays with that foe (a sentinel: where it waits out of your view, and until when)
	var land := -9.0
	var stay := -9.0
	var held := {}             # a sentinel: the foes that have turned to it, instance id -> until when
	var walked := 0.0          # ... since its last step


# ---------------------------------------------------------------- what the engine asks

## they come: q the power's row (who, how many), T how long they stay. Called again while they are here, they stay that much longer
func call_up(q: Dictionary, id: String, r: int, T: float) -> void:
	var who := str(q.who); var n := floori(P.val(id, q.n, r) + 0.01)
	if who == "shadow":
		if P.fused("army_of_one"): n = int(Powers.FU.army_of_one.cnt)
		if P.fused("lingering_night") and g.mounts.night(): T *= float(Powers.FU.lingering_night.k)
	P.start(id, r, T, true)   # its clock is the slot's
	for a in mine.duplicate(): if a.id == id and a.gone >= 0.0: _put_by(a); mine.erase(a)   # (some were just leaving)
	for i in range(mine.filter(func(a): return a.id == id).size(), n):
		var a := _new(who, id, r, i)
		a.side = -1.0 if i % 2 == 0 else 1.0
		if q.has("m"): a.m = P.val(id, q.m, r)
		match who:
			"shadow": _set_down(a, _by_you(a.side * 0.75, float(D().shadow.front))); a.yaw = g.player.yaw + PI; _puff(a, "void")   # where you see it, then to your side
			"wolf":   # out from behind you, one after another
				var row := i / 2
				_set_down(a, _by_you(a.side * (0.8 + 0.4 * row), -0.2 - 0.5 * row)); a.yaw = g.player.yaw + PI
				a.v = _fwd() * float(D().wolf.v); a.there = -0.3 * row
			"sentinel": _rise(a)


## your own blow, worth d0, landed on e: each shadow slips to its side and strikes it too. The blow lands whatever the way there looks like
func echo(e, d0: float) -> void:
	if not Powers.alive(e): return
	for a in mine:
		if a.who != "shadow" or a.gone >= 0.0: continue
		var lag := _lag(a)
		P.later(lag, _land.bind([e], d0 * P.val(a.id, "p", a.r), a))
		if P.clock < a.land: continue   # (one swing can strike many: it goes to the first)
		a.foe = e
		var to = _flank(a, float(D().shadow.gap), float(D().shadow.short))
		if to == null: continue
		a.from = Vector2(a.x, a.z); a.land = P.clock + lag; a.stay = a.land + float(D().shadow.stay)
		if a.from.distance_to(to) > float(D().shadow.blink):   # too far to run: it goes up in smoke and stands there
			_puff(a, "void"); a.from = to; _set_down(a, to); a.there = 0.3
		if a.blows.is_empty() and a.n is PowerShade and a.n.idle(): a.n.blow(false, false, lag / 0.4)


## your roll began: your shape stays where it stood, for t seconds
func copy(t: float) -> void:
	for o in mine.duplicate(): if o.who == "copy": _burst(o)
	var p = g.player; var a := _new("copy", OF.copy, 1, 0)
	a.T = t; a.x = p.x; a.z = p.z; a.y = _your_y() + p.jy; a.yaw = p.yaw + PI; a.there = 1.0
	if a.n is PowerShade: a.n.freeze(true)
	_place(a)


## does this foe go for something of yours instead of you? (asked right before copy_at)
func fools(e) -> bool:
	for a in mine:
		if a.who == "copy":
			if not e.aggro or Vector2(e.x - a.x, e.z - a.z).length() > float(D().copy.r) or (a.age > a.T * float(D().copy.boss) and Powers.boss(e)): continue
		elif not a.held.has(e.get_instance_id()): continue
		_at = Vector2(a.x, a.z)
		return true
	return false


func copy_at() -> Vector2: return _at


## you go somewhere else, or die: they are gone at once
func clear() -> void:
	for a in mine: _put_by(a)
	mine.clear()
	for id in OF.values(): P._ended(id)


func tick(dt: float) -> void:
	_watch()
	var fade := float(D().fade)
	for a in mine.duplicate():
		a.age += dt; a.cd -= dt; a.think -= dt; a.act -= dt
		if a.gone >= 0.0: a.gone += dt
		elif a.who == "copy":
			if a.age >= a.T: _burst(a)
			continue
		elif not P.on.has(a.id):   # its time is over
			a.gone = 0.0
			if a.who == "sentinel": _dust(a)
			else: _puff(a, "void" if a.who == "shadow" else "ghost")
		match a.who:
			"shadow": _shadow(a, dt)
			"wolf": _wolf(a, dt)
			"sentinel": _sentinel(a, dt)
		if a.who != "sentinel": a.there = move_toward(a.there, 1.0 if a.gone < 0.0 and (a.who == "wolf" or _you().distance_to(Vector2(a.x, a.z)) > 0.5) else 0.0, dt / fade)   # (a shadow with no room but in you: not seen)
		if a.gone > (fade if a.who != "sentinel" else float(D().sentinel.rise)): _put_by(a); mine.erase(a)
		else: _place(a)
	_ahead(dt)


# ---------------------------------------------------------------- your shadow

func _lag(a: Ally) -> float: return float(D().shadow.lag[a.i % 2])


## half a step behind you at its side; with a wall there, as much further behind you as it lacks
func _home(a: Ally) -> Vector2:
	var side := float(D().shadow.side); var back := float(D().shadow.back)
	var s := minf(side, _by_you(a.side * side, 0.0).distance_to(_you()))
	return _by_you(a.side * s, -sqrt(side * side + back * back - s * s))


## a blow of yours begins: each shadow makes the same one a moment later, so that it lands that moment after yours
func _watch() -> void:
	var p = g.player; var fm = g.fp_moves; var b := []
	if p.swing > _sw + 0.04: b = [p.hvy_t > 0.3, fm != null and fm.cur == "" and fm.cur_l != "" and fm.l_swing, p.swing]
	elif p.lswing > _lsw + 0.04: b = [false, true, p.lswing]
	_sw = p.swing; _lsw = p.lswing
	if not b.is_empty(): for a in mine: if a.who == "shadow": a.blows.append([P.clock + _lag(a)] + b)


func _shadow(a: Ally, dt: float) -> void:
	var C: Dictionary = D().shadow
	while not a.blows.is_empty() and P.clock >= float(a.blows[0][0]):
		var b: Array = a.blows.pop_front()
		if a.n is PowerShade: a.n.blow(b[1], b[2], b[3])
	var to := Vector2(a.x, a.z); var f = _flank(a, float(C.gap), float(C.short)) if P.clock < a.stay else null
	if f != null:   # at a foe
		if P.clock < a.land:
			var k := (a.land - P.clock) / _lag(a)
			to = a.from.lerp(f, 1.0 - k * k)
		else: to = to.lerp(f, 1.0 - exp(-dt * 12.0))
		_turn(a, a.spot - to, 22.0, dt)
	elif a.age > float(C.show):
		var h := _home(a)
		if to.distance_to(h) > float(C.blink) + 2.0: _puff(a, "void"); a.there = 0.2; to = h
		to = to.lerp(h, 1.0 - exp(-dt * float(C.home)))
		_turn(a, _fwd(), 18.0, dt)
	a.x = to.x; a.z = to.y


## the side of its foe that is its own (or the other, or the foe's back), gap out of the foe's body and short on your side of it: never
## before your eyes. null: no room there
func _flank(a: Ally, gap: float, short := 0.0):
	if Powers.alive(a.foe): a.spot = Vector2(a.foe.x, a.foe.z); a.cr = a.foe.cr
	var u := a.spot - _you(); var d := u.length()
	u = u / d if d > 0.01 else _fwd()
	var s := Vector2(-u.y, u.x) * a.side * (a.cr + gap); var back := u * minf(short, d - (a.cr + gap) * 1.5)   # (with a foe close to you further behind it: there you still see it)
	var L := [s - back, -s - back, u * (a.cr + gap)]
	if a.who == "sentinel": for k in [0.7, -0.7]: L.insert(1, s * 0.7 + u * (a.cr + gap) * k)   # (too slow to go round it: rather askew on its own side)
	for out: Vector2 in L:
		var at := _reach(a.spot, a.spot + out)
		if at.distance_to(a.spot) > out.length() * 0.8: return at
	return null


## a shadow's blow lands (the foe is handed over in an Array: it may be gone by now)
func _land(one: Array, d: float, a: Ally) -> void:
	if not Powers.alive(one[0]): return
	var e = one[0]
	P.spark(e, d)
	if a.act > 0.0: return   # (one puff of smoke for each blow it makes)
	a.act = 0.1
	var at := Vector3(e.x, e.eye_y(g.time) * 0.8, e.z)
	P.moves.kit().play("cast", at, {"look": "void", "k": 0.9})
	P.moves.kit().sound("swing_light", at, -14.0, 0.72)


# ---------------------------------------------------------------- the wolves

func _wolf(a: Ally, dt: float) -> void:
	var C: Dictionary = D().wolf; var v := float(C.v)
	if a.gone >= 0.0: _go(a, a.spot, 1.5, dt); return
	if a.think <= 0.0 or not Powers.alive(a.foe):   # a bite or two, then on to the next: one that few of the others are at
		var was := [a.foe]
		a.foe = _pick(a, float(C.see), func(e): return not is_same(e, was[0]) and mine.filter(func(o): return o.who == "wolf" and is_same(o.foe, e)).size() < 2)
		a.think = float(C.every) * 2.2 if a.foe != null else 0.3
	var here := Vector2(a.x, a.z)
	if a.foe != null:
		var F := Vector2(a.foe.x, a.foe.z); var L := here.distance_to(F); var near: float = a.foe.cr + float(C.reach); var out := (here - F).normalized()
		var me := (_you() - F).angle(); var w := wrapf(out.angle() - me, -PI, PI)
		if absf(w) < 1.1: out = Vector2.from_angle(me + (1.1 if w > 0.1 or (w > -0.1 and a.side > 0.0) else -1.1))   # (never between you and it: from there it goes for the foe's side)
		if a.act > 0.0: _go(a, F + out * near * 0.7, v * 0.6, dt); _turn(a, -out, 16.0, dt)   # its teeth are in
		else:
			if a.cd <= 0.0:   # in for a bite
				a.spot = F + out * near * 0.7
				if L < near + 0.2:
					a.cd = float(C.every) * randf_range(0.92, 1.08); a.act = 0.34
					a.ang = out.angle() + (1.0 if randf() < 0.5 else -1.0) * randf_range(0.8, 2.0)
					if a.n is PackBeast: a.n.one_shot("attack")
					P.later(0.16, _bite.bind([a.foe], a))
			else: a.spot = g.tactics.ally_spot(F + Vector2.from_angle(a.ang) * (a.foe.cr + float(C.ring)), F.distance_to(_you()))   # round it, out of your aim
			_go(a, a.spot, v * (1.0 if L > float(C.ring) + 1.5 or a.cd <= 0.0 else 0.55), dt)
			_turn(a, a.v if a.v.length() > 1.0 else -out, 10.0, dt)
	else:   # nobody to bite: they run ahead of you, spread out, and prowl
		if a.cd <= 0.0: a.cd = randf_range(1.6, 3.2); a.ang = randf_range(0.35, 1.15)
		a.spot = _by_you(a.side * sin(a.ang) * float(C.out), cos(a.ang) * float(C.out) + 0.6 * (a.i / 2))
		var far := here.distance_to(a.spot)
		_go(a, a.spot if far > 0.4 else here, v if far > 2.0 else 1.6, dt)
		_turn(a, a.v if a.v.length() > 0.3 else _fwd(), 7.0, dt)
	for o in mine:   # room for each other
		var w := here - Vector2(o.x, o.z)
		if o != a and o.who == "wolf" and w.length() < 0.7: g.dun.move(a, w.x * dt * 3.0, w.y * dt * 3.0, R)
	if _lost(a, float(C.lost)): _set_down(a, _by_you(a.side * 1.1, -0.5)); a.there = 0.0


func _bite(one: Array, a: Ally) -> void:
	if not Powers.alive(one[0]): return
	var e = one[0]
	P.spark_x(e, a.m, a.id)
	var at := Vector3(e.x, e.eye_y(g.time) * 0.6, e.z)
	P.moves.kit().play("cast", at, {"look": "ghost", "k": 0.7})
	P.moves.kit().sound("bite", at, -13.0, randf_range(0.85, 1.0))


# ---------------------------------------------------------------- the sentinels

## up out of the ground at your side
func _rise(a: Ally) -> void:
	_set_down(a, _by_you(a.side * float(D().sentinel.side), float(D().sentinel.front)))
	a.age = 0.0; a.yaw = g.player.yaw + PI; a.act = 0.0; a.cd = float(D().sentinel.rise); a.stay = -9.0; a.held.clear()
	_pose(a, "guard", 0.0); _dust(a)


func _sentinel(a: Ally, dt: float) -> void:
	var C: Dictionary = D().sentinel; var here := Vector2(a.x, a.z)
	for k in a.held.keys(): if P.clock >= float(a.held[k]): a.held.erase(k)
	if a.gone >= 0.0: a.held.clear(); return
	if a.age < float(C.rise): return
	if a.think <= 0.0:
		a.think = 0.4
		if not Powers.alive(a.foe) or here.distance_to(Vector2(a.foe.x, a.foe.z)) > 4.0: a.foe = _pick(a, float(C.see))
		_draw(a)
	var F := Vector2(a.foe.x, a.foe.z) if Powers.alive(a.foe) else Vector2.INF
	if a.act > 0.0:   # its blow: slow, and it is bound to it
		if F != Vector2.INF and a.act > float(C.blow) - 0.5: _turn(a, F - here, 6.0, dt)
		return
	if F != Vector2.INF:
		var at_it: bool = here.distance_to(F) <= a.foe.cr + float(C.reach) + 0.25
		if at_it and a.cd > 0.6 and P.clock >= a.stay and _before_you(here):   # until its next blow it steps out of your view, if there is room
			var rt := Vector2(-_fwd().y, _fwd().x); var s := (here - _you()).dot(rt)
			a.from = _reach(here, here + rt * (signf(s) if absf(s) > 0.15 else a.side) * 1.1)
			if a.from.distance_to(here) > 0.5: a.stay = P.clock + a.cd - 0.6
		if P.clock < a.stay: a.spot = a.from
		elif at_it:
			a.v = Vector2.ZERO; _turn(a, F - here, 6.0, dt)
			if a.cd <= 0.0: _strike(a)
			else: _pose(a, "guard")
			return
		else: var f = _flank(a, float(C.reach)); a.spot = f if f != null else F
	else: a.spot = _by_you(a.side * float(C.side), 0.3)
	if here.distance_to(a.spot) > (0.2 if a.v != Vector2.ZERO else 0.7):
		_go(a, a.spot, float(C.v), dt); _turn(a, a.v, 5.0, dt); _pose(a, "walk")
		a.walked += a.v.length() * dt
		if a.walked > float(C.step):
			a.walked = 0.0
			P.moves.kit().sound("cue_stone_step", Vector3(a.x, 0.1, a.z), -11.0, 0.9)
			P.moves.kit().play("puff", Vector3(a.x, 0.0, a.z), {"look": "stone", "k": 0.4})
	else: a.v = Vector2.ZERO; _pose(a, "guard"); _turn(a, F - here if F != Vector2.INF else _fwd(), 3.0, dt)
	if _lost(a, float(C.lost)): _dust(a); _rise(a)


## a blow with all its weight: the hammer comes down and the ground gives a little
func _strike(a: Ally) -> void:
	var C: Dictionary = D().sentinel
	a.act = float(C.blow); a.cd = float(C.every)
	_pose(a, "blow", 0.15)
	P.later(float(FolkClips.fight_def("heavy_over").get("hit", 0.69)) / float(C.pace), _slam.bind(a, [a.foe]))


func _slam(a: Ally, one: Array) -> void:
	if a.gone >= 0.0 or not mine.has(a): return
	var C: Dictionary = D().sentinel
	var at := Vector2(a.x, a.z) + Vector2(sin(a.yaw), cos(a.yaw)) * float(C.reach)
	P.moves.kit().play("slam", Vector3(at.x, 0.0, at.y), {"look": "stone", "k": float(C.dust)})
	for e in P.near(at.x, at.y, float(C.slam_r)): P.spark_x(e, a.m * (1.0 if is_same(e, one[0]) else float(C.slam_x)), a.id)


## a couple of the foes near it turn to it for a while (Powers.tick_foe asks fools)
func _draw(a: Ally) -> void:
	var C: Dictionary = D().sentinel
	for e in P.near(a.x, a.z, float(C.draw_r)):
		if a.held.size() >= int(C.draw_n): return
		if not e.aggro or P.clock < float(e.get_meta("pw_drawn", -9.0)): continue
		var t := float(C.draw_t) * (float(D().copy.boss) if Powers.boss(e) else 1.0)
		a.held[e.get_instance_id()] = P.clock + t
		e.set_meta("pw_drawn", P.clock + t + float(C.draw_rest))


## what its body does: guard, walk, blow
func _pose(a: Ally, what: String, blend := 0.3) -> void:
	var an: AnimationPlayer = a.n.anim if a.n is Folk else null
	if an == null: return
	var C: Dictionary = D().sentinel; var clip: String = C.clips[what]
	an.speed_scale = {"guard": 0.6, "walk": a.v.length() / (1.3 * float(C.size)), "blow": float(C.pace)}[what]
	if an.current_animation != clip and an.has_animation(clip): an.play(clip, blend)


# ---------------------------------------------------------------- the copy

## its time is over: it goes in a burst of light
func _burst(a: Ally) -> void:
	P.moves.kit().play("burst", Vector3(a.x, 0.75 + a.y - (Wild.gy(a.x, a.z) if g.in_wild else 0.0), a.z), {"look": "holy", "k": 0.9})
	_put_by(a); mine.erase(a)


# ---------------------------------------------------------------- where they are

func _you() -> Vector2: return Vector2(g.player.x, g.player.z)
func _fwd() -> Vector2: return Vector2(-sin(g.player.yaw), -cos(g.player.yaw))


## is that spot near and before your eyes, where one of them would hide what you fight?
func _before_you(at: Vector2) -> bool:
	var q := at - _you(); var ahead := q.dot(_fwd())
	return ahead > 0.2 and ahead < 2.6 and absf(q.cross(_fwd())) < 0.75 + ahead * 0.2


## a spot by you: s metres to your right (less than 0: left) and f ahead, or as near to it as the walls let one stand
func _by_you(s: float, f: float) -> Vector2:
	var fw := _fwd(); var at := _you()
	return _reach(at, at + Vector2(-fw.y, fw.x) * s + fw * f)


## the furthest one can stand on the straight way from a to b
func _reach(a: Vector2, b: Vector2) -> Vector2:
	var n := ceili(a.distance_to(b) / 0.25); var at := a
	for i in n:
		var q := a.lerp(b, (i + 1.0) / n)
		if g.dun.collide(q.x, q.y, R): break
		at = q
	return at


func _set_down(a: Ally, at: Vector2) -> void:
	a.x = at.x; a.z = at.y; a.spot = at; a.v = Vector2.ZERO; a.stuck = 0.0


## walk or run toward a spot, stopped by walls as anyone is
func _go(a: Ally, to: Vector2, v: float, dt: float) -> void:
	var d := to - Vector2(a.x, a.z)
	var want := d.normalized() * minf(v, d.length() * 6.0)
	a.v = a.v.move_toward(want, float(D()[a.who].acc) * dt)
	var was := Vector2(a.x, a.z)
	g.dun.move(a, a.v.x * dt, a.v.y * dt, R)
	a.v = (Vector2(a.x, a.z) - was) / maxf(dt, 0.001)
	a.stuck = a.stuck + dt if want.length() > 0.8 and a.v.length() < 0.35 else 0.0


func _turn(a: Ally, to: Vector2, k: float, dt: float) -> void:
	if to.length() > 0.05: a.yaw = lerp_angle(a.yaw, atan2(to.x, to.y), 1.0 - exp(-dt * k))


## left behind, caught in a corner, or on another height than you
func _lost(a: Ally, far: float) -> bool:
	return _you().distance_to(Vector2(a.x, a.z)) > far or a.stuck > 1.2 or absf(a.y - _your_y()) > 3.0 or g.dun.is_wall(a.x, a.z)


## the foe for one of yours, as your pets choose theirs (Tactics): within r of it and not far from you. ok: which it would rather have
func _pick(a: Ally, r: float, ok := func(_e): return true):
	var p = g.player; var fit := func(e): return e.ai != "spawner" and not e.under and Vector2(e.x - p.x, e.z - p.z).length() < r + 2.0
	var e = g.tactics.pick_target(a.x, a.z, r, not g.in_wild, func(o): return fit.call(o) and ok.call(o))
	return e if e != null else g.tactics.pick_target(a.x, a.z, r, not g.in_wild, fit)


## the ground you stand on (in deep water: where your feet are)
func _your_y() -> float: return g.player.ground_y(g) - g.player.sink if g.in_wild else 0.0


## put its body where it is
func _place(a: Ally) -> void:
	if a.who != "copy":
		var y := Wild.gy(a.x, a.z) if g.in_wild else 0.0
		if a.who == "shadow":
			if absf(y - _your_y()) > 1.0: y = _your_y()   # (you swim, or stand on something)
			if P.clock >= a.stay: y += g.player.jy          # it jumps with you
		elif g.in_wild and g.wild.in_water(a.x, a.z): y -= 0.3
		a.y = y
	var low := 0.0
	if a.who == "sentinel":   # up out of the ground, and back into it
		var T := float(D().sentinel.rise)
		low = smoothstep(0.0, 1.0, a.gone / T if a.gone >= 0.0 else 1.0 - a.age / T) * 2.1 * float(D().sentinel.size)
	a.n.position = Vector3(a.x, a.y - low, a.z)
	a.n.rotation.y = a.yaw
	if a.n is PackBeast: a.n.speed = a.v.length()
	if a.shown == a.there: return
	a.shown = a.there
	if a.n is PowerShade: a.n.show_k(maxf(0.0, a.there))
	elif a.who == "wolf": PowerShade.fade(a.n.get_meta("bits"), maxf(0.0, a.there))


func _puff(a: Ally, lk: String) -> void: P.moves.kit().play("burst", Vector3(a.x, 0.7, a.z), {"look": lk, "k": 0.8, "quiet": true})


## the ground breaks where a sentinel comes up or goes down
func _dust(a: Ally) -> void:
	var kit = P.moves.kit(); var at := Vector3(a.x, 0.0, a.z)
	kit.play("slam", at, {"look": "stone", "k": 0.6})
	for i in 3: kit.later(0.25 + 0.25 * i, "wall", at, {"look": "stone", "k": 0.6})
	var m: MeshInstance3D = kit.mark("crack", a.x, a.z, 0.9, "stone")
	AttackFx.show_k(m, 1.0); kit.landed(m)


# ---------------------------------------------------------------- their bodies

func _new(who: String, id: String, r: int, i: int) -> Ally:
	var a := Ally.new()
	a.who = who; a.id = id; a.r = r; a.i = i
	a.n = _pool[who].pop_back() if not _pool[who].is_empty() else _make(who)
	_warm = _warm.filter(func(w): return w[0] != a.n)
	a.n.process_mode = Node.PROCESS_MODE_INHERIT; a.n.visible = true
	mine.append(a)
	return a


func _put_by(a: Ally) -> void:
	a.gone = maxf(a.gone, 0.0)
	_sleep(a.n)
	_pool[a.who].append(a.n)


func _sleep(n: Node3D) -> void: n.visible = false; n.process_mode = Node.PROCESS_MODE_DISABLED


func _look() -> String: return JSON.stringify(g.player.gear_look())


func _make(who: String) -> Node3D:
	var n: Node3D = null
	match who:
		"shadow": n = PowerShade.body(g)
		"copy": n = PowerShade.body(g, "pale")
		"wolf": n = PackBeast.make("power:wolf")
		_: n = _stone()
	if n is PackBeast:
		n.auto = false; n.parent_k = float(D().wolf.size); n.scale = Vector3.ONE * n.parent_k
		var eyes := _eyes(n, D().wolf.eye); n.set_meta("bits", PowerShade.paint(n, "ghost")); PowerShade.paint(eyes, "eyes")
		n.anim.current_animation_changed.connect(func(c): if str(c) in ["walk", "run"]: n.anim.seek.call_deferred(randf()))   # no two run on the same foot
	if n is PowerShade: n.set_meta("look", _look())
	add_child(n)
	if who == "sentinel": n.set_process(false)   # (its clips are played from here)
	return n


## what a sentinel is cut from (kept): its plate from two stones with the trim in a third, what it wears under it from the second
func _carved(what: String) -> Material:
	if _stones.has(what): return _stones[what]
	var S: Array = D().sentinel.stone; var m: Material
	if what == "hammer": m = Art.pack_material(str(S[0][0]), Color(str(S[0][1])), true, false); m.uv1_scale = Vector3.ONE / float(S[0][2])
	else:
		var L := S if what == "plate" else [S[1]]
		m = PeopleKit._material({"mode": 2 if what == "plate" else 1, "sets": L.map(func(q): return q[0]), "tints": L.map(func(q): return q[1]), "metals": [0.0, 0.0, 0.0], "wear": 0.8}).duplicate()
		for i in L.size(): m.set_shader_parameter("metres_" + "abc"[i], float(L[i][2]))
	_stones[what] = m
	return m


## a knight in plate with a great hammer, all of it one living stone: nobody is in there, only two lights behind the visor
func _stone() -> Folk:
	var C: Dictionary = D().sentinel; var f := Folk.new()
	f._dressed = true; f.look = false
	if Folk._pack_ready() and f._put_model((C.look as Dictionary).duplicate(true), ""):
		FolkClips.attach_fight(f.anim, "people:knight")
		for m: MeshInstance3D in f.find_children("*", "MeshInstance3D", true, false): m.material_override = _carved("plate" if str(m.get_parent().name).begins_with("slot_") else "under")
		var w := MonsterGear.hold(f.model, str(C.hold), "", float(C.hold_k))
		if w != null: for m: MeshInstance3D in w.find_children("*", "MeshInstance3D", true, false): m.material_override = _carved("hammer")
	else:
		f._build("knight", "#8a8a84", "#6a6a64", 1.0, 3); f.to_stone(Color(str(C.stone[0][1])))
	var m := StandardMaterial3D.new(); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.albedo_color = AttackFx._col(C.eye[2])
	for eye in _eyes(f, C.eye).get_children(): eye.material_override = m
	f.scale = Vector3.ONE * float(C.size)
	return f


## two small lights for eyes on a body's head. E: where the right one is (in the body's own measure) and how big
func _eyes(n: Node3D, E: Array) -> Node3D:
	var sks := n.find_children("*", "Skeleton3D", true, false); var at := BoneAttachment3D.new()
	if sks.is_empty(): n.add_child(at); return at
	var sk := sks[0] as Skeleton3D; at.bone_name = "head"; sk.add_child(at)
	for s in [-1.0, 1.0]:
		var eye := MeshInstance3D.new(); eye.mesh = BoxMesh.new(); eye.mesh.size = AttackFx._v3(E[1]); at.add_child(eye)
		eye.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		eye.transform = sk.get_bone_global_rest(sk.find_bone("head")).affine_inverse() * Transform3D(Basis(), AttackFx._v3(E[0]) * Vector3(s, 1, 1))
	return at


## what sits in your slots is built before it is called, one body a frame, and drawn unseen for a few frames; what no slot holds any
## more is let go. (A Wild Card can call any you own.) Never while a foe is after you, if it can wait: a shadow in last week's coat
## is better than a hitch
func _ahead(dt: float) -> void:
	for w in _warm.duplicate():
		w[1] -= 1
		if w[1] > 0: continue
		_warm.erase(w)
		if is_instance_valid(w[0]): _sleep(w[0])
	_check -= dt
	if _check > 0.0: return
	_check = 1.0
	PowerShade.daylight(g.sky.day if g.in_wild and g.sky.on and not g.sky.indoor else 0.0)
	for who in OF:
		var id: String = OF[who]; var r: int = P.rank(id) if P.worn(id) else P.rank(id) + 1 if P.rank(id) > 0 and P.worn("wild_card") and who != "copy" else 0
		var L: Array = _pool[who]; var out := mine.filter(func(a): return a.who == who).size()
		var want := 0 if r == 0 else floori(P.val(id, "n", r) + 0.01) if who == "wolf" else 2 if who == "sentinel" or (who == "shadow" and P.fused("army_of_one")) else 1
		if want == 0:
			for n in L: n.queue_free()
			L.clear(); continue
		if L.is_empty() and out >= want: continue
		if P.why_not() != "" and not L.is_empty(): continue
		if who in ["shadow", "copy"]:
			for n in L.duplicate(): if n.get_meta("look") != _look(): L.erase(n); n.queue_free()
		if L.size() + out < want:
			_check = 0.0   # (the next one next frame)
			if g.turn(): _try_on(_make(who), who)
			return


## a body just built is drawn before you for a few frames, all but unseen (a sentinel: under the ground), and so are the effects it
## comes with, too small to see: nothing is left to make ready when it is called
func _try_on(n: Node3D, who: String) -> void:
	var C: Transform3D = g.player.cam.global_transform; var f := _fwd() * 8.0; var kit = P.moves.kit()
	n.position = C.origin - C.basis.z * 3.0 - Vector3(0, 0.8, 0) if who != "sentinel" else Vector3(g.player.x + f.x, _your_y() - 2.4, g.player.z + f.y)
	if n is PowerShade: n.show_k(0.004)
	elif who == "wolf": PowerShade.fade(n.get_meta("bits"), 0.004)
	_pool[who].append(n); _warm.append([n, 3])
	kit.warm(C.origin - C.basis.z * 0.9)   # (what every effect is drawn with, cracks in the ground and struck air too: once)
	for u: Array in FX[who]:
		var rows: Array = AttackFx.D().plays.get(":".join(u), AttackFx.D().plays[u[0]]).L
		for i in rows.size(): if int(rows[i].get("q", 0)) <= AttackFx.tier(): kit._go(u[0], i, rows[i], u[1], C.origin - C.basis.z * 0.9, 0.004, null)
