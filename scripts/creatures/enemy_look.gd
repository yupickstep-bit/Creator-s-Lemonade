class_name EnemyLook
extends Node3D
## The art-pack model a monster wears in place of its old puffed pixel sprite (Batch 4 creatures).
## Visual only: the Enemy keeps its own size (m.s), hitbox (cr), speed, damage and ids. Which model each monster
## gets, its clips and size tweaks are in data/enemy_models.json. make() returns null when there is no model
## (or it fails to load), and the Enemy then builds its old body as before.
## The model plays clips for what the Enemy is doing: idle / walk / run / wind-up / attack / hit / death
## (fly clips while it flies, sleep while a boss is dormant). Far-away models animate less often
## (scripts/quality/distance_anim_lod.gd; never within 12 m) and off-screen ones not at all.
## Every instance sets its own loop clips to loop (a body's clips are reloaded once nothing wears them, and Low
## quality wears a lighter file), walk/run clips keep step with the ground (walk_v / run_v per rig or model), and a
## body whose legs can't go that fast bounds along (motion.bound) so nothing slides stiffly.

const DATA := "res://data/enemy_models.json"
const MODELS := "res://assets/models/creatures/%s/%s.glb"
const OVERLAY_SHADER := preload("res://scripts/creatures/enemy_flash.gdshader")
const LOD_SCRIPT := preload("res://scripts/quality/distance_anim_lod.gd")
## the loop clips: these play on repeat, everything else plays once
const LOOPS := ["idle", "walk", "run", "sleep", "fly_idle", "fly_move", "windup"]

static var _d := {}
static var _scenes := {}     # glb path -> PackedScene (false if it failed to load)
static var _boxes := {}      # model id -> AABB of the model at rest
static var _mats := {}       # tinted copies of the pack materials, shared by every monster of one colour
static var _lifts := {}      # "id/clip" -> how high a flying clip lifts the root bone (model metres)
static var _overlay: ShaderMaterial
static var corpses := 0      # dying bodies still on screen
var pace := 1.0              # how fast this one moves (Time Break)
static var time_k := 1.0     # how fast fights run (CombatFeel: hit-stop and the perfect dodge's slow motion)

var en: Enemy
var id := ""                 # creature id, "people:<look>" or "wisp"
var C := {}                  # this model's clips (rig merged with its own entry)
var model: Node3D
var anim: AnimationPlayer
var wisp: Wisp
var meshes: Array = []       # every GeometryInstance3D, for the flash overlay
var yaw_off := 0.0
var _aim := 0.0              # turned this far while a clip strikes off to one side (a bow is drawn side-on)
var cur := ""                # the clip slot playing now
var once_t := 0.0            # time left on a one-shot clip (attack, hit)
var fights := false          # its body has the fighting moves ("fight/...": data/fight_clips.json)
var sk_on := false           # an attack's clip is playing (strike()): it lasts as long as the attack (Enemy.sk_*)
var sk_p: Array = []         # its pace: [up to this second of the attack, how fast the clip runs], ...
var hit_cd := 0.0
var dead := false
var _dead_t := 0.0           # how many seconds of its death have run, of how many
var _dead_ln := 1.0
var _sink := 0.0             # what it sinks at least, once it has lain there a while
var _fall := {}              # on its way down (_falling): {feel, f: CombatFeel.fall_of, lead: how long before it lands its sound begins, t: which is by then at the latest, sk, bone: what is watched, y: how high it is, low: as high as it ends, v: how fast it falls}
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
var _ly := 0.0               # the model's height now, eased toward _lift_to (the bound's bob goes on top)
var _hov := 0.0              # and how high it hovers over that (its row's "hover", in the model's metres): up on its wings between its attacks, on its feet for a blow
var _rx0 := 0.0              # the model's own tilt
var lag := 0.0               # how far its legs fall behind the ground (0 keeping step .. 1 far too fast): it bounds
var _bound := 0.0            # the bound, eased in and out
var _bound_ph := 0.0
var step_k := 1.0            # how fast its walk/run clip plays (1 = as made), for tests
var raw_k := 1.0             # ... and how fast it would have to, for its feet to keep up with the ground


static func data() -> Dictionary:
	if _d.is_empty():
		var f := FileAccess.open(DATA, FileAccess.READ)
		if f: _d = JSON.parse_string(f.get_as_text())
		_d.deaths = JSON.parse_string(FileAccess.get_file_as_string("res://data/monster_deaths.json"))   # how each comes to lie (tools/anim_kit/deaths.gd)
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
		if look.has("k"):   # drawn this much bigger than its size (looks only: hits, walls and reach go by its size)
			C.k = float(look.k)
			for v in ["walk_v", "run_v"]: C[v] = float(C[v]) * C.k   # and its stride is that much longer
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
		fights = FolkClips.attach_fight(anim, id)   # the fighting moves ("fight/..."), for bodies on the people skeleton
		_set_loops(); _bite_forward()
	# size: max(height, width) (or the length for long, low bodies) = s * k, like the old sprite
	var sz := box.size
	box_h = sz.y
	var ref := maxf(sz.y, sz.x)
	if C.get("fit", "") == "len": ref = maxf(ref, sz.z * float(C.get("kl", 1.0)))
	var sc := s * float(C.get("k", 1.0)) * float(m.get("drawn", 1.0)) / maxf(0.05, ref)   # (drawn: this one monster looks so much bigger than it counts: a Great Beast)
	scale = Vector3.ONE * sc
	half_h = sz.y * 0.5 * sc
	foot = maxf(maxf(absf(box.position.x), absf(box.end.x)), maxf(absf(box.position.z), absf(box.end.z))) * sc
	yaw_off = deg_to_rad(float(C.get("yaw", 0.0)))
	_y0 = float(C.get("y", 0.0))
	model.position.y = _y0; _lift_to = _y0; _ly = _y0
	_rx0 = model.rotation.x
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
		position.y = -s * 0.5 - (box.position.y * sc if C.get("rig", "") == "people" else 0.0)   # some of these were modelled off the ground: soles on it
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


## a body that flies comes down and stands on its own feet from now on (Strikes.ask: its table says "ground")
func come_down() -> void:
	position.y = -float(en.m.s) * 0.5 - (_boxes.get(id, AABB()) as AABB).position.y * scale.y
	cur = ""; _play_loop("idle")


func _ready() -> void:
	_play_loop("idle")


## every clip a loop slot may pick is set to loop, on this instance's own clips. (Done for each monster, not once
## per kind: a body's file is unloaded when the last one wearing it goes, and comes back with clips that play once
## and stop; Low quality also wears a different, lighter file than the other settings.)
func _set_loops() -> void:
	if anim == null: return
	for slot in LOOPS:
		var v = C.get(slot, "")
		var names: Array = v if v is Array else [v]
		for cn in names:
			if str(cn) == "" or not anim.has_animation(str(cn)): continue
			var a := anim.get_animation(str(cn))
			if a.loop_mode != Animation.LOOP_LINEAR: a.loop_mode = Animation.LOOP_LINEAR


## the pack's dragons were made to draw BACK in the moment they bite (their root goes against the way they look: 1.6 m for a God Dragon), so the jaws
## snapped shut far from what the bite hits: turned round they go to it. So does any other body whose row says "forward". (The clips belong to the
## file, shared by all who wear it: done once.)
func _bite_forward() -> void:
	if anim == null or not (C.get("rig", "") == "dragon" or C.get("forward", false)): return
	for cn in anim.get_animation_list():
		if not str(cn).begins_with("attack"): continue
		var a := anim.get_animation(cn)
		for t in a.get_track_count():
			if a.track_get_type(t) != Animation.TYPE_POSITION_3D or not str(a.track_get_path(t)).ends_with(":root") or a.track_is_compressed(t): continue
			var back := false
			for i in a.track_get_key_count(t): back = back or (a.track_get_key_value(t, i) as Vector3).z < -0.1
			if back:
				for i in a.track_get_key_count(t): a.track_set_key_value(t, i, (a.track_get_key_value(t, i) as Vector3) * Vector3(1, 1, -1))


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
	var v = C.get(slot, slot if slot.begins_with("fight/") else "")   # a fighting move is asked for by its own name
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
		_lift_v = absf(_lift_to - _ly) / maxf(0.02, blend)
		if blend <= 0.0: _ly = _lift_to; model.position.y = _ly


func _lift(cn: String) -> float:
	# a clip that begins in the air and ends on the ground ("land"): one that stands on its feet really comes down in it
	# (taken off, its body went under the floor)
	var on_foot: bool = en != null and not en.fly
	var k := id + "/" + cn + ("/foot" if on_foot else "")
	if not _lifts.has(k):
		var y := 0.0
		var a := anim.get_animation(cn)
		for t in a.get_track_count():
			if a.track_get_type(t) == Animation.TYPE_POSITION_3D and str(a.track_get_path(t)).ends_with(":root"):
				y = (a.position_track_interpolate(t, 0.0) as Vector3).y
				if on_foot and (a.position_track_interpolate(t, a.length) as Vector3).y < 0.3: y = 0.0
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
	if slot == "hit" and fights and en != null and en.sk_on == 1: cn = "fight/flinch_r" if en.sk_side < 0.0 else "fight/flinch_l"   # knocked the way your blow swept
	if not _has(cn): cn = _clip_name("attack") if slot != "hit" else ""
	if not _has(cn): return
	sk_on = false
	_play(cn, bl("hit_in", 0.06) if slot == "hit" else bl("once_in", 0.1))
	cur = slot
	var ln := 0.8
	if anim and anim.has_animation(cn): ln = anim.get_animation(cn).length
	once_t = clampf(ln - bl("loop", 0.25), 0.25, 2.2)   # the loop blends back in under its last frames


## an attack (strikes.gd): its contact, second 'hit' of the clip, comes T seconds from now. It draws back at its own speed
## to the pose at second 'raise' and hangs there, still coiling a little so it never freezes; then it is let go at full
## speed, runs on through its active moment (act), and recovers for as long as it stands open (rec): with an 'open' pose
## (second of the clip) it hangs in that, spent, and gathers itself at the last. from: the second the clip is taken up from
## (what comes before belongs to something else: a landing that begins high in the air). slot: a clip slot or a clip's own name
const SK_COIL := 0.12        # this share of the draw back is left for the wait
func strike(slot: String, raise: float, hit: float, T: float, act: float, rec: float, open := 0.0, from := 0.0) -> void:
	if dead: return
	var cn := slot if wisp == null and _has(slot) else _clip_name(slot)
	if not _has(cn): cn = _clip_name("attack")
	if not _has(cn): return
	var ap := wisp.anim if wisp else anim
	var again: bool = ap != null and ap.current_animation == cn
	_play(cn, bl("strike_in", 0.12) * clampf(foot / 3.0, 1.0, 3.0))   # (a giant takes longer to come into a pose)
	if again or from > 0.0: ap.seek(from)
	cur = "attack"; once_t = 0.0; sk_on = true
	var ln := ap.get_animation(cn).length if ap and ap.has_animation(cn) else 0.8
	var sw := minf(hit - raise, T * 0.55)   # the stroke itself
	var go := T - sw                        # when it is let go
	raise -= from; hit -= from; open -= from; ln -= from   # (counted from where the clip is taken up)
	var up := minf(go, maxf(raise, 0.16))   # when it is drawn back
	var coil := SK_COIL if go - up > 0.08 else 0.0
	var f := maxf(act, 0.12)
	sk_p = [[up, raise * (1.0 - coil) / maxf(0.02, up)], [go, raise * coil / maxf(0.02, go - up)], [T, (hit - raise) / maxf(0.02, sw)]]
	if open > hit and open < ln:
		var back := minf(ln - open, (act + rec) * 0.5)
		var out := minf(open - hit, act + rec - back)
		sk_p += [[T + out, (open - hit) / maxf(0.02, out)], [T + act + rec - back, 0.04], [INF, (ln - open) / maxf(0.02, back)]]
	else: sk_p += [[T + f, 1.0], [INF, clampf((ln - hit - f) / maxf(0.1, rec + act - f), 0.3, 1.3)]]


func _strike_v() -> float:
	if not sk_on or en == null or en.sk_ph <= 0: return 1.0
	for q in sk_p: if en.sk_t < q[0]: return q[1] * en.sk_v
	return 1.0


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
	var sv := time_k * pace * _strike_v()   # a body that fell in the kill's freeze plays on with the world; a blow has its own pace
	var ap := wisp.anim if wisp else anim
	if ap and ap.speed_scale != sv: ap.speed_scale = sv
	if dead:
		if _where(get_parent()) != _home: queue_free()
		if not _fall.is_empty(): _falling(dt * sv if _fall.bone >= 0 else dt)
		_dead_t += dt * sv
		if model != null:
			_ly = move_toward(_ly, _lift_to, _lift_v * dt)
			var at := _ly + Strikes.at_level(data().deaths.y.get(id), _dead_t, 0.0)
			if model.position.y != at: model.position.y = at
			if C.get("fall", {}).has("roll"): model.rotation.z = deg_to_rad(float(C.fall.roll)) * smoothstep(0.0, _dead_ln, _dead_t)
		if anim and anim.is_playing() and _dead_t >= _dead_ln: anim.seek(_dead_ln, true); _hold()   # it lies
		if _sink > 0.0 and _dead_t > (clampf(_dead_ln / pace, 0.5, 3.0) + 1.2) * pace: _go_under()
		return
	if en == null: return
	dt *= time_k * pace
	_aim = move_toward(_aim, deg_to_rad(float(C.get("aim", {}).get(anim.current_animation, 0.0))) if anim else 0.0, dt * 4.0)
	rotation.y = en.yaw + yaw_off - _aim
	# leaning back from a blow (combat feel)
	if en.tilt > 0.0: en.tilt = move_toward(en.tilt, 0.0, dt * CombatFeel.num("react.tilt.back", 1.6))
	rotation.x = -en.tilt + en.pitch   # and a swimmer's nose up out of the water, down as it dives
	hit_cd -= dt
	if _ly != _lift_to: _ly = move_toward(_ly, _lift_to, _lift_v * dt)
	if C.has("hover"): _hov = move_toward(_hov, float(C.hover) if cur.begins_with("fly_") and not en.sk_run else 0.0, float(C.hover) * dt * (1.25 if cur.begins_with("fly_") else 3.0))
	_bounding(dt)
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
	# staggered (its hidden bar is empty): down, until it finds its feet
	if en.stag > 0.0 and cur != "stagger" and (fights or C.has("stagger")):
		sk_on = false; en.big_hit = false
		_play("fight/stagger" if fights else _clip_name("stagger"), 0.1); cur = "stagger"; once_t = en.stag
	# struck: flinch (not every hit, so a stream of blows doesn't freeze it); a heavy blow, a crit or a stagger
	# always makes it reel, even mid-attack
	if en.big_hit:
		en.big_hit = false; hit_cd = 0.9
		if en.sk_ph in [1, 2] or cur == "stagger": en.tilt = maxf(en.tilt, float(Mo.get("hit_lean", 0.1)) * 2.0)   # it goes through with its attack (a stagger ends it: CombatFeel.stagger)
		else: play_once("hit")
	elif en.flash > 0.0 and _fl0 <= 0.0 and hit_cd <= 0.0:
		hit_cd = 0.9
		# a light blow: a body on the move only leans back (its legs keep going); standing, it flinches. Never
		# breaks off its own attack.
		if sk_on or (once_t > 0.0 and cur in ["attack", "heavy", "cast", "breath", "roar", "stagger"]): pass
		elif _walk_t > 0.0: en.tilt = maxf(en.tilt, float(Mo.get("hit_lean", 0.1)))
		else: play_once("hit")
	_fl0 = en.flash
	if sk_on:   # the clip lasts as long as the attack does
		if en.sk_ph > 0 and en.sk_t < en.sk_end - bl("loop", 0.25): return
		sk_on = false
		if once_t <= 0.0: cur = ""
	if once_t > 0.0:
		once_t -= dt
		if once_t > 0.0: return
		cur = ""
	var slot := "idle"
	if en.dormant: slot = "sleep" if C.has("sleep") else "idle"
	elif en.chargeT > 0.0 or en.rollT > 0.0 or en.leapT > 0.0 or en.sk_run: slot = "run"
	elif en.wind > 0.0 or en.chW > 0.0 or en.rollW > 0.0 or en.lungeW > 0.0 or en.hold_t > 0.0: slot = "windup" if C.has("windup") else "idle"
	elif _walk_t > 0.0:
		var mid := sqrt(float(C.get("walk_v", Mo.get("walk_v", 2.0))) * float(C.get("run_v", Mo.get("run_v", 3.6)))) * _clip_s
		var hy := float(Mo.get("run_hyst", 0.15))
		slot = "run" if vs > mid * ((1.0 - hy) if cur == "run" else (1.0 + hy)) else "walk"
	if fights and en.sk_on == 1: slot = _guard(slot)
	_play_loop(slot)
	_match_steps()


## a body with the fighting moves, once it is after you: on guard, and between its blows (Strikes.pace) it steps the way it
## really goes, always facing you. Calm but uneasy, it looks about
func _guard(slot: String) -> String:
	if not en.aggro: return {"idle": "fight/look", "walk": "fight/stalk"}.get(slot, slot) if en.ms == "suspicious" else slot
	if slot == "idle": return "fight/" + str(en.sk_row.get("guard", "guard"))
	if not en.sk_pace: return slot
	var ahead: float = en.mdir.dot(Vector2(sin(en.yaw), cos(en.yaw))); var right: float = en.mdir.dot(Vector2(-cos(en.yaw), sin(en.yaw)))
	var W := {"fight/step_f": ahead, "fight/step_b": -ahead, "fight/step_r": right, "fight/step_l": -right}
	var best: String = cur if W.has(cur) else "fight/step_f"
	for k in W: if W[k] > W[best] + (0.2 if best == cur else 0.0): best = k   # (it doesn't change its feet for a little)
	return best


## walk and run clips play as fast as the body really moves (feet that don't slide), within speed_k (the model's
## own, else motion.speed_k). What the legs can't make up (a hound on a rat's quick body) shows as `lag`: it bounds.
func _match_steps() -> void:
	lag = 0.0
	var fv := float(FolkClips.fight_def(cur).get("v", 0.0)) if cur.begins_with("fight/") else 0.0
	if anim == null or not (cur in ["walk", "run"] or fv > 0.0) or not C.get("steps", true): return
	if en != null and en.fly and not C.get("ground", false): return   # in the air: wings, not steps
	var Mo := Enemy.motion()
	var cv := float(C.get(cur + "_v", Mo.get(cur + "_v", 2.0))) * maxf(0.1, _clip_s)
	if fv > 0.0: cv = fv / 1.8 * maxf(0.1, _clip_s) * float(C.get("k", 1.0))   # (made for a man of 1.8 m)
	var K: Array = C.get("speed_k", Mo.get("speed_k", [0.7, 1.6]))
	var raw := vs / cv
	raw_k = raw
	step_k = clampf(raw, float(K[0]), float(K[1]))
	anim.speed_scale = time_k * pace * step_k
	if raw > float(K[1]) and fv <= 0.0: lag = clampf(raw / float(K[1]) - 1.0, 0.0, 1.0)


## a body moving faster than its legs can step bounds: a small rise and a rocking nose, in time with its pace
## (motion.bound: bob = share of its height, pitch in radians, hz strides a second, ease per second)
func _bounding(dt: float) -> void:
	if model == null: return
	var B: Dictionary = Enemy.motion().get("bound", {})
	var want := lag if (cur in ["walk", "run"] and once_t <= 0.0) else 0.0
	_bound = move_toward(_bound, want, dt * float(B.get("ease", 4.0)))
	if _bound <= 0.001:
		_bound = 0.0
		if model.position.y != _ly + _hov: model.position.y = _ly + _hov
		if model.rotation.x != _rx0: model.rotation.x = _rx0
		return
	_bound_ph += dt * TAU * float(B.get("hz", 3.0))
	model.position.y = _ly + absf(sin(_bound_ph)) * box_h * float(B.get("bob", 0.05)) * _bound
	model.rotation.x = _rx0 + sin(_bound_ph * 2.0 + 0.6) * float(B.get("pitch", 0.07)) * _bound


## the monster died: its body stays where it fell and plays its death, then goes
func leave_body() -> void:
	if dead or en == null: return
	var M: Dictionary = data().get("max_corpses", {})
	var cap := int(M.get(["low", "medium", "high"][Quality.level], 8))
	var par: Node = en.get_parent()
	if (corpses >= cap and not Strikes.is_big(en)) or par == null or not is_inside_tree(): return
	dead = true
	_home = _where(par)
	var gt := global_transform
	en.remove_child(self)
	par.add_child(self)
	global_transform = gt
	for q in get_children():
		if q.get_script() == LOD_SCRIPT: q.set("on_screen", null); q.set("_acc", 0.0)   # (moved to a new parent the engine never calls it on the screen again while you go on looking at it: it stood there dead; and what it saved up unseen is not its fall's)
	set_look(Color.WHITE, 0.0)
	lag = 0.0; _bound = 0.0; _ly += _hov
	if model != null: model.rotation.x = _rx0; model.position.y = _ly   # it falls from where it stood, not mid-bound
	corpses += 1; sk_on = false; pace = float(C.get("fall", {}).get("rate", 1.0))
	var cn := _clip_name("death")
	var drop: float = maxf(0.0, en.lift)   # one you had thrown up falls first
	if en.fly: drop = maxf(0.0, position.y + (_boxes.get(id, AABB()) as AABB).position.y * scale.y - Wild.gy(position.x, position.z))
	_sink = float(en.m.get("s", 1.0)) * 0.6
	var ln := 1.2
	if _has(cn):
		if anim and anim.has_animation(cn): ln = anim.get_animation(cn).length
		if C.get("fall", {}).has("roll"): _hold()   # a long body rolls over on its side: the clip dived into the ground with it
		else: _play(cn, bl("death", 0.2))
	var flat := float(data().deaths.flat.get(id, 0.0))
	if flat > 0.0: ln = flat; pace = minf(1.0, flat / (0.46 * sqrt(box_h * scale.y)))   # thrown on its back, as slowly as something that tall falls (0.46 s for one metre)
	_dead_ln = ln
	if en.fly and model != null and data().deaths.y.has(id):   # its own clip and the table bring it down the last bit: only what it hung higher (or lower) than that is left to fall
		position.y += (_ly - _y0) * scale.y; _ly = _y0; _lift_to = _y0
		drop = position.y - Wild.gy(position.x, position.z)
	var f: Dictionary = par.feel.fall_of(en); var lead := CombatFeel.at("fall.lead", float(f.heavy))
	_fall = {"feel": par.feel, "f": f, "lead": lead, "t": minf(ln * 0.81, 1.4) - lead, "bone": -1, "v": 0.0}
	if drop > 0.3: _fall.t = 0.45 - lead
	elif model != null:   # its trunk is watched as it falls, or what stands highest in a body without one
		var S := model.find_children("*", "Skeleton3D", true, false)
		if not S.is_empty():
			var sk := S[0] as Skeleton3D; var hi := -INF; var b := -1
			for k in ["chest", "spine_02", "body", "core"]: if b < 0: b = sk.find_bone(k)
			for i in range(sk.get_bone_count()) if b < 0 else [b]:
				var y: float = (sk.global_transform * sk.get_bone_global_pose(i).origin).y - global_position.y
				if y > hi: hi = y; _fall.bone = i
			_fall.sk = sk; _fall.y = hi; _fall.low = hi * 0.2   # (low: a trunk lying down is still this high)
	en = null
	if drop > 0.0: create_tween().tween_property(self, "position:y", -drop, 0.45).as_relative().set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	elif drop < 0.0: create_tween().tween_property(self, "position:y", -drop, minf(ln, 1.0)).as_relative()


## its clip stops where it is (whatever steps it by distance would play a paused one on)
func _hold() -> void:
	anim.pause()
	for q in get_children():
		if q.get_script() == LOD_SCRIPT: q.set_process(false)


## and in the end it sinks into the ground, all of it (a giant's legs still stood there when it was taken away)
func _go_under() -> void:
	var by := _sink; var top := 0.0
	_sink = 0.0
	for sk: Skeleton3D in model.find_children("*", "Skeleton3D", true, false) if model != null else []:
		for i in sk.get_bone_count(): top = maxf(top, (sk.global_transform * sk.get_bone_global_pose(i).origin).y - global_position.y)
	var down := maxf(by, top + 0.2)
	var tw := create_tween()
	tw.tween_property(self, "position:y", -down, 0.8 * sqrt(down / by)).as_relative()
	tw.tween_callback(queue_free)


## the dead body goes down: its thud begins just before it lands (the sound's own thump comes a moment after its start)
func _falling(dt: float) -> void:
	_fall.t -= dt
	var p := global_position
	if _fall.bone >= 0 and is_instance_valid(_fall.sk):
		var c: Vector3 = _fall.sk.global_transform * _fall.sk.get_bone_global_pose(_fall.bone).origin
		var y := c.y - p.y
		_fall.v = lerpf(_fall.v, (_fall.y - y) / maxf(dt, 0.001), 1.0 - exp(-dt * 35.0)); _fall.y = y   # how fast it comes down
		if _fall.t > 0.0 and (_fall.v < 0.2 or y - _fall.low > _fall.v * _fall.lead): return
		p.x = c.x; p.z = c.z
	elif _fall.t > 0.0: return
	var q := _fall; _fall = {}
	q.feel.body_down(Vector3(p.x, Wild.gy(p.x, p.z), p.z), q.f)


func _exit_tree() -> void:
	if dead and is_queued_for_deletion(): corpses = maxi(0, corpses - 1)
