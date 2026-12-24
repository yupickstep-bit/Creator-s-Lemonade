class_name FolkMotion
extends RefCounted
## How a lively townsperson moves (numbers in data/folk_anims.json): what Folk._animate does for anyone with someone
## to watch, who isn't a statue or your own body.
## - walking: ground speed smoothed (vs), walks the moment it moves and stops after stop_t, run/walk with hysteresis,
##   walk and run clips played as fast as the feet really go (vs / clip's walk_v x size), the rate eased
## - its role (walker, noble, elder, guard, soldier, child) picks standing loops, one-shot variations every few
##   seconds, greetings when you come close, its walk, and talking loops and gestures
## - activity "work" plays its trade's loop (by job, else by work spot) with the tool in hand; "chat" talks or listens
## - the body eases round to where the node faces (a spring with a top speed); standing, a big turn takes a step
## - blends per kind of change; a new loop starts at a random point; a crowd plays at slightly different rates
## - the look-at, breathing and blinking layers (FolkLayers) sit on the skeleton
## Nothing here is saved.

const TOOLS := "res://assets/models/people/tools/"
static var _D := {}
static var _N := {}         # path -> parsed number (or false when missing), so num() doesn't walk the data every call
static var _A := {}         # path -> Array

var f: Folk
var rng := RandomNumberGenerator.new()
var role := "walker"
var vs := 0.0
var walk_t := 0.0
var running := false
var can_run := true       # false: he keeps to his walk_clip, whatever pushes him (a band on the march)
var spread := 1.0
var yaw := INF              # the body's own world yaw, eased toward the node's
var base := ""              # the standing loop now
var base_t := 0.0           # until a new standing loop is picked
var once := ""              # a one-shot (or a loop held for a while) over the standing loop
var once_t := 0.0
var gap := 3.0              # until the next variation
var walk_clip := "walk"
var work_clip := ""
var talk_clip := ""
var listen := false
var greet_cd := 0.0
var cur := ""               # what's playing
var layers: Node = null
var _layers_tried := false
var _props := {}            # name -> Node3D in a hand (null: no model for it)
var _att := {}              # "R"/"L" -> BoneAttachment3D
var _prop_on := ["", ""]


static func data() -> Dictionary:
	if _D.is_empty():
		var fl := FileAccess.open("res://data/folk_anims.json", FileAccess.READ)
		var d = JSON.parse_string(fl.get_as_text()) if fl != null else null
		_D = d if d is Dictionary else {"on": false}
	return _D


static func on() -> bool:
	return bool(data().get("on", true))


static func _at(path: String):
	var d = data()
	for k in path.split("."):
		if not (d is Dictionary) or not d.has(k): return null
		d = d[k]
	return d


## a number from the data (parsed once per path)
static func num(path: String, def: float) -> float:
	var v = _N.get(path)
	if v == null:
		var d = _at(path)
		v = float(d) if (d is float or d is int) else false
		_N[path] = v
	return v if v is float else def


static func arr(path: String) -> Array:
	var v = _A.get(path)
	if v == null:
		var d = _at(path)
		v = d if d is Array else []
		_A[path] = v
	return v


## a random pick in the data's range [lo, hi]
func rnd(path: String, lo: float, hi: float) -> float:
	var R := arr(path)
	if R.size() > 1: return rng.randf_range(float(R[0]), float(R[1]))
	return rng.randf_range(lo, hi)


## whole words of a job text ("the town crier" -> " the town crier "), for matching keys as words
static func words(t: String) -> String:
	var o := ""
	for ch in t.to_lower():
		o += ch if (ch >= "a" and ch <= "z") else " "
	return " " + o + " "


## the longest key found in the job: as a whole word of the job id or the caller's text, else (compound look ids
## like "weaponsmith" or "fishmonger_m") inside the id itself
func _match(keys: Array) -> String:
	var w := words(f.job_id + " " + f.work_hint)
	var id := f.job_id.to_lower()
	var best := ""; var part := ""
	for k0 in keys:
		var k := str(k0)
		if k.begins_with("_"): continue
		if w.contains(words(k)):
			if k.length() > best.length(): best = k
		elif id.contains(k) and k.length() > part.length(): part = k
	return best if best != "" else part


func _init(folk: Folk) -> void:
	f = folk
	rng.seed = hash(str(f.job_id) + str(f.get_instance_id()))
	spread = 1.0 + rng.randf_range(-1.0, 1.0) * num("motion.spread", 0.07)
	role = pick_role()
	var W := arr("roles.%s.walk" % role)
	if not W.is_empty(): walk_clip = str(W[rng.randi() % W.size()])
	if not f.anim.has_animation(walk_clip): walk_clip = "walk"
	gap = rnd("idle.first_gap", 1.0, 6.0)


## walker, noble, elder, guard, soldier or child: from its size, job and the old outfit kind
func pick_role() -> String:
	if f.young: return "child"
	if f.elder or _match(arr("elder_jobs")) != "": return "elder"
	var K: Dictionary = data().get("kinds", {})
	return str(K.get(f.kind, "walker"))


## the work loop for this person's trade
func pick_work() -> String:
	var W: Dictionary = data().get("work", {})
	var m := _match(W.keys().filter(func(k): return not (str(k) in ["spots", "any"])))
	var e = W[m] if m != "" else ""   # one loop, or a list to take one from
	var best := str(e[rng.randi() % e.size()]) if e is Array else str(e)
	if best == "":
		e = W.get("spots", {}).get(f.work_at, "")
		best = str(e[rng.randi() % e.size()]) if e is Array else str(e)
	if best == "":   # no trade found: guards, nobles and soldiers just stand; anyone else keeps busy
		if role in ["guard", "noble", "soldier"]: return "none"
		best = str(W.get("any", "work_tend"))
	return "folk/" + best


func _has(c: String) -> bool:
	return c != "" and f.anim.has_animation(c)


## a playable clip from the list, not the one playing now when there's another choice
func _pick(list: Array) -> String:
	var L := list.filter(func(c): return _has(str(c).get_slice(":", 0)))
	if L.size() > 1: L = L.filter(func(c): return str(c).get_slice(":", 0) != cur)
	return str(L[rng.randi() % L.size()]) if not L.is_empty() else ""


## the clip's length, or the seconds a held loop plays ("folk/kid_hop:3")
func _len(c: String) -> float:
	var n := c.get_slice(":", 0)
	if c.contains(":"): return float(c.get_slice(":", 1))
	return f.anim.get_animation(n).length if _has(n) else 1.0


func play(c: String, blend: float, from_start := false) -> void:
	if c == cur or not _has(c): return
	f.anim.play(c, blend)
	var a := f.anim.get_animation(c)
	# a new loop starts at a random point; a one-shot from its start (no seek: the blend keeps going)
	if a.loop_mode != Animation.LOOP_NONE and not from_start: f.anim.seek(rng.randf() * a.length, false)
	elif f.anim.current_animation_position > 0.01: f.anim.seek(0.0, false)
	cur = c; f._clip = c
	_dress(c)


## start a one-shot (or hold a loop for its time) over the standing loop
func play_once(c: String) -> void:
	var n := c.get_slice(":", 0)
	if not _has(n): return
	once = n; once_t = _len(c) - (num("blend.once_out", 0.4) if not c.contains(":") else 0.0)
	if n == cur:   # the same one-shot again: back to its start (else it would hold its last pose)
		f.anim.seek(0.0, false); _dress(n); return
	play(n, num("blend.once_in", 0.3), true)


## every frame (Folk._animate): sp is how fast the node moved this frame, near how far you are
func tick(dt: float, sp: float, near: float) -> void:
	var A := f.anim
	if not _layers_tried: _add_layers()
	var M: Dictionary = data().get("motion", {})
	if sp > float(M.get("teleport_v", 12.0)):   # moved somewhere in one jump: not walking, face as it lands
		sp = 0.0; yaw = INF
	vs = lerpf(vs, sp, 1.0 - exp(-dt * float(M.get("vs_k", 7.0))))
	if sp > 0.05: walk_t = float(M.get("stop_t", 0.25))
	elif vs < float(M.get("stop_v", 0.2)): walk_t -= dt
	f.walk = clampf(vs / 2.0, 0.0, 1.0) if walk_t > 0.0 else minf(f.walk, clampf(vs / 2.0, 0.0, 1.0))
	if f.fight_t > 0.0: f.fight_t -= dt
	_turn(dt)
	if once == "": gap -= dt   # the next variation counts from when the last one ends
	base_t -= dt
	if near > 3.5: greet_cd -= dt   # one greeting when you come up, another only after you've been away a while
	if f.activity_t > 0.0:
		f.activity_t -= dt
		if f.activity_t <= 0.0: f.activity = ""
	var ks := maxf(0.3, f.scale.y); var legs := ks * float(f.model.get_meta("child_k", 1.0))   # a child's legs are shorter for their size
	var spd := spread
	var want := ""; var blend := num("blend.loop", 0.4)
	if f.atk_t > 0.0:
		want = f._clip_for_attack(); blend = num("blend.attack_in", 0.08); once = ""
	elif f.sit:
		want = "rider_gallop" if vs > 2.2 and can_run else "rider_idle"   # (a horse that walks doesn't bounce him)
	elif f.rest.begins_with("sit"):
		once = ""; want = _seated(near); blend = num("blend.sit", 0.5)
	elif walk_t > 0.0:
		once = ""
		var rc := str(M.get("run_clip", "run"))
		if not _has(rc): rc = "run"
		var wc := walk_clip
		var K0: Array = M.get("speed_k", [0.6, 1.8])
		if can_run and not running and vs / (walk_v(wc) * legs) > float(K0[1]) * 0.95 and walk_v(wc) < walk_v("folk/walk_plain") and _has("folk/walk_plain"): wc = "folk/walk_plain"   # too slow a walk for this pace
		var wv := walk_v(wc); var rv := walk_v(rc)
		var hy := float(M.get("run_hyst", 0.15))
		var mid := (wv + rv) * 0.5 * ks
		running = can_run and vs > mid * ((1.0 - hy) if running else (1.0 + hy))
		want = rc if running else wc
		var cv := (rv if running else wv) * legs
		var K: Array = M.get("speed_k", [0.6, 1.8])
		spd = clampf(vs / cv, float(K[0]), float(M.get("run_k", K[1])) if running else float(K[1]))
		blend = num("blend.run", 0.25) if cur in [rc, walk_clip, "folk/walk_plain"] else num("blend.walk_in", 0.22)
	else:
		if cur == walk_clip or cur.contains("run") or cur.contains("walk"): blend = num("blend.walk_out", 0.35)
		want = _standing(dt, near)
		if want == work_clip and work_clip != "": blend = num("blend.work", 0.5)
		if want == once and once != "":
			blend = num("blend.once_in", 0.3)
	if want != "" and want != cur:
		if once != "" and want != once and cur == once: blend = maxf(blend, num("blend.once_out", 0.4))
		play(want, blend, want == once)
	A.speed_scale = lerpf(A.speed_scale, spd, 1.0 - exp(-dt * float(M.get("speed_ease", 6.0))))
	# seated: the clips put the seat 0.35 m up in a body of size 1, the furniture's is Folk.SEAT over the floor
	f.model.position.y = -0.36 * f.model.scale.y if f.sit else Folk.SEAT / ks - 0.35 * f.model.scale.y if f.rest.begins_with("sit") else 0.0


## ground metres per second a walk or run clip covers at speed 1 and size 1: folk_anims.json motion.walk_v (measured
## by --folkanimtest), else the clip's own estimate (folk_clips.json walk_v)
static func walk_v(c: String) -> float:
	var V: Dictionary = data().get("motion", {}).get("walk_v", {})
	if V.has(c): return float(V[c])
	return float(FolkClips.data().get("walk_v", {}).get(c.trim_prefix("folk/"), 1.26))


## at a table: eating between pauses; hands in the lap when that is all they do, or while you stand by
func _seated(near: float) -> String:
	if base_t <= 0.0 or not base.begins_with("folk/sit_"):
		base = "folk/sit_eat" if f.rest == "sit_eat" and base != "folk/sit_eat" else "folk/sit_chair"
		base_t = rnd("idle.eat_t" if base == "folk/sit_eat" else "idle.sit_t", 6.0, 20.0)
	return "folk/sit_chair" if near < num("idle.talk_r", 2.2) else base


## standing: a greeting, a one-shot, talking, working or a standing loop
func _standing(dt: float, near: float) -> String:
	var I: Dictionary = data().get("idle", {})
	if f.fight_t > 0.0:   # in a fight (an ally between swings): no greetings, chat, fidgets or turn steps
		once = ""; talk_clip = ""; greet_cd = maxf(greet_cd, float(I.get("greet_cd", 8.0)))
		var fc := f.stance if f.stance != "" else str(I.get("fight_loop", "idle"))
		return fc if _has(fc) else "idle"
	if once != "":
		once_t -= dt * f.anim.speed_scale
		if once_t > 0.0: return once
		once = ""
	# you came close: a greeting (not while working hard, not again for a while)
	if f.player_ref != null and near < float(I.get("greet_r", 2.6)) and greet_cd <= 0.0:
		greet_cd = float(I.get("greet_cd", 8.0))
		var G := arr("roles.%s.greet" % role) if f.activity != "work" else ["folk/greet_nod"]   # busy: a nod
		if f.female and rng.randf() < float(I.get("greet_f_chance", 0.35)): G = G + arr("roles.%s.greet_f" % role)
		var c := _pick(G)
		if c != "":
			f.say("greet"); play_once(c); f.wave_t = once_t; return once
	var talking: bool = (f.look and near < float(I.get("talk_r", 2.2))) or f.activity == "chat"
	if talking:
		if gap <= 0.0:
			var R: Array = I.get("chat_gap", [2.5, 6.0]); gap = rng.randf_range(float(R[0]), float(R[1]))
			if rng.randf() < float(I.get("gesture_chance", 0.45)) and not (f.activity == "chat" and f.listening):
				var c := _pick(arr("roles.talk.gesture"))
				if c != "": play_once(c); return once
			talk_clip = ""
		if talk_clip == "" or not _has(talk_clip):
			talk_clip = _pick(arr("roles.talk.listen" if (f.activity == "chat" and f.listening) else "roles.talk.loops"))
		return talk_clip if talk_clip != "" else "talk"
	talk_clip = ""
	if work_clip == "" and f.activity == "work": work_clip = pick_work()
	if f.activity == "work" and work_clip != "none" and role != "guard":
		if not _has(work_clip): work_clip = "folk/work_tend"
		if gap <= 0.0:
			var R: Array = I.get("work_gap", [10.0, 22.0]); gap = rng.randf_range(float(R[0]), float(R[1]))
			if rng.randf() < float(I.get("work_once_chance", 0.3)):
				var c := _pick(arr("roles.work.once"))
				if c != "": play_once(c); return once
		return work_clip
	if base == "" or base_t <= 0.0 or not _has(base):
		var R: Array = I.get("loop_t", [14.0, 30.0]); base_t = rng.randf_range(float(R[0]), float(R[1]))
		base = _pick(arr("roles.%s.loops" % role))
		if base == "": base = "idle"
	if gap <= 0.0:
		var R: Array = I.get("gap", [4.0, 11.0]); gap = rng.randf_range(float(R[0]), float(R[1]))
		var c := _pick(arr("roles.%s.once" % role))
		if c != "": play_once(c); return once
	return base


## the body eases round to where the node faces: a spring, never faster than turn.max; a big turn standing takes a step
func _turn(dt: float) -> void:
	var want := f.global_rotation.y
	if yaw == INF: yaw = want
	var d := wrapf(want - yaw, -PI, PI)
	var fight := f.fight_t > 0.0
	if absf(d) > num("turn.step", 1.0) and walk_t <= 0.0 and once == "" and f.atk_t <= 0.0 and not f.sit and not f.rest.begins_with("sit") and not fight:
		play_once("folk/turn_l" if d > 0.0 else "folk/turn_r")
	var k := num("turn.fight_k" if fight else "turn.k", 7.0); var mx := num("turn.fight_max" if fight else "turn.max", 4.2)
	var step := clampf(d * (1.0 - exp(-dt * k)), -mx * dt, mx * dt)
	yaw = wrapf(yaw + step, -PI, PI)
	f.model.rotation.y = wrapf(yaw - want, -PI, PI)


func _add_layers() -> void:
	_layers_tried = true
	var sk := f.model.find_children("*", "Skeleton3D", true, false)
	if sk.is_empty(): return
	layers = FolkLayers.new(); layers.name = "FolkLayers"; layers.folk = f
	(sk[0] as Skeleton3D).add_child(layers)


## the tools the clip holds (folk_clips.json prop / prop2), hidden when another clip plays
func _dress(c: String) -> void:
	var C := FolkClips.clip_def(c) if c.begins_with("folk/") else {}
	var want := [str(C.get("prop", "")), str(C.get("prop2", ""))]
	if want == _prop_on: return
	for n in _props:
		var o = _props[n]
		if o != null and is_instance_valid(o): (o as Node3D).visible = false
	for i in 2:
		var p: String = want[i]
		if p == "": continue
		var n := _prop(p, "R" if i == 0 else "L")
		if n != null: n.visible = true
	_prop_on = want


func _prop(p: String, side: String) -> Node3D:
	var P: Dictionary = data().get("props", {}).get(p, {})
	side = str(P.get("hand", side))
	var key := p + side
	if _props.has(key):
		var had = _props[key]
		if had == null or is_instance_valid(had): return had
	var m := PropKit.make(p, Color("#b05cff"), TOOLS)
	if m == null: _props[key] = null; return null
	if not _att.has(side) or not is_instance_valid(_att[side]):
		var sk := f.model.find_children("*", "Skeleton3D", true, false)
		if sk.is_empty(): m.free(); _props[key] = null; return null
		var at := BoneAttachment3D.new(); at.name = "tool_" + side; at.bone_name = "hand." + side
		sk[0].add_child(at); _att[side] = at
	var pos: Array = P.get("pos", [0, 0.07, 0.03]); var rot: Array = P.get("rot", [0, 0, 0])
	m.position = Vector3(float(pos[0]), float(pos[1]), float(pos[2]))
	m.rotation_degrees = Vector3(float(rot[0]), float(rot[1]), float(rot[2]))
	if side == "L": m.position.x = -m.position.x; m.rotation_degrees.y = -m.rotation_degrees.y; m.rotation_degrees.z = -m.rotation_degrees.z
	_att[side].add_child(m)
	_props[key] = m
	return m
