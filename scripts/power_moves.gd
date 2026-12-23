extends Node
class_name PowerMoves
## What an active power does when you use it: the "do" words of data/powers.json (scripts/powers.gd). Whatever takes a
## moment (a dash, a wave, a beam, a dark star, a foe in the air) runs here in tick() and is gone when you change place.
## Values named by a word (m, t, n) are looked up at the power's rank. m is always "times your weapon's or fists' damage".
##
##   dash d m el            through foes, each struck once         wave len w sp m [kb el slow spikes water]   runs on along the ground
##   blink r                behind the foe you look at             next m t       your next blow is m times as hard
##   bolts r m              lightning on every foe near            on t           a timed power begins (its fx work while it lasts)
##   summon who n t [m]     power_allies.gd                        cone r a m [el kb stun breath]
##   rocket r sp m          your fist flies                        launch r m up stun      up into the air
##   grab r R m stun        lifted, then slammed down              meteor up R m fall stun leap and crash down
##   nova r m stun el       all in sight round you                 shell v t      veil t
##   daggers n m sp r       they seek foes                         beam r m n every el     sun d R t n m
##   wild                   another of your powers, one rank up
## Every blow here is a power's own (Powers.item): your damage powers multiply it, and it sets off what a punch sets off.

const NEARLY := 0.03

var P: Powers
var g
var _go := {}              # the dash under way
var _leap := {}            # the leap under way
var _waves: Array = []
var _air: Array = []       # foes thrown or lifted: {e, t, T, up, hold}
var _beams: Array = []
var _suns: Array = []
var _hung: Array = []      # bolts hanging in broken time (Frozen Thunder): [foe, times, power, rank]
var _back: Array = []      # flying fists that come back


## the attack effects
func kit() -> AttackFx: return g.kit


func busy() -> bool: return not _go.is_empty() or not _leap.is_empty()


func clear() -> void:
	for s in _suns: if is_instance_valid(s.node): s.node.queue_free()
	_go = {}; _leap = {}; _waves = []; _air = []; _beams = []; _suns = []; _hung = []; _back = []


# ---------------------------------------------------------------- the words

func run(q: Dictionary, id: String, r: int, wild := false) -> bool:
	var p = g.player; var f: Vector2 = g.spec._fwd()
	var m := P.val(id, q.m, r) if q.has("m") else 1.0
	var T := P.val(id, q.t, r) if q.has("t") else 0.0
	var lk := str(q.get("lk", "steel")); var el := str(q.get("el", "")); var here := Vector3(p.x, 0.0, p.z)
	match str(q.k):
		"on": P.start(id, r, T, wild)
		"dash":
			if _saddled(): return false
			_go = {"f": f, "left": float(q.d), "hit": {}, "m": m, "id": id, "r": r, "el": el, "lk": lk}
			P.looks.dash(f, float(q.d))
		"wave":
			var o := q.duplicate(); o.merge({"id": id, "r": r, "m": m, "f": f, "gone": 0.0, "hit": {}, "look": 0.0}, true)
			if id == "shockwave_punch" and P.flag("giant") and P.fused("titans_clap"): o.w *= float(Powers.FU.titans_clap.wide); o.down = float(Powers.FU.titans_clap.down)
			if id == "frozen_fangs" and P.fused("absolute_zero"): o.frz = float(Powers.FU.absolute_zero.frz)
			P.later(_swing() if q.has("punch") else 0.0, func(): o.x = p.x; o.z = p.z; o.f = g.spec._fwd(); _waves.append(o); P.looks.wave(o); _feel(q))
		"blink":
			if P.twinned: return true   # (cast twice: you stay behind it, and the blow grows)
			if _saddled(): return false
			var e = g.aim_target()
			if not Powers.alive(e) or e.ai == "spawner": return _no("Look at a foe first.")
			var s = _behind(e)
			if s == null: return _no("There is no room behind it.")
			p.x = s.x; p.z = s.y
			var d := Vector2(e.x - p.x, e.z - p.z)
			p.yaw = atan2(-d.x, -d.y); p.pitch = clampf(atan2(e.eye_y(g.time) - Player.EYE, d.length()), -1.0, 1.0)
			P.looks.blink(here, Vector3(p.x, 0.0, p.z))
			P.blinked = weakref(e)
		"next":
			var was := P.next.filter(func(n): return n.id == id and int(n.used) == 0)
			if P.twinned and not was.is_empty(): m = float(was[0].m) + m - 1.0   # (cast twice, the one blow is that much harder: twice x2 is x3)
			P.next = P.next.filter(func(n): return n.id != id); P.next.append({"id": id, "m": m, "t": P.clock + T, "used": 0})
		"bolts":
			var L := P.near(p.x, p.z, float(q.r))
			if L.is_empty(): return _no("No foe is near enough.")
			P.looks.sky()
			for i in L.size():
				if P.flag("timebreak") and P.fused("frozen_thunder"): _hung.append([L[i], m * float(Powers.FU.frozen_thunder.x), id, r]); P.looks.hang(L[i]); continue
				P.later(0.05 * mini(i, 12), func(): _bolt_hit(L[i], m, id, el))
			g.shake(0.3)
		"summon":
			if P.allies == null: return false
			P.allies.call_up(q, id, r, T)
			P.looks.summon(lk)
		"cone": P.later(_swing(true) if q.has("punch") else 0.0, func(): _cone(q, id, r, m))
		"rocket": P.later(_swing(), func(): _rocket(q, id, m))
		"launch":
			var e = _front(float(q.r))
			if e == null: return _no("Nobody is in reach.")
			P.later(_swing(true), _launch.bind([e], q, id, m))
		"grab":
			var e = _front(float(q.r))
			if e == null: return _no("Nobody is in reach.")
			var T2 := 0.2 if Powers.rooted(e) else 0.55
			if not Powers.rooted(e): _stun(e, T2 + float(q.stun)); _air.append({"e": e, "t": 0.0, "T": T2, "up": 1.1, "hold": true})
			P.later(T2 * 0.6, func(): _swing(true))
			P.later(T2, _slam.bind([e], Vector2(e.x, e.z), q, id, m))
		"meteor":
			if P.twinned and not _leap.is_empty(): _leap.twin = true; return true   # (cast twice: it strikes twice where you land)
			if _saddled() or p.swim: return _no("Not from here.") if p.swim else false
			var room: float = g.dun.ceil_at(p.x, p.z) - Player.EYE - 0.25 - p.jy   # never through a ceiling
			p.vy = minf(float(q.up), sqrt(2.0 * Player.GRAV * maxf(0.05, room))); p.jy = maxf(p.jy, 0.02)
			_leap = {"q": q, "id": id, "r": r, "m": m, "f": f, "t": 0.0, "top": 0.0}
			P.looks.leap()
		"nova":
			var L := P.near(p.x, p.z, float(q.r), true)
			if L.is_empty(): return _no("No foe is near enough.")
			var t := P.val(id, q.stun, r)
			P.looks.dawn(float(q.r), L); g.shake(0.2)
			for e in L: _hit(e, m, id, el); _stun(e, t)
		"shell": P.shell = p.max_hp * P.val(id, q.v, r)
		"veil": g.spec.do_part({"k": "veil", "t": T}, {"sp": "shadow", "id": id}); P.looks.begin(id)
		"daggers":
			var L := P.near(p.x, p.z, float(q.r), true)
			if L.is_empty(): return _no("No foe is near enough.")
			var n := floori(P.val(id, q.n, r) + 0.01)
			for i in n: P.later(0.05 * i, func(): _dagger(L, i, q, id, m))
		"beam": _beams.append({"q": q, "id": id, "m": m / float(q.n), "n": int(q.n), "next": P.clock})
		"sun":
			var o2 = g.aim_target()   # over the foe you look at, or the nearest before you; else as far ahead as it goes
			if o2 == null: o2 = _front(float(q.d))
			var d := _open(f, float(q.d) if o2 == null else minf(float(q.d), Vector2(o2.x - p.x, o2.z - p.z).length()))
			var s := {"q": q, "id": id, "m": m / float(q.n), "x": p.x + f.x * d, "z": p.z + f.y * d, "t": 0.0, "T": T, "next": 0.0, "node": null}
			s.node = P.looks.sun(s); _suns.append(s)
		"wild":
			var L := P.owned().filter(func(o): return Powers.R[o].ty == "a" and o != id and not P.on.has(o) and not P.cd.has(o))   # (one that is still waiting can't be drawn)
			L.shuffle()
			for o in L:
				if P.fire(o, P.rank(o) + 1, true): P.cd[o] = P.cd_of(o); P.cd0[o] = P.cd[o]; P.looks.wild(); g.say_p(str(Powers.R[o].n).to_upper(), Color("#ffe08a")); return true
			return _no("None of your other powers can answer just now.")
	if q.has("snd") and not q.has("punch"): kit().sound(str(q.snd), here + Vector3(0, 1.0, 0), -5.0)
	return true


# ---------------------------------------------------------------- helpers

func _no(txt: String) -> bool: g.say(txt, Color("#cbb898")); return false


func _saddled() -> bool:
	if not g.mounts.riding(): return false
	g.say("Not while riding.", Color("#cbb898"))
	return true


func _hit(e, m: float, id: String, el := "") -> void:
	if Powers.alive(e): g.hit(e, P.base() * m, P.item(id, el))


## stunned, and whatever it was winding up is lost. Not a boss
func _stun(e, t: float) -> void:
	if t > 0.0 and Powers.alive(e) and not Powers.boss(e): g.feel.stagger(e, t)


func _push(e, f: Vector2, d: float) -> void:
	if d > 0.0 and Powers.alive(e) and not Powers.rooted(e): g.feel.push(e, f, d)


## the weight of a big punch: the camera, a held breath, its sound. punch: 1 to 3
func _feel(q: Dictionary) -> void:
	var n := float(q.get("punch", 0)); var p = g.player
	if n > 0.0: g.feel.kick_cam(-0.018 * n, randf_range(-0.012, 0.012) * n); g.feel.stop(0.035 * n); g.shake(0.1 + 0.13 * n); g.feel.rumble("heavy")
	if n > 0.0 and q.has("snd"): kit().sound(str(q.snd), Vector3(p.x, 1.0, p.z), -5.0 + 1.5 * n)   # (run plays the others)


## your arm throws the blow (your fist's or weapon's own swing). Returns how long until it lands
func _swing(heavy := false) -> float:
	var p = g.player
	if p.weapons.is_empty() or not (p.weapons[0] is Dictionary): return 0.0
	if not p.strike.is_empty(): p.land_strike(g)   # (a blow already on its way lands first)
	var tm := FPMoves.timing(p.weapons[0], heavy, 1.0)
	p.swing = tm.x if tm.x > 0.0 else 0.25; p.swing_len = p.swing; p.swing_off = false
	p.wcd[0] = maxf(p.wcd[0], p.swing)
	if heavy: p.hvy_t = 0.5
	return p.swing * (tm.y if tm.x > 0.0 else 0.4)


## the nearest foe before you, in reach and in sight
func _front(r: float):
	var p = g.player; var f: Vector2 = g.spec._fwd()
	for e in P.near(p.x, p.z, r, true):
		var v := Vector2(e.x - p.x, e.z - p.z)
		if v.length() < 0.7 or v.normalized().dot(f) > 0.6: return e
	return null


## a free spot at a foe's back (or, where a wall is there, as near to it as there is), or null
func _behind(e):
	var back := Vector2(-sin(e.yaw), -cos(e.yaw)); var r: float = maxf(e.near, e.cr + Player.RADIUS) + 0.35
	for a in [0.0, 0.4, -0.4, 0.8, -0.8, 1.2, -1.2, 1.7, -1.7, 2.3, -2.3, PI]:
		var v := Vector2(e.x, e.z) + back.rotated(a) * r
		if not g.dun.collide(v.x, v.y, Player.RADIUS) and g.dun.los(e.x, e.z, v.x, v.y): return v
	return null


## how far ahead it is open, up to d
func _open(f: Vector2, d: float) -> float:
	var p = g.player; var t := 0.4
	while t < d:
		if g.dun.collide(p.x + f.x * t, p.z + f.y * t, 0.3): return maxf(0.0, t - 0.3)
		t += 0.25
	return d


# ---------------------------------------------------------------- the blows

## (a foe comes in an Array: it may be gone by the time the blow lands)
func _launch(one: Array, q: Dictionary, id: String, m: float) -> void:
	var e = one[0]
	if not Powers.alive(e): return
	_hit(e, m, id, str(q.get("el", ""))); _feel(q)
	P.looks.uppercut(e)
	if not Powers.rooted(e): _stun(e, float(q.stun)); _air.append({"e": e, "t": 0.0, "T": 1.0, "up": float(q.up)})


## down it goes, on whoever stands there
func _slam(one: Array, at: Vector2, q: Dictionary, id: String, m: float) -> void:
	if is_instance_valid(one[0]): at = Vector2(one[0].x, one[0].z); one[0].lift = 0.0; _air = _air.filter(func(a): return a.e != one[0])
	P.looks.slam(at, float(q.R)); _feel(q)
	for o in P.near(at.x, at.y, float(q.R), true): _hit(o, m, id, str(q.get("el", ""))); _stun(o, float(q.stun))


func _cone(q: Dictionary, id: String, r: int, m: float) -> void:
	var p = g.player; var f: Vector2 = g.spec._fwd(); var R := float(q.r)
	for e in P.near(p.x, p.z, R, true):
		var v := Vector2(e.x - p.x, e.z - p.z)
		if v.length() > 0.7 and absf(v.angle_to(f)) > float(q.a) / 2.0 + atan2(e.cr, v.length()): continue
		if id == "flame_roar" and P.fused("inferno"): e.set_meta("roar", P.clock + float(Powers.FU.inferno.t))
		_hit(e, m, id, str(q.get("el", "")))
		_push(e, v.normalized() if v.length() > 0.01 else f, float(q.get("kb", 0.0))); _stun(e, float(q.get("stun", 0.0)))
	if q.has("breath"): _beams.append({"q": {"r": R, "a": float(q.a)}, "id": id, "m": 0.0, "n": 0, "next": 0.0, "end": P.clock + 0.55})
	else: P.looks.world(f, R)
	_feel(q)


## your fist itself, flying (Returning Fist: through them, and back)
func _rocket(q: Dictionary, id: String, m: float) -> void:
	var p = g.player; var A: Vector3 = p.aim_dir().normalized(); var sp := float(q.sp); var back := P.fused("returning_fist")
	var hv = g.aim_help_vy(A)
	if hv != null: A = Vector3(A.x, hv * Vector2(A.x, A.z).length(), A.z).normalized()
	var root := Node3D.new(); root.set_meta("face", true); root.set_meta("spin", 0.0)
	root.add_child(P.looks.dress_fist())
	var pos := Vector3(p.x, Player.EYE + p.jy - 0.15, p.z) + A * 0.5
	root.position = pos + Vector3(0, Wild.gy(pos.x, pos.z), 0); g.add_child(root); MonsterGear.fly(root, A, 0.0)
	var o := {"mesh": root, "pos": pos, "vel": A * sp, "d": P.base() * m, "w": P.item(id), "pc": 99 if back else 1, "l": float(q.r) / sp, "r": 0.28, "hs": []}
	if back: o.ret = float(q.r) / sp; o.l = 5.0; _back.append(o)
	g.pshots.append(o)
	P.looks.rocket(root, A, float(q.r) / sp)
	_feel(q)


func _dagger(L: Array, i: int, q: Dictionary, id: String, m: float) -> void:
	var on: Array = L.filter(func(e): return Powers.alive(e))
	if on.is_empty(): return
	var e = on[i % on.size()]; var p = g.player
	var rt := Vector2(cos(p.yaw), -sin(p.yaw)); var sd := 1.0 if i % 2 == 0 else -1.0
	var pos := Vector3(p.x + rt.x * sd * 0.4, Player.EYE + p.jy + 0.1, p.z + rt.y * sd * 0.4)
	var v := (Vector3(e.x, e.eye_y(g.time), e.z) - pos).normalized().rotated(Vector3.UP, -sd * 0.45)
	var n: Node3D = MonsterGear.shot("dagger", 1.0)
	if n == null: n = kit().bolt("void")
	n.position = pos + Vector3(0, Wild.gy(pos.x, pos.z), 0); g.add_child(n); MonsterGear.fly(n, v, 0.0); P.looks.dagger(n)
	g.pshots.append({"mesh": n, "pos": pos, "vel": v * float(q.sp), "d": P.base() * m, "w": P.item(id, "", "dagger"), "pc": 1, "l": 2.4, "r": 0.2, "hs": [], "seek": e, "seek_k": 7.0})


## an enemy's shot, taken out of the air and sent back where it came from
func throw_back(q: Dictionary, k: float) -> void:
	g.eshots.erase(q)
	var e = q.src if is_instance_valid(q.src) and q.src is Enemy and Powers.alive(q.src) else g.aim_target()   # (its archer may be gone)
	var to: Vector3 = (Vector3(e.x, e.eye_y(g.time), e.z) - q.pos).normalized() if e != null else g.player.aim_dir()
	var o := {"mesh": q.mesh, "pos": q.pos, "vel": to * maxf(11.0, q.vel.length() * 1.4), "w": Powers.HITS, "pc": 1, "l": 2.2, "r": 0.3, "hs": [], "spark": true}
	o.d = maxf(float(q.d), P.base()) * k * minf(Powers.tn("cap", 40.0), P.mult(null, P.bare()))
	if e != null: o.seek = e; o.seek_k = 6.0
	q.mesh.visible = true
	g.pshots.append(o)
	g.say_p("CAUGHT" if k > 1.0 else "BOUNCED", Color("#cfe6ff")); kit().sound("parry", q.pos, -7.0)


# ---------------------------------------------------------------- lightning and explosions (looks; the damage is the caller's)

func _bolt_hit(e, m: float, id: String, el: String) -> void:
	if Powers.alive(e): P.looks.strike(e, true); _hit(e, m, id, el)


func bolt_on(e) -> void: P.looks.strike(e)
func boom(x: float, z: float, r: float, lk: String, k := 1.0) -> void: P.looks.boom(x, z, r, lk, k)


# ---------------------------------------------------------------- what a timed power does again and again

func pulse(f: Dictionary, id: String, r: int) -> void:
	if P.flag("ghost"): return   # (a ghost's storms and blades strike nobody either)
	var p = g.player; var x := P.val(id, f.v, r) if f.has("v") else float(f.get("x", 1.0))
	match str(f.do):
		"zap":
			var storm: bool = P.fused("black_storm") and not _suns.is_empty()   # the cloud stands over the dark star
			var L: Array = P.near(_suns[0].x, _suns[0].z, float(_suns[0].q.R), true) if storm else P.near(p.x, p.z, float(f.r), true)
			if not storm and L.size() > 1: L = [L[randi() % mini(3, L.size())]]
			for e in L: bolt_on(e); P.spark_x(e, x, id)
		"spin": for e in P.near(p.x, p.z, float(f.r), true): P.spark_x(e, x, id); P.looks.spun(e)
		"trample":
			if g.mounts.riding() and P.still <= 0.0:
				for e in P.near(p.x, p.z, float(f.r)): P.spark_x(e, x, id); _push(e, Vector2(e.x - p.x, e.z - p.z), 0.8); kit().play("puff", Vector3(e.x, 0.1, e.z), {"look": "stone"})


## a timed power is over
func ended(id: String) -> void:
	if id != "time_break": return
	for h in _hung: _bolt_hit(h[0], h[1], h[2], "")
	if not _hung.is_empty(): g.shake(0.5); g.feel.stop(0.08)
	_hung = []


# ---------------------------------------------------------------- frame by frame

func tick(dt: float) -> void:
	if not _go.is_empty(): _dash(dt)
	if not _leap.is_empty(): _fall(dt)
	for w in _waves.duplicate(): _wave(w, dt)
	for a in _air.duplicate(): _lift(a, dt)
	for b in _beams.duplicate(): _beam(b)
	for s in _suns.duplicate(): _sun(s, dt)
	for o in _back.duplicate():
		if not (o in g.pshots): _back.erase(o)
		elif float(o.ret) > 0.0 and g.dun.is_wall(o.pos.x + o.vel.x * 0.05, o.pos.z + o.vel.z * 0.05): o.ret = 0.0   # a wall turns it too
		if float(o.ret) <= 0.0: o.hs.clear(); _back.erase(o)   # on its way back it hits them again


## in steps that stop at any wall, like walking (Dungeon.move): it can never end inside one
func _step(f: Vector2, d: float) -> bool:
	var p = g.player; var n := maxi(1, ceili(d / 0.2))
	for i in n:
		var x: float = p.x; var z: float = p.z
		g.dun.move(p, f.x * d / n, f.y * d / n, Player.RADIUS)
		if Vector2(p.x - x, p.z - z).length() < d / n * 0.3: return false
	return true


func _dash(dt: float) -> void:
	var p = g.player; var d := minf(float(_go.left), 35.0 * dt)
	var on := _step(_go.f, d)
	_go.left -= d
	for e in P.near(p.x, p.z, 1.3):
		if _go.hit.has(e): continue
		_go.hit[e] = true
		_hit(e, _go.m, _go.id, _go.el); kit().play("burst", Vector3(e.x, e.eye_y(g.time), e.z), {"look": _go.lk})
	if not on or float(_go.left) <= NEARLY: P.looks.dashed(); _go = {}


func _fall(dt: float) -> void:
	var p = g.player; var L := _leap; var y: float = p.jy + p.ground_y(g)
	L.t += dt; L.top = y if L.t <= dt else maxf(float(L.top), y)
	_step(L.f, 5.0 * dt)
	if p.vy < 0.0: p.vy -= 22.0 * dt; P.looks.falling()   # and down like a stone
	if float(L.t) < 6.0 and (p.jy > 0.0 or float(L.t) < 0.1): return
	_leap = {}
	if p.jy > 0.0: return   # something holds you up: no crash without a landing
	var q: Dictionary = L.q
	var m: float = L.m * (1.0 + minf(float(q.fall_max), float(q.fall) * maxf(0.0, float(L.top) - y)))   # harder the further you fell
	_crash(q, L.id, m, Vector2(p.x, p.z))
	if L.has("twin"): P.later(0.25, _crash.bind(q, L.id, m, Vector2(p.x, p.z)))


func _crash(q: Dictionary, id: String, m: float, at: Vector2) -> void:
	P.looks.crash(float(q.R)); _feel(q)
	for e in P.near(at.x, at.y, float(q.R), true): _hit(e, m, id); _stun(e, float(q.stun)); _push(e, Vector2(e.x, e.z) - at, 0.8)


func _wave(w: Dictionary, dt: float) -> void:
	var a: float = w.gone; w.gone = minf(float(w.len), a + float(w.sp) * dt); var f: Vector2 = w.f
	if g.dun.seg_wall(w.x + f.x * a, w.z + f.y * a, w.x + f.x * w.gone, w.z + f.y * w.gone): w.len = w.gone   # a wall ends it
	for e in P.foes():
		if w.hit.has(e): continue
		var v := Vector2(e.x - w.x, e.z - w.z); var al := v.dot(f)
		if al < -0.3 or al > float(w.gone) + e.cr or absf(v.cross(f)) > float(w.w) + e.cr or not g.dun.los(w.x, w.z, e.x, e.z): continue
		w.hit[e] = true
		_hit(e, w.m, w.id, str(w.get("el", "")))
		_push(e, f, float(w.get("kb", 0.0))); _stun(e, float(w.get("down", 0.0)))
		if w.has("slow") and Powers.alive(e): P.chill(e, float(w.slow))
		if w.has("frz"): P.freeze(e, float(w.frz))   # (one the spikes killed froze first, and shatters)
	while float(w.look) < float(w.gone):
		w.look += 0.8
		var c := Vector2(w.x, w.z) + f * float(w.look); var rt := Vector2(-f.y, f.x); var n := maxi(1, roundi(float(w.w) / 1.1))
		for i in n:
			var o := c + rt * ((i + 0.5) / n * 2.0 - 1.0) * float(w.w) * (0.0 if n == 1 else 1.0)
			if not g.dun.is_wall(o.x, o.y): P.looks.wave_at(w, o, rt, i)
	if float(w.gone) >= float(w.len): _waves.erase(w)


## up and down again; one you hold hangs before you
func _lift(a: Dictionary, dt: float) -> void:
	var e = a.e; a.t += dt
	if not Powers.alive(e) or float(a.t) >= float(a.T): _air.erase(a); return
	var k: float = a.t / a.T
	e.lift = float(a.up) * (sin(k * PI * 0.62) if a.has("hold") else 4.0 * k * (1.0 - k))
	if a.has("hold"):
		var p = g.player; var f: Vector2 = g.spec._fwd(); var d: Vector2 = Vector2(p.x, p.z) + f * (e.near + 0.5) - Vector2(e.x, e.z)
		g.dun.move(e, d.x * minf(1.0, dt * 10.0), d.y * minf(1.0, dt * 10.0), e.wall_r())


func _beam(b: Dictionary) -> void:
	var p = g.player; var A: Vector3 = p.aim_dir().normalized(); var f: Vector2 = g.spec._fwd(); var R := float(b.q.r); var L := 0.6
	while L < R and not g.dun.is_wall(p.x + A.x * L, p.z + A.z * L): L += 0.3
	var from := Vector3(p.x, Player.EYE + p.jy - 0.28, p.z) + A * 0.35
	P.looks.breathe(from + Vector3(0, Wild.gy(p.x, p.z), 0), A, L, float(b.q.get("a", 0.0)) * 0.3)
	if b.has("end"):
		if P.clock >= float(b.end): _beams.erase(b)
		return
	if P.clock < float(b.next): return
	b.next = P.clock + float(b.q.every); b.n -= 1
	var lv := maxf(0.05, Vector2(A.x, A.z).length())   # (looking up or down it reaches less far over the ground, and passes over or under some)
	for e in P.foes():
		var v := Vector2(e.x - p.x, e.z - p.z); var al := v.dot(f)
		var y: float = Player.EYE + p.jy - 0.28 + A.y / lv * al + Wild.gy(p.x, p.z) - Wild.gy(e.x, e.z) - e.eye_y(g.time) - e.lift   # how far over its middle the fire goes by
		if al > 0.0 and al < L * lv + e.cr and absf(v.cross(f)) < 0.8 + e.cr and absf(y) < e.m.s * 0.6 + 0.8 and g.dun.los(p.x, p.z, e.x, e.z): _hit(e, b.m, b.id, str(b.q.get("el", "")))
	g.shake(0.08)
	if int(b.n) <= 0: _beams.erase(b)


func _sun(s: Dictionary, dt: float) -> void:
	var q: Dictionary = s.q; s.t += dt; P.looks.sun_tick(s)
	for e in P.near(s.x, s.z, float(q.R), true):
		if Powers.rooted(e): continue
		var d := Vector2(s.x - e.x, s.z - e.z)
		if d.length() > 0.5: d = d.normalized() * minf(d.length() - 0.4, 4.0 * dt); g.dun.move(e, d.x, d.y, e.wall_r())
	if s.t < float(s.next): return
	s.next += float(s.T) / float(q.n)
	var last: bool = s.t + 0.01 >= float(s.T) - float(s.T) / float(q.n)
	P.looks.sun_pulse(s)
	for e in P.near(s.x, s.z, float(q.R) * 0.5 if not last else float(q.R), true): _hit(e, s.m, s.id)
	if not last: return
	P.looks.sun_end(s); g.shake(0.35)
	_suns.erase(s)
