class_name EnemyLook
extends Node3D
## The art-pack model a monster wears in place of its old puffed pixel sprite (Batch 4 creatures).
## Visual only: the Enemy keeps its own size (m.s), hitbox (cr), speed, damage and ids. Which model each monster
## gets, its clips and size tweaks are in data/enemy_models.json. make() returns null when there is no model
## (or it fails to load), and the Enemy then builds its old body as before.
## The model plays clips for what the Enemy is doing: idle / walk / run / wind-up / attack / hit / death
## (fly clips while it flies, sleep while a boss is dormant). Far-away models animate less often
## (scripts/quality/distance_anim_lod.gd) and off-screen ones not at all.

const DATA := "res://data/enemy_models.json"
const MODELS := "res://assets/models/creatures/%s/%s.glb"
const OVERLAY_SHADER := preload("res://scripts/creatures/enemy_flash.gdshader")
const LOD_SCRIPT := preload("res://scripts/quality/distance_anim_lod.gd")
## the loop clips: these play on repeat, everything else plays once
const LOOPS := ["idle", "walk", "run", "sleep", "fly_idle", "fly_move", "windup"]

static var _d := {}
static var _scenes := {}     # glb path -> PackedScene (false if it failed to load)
static var _boxes := {}      # model id -> AABB of the model at rest
static var _looped := {}     # model id -> true once its loop clips are set to loop
static var _mats := {}       # tinted copies of the pack materials, shared by every monster of one colour
static var _lifts := {}      # "id/clip" -> how high a flying clip lifts the root bone (model metres)
static var _overlay: ShaderMaterial
static var corpses := 0      # dying bodies still on screen
static var time_k := 1.0     # how fast fights run (CombatFeel: hit-stop and the perfect dodge's slow motion)

var en: Enemy
var id := ""                 # creature id, "people:<look>" or "wisp"
var C := {}                  # this model's clips (rig merged with its own entry)
var model: Node3D
var anim: AnimationPlayer
var wisp: Wisp
var meshes: Array = []       # every GeometryInstance3D, for the flash overlay
var yaw_off := 0.0
var cur := ""                # the clip slot playing now
var once_t := 0.0            # time left on a one-shot clip (attack, hit)
var hit_cd := 0.0
var dead := false
var _fl0 := 0.0
var _last_pos := Vector3.INF
var _over := false
var _home := ""              # where a corpse fell (floor, wild, town): it goes at once if you leave
var box_h := 1.0            # the model's own height, in its own units (sizes what it holds)
var half_h := 0.0           # half the model's height in metres (a water monster swims by its centre, Enemy._aqua)
var aq_c := false           # a water monster's model: centred on the Enemy's origin, not standing on it
var foot := 0.0             # the model's half footprint in metres, from its origin (Enemy.wall_r keeps it out of walls)
var _y0 := 0.0               # the model's own height offset, before a flying clip's lift is taken off
var _lift_to := 0.0          # where the model's height is easing to (a flying clip's lift taken off) ...
var _lift_v := 0.0           # ... and how fast (over the clip's blend)
var vs := 0.0                # the body's speed, smoothed (tiles/s): walk or run, and how fast the feet go
var _walk_t := 0.0           # it keeps walking this long after it last moved (no flicker on a stop-start step)
var _clip_s := 1.0           # the size the walk/run speeds scale by (the monster's s)


static func data() -> Dictionary:
	if _d.is_empty():
		var f := FileAccess.open(DATA, FileAccess.READ)
		if f: _d = JSON.parse_string(f.get_as_text())
	return _d


## which model this monster wears: a creature id, "people:<look>", "wisp", or "" for its old body
static func resolve(m: Dictionary) -> String:
	var D := data()
	if D.is_empty(): return ""
	var body := str(m.get("body", ""))
	if YourArt.image("body:" + body) != null: return ""   # the player drew this body themselves: keep their picture
	var r := ""
	var nm := str(m.get("name", "")).trim_prefix("Alpha ")
	if D.by_name.has(nm): r = D.by_name[nm]
	if r == "":
		for f in D.by_field:
			if m.has(f) and str(m[f]) != "": r = str(D.by_field[f]).replace("{v}", str(m[f])); break
	if r == "" and m.get("elder", false) and D.by_body_elder.has(body): r = D.by_body_elder[body]
	if r == "": r = D.by_body.get(body, "")
	return "" if r == "old" else r


static func make(m: Dictionary, e: Enemy = null) -> EnemyLook:
	var key := resolve(m)
	if key == "": return null
	var L := EnemyLook.new(); L.id = key; L.en = e
	if not L._build(m):
		L.free(); return null
	return L


## the model's clip table: its rig's clips with its own entries on top
func _clips(mid: String) -> Dictionary:
	var D := data()
	var own: Dictionary = D.models.get(mid, {})
	var c: Dictionary = (D.rigs.get(own.get("rig", ""), {}) as Dictionary).duplicate()
	c.merge(own, true)
	return c


static func _scene(path: String) -> PackedScene:
	if not _scenes.has(path):
		_scenes[path] = load(path) if ResourceLoader.exists(path) else false
		if _scenes[path] == null: _scenes[path] = false
	return _scenes[path] if _scenes[path] is PackedScene else null


func _build(m: Dictionary) -> bool:
	var s := float(m.get("s", 1.0))
	var fly: bool = m.get("fly", false)
	var box := AABB()
	if id == "wisp":
		var W: Dictionary = data().wisp_kinds
		var kind: String = W.get("elder", "wisp") if m.get("elder", false) else W.get(str(m.get("el", "")), "wisp")
		wisp = Wisp.make(kind); model = wisp
		C = _clips("wisp")
		box = AABB(Vector3(-0.12, 0.05, -0.12), Vector3(0.24, 0.69, 0.24))
	elif id.begins_with("people:"):
		var look: Dictionary = data().people.get(id.substr(7), {})
		if look.is_empty(): return false
		var c := str(m.get("c", "#5a4a3a"))
		look = JSON.parse_string(JSON.stringify(look).replace("{c}", c))
		model = PeopleKit.build_look(look)
		if model == null: return false
		C = (data().rigs.people as Dictionary).duplicate()
		var h := float(C.get("h", 1.8)) * float(look.get("height", 1.0))
		box = AABB(Vector3(-0.3, 0, -0.2), Vector3(0.6, h, 0.4))
		model.scale = Vector3.ONE   # build_look's height is folded into the box
		if look.has("ghost"):
			for mi in model.find_children("*", "GeometryInstance3D", true, false): (mi as GeometryInstance3D).transparency = float(look.ghost)
	else:
		var ps: PackedScene = null
		if Quality.level == Quality.Level.LOW: ps = _scene((MODELS % [id, id]).replace(".glb", "_potato.glb"))   # the light version, where the pack has one
		if ps == null: ps = _scene(MODELS % [id, id])
		if ps == null: return false
		model = ps.instantiate()
		if model == null: return false
		C = _clips(id)
		if not _boxes.has(id): _boxes[id] = _measure(model)
		box = _boxes[id]
		if C.get("tint", true): _tint(m)
	add_child(model)
	if wisp == null:
		anim = model.find_child("AnimationPlayer", true, false)
		if anim and not _looped.has(id):
			_looped[id] = true
			for slot in LOOPS:
				var cn := _clip_name(slot)
				if cn != "" and anim.has_animation(cn): anim.get_animation(cn).loop_mode = Animation.LOOP_LINEAR
	# size: max(height, width) (or the length for long, low bodies) = s * k, like the old sprite
	var sz := box.size
	box_h = sz.y
	var ref := maxf(sz.y, sz.x)
	if C.get("fit", "") == "len": ref = maxf(ref, sz.z * float(C.get("kl", 1.0)))
	var sc := s * float(C.get("k", 1.0)) / maxf(0.05, ref)
	scale = Vector3.ONE * sc
	half_h = sz.y * 0.5 * sc
	foot = maxf(maxf(absf(box.position.x), absf(box.end.x)), maxf(absf(box.position.z), absf(box.end.z))) * sc
	yaw_off = deg_to_rad(float(C.get("yaw", 0.0)))
	_y0 = float(C.get("y", 0.0))
	model.position.y = _y0; _lift_to = _y0
	_clip_s = s
	# the Enemy's origin is s/2 above the ground when it walks, or about 0.95 when it flies (Enemy.eye_y)
	if fly:
		position.y = -(box.position.y + sz.y * 0.5) * sc
		position.y = maxf(position.y, -0.85 - box.position.y * sc)   # never through the floor
		if C.get("ground", false): position.y = -0.95 - box.position.y * sc   # a walking model on a body that flies: feet on the floor
	elif str(m.get("aq", "")) != "":   # a water monster: centred on its origin, which swims at its depth (Enemy._place)
		position.y = -(box.position.y + sz.y * 0.5) * sc
		aq_c = true
	else:
		position.y = -s * 0.5
	# Low quality: small monsters cast no shadow; bosses and big ones still do
	if Quality.level == Quality.Level.LOW and s < 2.0:
		for g in model.find_children("*", "GeometryInstance3D", true, false): (g as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for g in model.find_children("*", "GeometryInstance3D", true, false):
		if g is MeshInstance3D: meshes.append(g)
	# far animation thinning, and no animation at all off screen
	if anim:
		var vis := VisibleOnScreenNotifier3D.new(); vis.aabb = box
		add_child(vis)
		var lod: Node = LOD_SCRIPT.new()
		lod.set("mixer", anim); lod.set("body", self); lod.set("on_screen", vis)
		add_child(lod)
	return true


func _ready() -> void:
	_play_loop("idle")


## the model's bounds at rest, from its meshes (local transforms only: it isn't in the tree yet)
static func _measure(n: Node3D) -> AABB:
	var ab := AABB(); var first := true
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var t := Transform3D.IDENTITY
		var q: Node = mi
		while q != n and q != null:
			if q is Node3D: t = (q as Node3D).transform * t
			q = q.get_parent()
		var a: AABB = t * (mi as MeshInstance3D).get_aabb()
		ab = a if first else ab.merge(a); first = false
	return ab if not first else AABB(Vector3(-0.5, 0, -0.5), Vector3.ONE)


## elemental versions, elders and bosses take the monster's colour over the model's own paint
func _tint(m: Dictionary) -> void:
	var T: Dictionary = data().tint
	var k := float(T.base)
	if m.get("boss", false): k = float(T.boss)
	if m.get("elder", false): k = float(T.elder)
	if str(m.get("el", "")) != "": k = maxf(k, float(T.elemental))
	if k <= 0.0: return
	var mul := Color.WHITE.lerp(Color(str(m.get("c", "#ffffff"))), k)
	mul = mul.lerp(Color.WHITE, 0.15) * 1.1   # keep the paint readable under dark colours
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		var m3 := mi as MeshInstance3D
		if m3.mesh == null: continue
		for si in m3.mesh.get_surface_count():
			var own := m3.get_active_material(si)
			if not own is BaseMaterial3D: continue
			var key := "%d_%s" % [own.get_instance_id(), mul.to_html(false)]
			if not _mats.has(key):
				var cp: BaseMaterial3D = own.duplicate()
				cp.albedo_color = (own as BaseMaterial3D).albedo_color * mul
				_mats[key] = cp
			m3.set_surface_override_material(si, _mats[key])


## the clip name for a slot (idle, walk, attack ...); arrays pick one at random
func _clip_name(slot: String) -> String:
	var v = C.get(slot, "")
	if v is Array: return str(v.pick_random()) if not v.is_empty() else ""
	return str(v)


func _has(cn: String) -> bool:
	if wisp: return cn != ""
	return anim != null and cn != "" and anim.has_animation(cn)


## a blend time from enemy_models.json "blend"
static func bl(k: String, def: float) -> float:
	return float((data().get("blend", {}) as Dictionary).get(k, def))


func _play(cn: String, blend := 0.15) -> void:
	if wisp: wisp.play(cn)
	elif anim:
		anim.play(cn, blend)
		# flying clips lift the whole body several metres; the Enemy already flies at its own height: the model
		# eases to the new height over the blend, so it doesn't pop between clips
		_lift_to = _y0 - _lift(cn)
		_lift_v = absf(_lift_to - model.position.y) / maxf(0.02, blend)
		if blend <= 0.0: model.position.y = _lift_to


func _lift(cn: String) -> float:
	var k := id + "/" + cn
	if not _lifts.has(k):
		var y := 0.0
		var a := anim.get_animation(cn)
		for t in a.get_track_count():
			if a.track_get_type(t) == Animation.TYPE_POSITION_3D and str(a.track_get_path(t)).ends_with(":root"):
				y = (a.position_track_interpolate(t, 0.0) as Vector3).y
				break
		_lifts[k] = y if y > 0.3 else 0.0
	return _lifts[k]


func _play_loop(slot: String) -> void:
	if en != null and en.fly and C.has("fly_" + slot): slot = "fly_" + slot
	elif en != null and en.fly and slot in ["walk", "run"] and C.has("fly_move"): slot = "fly_move"
	if slot == cur: return
	var cn := _clip_name(slot)
	if not _has(cn): cn = _clip_name("idle")
	if not _has(cn): return
	var b := bl("run", 0.2) if (cur in ["walk", "run"] and slot in ["walk", "run"]) else bl("loop", 0.25)
	cur = slot
	_play(cn, b)


## a one-shot clip (attack, hit, roar); the loop picks up again when it ends
func play_once(slot: String) -> void:
	if dead: return
	var fs := "fly_" + slot
	var cn := _clip_name(fs) if en != null and en.fly and C.has(fs) else _clip_name(slot)
	if not _has(cn): cn = _clip_name("attack") if slot != "hit" else ""
	if not _has(cn): return
	_play(cn, bl("hit_in", 0.06) if slot == "hit" else bl("once_in", 0.1))
	cur = slot
	var ln := 0.8
	if anim and anim.has_animation(cn): ln = anim.get_animation(cn).length
	once_t = clampf(ln - bl("loop", 0.25), 0.25, 2.2)   # the loop blends back in under its last frames


## the Enemy fired attack k from its kit
func attack(k: String) -> void:
	var slot: String = data().kit_slot.get(k, "attack")
	if not C.has(slot) and not C.has("fly_" + slot): slot = "attack"
	play_once(slot)


## the hit flash and status tint (frozen, slowed, glared...), drawn over the model only while it shows
func set_look(tint: Color, fl: float) -> void:
	var on := fl > 0.0 or not tint.is_equal_approx(Color.WHITE)
	if on != _over:
		_over = on
		if _overlay == null:
			_overlay = ShaderMaterial.new(); _overlay.shader = OVERLAY_SHADER
		for g in meshes:
			if is_instance_valid(g): (g as GeometryInstance3D).material_overlay = _overlay if on else null
	if on:
		for g in meshes:
			if is_instance_valid(g):
				(g as GeometryInstance3D).set_instance_shader_parameter("tint", tint)
				(g as GeometryInstance3D).set_instance_shader_parameter("flash", fl)


## red Alpha eyes: a small red glow at the head
func alpha_eyes() -> void:
	var l := OmniLight3D.new(); l.light_color = Color("#ff2a1a"); l.light_energy = 2.0; l.omni_range = 1.2 / maxf(0.1, scale.x)
	var top := 0.85 * (_boxes.get(id, AABB(Vector3.ZERO, Vector3.ONE * 1.8)) as AABB).end.y
	l.position = Vector3(0, top, 0.25 / maxf(0.1, scale.x))
	model.add_child(l)


static func _where(par: Node) -> String:
	return "%s/%s/%s/%s" % [par.get("floor_n"), par.get("in_wild"), par.get("in_town"), par.get("in_cave")]


func _process(dt: float) -> void:
	if anim and anim.speed_scale != time_k: anim.speed_scale = time_k   # a body that fell in the kill's freeze plays on with the world
	if dead:
		if _where(get_parent()) != _home: queue_free()
		if model != null and model.position.y != _lift_to: model.position.y = move_toward(model.position.y, _lift_to, _lift_v * dt)
		return
	if en == null: return
	dt *= time_k
	rotation.y = en.yaw + yaw_off
	# leaning back from a blow (combat feel)
	if en.tilt > 0.0: en.tilt = move_toward(en.tilt, 0.0, dt * CombatFeel.num("react.tilt.back", 1.6))
	rotation.x = -en.tilt + en.pitch   # and a swimmer's nose up out of the water, down as it dives
	hit_cd -= dt
	if model != null and model.position.y != _lift_to: model.position.y = move_toward(model.position.y, _lift_to, _lift_v * dt)
	# how fast it really moves, smoothed (world time: nothing in a hit-stop's freeze)
	var Mo := Enemy.motion()
	if dt > 0.0: vs = lerpf(vs, en.vel, 1.0 - exp(-dt * float(Mo.get("vs_k", 8.0))))
	var knocked: bool = en.kb.length() > 0.5   # carried back by a blow: not walking
	if en.moved and not knocked: _walk_t = float(Mo.get("stop_t", 0.2))
	elif vs < float(Mo.get("stop_v", 0.25)) or knocked: _walk_t -= dt
	# a teleport (blink): flash back in
	var gp := global_position
	if _last_pos != Vector3.INF and gp.distance_to(_last_pos) > 1.5 and C.has("blink"): play_once("blink")
	_last_pos = gp
	# struck: flinch (not every hit, so a stream of blows doesn't freeze it); a heavy blow, a crit or a stagger
	# always makes it reel, even mid-attack
	if en.big_hit:
		en.big_hit = false; hit_cd = 0.9
		play_once("hit")
	elif en.flash > 0.0 and _fl0 <= 0.0 and hit_cd <= 0.0:
		hit_cd = 0.9
		# a light blow: a body on the move only leans back (its legs keep going); standing, it flinches. Never
		# breaks off its own attack.
		if once_t > 0.0 and cur in ["attack", "heavy", "cast", "breath", "roar"]: pass
		elif _walk_t > 0.0: en.tilt = maxf(en.tilt, float(Mo.get("hit_lean", 0.1)))
		else: play_once("hit")
	_fl0 = en.flash
	if once_t > 0.0:
		once_t -= dt
		if once_t > 0.0: return
		cur = ""
	var slot := "idle"
	if en.dormant: slot = "sleep" if C.has("sleep") else "idle"
	elif en.chargeT > 0.0 or en.rollT > 0.0 or en.leapT > 0.0: slot = "run"
	elif en.wind > 0.0 or en.chW > 0.0 or en.rollW > 0.0 or en.lungeW > 0.0 or en.hold_t > 0.0: slot = "windup" if C.has("windup") else "idle"
	elif _walk_t > 0.0:
		var mid := (float(C.get("walk_v", Mo.get("walk_v", 2.0))) + float(C.get("run_v", Mo.get("run_v", 3.6)))) * 0.5 * _clip_s
		var hy := float(Mo.get("run_hyst", 0.15))
		slot = "run" if vs > mid * ((1.0 - hy) if cur == "run" else (1.0 + hy)) else "walk"
	_play_loop(slot)
	_match_steps()


## walk and run clips play as fast as the body really moves (feet that don't slide), within motion.speed_k
func _match_steps() -> void:
	if anim == null or not (cur in ["walk", "run"]) or (en != null and en.fly): return
	var Mo := Enemy.motion()
	var cv := float(C.get(cur + "_v", Mo.get(cur + "_v", 2.0))) * maxf(0.1, _clip_s)
	var K: Array = Mo.get("speed_k", [0.7, 1.6])
	anim.speed_scale = time_k * clampf(vs / cv, float(K[0]), float(K[1]))


## the monster died: its body stays where it fell and plays its death, then goes
func leave_body() -> void:
	if dead or en == null: return
	var M: Dictionary = data().get("max_corpses", {})
	var cap := int(M.get(["low", "medium", "high"][Quality.level], 8))
	var par: Node = en.get_parent()
	if corpses >= cap or par == null or not is_inside_tree(): return
	dead = true
	_home = _where(par)
	var gt := global_transform
	en.remove_child(self)
	par.add_child(self)
	global_transform = gt
	set_look(Color.WHITE, 0.0)
	corpses += 1
	var cn := _clip_name("death")
	var drop := 0.0
	if en.fly: drop = maxf(0.0, position.y + (_boxes.get(id, AABB()) as AABB).position.y * scale.y - Wild.gy(position.x, position.z))
	var sink := float(en.m.get("s", 1.0)) * 0.6
	var ln := 1.2
	if _has(cn):
		_play(cn, bl("death", 0.2))
		if anim and anim.has_animation(cn): ln = anim.get_animation(cn).length
	en = null
	var tw := create_tween()
	if drop > 0.0: tw.tween_property(self, "position:y", -drop, 0.45).as_relative().set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tw.tween_interval(clampf(ln, 0.5, 3.0) + 1.2)
	tw.tween_property(self, "position:y", -sink, 0.8).as_relative()
	tw.tween_callback(queue_free)


func _exit_tree() -> void:
	if dead and is_queued_for_deletion(): corpses = maxi(0, corpses - 1)
