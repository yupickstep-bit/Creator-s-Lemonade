class_name FolkClips
extends RefCounted
## The townsfolk's own clips (data/folk_clips.json, written by tools/anim_kit/folk_clips.py), built at runtime into an
## AnimationLibrary "folk" for the pack's rigged people, so a Folk plays "folk/work_smith" next to the body's own 23
## clips. The body glbs can't be re-exported (their source is gone), so new clips live as data.
## A key gives each bone a rotation about the armature's axes at rest (Blender's: x left, y back, z up), applied in
## the bone's rest frame and carried by its parents (b3_rig.py's key()). In Godot: x -> x, y -> -z, z -> y, and a bone's
## pose = local rest * (R^-1 * q * R), R its global rest rotation. The hips' move m (metres, same axes) is
## local rest origin + parent's global rest^-1 * m. Keys play with cubic interpolation (loops wrap).
## One library per skeleton (the man's and the woman's differ), cached; every AnimationPlayer of that body shares it.
## The two-legged monsters' fighting clips are a second library, "fight" (attach_fight, fight_def): made the same way by
## tools/anim_kit/fight_clips.py, but baked ahead, one file a body, since a fight is no place for a hitch.

const LIB := "folk"
const FIGHT := "fight"
const FIGHTS := "res://assets/anims/fight/%s.res"
static var _D := {}
static var _F := {}
static var _libs := {}


static func data() -> Dictionary:
	if _D.is_empty():
		var f := FileAccess.open("res://data/folk_clips.json", FileAccess.READ)
		var d = JSON.parse_string(f.get_as_text()) if f != null else null
		_D = d if d is Dictionary else {"clips": {}}
	return _D


static func clip_def(name: String) -> Dictionary:
	return data().get("clips", {}).get(name.trim_prefix(LIB + "/"), {})


## data/fight_clips.json: "clips" by name, "bodies" (monster -> whose clips it plays)
static func fight_data() -> Dictionary:
	if _F.is_empty():
		var f := FileAccess.open("res://data/fight_clips.json", FileAccess.READ)
		var d = JSON.parse_string(f.get_as_text()) if f != null else null
		_F = d if d is Dictionary else {"clips": {}, "bodies": {}}
	return _F


## what is known of a fighting clip: len, loop, raise, hit, open, stop, v (see the file's _doc); {} if there is none
static func fight_def(name: String) -> Dictionary:
	return fight_data().clips.get(name.trim_prefix(FIGHT + "/"), {})


## read every body's fighting clips on a worker as the game starts (5 ms each: too long for the frame a monster appears in)
static func fight_ahead() -> void:
	for b in fight_data().bodies.values(): ResourceLoader.load_threaded_request(FIGHTS % b)


## give a monster the "fight" library: id as EnemyLook knows it ("goblin", "people:knight"). False (and nothing done) for a
## body that isn't on the people skeleton. Before anything plays, like attach().
static func attach_fight(anim: AnimationPlayer, id: String) -> bool:
	var body := str(fight_data().bodies.get(id.get_slice(":", 0), ""))
	if anim == null or body == "": return false
	if anim.has_animation_library(FIGHT): return true
	var at: String = FIGHTS % body
	if not _libs.has(body): _libs[body] = load(at) if ResourceLoader.load_threaded_get_status(at) == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE else ResourceLoader.load_threaded_get(at)
	if _libs[body] == null: return false
	anim.add_animation_library(FIGHT, _libs[body])
	return true


## a Blender-axis quaternion [x, y, z, w] in Godot's axes
static func _gq(a: Array) -> Quaternion:
	return Quaternion(float(a[0]), float(a[2]), -float(a[1]), float(a[3])).normalized()


static func _gv(a: Array) -> Vector3:
	return Vector3(float(a[0]), float(a[2]), -float(a[1]))


## add the "folk" library to an AnimationPlayer of the pack's body (key: which body, e.g. "m"/"f"). Returns false if
## the skeleton isn't found. Call it before the player plays anything (Folk._put_model): in Godot 4.5.1 a library added
## to a playing AnimationPlayer makes its next blended play() crash.
static func attach(anim: AnimationPlayer, sk: Skeleton3D, key: String) -> bool:
	if anim == null or sk == null: return false
	if anim.has_animation_library(LIB): return true
	var root: Node = anim.get_node_or_null(anim.root_node)
	if root == null: return false
	var pre := str(root.get_path_to(sk))
	var k := key + "|" + pre + "|" + str(sk.get_bone_count())
	if not _libs.has(k): _libs[k] = build(sk, pre)
	anim.add_animation_library(LIB, _libs[k])
	return true


## the library for one skeleton (its rest pose), tracks at "<pre>:<bone>"; C: the clips (none = the townsfolk's)
static func build(sk: Skeleton3D, pre: String, C := {}) -> AnimationLibrary:
	var lib := AnimationLibrary.new()
	var n := sk.get_bone_count()
	var R: Array[Quaternion] = []; var LR: Array[Quaternion] = []
	for i in n:
		R.append(sk.get_bone_global_rest(i).basis.get_rotation_quaternion())
		LR.append(sk.get_bone_rest(i).basis.get_rotation_quaternion())
	var hips := sk.find_bone("hips")
	var hp_par := sk.get_bone_parent(hips) if hips >= 0 else -1
	var hp_inv := sk.get_bone_global_rest(hp_par).basis.get_rotation_quaternion().inverse() if hp_par >= 0 else Quaternion.IDENTITY
	var hp_rest := sk.get_bone_rest(hips).origin if hips >= 0 else Vector3.ZERO
	if C.is_empty(): C = data().get("clips", {})
	for name in C:
		var c: Dictionary = C[name]
		var a := Animation.new()
		a.length = float(c.get("len", 1.0))
		var loop: bool = c.get("loop", false)
		a.loop_mode = Animation.LOOP_LINEAR if loop else Animation.LOOP_NONE
		var keys: Array = c.get("keys", [])
		for i in n:
			var bn := sk.get_bone_name(i)
			var t := a.add_track(Animation.TYPE_ROTATION_3D)
			a.track_set_path(t, NodePath(pre + ":" + bn))
			a.track_set_interpolation_type(t, Animation.INTERPOLATION_CUBIC)
			a.track_set_interpolation_loop_wrap(t, loop)
			var prev := Quaternion.IDENTITY; var first := true
			for k in keys:
				var Q: Dictionary = k.get("q", {})
				var q := LR[i]
				if Q.has(bn):
					var qw := _gq(Q[bn])
					q = LR[i] * (R[i].inverse() * qw * R[i])
				q = q.normalized()
				if not first and prev.dot(q) < 0.0: q = -q   # one hemisphere, so cubic keys don't flip
				a.rotation_track_insert_key(t, float(k.t), q); prev = q; first = false
		if hips >= 0:
			var t2 := a.add_track(Animation.TYPE_POSITION_3D)
			a.track_set_path(t2, NodePath(pre + ":hips"))
			a.track_set_interpolation_type(t2, Animation.INTERPOLATION_CUBIC)
			a.track_set_interpolation_loop_wrap(t2, loop)
			for k in keys:
				var m: Vector3 = _gv(k.hips) if k.has("hips") else Vector3.ZERO
				a.position_track_insert_key(t2, float(k.t), hp_rest + hp_inv * m)
		lib.add_animation(StringName(name), a)
	return lib
