extends Node
class_name StrikeKinds
## The attacks that are more than a blow at arm's length (owner, 23 Dec 2026: every monster fights like the Knight).
## strikes.gd runs them like any other: a wind-up, a line that is set before the blow, the active moment, then the monster
## stands open. A row's "kind":
##   shot    it throws or spits at you        bolt (a row of attack_fx.json "bolts", or "tx:dagger"), n, fan, gap, v, size, rad, home, thru, ret, land
##   lob     the same in an arc, onto a spot that is marked while it flies        R, spread, land
##   charge  a long run along its line and past you; a wall stops it and leaves it reeling        v, len, past, wall
##   dive    the same for what flies: it climbs, then comes down at your chest and up again        up
##   burrow  it goes to ground and comes along under it, the earth swells where it will be, it bursts out        v, down, most, lock, R
##   zone    something it leaves lying        what (pool, fire, cloud, web, mine), R, life, ahead, you (1: where you stand)
##   beam    a thread of light that follows you, holds still, then burns        len, wide, sweep (degrees)
##   breath  a cone out of its mouth for as long as it breathes        reach, arc, turn, every, again, scream (a cry instead: how wide)
##   call    others come: up out of the ground (ground 1), or running from far off        body, n, far, climb
##   wave    a front that tears straight on through the ground: jump it, or step aside        v, len, wide
##   ring    the same all round it, n of them        v, R, gap
##   spikes  one after another out of the ground, or down on it (drop)        pat (line, fan, ring, under: where you stand), n, step, gap, fuse, R
##   blink   it slips away and stands somewhere round you        far, behind
## What a row leaves out is in data/foes/_shared.json "kinds". `own` is what a strike has put in the world, gone the moment
## it is broken off; `live` is what goes on without it (shots still to leave, fronts, marks). Each blow is seen first, hurts
## you once, and none goes through a wall. The looks are attack_fx.gd's (g.kit), by the monster's element or its own.

const KINDS := ["shot", "lob", "charge", "dive", "burrow", "zone", "beam", "breath", "call", "wave", "ring", "spikes", "blink"]
const MARKS := {"fire": "scorch", "shock": "scorch", "frost": "frost", "void": "void", "soul": "rune", "holy": "rune", "ghost": "rune", "ray": "rune"}   # an element's mark on the ground (else a crack)

var g
var S                     # the Strikes
var own := {}             # monster (instance id) -> {n: [its nodes], ...}
var live: Array = []


static func mine(q: Dictionary) -> bool: return str(q.get("kind", "")) in KINDS


static func usual(kind: String) -> Dictionary: return (Strikes.D().get("kinds", {}) as Dictionary).get(kind, {})


## what its row says, else what its kind usually has
static func val(q: Dictionary, key: String, def = null): return q[key] if q.has(key) else usual(str(q.get("kind", ""))).get(key, def)


static func num(q: Dictionary, key: String, def := 0.0) -> float: return float(val(q, key, def))


## how long before the blow its line is set
static func lock(q: Dictionary) -> float: return num(q, "lock", Strikes.num("lock_s", 0.2))


## its element's look, or its own (attack_fx.json "own")
static func look(e, q: Dictionary) -> String: return str(val(q, "look", AttackFx.look_of(e)))


static func mark_of(lk: String) -> String: return MARKS.get(lk, "crack")


func _own(e) -> Dictionary:
	var id: int = e.get_instance_id()
	if not own.has(id): own[id] = {"n": [], "puff": 0.0}
	return own[id]


func _drop(id: int) -> void:
	for n in own.get(id, {}).get("n", []): if is_instance_valid(n): n.queue_free()
	own.erase(id)


func clear() -> void:
	for id in own.keys(): _drop(id)
	for x in live:
		for n in [x.get("n")] + (x.get("spots", []) as Array).map(func(s): return s.n): if is_instance_valid(n): n.queue_free()
	live.clear()


# ---------------------------------------------------------------- how strikes.gd asks

## how long it winds up and how long its moment lasts: some are as long as the way to you
func span(e, q: Dictionary) -> Vector2:
	var T := num(q, "windup", 0.5); var act := num(q, "active", 0.12)
	match str(q.get("kind", "")):
		"shot", "lob": act = maxf(act, (num(q, "n") - 1.0) * num(q, "gap") + 0.05)
		"charge", "dive": act = num(q, "len") / num(q, "v")   # (worked out again as it sets off)
		"burrow": T = num(q, "down") + clampf((Vector2(g.player.x - e.x, g.player.z - e.z).length() - e.near) / num(q, "v"), 0.25, num(q, "most")) + lock(q)
	return Vector2(T, act)


## every frame of the strike, after the part all strikes share
func frame(e, q: Dictionary, dt: float) -> void:
	var o := _own(e)
	if e.sk_ph == 3:
		e.sk_run = false
		if o.get("bob", 0.0) > 0.0: o.bob = move_toward(o.bob, 0.0, dt * 2.5); e.bob = o.bob
	elif e.sk_let: _go(e, q, o, dt)
	else: _ready_up(e, q, o, dt)


## a new strike begins, or this one is over, or was broken off
func stop(e) -> void:
	e.sk_run = false
	if str(e.sk.get("kind", "")) in ["burrow", "blink"]: e.under = false
	_drop(e.get_instance_id())


# ---------------------------------------------------------------- the wind-up: what you see coming

func _ready_up(e, q: Dictionary, o: Dictionary, dt: float) -> void:
	var p = g.player; var kind := str(q.kind); var lk := look(e, q)
	var left: float = e.sk_T - e.sk_t; var is_set: bool = e.sk_ph == 2
	var k: float = 1.0 - left / e.sk_T; var k2: float = 1.0 - left / lock(q)   # how near the blow is; the same since its line was set
	o.puff -= dt
	match kind:
		"charge":   # it paws the ground
			if o.puff <= 0.0: o.puff = 0.28; g.kit.play("skid", Vector3(e.x - sin(e.yaw) * e.cr * 0.6, 0.0, e.z - cos(e.yaw) * e.cr * 0.6), {"look": "stone", "k": 0.8 + e.cr * 0.5})
		"dive": o.bob = num(q, "up") * smoothstep(0.0, 1.0, k / 0.75); e.bob = o.bob
		"burrow": _dig(e, q, o, left, dt)
		"blink":
			if left < 0.26: e.under = true
			if not o.has("mark"): o.mark = _mark(o, "void" if lk in ["void", "steel"] else mark_of(lk), e.x, e.z, e.cr + 0.5, lk)
			AttackFx.show_k(o.mark, k)
		"beam":
			_thread(e, q, o, e.sk_dir.rotated(-_sweep(q, o) * 0.5) if is_set else _nose(e), lk)
			AttackFx.beam_k(o.beam, 0.75 if is_set else lerpf(0.1, 0.45, k))
		"zone":
			var you := num(q, "you") > 0.0
			if not you or e.sk_t <= dt * 1.5: e.sk_at = Vector2(e.x, e.z) + _nose(e) * num(q, "ahead")
			if you and not is_set and g.dun.los(e.x, e.z, p.x, p.z): e.sk_at = Vector2(p.x, p.z)
			if (is_set or not you) and str(val(q, "what")) != "mine":
				if not o.has("mark"): o.mark = _mark(o, mark_of(lk), e.sk_at.x, e.sk_at.y, num(q, "R"), lk)
				AttackFx.show_k(o.mark, k2 if you else k)
		"ring":
			if not o.has("mark"): o.mark = _mark(o, mark_of(lk), e.x, e.z, e.near + 1.0, lk)
			AttackFx.show_k(o.mark, k)
		"wave":
			if is_set and not o.has("rift"):
				o.a = Vector2(e.x, e.z) + e.sk_dir * e.cr; o.b = o.a + e.sk_dir * _open(o.a, e.sk_dir, num(q, "len"))
				o.rift = g.kit.rift(o.a.x, o.a.y, o.b.x, o.b.y, num(q, "wide"), lk); o.n.append(o.rift)
			if o.has("rift"): AttackFx.show_k(o.rift, 0.16 * k2)
		"spikes":
			if is_set and not o.has("spots"): o.spots = _lay(e, q, o, lk)
			for x in o.get("spots", []): if x.n != null and x.t0 < 0.0: AttackFx.show_k(x.n, 0.55 * k2)
	# what it gathers, where the attack will leave its body
	if left < num(q, "gather") and not _what(e, q).begins_with("tx:"):
		if not o.has("mz"):
			o.mz = Node3D.new(); o.mz.position = _from(e, q); add_child(o.mz); o.n.append(o.mz)
			g.kit.follow(o.mz, "gather", lk, _size(e), left)
		o.mz.position = _from(e, q)


static func _nose(e) -> Vector2: return Vector2(sin(e.yaw), cos(e.yaw))


static func _size(e) -> float: return clampf(0.5 + 0.5 * float(e.m.get("s", 1.0)), 0.6, 2.2)


## where it leaves its body: the hand (or weapon) of what has hands, the mouth of the rest; "from" says otherwise. Beyond a
## wall (it stands right against one) it is its own middle
func _from(e, q: Dictionary) -> Vector3:
	var at := AttackFx.muzzle(e, str(q.get("from", "hand" if e.look != null and e.look.fights and not str(q.kind) in ["beam", "breath"] else "mouth")))
	if not g.dun.is_wall(at.x, at.z) and g.dun.los(e.x, e.z, at.x, at.z): return at
	return Vector3(e.x, Wild.gy(e.x, e.z) + e.eye_y(0.0), e.z)


## what it throws: "tx:rock", or a row of "bolts" ("": it throws nothing)
static func _what(e, q: Dictionary) -> String: return str(q.get("bolt", AttackFx.shot_of(e, e.el_now()))) if str(q.kind) in ["shot", "lob"] else ""


func _mark(o: Dictionary, kind: String, x: float, z: float, R: float, lk: String) -> MeshInstance3D:
	var n: MeshInstance3D = g.kit.mark(kind, x, z, R, lk); o.n.append(n)
	return n


## its mark stays where it struck, and fades by itself
func _leave_mark(o: Dictionary, came := true) -> void:
	if not o.has("mark"): return
	o.n.erase(o.mark); g.kit.landed(o.mark, came); o.erase("mark")


## how far the way is open from there, up to `most` metres
func _open(a: Vector2, way: Vector2, most: float) -> float: return minf(most, g.ray_len(a.x, a.y, atan2(way.y, way.x), most))


# ---------------------------------------------------------------- the moment itself

## its first instant
func let_go(e, q: Dictionary) -> void:
	var o := _own(e); var kind := str(q.kind); var lk := look(e, q); var p = g.player
	if not kind in ["charge", "dive", "beam", "breath", "burrow"]: e.sk_spent = true   # what it lets go does the hurting now
	var x := {"k": kind, "src": weakref(e), "q": q, "d": S.blow(e, q), "el": e.el_now(), "lk": lk, "n": null, "t": 0.0, "puff": 0.0, "hit": false}
	match kind:
		"shot", "lob":
			var one := num(q, "gap") > 0.0 and num(q, "n") > 1.0
			for i in (1 if one else int(num(q, "n"))): _throw(e, q, i)
			_cast(e, q)
			if one: x.k = "more"; x.i = 1; x.cn = e.cancel_n; live.append(x)
		"charge", "dive":
			var L := Vector2(p.x - e.x, p.z - e.z).length()
			o.run = clampf(L + num(q, "past"), 2.5, num(q, "len")); o.went = 0.0; o.L = maxf(0.5, L - e.near * 0.5); o.stuck = 0.0
			o.top = float(o.get("bob", 0.0)); o.low = Player.EYE - 0.35 - e.eye_y(0.0)
			var rec: float = e.sk_end - e.sk_T - e.sk_act
			e.sk_act = o.run / num(q, "v") + 0.02; e.sk_end = e.sk_T + e.sk_act + rec
			e.sk_run = true
			if e.look != null: e.look.sk_on = false; e.look.once_t = 0.0; e.look.cur = ""   # its legs (or wings) take over
		"burrow":
			e.under = false; e.sk_run = false; e.sink = minf(e.sink, 0.5)
			g.kit.play("slam", Vector3(e.sk_at.x, 0.0, e.sk_at.y), {"look": "stone", "k": num(q, "R") * 0.7})
			_leave_mark(o)
		"zone": _leave_mark(o, false); _leave(e, x.d, x.el, lk, q, e.sk_at.x, e.sk_at.y)
		"beam":
			if not o.has("beam"): _thread(e, q, o, e.sk_dir, lk)
			if num(q, "sweep") <= 0.0: o.n.erase(o.beam); g.kit.beam_fire(o.beam, maxf(0.3, e.sk_act))
			else: (o.beam.material_override as ShaderMaterial).set_shader_parameter("fire", 1.0); AttackFx.beam_k(o.beam, 1.0); g.kit.sound("beam", o.a, -3.0)
		"call": _call(e, q, lk)
		"wave": if o.has("rift"): o.n.erase(o.rift); x.n = o.rift; x.a = o.a; x.b = o.b; live.append(x)
		"ring":
			_leave_mark(o)
			for i in int(num(q, "n")): live.append(x.merged({"x": e.x, "z": e.z, "r0": float(e.near), "t": -i * num(q, "gap")}, true))
		"spikes":
			x.spots = o.spots if o.has("spots") else _lay(e, q, o, lk)
			for s in x.spots: o.n.erase(s.n)
			live.append(x)
		"blink": _blink(e, q, o, lk)


## every frame of it
func _go(e, q: Dictionary, o: Dictionary, dt: float) -> void:
	match str(q.kind):
		"charge", "dive": _run(e, q, o, dt)
		"burrow": if not e.sk_spent: e.sk_spent = _area(e, S.blow(e, q), e.el_now(), q, e.sk_at.x, e.sk_at.y)
		"breath": _breathe(e, q, o, dt)
		"beam":
			var way: Vector2 = e.sk_dir
			if num(q, "sweep") > 0.0 and o.beam in o.n:
				way = way.rotated(_sweep(q, o) * (clampf((e.sk_t - e.sk_T) / maxf(0.05, e.sk_act), 0.0, 1.0) - 0.5))
				_thread(e, q, o, way, look(e, q))
				if e.sk_t + dt >= e.sk_T + e.sk_act: o.n.erase(o.beam); g.kit.beam_fire(o.beam, 0.2)
			if not e.sk_spent and _on_line(Vector2(o.a.x, o.a.z), way, Vector2(o.b.x - o.a.x, o.b.z - o.a.z).length(), num(q, "wide"), num(q, "over", 9.0)): e.sk_spent = _strike_you(e, S.blow(e, q), e.el_now(), q, way)


## the last step all of them share. True: you rolled through it, or it hurt you. False: you are still safe from the last blow
func _strike_you(src, d: float, el: String, q: Dictionary, way: Vector2) -> bool:
	if g.feel and g.feel.dodged(src): S.stat.dodge += 1; return true
	if g.player.inv > 0.0: return false
	S.land(src, d, el, q, way)
	return true


## a blow on a patch of ground, R round it: you are safe in the air. True: it has found you, or you rolled through it
func _area(src, d: float, el: String, q: Dictionary, x: float, z: float) -> bool:
	var p = g.player; var to := Vector2(p.x - x, p.z - z)
	if to.length() >= num(q, "R") + 0.2 or p.jy > num(q, "over") or not g.dun.los(x, z, p.x, p.z): return false
	return _strike_you(src, d, el, q, to.normalized() if to.length() > 0.05 else Vector2(sin(p.yaw), cos(p.yaw)))


## do you stand on this line (a strip `wide` to each side of it)?
func _on_line(a: Vector2, way: Vector2, L: float, wide: float, over: float) -> bool:
	var p = g.player; var to := Vector2(p.x, p.z) - a; var al: float = to.dot(way)
	return al > 0.0 and al < L + 0.3 and absf(to.cross(way)) < wide and p.jy <= over and g.dun.los(a.x, a.y, p.x, p.z)


# ---------------------------------------------------------------- thrown and spat

## the flash as a spell or a mouthful leaves it (a thing it throws just goes)
func _cast(e, q: Dictionary) -> void: if not _what(e, q).begins_with("tx:"): g.kit.play("cast", _from(e, q), {"look": look(e, q), "world": true, "k": _size(e)})


func _throw(e, q: Dictionary, i: int) -> void:
	var p = g.player; var lob := str(q.kind) == "lob"; var n := int(num(q, "n"))
	var at := _from(e, q); var v := num(q, "v"); var y0 := at.y - Wild.gy(at.x, at.z)
	var to := Vector2(p.x - at.x, p.z - at.z)
	var T := clampf(to.length() / v, num(q, "air"), 1.5) if lob else to.length() / v
	to += S.pv * minf(T, 0.9) * num(q, "lead")   # where you will be
	var off := deg_to_rad(Strikes.num("snap_deg", 35.0))
	var way: Vector2 = e.sk_dir.rotated(clampf(e.sk_dir.angle_to(to), -off, off))   # never out of its side
	if n > 1: way = way.rotated(deg_to_rad(num(q, "fan")) * (float(i) / (n - 1) - 0.5))
	var lk := look(e, q); var what := _what(e, q)
	var o := {"sk": q, "lk": lk, "sz": num(q, "size"), "l": num(q, "life"), "rad": num(q, "rad"), "home": num(q, "home"), "el": e.el_now()}
	for k in ["thru", "ret", "av", "grow", "web"]: if q.has(k): o[k] = q[k]
	var vel := Vector3(way.x * v, clampf((Player.EYE - 0.25 - y0) * v / maxf(1.0, to.length()), -v, v), way.y * v)
	if lob:
		var spot := Vector2(at.x, at.z) + way * minf(to.length(), num(q, "len"))
		if i > 0: spot += Vector2.from_angle(i * 2.4 + e.ph) * num(q, "spread") * randf_range(0.6, 1.0)
		for k in 12:   # never onto or beyond a wall
			if not g.dun.is_wall(spot.x, spot.y) and g.dun.los(e.x, e.z, spot.x, spot.y): break
			spot = spot.lerp(Vector2(e.x, e.z), 0.15)
		vel = Vector3((spot.x - at.x) / T, (0.05 - y0 + 4.5 * T * T) / T, (spot.y - at.z) / T)
		o.g = 9.0; o.l = T + 1.0; o.spot = spot
	if what.begins_with("tx:"): o.tx = what.substr(3)
	else: o.node = g.kit.bolt(what, num(q, "size"))
	var s = g.e_proj(e, Vector3(at.x, y0, at.z), vel, o)
	if s == null:   # too many in the air already
		if o.has("node"): o.node.free()
		return
	s.d = S.blow(e, q)   # (worked out now: its thrower may be dead when it lands)
	if q.has("land"): s.zd = S.blow(e, patch(q.land))
	if lob:
		s.mk = g.kit.mark(mark_of(lk), o.spot.x, o.spot.y, num(q, "R"), lk)
		live.append({"k": "mark", "src": weakref(e), "n": s.mk, "t": 0.0, "T": T})


## it finds you in the air (Game._tick_eshots). The first of a volley hurts whole, the rest a little
func shot_hits(s: Dictionary) -> void:
	if g.player.inv <= 0.0: S.land(s.src if is_instance_valid(s.src) else null, s.d * g.volley_k(s.src), s.el, s.sk, Vector2(s.vel.x, s.vel.z).normalized())


## it is over: on you, on a wall, on the ground, back in its hand, or spent
func shot_ends(s: Dictionary) -> void:
	var q: Dictionary = s.sk; var src = s.src if is_instance_valid(s.src) else null
	if s.has("ret") and src != null and Vector2(s.pos.x - src.x, s.pos.z - src.z).length() < 1.0: return   # caught again
	var x: float = s.pos.x - s.vel.x * 0.03; var z: float = s.pos.z - s.vel.z * 0.03   # (a hand back from the wall it struck)
	var solid: bool = s.has("tx")
	if s.has("spot"):
		g.kit.play("slam" if solid else "blast", Vector3(x, 0.1, z), {"look": s.lk, "k": num(q, "R")})
		if is_instance_valid(s.get("mk")): g.kit.landed(s.mk, Vector2(x, z).distance_to(s.spot) < 0.8)
		if not s.get("hitP", false): _area(src, s.d, s.el, q, x, z)
	else: g.kit.play("puff" if solid else "burst", Vector3(x, maxf(0.1, s.pos.y), z), {"look": s.lk, "k": 0.7 * num(q, "size")})
	if q.has("land"): _leave(src, s.zd, s.el, str(q.land.get("look", s.lk)), q.land, x, z)


## a patch's row, with what every patch has
static func patch(Z: Dictionary) -> Dictionary: return Z.merged(usual("zone")).merged({"kind": "zone"})


## something it leaves lying: it hurts whoever stands in it, or steps on it (Game._tick_hazards)
func _leave(src, d: float, el: String, lk: String, Z: Dictionary, x: float, z: float) -> void:
	if g.dun.is_wall(x, z): return
	var q := patch(Z); var what := str(q.what)
	if what == "mine":
		var gap := float((DB.mt("mines", {}) as Dictionary).get("gap", 2.0))
		if src == null or src.mines >= src.eN(3) or g.hazards.any(func(h): return h.kind == "mine" and Vector2(h.x - x, h.z - z).length() < gap): return
		src.mines += 1
	var h := {"kind": "mine" if what == "mine" else "pool", "x": x, "z": z, "R": float(q.R), "life": float(q.life), "dmg": 0.0 if what == "web" else d, "el": el, "src": src,
		"lk": lk, "mark": {"fire": "scorch", "cloud": "splat", "web": "web", "mine": "rune"}.get(what, "pool")}
	if what == "web": h.slow = float(q.slow)
	if what == "cloud": h.tall = true   # you can't jump over it
	if what == "mine": h.thing = "mine_iron"
	if not g.hz(h): return
	var low: String = {"pool": "bubble_low", "fire": "burn_low", "cloud": "cloud"}.get(what, "")
	if low != "": g.kit.follow(g.hazards[-1].mesh, low, lk, float(q.R), float(q.life) - 0.4)


# ---------------------------------------------------------------- it comes itself

## a charge, or a dive out of the air: along its line and past you. Your body doesn't stop it, a wall does
func _run(e, q: Dictionary, o: Dictionary, dt: float) -> void:
	var p = g.player; var fly := str(q.kind) == "dive"
	var st: float = num(q, "v") * e.sk_v * dt; var was := Vector2(e.x, e.z)
	if o.went < o.run: g.dun.move(e, e.sk_dir.x * st, e.sk_dir.y * st, e.wall_r())
	var step := Vector2(e.x, e.z).distance_to(was)
	o.went += step
	if fly:
		o.bob = lerpf(o.top, o.low, sin(o.went / o.L * PI / 2.0)) if o.went < o.L else lerpf(o.low, o.top * 0.6, smoothstep(0.0, 1.0, (o.went - o.L) / maxf(0.5, num(q, "past"))))
		e.bob = o.bob
	else:
		o.puff -= dt
		if o.puff <= 0.0: o.puff = 0.09; g.kit.play("skid", Vector3(e.x, 0.0, e.z), {"look": "stone", "k": 0.7 + e.cr * 0.6})
	if not e.sk_spent and Vector2(p.x - e.x, p.z - e.z).length() < e.near + num(q, "reach") and p.jy <= num(q, "over", 9.0) and g.dun.los(e.x, e.z, p.x, p.z): e.sk_spent = _strike_you(e, S.blow(e, q), e.el_now(), q, e.sk_dir)
	o.stuck = o.stuck + dt if st > 0.0 and step < st * 0.35 and o.went < o.run else 0.0
	if o.stuck < 0.05: return
	var hard := num(q, "wall")
	if hard <= 0.0: e.sk_act = e.sk_t - e.sk_T; e.sk_end = minf(e.sk_end, e.sk_t + num(q, "recovery", 0.8)); return
	g.kit.play("slam", Vector3(e.x + e.sk_dir.x * e.cr, 0.0, e.z + e.sk_dir.y * e.cr), {"look": "stone", "k": 0.6 + e.cr * 0.5}); g.kit.sound("body_heavy", Vector3(e.x, 0.6, e.z), -3.0)
	g.feel.stagger(e, hard); e.stag = hard   # it ran into the wall: your chance (this ends the strike)


func _dig(e, q: Dictionary, o: Dictionary, left: float, dt: float) -> void:
	var p = g.player; var down := num(q, "down"); var bulge := lock(q); var R := num(q, "R")
	var puff := func(every: float, k: float) -> void:   # the earth it throws up
		if o.puff <= 0.0: o.puff = every; g.kit.play("wall", Vector3(e.x, 0.0, e.z), {"look": "stone", "k": k, "quiet": true})
	if e.sk_t < down:   # it digs itself in
		if not o.has("dug"): o.dug = true; g.kit.sound("debris", Vector3(e.x, 0.3, e.z), -4.0)
		puff.call(0.12, 0.5); e.under = e.sk_t > down * 0.4
		return
	e.under = true; e.sk_run = true
	if left > bulge:   # along under the ground
		var to := Vector2(p.x - e.x, p.z - e.z)
		to = to.limit_length(num(q, "v") * e.sk_v * dt); g.dun.move(e, to.x, to.y, e.wall_r())
		puff.call(0.11, 0.45)
		return
	if not o.has("mark"):   # it is there: the ground swells. From here on you can walk off it
		e.sk_at = Vector2(e.x, e.z); o.mark = _mark(o, "crack", e.x, e.z, R, "stone"); g.kit.sound("crack", Vector3(e.x, 0.2, e.z), -3.0)
	AttackFx.show_k(o.mark, 1.0 - left / bulge)
	if o.puff <= 0.0: o.puff = 0.16; g.kit.play("puff", Vector3(e.x + randf_range(-R, R) * 0.5, 0.0, e.z + randf_range(-R, R) * 0.5), {"look": "stone", "k": 0.7})


## it comes up somewhere round you, behind you more often than not, where it can see you
func _blink(e, q: Dictionary, o: Dictionary, lk: String) -> void:
	var p = g.player; var far: float = e.near + num(q, "far")
	var a0: float = Vector2(sin(p.yaw), cos(p.yaw)).angle() if randf() < num(q, "behind") else randf() * TAU
	g.kit.play("puff", Vector3(e.x, 0.0, e.z), {"look": lk}); _leave_mark(o, false)
	for i in 11:
		var at := Vector2(p.x, p.z) + Vector2.from_angle(a0 + ceilf(i / 2.0) * 0.55 * (1.0 if i % 2 else -1.0)) * far
		if g.dun.collide(at.x, at.y, e.wall_r()) or not g.dun.los(p.x, p.z, at.x, at.y): continue
		e.x = at.x; e.z = at.y; e.yaw = atan2(p.x - e.x, p.z - e.z); e.yaw_v = 0.0
		break
	e.under = false; e.sink = 1.0
	g.kit.landed(g.kit.mark("void" if lk in ["void", "steel"] else mark_of(lk), e.x, e.z, e.cr + 0.5, lk))
	g.kit.play("puff", Vector3(e.x, 0.0, e.z), {"look": lk, "k": 1.2}); g.kit.sound("void_cast", Vector3(e.x, 0.8, e.z), -4.0)


## others answer it (Game.summon: never beyond a wall, never more than one caller may keep)
func _call(e, q: Dictionary, lk: String) -> void:
	var L: Array = g.summon(e, str(q.get("body", e.m.body)), int(num(q, "n")), num(q, "far"), 12)
	for i in L.size():
		var s = L[i]
		s.cd = 1.4 + i * 0.4; s.start_t = g.time + 0.9 + i * 0.25   # they need a moment before they are at you
		if num(q, "ground") <= 0.0: continue
		s.under = true; s.sink = 1.0
		live.append({"k": "rise", "src": weakref(s), "lk": lk, "t": 0.0, "T": 0.2 + i * 0.25, "up": num(q, "climb"), "n": null})


# ---------------------------------------------------------------- light and breath

## how far a sweeping beam goes, and which way (radians)
func _sweep(q: Dictionary, o: Dictionary) -> float:
	if not o.has("side"): o.side = 1.0 if randf() < 0.5 else -1.0
	return deg_to_rad(num(q, "sweep")) * o.side


## the thread of light from its eye along `way`, at the height of your chest where you stand
func _thread(e, q: Dictionary, o: Dictionary, way: Vector2, lk: String) -> void:
	var p = g.player; var a := _from(e, q); var L := _open(Vector2(a.x, a.z), way, num(q, "len"))
	if e.sk_ph == 1 or num(q, "sweep") > 0.0 or not o.has("slope"): o.slope = (Wild.gy(p.x, p.z) + Player.EYE - 0.3 - a.y) / maxf(1.0, Vector2(p.x - a.x, p.z - a.z).length())
	o.a = a; o.b = a + Vector3(way.x, o.slope, way.y) * L
	if not o.has("beam"): o.beam = g.kit.beam(o.a, o.b, lk, num(q, "wide") * 0.75); o.n.append(o.beam)
	AttackFx.aim(o.beam, o.a, o.b)


## the first breath that finds you hurts whole, what follows less; it turns after you, slowly
func _breathe(e, q: Dictionary, o: Dictionary, dt: float) -> void:
	var p = g.player; var from := _from(e, q); var to := Vector2(p.x - from.x, p.z - from.z)
	var tr := deg_to_rad(num(q, "turn")) * dt
	e.sk_dir = e.sk_dir.rotated(clampf(e.sk_dir.angle_to(to), -tr, tr))
	var R := num(q, "reach"); var open := _open(Vector2(from.x, from.z), e.sk_dir, R); var d := clampf(to.length(), 1.0, R)
	var at := Vector3(from.x + e.sk_dir.x * d, Wild.gy(p.x, p.z) + Player.EYE - 0.4, from.z + e.sk_dir.y * d)
	if q.has("scream"):   # a cry: rings of air instead of a stream
		if not o.has("cried"): o.cried = true; g.kit.scream(from, (at - from).normalized(), float(q.scream), maxf(0.45, e.sk_act), 4)
	else: g.kit.breath(e, from, (at - from).normalized(), look(e, q), num(q, "size", _size(e)), open)
	o.tk = float(o.get("tk", 0.0)) - dt
	if o.tk > 0.0 or to.length() > minf(open, R * (e.sk_t - e.sk_T) / 0.4) + 0.2 or absf(e.sk_dir.angle_to(to)) > deg_to_rad(num(q, "arc")) or not g.dun.los(e.x, e.z, p.x, p.z): return   # (it takes .4 s to reach out)
	if _strike_you(e, S.blow(e, q) * (num(q, "again") if e.sk_spent else 1.0), e.el_now(), q, e.sk_dir): e.sk_spent = true; o.tk = num(q, "every")


# ---------------------------------------------------------------- through the ground, and out of the air

## where they come, and when after the blow: s.t (it bursts), s.t0 (its mark begins to fill; below 0: it did in the wind-up)
func _lay(e, q: Dictionary, o: Dictionary, lk: String) -> Array:
	var p = g.player; var L: Array = []; var pat := str(val(q, "pat"))
	var n := int(num(q, "n")); var gap := num(q, "gap"); var stp := num(q, "step"); var fuse := num(q, "fuse") if q.has("drop") else 0.0
	var add := func(x: float, z: float, t: float) -> bool:
		if g.dun.is_wall(x, z) or not g.dun.los(e.x, e.z, x, z): return false
		L.append({"x": x, "z": z, "t": t + fuse, "t0": t if fuse > 0.0 else -1.0, "n": _mark(o, mark_of(lk), x, z, num(q, "R"), lk)}); return true
	if pat == "under": for i in n: L.append({"x": 0.0, "z": 0.0, "t": i * gap + num(q, "fuse"), "t0": i * gap, "n": null})   # (its spot is chosen then: _spikes)
	elif pat == "ring":
		var c := Vector2(p.x, p.z) if num(q, "you") > 0.0 else Vector2(e.x, e.z)
		for i in n: add.call(c.x + cos(TAU * i / n) * stp, c.y + sin(TAU * i / n) * stp, i * gap)
	else:
		for w in ([-1.0, 0.0, 1.0] if pat == "fan" else [0.0]):
			var way: Vector2 = e.sk_dir.rotated(deg_to_rad(num(q, "fan")) * w)
			for i in n: if not add.call(e.x + way.x * (e.cr + (i + 0.8) * stp), e.z + way.y * (e.cr + (i + 0.8) * stp), i * gap): break
	return L


func _spikes(x: Dictionary) -> bool:
	var q: Dictionary = x.q; var R := num(q, "R"); var p = g.player; var src = x.src.get_ref()
	for s in (x.spots as Array).duplicate():
		if x.t < s.t0: continue
		if s.n == null:   # under your feet, or where you are going; where it last saw you when it can't now
			if src != null and g.dun.los(src.x, src.z, p.x, p.z):
				x.at = Vector2(p.x, p.z) + S.pv * num(q, "lead")
				if not g.dun.los(p.x, p.z, x.at.x, x.at.y): x.at = Vector2(p.x, p.z)
			if not x.has("at"): x.spots.erase(s); continue
			s.x = x.at.x; s.z = x.at.y; s.n = g.kit.mark(mark_of(x.lk), s.x, s.z, R, x.lk)
		if q.has("drop") and not s.has("fell"): s.fell = true; g.kit.drop(str(q.drop), s.x, s.z, s.t - x.t, {"look": x.lk, "k": R, "mark": false, "slant": 1.5})
		AttackFx.show_k(s.n, 1.0 if s.t0 < 0.0 else (x.t - s.t0) / (s.t - s.t0))
		if x.t < s.t: continue
		x.spots.erase(s); g.kit.landed(s.n, not q.has("drop"))   # (what falls leaves a mark of its own)
		if not q.has("drop"):
			for i in int(num(q, "each")): g.kit.spike(str(q.get("model", {"frost": "spike_ice", "soul": "spike_bone"}.get(x.lk, "spike_stone"))), s.x + randf_range(-R, R) * 0.5, s.z + randf_range(-R, R) * 0.5, num(q, "tall") * randf_range(0.7, 1.1), x.lk)
			g.kit.play("spike", Vector3(s.x, 0.0, s.z), {"look": x.lk, "k": R * 1.2})
		if not x.hit: x.hit = _area(src, x.d, x.el, q, s.x, s.z)
	return x.spots.is_empty()


## a front straight on through the ground
func _wave(x: Dictionary, dt: float) -> bool:
	var q: Dictionary = x.q; var p = g.player; var L: float = maxf(0.01, x.a.distance_to(x.b)); var way: Vector2 = (x.b - x.a) / L
	var v := num(q, "v"); var f: float = x.t * v; var w := num(q, "wide"); var al: float = (Vector2(p.x, p.z) - x.a).dot(way)
	AttackFx.show_k(x.n, f / L)
	x.puff -= dt
	if x.puff <= 0.0 and f < L: x.puff = 0.08; g.kit.play("wall", Vector3(x.a.x + way.x * f, 0.0, x.a.y + way.y * f), {"look": x.lk, "k": w * 0.8, "quiet": true})
	if not x.hit and al <= f + 0.2 and al >= f - v * dt - 0.5 and _on_line(x.a, way, L, w * 0.5 + 0.25, num(q, "over")): x.hit = _strike_you(x.src.get_ref(), x.d, x.el, q, way)
	if f >= L: g.kit.landed(x.n)
	return f >= L


## a front that runs out all round
func _ring(x: Dictionary, dt: float) -> bool:
	if x.t < 0.0: return false
	var q: Dictionary = x.q; var p = g.player; var R := num(q, "R"); var v := num(q, "v"); var r: float = x.r0 + x.t * v
	if x.n == null: x.n = g.kit.mark(mark_of(x.lk), x.x, x.z, R, x.lk, {"fill": 0.0}); g.kit.play("slam", Vector3(x.x, 0.0, x.z), {"look": x.lk, "k": 0.8 + x.r0 * 0.4})
	AttackFx.show_k(x.n, r / R)
	x.puff -= dt
	if x.puff <= 0.0 and r < R:
		x.puff = 0.07
		for i in 3:
			var at := Vector2(x.x, x.z) + Vector2.from_angle(randf() * TAU) * r
			if g.dun.los(x.x, x.z, at.x, at.y): g.kit.play("wall", Vector3(at.x, 0.0, at.y), {"look": x.lk, "k": 0.6, "quiet": true})
	var to := Vector2(p.x - x.x, p.z - x.z); var d := to.length()
	if not x.hit and d <= minf(r, R) + 0.2 and d >= r - v * dt - 0.4 and p.jy <= num(q, "over") and g.dun.los(x.x, x.z, p.x, p.z): x.hit = _strike_you(x.src.get_ref(), x.d, x.el, q, to.normalized())
	if r >= R: g.kit.landed(x.n)
	return r >= R


# ---------------------------------------------------------------- what goes on by itself

func tick(dt: float) -> void:
	for id in own.keys():   # its monster fell, or was taken away
		var e = instance_from_id(id)
		if e == null or e.hp <= 0.0 or e.sk_ph <= 0: _drop(id)
	for i in range(live.size() - 1, -1, -1):
		var x: Dictionary = live[i]; var done := false
		var k: float = dt * g.powers.time_of(x.src.get_ref())   # (broken time: it goes at the pace of whoever let it go)
		x.t += k
		match str(x.k):
			"mark":   # where a lob will come down
				done = not is_instance_valid(x.n) or x.t > x.T + 0.6
				if is_instance_valid(x.n):
					AttackFx.show_k(x.n, x.t / x.T)
					if done and not g.kit._marks.any(func(m): return m.n == x.n): x.n.queue_free()   # (it never came: turned back, or met a wall)
			"more":   # the next of its volley
				var e = x.src.get_ref()
				done = e == null or e.hp <= 0.0 or e.cancel_n != x.cn or e.sk_ph <= 0
				if not done and x.t >= num(x.q, "gap"): x.t = 0.0; _throw(e, x.q, x.i); _cast(e, x.q); x.i += 1; done = x.i >= int(num(x.q, "n"))
			"rise":   # it climbs out of the ground, helpless until it stands
				var e = x.src.get_ref(); var up: float = (x.t - x.T) / x.up
				done = e == null or e.hp <= 0.0 or up >= 1.0
				if e != null: e.stunT = maxf(e.stunT, 0.1)
				if e != null and up >= 0.0:
					if e.under: e.under = false; g.kit.play("raise", Vector3(e.x, 0.0, e.z), {"look": x.lk, "k": _size(e)})
					e.sink = clampf(1.0 - up, 0.0, 1.0)
			"wave": done = _wave(x, k)
			"ring": done = _ring(x, k)
			"spikes": done = _spikes(x)
		if done: live.remove_at(i)


## the ground it will strike, for the debug view (foe_mind.gd): a fan or a circle {c, way, half, R}, or a strip {c, way, L, w}
func ground(e) -> Dictionary:
	var q: Dictionary = e.sk; var c := Vector2(e.x, e.z); var way: Vector2 = e.sk_dir if e.sk_ph > 1 else _nose(e)
	match str(q.kind):
		"charge", "dive": return {"c": c, "way": way, "L": num(q, "len"), "w": e.near + num(q, "reach")}
		"beam": return {"c": c, "way": way, "L": num(q, "len"), "w": num(q, "wide")}
		"wave": return {"c": c, "way": way, "L": num(q, "len"), "w": num(q, "wide") * 0.5 + 0.25}
		"shot", "lob", "spikes": return {"c": c, "way": way, "L": 8.0, "w": 0.4}
		"breath": return {"c": c, "way": way, "half": deg_to_rad(num(q, "arc")), "R": num(q, "reach")}
		"burrow", "zone": return {"c": e.sk_at if e.sk_ph > 1 else c, "way": way, "half": PI, "R": num(q, "R")}
	return {"c": c, "way": way, "half": PI, "R": num(q, "R", 0.4)}
