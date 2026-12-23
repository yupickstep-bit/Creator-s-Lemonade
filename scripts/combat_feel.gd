extends Node3D
class_name CombatFeel
## How a fight feels (owner asked, 20 Dec 2026; new, not from the JS original). A short freeze when your blow
## lands (hit-stop), a camera kick, knockback, staggers and bigger flinches on monsters, a hit sound and sparks
## for what you struck (bone, stone, armour, flesh...), a hit marker on the crosshair, warnings before monster
## attacks (a glint before a lunge, a ground mark before a slam), the last-moment dodge that slows the world for
## a breath, and stamina that rewards timing your clicks over holding the button down.
## Every number is in data/combat_feel.json. Settings: 'hitstop' (freeze and slow motion), 'shake' (camera kicks),
## 'rumble' (controller). Nothing here is saved.

const DATA := "res://data/combat_feel.json"
const MELEE := ["slash", "dagger", "hammer", "whip", "fist"]
static var _D := {}

var g
var stop_t := 0.0          # hit-stop left (real seconds)
var _stop_ms := -100000    # when the last hit-stop began
var slow_t := 0.0          # the perfect dodge's slow motion left (real seconds)
var slow_k := 1.0
var dodge_cd := 0.0
var counter_t := 0.0       # after a perfect dodge: your next blow is a riposte
var mark_t := 0.0          # the crosshair's hit marker
var mark_c := Color.WHITE
var clean_t := 0.0         # a clean strike just landed: a ring round the crosshair
var kick := Vector2.ZERO   # the camera's kick: pitch, roll (radians)
var hurts: Array = []      # where blows came from: [{a: angle, t}]
var src_player := false    # set while your own attack is landing (Game.player_fire, your shots)
var swing_mul := 1.0       # this swing's damage: clean strike or winded (set by Player.try_fire)
var swing_dir := 0.0       # which way the melee blow landing now sweeps (-1 right to left, 1 left to right; Player.land_strike)
var riposte := false       # the blow landing now is a riposte
var last_e: WeakRef = null # the foe you last struck, and when, so its death can count as your kill
var last_t := 0
var _k := 1.0
var _sparks: Array = []
var _spark_i := 0
var _snd_t := {}
static var _glint_tex: Texture2D


static func D() -> Dictionary:
	if _D.is_empty():
		var f := FileAccess.open(DATA, FileAccess.READ)
		if f:
			var j = JSON.parse_string(f.get_as_text())
			if j is Dictionary: _D = j
	return _D


static func num(path: String, def := 0.0) -> float:
	var v = D()
	for k in path.split("."):
		if not v is Dictionary or not v.has(k): return def
		v = v[k]
	return float(v)


## once a frame (real time). Returns how fast the world runs now: 1, a crawl during hit-stop, slower after a
## perfect dodge. Your own movement and the camera always run at full speed.
func tick(dt: float) -> float:
	stop_t = maxf(0.0, stop_t - dt); slow_t = maxf(0.0, slow_t - dt)
	dodge_cd -= dt; counter_t -= dt; mark_t -= dt; clean_t -= dt
	if not hurts.is_empty():
		for h in hurts: h.t -= dt
		hurts = hurts.filter(func(h): return h.t > 0.0)
	kick = kick.lerp(Vector2.ZERO, minf(1.0, dt * num("kick.decay", 12.0)))
	if g.player and g.player.cam and not g.in_title:
		g.player.cam.rotation.x = kick.x; g.player.cam.rotation.z = kick.y
	var k := 1.0
	if stop_t > 0.0: k = num("hitstop.k", 0.04)
	elif slow_t > 0.0:
		var s0 := num("dodge.slow_s", 0.8)
		var e := clampf(slow_t / maxf(0.01, s0 * 0.35), 0.0, 1.0)   # the last third eases back to full speed
		k = lerpf(1.0, slow_k, e)
	if k != _k:
		_k = k; EnemyLook.time_k = k
	return k


## how fast your weapon's swing plays: held for the hit-stop, so the blade bites
func vm_k() -> float:
	return num("hitstop.vm_k", 0.1) if stop_t > 0.0 else 1.0


func stop(v: float) -> void:
	if v <= 0.0 or not Settings.val("hitstop"): return
	var now := Time.get_ticks_msec()
	if v < num("hitstop.small", 0.05) and now - _stop_ms < int(num("hitstop.min_gap", 0.25) * 1000.0): return
	_stop_ms = now
	stop_t = maxf(stop_t, minf(v, num("hitstop.max", 0.16)))


func kick_cam(pitch: float, roll: float) -> void:
	if not Settings.val("shake"): return
	var mx := num("kick.max", 0.07)
	kick = Vector2(clampf(kick.x + pitch, -mx, mx), clampf(kick.y + roll, -mx, mx))


func rumble(kind: String) -> void:
	if not Settings.val("rumble"): return
	var pads := Input.get_connected_joypads()
	if pads.is_empty(): return
	var r = D().get("rumble", {}).get(kind, [])
	if r is Array and r.size() >= 3: Input.start_joy_vibration(pads[0], float(r[0]), float(r[1]), float(r[2]))


# ---------------------------------------------------------------- your blows

## a heavy-weight foe (a boss, a giant) is pushed and staggered less
func _mass(e) -> float:
	if e.ai in ["colo", "spawner"] or e.inert or e.dormant: return 0.0
	var k := 1.0 / maxf(1.0, float(e.m.get("s", 1.0)) / num("react.mass_size", 1.3))
	if e.m.get("boss", false): k *= num("react.boss_mul", 0.2)
	return k


## your blow is about to land: the riposte after a perfect dodge hits harder
func bonus(d: float) -> float:
	riposte = false
	if src_player and counter_t > 0.0:
		counter_t = 0.0; riposte = true
		return d * num("dodge.counter_mul", 1.5)
	return d


## your blow landed (Game.hit): freeze, kick, marker, knockback, stagger, flinch
func on_hit(e, d: float, w: Dictionary, crit: bool) -> void:
	var heavy: bool = w.get("heavy", false) or riposte
	var share := d / maxf(1.0, e.max_hp)
	var big := share >= num("hitstop.big_share", 0.25)
	var pat := str(w.get("pat", ""))
	var melee := pat in MELEE
	var st := 0.0
	if riposte: st = num("hitstop.riposte", 0.09)
	elif heavy: st = num("hitstop.heavy", 0.075)
	elif big: st = num("hitstop.big", 0.055)
	elif crit: st = num("hitstop.crit", 0.045)
	elif melee: st = num("hitstop.light", 0.022)
	else: st = num("hitstop.ranged", 0.0)
	stop(st)
	if melee or heavy or crit:
		var kk := num("kick.heavy", 0.014) if heavy or big else num("kick.melee" if melee and src_player else "kick.hit", 0.004)
		# the view is jolted the way the blade was going (a cut from the right rolls it left), else a random side
		var side: float = swing_dir if melee and src_player and swing_dir != 0.0 else (0.0 if not heavy else (1.0 if randf() < 0.5 else -1.0))
		kick_cam(-kk, kk * num("kick.roll", 0.6) * side)
	mark_t = num("marker.time", 0.16); mark_c = Color("#ffd34d") if crit or riposte else Color.WHITE
	if riposte: g.pop_text(e, "RIPOSTE", Color("#9fe0ff"))
	if heavy: rumble("heavy")
	last_e = weakref(e); last_t = Time.get_ticks_msec()
	# knockback, lean and stagger
	var mass := _mass(e)
	if mass <= 0.0: return
	var kd := 0.0
	if riposte: kd = num("react.knock.riposte", 1.4)
	elif heavy and melee: kd = num("react.knock.heavy", 1.1)
	elif crit and melee: kd = num("react.knock.crit", 0.35)
	if pat == "hammer": kd = maxf(kd, num("react.knock.hammer", 0.6))
	if kd > 0.0: push(e, Vector2(e.x - g.player.x, e.z - g.player.z), kd * mass)
	var tl := num("react.tilt.heavy", 0.28) if heavy else (num("react.tilt.crit", 0.16) if crit or big else num("react.tilt.light", 0.07))
	e.tilt = maxf(e.tilt, tl * minf(1.0, mass * 2.0))
	if heavy or crit or big: e.big_hit = true
	if e.sk_on == 1: g.strikes.struck(e, w, heavy, crit)   # a monster with a table has a hidden bar of its own (strikes.gd)
	else: _poise(e, d * (num("react.poise.heavy_mul", 2.0) if heavy else 1.0), heavy and melee)


## shove a foe along dir by about dist tiles, smoothly (Enemy.tick moves it and lets the push fade)
func push(e, dir: Vector2, dist: float) -> void:
	if dir.length_squared() < 1e-6 or dist <= 0.0: return
	e.kb += dir.normalized() * dist * num("react.knock.decay", 9.0)


func _poise(e, amt: float, heavy_melee: bool) -> void:
	if e.poise_imm > 0.0: return
	var boss: bool = e.m.get("boss", false)
	var elite: bool = e.has_meta("elite") or e.m.get("elder", false)
	var cap: float = e.max_hp * num("react.poise." + ("boss" if boss else ("elite" if elite else "normal")), 0.35)
	e.poise += amt
	if (heavy_melee and not boss and not elite) or e.poise >= cap:   # heavy blows always stagger ordinary foes
		stagger(e, num("react.poise.time_boss" if boss else "react.poise.time", 0.55))
		e.poise = 0.0; e.poise_imm = num("react.poise.imm_boss" if boss else "react.poise.imm", 1.2)
		if boss or elite: g.pop_text(e, "STAGGERED", Color("#ffdf6b"))


## the foe reels: it can't move or attack for t, and any attack it was winding up is lost
func stagger(e, t: float) -> void:
	e.stunT = maxf(e.stunT, t)
	e.tell = 0.0; e.tell_k = ""; e.lungeW = 0.0; e.chW = 0.0; e.rollW = 0.0; e.wind = 0.0; e.hold_t = 0.0
	e.chargeT = 0.0; e.rollT = 0.0; e.leapT = 0.0; e.ch_len = 0.85
	if e.sk_ph > 0: g.strikes.stop(e)   # and the blow it had begun
	e.cancel_n += 1
	e.big_hit = true
	play_at("stagger", Vector3(e.x, 1.0, e.z), -10.0)


## a foe died: if your blow did it, a longer freeze and a kill marker
func on_kill(e) -> void:
	if last_e == null or last_e.get_ref() != e or Time.get_ticks_msec() - last_t > 250: return
	stop(num("hitstop.boss_kill", 0.16) if e.m.get("boss", false) else num("hitstop.kill", 0.05))
	mark_t = num("marker.kill_time", 0.3); mark_c = Color("#ff5a4a")
	kick_cam(-num("kick.kill", 0.008), 0.0)
	rumble("kill")


# ---------------------------------------------------------------- what a foe is made of

func mat_of(e) -> String:
	if e.has_meta("mat"): return str(e.get_meta("mat"))
	var F := D()
	var mat := ""
	var id := str(e.m.get("gmodel", ""))
	if id == "" and e.look: id = str(e.look.id)
	for k in F.get("by_model", {}):
		if id.begins_with(k): mat = F.by_model[k]; break
	if mat == "": mat = str(F.get("by_body", {}).get(str(e.m.get("body", "")), ""))
	if mat == "":
		var nm := str(e.m.get("name", "")).to_lower()
		for k in F.get("by_name", {}):
			if nm.contains(k): mat = F.by_name[k]; break
	if mat == "" or not F.get("materials", {}).has(mat): mat = str(F.get("default", "flesh"))
	e.set_meta("mat", mat)
	return mat


## the sound and sparks of a blow landing on e (every hit: yours, a pet's, a companion's)
func hit_fx(e, mine: bool) -> void:
	var M: Dictionary = D().get("materials", {}).get(mat_of(e), {})
	var at := Vector3(e.x, e.eye_y(g.time), e.z)
	play_at(str(M.get("snd", "hit")), at, -9.0 if mine else -14.0)
	if Quality.level <= 0: return
	var sc = M.get("spark", "#ffffff")
	var c := Color(e.m.get("c", "#6fd05a")) if sc == "body" else Color(str(sc))
	var n := int(M.get("n", 5))
	if not mine: n = maxi(2, n / 2)
	spark(at + Vector3(0, Wild.gy(e.x, e.z), 0), c, n, float(M.get("v", 2.5)))


## a sound, quieter with distance, and never ten copies in the same instant
func play_at(nm: String, at: Vector3, vol: float, pitch := 1.0) -> void:
	var now := Time.get_ticks_msec()
	if now - int(_snd_t.get(nm, -100000)) < int(num("sound_gap_ms", 35)): return
	_snd_t[nm] = now
	var dd := 0.0
	if g.player: dd = Vector2(at.x - g.player.x, at.z - g.player.z).length()
	Sfx.play(nm, vol - clampf(dd * 0.9, 0.0, 22.0), pitch)


func spark(at: Vector3, c: Color, n: int, v: float) -> void:
	if _sparks.is_empty(): _make_sparks()
	var p: CPUParticles3D = _sparks[_spark_i]
	_spark_i = (_spark_i + 1) % _sparks.size()
	p.global_position = at
	p.color = c
	p.amount = clampi(n, 1, 12)
	p.initial_velocity_min = v * 0.5; p.initial_velocity_max = v
	p.restart()
	p.emitting = true


func _make_sparks() -> void:
	var qm := QuadMesh.new(); qm.size = Vector2(0.045, 0.045)   # small round drops and chips (they were flat pink squares)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.vertex_color_use_as_albedo = true; mat.vertex_color_is_srgb = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var gr := Gradient.new(); gr.offsets = PackedFloat32Array([0.0, 0.6, 1.0]); gr.colors = PackedColorArray([Color.WHITE, Color.WHITE, Color(1, 1, 1, 0)])
	var dot := GradientTexture2D.new(); dot.gradient = gr; dot.width = 32; dot.height = 32
	dot.fill = GradientTexture2D.FILL_RADIAL; dot.fill_from = Vector2(0.5, 0.5); dot.fill_to = Vector2(1.0, 0.5)
	mat.albedo_texture = dot
	var thin := Curve.new(); thin.add_point(Vector2(0.0, 1.0)); thin.add_point(Vector2(0.5, 0.8)); thin.add_point(Vector2(1.0, 0.0))
	qm.material = mat
	for i in 8:
		var p := CPUParticles3D.new()
		p.mesh = qm; p.one_shot = true; p.explosiveness = 1.0; p.emitting = false
		p.lifetime = 0.35; p.local_coords = false
		p.direction = Vector3(0, 1, 0); p.spread = 180.0; p.gravity = Vector3(0, -9.0, 0)
		p.scale_amount_min = 0.4; p.scale_amount_max = 1.3; p.scale_amount_curve = thin
		add_child(p)
		_sparks.append(p)


# ---------------------------------------------------------------- warnings before monster attacks

## how long a monster's attack k waits after it starts: the attack's own swing is the warning. 0 = at once
## (the move already warns you its own way: a charge, a ground mark, a beam).
func tell_for(e, k: String) -> float:
	var W: Dictionary = D().get("windup", {})
	if k in W.get("no_tell", []): return 0.0
	if k == "special" and str(e.m.get("body", "")) in W.get("special_own", []): return 0.0
	var big: bool = e.m.get("boss", false) or e.m.get("elder", false) or e.has_meta("elite")
	return float(W.get("tell_boss" if big else "tell", 0.22))


## an attack is coming: a glint where it will come from (bigger for bosses and lunges)
func warn(e, kind := "tell", t := 0.3) -> void:
	var big: bool = e.m.get("boss", false) or e.m.get("elder", false) or e.has_meta("elite")
	var sz := num("windup.glint_lunge", 0.9) if kind == "lunge" else (num("windup.glint_boss", 0.55) if big else num("windup.glint", 0.26))
	var el := str(e.m.get("el", ""))
	var c := Color("#fff1c8")
	if el != "" and DB.EL.has(el): c = Color(DB.EL[el].c).lerp(Color.WHITE, 0.35)
	if kind == "lunge": c = Color("#ffcf6a")
	glint(e, c, sz, t)
	if kind == "lunge" or big: play_at("glint", Vector3(e.x, 1.0, e.z), -12.0)


func glint(e, c: Color, sz: float, t: float) -> void:
	if g.player == null: return
	if _glint_tex == null: _glint_tex = _star()
	var s := Sprite3D.new()
	s.texture = _glint_tex; s.billboard = BaseMaterial3D.BILLBOARD_ENABLED; s.shaded = false
	s.modulate = c; s.pixel_size = sz / 64.0; s.no_depth_test = true; s.render_priority = 2
	var B: Array = g.kit.blade(e) if e.sk_on == 1 and g.kit != null else []
	var k := 1.0
	if not B.is_empty():   # on the blade it raises, and it goes up with it
		k = maxf(0.01, (B[0] as Node3D).global_basis.get_scale().x)
		(B[0] as Node3D).add_child(s); s.position = (B[1] as Vector3).lerp(B[2], 0.6)
	else:
		var to := Vector2(g.player.x - e.x, g.player.z - e.z).normalized()
		e.add_child(s)   # (it goes with a monster that steps in)
		s.global_position = Vector3(e.x + to.x * e.cr * 0.9, e.eye_y(g.time) + float(e.m.get("s", 1.0)) * 0.15 + Wild.gy(e.x, e.z), e.z + to.y * e.cr * 0.9)
	s.scale = Vector3.ONE * 0.2 / k
	var T := clampf(t, 0.15, 1.0)
	var tw := s.create_tween()
	tw.tween_property(s, "scale", Vector3.ONE * 1.2 / k, T * 0.55).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(s, "rotation:z", 0.8, T)
	tw.tween_property(s, "modulate:a", 0.0, T * 0.45)
	tw.tween_callback(s.queue_free)


## a four-pointed star of light, painted once in code
static func _star() -> Texture2D:
	var N := 64
	var img := Image.create(N, N, false, Image.FORMAT_RGBA8)
	for y in N:
		for x in N:
			var dx := (x - N / 2.0 + 0.5) / (N / 2.0); var dy := (y - N / 2.0 + 0.5) / (N / 2.0)
			var r := sqrt(dx * dx + dy * dy)
			var ray := maxf(0.0, 1.0 - absf(dx) * 9.0) * maxf(0.0, 1.0 - absf(dy)) + maxf(0.0, 1.0 - absf(dy) * 9.0) * maxf(0.0, 1.0 - absf(dx))
			var core := maxf(0.0, 1.0 - r * 3.2)
			var a := clampf(ray * 0.9 + core * core * 1.2, 0.0, 1.0)
			img.set_pixel(x, y, Color(1, 1, 1, a))
	return ImageTexture.create_from_image(img)


# ---------------------------------------------------------------- your dodge

## an attack reaches you: true if your roll carried you through it (and a last-moment roll is a perfect dodge)
func dodged(src = null) -> bool:
	var p = g.player
	if p == null or p.dash_t <= -0.1: return false
	if p.roll_t >= 0.0 and p.roll_t <= num("dodge.perfect", 0.2) and dodge_cd <= 0.0: perfect(src)
	return true


func perfect(_src = null) -> void:
	var p = g.player
	dodge_cd = num("dodge.cooldown", 2.5)
	counter_t = num("dodge.counter_s", 1.4)
	if Settings.val("hitstop"):
		slow_t = num("dodge.slow_s", 0.8); slow_k = num("dodge.slow_k", 0.35)
	p.stam = minf(p.stam_max(), p.stam + num("dodge.stamina_back", 10.0))
	if p.exh and p.stam >= p.stam_max() * 0.25: p.exh = false
	g.say_p("PERFECT DODGE", Color("#9fe0ff"))
	Sfx.play("perfect", -6.0)
	rumble("perfect")
	if g.quests: g.quests.life_add("perfectDodges")
	if g.powers: g.powers.on_dodge()


## a blow reached you (Player.hurt_by): the camera is knocked away from it, and the HUD shows where it came from
func on_hurt(lost: float, src) -> void:
	var p = g.player
	var share := lost / maxf(1.0, p.max_hp)
	var kk := num("kick.hurt_big", 0.05) if share >= num("kick.big_share", 0.15) else num("kick.hurt", 0.028)
	var side := 0.0
	if src != null and is_instance_valid(src) and src is Node3D and src.get("x") != null:
		var a := atan2(float(src.z) - p.z, float(src.x) - p.x)
		hurts.append({"a": a, "t": 0.9})
		var rel := _screen_angle(a)
		side = sin(rel)
	kick_cam(kk * 0.5, -side * kk)
	rumble("hurt")


## a world direction (angle in x/z) as a screen angle: 0 straight ahead, positive to the right
func _screen_angle(a: float) -> float:
	var p = g.player
	var fwd := Vector2(-sin(p.yaw), -cos(p.yaw)); var right := Vector2(cos(p.yaw), -sin(p.yaw))
	var dir := Vector2(cos(a), sin(a))
	return atan2(dir.dot(right), dir.dot(fwd))


# ---------------------------------------------------------------- the HUD's share (drawn by hud.gd)

func draw_hud(c: Control, V: Vector2, ctr: Vector2) -> void:
	var p = g.player
	# the world slowed by a perfect dodge: a cool tint and a bright edge
	if slow_t > 0.0:
		var a := clampf(slow_t / 0.3, 0.0, 1.0)
		c.draw_rect(Rect2(Vector2.ZERO, V), Color(0.55, 0.78, 1.0, 0.07 * a))
		for i in 6: c.draw_rect(Rect2(Vector2(i * 5, i * 5), V - Vector2(i * 10, i * 10)), Color(0.75, 0.9, 1.0, 0.1 * a * (1.0 - i / 6.0)), false, 5.0)
	# low health: the edges pulse red
	if p.hp > 0.0 and p.hp < p.max_hp * 0.25:
		var pk := 0.5 + 0.5 * sin(g.time * 6.0)
		var a2: float = (0.14 + 0.1 * pk) * (1.0 - p.hp / (p.max_hp * 0.25) * 0.5)
		for i in 8: c.draw_rect(Rect2(Vector2(i * 7, i * 7), V - Vector2(i * 14, i * 14)), Color(0.55, 0.02, 0.02, a2 * (1.0 - i / 8.0)), false, 7.0)
	# where the last blows came from
	for h in hurts:
		var ang := -PI / 2.0 + _screen_angle(h.a)
		var al: float = clampf(h.t / 0.9, 0.0, 1.0)
		c.draw_arc(ctr, minf(V.x, V.y) * 0.2, ang - 0.32, ang + 0.32, 16, Color(0.9, 0.12, 0.08, 0.75 * al), 7.0)


## the crosshair's hit marker: four short ticks; a gold ring for a clean strike
func draw_mark(c: Control, ctr: Vector2) -> void:
	if mark_t > 0.0:
		var a := clampf(mark_t / 0.12, 0.0, 1.0)
		var col := Color(mark_c.r, mark_c.g, mark_c.b, 0.95 * a)
		for s in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
			c.draw_line(ctr + s * 5.0, ctr + s * 11.0, col, 2.0)
	if clean_t > 0.0:
		c.draw_arc(ctr, 14.0, 0.0, TAU, 24, Color(1.0, 0.84, 0.35, clampf(clean_t / 0.15, 0.0, 1.0) * 0.8), 1.5)
