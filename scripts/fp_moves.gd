class_name FPMoves
extends RefCounted
## Your own attacks in first person (the owner, 20 Dec 2026: "new attacking animations, super complex, for every type
## of skill move attack ... add the animations for 1st person"). Each weapon pattern and spell has a set of moves in
## data/fp_moves.json: light attacks that chain into a combo, a heavy attack and the empty left hand's punches. A move
## is keyframes of offsets from the family's stance (right grip rp/rr, left grip lp/lr, staff glow g), played through a
## time-aware Hermite curve so it flows through its keys at an even speed: wind-up, strike, follow-through, settle.
## A key's "s" scales its speed (0: the hand stops there, the coil before a strike). Melee moves (21 Dec 2026, the owner:
## grounded, heavy swings) also turn their grips by "q"/"lq", a quaternion after the stance's turn (rq/lq here, applied
## after the Euler rr/lr, through Godot's spherical cubic: no gimbal lock as a blade swings through straight ahead), and land at the set's contact (tune "hit"/"hit_heavy"), where the game deals the blow; their sets
## give their length in seconds ("len", "len_heavy"; Player.try_fire). Others keep the old 0.25 s timer, contact at 0.5.
## Live layers on top: breathing, the weapon lagging behind your look, a run's swing and sprint's lowered guard, and a
## dip when you land. A new blow blends out of wherever the last one left your hands; a finished one eases home.

const ZERO6 := [0.0, 0.0, 0.0, 0.0, 0.0, 0.0]

static var _D := {}

var g
var cur := ""          # the move playing on the right hand ("" none)
var cur_l := ""        # the left hand's move: a bare punch, or the weapon it holds striking
var l_swing := false   # the left hand's move runs on the swing timer (an off-hand weapon), not the bare punch's own
var combo := 0         # which light attack of the set comes next
var combo_l := 0       # and which of the left hand's
var t_r := 0.0         # where each hand is in its move, 0..1 (third person reads these)
var t_l := 0.0
var since := 99.0      # seconds since the last light attack ended
var last_sw := 0.0
var last_lsw := 0.0
var from := {}         # the pose offset a new move blends out of
var held := {}         # the last pose offset, eased home after a move ends
var rec := 0.0         # 1 → 0 while easing home
var from_l := {}
var held_l := {}
var rec_l := 0.0
var lag := Vector2.ZERO   # look sway
var last_yaw := 0.0
var last_pitch := 0.0
var land := 0.0           # landing dip, 1 → 0
var was_air := false
var run := 0.0            # 0 standing … 1 running, eased
var last_bob := 0.0
var sw_len := 0.25        # how long the right hand's blow lasts (seconds; the swing timer's start, Player.try_fire)
var live := {}            # this frame's live layers (the blade streak adds them to its poses)


static func D() -> Dictionary:
	if _D.is_empty():
		var f := FileAccess.open("res://data/fp_moves.json", FileAccess.READ)
		var j = JSON.parse_string(f.get_as_text()) if f else null
		_D = j if j is Dictionary else {"stance": {}, "sets": {}, "moves": {}}
	return _D


static func num(k: String, def: float) -> float: return float(D().get("tune", {}).get(k, def))


static func v3(a, def := Vector3.ZERO) -> Vector3:
	return Vector3(float(a[0]), float(a[1]), float(a[2])) if a is Array and a.size() >= 3 else def


## the moves for an attack pattern (its own set, else its view-model family's)
static func set_for(pat: String, fam: String) -> Dictionary:
	var S: Dictionary = D().get("sets", {})
	return S.get(pat, S.get(fam, S.get("sword", {})))


## a melee blow's timing for weapon w: Vector2(length in seconds, contact 0..1); x = 0: not a held blow (it lands at
## once, the old 0.25 s swing). Never longer than the weapon's cooldown cd, so blows per second stay the same.
static func timing(w: Dictionary, heavy: bool, cd: float) -> Vector2:
	var pat := str(w.get("pat", ""))
	if not Final.REACH.has(pat): return Vector2.ZERO
	if pat == "fist" or w.get("fist", false): return Vector2(minf(0.25, cd), num("hit_heavy" if heavy else "hit", 0.4))   # a bare fist: the swing timer's own 0.25 s
	var S := set_for(pat, "sword")
	var L := float(S.get("len_heavy" if heavy else "len", 0.0))
	if L <= 0.0: return Vector2.ZERO
	return Vector2(clampf(minf(L, cd), 0.12, L), num("hit_heavy" if heavy else "hit", 0.4))


## a key's quaternion [x, y, z, w] (none: no turn)
static func quat(a) -> Quaternion:
	return Quaternion(float(a[0]), float(a[1]), float(a[2]), float(a[3])).normalized() if a is Array and a.size() >= 4 else Quaternion.IDENTITY


## a grip's turn: the stance's Euler turn plus the move's Euler offset, then the move's quaternion
static func grip_basis(rr: Vector3, rq: Quaternion) -> Basis:
	return Basis.from_euler(rr) * Basis(rq)


## the family's stance: where the grips rest when nothing is happening. `left` names what the left hand holds
## ("shield", "blade": the stance's "shield" / "blade" entries, lp and lr only) or that it is on the weapon's shaft
## ("on": the stance "<family>_on", rp and rr only), when that asks for its own guard
static func stance(fam: String, left := "") -> Dictionary:
	var S: Dictionary = D().get("stance", {})
	var s: Dictionary = S.get(fam, S.get("sword", {}))
	var o := {"rp": v3(s.get("rp"), Vector3(0.34, -0.33, -0.6)), "rr": v3(s.get("rr"), Vector3(-0.3, 0.2, -0.2)),
		"lp": v3(s.get("lp"), Vector3(-0.34, -0.37, -0.6)), "lr": v3(s.get("lr"), Vector3(-0.2, -0.1, 0.15))}
	if left == "on":   # both hands on a shaft: the family's two-handed guard, nearer the middle (stance "<family>_on")
		var t: Dictionary = S.get(fam + "_on", {})
		o.rp = v3(t.get("rp"), o.rp); o.rr = v3(t.get("rr"), o.rr)
	elif left != "" and S.has(left):
		o.lp = v3(S[left].get("lp"), o.lp); o.lr = v3(S[left].get("lr"), o.lr)
	return o


## a move's pose offset at t (0..1): {rp, rr, lp, lr, g}
static func sample(id: String, t: float) -> Dictionary:
	var M: Dictionary = D().get("moves", {}).get(id, {})
	var K: Array = M.get("k", [])
	if K.is_empty(): return zero()
	t = clampf(t, 0.0, 1.0)
	var i := 0
	while i < K.size() - 1 and float(K[i + 1].t) <= t: i += 1
	if i >= K.size() - 1: return _key(K[K.size() - 1])
	var k1: Dictionary = K[i]; var k2: Dictionary = K[i + 1]
	var t1 := float(k1.t); var t2 := float(k2.t)
	var span := maxf(0.0001, t2 - t1)
	var u := (t - t1) / span
	var P1 := _key(k1); var P2 := _key(k2)
	var out := {}
	for c in ["rp", "rr", "lp", "lr"]:
		out[c] = _herm(P1[c], P2[c], _slope(K, i, c) * span, _slope(K, i + 1, c) * span, u)
	var i0 := maxi(0, i - 1); var i3 := mini(K.size() - 1, i + 2)
	for c in ["rq", "lq"]:
		var qa: Quaternion = P1[c]
		out[c] = qa.spherical_cubic_interpolate_in_time(P2[c], _key(K[i0])[c], _key(K[i3])[c], u, span, float(K[i0].t) - t1, float(K[i3].t) - t1)
	out.g = lerpf(float(P1.g), float(P2.g), u * u * (3.0 - 2.0 * u))
	return out


## the body channel at t (third person, scripts/tp_moves.gd): [hips_yaw, chest_yaw, lean, side, crouch, step], through
## the same Hermite curve as the hands. First person never reads it.
static func sample_body(id: String, t: float) -> PackedFloat32Array:
	var M: Dictionary = D().get("moves", {}).get(id, {})
	var K: Array = M.get("k", [])
	var out := PackedFloat32Array([0, 0, 0, 0, 0, 0])
	if K.is_empty(): return out
	t = clampf(t, 0.0, 1.0)
	var i := 0
	while i < K.size() - 1 and float(K[i + 1].t) <= t: i += 1
	if i >= K.size() - 1: return _bkey(K[K.size() - 1])
	var t1 := float(K[i].t); var span := maxf(0.0001, float(K[i + 1].t) - t1)
	var u := (t - t1) / span
	var a := _bkey(K[i]); var b := _bkey(K[i + 1])
	for c in 6:
		var m1 := _bslope(K, i, c) * span; var m2 := _bslope(K, i + 1, c) * span
		var u2 := u * u; var u3 := u2 * u
		out[c] = (2.0 * u3 - 3.0 * u2 + 1.0) * a[c] + (u3 - 2.0 * u2 + u) * m1 + (-2.0 * u3 + 3.0 * u2) * b[c] + (u3 - u2) * m2
	return out


static func _bkey(k: Dictionary) -> PackedFloat32Array:
	var b: Array = k.get("b", ZERO6)
	var o := PackedFloat32Array()
	for c in 6: o.append(float(b[c]) if c < b.size() else 0.0)
	return o


static func _bslope(K: Array, i: int, c: int) -> float:
	if i <= 0 or i >= K.size() - 1: return 0.0
	var dt := float(K[i + 1].t) - float(K[i - 1].t)
	if dt <= 0.0001: return 0.0
	return (_bkey(K[i + 1])[c] - _bkey(K[i - 1])[c]) / dt * float(K[i].get("s", 1.0))


## the rate of change at key i, measured in real time across its neighbours, so speed carries smoothly through the
## key however unevenly the keys are spaced; the first and last keys are at rest
static func _slope(K: Array, i: int, c: String) -> Vector3:
	if i <= 0 or i >= K.size() - 1: return Vector3.ZERO
	var dt := float(K[i + 1].t) - float(K[i - 1].t)
	if dt <= 0.0001: return Vector3.ZERO
	return ((_key(K[i + 1])[c] as Vector3) - (_key(K[i - 1])[c] as Vector3)) / dt * float(K[i].get("s", 1.0))


## cubic Hermite: from p1 to p2 leaving at m1 and arriving at m2
static func _herm(p1: Vector3, p2: Vector3, m1: Vector3, m2: Vector3, u: float) -> Vector3:
	var u2 := u * u; var u3 := u2 * u
	return (2.0 * u3 - 3.0 * u2 + 1.0) * p1 + (u3 - 2.0 * u2 + u) * m1 + (-2.0 * u3 + 3.0 * u2) * p2 + (u3 - u2) * m2


static func zero() -> Dictionary:
	return {"rp": Vector3.ZERO, "rr": Vector3.ZERO, "lp": Vector3.ZERO, "lr": Vector3.ZERO, "rq": Quaternion.IDENTITY, "lq": Quaternion.IDENTITY, "g": 0.0}


static func _key(k: Dictionary) -> Dictionary:
	var r: Array = k.get("r", ZERO6); var l: Array = k.get("l", ZERO6)
	return {"rp": Vector3(r[0], r[1], r[2]), "rr": Vector3(r[3], r[4], r[5]),
		"lp": Vector3(l[0], l[1], l[2]), "lr": Vector3(l[3], l[4], l[5]), "rq": quat(k.get("q")), "lq": quat(k.get("lq")),
		"g": float(k.get("g", 0.0))}


const CH := ["rp", "rr", "lp", "lr"]


static func _mix(a: Dictionary, b: Dictionary, w: float) -> Dictionary:
	var o := {}
	for c in CH: o[c] = (a.get(c, Vector3.ZERO) as Vector3).lerp(b.get(c, Vector3.ZERO), w)
	for c in ["rq", "lq"]: o[c] = (a.get(c, Quaternion.IDENTITY) as Quaternion).slerp(b.get(c, Quaternion.IDENTITY), w)
	o.g = lerpf(float(a.g), float(b.g), w)
	return o


static func _add(a: Dictionary, b: Dictionary, w := 1.0) -> Dictionary:
	var o := {}
	for c in CH: o[c] = (a.get(c, Vector3.ZERO) as Vector3) + (b.get(c, Vector3.ZERO) as Vector3) * w
	for c in ["rq", "lq"]: o[c] = (a.get(c, Quaternion.IDENTITY) as Quaternion) * Quaternion.IDENTITY.slerp(b.get(c, Quaternion.IDENTITY), w)
	o.g = float(a.g) + float(b.g) * w
	return o


## the moves' pose offset for this frame: picks a move when a blow starts, plays it, eases home after
func tick(dt: float, pat: String, fam: String) -> Dictionary:
	var p = g.player
	var S := set_for(pat, fam)
	if p.swing > last_sw + 0.04: sw_len = maxf(0.05, p.swing)   # a blow starts: its length is where the timer starts
	var sw: float = minf(1.0, p.swing / sw_len)
	var lsw: float = minf(1.0, p.lswing / 0.25)
	# a blow starts: the swing timer jumps up. The weapon in your left hand (the right button with two weapons,
	# Player.swing_off) swings the LEFT hand; it used to swing the right one
	if p.swing > last_sw + 0.04:
		var off_hand: bool = bool(p.get("swing_off"))
		p.set("swing_off", false)   # read once: the wands and relics that set the swing timer themselves are right-hand blows
		if off_hand:
			var LW: Array = S.get("left", D().get("sets", {}).get("sword", {}).get("left", []))
			from_l = _now_l if cur_l != "" else (held_l if rec_l > 0.0 else zero())
			cur_l = str(LW[combo_l % LW.size()]) if not LW.is_empty() else ""
			combo_l += 1; l_swing = true; rec_l = 0.0
			if cur != "": held = _now_r; rec = 1.0; cur = ""; since = 0.0   # the right hand's blow is cut short: it eases home
		else:
			from = held if rec > 0.0 or cur != "" else zero()
			if cur != "": from = _now_r
			if p.hvy_t > 0.3 and S.has("heavy"): cur = str(S.heavy)
			else:
				var L: Array = S.get("light", [])
				if since > num("combo_gap", 0.55): combo = 0
				cur = str(L[combo % L.size()]) if not L.is_empty() else ""
				combo += 1
			rec = 0.0
			if cur_l != "" and l_swing: held_l = _now_l; rec_l = 1.0; cur_l = ""
	last_sw = p.swing
	if p.lswing > last_lsw + 0.04:   # the empty left hand punches (always a fist's punch, whatever the right hand holds)
		var LL: Array = D().get("sets", {}).get("fist", {}).get("left", [])
		from_l = _now_l if cur_l != "" else (held_l if rec_l > 0.0 else zero())
		cur_l = str(LL[int(Time.get_ticks_msec() / 997) % LL.size()]) if not LL.is_empty() else ""
		rec_l = 0.0; l_swing = false
	last_lsw = p.lswing
	var o := zero()
	if cur != "":
		var t := 1.0 - sw
		t_r = t
		o = sample(cur, t)
		var bl := 1.0 - smoothstep(0.0, num("blend_in", 0.3), t)
		if bl > 0.0 and not from.is_empty(): o = _mix(o, from, bl)
		_now_r = o
		if sw <= 0.0:
			held = o; rec = 1.0; cur = ""; since = 0.0
	elif rec > 0.0:
		rec = maxf(0.0, rec - dt / num("settle", 0.22))
		o = _mix(zero(), held, smoothstep(0.0, 1.0, rec))
	since += dt
	if cur_l != "":
		var tl := 1.0 - (sw if l_swing else lsw)
		t_l = tl
		var ol := sample(cur_l, tl)
		var bll := 1.0 - smoothstep(0.0, num("blend_in", 0.3), tl)
		if bll > 0.0 and not from_l.is_empty(): ol = _mix(ol, from_l, bll)
		_now_l = ol
		o.lp += ol.lp; o.lr += ol.lr; o.lq = ol.lq
		if tl >= 1.0: held_l = ol; rec_l = 1.0; cur_l = ""
	elif rec_l > 0.0:
		rec_l = maxf(0.0, rec_l - dt / num("settle", 0.22))
		var hl := _mix(zero(), held_l, smoothstep(0.0, 1.0, rec_l))
		o.lp += hl.lp; o.lr += hl.lr; o.lq = hl.lq
	live = _live(dt)
	return _add(o, live)


var _now_r := {}
var _now_l := {}


## which way the blow now playing sweeps across the screen at contact: -1 right to left, 1 left to right, 0 down or ahead
func dir_now() -> float:
	var id := cur_l if (cur_l != "" and l_swing) else cur
	return float(D().get("moves", {}).get(id, {}).get("dir", 0.0))


## the right hand's move offset at t (0..1) as tick plays it (blended out of the last blow), without the live layers;
## the blade streak samples between frames with it
func right_at(t: float) -> Dictionary:
	if cur == "": return zero()
	var o := sample(cur, t)
	var bl := 1.0 - smoothstep(0.0, num("blend_in", 0.3), t)
	if bl > 0.0 and not from.is_empty(): o = _mix(o, from, bl)
	return o


## the same for the left hand's move
func left_at(t: float) -> Dictionary:
	if cur_l == "": return zero()
	var o := sample(cur_l, t)
	var bl := 1.0 - smoothstep(0.0, num("blend_in", 0.3), t)
	if bl > 0.0 and not from_l.is_empty(): o = _mix(o, from_l, bl)
	return o


## the live layers: breathing, look sway, running, landing
func _live(dt: float) -> Dictionary:
	var p = g.player
	var o := zero()
	var T: float = g.time
	var br := sin(T * 1.7) * num("breath", 0.004)
	o.rp.y += br; o.lp.y += br * 0.8; o.rr.x += br * 0.6
	# the weapon trails your look a little, then catches up
	var dy: float = wrapf(p.yaw - last_yaw, -PI, PI); var dp: float = p.pitch - last_pitch
	last_yaw = p.yaw; last_pitch = p.pitch
	var tgt := Vector2(clampf(dy * num("sway", 0.9), -0.08, 0.08), clampf(dp * num("sway", 0.9), -0.06, 0.06))
	lag = lag.lerp(tgt, 1.0 - exp(-dt * 10.0))
	o.rp.x += lag.x * 0.6; o.lp.x += lag.x * 0.6; o.rp.y -= lag.y * 0.5; o.lp.y -= lag.y * 0.5
	o.rr.y += lag.x * 1.5; o.lr.y += lag.x * 1.5; o.rr.z += lag.x * 0.8
	# running: the guard drops and the arms pump; sprinting carries the weapon low and back
	var moving: bool = float(p.bobt) != last_bob   # the head bob only runs while you walk
	last_bob = float(p.bobt)
	var spd := 1.0 if bool(p.get("sprint")) else (0.5 if moving else 0.0)
	run = lerpf(run, spd, 1.0 - exp(-dt * 6.0))
	var ph: float = float(p.get("bobt")) * 0.5
	o.rp.y += sin(ph * 2.0) * 0.012 * run; o.lp.y -= sin(ph * 2.0) * 0.012 * run
	o.rp.z += sin(ph) * 0.02 * run; o.lp.z -= sin(ph) * 0.02 * run
	var sp := maxf(0.0, run - 0.5) * 2.0
	o.rp += Vector3(0.04, -0.08, 0.1) * sp; o.rr += Vector3(0.5, 0.25, -0.3) * sp
	o.lp += Vector3(-0.03, -0.06, 0.08) * sp; o.lr += Vector3(0.3, -0.2, 0.2) * sp
	# landing: a dip that springs back
	var air: bool = absf(float(p.get("vy"))) > 2.0
	if was_air and not air: land = 1.0
	was_air = air
	land = maxf(0.0, land - dt * 4.0)
	var dip := sin(land * PI) * 0.05
	o.rp.y -= dip; o.lp.y -= dip; o.rr.x += dip * 2.0
	return o
