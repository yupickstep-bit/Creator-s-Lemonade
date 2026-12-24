class_name YornTroops
extends Node3D
## The two crowns' soldiers near you (docs/Yornlands_Spec.md): the garrisons at their posts, the war bands that march on an
## outpost, whoever stands round a cocoon, the two who walk with you once your crown thinks well of you, and the three it sends
## after you when it thinks badly. A soldier is a dictionary in `units` with a Folk for a body. He strikes at the moment his clip
## does, and the beasts strike at him with their own real attacks (mark, struck, asked by Powers.tick_foe and Strikes.land).
## A crown that is your enemy has real monsters in its men's place near you (_turn_on): those you can fight, and they you.
## Numbers and what is said: data/yornlands.json "troops". --yorntroopstest

const NOBODY := {"u": 0, "ok": false, "side": ""}   # what is known of a monster that nobody has looked at yet

var g
var y: Yornlands
var units: Array = []    # the living: {id, side, kind, look, node (his body, null until it is built), x, z, yaw, hp, max,
                         #   job ("post", "band", "claim", "escort", "hunt", "leave"), hold, cid, post, home, face,
                         #   foe (a monster's instance id, another soldier's id, or 0), cd, hit (seconds until his blow lands), swing (until it is over),
                         #   ride (he comes on a horse), horse (it), hop (he is getting down: 1 .. 0) ...}
var by := {}             # id -> the same dictionary
var T: Dictionary        # the numbers
var _ids := 0
var _tally := {}         # kind -> how many there have been, so no two next to each other wear the same face
var _frame := 0
var _slow := 0.0
var _now = null          # the monster whose turn it is just now, if it fights one of them
var _turned := false     # some of them are real monsters now (_turn_on)
var _ends: Array = []    # monsters they have beaten, taken away at the end of tick
var _pool := {}          # look -> bodies nobody wears ("horse": horses nobody rides)
var _fallen: Array = []  # {n, look, t}
var _strays: Array = []   # horses whose riders got down, on their way out of your sight: {horse, x, z, yaw, home ...}
var _arrows: Array = []  # {n, v, to, by, dmg, t}
var _noise_t := 0.0
var _down := {}          # stronghold -> when it was last taken down (_moment)
var _posts := {}         # stronghold -> where its men stand
var _back := {}          # stronghold -> when its next man may come
var _open := {}          # stronghold -> how long nobody has stood in it against who is there
var _band := {}          # the war band on its way: {id, side, t (how long it has stood in the middle), until, go}
var _band_t := 30.0
var _hunt_t := 0.0
var _esc_t := 0.0
var _ladder := Vector2.INF   # where those who walk with you wait, while you're down in the chasms
var _claims := {}        # cocoon -> {at, n, again {side: when}}


func _ready() -> void:
	T = YornWar.D().troops; _hunt_t = float(T.hunt.first)


func tick(dt: float) -> void:
	_now = null; _frame += 1
	if _frame == 1: ResourceLoader.load_threaded_request(_horse_file())   # (read from the disk before the first rider needs one)
	_sides()
	for u in units.duplicate(): if by.has(u.id) and u.node != null: _think(u, dt)
	_fly(dt); _shots(); _lying(dt); _running(dt); _ahead()
	_slow -= dt
	if _slow <= 0.0:
		_slow = 0.5
		_raiders(); _fill(); _stands(); _claiming(); _walkers(); _spare()
	_marching(dt); _hunting(dt)
	for f in _ends: if is_instance_valid(f) and f in g.enemies: _end(f)
	_ends.clear()


## you left, climbed down, died or travelled: nobody of them stays behind, and nothing they had begun
func clear() -> void:
	var keep: bool = g.in_wild and Wild.deep   # down a ladder: their bodies wait up there for when you come back
	_ladder = Vector2(g.player.x, g.player.z) if keep and units.any(func(u): return u.job == "escort") else Vector2.INF
	if _ladder != Vector2.INF: g.say(str(T.says.ladder), Yornlands.NEWS, true)
	for u in units + _strays:
		if keep and u.node != null: _shelve(u.node, u.look)
		if keep and u.horse != null: _shelve(u.horse, "horse")
	for q in _fallen: if keep: _shelve(q.n, q.look)
	for a in _arrows: a.n.queue_free()
	for e in g.enemies.duplicate():
		if is_instance_valid(e) and e.has_meta("ysol"): _gone(e)
	if not keep:
		for c in get_children(): c.queue_free()
		_pool.clear()
	units.clear(); by.clear(); _fallen.clear(); _strays.clear(); _arrows.clear(); _ends.clear(); _down.clear(); _back.clear(); _open.clear(); _claims.clear(); _band = {}; _now = null
	_band_t = 30.0; _hunt_t = float(T.hunt.first)


## on the small map: each soldier in the crown's colour
func marks() -> Array: return units.map(func(u): return [Vector2(u.x, u.z), Color(str(YornWar.kd(u.side).ink)), 2.0])


# ---------------------------------------------------------------- the men

func cap() -> int: return int(T.cap[1 if g.quality in ["potato", "light"] else 0])
func room() -> int: return cap() - _men(func(_u): return true).size()


## the men a test holds for, as they are now: soldiers, and the monsters some of them have become. All have x, z and hp
func _men(ok: Callable) -> Array:
	var L: Array = units.filter(ok)
	for e in g.enemies: if is_instance_valid(e) and e.has_meta("yu") and e.hp > 0.0 and ok.call(e.get_meta("yu")): L.append(e)
	return L


## one more soldier. He gets his body from _ahead
func _man(side: String, at: Vector2, job: String, hold := "", home := Vector2.INF) -> Dictionary:
	_ids += 1
	var M: Array = T.men[side]; var kind: String = M[int(_tally.get(side, 0)) % M.size()]; var hp := float(T.hp) * float(YornWar.kd(side).def)
	for k in [side, kind]: _tally[k] = int(_tally.get(k, 0)) + 1
	var u := {"id": _ids, "node": null, "side": side, "kind": kind, "look": "%s_%d" % [T.kinds[kind].look, int(_tally[kind]) % 6 + 1], "x": at.x, "z": at.y, "yaw": 0.0,
		"hp": hp, "max": hp, "job": job, "hold": hold, "cid": -1, "post": -1, "home": home if home != Vector2.INF else at, "face": 0.0, "foe": 0,
		"cd": randf(), "hit": 0.0, "swing": 0.0, "see": randf() * 0.5, "late": 0.0, "due": 0.0, "off": 0.0, "nav": 0.0, "way": PackedVector2Array(), "way_t": 0.0,
		"ride": false, "horse": null, "hop": 0.0}
	units.append(u); by[u.id] = u
	return u


## bodies for those who have none yet (a rider's horse first): from the pool, or one new one a frame. (Who comes to hunt you never gets
## one: _turn_on)
func _ahead() -> void:
	for u in units:
		if u.node != null or u.job == "hunt": continue
		if u.ride and u.horse == null:
			var H: Array = _pool.get("horse", [])
			if H.is_empty():
				if ResourceLoader.load_threaded_get_status(_horse_file()) == ResourceLoader.THREAD_LOAD_IN_PROGRESS or not (g.turn() or g.veil.visible): return
				u.horse = PackBeast.make(str(T.ride.horse)); u.ride = u.horse != null
				if u.ride: add_child(u.horse)
				return
			u.horse = H.pop_back(); u.horse.visible = true; u.horse.process_mode = Node.PROCESS_MODE_INHERIT
		var L: Array = _pool.get(u.look, [])
		if not L.is_empty(): _wear(u, L.pop_back()); continue
		if not (g.turn() or g.veil.visible): return   # (in the dark you step through they don't wait behind a whole city)
		_wear(u, _body(u)); return


func _body(u: Dictionary) -> Folk:
	var K: Dictionary = T.kinds[u.kind]; var f := Folk.make("knight", "", "", 1.0, hash(u.look), u.look)
	f.player_ref = g.player; f.voice = ""; f.look = false; f.stance = str(K.guard)
	FolkClips.attach_fight(f.anim, "people:knight")   # (before it plays anything)
	if f.model != null: arm(f.model, u.look, K.has("bow"))
	add_child(f)
	return f


## the weapon of his look in his hand, a bow in the left: the same for the soldier and for the monster he becomes
static func arm(model: Node3D, look: String, bow: bool) -> void:
	var sk := model.find_children("*", "Skeleton3D", true, false)
	if sk.is_empty(): return
	var S: Skeleton3D = sk[0]
	for k in ["fist", "gear"]:
		var q := S.find_child(k, false, false)
		if q != null: S.remove_child(q); q.free()
	var at := BoneAttachment3D.new(); at.name = "gear"; at.bone_name = "hand.L" if bow else "hand.R"; S.add_child(at)
	var w := WeaponBuilder.build(PeopleKit.looks[look].weapon); at.add_child(w)
	w.scale = Vector3.ONE / MonsterGear._sk_units(S, model)
	if bow:   # in its palm, upright when it is drawn (as PowerMissions._arm holds it)
		w.position = Vector3(0, S.get_bone_rest(S.find_bone("fingers.L")).origin.length() * float(MonsterGear.data().fist.at[1]), 0); w.rotation_degrees = Vector3(-9, 160, 50)
		return
	var f := MonsterGear.Fist.new(); f.name = "fist"; f.set_up(S, w, {"grip": 0.0}, model); S.add_child(f)


## a body, new or worn before, is his from now on
func _wear(u: Dictionary, f: Folk) -> void:
	f.visible = true; f.process_mode = Node.PROCESS_MODE_INHERIT
	f.down = false; f.atk_t = 0.0; f.fight_t = 0.0; f._clip = ""; f._last = Vector3.INF
	if f.motion != null: f.motion.cur = ""; f.motion.once = ""; f.motion.yaw = INF; f.motion.vs = 0.0
	if f.anim != null: f.anim.play("idle"); f.anim.advance(0.0)
	if u.horse != null and f.model != null:   # the reins in his left hand, the lance in the other
		var S: Skeleton3D = f.model.find_children("*", "Skeleton3D", true, false)[0]; var at: Node3D = S.find_child("rein", false, false)
		if at == null: at = BoneAttachment3D.new(); at.name = "rein"; at.bone_name = "hand.L"; S.add_child(at)
		Harness.reins(u.horse, [at, at])
	u.node = f; _stand(u)


func _shelve(f: Node3D, look: String) -> void:
	f.visible = false; f.process_mode = Node.PROCESS_MODE_DISABLED
	if f is PackBeast: _bare(f)
	if not _pool.has(look): _pool[look] = []
	_pool[look].append(f)


## he is no longer one of them (his body goes back on its shelf)
func _drop(u: Dictionary) -> void:
	if u.node != null: _shelve(u.node, u.look); u.node = null
	if u.horse != null: _shelve(u.horse, "horse"); u.horse = null
	by.erase(u.id)
	for i in units.size(): if units[i].id == u.id: units.remove_at(i); return   # (never ==: that compares two men thing by thing)


## he goes down, and lies there a while
func _fall(u: Dictionary) -> void:
	if u.node != null:
		if u.horse != null: _unhorse(u)
		u.hop = 0.0; _stand(u)
		u.node.fall(); _noise("body_heavy", u, -6.0)
		_fallen.append({"n": u.node, "look": u.look, "t": float(T.lie)}); u.node = null
	if u.job == "post": _lost(u.hold)
	_drop(u)


## a stronghold has lost a man: its number falls, and it is a while until the next one comes
func _lost(hold: String) -> void:
	YornWar.hurt(y.war(), hold, float(T.post.man)); _back[hold] = g.time + float(T.post.back)


func _lying(dt: float) -> void:
	if _fallen.size() > int(T.lie_n): _fallen[0].t = 0.0
	for q in _fallen.duplicate():
		q.t -= dt
		if q.t > 0.0 or _seen(q.n.position.x, q.n.position.z): continue
		_shelve(q.n, q.look); _fallen.remove_at(_fallen.find_custom(func(o): return o.n == q.n))


## would you see somebody come or go here?
func _seen(x: float, z: float) -> bool: return Vector2(x - g.player.x, z - g.player.z).length() < g.far_off() and g.in_view(x, z)


## somebody could stand there, and you wouldn't see him come
func _free(q: Vector2) -> bool: return not g.dun.collide(q.x, q.y, 0.35) and not _seen(q.x, q.y)


## too many at once (you turned the quality down): the farthest you don't see goes
func _spare() -> void:
	if room() >= 0: return
	var far = null; var fd := 0.0
	for u in units:
		var d := Vector2(u.x - g.player.x, u.z - g.player.z).length()
		if d > fd and not _seen(u.x, u.z): fd = d; far = u
	if far != null: _drop(far)


# ---------------------------------------------------------------- what a soldier does

func _think(u: Dictionary, dt: float) -> void:
	var d := Vector2(u.x - g.player.x, u.z - g.player.z).length()
	if d > float(T.far) and (_frame + int(u.id)) % 2: u.late = dt; return   # far from you they think every other frame
	dt += u.late; u.late = 0.0
	if u.job != "post" and d > 150.0: _drop(u); return
	if u.hop > 0.0: u.hop -= dt / 0.5; _stand(u); return
	u.cd -= dt; u.see -= dt
	var f = _who(u.foe)
	if u.swing > 0.0:   # in the middle of a blow, or shaken by one
		u.swing -= dt
		if u.hit > 0.0:
			u.hit -= dt
			if f != null: _face(u, f.x, f.z, dt)
			if u.hit <= 0.0: _land(u, f)
	else:
		if u.see <= 0.0 or (f == null and u.foe != 0): u.see = randf_range(0.4, 0.7); u.foe = _foe_for(u); f = _who(u.foe)
		if f != null: _fight(u, f, dt)
		else: _duty(u, dt)
	if by.has(u.id): _apart(u, d, dt); _stand(u)


## whom he fights: a monster, a soldier's dictionary, or null once there is nobody
func _who(id: int):
	if id == 0: return null
	if by.has(id): return by[id]
	var e = instance_from_id(id)
	return e if e is Enemy and e.hp > 0.0 and not e.dormant and not e.is_queued_for_deletion() else null


## the ground he fights on: [its middle, how far from it he goes]
func _ground(u: Dictionary) -> Array:
	match u.job:
		"post": return [YornWar.at(u.hold), YornHolds.radius(u.hold) + float(T.post.out)]
		"escort": return [Vector2(g.player.x, g.player.z), 13.0]
		"claim": return [u.home, 16.0]
		"leave": return [Vector2(u.x, u.z), 3.0]
	return [Vector2(u.x, u.z), 99.0]


## the nearest one he can do something about, sooner one that is hurt, with a thought for those his fellows are already on
func _foe_for(u: Dictionary) -> int:
	var at := Vector2(u.x, u.z); var G := _ground(u); var best := 0; var bd := 1e9 if u.job == "post" else float(T.see.r); var on := {}
	for v in units: if v.side == u.side and v.id != u.id and v.foe != 0: on[v.foe] = int(on.get(v.foe, 0)) + 1
	for e in g.enemies:
		if not is_instance_valid(e) or e.dormant or e.inert or e.hp <= 0.0: continue
		var w: Dictionary = e.get_meta("yw", NOBODY)
		if not w.ok or w.side == u.side: continue
		var q := Vector2(e.x, e.z)
		if q.distance_to(G[0]) > float(G[1]): continue
		var d: float = (at.distance_to(q) - maxf(0.0, e.cr - 0.45)) * (0.6 + 0.4 * e.hp / e.max_hp) * (1.0 if e.aggro else float(T.see.calm)) + int(on.get(e.get_instance_id(), 0)) * float(T.see.crowd)
		if w.u == u.id: d -= 3.0   # it is at him
		if d < bd: bd = d; best = e.get_instance_id()
	for v in units:
		if v.side == u.side or v.node == null or v.job == "leave": continue
		var q := Vector2(v.x, v.z)
		if q.distance_to(G[0]) > float(G[1]): continue
		var d := at.distance_to(q) + int(on.get(v.id, 0)) * float(T.see.crowd) - (3.0 if v.foe == u.id else 0.0)
		if d < bd: bd = d; best = v.id
	return best


## how near he must be to strike it: from his middle to a man's, or to a big one's skin
func _reach(f) -> float: return float(T.reach) + (maxf(0.0, f.cr - 0.45) if f is Enemy else 0.0)


func _fight(u: Dictionary, f, dt: float) -> void:
	var K: Dictionary = T.kinds[u.kind]; var at := Vector2(u.x, u.z); var q := Vector2(f.x, f.z); var d := at.distance_to(q); var p = g.player
	if u.horse != null and d < float(T.ride.near): _unhorse(u); return
	u.node.fight_t = maxf(u.node.fight_t, 1.5)
	var spot := q + (at - q).normalized() * _reach(f) * 0.85; var v := float(T.run)
	if K.has("bow"):
		spot = at
		if d > float(K.bow[1]) or (u.cd <= 0.0 and not g.dun.los(u.x, u.z, f.x, f.z)): spot = q; u.cd = maxf(u.cd, 0.3)
		elif d < float(K.bow[0]) and u.cd > 0.3:
			var G := _ground(u); var b := q + (at - q).normalized() * float(K.bow[0])
			if b.distance_to(G[0]) < float(G[1]) - 3.0: spot = b; v = float(T.march)   # (no faster than they can follow)
	if at.distance_to(Vector2(p.x, p.z)) < 5.0: spot = g.tactics.ally_spot(spot, q.distance_to(Vector2(p.x, p.z)))   # not between you and it
	if at.distance_to(spot) > (0.3 if K.has("bow") or d > _reach(f) else 0.7):
		_go(u, spot, v, dt)
		if d < 4.0: _face(u, f.x, f.z, dt)   # (near it he never shows it his back)
		return
	_face(u, f.x, f.z, dt)
	if u.cd <= 0.0: _swing(u, K)


## nobody to fight: his post, the march, your side, the cocoon, or home
func _duty(u: Dictionary, dt: float) -> void:
	var at := Vector2(u.x, u.z); var p = g.player; var you := Vector2(p.x, p.z); var to: Vector2 = u.home; var v := float(T.walk); var near := 0.5
	match u.job:
		"band":
			if not _band.get("go", false): return   # they wait until all of them are there
			v = float(T.march); near = 0.3
		"escort":
			var bk := Vector2(sin(p.yaw), cos(p.yaw)); to = g.tactics.ally_spot(you + bk * 2.0 + bk.orthogonal() * float(u.off)); near = 1.2
			if SafeZone.near(g, to.x, to.y): return   # they don't come into a village
			v = clampf(at.distance_to(to), float(T.walk), 5.2)
		"leave":
			if not _seen(u.x, u.z) and at.distance_to(you) > 12.0: _drop(u); return
	if (g.mind.fight_t > 0.0 or p.swing > 0.0) and g.tactics.in_aim(at): to = g.tactics.ally_spot(at); v = float(T.run); near = 0.1   # out of your swing
	elif at.distance_to(to) > 14.0 and u.job in ["post", "claim"]: v = float(T.run)
	if at.distance_to(to) > near: _go(u, to, v, dt)
	elif u.job != "escort": u.yaw = lerp_angle(u.yaw, u.face, minf(1.0, dt * 3.0))


## a stretch of the way there. Whether it is clear, and the way round what is not, he looks up three times a second
func _go(u: Dictionary, to: Vector2, v: float, dt: float) -> void:
	var at := Vector2(u.x, u.z)
	if g.time >= u.nav:
		u.nav = g.time + randf_range(0.28, 0.38)
		if not u.way.is_empty() and g.time >= u.way_t and g.mind._search > 0 and not g.dun.los(at.x, at.y, u.way[0].x, u.way[0].y): u.way = PackedVector2Array()   # pushed off his way, behind something: a new one
		g.mind.way_to(u, to)
	var W: PackedVector2Array = u.way
	if W.size() > 1 and at.distance_to(W[0]) < 0.4: W.remove_at(0); u.way = W
	var aim: Vector2 = W[0] if not W.is_empty() else to
	if u.off != 0.0 and u.job == "band" and at.distance_to(aim) > 1.0:   # two abreast on the march
		var q := aim + at.direction_to(aim).orthogonal() * float(u.off)
		if g.dun.los(at.x, at.y, q.x, q.y): aim = q
	var d := at.distance_to(aim)
	if d < 0.02: return
	_step(u, (aim - at) / d * minf(v * dt, d))
	u.yaw = lerp_angle(u.yaw, atan2(aim.x - at.x, aim.y - at.y), minf(1.0, dt * (8.0 if u.horse == null else 4.0)))


func _face(u: Dictionary, x: float, z: float, dt: float) -> void: u.yaw = lerp_angle(u.yaw, atan2(x - u.x, z - u.z), minf(1.0, dt * 10.0))


## a soldier's step, a body's width clear of walls and tent cloth (or out of them), round a corner he only grazes and sliding along
## what stops him
func _step(a: Dictionary, mv: Vector2) -> void:
	var stuck: bool = g.dun.collide(a.x, a.z, 0.35)
	for q: Vector2 in [mv, mv.rotated(0.5), mv.rotated(-0.5), mv.rotated(1.0), mv.rotated(-1.0), mv.rotated(1.5), mv.rotated(-1.5), Vector2(mv.x, 0.0), Vector2(0.0, mv.y)]:
		if g.dun.is_wall(a.x + q.x, a.z + q.y) if stuck else g.dun.collide(a.x + q.x, a.z + q.y, 0.35): continue
		a.x += q.x; a.z += q.y; return


## they give each other room, and you: a metre a second at most
func _apart(u: Dictionary, you: float, dt: float) -> void:
	if (_frame + int(u.id)) % 4: return
	var mv := Vector2.ZERO
	for o in units:
		var dx: float = u.x - o.x; var dz: float = u.z - o.z
		var r := 0.75 if u.horse == null and o.horse == null else 1.5
		if absf(dx) < r and absf(dz) < r and o.id != u.id: mv += _away(dx, dz, u.id, r)
	if you < 0.9: mv += _away(u.x - g.player.x, u.z - g.player.z, u.id, 0.9)
	if mv != Vector2.ZERO: _step(u, mv.limit_length(dt * (1.2 if u.job == "band" and u.foe == 0 else 4.0)))   # (gently on the march)


static func _away(dx: float, dz: float, id: int, r: float) -> Vector2:
	var v := Vector2(dx, dz); var d := v.length()
	return Vector2.ZERO if d >= r else (v / d if d > 0.01 else Vector2.from_angle(id * 2.4)) * (r - d)


func _stand(u: Dictionary) -> void:
	var n: Folk = u.node; var h: PackBeast = u.horse
	n.position = Vector3(u.x, Wild.gy(u.x, u.z), u.z); n.rotation.y = u.yaw
	if n.sit != (h != null) and n.model != null: n.sit = h != null; n.find_child("fist", true, false).plumb = n.sit
	if h != null: h.position = n.position; h.rotation.y = u.yaw; n.position += h.basis * _saddle(h, n)
	elif u.hop > 0.0: n.position = n.position.lerp(u.from, u.hop) + Vector3.UP * sin(u.hop * PI) * 0.2
	if n.motion == null: return
	n.motion.walk_clip = "folk/walk_march" if u.job == "band" else "folk/walk_plain"; n.motion.can_run = u.job != "band" or u.foe != 0


# ---------------------------------------------------------------- riders

func _horse_file() -> String: return str(PackBeast.looks().models[PackBeast.looks().kinds[T.ride.horse].models[0]].file)
func _rides(u: Dictionary) -> bool: return T.kinds[u.kind].has("rides") and not YornWar.hostile(y.war(), u.side)   # (near an enemy of theirs they'd only have to get down again)


## where a man's feet would be if he sat this horse: his hips, less the drop of the sitting clips, on its back as it moves
static func _saddle(h: PackBeast, n: Folk) -> Vector3:
	var i := h.skeleton.find_bone("socket_rider")
	var s := (h.global_transform.affine_inverse() * h.skeleton.global_transform * h.skeleton.get_bone_global_pose(i)).origin if i >= 0 else h.seat()
	return s - Vector3.UP * (Player._stat("seat_drop", 0.1) + 0.556 * n.scale.y * (n.model.scale.y if n.model != null else 1.0))


static func _bare(h: PackBeast) -> void:
	for r in h.find_children("reins*", "Node3D", false, false): h.remove_child(r); r.queue_free()


## he gets down on its near side, and the horse makes off out of the fight
func _unhorse(u: Dictionary) -> void:
	var h: PackBeast = u.horse; u.horse = null; u.ride = false; u.from = u.node.position; u.hop = 1.0; _bare(h)
	var L := {"horse": h, "node": null, "look": "horse", "x": u.x, "z": u.z, "yaw": u.yaw, "home": Vector2(u.x, u.z), "job": "", "off": 0.0, "nav": 0.0, "way": PackedVector2Array(), "way_t": 0.0}
	L.home = _far_from(u); _strays.append(L)
	var s := Vector2(cos(u.yaw), -sin(u.yaw)) * 0.85
	for q: Vector2 in [s, -s]:
		if not g.dun.collide(u.x + q.x, u.z + q.y, 0.35): u.x += q.x; u.z += q.y; break


func _running(dt: float) -> void:
	for L in _strays.duplicate():
		_go(L, L.home, float(T.ride.trot), dt)
		L.horse.position = Vector3(L.x, Wild.gy(L.x, L.z), L.z); L.horse.rotation.y = L.yaw
		if _seen(L.x, L.z) or Vector2(L.x - g.player.x, L.z - g.player.z).length() < 12.0: continue
		_shelve(L.horse, "horse"); _strays.remove_at(_strays.find_custom(func(o): return o.horse == L.horse))


# ---------------------------------------------------------------- blows

## he draws back: from here on it runs by itself, and lands when his clip strikes
func _swing(u: Dictionary, K: Dictionary) -> void:
	var n: Folk = u.node; var c: String = K.clips.pick_random(); var v: float = n.motion.spread if n.motion != null else 1.0   # (each body is a little quicker or slower)
	_play(u, c, v)
	u.hit = float(FolkClips.fight_def(c).get("hit", K.get("hit", 0.5))) / v
	u.cd = u.swing + Strikes.roll(T.cd)


func _play(u: Dictionary, c: String, v := 1.0) -> void:
	var n: Folk = u.node; n._atk_clip = c; n.attack(); u.hit = 0.0; u.swing = 1.3
	if n.anim != null and n.anim.has_animation(c): n.anim.speed_scale = v; u.swing = n.anim.get_animation(c).length / v


## the moment his blow lands: is it still there, in reach, with nothing between?
func _land(u: Dictionary, f) -> void:
	var K: Dictionary = T.kinds[u.kind]; _noise(str(K.snd), u, -9.0)
	if f == null: return
	var dmg := Strikes.roll(T.blow) * float(YornWar.kd(u.side).att) * float(K.k)
	if K.has("bow"): _loose(u, f, dmg, float(K.v)); return
	if Vector2(f.x - u.x, f.z - u.z).length() <= _reach(f) + float(T.slack) and g.dun.los(u.x, u.z, f.x, f.z): _strike(u.id, u.side, f, dmg)


func _loose(u: Dictionary, f, dmg: float, v: float) -> void:
	var n := MonsterGear.shot("arrow", 1.0)
	if n == null: _strike(u.id, u.side, f, dmg); return
	var a := Vector3(u.x, Wild.gy(u.x, u.z) + 1.2, u.z); var b := Vector3(f.x, Wild.gy(f.x, f.z) + (f.eye_y(g.time) if f is Enemy else 1.0), f.z)
	n.position = a + (b - a).normalized() * 0.6; add_child(n); MonsterGear.fly(n, b - a, 0.0)
	_arrows.append({"n": n, "v": (b - a).normalized() * v, "to": u.foe, "by": u.id, "side": u.side, "dmg": dmg, "t": 1.4})


func _fly(dt: float) -> void:
	for a in _arrows.duplicate():
		var n: Node3D = a.n; var f = _who(a.to); a.t -= dt; n.position += a.v * dt
		var on: bool = f != null and Vector2(f.x - n.position.x, f.z - n.position.z).length() < _reach(f) - 0.4
		if on: _strike(a.by, a.side, f, a.dmg)
		if on or a.t <= 0.0 or g.dun.is_wall(n.position.x, n.position.z): n.queue_free(); _arrows.remove_at(_arrows.find_custom(func(o): return o.n == n))


## a soldier's blow finds somebody
func _strike(id: int, side: String, f, dmg: float) -> void:
	if f is Dictionary:
		if f.foe == 0: f.foe = id; f.see = 1.0
		_wound(f, dmg); return
	var w: Dictionary = f.get_meta("yw", NOBODY); var share := dmg * 2.0 / (float(T.blow[0]) + float(T.blow[1])); var least := 0.0
	if w.side != "": share = dmg / (float(T.hp) * float(YornWar.kd(w.side).def))   # a man of the other crown that you fight too: no harder to kill for them than any other
	elif Strikes.is_big(f): share *= float(T.great); least = f.max_hp * float(T.great_least)
	else: share *= float(T.beast)
	f.hp = maxf(f.hp - f.max_hp * share, minf(f.hp, least)); f.flash = 0.1; f.aggro = true
	if w.ok: w.by = id; w.by_t = g.time; w.t = minf(w.t, g.time + 0.1)
	_noise("hurt_armor" if w.side != "" else "hurt_flesh", f, -10.0)
	if f.hp <= 0.0: f.hp = 0.01; _ends.append(f)   # (Powers.tick_foe may be going through them just now)


func _end(f) -> void:
	if g.powers.yours(f): g.kill(f); return   # you had a part in it
	if f.has_meta("yu"): _off(f)
	g.strikes.stop(f); g.enemies.erase(f); f.voice("death"); f.leave_body(); f.queue_free()


## a man is hurt
func _wound(u: Dictionary, dmg: float) -> void:
	u.hp -= dmg; _noise("block" if u.kind in ["shield", "lancer"] and randf() < 0.5 else "hurt_armor", u, -8.0)
	if u.hp <= 0.0: _fall(u)
	elif u.swing <= 0.0 and u.node != null and u.horse == null: _play(u, "fight/flinch_l" if randf() < 0.5 else "fight/flinch_r")


## the din of it, no more than a few at once and only what is near you
func _noise(snd: String, at, vol: float) -> void:
	if g.time < _noise_t or Vector2(at.x - g.player.x, at.z - g.player.z).length() > 32.0: return
	_noise_t = g.time + 0.13; Sfx.play_at("fight", snd, Vector3(at.x, Wild.gy(at.x, at.z) + 1.0, at.z), vol, randf_range(0.92, 1.08))


# ---------------------------------------------------------------- the beasts and they

## Powers.tick_foe asks for every monster up here, each frame: where is the soldier it fights? (INF: it is after you, or nobody.)
## What is nearer or hurt it last is what it goes for; you always count, and whoever you strike turns on you. The men of a crown that
## is your enemy are monsters themselves: the beasts and they find each other the same way
func mark(e) -> Vector2:
	_now = null
	if by.is_empty() and not _turned: return Vector2.INF
	if not e.has_meta("yw"): e.set_meta("yw", {"u": 0, "by": 0, "by_t": -99.0, "t": 0.0, "ok": e.ai != "spawner" and not T["not"].any(func(k): return e.has_meta(k)), "side": str(e.get_meta("ysol", ""))})
	var w: Dictionary = e.get_meta("yw")
	if not w.ok or e.dormant or e.inert or e.hp <= 0.0: w.u = 0; return Vector2.INF
	var u = _who(w.u)
	if (g.time >= w.t or u == null) and not e.sk_ph in [1, 2] and (w.u != 0 or g.time >= w.t): _choose(e, w); u = _who(w.u)
	if u == null: return Vector2.INF
	var q := Vector2(u.x, u.z)
	if u is Enemy: q += q.direction_to(Vector2(e.x, e.z)) * maxf(0.0, u.cr - 0.45)   # (a big one's skin)
	if e.aggro:
		e.led = Vector2.INF; e.no_token = false; e.slot_a = INF; e.lost_t = 0.0; e.seen_at = q
	_now = e
	return q


func _choose(e, w: Dictionary) -> void:
	var had: int = w.u; w.u = 0; w.t = g.time + 0.4
	if g.powers.yours(e) and e.pz_t < float(T.mark.grudge): return
	var bd := minf(float(T.mark.raid) if w.side == "" and not (e.get_meta("goals", []) as Array).is_empty() else float(T.mark.r), Vector2(e.x - g.player.x, e.z - g.player.z).length()); var best = null
	for u in units + (g.enemies if _turned else []):
		var id := 0
		if u is Enemy:
			if u == e or not is_instance_valid(u) or u.hp <= 0.0 or u.dormant or u.inert or not u.get_meta("yw", NOBODY).ok or u.get_meta("yw").side == w.side: continue
			id = u.get_instance_id()
		elif u.side == w.side or u.node == null: continue
		else: id = u.id
		var d := Vector2(e.x - u.x, e.z - u.z).length() * (0.8 if id == had else 1.0) * (0.6 if id == w.by and g.time - float(w.by_t) < 5.0 else 1.0)
		if d < bd: bd = d; best = id
	if best != null and g.dun.los(e.x, e.z, _who(best).x, _who(best).z): w.u = best


## is it busy with one of them? Then it has nothing to do with your fight (Strikes.my_turn, Tactics.skip)
func at_war(e) -> bool: return _who(e.get_meta("yw", NOBODY).u) != null


## the man it strikes at (nothing, if that is a beast)
func _man_of(e) -> Dictionary:
	var u = _who(e.get_meta("yw").u)
	return u.get_meta("yu", {}) if u is Enemy else u


## may it strike at him now (in place of its turn at you)? The small ones leave a man alone for a while after each blow at him
func may(e) -> bool: return g.time >= float(_man_of(e).get("due", 0.0)) or Strikes.is_big(e)


## it has drawn back for a blow (Strikes.begin)
func began(e) -> void: _man_of(e).due = g.time + Strikes.roll(T.due)


## Strikes.land: a monster's blow has found somebody. True: a soldier stood in your place, and took it
func struck(e, _q: Dictionary) -> bool:
	if e != _now or not g.powers.decoy or not at_war(e): return false
	_take(e, _who(e.get_meta("yw").u))
	return true


func _take(e, u) -> void:
	var side: String = e.get_meta("yw").side
	var dmg := Strikes.roll(T.blow) * float(YornWar.kd(side).att) if side != "" else Strikes.roll(T.great_bite if Strikes.is_big(e) else T.bite)
	if u is Enemy: _strike(e.get_instance_id(), side, u, dmg)
	else: _wound(u, dmg)


## what they shoot at him hits him if he stands in its way (Game goes on to end the shot). Waves, spikes and pools only ever
## count you: while they fight soldiers they leave those out (Strikes.fitting)
func _shots() -> void:
	for q in g.eshots:
		var e = q.get("src")
		if q.l <= 0.0 or not is_instance_valid(e) or not e is Enemy or not at_war(e): continue
		var u = _who(e.get_meta("yw").u)
		if Vector2(q.pos.x - u.x, q.pos.z - u.z).length() < _reach(u) - 0.7: q.l = 0.0; _take(e, u)


## whoever marched on a stronghold and got there stays in it
func _raiders() -> void:
	for e in g.enemies:
		if not is_instance_valid(e) or not e.has_meta("goals"): continue
		var L: Array = e.get_meta("goals")
		if not L.is_empty(): e.set_meta("ygoal", L[-1])
		elif e.has_meta("ygoal"): e.home = e.get_meta("ygoal"); e.remove_meta("ygoal")


# ---------------------------------------------------------------- the garrisons

## YornHolds.build: a stronghold stands near you. Its men are at their posts. (Built anew in other colours before your eyes, those of
## its new owner who stand there are its garrison; the rest come later, on foot)
func muster(id: String) -> void:
	var own: String = y.war().o[id].own
	if own == "" or Wild.deep: return
	_posts[id] = YornHolds.guards(id)
	for u in units: if u.job == "band" and u.hold == id and u.side == own: _post(u, id)
	for e in g.enemies:
		if is_instance_valid(e) and e.has_meta("yu") and e.get_meta("yu").job == "band" and e.get_meta("yu").hold == id: _post(e.get_meta("yu"), id); e.home = e.get_meta("yu").home; e.home_yaw = e.get_meta("yu").face
	if _down.get(id, Vector2i.ZERO) == _moment(): _back[id] = g.time + 3.0; return
	var riders := int(T.ride.post)
	for i in mini(_want(id) - _garrison(id).size(), room()):
		var u := _man(own, Vector2.ZERO, "post", id); _post(u, id); u.x = u.home.x; u.z = u.home.y; u.yaw = u.face
		if riders > 0 and _rides(u): u.ride = true; riders -= 1


## YornHolds.unbuild: it is taken down, for good (you are far away) or to be built anew
func stand_down(id: String) -> void: _down[id] = _moment()
func _moment() -> Vector2i: return Vector2i(_frame, Engine.get_process_frames())


func _garrison(id: String) -> Array: return _men(func(u): return u.job == "post" and u.hold == id)
func _want(id: String) -> int: return mini((_posts[id] as Array).size(), ceili(float(y.war().o[id].gar) / float(T.post.man)))


## the first post nobody has is his
func _post(u: Dictionary, id: String) -> void:
	var L: Array = _garrison(id).map(func(v): return v.get_meta("yu").post if v is Enemy else v.post); u.job = "post"; u.hold = id; u.post = 0; u.off = 0.0
	while u.post in L: u.post += 1
	var P: Array = _posts[id]; var c := YornWar.at(id); u.home = P[u.post] if u.post < P.size() else c + Vector2.from_angle(u.post) * 3.0
	u.face = atan2(u.home.x - c.x, u.home.y - c.y)


## those of a stronghold that is gone, or no longer theirs, go; new ones come, out of a tent or in at a gate
func _fill() -> void:
	var Y := y.war()
	for u in units.duplicate():
		if u.job == "post" and not y.holds.built.has(u.hold): _drop(u)
		elif u.job == "post" and Y.o[u.hold].own != u.side: _dismiss(u)
	for id in y.holds.built:
		if Y.o[id].own == "" or not _posts.has(id) or g.time < float(_back.get(id, 0.0)) or _garrison(id).size() >= _want(id) or room() < 1: continue
		var q := _door(id)
		if q != Vector2.INF: _post(_man(Y.o[id].own, q, "post"), id); _back[id] = g.time + float(T.post.join)


## a tent's flap or a gate you don't see, with nobody near it to fight (INF: none just now)
func _door(id: String) -> Vector2:
	var c := YornWar.at(id); var L: Array = YornHolds.gates(id)
	if not YornCity.has(id):
		for k in Shattered.tents():
			var t := Shattered.tent_at(k); var r := Vector2(t.x, t.z); L.append(c + r - r.normalized() * 1.7)
	L.shuffle()
	for q: Vector2 in L:
		if _seen(q.x, q.y) or g.dun.collide(q.x, q.y, 0.35) or Vector2(q.x - g.player.x, q.y - g.player.z).length() < 4.0: continue
		if not g.enemies.any(func(e): return is_instance_valid(e) and e.aggro and Vector2(e.x, e.z).distance_to(q) < 10.0) and not units.any(func(u): return u.job == "band" and Vector2(u.x, u.z).distance_to(q) < 10.0): return q
	return Vector2.INF


## an outpost with nobody left in it is lost to the beasts that stand in it, once no more men can come; or to you, for your crown
func _stands() -> void:
	var Y := y.war(); var you := Vector2(g.player.x, g.player.z)
	for id in y.holds.built:
		var own: String = Y.o[id].own; var c := YornWar.at(id); var t := float(_open.get(id, 0.0)) + 0.5
		_open.erase(id)
		if own == "" or YornWar.is_cap(id) or not _garrison(id).is_empty(): continue
		if float(Y.o[id].gar) <= 0.0 and g.enemies.any(func(e): return is_instance_valid(e) and e.hp > 0.0 and not e.inert and not e.has_meta("ysol") and Vector2(e.x, e.z).distance_to(c) < 12.0):
			_open[id] = t
			if t >= float(T.post.overrun_s): YornWar.leave(Y, id, "overrun", YornWar.W().overrun_days); _open.erase(id); return
		elif Y.sworn != "" and Y.sworn != own and you.distance_to(c) < 5.0:
			_open[id] = t
			if t < float(T.you.secs): continue
			YornWar.take(Y, id, Y.sworn); YornWar.add_standing(Y, Y.sworn, int(T.you.st)); _open.erase(id)
			_say("you", Y.sworn, id); return


func _say(k: String, side: String, id := "") -> void: g.say(str(T.says[k]).format({"a": YornWar.kd(side).n, "o": YornWar.hold_name(id)}), Yornlands.NEWS)


# ---------------------------------------------------------------- the war bands

## a war band marches on an outpost, now: its rival's, or either crown's if nobody holds it. False: not there (a capital, not near
## you, a Great Beast about), one is on its way already, no room for more men, or no ground out of your sight to come from
func band(id: String) -> bool:
	var Y := y.war(); var B: Dictionary = T.band
	if Wild.deep or not _band.is_empty() or not y.holds.built.has(id) or YornWar.is_cap(id): return false
	var c := YornWar.at(id); var n := mini(randi_range(int(B.n[0]), int(B.n[1])), room())
	if n < int(B.n[0]) or YornWar.near_beast(Y, c.x, c.y): return false
	var W := _road(c, B.from)
	if W.size() < 2: return false
	var own: String = Y.o[id].own; var side: String = YornWar.foe_of(own) if own != "" else YornWar.KS.pick_random()
	var u0 := W[0].direction_to(W[mini(4, W.size() - 1)]); var pair := 1.0; var row := 0.95; var k := 0
	for i in n:
		var u := _man(side, W[0], "band", id, c + Vector2.from_angle(i * TAU / n) * 1.3); u.way = W.duplicate(); u.yaw = atan2(u0.x, u0.y); u.face = u.yaw; u.ride = _rides(u)
		if u.ride: pair = float(T.ride.pair); row = float(T.ride.row)
		while k < 16:   # two abreast, one pair behind the other
			u.off = pair * (0.5 if k % 2 else -0.5)
			var q := W[0] - u0 * row * (k / 2) + u0.orthogonal() * float(u.off); k += 1
			if _free(q) and g.dun.los(q.x, q.y, W[0].x, W[0].y): u.x = q.x; u.z = q.y; break
	_band = {"id": id, "side": side, "t": 0.0, "until": g.time + float(B.most), "go": false}
	Sfx.play_at("fight", "horn_" + side, Vector3(W[0].x, Wild.gy(W[0].x, W[0].y) + 2.0, W[0].y), 0.0, 1.0, 190.0)
	_say("band" if own != "" else "empty", side, id)
	return true


## open ground r[0]..r[1] metres from q that you don't see, and the way from there to q (empty: no luck just now)
func _road(q: Vector2, r: Array) -> PackedVector2Array:
	var tries := 3   # (each way looked for costs a few milliseconds)
	for i in 12:
		var s = g.shattered.spot(q.x, q.y, float(r[0]), float(r[1]))
		if s == null or _seen(s.x, s.y) or Vector2(s.x - g.player.x, s.y - g.player.z).length() < 16.0 or absf(s.x - q.x) > 42.0 or absf(s.y - q.y) > 42.0: continue   # (as far as FoeMind._route looks)
		var W: PackedVector2Array = g.mind._route(s, q); tries -= 1
		if W.size() > 1 and W[-1].distance_to(q) < 1.5: return W
		if tries <= 0: break
	return PackedVector2Array()


func _marching(dt: float) -> void:
	var Y := y.war(); var B: Dictionary = T.band
	if _band.is_empty():
		_band_t -= dt
		if _band_t > 0.0 or not y.in_land: return
		_band_t = 4.0   # (no luck: again in a moment)
		var id := ""; var bd := float(B.near)
		for h in y.holds.built:
			var d := YornWar.at(h).distance_to(Vector2(g.player.x, g.player.z))
			if d < bd and not YornWar.is_cap(h) and (Y.o[h].own != "" or int(Y.n) >= int(Y.o[h].until)): bd = d; id = h
		if id != "" and band(id): _band_t = Strikes.roll(B.every)
		return
	var id: String = _band.id; var side: String = _band.side
	var L := _men(func(u): return u.job == "band" and u.hold == id)
	if L.is_empty(): _band = {}; _band_t = Strikes.roll(B.rest); return   # beaten
	if not _band.go: _band.go = L.all(func(u): return u is Enemy or u.node != null)
	var c := YornWar.at(id)
	var there: bool = Y.o[id].own != side and _garrison(id).is_empty() and L.any(func(u): return Vector2(u.x, u.z).distance_to(c) < 5.0)
	_band.t = float(_band.t) + dt if there else 0.0
	if _band.t >= float(B.hold):   # nobody left to stop them: it is theirs, and they stay as its garrison (muster)
		if Y.o[id].own == "": YornWar.settle(Y, id, side)
		else: YornWar.take(Y, id, side)
		_band = {}; _band_t = Strikes.roll(B.rest)
	elif g.time > float(_band.until) or not y.holds.built.has(id) or Y.o[id].own == side:   # they give up
		for u in L: _dismiss(u.get_meta("yu") if u is Enemy else u)
		_band = {}; _band_t = Strikes.roll(B.rest)


## he is no longer needed: he walks off, and is gone once you don't see him
func _dismiss(u: Dictionary) -> void: u.job = "leave"; u.hold = ""; u.cid = -1; u.off = 0.0; u.home = _far_from(u)


## open ground some way off, away from you
func _far_from(u: Dictionary) -> Vector2:
	var best := Vector2(u.x, u.z)
	for i in 4:
		var s = g.shattered.spot(u.x, u.z, 24.0, 40.0, true)
		if s != null and s.distance_to(Vector2(g.player.x, g.player.z)) > best.distance_to(Vector2(g.player.x, g.player.z)): best = s
	return best


# ---------------------------------------------------------------- a crown that is your enemy

## its men near you are monsters like any other, one after another; forgiven, or far from you, they are soldiers again
func _sides() -> void:
	var Y := y.war(); var bad := {}
	for k in YornWar.KS: bad[k] = YornWar.hostile(Y, k)
	var you := Vector2(g.player.x, g.player.z)
	_turned = g.enemies.any(func(e): return is_instance_valid(e) and e.has_meta("ysol"))
	for u in units:
		if not bad[u.side] or u.hop > 0.0 or not (u.job == "hunt" or Vector2(u.x, u.z).distance_to(you) < float(T.foe.near)): continue
		if u.horse != null and u.node != null: _unhorse(u)
		elif g.turn(): _turn_on(u)
		return
	for e in g.enemies:
		if not is_instance_valid(e) or not e.has_meta("ysol") or e.hp <= 0.0: continue
		if e.has_meta("yhunt") and g.left_behind(e.x, e.z): _gone(e); return
		if bad[e.get_meta("ysol")] and (e.has_meta("yhunt") or Vector2(e.x, e.z).distance_to(you) < float(T.foe.back) or (e.aggro and not at_war(e))): continue
		var u: Dictionary = e.get_meta("yu")
		if (_pool.get(u.look, []) as Array).is_empty() and not g.turn(): return
		_turn_back(e, u); return


## what a man of this kind is as a monster: a knight in the soldier's own look, as tall as he, with his weapon's way of fighting
static func as_foe(kind: String, look: String) -> Dictionary:
	var L: Dictionary = PeopleKit.looks[look]; EnemyLook.data().people[look] = L
	var m: Dictionary = DB.MONS.filter(func(q): return q.body == "knight" and str(q.get("el", "")) == "" and not q.get("elder", false) and not q.get("boss", false) and float(q.get("s", 1.0)) <= 1.4)[0].duplicate()
	m.erase("no"); m.merge({"name": L.name, "gmodel": "people:" + look, "gear": YornWar.D().troops.kinds[kind].gear, "s": 1.44 * pow(float(L.height), 2.0)}, true)
	return m


## the same man, in the same place, as a real monster
func _turn_on(u: Dictionary) -> void:
	var K: Dictionary = T.kinds[u.kind]
	var lv := Wild.level_at(u.x, u.z); var f0: int = g.floor_n; g.floor_n = maxi(1, lv)
	var e = g.spawn(as_foe(u.kind, u.look), u.x, u.z); g.floor_n = f0
	e.set_meta("lv", lv); e.set_meta("ysol", u.side); e.set_meta("yu", u); e.set_meta("goals", [])   # (goals: one of a band, they strike by turns)
	if e.look != null: arm(e.look.model, u.look, K.has("bow"))
	g.strikes.ask(e); e.hp = e.max_hp * float(u.hp) / float(u.max); e.yaw = u.yaw; e.gaze = u.yaw; e.home = u.home; e.home_yaw = u.face
	var you := Vector2(g.player.x, g.player.z); var me := Vector2(u.x, u.z)
	e.aggro = u.foe != 0 or u.job == "hunt" or (me.distance_to(you) < float(T.foe.wake) and g.dun.los(u.x, u.z, you.x, you.y))
	if u.job == "band": e.set_meta("goals", [YornWar.at(u.hold)]); e.aggro = true
	if u.job == "hunt": e.set_meta("yhunt", true); e.home = me
	_drop(u)


func _turn_back(e, u: Dictionary) -> void:
	u.x = e.x; u.z = e.z; u.yaw = e.yaw; u.hp = u.max * clampf(e.hp / e.max_hp, 0.05, 1.0); u.foe = 0; u.hit = 0.0; u.swing = 0.0; u.see = 0.0; u.way = PackedVector2Array()
	units.append(u); by[u.id] = u
	if u.job == "hunt": _dismiss(u)
	var L: Array = _pool.get(u.look, [])
	_wear(u, L.pop_back() if not L.is_empty() else _body(u)); _gone(e)


func _gone(e) -> void: g.strikes.stop(e); g.enemies.erase(e); e.queue_free()


## Game.kill: one of them that you fought is dead
func on_kill(e) -> void:
	if not e.has_meta("ysol"): return
	YornWar.add_standing(y.war(), e.get_meta("ysol"), int(YornWar.D().standing.kill)); _off(e)


func _off(e) -> void:
	var u: Dictionary = e.get_meta("yu")
	if u.job == "post": _lost(u.hold)


## a crown that is your enemy sends three after you, now. False: it isn't, you're in a safe place, three are after you already, or
## there is no ground out of your sight for them to come from
func hunt(side: String) -> bool:
	var p = g.player; var n := int(YornWar.D().standing.hunters)
	if not YornWar.hostile(y.war(), side) or not y.in_land or SafeZone.near(g, p.x, p.z) or room() < n or not _men(func(u): return u.job == "hunt").is_empty(): return false
	var W := _road(Vector2(p.x, p.z), T.hunt.from)
	if W.size() < 2: return false
	for i in n:
		var q := W[0] + Vector2.from_angle(i * TAU / n) * 0.9
		_man(side, q if _free(q) else W[0], "hunt")
	_say("hunt", side)
	return true


func _hunting(dt: float) -> void:
	if not y.in_land: return
	var own: String = y.war().o[YornWar.hold_near(g.player.x, g.player.z)].own
	if own == "" or not YornWar.hostile(y.war(), own): return
	_hunt_t -= dt
	if _hunt_t <= 0.0: _hunt_t = Strikes.roll(T.hunt.every) if hunt(own) else 5.0


# ---------------------------------------------------------------- two who walk with you

func _walkers() -> void:
	var Y := y.war(); var L := units.filter(func(u): return u.job == "escort"); var you := Vector2(g.player.x, g.player.z); var E: Dictionary = T.escort
	var ok: bool = Y.sworn != "" and YornWar.standing(Y, Y.sworn) >= int(E.st) and y.in_land
	for u in L:
		if not ok or u.side != Y.sworn: _dismiss(u)
		elif Vector2(u.x, u.z).distance_to(you) > 34.0 and not _seen(u.x, u.z) and not SafeZone.near(g, you.x, you.y):   # you rode off: they have run after you
			var q: Vector2 = g.behind(9.0); u.x = q.x; u.z = q.y; u.way = PackedVector2Array()
	if not ok or L.size() >= int(E.n) or room() < 1: return
	if _ladder != Vector2.INF:   # up the ladder again: there they are
		var here := _ladder.distance_to(you) < 14.0; _ladder = Vector2.INF
		if here:
			for i in int(E.n): _join(g.behind(2.2 + i), i)
			return
	_esc_t -= 0.5
	if _esc_t > 0.0 or g.mind.fight_t > 0.0 or SafeZone.near(g, you.x, you.y): return
	_esc_t = float(E.back)
	for i in range(L.size(), int(E.n)): _join(g.behind(12.0 + i), i)
	if L.is_empty(): _say("escort", Y.sworn)


func _join(q: Vector2, i: int) -> void: _man(y.war().sworn, q, "escort").off = 1.4 if i % 2 else -1.4


# ---------------------------------------------------------------- round a cocoon

## there is a cocoon near you: some men of each crown stand round it, and fight each other over it (part E asks; again and again is fine)
func gather(cid: int, x: float, z: float, stage: int) -> void:
	if not _claims.has(cid): _claims[cid] = {"at": Vector2(x, z), "again": {}}
	_claims[cid].n = clampi(1 + stage, int(T.claim.n[0]), int(T.claim.n[1]))


## it is over: whoever is left walks off
func disperse(cid: int) -> void:
	_claims.erase(cid)
	for u in _men(func(v): return v.cid == cid): _dismiss(u.get_meta("yu") if u is Enemy else u)


func _claiming() -> void:
	for cid in _claims.keys():
		var C: Dictionary = _claims[cid]; var at: Vector2 = C.at; var d := at.distance_to(Vector2(g.player.x, g.player.z))
		if d > 220.0: _claims.erase(cid)
		if d > float(T.band.near): continue
		for i in 2:
			var side: String = YornWar.KS[i]
			if not _men(func(u): return u.cid == cid and u.side == side).is_empty(): C.again[side] = g.time + Strikes.roll(T.claim.again); continue
			if g.time < float(C.again.get(side, 0.0)) or room() < C.n: continue
			var a: float = float(cid) + i * PI; var W := PackedVector2Array()
			if _seen(at.x, at.y): W = _road(at, T.band.from)
			if _seen(at.x, at.y) and W.size() < 2: return   # (nowhere to come from: again in a moment)
			for k in int(C.n):
				var h := at + Vector2.from_angle(a + (k - (C.n - 1) * 0.5) * 0.45) * Strikes.roll(T.claim.ring)
				if g.dun.collide(h.x, h.y, 0.35): h = at + (h - at) * 0.7
				var q := h if W.is_empty() else W[0] + Vector2.from_angle(k * 2.0) * 0.8
				if not _free(q): q = at if W.is_empty() else W[0]
				var u := _man(side, q, "claim", "", h)
				u.cid = cid; u.way = W.duplicate(); u.face = atan2(at.x - h.x, at.y - h.y); u.yaw = u.face
			return
