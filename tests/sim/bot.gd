class_name SimBot
extends Node
## One simulated player (owner, 23 Dec 2026: "run 20 simulations at the same time playing through this game"). It plays through
## the game's own input: real key and mouse events, the view turned at a person's speed, buttons clicked where they are drawn.
## It knows what a person can know: foes in sight, warnings, the prompt, the tracker, the map. Whatever happens to it is
## written to a file, a line of JSON each (note; most of it by watch.gd by itself), for tools/sim/report.py.
## A route (tests/sim/routes.gd) tells it where to go and what to try; everything that takes time is awaited. way.gd finds the way.
##   hands     press, hold, let_go, click, mouse_ev      view    face, look_at
##   walking   go, go_to, find                           pages   page, labels, pick, close, use, talk, gear_up, spend
##   doing     fight, clear, loot, explore, rest

const TURN := 7.0            # the fastest it turns its head (radians a second)
const ROLL := 0.42           # how long nothing can touch you in a roll (Player.try_dash)

var g                        # the Game node
var p: Player                # you
var rng := RandomNumberGenerator.new()
var now := 0.0               # seconds of game time since the run began
var route := ""
## the kind of player: the weapon it likes, seconds before it answers a warning, how often it rolls in time, how much it
## takes along, the share of health at which it drinks, whether it runs when it loses, how much it looks about
var style := {"kind": "sword", "react": 0.3, "dodge": 0.6, "greed": 0.6, "drink": 0.4, "care": 0.6, "look": 0.5}
var why := ""                # why the last go() or the like came to nothing
var dead_now := false        # true from the moment you die until the route clears it (`dead_now = false`)
var doing := ""              # what it is about, in words (for the log)
var prompt := ""             # the "[G] ..." line on the screen now
var out: FileAccess = null
var ended := false
var way: SimWay
var watch: SimWatch
var visits := 0              # goes up each time the ground under you is another (a floor, the town, a cave)
var _w := ""


func setup(game, name_: String, seed_: int, path: String) -> void:
	g = game; p = g.player; route = name_
	rng.seed = seed_
	if path != "": out = FileAccess.open(path, FileAccess.WRITE)
	process_priority = 1500   # after the game's own frame
	way = SimWay.new(self)
	watch = SimWatch.new(self)


var used := 0               # microseconds of its own ticks, all together (what watching costs)
func _process(dt: float) -> void:
	if g == null or ended: return
	var t0 := Time.get_ticks_usec()
	dt = minf(dt, 0.05)
	now += dt
	var w := _where()
	if w != _w: _w = w; visits += 1
	_eyes()
	_turn_tick(dt)
	watch.tick(dt)
	used += Time.get_ticks_usec() - t0


## which ground you stand on: another word for each floor, cave and hall
func _where() -> String:
	if g.in_title: return "title"
	if g.in_town: return "town:" + str(g.town.inside)
	if g.in_cave: return "cave:%s:%s" % [g.cave.get("gate", g.cave.get("st", g.cave.get("x"))), g.cave.get("fl", 0)]
	return "wild" if g.in_wild else "floor:%d" % g.floor_n


func world() -> String: return "%s#%d" % [_w, visits]
## nothing more to be done here: you died, or the run is over
func gone() -> bool:
	# a loop that never gives the game a frame would hold it up for good: say where it is, and let it go
	if Engine.get_process_frames() != _asked_f: _asked_f = Engine.get_process_frames(); _asked = 0
	_asked += 1
	if _asked > 3000:
		if _asked == 3001: note("error", "a loop without a frame: " + " < ".join(Engine.capture_script_backtraces().map(func(t): return t.format()).slice(0, 1)))
		return true
	return dead_now or ended or p.hp <= 0.0
var _asked := 0
var _asked_f := 0


# ---------------------------------------------------------------- writing down

var tally := {}   # how many lines of each kind
var low := 1.0    # the smallest share of its health since the last line (watch.gd)
func note(kind: String, words: String, more := {}) -> void:
	tally[kind] = int(tally.get(kind, 0)) + 1
	var d := {"t": snappedf(now, 0.01), "kind": kind, "words": words, "x": snappedf(p.x, 0.1), "z": snappedf(p.z, 0.1), "place": place(), "floor": int(g.floor_n),
		"lv": int(Skills.sk(g).get("L", 1)) if g.prog is Dictionary else 0, "hp": snappedf(p.hp, 0.1), "low": snappedf(low, 0.01), "coins": int(p.coins)}
	low = 1.0
	d.merge(more, true)
	if out != null: out.store_line(JSON.stringify(d)); out.flush()


## where you are, in the words the HUD has for it
func place() -> String:
	if g.in_title: return "title"
	if g.in_town: return "Aldmoor: " + str(g.town.place_name(p.x, p.z))
	if g.in_cave:
		if g.cave.has("gate"): return "a Rank %s gate (%s)" % [g.gates.inside.get("rank", "?"), g.gates.inside.get("theme", "?")]
		if g.cave.has("st"): return "%s, floor %d" % [(Structs.by.get(g.cave.st, {}) as Dictionary).get("name", "a ruin"), int(g.cave.get("fl", 0)) + 1]
		return "a cave"
	if g.in_wild:
		if g.realm_world.in_realm != "": return "Kingdom of " + str(Realms.K[g.realm_world.in_realm].name)
		var T = g.roads.town_at(p.x, p.z, 24.0)
		if T != null: return str(T.name)
		var R: Dictionary = g.structs.here(p.x, p.z)
		if not R.is_empty(): return str(R.name)
		var H: Array = g.yorn.place()
		if not H.is_empty(): return str(H[0])
		return "outside Aldmoor's gate" if Aldmoor.in_ward(g, p.x, p.z) else str(Wild.WNAME[Wild.land_at(p.x, p.z)]) + (", down in the chasms" if Wild.deep else "")
	return "Depths %d" % g.floor_n


# ---------------------------------------------------------------- hands

func frames(n: int) -> void:
	for i in n: await get_tree().process_frame


func wait(s: float) -> void:
	var t := now + s
	while now < t and not ended: await get_tree().process_frame


func key_ev(k: Key, down: bool) -> void:
	var e := InputEventKey.new(); e.keycode = k; e.physical_keycode = k; e.pressed = down
	Input.parse_input_event(e)


var _held := {}
## hold a key down or let it go (only what changes is sent)
func hold(k: Key, down: bool) -> void:
	if bool(_held.get(k, false)) == down: return
	_held[k] = down
	key_ev(k, down)


func let_go() -> void:
	for k in _held:
		if _held[k]: key_ev(k, false)
	_held = {}


## press a key for a moment. key: a Key, or its name ("G", "Space", "Escape")
func press(k, hold_s := 0.06) -> void:
	var c: Key = k if k is int else OS.find_keycode_from_string(str(k))
	key_ev(c, true); await wait(hold_s)
	key_ev(c, false); await frames(2)


func mouse_ev(b: int, down: bool, at := Vector2.INF) -> void:
	if at != Vector2.INF and down:   # the pointer goes there first
		var m := InputEventMouseMotion.new(); m.position = at; m.global_position = at
		Input.parse_input_event(m)
	var e := InputEventMouseButton.new()
	if at == Vector2.INF: at = Vector2(get_window().size) / 2.0
	e.button_index = b as MouseButton; e.pressed = down; e.position = at; e.global_position = at
	Input.parse_input_event(e)


## a mouse button, while you play
func click(button := 1, hold_s := 0.05) -> void:
	mouse_ev(button, true); await wait(hold_s)
	mouse_ev(button, false); await frames(1)


## the game holds the mouse (it can't without a window: then the view is turned and a roll begun by hand)
func captured() -> bool: return Input.mouse_mode == Input.MOUSE_MODE_CAPTURED


## "Click to play": the game has let go of the mouse with no page open
func _awake() -> void:
	if DisplayServer.get_name() != "headless" and not captured() and page() == "": await click()


# ---------------------------------------------------------------- the view

var _want_yaw := 0.0
var _want_pitch := 0.0
var _aiming := false


func _turn_tick(dt: float) -> void:
	if not _aiming or page() != "": return
	var k := 1.0 - exp(-13.0 * dt)   # quick at first, then settling
	var dy := clampf(wrapf(_want_yaw - p.yaw, -PI, PI) * k, -TURN * dt, TURN * dt)
	var dp := clampf((_want_pitch - p.pitch) * k, -TURN * dt, TURN * dt)
	if absf(dy) + absf(dp) < 0.0004: return
	if captured():
		var e := InputEventMouseMotion.new()
		e.relative = Vector2(-dy, -dp * (-1.0 if p.invert_y else 1.0)) / p.sens; e.screen_relative = e.relative
		e.position = Vector2(get_window().size) / 2.0; e.global_position = e.position
		Input.parse_input_event(e)
	else: p.yaw += dy; p.pitch += dp


func face(x: float, z: float, pitch := 0.0) -> void:
	_want_yaw = atan2(-(x - p.x), -(z - p.z)); _want_pitch = clampf(pitch, -1.2, 1.2); _aiming = true


func off_yaw() -> float: return absf(wrapf(_want_yaw - p.yaw, -PI, PI))


## turn until you look at a point
func look_at(x: float, y: float, z: float) -> void:
	face(x, z, atan2(y - p.position.y, maxf(0.1, dist(x, z))))
	var t := now + 2.0
	while off_yaw() > 0.05 and now < t and not ended: await get_tree().process_frame


# ---------------------------------------------------------------- walking

func dist(x: float, z: float) -> float: return Vector2(x - p.x, z - p.z).length()


## walk to a place the way a person does. o: {"room": a Rect2 to stand in (a shop's), "fight": false (don't stop for foes),
## "until": a Callable (enough once it is true), "run": false (never sprint), "what": what for, in words}
func go(x: float, z: float, reach := 1.3, o := {}) -> bool:
	why = ""
	var to := Vector2(x, z); var w0 := world(); var t0 := now; var d0 := dist(x, z)
	var R := {"path": PackedVector2Array(), "whole": true, "leg": false}; var i := 0; var fails := 0
	var at := Vector2(p.x, p.z); var at_t := now; var tried := 0
	doing = o.get("what", "walking to %.0f, %.0f" % [x, z])
	while true:
		await get_tree().process_frame   # one frame each time round, whatever happens below
		if gone(): why = "died" if not ended else "the run is over"; let_go(); return false
		if world() != w0: let_go(); why = "it is somewhere else now"; return at.distance_to(to) < 4.0
		if page() != "": await close(); at_t = now
		if DisplayServer.get_name() != "headless" and not captured(): await _awake()
		if g.transport.busy(): let_go(); await wait(0.5); at_t = now; continue
		var me := Vector2(p.x, p.z); var d := me.distance_to(to)
		if d <= reach and (reach < 0.9 or way.sees(me, to)): let_go(); return true
		if o.has("until") and o.until.call(): let_go(); return true
		if fails > 2: why = "there is no way there"; break
		if now - t0 > maxf(75.0, d0 * 1.6): why = "it took too long"; break
		if o.get("fight", true):
			var e = _threat()
			if e != null:
				let_go()
				if await _meet(e) == "died": why = "died"; return false
				R.path = PackedVector2Array(); at_t = now; tried = 0; continue
		if R.path.is_empty():
			if not R.leg: hold(KEY_W, false)   # (across country it walks on while it thinks)
			var down: bool = int(x) == g.dun.stairs.get("cx", -1) and int(z) == g.dun.stairs.get("cz", -1)
			if way.stairs != down: way.stairs = down; way.fresh(true)
			R = await _plan(me, to, maxf(0.35, reach - minf(0.3, reach * 0.2)), o.get("room", Rect2())); i = 0
			if R.path.is_empty() or (not R.whole and R.path[-1].distance_to(to) > d - 0.6):   # no nearer than here
				fails += 1; R.path = PackedVector2Array(); way.fresh(true); _long = PackedVector2Array()
				await wait(0.4)
			continue
		var path: PackedVector2Array = R.path
		# the farthest point of the way that can be walked to in a straight line
		for k in [16, 9, 5, 3, 2, 1, 0]:
			var n := mini(i + k, path.size() - 1)
			if way.clear(me, path[n]): i = n; break
		if me.distance_to(path[i]) < 0.35 and i + 1 < path.size(): i += 1   # (on to the next step, though something stands there: see below)
		var q := path[i]
		if me.distance_to(q) > 3.0 and not way.clear(me, q): R.path = PackedVector2Array(); continue   # pushed off it
		_shut = _shut + get_process_delta_time() if way.door(q) and me.distance_to(q) < 2.0 else 0.0
		if _shut > 2.0 and watch.once("door %s %s" % [world(), q.floor()]): note("shut_out", "the hall's doors stay shut though it walks against them")   # (they open from outside, in a third of a second)
		if me.distance_to(path[-1]) < (2.0 if R.leg else minf(0.4, reach * 0.4)):   # the end of the way
			if R.leg: R.path = PackedVector2Array(); continue
			if R.whole and d <= reach + 0.25: let_go(); return true   # as near as one gets, with something standing between
			if R.whole and way.clear(me, to): q = to   # the last step, up to the thing itself
			else: fails += 1; R.path = PackedVector2Array(); continue
		face(q.x, q.y)
		hold(KEY_W, off_yaw() < 0.9)
		_sprint(d, o)
		if me.distance_to(at) > 0.6: at = me; at_t = now; tried = 0
		elif not _held.get(KEY_W, false): at_t = maxf(at_t, now - 1.0)
		elif now - at_t > 6.0:   # moves its legs and gets nowhere
			let_go(); fails += 1
			note("stuck", "%.1f m from where it wants to go, for 6 s (%s)" % [d, doing], {"to": [x, z], "map": way.picture(me, path, to), "fails": fails})
			way.shut(me, q)
			R.path = PackedVector2Array(); at_t = now; tried = 0
		elif now - at_t > 1.2 + tried * 1.1:
			tried += 1
			if tried % 2 == 1: await press(KEY_SPACE, 0.1)
			else:   # a step aside
				var k: Key = KEY_A if rng.randf() < 0.5 else KEY_D
				hold(KEY_W, false); hold(k, true); await wait(0.4); hold(k, false)
				R.path = PackedVector2Array()
	let_go()
	note("gave_up", "%s: %s (still %.1f m off)" % [doing, why, dist(x, z)], {"to": [x, z], "map": way.picture(Vector2(p.x, p.z), R.path, to), "secs": snappedf(now - t0, 0.1)})
	return false


## sprints when it is far, and keeps some breath for a fight
func _sprint(d: float, o: Dictionary) -> void:
	var share := p.stam / maxf(1.0, p.stam_max())
	var on: bool = _held.get(KEY_CTRL, false)
	if p.swim or p.exh or off_yaw() > 0.6 or not o.get("run", true) or g.mounts.riding(): on = false
	elif o.get("flee", false): on = share > (0.08 if on else 0.25)
	elif on: on = share > (0.12 if g.in_town else 0.35) and d > 3.0
	else: on = d > 8.0 and share > 0.9
	hold(KEY_CTRL, on)


var _long := PackedVector2Array()   # a long way over country, in broad strokes
var _long_to := Vector2.INF
var _long_t := 0.0
var _shut := 0.0           # how long it has walked against a lord's shut door
## the way there: {"path", "whole", "leg": only the next piece of a long way}. A long way is laid out in broad strokes over
## what is known of the land, and laid out again now and then, as more of it comes into view
func _plan(me: Vector2, to: Vector2, reach: float, room: Rect2) -> Dictionary:
	if g.in_wild and me.distance_to(to) > 40.0:
		for again in 2:
			if _long_to != to or _long.is_empty() or again == 1 or now - _long_t > 25.0:
				_long = (await way.find(me, to, 4.0, 6000, true)).path; _long_to = to; _long_t = now
			var j := -1; var bd := 14.0
			for k in _long.size():
				if _long[k].distance_to(me) < bd: bd = _long[k].distance_to(me); j = k
			if j < 0: continue
			var mid := _long[-1]
			for k in range(j, _long.size()):
				if _long[k].distance_to(me) > 24.0: mid = _long[k]; break
			if mid.distance_to(me) < 6.0: continue   # it has walked all there was of it
			var L: Dictionary = await way.find(me, mid, 2.5, 5000)
			if not L.whole: way.shut_big(mid); _long = PackedVector2Array()   # not that way: the next time round it
			if L.path.size() > 4: L.whole = true; L.leg = true; return L
	var R: Dictionary = await way.find(me, to, reach, 9000, false, room)
	R.leg = false
	return R


## walk to a place or thing the game has a name for: a station's key ("shop", "door:kings", "gate"), a person, "down", "up" or
## "elevator", "vault", a town, a kingdom, a coach post ("post:<id>"), a ruin, "aldmoor", or "goal" (what the tracker says)
func go_to(what: String) -> bool:
	why = ""
	if what == "down" and g.in_depths(): return await _down()
	for i in 5:
		var S = _find(what)
		if S == null: why = "nobody knows where %s is" % what; note("lost", why); return false
		var ok: bool = await go(S.x, S.z, S.r, {"room": S.get("room", Rect2())})
		doing = "at " + what
		if ok and S.has("face"): face(S.face.x, S.face.y); await wait(0.25)
		if ok and S.get("moves", false) and dist(_find(what).x, _find(what).z) > 2.4: continue   # they have walked on
		return ok
	return false


## where a place or thing is, or null
func find(what: String):
	var S = _find(what)
	return Vector2(S.x, S.z) if S != null else null


## ... with how near to go (r), what to look at (face), the room to stand in, and whether it walks about
func _find(what: String):
	var low := what.to_lower()
	if low in ["up", "elevator", "vault", "chest"]:
		for q in g.pickups:
			if q.kind == ("elevator" if low == "up" else low): return {"x": q.x, "z": q.z, "r": 1.2, "face": Vector2(q.x, q.z)}
	if low == "down" and g.dun.stairs.has("cx"): return {"x": g.dun.stairs.cx + 0.5, "z": g.dun.stairs.cz + 0.5, "r": 0.4}
	if low == "goal": return _goal()
	var hits: Array = []
	for own in ([g.town] if g.in_town else ([g.structs, g.roads, g.realm_world, g.places, g.yorn] if g.in_wild else [])):
		hits.append_array(own.stations.filter(func(s): return str(s.key) == what or str(s.get("n", "")).to_lower() == low))
	if not hits.is_empty():   # (several towns have an inn: the nearest)
		var s: Dictionary = hits.reduce(func(a, b): return a if dist(a.x, a.z) <= dist(b.x, b.z) else b)
		var S := {"x": s.x, "z": s.z, "r": 1.0, "face": Vector2(s.x, s.z)}
		var nd = s.get("node")
		if nd is Node3D and is_instance_valid(nd) and nd.is_inside_tree(): S.face = Vector2(nd.global_position.x, nd.global_position.z)
		if s.get("room") is Rect2: S.room = s.room
		return S
	for f in g.people.list:
		if f.vis and low in str(f.name).to_lower(): return {"x": f.x, "z": f.z, "r": 1.7, "face": Vector2(f.x, f.z), "moves": true}
	if g.in_town:
		var at = AldmoorMap.SPOT.get(what)
		if at is Vector2: return {"x": at.x, "z": at.y, "r": 1.2}
		return null
	if not g.in_wild: return null
	if low in ["aldmoor", "home", "enter aldmoor"]: return {"x": g.wild.gate.x, "z": g.wild.gate.y, "r": 1.8}
	for L in [Realms.towns, Realms.K.values(), g.structs.list]:
		for T in L:
			if str(T.get("id", "")) == what or str(T.get("name", T.get("n", ""))).to_lower() == low: return {"x": T.x, "z": T.z, "r": 6.0}
	for s in g.transport.posts:
		if low == "post:" + str(s.id) or low == str(s.n).to_lower(): return {"x": s.x, "z": s.z, "r": 1.6}
	for s in g.transport.spots:
		if str(s.key) == what or str(s.n).to_lower() == low: return {"x": s.x, "z": s.z, "r": 1.6}
	for q in g.gates.open_gates():
		if low == "gate:" + str(q.id): return {"x": q.x, "z": q.z, "r": 2.2}
	return null


## what the quest tracker names: a person or a station of the town whose name is in its lines
func _goal():
	for L in g.story.lines():
		var s := str(L[1])
		if "floor" in s.to_lower() and g.in_town: return _find("stairs")
		for st in (g.town.stations if g.in_town else []):
			var n := str(st.get("n", ""))
			if n.length() > 3 and n.to_lower() in s.to_lower() or (st.key == "king" and "King" in s) or (st.key == "bank" and "Treasury" in s): return _find(str(st.key))
	return null


var _bar := {}      # corners not to try again on this floor
var _bar_w := ""
## one look round the next corner of a floor nobody has seen yet. False when there is none left
func _corner() -> bool:
	if _bar_w != world(): _bar = {}; _bar_w = world()
	var e = await way.edge(_bar)
	if e == null: return false
	var c := Vector2i(int(e.x), int(e.y)); var N: int = g.dun.N; var w0 := world()
	var known := func() -> bool:   # it has been seen from afar
		for o in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var q: Vector2i = c + o
			if q.x >= 0 and q.y >= 0 and q.x < N and q.y < N and not g.dun.tile_wall(q.x, q.y) and not g.dun.seen[q.y * N + q.x]: return false
		return true
	await go(e.x, e.y, 0.7, {"until": known})
	await frames(3)   # (the game marks what you see once a frame)
	if world() == w0 and not known.call(): _bar[c] = true
	doing = "looking about"
	return true


## find the stairs down and take them: looks round corners until it has seen them; what seals them has to fall first
func _down() -> bool:
	var n: int = g.floor_n; var t := now; var misses := 0; var w0 := world()
	while world() == w0:
		await get_tree().process_frame
		if gone(): why = "died"; return false
		if now - t > 480.0: why = "8 minutes and still no way down"; note("lost", why); return false
		doing = "looking for the stairs down"
		var s: Dictionary = g.dun.stairs; var N: int = g.dun.N
		if g.stairs_sealed and is_instance_valid(g.guard) and g.guard.hp > 0.0 and g.dun.seen[int(g.guard.z) * N + int(g.guard.x)]:
			if g.guard.dormant: await go(g.guard.x, g.guard.z, 3.0)
			if is_instance_valid(g.guard) and not gone() and world() == w0: await fight(g.guard, 300.0)
			misses += 1
			if misses > 6: why = "the stairs stay sealed"; return false
		elif s.has("cx") and not g.stairs_sealed and (g.dun.seen[int(s.cz) * N + int(s.cx)] or misses > 0):
			var ok := await go(s.cx + 0.5, s.cz + 0.5, 0.35)
			if world() != w0: break
			if not ok:
				misses += 1
				if misses > 2: why = "can't get to the stairs: " + why; return false
			await wait(1.0)
			if world() == w0 and not gone(): misses += 1
		elif await _corner():
			if world() == w0 and not gone(): await loot(2.0 + 7.0 * float(style.greed) * float(style.look))   # what lies by the way
		else:
			if s.has("cx") and not g.stairs_sealed: misses += 1
			else: why = "all of it seen, and the stairs are still sealed"; note("lost", why); return false
	return g.in_depths() and g.floor_n > n


# ---------------------------------------------------------------- pages

## the page that is open now ("" while you play)
func page() -> String:
	if g.in_title: return "lounge" if g.lounge.visible else "title"
	if g.settings_ui.busy(): return "settings"
	if g.talk_ui.visible: return "intro" if g.talk_ui.intro_box.visible else "talk"
	for k in ["inv", "stations", "elev_ui", "craft", "forge_ui", "realm_ui", "book", "worldmap"]:
		if g.get(k).visible: return k
	if g.net_ui.busy(): return "net"
	if g.people.lounge != null: return "lef_lounge"
	if g.pages and g.pages.on: return "story"
	return ""


var _words: Array = []    # the words on the buttons of the open page, as last drawn: [Rect2, words]
var _seen_n := 0
var hud_words := PackedStringArray()   # every text the HUD shows, as last read
## reads the screen: while `debug` is on UIKit writes down what is drawn: the words of the buttons on a page, and (every fifth
## frame) the texts of the HUD, with them the prompt
func _eyes() -> void:
	var pg := page()
	if not UIKit.fits.is_empty():
		_words = UIKit.fits.map(func(f): return [f.r, str(f.s).trim_suffix(" (cut)")])
		UIKit.fits = []
	elif pg == "": _words = []
	watch.clash(UIKit.clashes, UIKit.spills, pg)
	UIKit.clashes = []; UIKit.spills = []
	var id: int = g.hud.get_instance_id()
	_seen_n += 1
	if pg != "": prompt = ""
	elif _seen_n % 5 == 1:
		hud_words = PackedStringArray(UIKit._seen.get(id, []).filter(func(e): return e.what == "text").map(func(e): return str(e.s)))
		var key := "[%s] " % Final.key_name("use")
		prompt = ""
		for s in hud_words:
			if s.begins_with(key): prompt = s
	if _seen_n % 5 == 0: UIKit._seen[id] = []
	else: UIKit._seen.erase(id)
	UIKit.debug = pg != "" or _seen_n % 5 == 0


## what can be clicked on the open page: [{"s": its words, "at": where on the screen, "act": what it does, "arg"}]
func labels() -> Array:
	var L: Array = []
	var k := float(get_window().content_scale_factor)
	for c in _controls(g):
		if c is BaseButton:
			if not c.disabled: L.append({"s": str(c.get("text")), "at": c.get_global_rect().get_center() * k, "act": ""})
		elif c.get("buttons") is Array:
			for q in c.buttons:
				if not q.get("on", true): continue
				var r: Rect2 = UIKit.to_screen(c, q.rect) if c == g.stations else c.get_global_transform() * q.rect   # (the others keep it as it lands on them; a low screen draws the whole creator smaller)
				L.append({"s": _word(c, q, r), "at": r.get_center() * k, "act": str(q.get("act", q.get("f", ""))), "arg": q.get("arg")})
	return L


func _word(c: Control, q: Dictionary, r: Rect2) -> String:
	var L: Array = _words.filter(func(f): return f[0] == q.rect or UIKit.to_screen(c, f[0]).is_equal_approx(r)).map(func(f): return f[1])
	if L.is_empty():   # a row or a picture with its words written on it
		L = UIKit._seen.get(c.get_instance_id(), []).filter(func(e): return e.what == "text" and r.has_point(e.r.get_center())).map(func(e): return str(e.s))
	var n: Array = []
	for s in L:
		if not s in n: n.append(s)
	return " ".join(n) if not n.is_empty() else str(q.get("act", q.get("f", "")))


func _controls(n: Node, L: Array = []) -> Array:
	for c in n.get_children():
		if c is Control:
			if not c.visible: continue
			L.append(c)
		elif not c is CanvasLayer or not c.visible: continue
		_controls(c, L)
	return L


## click the button with these words, or the first that holds them
func pick(words: String) -> bool:
	var L := labels(); var low := words.to_lower()
	for whole in [true, false]:
		for q in L:
			var s := str(q.s).to_lower()
			if s == low or (not whole and low in s):
				await _click_on(q); return true
	why = "no button '%s'" % words
	return false


## click a button by what it does (its act), for pages whose labels can't be read
func press_act(act: String) -> bool:
	for q in labels():
		if q.act == act: await _click_on(q); return true
	why = "no button for '%s'" % act
	return false


func _click_on(q: Dictionary) -> void:
	watch.did("clicked '%s'" % q.s)
	mouse_ev(1, true, q.at); await wait(0.06); mouse_ev(1, false, q.at); await frames(4)


## close what is open, the way a player does
func close() -> void:
	let_go()
	for i in 12:
		var pg := page()
		if pg in ["", "title", "lounge"]: return
		await press(KEY_ENTER if pg == "intro" else KEY_ESCAPE); await wait(0.15)
	note("no_close", "Esc does not close '%s'" % page())


## press the use key for the prompt that is showing (true when there was one)
func use() -> bool:
	let_go()
	await _awake()
	var t := now + 1.2
	while prompt == "" and now < t and not ended and page() == "": await get_tree().process_frame
	var had := prompt
	if had == "": why = "no prompt here"; note("no_prompt", "pressed G at %s and nothing was offered" % (doing if doing != "" else "nothing"))
	else: note("use", had)
	await press(KEY_G); await frames(3)
	return had != ""


## walk up to somebody ("" = whoever is here) and talk
func talk(who: String) -> bool:
	if who != "" and not await go_to(who): return false
	let_go()
	var q = g.talk_target()
	if q == null: why = "nobody to talk to"; note("no_prompt", "pressed T and nobody was there (%s)" % who)
	else: note("use", "[T] talk to " + str(q.name))
	await press(KEY_T); await wait(0.3)
	return page() in ["talk", "intro"]


# ---------------------------------------------------------------- fighting

## foes you can see within r, the nearest first; a spawner (the crack in a wall they come out of) before what is as near
func foes(r: float) -> Array:
	var L: Array = g.enemies.filter(func(e): return _alive(e) and not e.sub and dist(e.x, e.z) < r and way.sees(Vector2(p.x, p.z), Vector2(e.x, e.z)))
	var far := func(e) -> float: return dist(e.x, e.z) - (3.0 if e.ai == "spawner" else 0.0)
	L.sort_custom(func(a, b): return far.call(a) < far.call(b))
	return L


static func _alive(e) -> bool: return e != null and is_instance_valid(e) and e.hp > 0.0 and not e.dormant


var _skip := {}    # foe -> until when it is left alone (out of reach, or run from)
## who has to be dealt with on the way: near, or the one that just hurt you
func _threat():
	for e in foes(8.0):
		if float(_skip.get(e.get_instance_id(), 0.0)) > now: continue
		if dist(e.x, e.z) < (7.0 if e.ai == "spawner" else (4.5 if e.aggro or not g.in_wild else 2.5)): return e
	var h = watch.hurt_by
	if now - watch.hurt_t < 1.0 and _alive(h) and not h.sub and float(_skip.get(h.get_instance_id(), 0.0)) < now and dist(h.x, h.z) < 16.0: return h
	return null


## met on the way: fights it, or runs on, by how careful it is
func _meet(e) -> String:
	var id: int = e.get_instance_id()
	if g.in_wild and p.hp < p.max_hp * 0.7 and rng.randf() < float(style.care) * 0.5:
		_skip[id] = now + 12.0; watch.did("runs on from %s" % e.m.name); return "fled"
	var was := doing
	var r := await fight(e, 90.0)
	if r != "won" and is_instance_id_valid(id): _skip[id] = now + (20.0 if r in ["lost sight", "too long"] else 8.0)
	doing = was
	return r


## the weapon in hand, or null (bare hands)
func _weapon(): return p.hand(p.cur) if p.cur < p.weapons.size() else p.right()


const FAR := {"bolt": 7.0, "bow": 9.0, "spear": 7.0, "beam": 6.0, "scatter": 4.0, "boomerang": 5.0, "shuriken": 6.0, "chain": 5.0, "siphon": 4.0, "flask": 5.0, "meteor": 6.0, "nova": 2.2, "aura": 1.8, "orbit": 1.8}
## how near it wants to be to strike, and whether it shoots: [metres from its skin, shoots]
func _want() -> Array:
	var w = _weapon()
	var pat: String = "fist" if w == null or w.get("fist", false) else str(w.get("pat", "slash"))
	if FAR.has(pat): return [FAR[pat], true]
	return [float(Final.REACH.get(pat, Final.REACH.slash)[0]) * (p.w_area(w) if w != null else 1.0), false]


## fight this foe: "won", "died", "fled", "lost sight" or "too long"
func fight(e, limit := 120.0) -> String:
	if not is_instance_valid(e) or e.hp <= 0.0: return "won"
	var t0 := now; var w0 := world(); var seen_t := now; var last := Vector2(e.x, e.z)
	var circle := KEY_A if rng.randf() < 0.5 else KEY_D; var circle_t := now + rng.randf_range(0.8, 2.0)
	var fled := rng.randf() < float(style.care)      # the kind to run when it goes badly
	var thirst := 0.0; var click_t := 0.0; var off_t := now + 0.5; var trick_t := now + 1.5; var near_t := now; var nd := INF
	doing = "fighting " + str(e.m.name)
	watch.met(e)
	if style.kind == "fist" and p.hot[p.hsel] != null and null in p.hot: await _hand(p.hot.find(null))   # what it picked up went into its fist
	while true:
		await get_tree().process_frame   # one frame each time round
		if gone(): let_go(); return "died"
		if not is_instance_valid(e) or e.hp <= 0.0 or e.sp_disabled: let_go(); return "won"
		if world() != w0: let_go(); return "lost sight"
		if page() != "": await close(); continue
		if now - t0 > limit: let_go(); return "too long"
		if DisplayServer.get_name() != "headless" and not captured(): await _awake()
		var d := dist(e.x, e.z); var W := _want(); var sees := way.sees(Vector2(p.x, p.z), Vector2(e.x, e.z))
		# another one is at your throat
		if d > 4.0 and e.ai != "spawner":
			for q in foes(2.2):
				if q != e and float(_skip.get(q.get_instance_id(), 0.0)) < now:
					var r := await fight(q, 45.0)
					if r != "won": return r
					if not is_instance_valid(e): return "won"
					break
			if not is_instance_valid(e): continue
			d = dist(e.x, e.z)
		# health
		if p.hp < p.max_hp * float(style.drink) and p.potions > 0 and p.pot_cd <= 0.0 and p.drink_t <= 0.0:
			if thirst == 0.0: thirst = now
			if now - thirst > 1.6 or float(style.dodge) < 0.2 or (skin_of(e) > 2.4 and not _coming(1.2)):   # (or it can't get away)
				thirst = 0.0
				note("potion", "drinks at %d%% health" % roundi(p.hp / p.max_hp * 100.0), {"left": p.potions - 1, "near": snappedf(skin_of(e), 0.1)})
				await press(KEY_H); continue
		else: thirst = 0.0
		if fled and not g.stairs_sealed and ((p.hp < p.max_hp * 0.28 and p.potions == 0 and e.hp > e.max_hp * 0.15) or _swamped()):
			await _run(e)
			return "died" if gone() else "fled"
		# what is coming: a roll or a step out of it, in its own time
		if await _dodge(): continue
		if not sees or e.sub or e.under:
			hold(circle, false); hold(KEY_S, false)
			if now - seen_t > 9.0: let_go(); return "lost sight"
			if dist(last.x, last.y) > 1.2 and not e.under:
				var ok := await go(last.x, last.y, 1.0, {"fight": false, "until": _shows.bind(e.get_instance_id(), false)})
				doing = "fighting"
				if not is_instance_valid(e): continue
				if not ok: let_go(); return "lost sight"
				last = Vector2(e.x, e.z)
			continue
		seen_t = now; last = Vector2(e.x, e.z)
		# no mana left for the wand: the next best thing it has, until there is some again
		var w = _weapon(); var mag: bool = w != null and Skills.magic(str(w.get("pat", "")))
		if (mag and p.mana < Skills.mana_cost(g, str(w.pat))) or (not mag and style.kind == "wand" and p.mana > p.mana_max() * 0.7):
			var k := _best(not mag)
			if k >= 0 and k != p.hsel: let_go(); await _hand(k); continue
		# aim: at the middle of its body, a little ahead of it when shooting, never perfectly
		var skin := d - float(e.cr)
		var at := Vector2(e.x, e.z)
		if W[1]: at += e.mdir * e.vel * minf(0.5, d / 16.0)
		var hand := sin(now * 2.1) * 0.03 * d * (1.3 - float(style.dodge))
		at += Vector2(-(at.y - p.z), at.x - p.x).normalized() * hand
		face(at.x, at.y, atan2(e.eye_y(g.time) - 0.1 + Wild.gy(e.x, e.z) - p.position.y, maxf(0.4, d)))
		# feet: up to it, back from it, round it
		var reach: float = W[0]
		var ready: bool = p.wcd[p.cur] <= 0.12 and not p.exh
		var far: bool = thirst == 0.0 and p.drink_t <= 0.0 and skin > (reach if W[1] else reach * 0.8)
		var close_: bool = thirst > 0.0 or p.drink_t > 0.0 or skin < (reach * 0.55 if W[1] else (reach + 0.5 if not ready and p.wcd[p.cur] > 0.45 and float(style.care) > 0.5 else 0.05))
		if d < nd - 0.5 or not far: nd = d; near_t = now
		if far and way.steps(Vector2(p.x - sin(p.yaw) * 0.8, p.z - cos(p.yaw) * 0.8)): near_t = -INF
		if far and now - near_t > 2.5:   # something stands between, or it backs away: by the way round
			near_t = now; nd = INF
			await go(e.x, e.z, reach * 0.8 + e.cr, {"fight": false, "until": _shows.bind(e.get_instance_id(), true)})
			doing = "fighting"; continue
		if not close_ and not far and float(style.dodge) > 0.3 and foes(3.0).size() > 2:   # three or more upon it: it gives ground, so that they stay before it
			close_ = way.clear(Vector2(p.x, p.z), Vector2(p.x + sin(p.yaw), p.z + cos(p.yaw)))
		hold(KEY_W, far); hold(KEY_S, close_ and not far)
		hold(KEY_CTRL, far and skin > reach + 5.0 and p.stam > p.stam_max() * 0.5)
		if now > circle_t: hold(circle, false); circle = KEY_A if circle == KEY_D else KEY_D; circle_t = now + rng.randf_range(0.7, 2.4)
		var side := Vector2(cos(p.yaw), -sin(p.yaw)) * (1.0 if circle == KEY_D else -1.0)   # not into a wall, spikes or down the stairs
		if not far and not way.clear(Vector2(p.x, p.z), Vector2(p.x, p.z) + side * 0.8): hold(circle, false); circle = KEY_A if circle == KEY_D else KEY_D; circle_t = now + 0.8
		hold(circle, not far and float(style.dodge) > 0.1)
		# a blow as the weapon comes ready, if it will reach
		var wait_: bool = float(style.dodge) > 0.35 and _coming(0.35)   # (who knows better doesn't begin a blow as another's falls)
		if ready and not wait_ and now > click_t and off_yaw() < (0.12 if W[1] else 0.35) and (skin < reach * 1.02 or (W[1] and skin < reach + 5.0)):
			click_t = now + 0.06 + rng.randf() * 0.12
			var btn := 2 if p.two_handed() and rng.randf() < 0.3 and p.stam > p.stam_max() * 0.5 else 1   # (the right button: a heavy blow)
			mouse_ev(btn, true); await frames(2); mouse_ev(btn, false)
		elif skin < reach * 0.9 and not W[1] and now > off_t and off_yaw() < 0.35 and (p.weapons.size() > 1 or p.left_free()):   # ... or the other hand
			off_t = now + rng.randf_range(0.4, 1.6)
			mouse_ev(2, true); await frames(2); mouse_ev(2, false)
		elif now > trick_t: trick_t = now + rng.randf_range(1.2, 3.5); await _trick()
	return ""


## it is in sight again, or nothing stands between you (or it is no more)
func _shows(id: int, free: bool) -> bool:
	var e = instance_from_id(id) if is_instance_id_valid(id) else null
	if not _alive(e): return true
	return way.clear(Vector2(p.x, p.z), Vector2(e.x, e.z)) if free else way.sees(Vector2(p.x, p.z), Vector2(e.x, e.z))


const FIGHTS := ["p", "strike", "nova", "flurry", "dash", "leap", "beam", "bomb", "buff", "heal", "counter", "veil", "aura", "mark", "call"]   # what a skill can do in a fight
## a skill (F5-F8), a wand's spell (1-5) or a power (hold Alt, 1-4), when it has one ready
func _trick() -> void:
	var L: Array = []
	var S: Array = g.spec.S().eq
	for i in 4:
		if S[i] != null and float(g.spec.cd.get(S[i], 0.0)) <= 0.0 and Spec.SK[S[i]].parts.all(func(q): return str(q.k) in FIGHTS): L.append([KEY_F5 + i, false])
	var w = _weapon()
	if w != null and Wands.is_wand(w):
		for i in (w.get("sock", []) as Array).size(): L.append([KEY_1 + i, false])
	var P = g.get("powers")
	if P != null:
		for i in 4:
			if P.S().eq[i] != null and P.waiting(P.S().eq[i]) <= 0.0: L.append([KEY_1 + i, true])
	if L.is_empty(): return
	var k: Array = L[rng.randi() % L.size()]
	if k[1]: key_ev(KEY_ALT, true); await frames(2)
	await press(k[0])
	if k[1]: key_ev(KEY_ALT, false); await frames(1)


var _rolled := -9.0   # when it last rolled: nobody rolls at every rat of a swarm
var _warn := {}   # each warning it has noticed: key -> {"t": when it was seen, "do": it will answer it, "on": still going}
## what is coming at you, answered after style.react seconds and only as often as style.dodge says. True when it moved for it
func _dodge() -> bool:
	var L: Array = []   # [key, seconds until it lands, where it comes from, how to answer]
	for h in g.hazards:
		if str(h.kind) == "mine": continue
		if str(h.kind) == "beam":
			var u := Vector2(cos(h.a), sin(h.a)); var v := Vector2(p.x - h.x, p.z - h.z); var s := v.dot(u)
			if s > -0.4 and s < h.L + 0.4 and absf(v.cross(u)) < 0.6: L.append(["h%d" % h.mesh.get_instance_id(), float(h.t), Vector2(h.x, h.z) + u * s, "side"])
		elif dist(h.x, h.z) < float(h.R) + 0.35: L.append(["h%d" % h.mesh.get_instance_id(), 0.3 if h.kind == "pool" else float(h.t), Vector2(h.x, h.z), "out"])
	for m in _marks():
		var c := Vector2(m[0].global_position.x, m[0].global_position.z)
		if c.distance_to(Vector2(p.x, p.z)) < float(m[0].material_override.get_shader_parameter("R")) + 0.35: L.append(["m%d" % m[0].get_instance_id(), m[1], c, "out"])
	for x in g.strikes.kinds.live:   # a front that comes through the ground
		var v := StrikeKinds.num(x.q, "v") if x.has("q") else 0.0; var me := Vector2(p.x, p.z)
		if x.k == "ring" and x.t >= 0.0 and me.distance_to(Vector2(x.x, x.z)) < StrikeKinds.num(x.q, "R"): L.append(["r%d" % x.n.get_instance_id() if x.n != null else "r", (me.distance_to(Vector2(x.x, x.z)) - x.r0) / v - x.t, Vector2(x.x, x.z), "jump"])
		elif x.k == "wave":
			var u: Vector2 = (x.b - x.a).normalized(); var al: float = (me - x.a).dot(u)
			if al > 0.0 and absf((me - x.a).cross(u)) < StrikeKinds.num(x.q, "wide") * 0.5 + 0.4: L.append(["w%d" % x.n.get_instance_id(), al / v - x.t, x.a + u * al, "side"])
	for e in foes(9.0):
		var id: int = e.get_instance_id(); var t := 0.0; var how := "roll"
		if dist(e.x, e.z) < 7.0: for f in ["tell", "wind", "chW", "rollW", "lungeW"]: t = maxf(t, float(e.get(f)))
		if e.sk_ph in [1, 2]:
			var q: Dictionary = e.sk; var kind := str(q.get("kind", "")); var skin := skin_of(e)
			t = _lands(e)
			if kind in ["charge", "dive"]: t += maxf(0.0, skin) / StrikeKinds.num(q, "v")
			elif kind == "beam": t = t if e.sk_ph == 2 else 0.0; how = "side"
			elif kind == "breath": how = "side"; t = t if skin < StrikeKinds.num(q, "reach") + 1.0 else 0.0
			elif kind != "" or skin > float(q.get("reach", 1.4)) + float(q.get("lunge", 0.0)) + 0.6: t = 0.0   # its mark or its shot shows by itself, or it is too far off to matter
		var W: Dictionary = _warn.get_or_add("n%d" % id, {"on": false, "n": 0})
		if t > 0.0 and not W.on: W.n += 1
		W.on = t > 0.0
		if t > 0.0: L.append(["e%d:%d" % [id, W.n], t, Vector2(e.x, e.z), how])
	for s in g.eshots:
		var v := Vector2(s.vel.x, s.vel.z); var r := Vector2(p.x - s.pos.x, p.z - s.pos.z)
		if v.length() < 0.5 or r.length() > 6.0 or r.dot(v) <= 0.0: continue
		var t := r.dot(v) / v.length_squared()
		if t < 0.9 and absf(r.cross(v.normalized())) < 0.45: L.append(["s%d" % s.mesh.get_instance_id(), t, Vector2(s.pos.x, s.pos.z), "side"])
	if L.is_empty(): return false
	L.sort_custom(func(a, b): return a[1] < b[1])
	for q in L:
		var W: Dictionary = _warn.get_or_add(q[0], {"t": now, "do": rng.randf() < float(style.dodge), "done": false})
		if not W.do or W.done or now - W.t < float(style.react) * (0.8 + 0.4 * float(hash(q[0]) % 100) / 100.0): continue
		var from: Vector2 = q[2]; var away := (Vector2(p.x, p.z) - from).normalized()
		if away == Vector2.ZERO: away = Vector2(sin(p.yaw), cos(p.yaw))
		if q[3] == "roll" and q[1] > ROLL * 0.75: continue   # it watches the blow come, and rolls as it falls
		if q[3] == "jump":
			if q[1] < 0.22: W.done = true; await press(KEY_SPACE, 0.1); return true
			continue
		if q[3] == "roll" and now - _rolled < lerpf(3.0, 1.2, style.dodge): W.done = true; continue
		W.done = true
		if _warn.size() > 400: _warn = {}
		var dir := _free(away, q[3] == "out")
		if q[3] == "out" and q[1] > 0.7: await _step(dir, 0.45, false)
		elif q[3] == "side" and q[1] > 0.45: await _step(dir, 0.3, false)
		else: await _step(dir, 0.2, true)
		return true
	return false


## seconds until this foe's blow lands, as its wind-up shows
static func _lands(e) -> float: return maxf(0.01, (e.sk_T - e.sk_t) / maxf(0.1, e.sk_v))


## the marks on the ground where something will strike: [the mark, seconds until then]
func _marks() -> Array:
	var K = g.strikes.kinds; var L: Array = []
	for e in g.enemies:
		if not is_instance_valid(e) or not e.sk_ph in [1, 2]: continue
		var o: Dictionary = K.own.get(e.get_instance_id(), {})
		L.append([o.get("mark"), _lands(e)])
		for s in o.get("spots", []): L.append([s.n, _lands(e) + s.t])
	for x in K.live:
		if x.k == "mark": L.append([x.n, x.T - x.t])
		for s in x.get("spots", []): L.append([s.n, s.t - x.t])
	return L.filter(func(m): return m[0] != null and is_instance_valid(m[0]) and m[1] > 0.0 and m[0].material_override is ShaderMaterial and m[0].material_override.get_shader_parameter("R") != null)


## metres from its skin to you
func skin_of(e) -> float: return dist(e.x, e.z) - float(e.cr)


## does a blow that can reach you fall within s seconds?
func _coming(s: float) -> bool:
	return g.enemies.any(func(e): return is_instance_valid(e) and skin_of(e) < 3.0 and ((e.sk_ph in [1, 2] and _lands(e) < s) or maxf(maxf(e.tell, e.wind), maxf(e.chW, maxf(e.rollW, e.lungeW))) > 0.0))


## which way is free to go: out of a circle straight away from its middle, else across the line it comes on (never into a
## wall, onto spikes or down the stairs, if there is another way)
func _free(away: Vector2, out_: bool) -> Vector2:
	var me := Vector2(p.x, p.z); var s := 1.0 if rng.randf() < 0.5 else -1.0
	for a in ([0.0, 0.7 * s, -0.7 * s, 1.4 * s, -1.4 * s] if out_ else [PI / 2.0 * s, PI / -2.0 * s, 0.0]):
		if way.clear(me, me + away.rotated(a) * 1.8): return away.rotated(a)
	return away


## go this way for s seconds, whichever way you look, with a roll or without
func _step(dir: Vector2, s: float, roll: bool) -> void:
	var f := Vector2(-sin(p.yaw), -cos(p.yaw)); var r := Vector2(cos(p.yaw), -sin(p.yaw))
	var a := dir.dot(f); var b := dir.dot(r)
	hold(KEY_CTRL, false)
	hold(KEY_W, a > 0.4); hold(KEY_S, a < -0.4); hold(KEY_D, b > 0.4); hold(KEY_A, b < -0.4)
	await frames(1)
	if roll:
		watch.rolls += 1; _rolled = now
		if captured(): key_ev(KEY_SHIFT, true); await wait(0.07); key_ev(KEY_SHIFT, false)
		else: p.try_dash()
	await wait(s)
	for k in [KEY_W, KEY_S, KEY_A, KEY_D]: hold(k, false)


var _look_t := 0.0
## more than it could ever take on: a crowd of them, and far stronger than it is (their levels stand over their heads)
func _swamped() -> bool:
	if now < _look_t: return false
	_look_t = now + 0.5
	var L := int(Skills.sk(g).get("L", 1))
	return foes(13.0).filter(func(e): return watch.lv(e) > L + 3).size() > 5


## away from it and all that are with it, for its life: each time the open way that leads farthest from them, until none is
## near. Out in the wild it remembers the place, and goes round it from then on
func _run(e) -> void:
	var L := foes(14.0); var c := Vector2(e.x, e.z)
	note("runs", "%d%% health, %d potions, %d foes: runs from %s" % [roundi(p.hp / p.max_hp * 100.0), p.potions, L.size(), e.m.name])
	doing = "running from " + str(e.m.name)
	if g.in_wild and L.size() > 5: way.bad.append([c, 45.0]); way.fresh(true); _long = PackedVector2Array()
	var t := now
	while not gone() and now - t < 14.0:
		for f in L: _skip[f.get_instance_id()] = now + 9.0
		if not L.is_empty(): c = L.reduce(func(s, f): return s + Vector2(f.x, f.z), Vector2.ZERO) / L.size()
		var me := Vector2(p.x, p.z); var best = null; var bd := 0.0
		for k in 14:
			var at := me + Vector2.from_angle(k * TAU / 14.0) * 9.0
			if g.dun.collide(at.x, at.y, 0.3) if not g.in_wild or way.known(at.x, at.y) else false: continue
			var v := at.distance_to(c) + (3.0 if way.clear(me, at) else 0.0)
			if v > bd: bd = v; best = at
		if best == null or not await go(best.x, best.y, 1.5, {"fight": false, "flee": true, "what": doing}): break
		L = foes(14.0)
		if L.is_empty(): break
	let_go()


## fights whatever can be seen within r, one after another
func clear(r := 14.0) -> void:
	var t := now
	while not gone() and now - t < 240.0:
		await get_tree().process_frame
		var L := foes(r).filter(func(e): return float(_skip.get(e.get_instance_id(), 0.0)) < now)
		if L.is_empty(): return
		var id: int = L[0].get_instance_id()
		var res := await fight(L[0])
		if res != "won" and is_instance_id_valid(id): _skip[id] = now + 20.0
		if res in ["died", "fled"]: return


# ---------------------------------------------------------------- finding things

## goes and takes what lies about within r, as far as this player cares: hearts when hurt, coins, things, chests
func loot(r := 10.0) -> void:
	var t := now; var had := {}
	while not gone() and now - t < 50.0 and foes(7.0).is_empty():
		await get_tree().process_frame
		var best = null; var bd := r
		for q in g.pickups:
			if not is_instance_valid(q.node) or had.has(q.node.get_instance_id()): continue
			var d := dist(q.x, q.z)
			if d >= bd or not _wants(q) or not way.sees(Vector2(p.x, p.z), Vector2(q.x, q.z)): continue
			bd = d; best = q
		if best == null: return
		had[best.node.get_instance_id()] = true
		var what := "fetching a " + (DB.full_name(best.it) if best.kind == "item" else str(best.kind))
		if best.kind in ["chest", "ore"]:
			if not await go(best.x, best.z, 1.05, {"what": what}): continue
			face(best.x, best.z, -0.4); await wait(0.2); await use(); await wait(0.6)
		else: await go(best.x, best.z, 0.45, {"what": what})


func _wants(q: Dictionary) -> bool:
	match str(q.kind):
		"coin": return dist(q.x, q.z) < 3.0 + 9.0 * float(style.greed)
		"heart": return p.hp < p.max_hp * 0.95
		"chest": return float(style.look) > 0.15 or dist(q.x, q.z) < 4.0
		"ore": return p.bag.any(func(it): return "Pickaxe" in str(it.get("name", "")))
		"item": return p.bag.size() < p.BAGMAX and (int(q.it.rar) > 0 or float(style.greed) > 0.35) and not q.get("fresh", false)
	return false


var _head := 0.0
## goes where it has not been for s seconds: round the corners of a floor or a ruin, over the hills, through the streets
func explore(s: float) -> void:
	var t := now + s
	doing = "looking about"
	while now < t and not gone():
		var w0 := world()
		if g.in_wild and not g.in_cave: await _roam()
		elif g.in_town: await _stroll()
		elif not await _corner():
			if watch.once("seen " + world()): note("all_seen", "has looked into every corner here")
			var R: Array = g.dun.rooms; var on := false
			if g.in_depths():   # nothing is left to see: to the lord who holds the stairs, or down them
				on = await go(g.guard.x, g.guard.z, 5.0) if g.stairs_sealed and is_instance_valid(g.guard) else await _down()
			if on or world() != w0: return
			if R.is_empty(): await wait(2.0)
			else: var q: Dictionary = R[rng.randi() % R.size()]; await go(q.cx + 0.5, q.cz + 0.5, 1.5)
		if world() != w0: return
		await clear(11.0)
		if not gone(): await loot(lerpf(3.0, 9.0, style.greed))
		doing = "looking about"
		await get_tree().process_frame


## on across country, on the whole one way, where the ground is open
func _roam() -> void:
	if _head == 0.0: _head = rng.randf() * TAU
	var best := Vector2.INF; var bc := INF
	for k in 7:
		var a := _head + (k - 3) * 0.45 + rng.randf_range(-0.15, 0.15); var at := Vector2(p.x + cos(a) * 28.0, p.z + sin(a) * 28.0)
		var c := absf(k - 3) * 1.5 + rng.randf() * 3.0
		for i in range(1, 15):
			var q := Vector2(p.x, p.z).lerp(at, i / 14.0)
			if way.known(q.x, q.y): c += 3.0 if g.dun.tile_wall(int(q.x), int(q.y)) else (2.0 if g.wild.tile(int(q.x), int(q.y)) == Wild.T_WATER else 0.0)
		if way.known(at.x, at.y) and g.dun.collide(at.x, at.y, 0.3): c += 50.0
		if c < bc: bc = c; best = at;
	_head = atan2(best.y - p.z, best.x - p.x)
	if not await go(best.x, best.y, 3.0): _head += PI * 0.6 + rng.randf()


## to some door, stall or corner of the town
func _stroll() -> void:
	var L: Array = g.town.stations
	if L.is_empty(): await wait(2.0); return
	var s: Dictionary = L[rng.randi() % L.size()]
	await go(s.x, s.z, 1.6, {"room": s.get("room", Rect2()) if s.get("room") is Rect2 else Rect2()})
	await wait(rng.randf_range(0.5, 2.0))


## stands still until its health is back, as long as nothing comes
func rest() -> void:
	let_go(); doing = "resting"
	var t := now + 45.0; var hp0 := p.hp
	while p.hp < p.max_hp * 0.92 and now < t and not gone():
		if not foes(9.0).is_empty() or now - watch.hurt_t < 0.5: return
		if now > t - 35.0 and p.hp <= hp0 + 0.5: return   # it does not come back by itself
		await wait(0.25)


# ---------------------------------------------------------------- gear and skills

## what a weapon or a piece is worth to this player (more is better)
func worth(it) -> float:
	if not (it is Dictionary): return -1.0
	if it.get("cat", "") == "atk":
		if it.get("fist", false): return 1.0
		if style.kind == "fist": return 0.0
		var v := float(it.get("dmg", 1.0)) / maxf(0.15, float(it.get("cd", 1.0))) * (1.0 + 0.1 * int(it.get("rar", 0)))
		var L: Array = {"sword": ["slash"], "bow": ["bow"], "hammer": ["hammer"], "spear": ["spear"], "wand": ["bolt", "beam", "chain"]}.get(style.kind, [])
		if it.get("pat", "") in L: v *= 1.9
		elif it.get("pat", "") in ["orbit", "aura", "flask", "nova", "meteor"]: v *= 0.4   # odd ones: most people want something that swings
		return v
	var s: Dictionary = it.get("s", {}); var v := 0.0
	var K := {"hp": 1.0, "def": 2.5, "regen": 12.0, "dmg": 160.0, "crit": 120.0, "cdr": 120.0, "ls": 300.0, "spd": 80.0, "area": 60.0, "luck": 30.0, "gold": 15.0, "thorns": 2.0}
	for k in s: v += float(s[k]) * float(K.get(k, 1.0))
	return v + 0.5


var _bag_was := ""
## looks through the bag and puts on what is better, on the bag's own page: a right click puts a thing on or in the hotbar
func gear_up() -> void:
	var sig := str(p.bag.map(func(it): return it.get("name", "") + str(it.get("rar", 0)))) + str(p.hot.map(func(it): return it.get("name", "") if it != null else ""))
	if sig == _bag_was or gone(): return
	var best = p.hot.filter(func(it): return it != null).reduce(func(a, b): return b if a == null or worth(b) > worth(a) else a, null)
	var todo: Array = p.bag.filter(func(it): return _better(it, best))
	if not todo.is_empty() and foes(9.0).is_empty():
		let_go(); doing = "looking through the bag"
		await _awake()
		await press(KEY_E); await wait(lerpf(0.4, 1.4, style.look))
		if page() != "inv": note("no_page", "E did not open the bag"); await close(); return
		for n in 12:   # one after another: each click changes the places of the rest
			best = p.hot.filter(func(it): return it != null).reduce(func(a, b): return b if a == null or worth(b) > worth(a) else a, null)
			var i := -1
			for j in p.bag.size():
				if _better(p.bag[j], best): i = j; break
			if i < 0: break
			var it: Dictionary = p.bag[i]
			var S: Array = g.inv.slots.filter(func(q): return q.src == "bag" and q.i == i)
			if S.is_empty(): note("no_page", "the bag does not show its place %d" % i); break
			var at: Vector2 = S[0].rect.get_center() * float(get_window().content_scale_factor)
			mouse_ev(2, true, at); await wait(0.06); mouse_ev(2, false, at); await wait(0.25)
			if p.bag.size() > i and is_same(p.bag[i], it): note("cant", "a right click on %s did nothing: %s" % [DB.full_name(it), g.inv.msg if g.inv.get("msg") is String else ""]); break
			note("wears", DB.full_name(it), {"worth": snappedf(worth(it), 0.1)})
		await close()
	_bag_was = str(p.bag.map(func(it): return it.get("name", "") + str(it.get("rar", 0)))) + str(p.hot.map(func(it): return it.get("name", "") if it != null else ""))
	# the best of the hotbar into the hand
	var k := -1
	for j in p.hot.size():
		if p.hot[j] != null and p.hot[j].get("cat", "") == "atk" and (k < 0 or worth(p.hot[j]) > worth(p.hot[k])): k = j
	if style.kind == "fist": k = p.hot.find(null)
	if k >= 0 and page() == "": await _hand(k)


## the place in the hotbar of the best weapon that is magic, or that isn't (-1: it has none)
func _best(magic: bool) -> int:
	var k := -1
	for j in p.hot.size():
		var it = p.hot[j]
		if it != null and it.get("cat", "") == "atk" and Skills.magic(str(it.get("pat", ""))) == magic and (k < 0 or worth(it) > worth(p.hot[k])): k = j
	return k


## this place of the hotbar into the hand, with the wheel
func _hand(k: int) -> void:
	for n in 9:
		if p.hsel == k: return
		await _wheel(1 if wrapi(k - p.hsel, 0, p.hot.size()) <= p.hot.size() / 2 else -1)


func _better(it: Dictionary, best) -> bool:
	if it.get("cat", "") == "atk": return style.kind != "fist" and worth(it) > worth(best) * 1.1
	var sl := DB.wr_slot(it)
	if sl == "" or it.get("cat", "") == "shd" or (sl == "off" and p.two_handed()): return false
	var on = p.worn()[sl]   # with every place taken, the one put on last comes off (Player.wear)
	var out = null
	if not on is Array: out = p.worn_item(sl, 0)
	elif on.size() >= DB.WRCAP[sl]: out = p.sack[on[-1]].it
	return worth(it) > maxf(worth(out), 0.0) * 1.1 + 0.2


func _wheel(n: int) -> void:
	mouse_ev(MOUSE_BUTTON_WHEEL_DOWN if n > 0 else MOUSE_BUTTON_WHEEL_UP, true); mouse_ev(MOUSE_BUTTON_WHEEL_DOWN if n > 0 else MOUSE_BUTTON_WHEEL_UP, false); await wait(0.12)


const SKILLS := {"sword": ["vig", "str", "vig", "str", "end", "dex"], "hammer": ["str", "vig", "str", "end"], "fist": ["str", "vig", "end", "agi"], "bow": ["dex", "vig", "str", "end"],
	"spear": ["vig", "str", "end", "vig"], "wand": ["int", "mnd", "vig", "int"], "any": ["cha", "lck", "vig", "tam", "str", "agi", "smith", "fth"]}
var _point := 0
## spends skill points on the Level Up page (its button is on the bag's page), a few at a time, by what this player likes.
## (Traditions and powers, the pages behind F9, are the routes' own: routes.gd _tradition, _powers)
func spend() -> void:
	var left := int(Skills.sk(g).get("pts", 0))
	if left < 1 or gone() or not foes(9.0).is_empty(): return
	let_go(); doing = "spending skill points"
	await _awake()
	await press(KEY_E); await wait(0.5)
	if page() != "inv" or not g.inv.lv_btn.has_area(): note("no_page", "no Level Up button on the bag's page"); await close(); return
	var at: Vector2 = g.inv.lv_btn.get_center() * float(get_window().content_scale_factor)
	mouse_ev(1, true, at); await wait(0.06); mouse_ev(1, false, at); await wait(0.6)
	var L: Array = SKILLS.get(style.kind, SKILLS.any); var got := {}
	for n in 40:
		left = int(Skills.sk(g).get("pts", 0))
		if left < 1 or page() != "stations": break
		var k: String = L[_point % L.size()]; var a := 5 if left >= 12 else 1
		var B: Array = labels().filter(func(q): return q.act == "skup" and q.arg is Array and q.arg[0] == k and int(q.arg[1]) == a)
		_point += 1
		if B.is_empty(): continue
		await _click_on(B[0]); await wait(0.1)
		got[k] = int(got.get(k, 0)) + left - int(Skills.sk(g).get("pts", 0))
	if got.is_empty(): note("cant", "%d skill points and no way to spend them" % left)
	else: note("skills", "raises %s" % str(got), {"left": left})
	await close()
