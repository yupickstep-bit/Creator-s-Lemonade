extends Node3D
class_name CombatFeel
## How a fight feels (owner asked, 20 Dec 2026; new, not from the JS original). A short freeze when your blow
## lands (hit-stop), a camera kick, knockback, staggers and bigger flinches on monsters, a hit sound and sparks
## for what you struck (bone, stone, armour, flesh...), a hit marker on the crosshair, warnings before monster
## attacks (a glint before a lunge, a ground mark before a slam), the last-moment dodge that slows the world for
## a breath, and stamina that rewards timing your clicks over holding the button down. And your own side of it (owner, 23 Dec
## 2026): what a blow you take does to your eyes, ears, hands and feet, being close to death, your swings in the air, bodies that land.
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
var kick_d := 12.0         # how fast that kick leaves the view (slower after a heavy blow you took)
var hurts: Array = []      # the blows you still see: [{a: where from (INF: nobody shows), m: its mark's time left, k: how heavy, 0..1, t: its red's time left, T}]
var words: Array = []      # small words beside the crosshair: [{txt, c, t: left}]
var near_k := 0.0          # how close to death you are, 0..1 (eased: it lets go as you heal)
var _owed := 0.0           # the share of your health taken since you last felt a blow, and the worst of what took it: {lost, a: where from, soaked}
var _worst := {}
var _felt_at := -10.0
var _seep := 0.0           # the same for what burning, poison and deep water take, a little every frame, and when you last saw it
var _seep_at := -10.0
var _jolt := Vector3.ZERO  # your hands thrown back: how hard (0..1), for how long still, to which side
var _dull := 0.0           # the world's sounds are dulled for this long still
var _beat := 0.0           # your heart's next beat, and what is left of the last one's swell on the screen
var _pulse := 0.0
var _sat := 1.0            # the colour left in the world, and how dull its sounds are, as last set
var _wet := 0.0
var src_player := false    # set while your own attack is landing (Game.player_fire, your shots)
var swing_mul := 1.0       # this swing's damage: clean strike or winded (set by Player.try_fire)
var landed := false        # did your last melee blow meet a foe (Game._player_fire)
var swing_dir := 0.0       # which way the melee blow landing now sweeps (-1 right to left, 1 left to right; Player.land_strike)
var riposte := false       # the blow landing now is a riposte
var last_e: WeakRef = null # the foe you last struck, and when, so its death can count as your kill
var last_t := 0
var _k := 1.0
var _sparks: Array = []
var _spark_i := 0
var _snd_t := {}
static var _glint_tex: Texture2D
static var _edge_tex: GradientTexture2D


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


## a number between the two of a pair in the data ([light, heavy]), k of the way
static func at(path: String, k: float, def := Vector2.ZERO) -> float:
	var v = D()
	for q in path.split("."):
		if not v is Dictionary or not v.has(q): return lerpf(def.x, def.y, k)
		v = v[q]
	return lerpf(float(v[0]), float(v[1]), k) if v is Array and v.size() > 1 else lerpf(def.x, def.y, k)


## the soft frame for the screen's edges, painted before the first blow and not in it
func _ready() -> void:
	if _edge_tex != null: return
	var gr := Gradient.new(); gr.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CUBIC
	gr.offsets = PackedFloat32Array([0.0, 0.5, 0.72, 1.0]); gr.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 0), Color(1, 1, 1, 0.42), Color.WHITE])
	_edge_tex = GradientTexture2D.new(); _edge_tex.gradient = gr; _edge_tex.width = 256; _edge_tex.height = 256
	_edge_tex.fill = GradientTexture2D.FILL_RADIAL; _edge_tex.fill_from = Vector2(0.5, 0.5); _edge_tex.fill_to = Vector2(1.0, 0.5)


## once a frame (real time). Returns how fast the world runs now: 1, a crawl during hit-stop, slower after a
## perfect dodge. Your own movement and the camera always run at full speed.
func tick(dt: float) -> float:
	stop_t = maxf(0.0, stop_t - dt); slow_t = maxf(0.0, slow_t - dt)
	dodge_cd -= dt; counter_t -= dt; mark_t -= dt; clean_t -= dt
	if not hurts.is_empty():
		for h in hurts: h.t -= dt; h.m -= dt
		hurts = hurts.filter(func(h): return h.t > 0.0 or h.m > 0.0)
	if not words.is_empty():
		for q in words: q.t -= dt
		words = words.filter(func(q): return q.t > 0.0)
	kick = kick.lerp(Vector2.ZERO, minf(1.0, dt * kick_d))
	if kick.length() < 0.002: kick_d = num("kick.decay", 12.0)
	_senses(dt)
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


func rumble(kind: String, k := 1.0) -> void:
	if not Settings.val("rumble"): return
	var pads := Input.get_connected_joypads()
	if pads.is_empty(): return
	var r = D().get("rumble", {}).get(kind, [])
	if r is Array and r.size() >= 3: Input.start_joy_vibration(pads[0], float(r[0]) * k, float(r[1]) * k, float(r[2]))


# ---------------------------------------------------------------- your blows

## what a blow with w sounds like in the air: {nm, vol, pitch, peak: seconds until it is loudest, which is to fall on the blow itself}
static func air_of(w: Dictionary, heavy: bool) -> Dictionary:
	var pat := "fist" if w.get("fist", false) else ("great" if DB.is_two(w) and w.get("pat", "") == "slash" else str(w.get("pat", "slash")))
	var L: Array = (D().get("swing", {}).get("heavy" if heavy else "light", {}) as Dictionary).get(pat, ["swing_light", -6.0, 1.0])
	return {"nm": str(L[0]), "vol": float(L[1]), "pitch": float(L[2]), "peak": num("swing.peak." + str(L[0]), 0.1) / float(L[2])}


## your blow is on its way (Player.strike): it is heard as it goes, and a heavy one has effort in it now and then
func whoosh(s: Dictionary) -> void:
	var q: Dictionary = s.air
	s.erase("air")
	var now := Time.get_ticks_msec()
	if now - int(_snd_t.get("air", -1000)) < 120: return   # (many quick fists are not a hum)
	_snd_t["air"] = now
	Sfx.play_bank("fight", q.nm, q.vol, q.pitch * randf_range(0.95, 1.05))
	if s.heavy and randf() < num("swing.grunt", 0.5):
		Sfx.play_bank("folk", ("woman" if str(Chars.body_look().get("sex", "m")) == "f" else "man") + "_work_0", num("swing.grunt_vol", -13.0), randf_range(0.92, 1.04), "Body")


## your blow met no foe (Game._player_fire): there is only its air, unless a wall stood within its reach. A blade rings off
## stone and throws sparks, a hammer knocks chips out of it, a fist only thuds; a tree takes all of them dully
func on_air(w: Dictionary, R: float) -> void:
	var p = g.player; var A: Vector3 = p.aim_dir(); var eye := Vector3(p.x, Player.EYE + p.jy, p.z)
	var pat := str(w.get("pat", "slash")); var hit_p := Vector3.INF; var d := 0.3
	while d < R:
		var q := eye + A * d
		if q.y < 0.05: break   # (into the ground)
		if g.dun.is_wall(q.x, q.z): hit_p = q - A * 0.05; break
		d += 0.08
	if pat == "whip": Sfx.play("whip", -8.0 if hit_p != Vector3.INF else -14.0)   # a whip cracks in the air too
	if hit_p == Vector3.INF or pat == "whip": return
	var t: int = g.wild.tile(floori(hit_p.x + A.x * 0.1), floori(hit_p.z + A.z * 0.1)) if g.dun == g.wild else -1
	if t == Wild.T_CHASM: return   # (a wall for your feet only)
	hit_p.y += p.ground_y(g)
	if t == Wild.T_TREE:
		play_at("hit_wood", hit_p, -8.0); spark(hit_p + A * 0.3, Color(str(D().materials.wood.spark)), 7, 2.6)
	elif pat == "fist": play_at("hit_stone", hit_p, -13.0); g.kit.play("burst", hit_p, {"look": "stone", "k": 0.35, "quiet": true, "world": true})   # (crumbs and a little dust: this close the round chips were white balls)
	elif not AttackFx.on() or g.kit == null: play_at("hit_stone" if pat == "hammer" else "hit_metal", hit_p, -9.0)
	elif pat == "hammer": g.kit.play("burst", hit_p, {"look": "stone", "k": 0.8, "world": true})
	else: g.kit.play("clang", hit_p, {"look": "steel", "world": true, "basis": AttackFx._along(Vector3(-A.x, 0.3, -A.z))})   # (its sparks fly back at you: thrown all ways, half of them went into the wall)
	kick_cam(-num("kick.melee", 0.008), 0.0)
	_jolt = Vector3(0.25, at("hurt.hands_s", 0.25, Vector2(0.2, 0.36)), 0.0)   # and the haft jumps in your hands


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
	if riposte: word("Riposte", Color("#9fe0ff"))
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


## how a foe of yours goes down: {w: its weight, heavy, mat}
func fall_of(e) -> Dictionary:
	var mat := mat_of(e)
	var w: float = float(e.m.get("s", 1.0)) * num("fall.weight." + mat, 1.0)
	return {"w": w, "heavy": w >= num("fall.heavy", 1.3), "mat": mat}


## a dead body is about to reach the ground at `at` (its true place): it is heard by its weight, and as its trunk lands real dust
## goes up; a big one is felt in the ground. Ghosts leave nothing to fall, slime only splashes
func body_down(at_p: Vector3, f: Dictionary) -> void:
	if f.mat == "ooze": play_at("hit_ooze", at_p, -8.0, 0.7)
	if f.w <= 0.0 or (g.dun == g.wild and g.wild.in_water(at_p.x, at_p.z)): return
	var h := float(f.heavy)
	g.kit.sound("body_heavy" if f.heavy else "body_light", at_p, at("fall.vol", h, Vector2(-7.0, -3.0)), clampf(1.25 - 0.25 * f.w, 0.8, 1.15))
	g.later(at("fall.lead", h, Vector2(0.21, 0.3)), func():
		if g.in_title: return
		var big: bool = f.w >= num("fall.ground", 1.6)
		g.kit.play("slam" if big else "puff", at_p, {"look": "stone", "k": minf(f.w, 3.5) * at("fall.dust", h, Vector2(1.9, 1.1)) * (0.4 if big else 1.0), "quiet": true, "world": true}))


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


## a blow took `lost` health from you (Player.hurt_by, or whatever else struck you): what you see, hear and feel of it goes by
## the share of your health it was. Blows close together (a flame, a pool, a volley's later shots) add up until the last one
## has rung out, and are then felt as one: never a buzz. src: who struck, if anybody; soaked: the share your armour stopped
func on_hurt(lost: float, src = null, soaked := 0.0) -> void:
	var p = g.player
	if lost <= 0.0 or p.max_hp <= 0.0 or g.dying >= 0.0: return
	p.hurt = 0.35
	var a := INF
	if src != null and is_instance_valid(src) and src is Node3D and src.get("x") != null:
		a = atan2(float(src.z) - p.z, float(src.x) - p.x)
		var h := _mark(a); h.a = a; h.m = 0.9
	_owed += lost / p.max_hp
	if lost > float(_worst.get("lost", 0.0)): _worst = {"lost": lost, "a": a, "soaked": soaked}
	_feel()


## one mark for each side you are struck from
func _mark(a: float) -> Dictionary:
	for q in hurts: if q.a == a or (a != INF and q.a != INF and absf(angle_difference(q.a, a)) < 0.35): return q
	hurts.append({"a": a, "m": 0.0, "k": 0.0, "t": 0.0, "T": 1.0})
	return hurts[-1]


## you feel what was taken since the last blow, as hard as all of it and from where the worst came: at once, or (asked every
## frame) as soon as the last one has rung out. now: however short ago that was
func _feel(now := false) -> void:
	if _worst.is_empty(): return
	var p = g.player; var full := num("hurt.full", 0.25)
	var k := clampf(_owed / full, num("hurt.least", 0.15), 1.0)
	if not now and g.time - _felt_at < at("hurt.gap", k, Vector2(0.42, 0.12)): return
	var a: float = _worst.a; var soaked: float = _worst.soaked
	var one := minf(1.0, float(_worst.lost) / p.max_hp / full)   # the worst blow alone: only a solid one moves you or makes your ears ring
	_felt_at = g.time; _owed = 0.0; _worst = {}
	var ahead := 0.5; var side := 0.0
	if a != INF: var rel := _screen_angle(a); ahead = cos(rel); side = sin(rel)
	var h := _mark(a)
	h.k = k; h.T = at("hurt.red_s", k, Vector2(0.28, 0.7)); h.t = h.T
	var kk := at("hurt.kick", k, Vector2(0.012, 0.07))   # your head goes the way it was struck: back from ahead, over to the left from the right
	kick_d = at("hurt.kick_back", k, Vector2(12.0, 7.0))
	kick_cam(kk * ahead, side * kk)
	_jolt = Vector3(k, at("hurt.hands_s", k, Vector2(0.2, 0.36)), side)
	rumble("hurt", k)
	if a != INF and one >= num("hurt.push_from", 0.4):
		p.thrown(Vector2(-cos(a), -sin(a)) * num("hurt.push", 0.6) * remap(one, num("hurt.push_from", 0.4), 1.0, 0.25, 1.0))
	var heavy := one >= num("hurt.heavy", 0.6)
	if heavy: _dull = num("hurt.dull_s", 0.9)
	Sfx.play_bank("fight", "hurt_heavy" if heavy else ("hurt_armor" if soaked >= num("hurt.armour", 0.25) else "hurt_flesh"),
		at("hurt.vol", k, Vector2(-9.0, -1.0)), at("hurt.pitch", k, Vector2(1.08, 0.94)), "Body")


## burning, poison and deep water take a little every frame: now and then you see, faintly, what they took
func seep(lost: float) -> void:
	_seep += lost / maxf(1.0, g.player.max_hp)
	if _seep < num("hurt.seep", 0.03) or g.time - maxf(_felt_at, _seep_at) < 0.6: return
	_seep = 0.0; _seep_at = g.time
	hurts.append({"a": INF, "m": 0.0, "k": num("hurt.least", 0.15), "t": 0.5, "T": 0.5})


## how a blow you took throws both your hands now: to the side, down and back (metres), w: how far they turn (radians)
func hands() -> Vector4:
	if g.dying >= 0.0: return Vector4(0.0, -0.7, 0.1, -0.6) * smoothstep(0.0, 0.7, g.dying)   # (they sink as you do)
	if _jolt.y <= 0.0: return Vector4.ZERO
	var T := at("hurt.hands_s", _jolt.x, Vector2(0.2, 0.36))
	var e := smoothstep(0.0, 0.18, 1.0 - _jolt.y / T) * smoothstep(0.0, 0.8, _jolt.y / T) * (1.0 if Settings.val("shake") else 0.4)
	var m := at("hurt.hands", _jolt.x, Vector2(0.02, 0.08)) * e
	return Vector4(-_jolt.z * m, -m * 0.6, m, deg_to_rad(at("hurt.hands_turn", _jolt.x, Vector2(5.0, 20.0))) * e)


## the side the last blow came from: -1 left .. 1 right
func last_side() -> float: return _jolt.z


## you go down (Game._go_down): your heart's last beats, your body on the ground, sound and light closing; wake: they open again
var dark := 0.0            # your eyes: 0 open .. 1 shut
var _last: Array = []      # what is still to be heard of it: [when, sound, dB]
func go_down() -> void:
	_feel(true)
	stop_t = 0.0; slow_t = 0.0; words = []
	_last = [] if g.player.swim or g.player.wading or g.transport.busy() else [[num("death.down_s", 0.8) - at("fall.lead", 0.0), "body_light", 2.0]]
	for b in D().get("death", {}).get("beats", []): _last.append([float(b[0]), "heart_1", float(b[1])])


func wake() -> void:
	_last = []; hurts = []; near_k = 0.0; _pulse = 0.0; _jolt = Vector3.ZERO; kick = Vector2.ZERO
	dark = 1.0 if num("death.s", 1.8) > 0.0 else 0.0; _dull = dark


## your body's own signs, every frame: near death your heart is heard, faster and faster, colour drains and the world's sounds
## go dull (they do for a moment after a heavy blow too). With "Screen shake" off nothing pulses and less colour goes
func _senses(dt: float) -> void:
	_jolt.y = maxf(0.0, _jolt.y - dt)
	var p = g.player
	if p == null: return
	var still: bool = g.in_title or g.paused()   # a page is open: you hear the page
	var two: bool = g.split != null and g.split.on   # (Player 2 sees and hears the same world)
	if g.dying >= 0.0 and not still:
		var u := clampf(g.dying / maxf(0.01, num("death.s", 1.8)), 0.0, 1.0)
		var shut: Array = D().get("death", {}).get("dark", [0.5, 0.93])
		dark = smoothstep(float(shut[0]), float(shut[1]), u); near_k = move_toward(near_k, 1.0, dt * 4.0); _pulse *= exp(-dt * 3.0)
		for q in _last.duplicate():
			if g.dying < q[0]: continue
			_last.erase(q); Sfx.play_bank("fight", q[1], q[2], 0.92, "Body")
			if q[1] == "heart_1": _pulse = 1.0
		_dull = 0.5
	elif not still:
		_feel()
		_dull = maxf(0.0, _dull - dt); dark = move_toward(dark, 0.0, dt / num("death.open_s", 1.4))
		var from := num("near.from", 0.3); var hs: float = p.hp / maxf(1.0, p.max_hp)
		var want := 0.0 if hs >= from or p.hp <= 0.0 else lerpf(num("near.least", 0.35), 1.0, clampf((from - hs) / maxf(0.01, from - num("near.full", 0.06)), 0.0, 1.0))
		near_k = move_toward(near_k, want, dt * num("near.on" if want > near_k else "near.off", 2.5 if want > near_k else 0.7))
		_pulse *= exp(-dt * 4.5)
		_beat -= dt
		if near_k > 0.05 and _beat <= 0.0 and want > 0.0:
			_beat = at("near.beat_s", near_k, Vector2(1.15, 0.52)); _pulse = 1.0
			Sfx.play_bank("fight", "heart_1" if near_k > 0.7 else "heart_0", at("near.vol", near_k, Vector2(-7.0, 3.0)), 1.0, "Body")
	if g.in_title: near_k = 0.0; _dull = 0.0; dark = 0.0; hurts.clear(); _owed = 0.0; _worst = {}
	var calm := 1.0 if Settings.val("shake") else 0.5
	var sat := 1.0 - (0.0 if two else num("near.drain", 0.65) * near_k * calm)
	if sat < 1.0 or _sat < 1.0: g.env.adjustment_saturation = sat
	_sat = sat
	_muffle(0.0 if still or two else maxf(num("near.dull", 0.4) * near_k, clampf(_dull / 0.5, 0.0, 1.0)) + dark * 0.6)


## how dull the world's sounds are, 0..1 (your own body's go on their own bus and stay clear)
func _muffle(k: float) -> void:
	if k == _wet: return
	_wet = k
	var i := AudioServer.get_bus_index("SFX")
	if i < 0: return
	if AudioServer.get_bus_effect_count(i) == 0:
		var nf := AudioEffectLowPassFilter.new(); nf.db = AudioEffectFilter.FILTER_12DB
		AudioServer.add_bus_effect(i, nf)
	AudioServer.set_bus_effect_enabled(i, 0, k > 0.01)
	(AudioServer.get_bus_effect(i, 0) as AudioEffectFilter).cutoff_hz = 20000.0 * pow(num("hurt.dull_hz", 650.0) / 20000.0, k)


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
	# what a blow took: red at the edges, most on the side it came from; and an arc round the crosshair that way
	for h in hurts:
		var way := Vector2.ZERO
		if h.a != INF:
			var rel := _screen_angle(h.a)
			way = Vector2(sin(rel), -cos(rel))
			if h.m > 0.0:   # (light red on a dark rim: a thin dark line was lost before a dungeon's brick)
				var r := minf(V.x, V.y) * 0.2; var from := rel - PI / 2.0 - 0.32; var al: float = lerpf(0.6, 0.9, h.k) * h.m / 0.9; var w := lerpf(3.5, 7.0, h.k)
				c.draw_arc(ctr, r, from, from + 0.64, 16, Color(0.08, 0.0, 0.0, al * 0.55), w + 3.0)
				c.draw_arc(ctr, r, from, from + 0.64, 16, Color(1.0, 0.27, 0.2, al), w)
		if h.t > 0.0: edges(c, V, Color(0.62, 0.02, 0.02, at("hurt.red", h.k, Vector2(0.2, 0.9)) * smoothstep(0.0, 1.0, h.t / h.T)), way * num("hurt.lean", 0.14))
	# close to death: dark edges that swell with every beat of your heart
	if near_k > 0.0:
		var pk := _pulse if Settings.val("shake") else 0.35
		edges(c, V, Color(0.07, 0.0, 0.0, num("near.dark", 0.8) * near_k))
		edges(c, V, Color(0.6, 0.02, 0.02, (0.25 + 0.5 * pk) * near_k))
	for i in words.size():
		var q: Dictionary = words[i]
		UIFont.text(c, ctr + Vector2(at("words.at", 0.0, Vector2(30, 5)), at("words.at", 1.0, Vector2(30, 5)) + i * 17.0), q.txt, int(num("words.size", 15)), Color(q.c, clampf(q.t / 0.35, 0.0, 1.0)))


## the screen's edges in a colour, the middle left clear. way: the clear middle moves off that way, so that side is the strongest
func edges(c: Control, V: Vector2, col: Color, way := Vector2.ZERO, from := Vector2.ZERO) -> void:
	var T := _edge_tex.get_size() / 1.45   # (a piece of it: drawn whole it lay over the other player's half too)
	c.draw_texture_rect_region(_edge_tex, Rect2(from, V), Rect2((Vector2(0.225, 0.225) + way) * T, T), col)


## a small word about you, beside the crosshair for a moment (Game.say_p); the same one again only stays longer
func word(txt: String, c: Color) -> void:
	txt = txt.left(1).to_upper() + txt.substr(1).to_lower()
	for q in words: if q.txt == txt: q.t = num("words.s", 1.1); return
	words.append({"txt": txt, "c": c, "t": num("words.s", 1.1)})
	if words.size() > 2: words.pop_front()


## the crosshair's hit marker: four short ticks; a gold ring for a clean strike
func draw_mark(c: Control, ctr: Vector2) -> void:
	if mark_t > 0.0:
		var a := clampf(mark_t / 0.12, 0.0, 1.0)
		var col := Color(mark_c.r, mark_c.g, mark_c.b, 0.95 * a)
		for s in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
			c.draw_line(ctr + s * 5.0, ctr + s * 11.0, col, 2.0)
	if clean_t > 0.0:
		c.draw_arc(ctr, 14.0, 0.0, TAU, 24, Color(1.0, 0.84, 0.35, clampf(clean_t / 0.15, 0.0, 1.0) * 0.8), 1.5)
