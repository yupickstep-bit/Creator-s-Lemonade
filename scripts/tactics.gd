extends Node
class_name Tactics
## Smart but fair monster fighting (owner, task 44; new, not from the JS original). One shared layer over every
## movement style in enemy.gd: a foe that is facing you and has had a moment to take you in may read your swing
## and step out of it, or sidestep a shot it sees coming; close fighters spread round you and only a couple press
## in at once (attack tokens); shooters hold their range; a badly hurt foe may fall back out of sight and come back;
## a foe that spots you calls the others near it. Each foe keeps its own way of moving: this layer only hands
## Enemy._move a different place to go (target_for).
## Fair by rule, not by reaction time: never on a clean strike, a riposte or a heavy blow, never from behind, never
## while it winds up an attack, never in its first moments, never bosses, masters, Titans or scripted foes, and
## every try (hit or miss) costs a cooldown. Every number is in data/tactics.json; setting 'smartFoes' turns it off.
## Nothing here is saved.

const DATA := "res://data/tactics.json"
static var _D := {}
static var _rows := {}   # body.gear -> its merged row (read-only)

var g
var on := true        # the data's switch (tests turn it off); the player's setting is 'smartFoes'
var force := -1.0     # tests: every dodge/retreat chance is this when >= 0
var _scan_t := 0.0
var _slot_t := 0.0
var _was := true
var _mid := 0.0       # where the pack is round you (angle), for moving slots off walls


static func D() -> Dictionary:
	if _D.is_empty():
		var f := FileAccess.open(DATA, FileAccess.READ)
		if f:
			var j = JSON.parse_string(f.get_as_text())
			if j is Dictionary: _D = j
		if _D.is_empty(): _D = {"on": false}
	return _D


static func num(path: String, def := 0.0) -> float:
	var v = D()
	for k in path.split("."):
		if not v is Dictionary or not v.has(k): return def
		v = v[k]
	return float(v)


func _ready() -> void:
	on = bool(D().get("on", true))


func active() -> bool:
	return on and bool(Settings.val("smartFoes"))


func reset() -> void:
	_scan_t = 0.0; _slot_t = 0.0


## its row: the body's, with its gear's (goblin.archer) on top. No row: it takes no part.
func row(e: Enemy) -> Dictionary:
	var body := str(e.m.get("body", ""))
	var key := body + "." + e.gear
	if not _rows.has(key):
		var B: Dictionary = D().get("bodies", {})
		var r: Dictionary = (B.get(body, {}) as Dictionary).duplicate()
		if e.gear != "" and B.has(key): r.merge(B[key], true)
		_rows[key] = r
	return _rows[key]


func ranged(e: Enemy) -> bool:
	return str(row(e).get("role", "")) == "ranged"


## foes this layer leaves alone entirely: bosses, masters, Titans and kit users, scripted movers, special bodies
func skip(e: Enemy) -> bool:
	if not active() or e == null or not is_instance_valid(e): return true
	if e.dormant or e.inert or e.under or e.hp <= 0.0: return true
	if e.m.get("boss", false) or e.m.has("kit"): return true
	if e.ai in (D().get("skip_ai", []) as Array): return true
	for k in (D().get("skip_meta", []) as Array):
		if e.has_meta(str(k)): return true
	if g != null and (e == g.guard or g.yorn.troops.at_war(e)): return true   # (it fights a crown's soldier, not you)
	return false


## in the middle of something it is committed to: it can't also dodge
func committed(e: Enemy) -> bool:
	return e.sk_ph > 0 or e.tell > 0.0 or e.stunT > 0.0 or e.frzT > 0.0 or e.hold_t > 0.0 or e.lungeW > 0.0 or e.chW > 0.0 \
		or e.chargeT > 0.0 or e.leapT > 0.0 or e.rollT > 0.0 or e.rollW > 0.0 or e.wind > 0.0 or e.flameT > 0.0 \
		or e.dodge_t > 0.0 or e.aq_on or (e.M is Dictionary and (e.M.get("stun", false) or e.M.get("root", false)))


## the chance of this kind of move ("melee", "shot"): its row's, a little less at low levels, capped
func chance(e: Enemy, kind: String) -> float:
	var base := float(row(e).get(kind, 0.0))
	if base <= 0.0: return 0.0   # no row, no move (tests' force included)
	if force >= 0.0: return force
	var lv: float = clampf(float(g.floor_n if g else 1) / maxf(1.0, num("lv_full", 60.0)), 0.0, 1.0)
	var c := base * lerpf(num("lv_low", 0.7), 1.0, lv)
	if e.has_meta("mods") and "swift" in (e.get_meta("mods") as Array): c += num("swift_bonus", 0.08)
	return minf(c, num(kind + "_dodge.cap", num("cap", 0.35)))   # (shot_dodge has its own, lower cap)


func _cd(e: Enemy, sect: String) -> float:
	var lv: float = clampf(float(g.floor_n if g else 1) / maxf(1.0, num("lv_full", 60.0)), 0.0, 1.0)
	return lerpf(num(sect + ".cd", 3.0), num(sect + ".cd_min", 2.0), lv)


## it faces you closely enough to have seen it coming (from = where the blow or shot comes from)
func _facing(e: Enemy, from: Vector2) -> bool:
	var fw := Vector2(sin(e.yaw), cos(e.yaw))
	var to := from - Vector2(e.x, e.z)
	if to.length_squared() < 0.0001: return true
	return absf(fw.angle_to(to)) <= deg_to_rad(num("melee_dodge.front_deg", 110.0))


func _ready_to_dodge(e: Enemy) -> bool:
	return e.aggro and e.aware_t >= num("aware_s", 0.6) and not skip(e) and not committed(e) and e.retreat_t <= 0.0


## your melee blow is about to land on e (Game._player_fire). True: it read the swing and stepped out of it.
## sure: a clean strike, a riposte or a heavy blow (snapshotted once per swing): those always land.
func evade_melee(e: Enemy, aa: float, sure := false) -> bool:
	if sure or not _ready_to_dodge(e) or e.tac_cd > 0.0: return false
	var p = g.player
	if not _facing(e, Vector2(p.x, p.z)): return false
	var c := chance(e, "melee")
	if c <= 0.0: return false
	e.tac_cd = _cd(e, "melee_dodge")   # every try costs the wait, landed or not
	if randf() >= c: return false
	# back and to the side, away from the arc
	var away: Vector2 = Vector2(e.x - p.x, e.z - p.z).normalized()
	var sw := Vector2(cos(aa), sin(aa))
	var sd := signf(sw.cross(away)); if sd == 0.0: sd = e.side
	var perp := Vector2(-away.y, away.x) * sd
	_step(e, (away * num("melee_dodge.back", 0.8) + perp * num("melee_dodge.side", 0.6)).normalized(), num("melee_dodge.step", 1.1), num("melee_dodge.speed", 6.5))
	e.cd = maxf(e.cd, num("melee_dodge.keep_cd", 0.5))
	return true


func _step(e: Enemy, dir: Vector2, step: float, speed: float) -> void:
	e.dodge_v = dir * speed
	e.dodge_t = step / maxf(0.1, speed)
	e.tilt = num("melee_dodge.lean", 0.2)
	if e.look and e.look.C.has("dodge"): e.look.play_once("dodge")
	g.pop_text(e, "DODGE", Color("#b8d8ff"))
	Sfx.play("swing", -14.0, 1.5)


## once a frame before the monsters think (Game._process)
func tick(dt: float) -> void:
	if not active():
		if _was:
			_was = false
			for e in g.enemies: _clear(e)
		return
	_was = true
	_scan_t -= dt; _slot_t -= dt
	if _scan_t <= 0.0:
		_scan_t = 1.0 / maxf(1.0, num("shot_dodge.scan_hz", 10.0))
		_shots()
	if _slot_t <= 0.0:
		_slot_t = 1.0 / maxf(1.0, num("slots.hz", 4.0))
		_slots()
		_alert()


func _clear(e: Enemy) -> void:
	if not is_instance_valid(e): return
	e.no_token = false; e.slot_a = INF; e.retreat_t = 0.0; e.cover = Vector2.INF


## your shots in flight: a foe that sees one coming at it (and isn't too close to react) may sidestep
func _shots() -> void:
	var rmin := num("shot_dodge.react_min", 0.18); var look := num("shot_dodge.look", 0.9)
	var skip_pc := int(num("shot_dodge.skip_pc", 99)); var pad := num("shot_dodge.pad", 0.15)
	for q in g.pshots:
		if q.get("homing", false) or q.has("ret") or int(q.get("pc", 1)) >= skip_pc: continue
		var v: Vector2 = Vector2(q.vel.x, q.vel.z)
		var v2 := v.length_squared()
		if v2 < 0.01: continue
		var pos: Vector2 = Vector2(q.pos.x, q.pos.z)
		for e in g.enemies:
			if e.tac_scd > 0.0 or e in q.hs or not _ready_to_dodge(e): continue
			var r: Vector2 = Vector2(e.x, e.z) - pos
			var tc := r.dot(v) / v2
			if tc <= 0.0 or tc > look: continue
			var miss := (r - v * tc).length()
			if miss > e.cr + float(q.get("r", 0.1)) + pad: continue   # it would miss anyway
			if tc < rmin: continue   # too close to react: it lands
			if not _facing(e, pos): continue
			var c := chance(e, "shot")
			if c <= 0.0: continue
			e.tac_scd = _cd(e, "shot_dodge")
			if randf() >= c: continue
			var sd: float = signf(v.cross(r)); if sd == 0.0: sd = e.side
			_step(e, Vector2(-v.y, v.x).normalized() * sd, num("shot_dodge.step", 1.0), num("shot_dodge.speed", 6.5))


## close fighters spread round you without crossing; the nearest few hold the tokens to press in
func _slots() -> void:
	var p = g.player
	var C: Array = []
	var elite := false
	var rng := num("slots.range", 10.0)
	for e in g.enemies:
		if not is_instance_valid(e) or skip(e) or not e.aggro or e.retreat_t > 0.0:
			if is_instance_valid(e): e.no_token = false; e.slot_a = INF
			continue
		var r := row(e)
		var d: float = Vector2(e.x - p.x, e.z - p.z).length()
		# (orbit/flank styles circle you their own way: they take no slot)
		if not r.get("slot", false) or str(r.get("role", "")) == "ranged" or d > rng or e.ai in (D().get("slots", {}).get("skip_ai", []) as Array):
			e.no_token = false; e.slot_a = INF; continue
		C.append(e)
		if e.has_meta("elite"): elite = true
	if C.is_empty(): return
	# where the pack is round you, and each foe's place in it
	var sx := 0.0; var sz := 0.0
	for e in C:
		var a: float = atan2(e.z - p.z, e.x - p.x); sx += cos(a); sz += sin(a)
	var mid := atan2(sz, sx)
	_mid = mid
	C.sort_custom(func(a, b): return wrapf(atan2(a.z - p.z, a.x - p.x) - mid, -PI, PI) < wrapf(atan2(b.z - p.z, b.x - p.x) - mid, -PI, PI))
	var n := C.size()
	var gap: float = TAU / n if n > 1 else 0.0
	if n > 1: gap = minf(gap, deg_to_rad(num("slots.spread_deg", 300.0)) / (n - 1))
	for i in n:
		C[i].slot_a = mid + (i - (n - 1) / 2.0) * gap
	# tokens: the nearest few; one in the middle of a blow keeps its own, one that has just struck hands it on
	var far := func(e) -> float: return Vector2(e.x - p.x, e.z - p.z).length() + (-9.0 if e.sk_ph in [1, 2] else (3.0 if e.sk_rest > 0.0 else 0.0))
	var byd := C.duplicate()
	byd.sort_custom(func(a, b): return far.call(a) < far.call(b))
	var nt := int(num("slots.tokens_elite", 1) if elite else num("slots.tokens", 2))
	for i in byd.size(): byd[i].no_token = i >= nt
	# a slot inside a wall (a corridor, a narrow room) or out of your sight turns toward the pack until it is clear;
	# none clear: no slot (it comes at you its own way, still waiting its turn to touch)
	var step := deg_to_rad(num("slots.wall_step_deg", 15.0))
	for e in C:
		var ring := num("slots.ring", 0.9) if not e.no_token else num("slots.hold_ring", 2.6)
		var a0: float = e.slot_a
		var off := wrapf(_mid - a0, -PI, PI)
		var ok := false
		var k := 0
		while true:
			var a: float = a0 + signf(off) * minf(absf(off), k * step)
			var pt: Vector2 = Vector2(p.x, p.z) + Vector2(cos(a), sin(a)) * (e.cr + ring)
			if not g.dun.collide(pt.x, pt.y, e.wall_r()) and g.dun.los(p.x, p.z, pt.x, pt.y):
				e.slot_a = a; ok = true; break
			if k * step >= absf(off): break
			k += 1
		if not ok: e.slot_a = INF


## a foe that has just spotted you calls the others near it (no chains: those it called don't call more)
func _alert() -> void:
	var R := num("pack_alert_r", 0.0)
	if R <= 0.0: return
	for e in g.enemies:
		if not is_instance_valid(e) or not e.aggro or e.tac_al: continue
		e.tac_al = true
		if skip(e): continue
		for o in g.enemies:
			if o == e or not is_instance_valid(o) or o.aggro or skip(o): continue
			if Vector2(o.x - e.x, o.z - e.z).length() < R and g.dun.los(e.x, e.z, o.x, o.z):
				o.aggro = true; o.tac_al = true


## styles that hold their own distance (Enemy._move "want", copied in data 'keepers': keep the two in step): they
## get a shifted distance instead of a point. -1: not a keeper
func _keep(e: Enemy) -> float:
	return float((D().get("keepers", {}) as Dictionary).get(e.ai, -1.0))


## where it wants to go this frame, as (distance, dir x, dir z) for Enemy._move. Unchanged (d, ux, uz) when no
## tactic applies, so every movement style keeps its own feel.
## A negative distance back: it has arrived, so it stands still this frame (Enemy.tick skips _move).
func target_for(e: Enemy, d: float, ux: float, uz: float, dt: float) -> Vector3:
	var same := Vector3(d, ux, uz)
	if skip(e): return same
	var p = g.player
	# falling back when hurt
	if e.retreat_t > 0.0 or e.cover != Vector2.INF:
		# you catching up only ends it once it really got away (it starts right next to you in a melee)
		e.tac_far = maxf(e.tac_far, d)
		var caught: bool = d < num("retreat.near", 2.0) and e.tac_far > num("retreat.near", 2.0) + num("retreat.got_away", 1.0)
		var ended: bool = e.retreat_t <= 0.0 or caught or e.tac_stuck > num("retreat.stuck_s", 0.8)
		if ended: _end_retreat(e)
		else: return _to(e, e.cover, d)
	elif not e.retreated and e.hp < e.max_hp * num("retreat.hp", 0.3): _try_retreat(e, d)
	if e.retreat_t > 0.0: return _to(e, e.cover, d)
	var r := row(e)
	if str(r.get("role", "")) == "ranged":
		var rg: Array = r.get("range", D().get("kite", {}).get("range", [4.0, 8.0]))
		var r0 := float(rg[0]); var r1 := float(rg[1])
		var kw := _keep(e)
		if kw >= 0.0:   # it keeps 'want' itself: shift what it sees so want lands in our band
			return Vector3(d - ((r0 + r1) * 0.5 - kw), ux, uz)
		if e.ai in (D().get("slots", {}).get("skip_ai", []) as Array): return same   # orbit/flank circle you their own way
		if not g.dun.los(e.x, e.z, p.x, p.z): return same   # it can't see you: it comes looking, as before
		var u := Vector2(ux, uz)
		e.kite_t -= dt
		if e.kite_t <= 0.0:
			var fs: Array = D().get("kite", {}).get("flip_s", [1.5, 3.0])
			e.kite_t = randf_range(float(fs[0]), float(fs[1])); e.kside = -e.kside
		# strafe only where there is room (a corridor: none, so it holds or backs straight off)
		var bc := num("kite.back_check", 1.0)
		var wr := e.wall_r()
		var strafe := Vector2(-uz, ux) * e.kside
		if g.dun.collide(e.x + strafe.x * bc, e.z + strafe.y * bc, wr):
			e.kside = -e.kside; strafe = -strafe
			if g.dun.collide(e.x + strafe.x * bc, e.z + strafe.y * bc, wr): strafe = Vector2.ZERO
		var v := strafe
		if d < r0:
			if not g.dun.collide(e.x - ux * bc, e.z - uz * bc, wr): v = (-u * num("kite.back_mix", 0.85) + strafe * num("kite.strafe_mix", 0.5)).normalized()
		elif d > r1: v = u
		if v == Vector2.ZERO: return Vector3(-1.0, 0.0, 0.0)   # in range, no room to strafe: it holds and shoots
		return Vector3(maxf(d, e.cr + 1.0), v.x, v.y)
	if e.slot_a != INF:
		var ring := num("slots.ring", 0.9) if not e.no_token else num("slots.hold_ring", 2.6)
		if not e.no_token and d < num("slots.near", 2.5): return same   # its turn: in it comes
		var pt: Vector2 = Vector2(p.x, p.z) + Vector2(cos(e.slot_a), sin(e.slot_a)) * (e.cr + ring)
		return _to(e, pt, d)
	return same


## steer toward a point (as a virtual target): styles that keep a distance get one that makes them go
func _to(e: Enemy, pt: Vector2, _d: float) -> Vector3:
	var to := pt - Vector2(e.x, e.z)
	var L := to.length()
	if L < num("arrive", 0.15): return Vector3(-1.0, 0.0, 0.0)   # there: it stands
	var u := to / L
	# styles that keep a distance or circle you get a far 'target', so they walk to the point, not round it
	if _keep(e) >= 0.0 or e.ai in (D().get("slots", {}).get("skip_ai", []) as Array): return Vector3(num("far_d", 10.0), u.x, u.y)
	return Vector3(L + e.near + 0.25, u.x, u.y)


func _try_retreat(e: Enemy, d: float) -> void:
	e.retreated = true   # one roll a life
	if e.minion or e.has_meta("elite") or (e.has_meta("gbreak") and not D().get("retreat", {}).get("gbreak", false)): return
	if str(e.m.get("body", "")) in (D().get("retreat", {}).get("never", []) as Array): return
	if not row(e).get("retreat", false): return
	var c := force if force >= 0.0 else num("retreat.chance", 0.6)
	if randf() >= c: return
	var p = g.player
	var best := Vector2.INF
	var R := num("retreat.search_r", 5.0)
	for i in int(num("retreat.tries", 14)):
		var a := randf() * TAU
		var rr := R * randf_range(num("retreat.search_min", 0.6), 1.0)
		var pt := Vector2(e.x + cos(a) * rr, e.z + sin(a) * rr)
		if g.dun.collide(pt.x, pt.y, e.wall_r()): continue
		if pt.distance_to(Vector2(p.x, p.z)) <= d: continue   # cover is further from you, not past you
		if not g.dun.los(e.x, e.z, pt.x, pt.y): continue      # a spot it can walk to in a line
		if g.dun.los(pt.x, pt.y, p.x, p.z): continue          # out of your sight
		best = pt; break
	if best == Vector2.INF:   # no cover (the open wild): back off out of easy reach
		var rg: Array = row(e).get("range", D().get("kite", {}).get("range", [4.0, 8.0]))
		var away: Vector2 = Vector2(e.x - p.x, e.z - p.z).normalized()
		best = Vector2(p.x, p.z) + away * (float(rg[1]) + num("retreat.open_extra", 2.0))
	e.cover = best
	e.retreat_t = num("retreat.time", 4.0)
	e.tac_stuck = 0.0; e.tac_far = d
	e.tell = 0.0; e.tell_k = ""


func _end_retreat(e: Enemy) -> void:
	e.retreat_t = 0.0; e.cover = Vector2.INF; e.tac_stuck = 0.0
	e.cd = maxf(e.cd, num("retreat.return_cd", 1.0))


# ---------------------------------------------------------------- your side: pets, wagon guards, soldiers, the companion

## the foe an ally (at x, z) should go for within rng. Smart: the one winding up a blow at you, then ones near you,
## hurt ones and shooters, less the further off. Off: the nearest, exactly as before. ok(e) is the ally's own filter.
func pick_target(x: float, z: float, rng: float, need_los: bool, ok: Callable, near = null) -> Enemy:
	var smart := active()
	var p = g.player
	var A: Dictionary = D().get("allies", {}).get("pick", {})
	var best: Enemy = null
	var bd := rng
	var bs := -INF
	for e in g.enemies:
		if not is_instance_valid(e) or e.dormant or e.hp <= 0.0 or e.has_meta("pwm") or not ok.call(e): continue   # (pwm: that fight is yours alone)
		var d := Vector2(e.x - x, e.z - z).length()
		if d >= rng: continue
		if need_los and not g.dun.los(x, z, e.x, e.z): continue
		if not smart:
			if d < bd: bd = d; best = e
			continue
		var s := -d
		if Vector2(e.x - p.x, e.z - p.z).length() < float(A.get("near_you", 4.0)): s += float(A.get("near_you_w", 3.0))
		if e.max_hp > 0.0: s += float(A.get("low_hp_w", 3.0)) * (1.0 - clampf(e.hp / e.max_hp, 0.0, 1.0))
		if ranged(e): s += float(A.get("ranged_w", 2.0))
		if e.aggro and (e.sk_ph in [1, 2] or e.tell > 0.0 or e.chW > 0.0 or e.lungeW > 0.0 or e.rollW > 0.0 or e.hold_t > 0.0): s += float(A.get("windup_w", 6.0))
		if near is Vector2 and Vector2(e.x, e.z).distance_to(near) < float(A.get("wagon_r", 5.0)): s += float(A.get("wagon_w", 3.0))
		if s > bs: bs = s; best = e
	return best


## where you are looking, flat
func _fwd() -> Vector2:
	var p = g.player
	var f := Vector2(-sin(p.yaw), -cos(p.yaw))
	if p.cam != null and p.cam.is_inside_tree():
		var a: Vector3 = p.aim_dir()
		if Vector2(a.x, a.z).length_squared() > 0.01: f = Vector2(a.x, a.z).normalized()
	return f


## true if a spot is in front of you, inside the cone your blows and shots go through (closer than r)
func in_aim(pt: Vector2, r := -1.0) -> bool:
	var p = g.player
	var A: Dictionary = D().get("allies", {})
	var rel := pt - Vector2(p.x, p.z)
	var L := rel.length()
	if r < 0.0: r = float(A.get("cone_r", 3.0))
	if L >= r or L < 0.01: return L < 0.01
	return absf(_fwd().angle_to(rel)) < deg_to_rad(float(A.get("cone_deg", 50.0)))


## true if a spot is inside a danger mark on the ground (a disc, or a beam's line)
func in_hazard(pt: Vector2, pad := -1.0) -> bool:
	if pad < 0.0: pad = float(D().get("allies", {}).get("hz_pad", 0.4))
	for h in g.hazards:
		if h.get("kind", "") == "beam":
			var c := Vector2(cos(float(h.a)), sin(float(h.a)))
			var r := pt - Vector2(float(h.x), float(h.z))
			var al := r.dot(c)
			if al > 0.0 and al < float(h.L) and absf(c.cross(r)) < float(D().get("allies", {}).get("beam_w", 0.45)) + pad: return true
		elif pt.distance_to(Vector2(float(h.x), float(h.z))) < float(h.get("R", 1.0)) + pad: return true
	return false


## an ally's spot, moved out of your aim cone and out of danger marks. beyond >= 0: only spots nearer you than that
## are in the way (an ally fighting past your target is fine there). Off: the spot as given.
func ally_spot(want: Vector2, beyond := -1.0) -> Vector2:
	if not active() or g.player == null: return want
	var p = g.player
	var A: Dictionary = D().get("allies", {})
	var P := Vector2(p.x, p.z)
	var r: float = float(A.get("cone_r", 3.0)) if beyond < 0.0 else maxf(0.0, beyond - 0.3)
	var out := want
	var pad := float(A.get("hz_pad", 0.4))
	for pass_i in 2:   # out of your aim, then out of each mark (twice: a mark can push it back in front of you)
		if in_aim(out, r):
			var fw := _fwd()
			var rel := out - P
			var L := maxf(rel.length(), 1.0)
			var sd := signf(fw.cross(rel)); if sd == 0.0: sd = 1.0
			out = P + fw.rotated(sd * deg_to_rad(float(A.get("cone_deg", 50.0)) + float(A.get("cone_pad_deg", 15.0)))) * L
		for h in g.hazards:
			var H := Vector2(float(h.x), float(h.z))
			if h.get("kind", "") == "beam":
				var c := Vector2(cos(float(h.a)), sin(float(h.a)))
				var rr := out - H
				var al := rr.dot(c); var pp := c.cross(rr)
				if al > 0.0 and al < float(h.L) and absf(pp) < float(A.get("beam_w", 0.45)) + pad:
					out = H + c * al + Vector2(-c.y, c.x) * (signf(pp) if pp != 0.0 else 1.0) * (0.5 + pad)
			else:
				var R := float(h.get("R", 1.0)) + pad + 0.05
				var dv := out - H
				if dv.length() < R:
					var u := dv.normalized() if dv.length() > 0.01 else (H - P).normalized() if H.distance_to(P) > 0.01 else -_fwd()
					out = H + u * R
	return out


## where a melee ally stands to fight tgt: on its far side from you (not between you and it); in a fight far from
## you, on the ally's own side of the foe (it doesn't walk through the foe). k: how far past it (default allies.far_side)
func far_spot(tgt: Enemy, ax: float, az: float, k := -1.0) -> Vector2:
	var p = g.player
	var A: Dictionary = D().get("allies", {})
	var T := Vector2(tgt.x, tgt.z)
	if k < 0.0: k = float(A.get("far_side", 0.9))
	var u := T - Vector2(p.x, p.z)
	if T.distance_to(Vector2(p.x, p.z)) > float(A.get("far_side_r", 10.0)): u = Vector2(ax, az) - T
	if u.length() < 0.01: u = Vector2(ax, az) - T
	if u.length() < 0.01: u = Vector2(1, 0)
	return ally_spot(T + u.normalized() * k, T.distance_to(Vector2(p.x, p.z)))


## a badly hurt ally (a: an ally's dictionary) falls back behind you once a life, then comes back. It never heals.
## Returns the spot to go to while falling back, or Vector2.INF.
func ally_back(a: Dictionary, dt: float, tgt) -> Vector2:
	if not active(): return Vector2.INF
	var R: Dictionary = D().get("allies", {}).get("retreat", {})
	if not a.has("tac_max"): a.tac_max = float(a.get("max", a.hp))
	var t: float = float(a.get("tac_rt", 0.0)) - dt
	a.tac_rt = t
	if t <= 0.0:
		if a.get("tac_fb", false) or float(a.hp) >= float(a.tac_max) * float(R.get("hp", 0.3)) or tgt == null: return Vector2.INF
		a.tac_fb = true; a.tac_rt = float(R.get("time", 4.0)); t = a.tac_rt
	var p = g.player
	var away := -_fwd()
	if tgt is Enemy and is_instance_valid(tgt):
		var u := Vector2(p.x - tgt.x, p.z - tgt.z)
		if u.length() > 0.1: away = u.normalized()
	return ally_spot(Vector2(p.x, p.z) + away * float(R.get("behind", 2.5)))
