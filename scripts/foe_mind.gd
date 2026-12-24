extends Node
class_name FoeMind
## What a monster with a table of its own (data/foes) knows and wants (owner, 23 Dec 2026). Its states (Enemy.ms):
##   idle, patrol -> suspicious -> chase -> combat (its attacks: scripts/strikes.gd) -> staggered -> home -> (dead)
## It notices you with its eyes (a cone, a clear line; the nearer the sooner), its ears (how loud you are, less through a
## wall) and by being hit. Out of its sight it goes to where it last saw or heard you, round the walls; after lose_s
## without a glimpse, or when you go too far from its home, it walks back and heals. It answers only what it could see
## you do (a drink, a roll), a moment later, never your buttons.
## Numbers: data/foes/_shared.json "mind", "react", "phase". `Enemy.aggro` stays the one flag everything else reads: true
## in chase, combat and staggered; whoever sets it true rouses it, whoever sets it false calms it. Nothing is saved.

var g
var noise := 0.0        # how far off you can be heard at this moment (m)
var debug := false      # admin menu: state, attack, poise and hit area over every monster
var _hid := false       # you can't be seen (hidden())
var _roll0 := -1.0
var _drink0 := 0.0
var _jy0 := 0.0
var _land_t := 0.0
var _search := 1        # ways it may still look for in this frame
var _tags := {}         # debug: monster -> [its label, its hit area]
var fight_t := 0.0      # above 0 you are in a fight: something near is after you, or was a moment ago
var sips := 1.0         # how full the cup of life is that your blows may still give you back (sip)


static func num(k: String, def := 0.0) -> float: return Strikes.num("mind." + k, def)


## you can't be seen: the Shadow Cloak while you stand still, the Veil of Dusk
func hidden() -> bool:
	return g.myth.hidden() or g.spec.veil > g.spec.clock


## in a fight you mend slower by yourself: a wound counts until you drink or it is over
func rest_k() -> float: return Strikes.num("you.regen_k", 1.0) if fight_t > 0.0 else 1.0


## how much of the life a blow would give you back you really get (Player.mend): 'steal_s' of your full health a second at most, a
## Lifedrinker more (Powers.thirst); what you don't take waits for you, 'steal_hold' seconds of it
func sip(n: float) -> float:
	var p = g.player
	var cup: float = (Strikes.num("you.steal_s", 0.0) + g.powers.thirst()) * p.max_hp * Strikes.num("you.steal_hold", 2.0)
	if cup <= 0.0: return n
	n = minf(n, cup * sips)
	sips -= (n if g.powers.stat("over") > 0.0 else minf(n, maxf(0.0, p.max_hp - p.hp))) / cup   # (whole, you use nothing up)
	return n


## one of those that never lose you and have no home to go to: bosses, what a caller raised, scripted fights
func stays(e) -> bool:
	if e.minion or e == g.guard or Strikes.is_big(e): return true
	if e.has_meta("goals") and not (e.get_meta("goals") as Array).is_empty(): return true   # on the march to a stronghold: it isn't you that leads it there
	for k in Strikes.D().get("stay_meta", []): if e.has_meta(str(k)): return true
	return false


## once a frame before the monsters think (world time)
func tick(dt: float) -> void:
	var p = g.player
	_search = 1
	_hid = hidden()
	_land_t = 0.3 if _jy0 > 0.3 and p.jy <= 0.0 else _land_t - dt
	_jy0 = maxf(p.jy, _jy0 if p.jy > 0.0 else 0.0)
	noise = 0.0
	if g.strikes.pv.length() > 0.5: noise = num("sprint_n", 7.0) if p.sprint or g.mounts.riding() else num("walk_n", 3.0)
	if p.roll_t >= 0.0 or _land_t > 0.0: noise = maxf(noise, num("roll_n", 5.0))
	if p.swing > 0.0 or p.lswing > 0.0: noise = maxf(noise, num("fight_n", 9.0))
	if p.roll_t >= 0.0 and _roll0 < 0.0: _saw("roll")
	if p.drink_t > 0.0 and _drink0 <= 0.0: _saw("drink")
	_roll0 = p.roll_t; _drink0 = p.drink_t
	fight_t -= dt; sips = minf(1.0, sips + dt / Strikes.num("you.steal_hold", 2.0))
	for e in g.enemies:
		if is_instance_valid(e) and e.aggro and e.hp > 0.0 and absf(e.x - p.x) + absf(e.z - p.z) < Strikes.num("you.fight_r", 16.0): fight_t = Strikes.num("you.fight_s", 3.0)
		if not is_instance_valid(e) or e.sk_on != 1 or not e.aggro: continue
		e.rolls = maxf(0.0, e.rolls - dt / Strikes.num("react.roll_fade", 8.0))
		var to := Vector2(p.x - e.x, p.z - e.z)
		var back: bool = to.length() < e.near + Strikes.num("react.back_r", 3.0) and Strikes.off_nose(e, to.x, to.y) > Strikes.num("react.back_deg", 110.0)
		e.back_t = minf(4.0, e.back_t + dt) if back else maxf(0.0, e.back_t - dt * 0.5)
		if e.react_t > 0.0:
			e.react_t -= dt
			if e.react_t <= 0.0 and not g.strikes.answer(e, ["gap", "ranged"]): g.strikes.answer(e, ["quick"])
		_phase(e)
	if debug or not _tags.is_empty(): _show()


# ---------------------------------------------------------------- noticing you and losing you

func _state(e, s: String) -> void:
	if e.ms != s: e.ms = s; e.ms_t = 0.0; e.ms_n = 0.0


## what it sees and hears this frame: rouses it, or lets it give you up (Enemy.tick, for a monster with a table)
func sense(e, dt: float, d: float, sees: bool) -> void:
	var p = g.player
	var you := Vector2(p.x, p.z)
	if e.home == Vector2.INF:   # where it was set down is its home
		e.home = Vector2(e.x, e.z); e.home_yaw = e.yaw; e.gaze = e.yaw
		_state(e, "idle"); e.ms_n = Strikes.roll(Strikes.val("mind.idle")) * randf()
	e.ms_t += dt
	var clear: bool = not _hid and (sees or (d >= 11.0 and d < num("sight_far", 16.0) and g.dun.los(e.x, e.z, p.x, p.z))) and not _shut(Vector2(e.x, e.z), you)
	var from_home: float = you.distance_to(e.home)
	var leash := num("leash_wild", 30.0) if g.in_wild and not g.in_cave else num("leash", 22.0)
	if e.aggro:
		if not e.ms in ["chase", "combat", "staggered"]: _rouse(e, you)   # you hit it, its pack called, a script woke it
		if clear: e.lost_t = 0.0; e.seen_at = you
		else:
			e.lost_t += dt
			if stays(e) or d < noise * num("wall_k", 0.5): e.seen_at = you
		_state(e, "staggered" if e.stag > 0.0 else ("combat" if e.lost_t < 0.3 and d < num("fight_r", 5.0) else "chase"))
		if e.sk_ph > 0 or e.stag > 0.0 or stays(e): return
		if e.lost_t >= num("lose_s", 6.0) or from_home > leash:
			e.aggro = false; e.tac_al = false; e.aware_t = 0.0; e.note = 0.0; e.retreat_t = 0.0; e.cover = Vector2.INF; e.react_t = 0.0
			e.way = PackedVector2Array(); _state(e, "home")
		return
	if not e.ms in ["idle", "patrol", "suspicious", "home"]: _state(e, "home")   # something calmed it (a veil, a charm)
	var going: bool = e.ms == "home"   # on its way back it only has eyes for someone close, near its home
	var fill := 0.0
	if clear and d < num("home_see" if going else "sight", 10.0) and Strikes.off_nose(e, you.x - e.x, you.y - e.z) < num("cone", 55.0) and not (going and from_home > leash * 0.8):
		e.seen_at = you
		fill = 1.0 if d < num("sight_now", 3.0) else dt / lerpf(num("see_near_s", 0.25), num("see_far_s", 1.0), d / num("sight", 10.0))
	elif not going and d < noise * (1.0 if clear else num("wall_k", 0.5)):
		e.seen_at = you
		fill = minf(dt / num("hear_s", 0.45), maxf(0.0, num("hear_most", 0.75) - e.note))
	e.note = e.note + fill if fill > 0.0 else maxf(0.0, e.note - dt * num("fade", 0.25))
	if e.note >= 1.0:
		e.aggro = true; _rouse(e, you)
		if d > num("start_r", 4.0):   # it has seen you: a short start, then it comes
			e.start_t = g.time + num("start_s", 0.55)
			if e.look != null and e.look.fights: e.look.play_once("fight/notice")
	elif e.note >= num("look", 0.35) and e.ms in ["idle", "patrol"]:
		_state(e, "suspicious")
		Sfx.play_at("fight", "notice", Vector3(e.x, e.eye_y(0.0) + Wild.gy(e.x, e.z), e.z), -8.0)


## a shut door stands between two spots (the grid's own sight only knows the locked ones)
func _shut(a: Vector2, b: Vector2) -> bool:
	for q in g.dun.doors:
		var c := Vector2(q.x + 0.5, q.z + 0.5)
		if q.open < 0.5 and Geometry2D.get_closest_point_to_segment(c, a, b).distance_to(c) < 0.51: return true
	return false


## it is after you now: a short breath before its first attack
func _rouse(e, you: Vector2) -> void:
	e.seen_at = you; e.lost_t = 0.0; e.note = 0.0; e.aware_t = 0.0
	if e.cd < 50.0: e.cd = Strikes.roll(Strikes.val("first"))   # (a script that holds its fire sets a huge clock)
	e.way = PackedVector2Array()
	_state(e, "chase")


# ---------------------------------------------------------------- while it is calm

## standing, strolling, going to see what that was, walking home (Enemy.tick, in place of fighting)
func calm(e, dt: float, d: float) -> void:
	e.bob = 0.0
	if e.stunT > 0.0: e.stunT -= dt; return
	if e.ms != "suspicious": e.hp = minf(e.max_hp, e.hp + e.max_hp * dt / maxf(0.1, num("heal_s", 4.0))); e.pz = e.pz_max   # left in peace, it heals
	if e.frzT > 0.0 or e.M.get("stun", false) or e.M.get("root", false): return
	var at := Vector2(e.x, e.z)
	match e.ms:
		"idle":
			if e.ms_n <= 0.0: e.ms_n = Strikes.roll(Strikes.val("mind.idle"))
			if e.ms_t < e.ms_n or d > num("awake_r", 26.0): return
			e.ms_t = 0.0; e.ms_n = 0.0
			e.gaze = e.yaw + randf_range(-1.3, 1.3)   # it looks another way, or strolls a little about its home
			if randf() < 0.6:
				var a := randf() * TAU
				var to: Vector2 = e.home + Vector2(cos(a), sin(a)) * Strikes.roll(Strikes.val("mind.roam"))
				if not g.dun.collide(to.x, to.y, e.wall_r()) and g.dun.los(e.x, e.z, to.x, to.y): e.goal = to; _state(e, "patrol")
		"patrol":
			if _walk(e, e.goal, num("walk_v", 0.4), dt) or e.ms_t > 9.0: _state(e, "idle")
		"suspicious":
			var to_it: Vector2 = e.seen_at - at
			if e.ms_t < num("stare_s", 1.0): e.gaze = atan2(to_it.x, to_it.y)   # it stares there first ...
			elif e.ms_n <= 0.0:   # ... goes to see ...
				if _walk(e, e.seen_at, num("search_v", 0.55), dt) or e.ms_t > 9.0: e.ms_n = e.ms_t + num("search_s", 4.0)
			elif to_it.length() > 1.5: e.ms_t = num("stare_s", 1.0) * 0.6; e.ms_n = 0.0   # there it was again
			elif e.ms_t < e.ms_n: e.gaze += sin(e.ms_t * 1.8 + e.ph) * 1.6 * dt   # ... looks about, and gives it up
			else: _state(e, "home")
		"home":
			if e.ms_t > 25.0 and not g.dun.los(e.x, e.z, g.player.x, g.player.z): e.x = e.home.x; e.z = e.home.y   # shut out: out of your sight it finds its way
			if _walk(e, e.home, num("home_v", 0.8), dt): _state(e, "idle"); e.gaze = e.home_yaw; e.retreated = false; e.rolls = 0.0; e.back_t = 0.0


## a step toward a place, turning first when it lies behind it. True: it is there
func _walk(e, to: Vector2, k: float, dt: float) -> bool:
	if Vector2(e.x, e.z).distance_to(to) < 0.35: return true
	var u := way_to(e, to)
	e.gaze = atan2(u.x, u.y)
	var v: float = e.spd * k * float(e.M.get("mv", 1.0)) * (0.5 if e.slow > 0.0 else 1.0) * clampf(cos(wrapf(e.gaze - e.yaw, -PI, PI)), 0.1, 1.0) * dt
	g.dun.move(e, u.x * v, u.y * v, e.wall_r())
	return false


## it is after you but can't see you: to where it last saw or heard you; there it looks about. (Or it has only just seen
## you: it stands.) (distance, direction) as Tactics.target_for gives it to Enemy._move
func track(e, dt: float) -> Vector3:
	if g.time < e.start_t: return Vector3(-1.0, 0.0, 0.0)
	var to: Vector2 = e.seen_at - Vector2(e.x, e.z)
	if to.length() < 0.6: e.gaze += sin(g.time * 1.8 + e.ph) * 1.8 * dt; return Vector3(-1.0, 0.0, 0.0)
	var u := way_to(e, e.seen_at)
	e.gaze = atan2(u.x, u.y)
	return Vector3(to.length() + e.near + 0.25, u.x, u.y)


## which way to go to get there: straight if nothing is between, else along a way round (looked for now and then)
func way_to(e, to: Vector2) -> Vector2:
	var at := Vector2(e.x, e.z)
	if g.dun.los(e.x, e.z, to.x, to.y): e.way = PackedVector2Array(); return at.direction_to(to)
	if (e.way.is_empty() or e.way[-1].distance_to(to) > 1.5) and g.time >= e.way_t and _search > 0:
		_search -= 1; e.way_t = g.time + 0.7
		e.way = _route(at, to)
	while e.way.size() > 1 and g.dun.los(e.x, e.z, e.way[1].x, e.way[1].y): e.way.remove_at(0)
	if e.way.size() > 0 and at.distance_to(e.way[0]) < 0.3: e.way.remove_at(0)
	return at.direction_to(e.way[0] if not e.way.is_empty() else to)   # (no way: as the crow flies, sliding along the walls)


func _route(a: Vector2, b: Vector2) -> PackedVector2Array:
	var A := Vector2i(floori(a.x), floori(a.y)); var B := Vector2i(floori(b.x), floori(b.y))
	var r := Rect2i(mini(A.x, B.x), mini(A.y, B.y), absi(A.x - B.x) + 1, absi(A.y - B.y) + 1).grow(8)
	if r.size.x > 60 or r.size.y > 60: return PackedVector2Array()
	if g.in_wild and not g.in_cave and not g.wild.has_ground(r.position.x, r.position.y, r.end.x, r.end.y): return PackedVector2Array()   # land not made yet: ask again
	var G := AStarGrid2D.new()
	G.region = r; G.offset = Vector2(0.5, 0.5); G.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	G.update()
	for j in range(r.position.y, r.end.y):
		for i in range(r.position.x, r.end.x):
			if g.dun.tile_wall(i, j) or not g.dun.thin_at(i, j).is_empty(): G.set_point_solid(Vector2i(i, j))
	G.set_point_solid(A, false); G.set_point_solid(B, false)
	return G.get_point_path(A, B, true)


# ---------------------------------------------------------------- answering what it sees you do

## how much what it has learnt about you makes it feel like an attack for this: you roll a lot -> its delayed ones; you
## stay at its back -> its sweeps behind
func mood(e, use: Array) -> float:
	var k := 1.0
	if "delayed" in use: k *= minf(Strikes.num("react.roll_max", 3.0), 1.0 + e.rolls * Strikes.num("react.roll_k", 0.8))
	if "around" in use: k *= minf(Strikes.num("react.back_max", 4.0), 1.0 + e.back_t * Strikes.num("react.back_k", 1.5))
	return k


## you did something: only those that could see it take it in
func _saw(what: String) -> void:
	for e in g.enemies:
		if not is_instance_valid(e) or e.sk_on != 1 or not e.aggro or e.lost_t > 0.1 or _hid: continue
		var to := Vector2(g.player.x - e.x, g.player.z - e.z)
		if to.length() > 12.0 or Strikes.off_nose(e, to.x, to.y) > 80.0: continue
		if what == "roll": e.rolls += 1.0
		elif randf() < Strikes.num("react.drink", 0.6): e.react_t = Strikes.roll(Strikes.val("react.wait"))


## a monster whose table has a "phase" (bosses): at half its health a short beat, and from then on it has its second
## phase's attacks, longer combinations and shorter pauses
func _phase(e) -> void:
	# a gate's master turns at its own marks too (Gates._boss_tick)
	var to: int = maxi(int(e.get_meta("gph", 0)) + 1, 2 if e.hp <= e.max_hp * Strikes.num("phase.at", 0.5) else 1)
	if e.bph >= to or not e.sk_row.has("phase") or e.sk_ph in [1, 2] or e.stag > 0.0: return
	e.bph = to
	var q: Dictionary = {"name": "phase", "kind": "none", "armor": true, "active": 0.0, "recovery": 0.3, "windup": Strikes.num("phase.time", 1.6), "clip": "fight/phase" if e.look != null and e.look.fights else "roar", "cue": "phase_roar"}
	q.merge(e.sk_row.phase, true)
	g.strikes.begin(e, q, true)


# ---------------------------------------------------------------- the debug picture (admin menu)

func _show() -> void:
	for e in _tags.keys():
		if not debug or not is_instance_valid(e) or not e in g.enemies:
			for n in _tags[e]: if is_instance_valid(n): n.queue_free()
			_tags.erase(e)
	if not debug: return
	for e in g.enemies:
		if not is_instance_valid(e) or Vector2(e.x - g.player.x, e.z - g.player.z).length() > 20.0:
			if _tags.has(e): (_tags[e][0] as Label3D).visible = false; (_tags[e][1] as MeshInstance3D).visible = false
			continue
		if not _tags.has(e):
			var l := Label3D.new(); l.billboard = BaseMaterial3D.BILLBOARD_ENABLED; l.no_depth_test = true; l.font_size = 40; l.pixel_size = 0.0028; l.outline_size = 10
			var f := MeshInstance3D.new(); f.mesh = ImmediateMesh.new(); f.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var fm := StandardMaterial3D.new(); fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; fm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; fm.cull_mode = BaseMaterial3D.CULL_DISABLED
			f.material_override = fm
			add_child(l); add_child(f); _tags[e] = [l, f]
		var lb: Label3D = _tags[e][0]; var fan: MeshInstance3D = _tags[e][1]
		var y: float = Wild.gy(e.x, e.z)
		lb.visible = true; lb.position = Vector3(e.x, y + e.eye_y(0.0) * 2.0 + 0.45, e.z)
		if e.sk_on != 1: lb.text = "%s (the old way)" % ("awake" if e.aggro else "calm"); fan.visible = false; continue
		var part: String = ["pause %.1f" % maxf(0.0, e.cd), "wind-up %.2f" % (e.sk_T - e.sk_t), "%s %.2f" % ["locked" if e.sk_t < e.sk_T else "ACTIVE", e.sk_t - e.sk_T], "recovery %.2f" % (e.sk_end - e.sk_t)][e.sk_ph]
		lb.text = "%s%s\n%s%s\npoise %d / %d" % [e.ms, " (waits its turn)" if e.no_token and e.aggro else (" · noticing %d%%" % roundi(e.note * 100.0) if e.note > 0.0 else ""),
			(str(e.sk.name) + ": ") if e.sk_ph > 0 else "", part if e.aggro else "", roundi(e.pz), roundi(e.pz_max)]
		lb.modulate = Color("#9ad0ff") if not e.aggro else (Color("#ffe27a") if e.stag > 0.0 else Color("#ffd8c8"))
		fan.visible = e.sk_ph > 0
		if e.sk_ph <= 0: continue
		var pound := str(e.sk.get("kind", "")) == "pound"
		var c: Vector2 = e.sk_at if pound else Vector2(e.x, e.z)
		var half := PI if pound else deg_to_rad(float(e.sk.get("arc", 50.0)))
		var R: float = float(e.sk.R) if pound else e.near + float(e.sk.get("reach", 1.0))
		var way: Vector2 = e.sk_dir if e.sk_ph > 1 else Vector2(sin(e.yaw), cos(e.yaw))
		var L := 0.0; var w := 0.0   # (a strip: a charge, a beam, a front)
		if StrikeKinds.mine(e.sk):
			var G: Dictionary = g.strikes.kinds.ground(e)
			c = G.c; way = G.way; half = G.get("half", PI); R = G.get("R", 0.0); L = G.get("L", 0.0); w = G.get("w", 0.0)
		(fan.material_override as StandardMaterial3D).albedo_color = [Color.WHITE, Color(1.0, 0.8, 0.1, 0.35), Color(1.0, 0.1, 0.05, 0.6 if e.sk_t >= e.sk_T else 0.4), Color(0.2, 0.9, 0.3, 0.3)][e.sk_ph]
		var im: ImmediateMesh = fan.mesh; im.clear_surfaces(); im.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in 24:
			im.surface_add_vertex(Vector3.ZERO)
			for k in 2:
				var v := way.rotated(lerpf(-half, half, (i + k) / 24.0)) * R
				im.surface_add_vertex(Vector3(v.x, 0.0, v.y))
		var s := Vector2(-way.y, way.x) * w; var f := way * L
		for v: Vector2 in [s, -s, f - s, s, f - s, f + s]: im.surface_add_vertex(Vector3(v.x, 0.0, v.y))
		im.surface_end()
		fan.position = Vector3(c.x, y + 0.06, c.y)
