class_name FolkLayers
extends SkeletonModifier3D
## Live layers on a lively townsperson's skeleton, on top of whatever clip plays (numbers in data/folk_anims.json):
## - look-at: neck and head turn toward you when you're near and not behind them, within limits, eased in and out
## - breathing: the chest rises and the shoulders lift a little, faster while walking
## - a guard's spear: upright in the fist under every clip (guard_stand's arm), along the fingers only to strike
## - a keeper's palms on the counter: it stands as high for everyone, and a tall one's hands hovered over it
## - blinking now and then while you're near (PeopleKit.blink)
## A SkeletonModifier3D runs after the clips each frame and its change is undone before the next, so nothing builds
## up, even when DistanceAnimLOD only advances the clips every few frames. Off screen or far away it does nothing.

var folk: Folk = null
var force := false          ## tests: run even off screen / headless
var w := 0.0                ## how much the head is turned toward you (0..1)
var aim := Vector2.ZERO     ## the eased head aim (yaw, pitch) in rad, body-relative
var head_dir := Vector3.BACK   ## where the head points after the layers, skeleton space (tests)
var breaths := 0               ## frames the breathing ran (tests)
var _br := 0.0
var _blink_t := 3.0
var _b := {}
var _vis: VisibleOnScreenNotifier3D = null


var _rng := RandomNumberGenerator.new()
var _grip := {}                ## bone -> how guard_stand turns it: the arm that carries the spear
var _striking := true
var shaft := Vector3.UP        ## where the spear points, skeleton space (tests)
var _loose := Transform3D()    ## the spear in a striking hand


func _ready() -> void:
	var sk := get_skeleton()
	if sk == null: return
	for n in ["neck", "head", "chest", "clavicle.L", "clavicle.R"]: _b[n] = sk.find_bone(n)
	if folk != null:
		for c in folk.get_children():
			if c is VisibleOnScreenNotifier3D: _vis = c
	_rng.seed = get_instance_id()   # its own dice: the global ones feed world and dungeon building
	_blink_t = _rng.randf_range(1.0, 5.0)
	if folk != null and folk.spear != null and folk.anim.has_animation("folk/guard_stand"):
		_loose = folk.spear.transform
		var a := folk.anim.get_animation("folk/guard_stand"); var pre := str(folk.anim.get_node(folk.anim.root_node).get_path_to(sk))
		for n in ["clavicle.R", "upper_arm.R", "forearm.R", "hand.R", "fingers.R", "thumb.R"]:
			var t := a.find_track(NodePath(pre + ":" + n), Animation.TYPE_ROTATION_3D)
			if t >= 0: _grip[sk.find_bone(n)] = a.track_get_key_value(t, 0)


func _process_modification_with_delta(dt: float) -> void:
	var sk := get_skeleton()
	if sk == null or folk == null or _b.is_empty() or not folk.lively: return
	if not force:
		if _vis != null and not _vis.is_on_screen(): return
	_carry(sk)
	if folk._clip == "folk/work_counter":
		for side in [".L", ".R"]: _palm(sk, side)
	if not force:
		var cam := get_viewport().get_camera_3d() if get_viewport() != null else null
		if cam != null and cam.global_position.distance_to(folk.global_position) > FolkMotion.num("look.far", 30.0): return
	dt = clampf(dt, 0.0, 0.1)
	_breathe(sk, dt)
	_look(sk, dt)
	_blink(dt)


func _carry(sk: Skeleton3D) -> void:
	if _grip.is_empty() or not is_instance_valid(folk.spear): return
	var strike := folk.fight_t > 0.0 or folk.atk_t > 0.0
	if strike != _striking:
		_striking = strike
		var P: Dictionary = FolkMotion.data().props.spear
		folk.spear.transform = _loose if strike else Transform3D(Basis.from_euler(Vector3(P.rot[0], P.rot[1], P.rot[2]) * PI / 180.0), Vector3(P.pos[0], P.pos[1], P.pos[2]))
	if not (strike or folk._clip.begins_with("folk/guard_") or folk._clip == "folk/walk_march"):   # these hold it themselves
		for b: int in _grip: sk.set_bone_pose_rotation(b, _grip[b])
	shaft = (sk.get_bone_global_pose(sk.find_bone("hand.R")).basis * folk.spear.basis * Vector3.UP).normalized()


## bring one hand down (or up) to the counter's top: the clip's reach is right for a body of one size only
func _palm(sk: Skeleton3D, side: String) -> void:
	var u := sk.find_bone("upper_arm" + side); var f := sk.find_bone("forearm" + side); var h := sk.find_bone("hand" + side)
	var a := sk.get_bone_global_pose(u).origin; var b := sk.get_bone_global_pose(f).origin; var hand := sk.get_bone_global_pose(h)
	var up := sk.global_transform.basis.get_scale().y
	var d := (FolkMotion.num("palm.top", 0.855) - (sk.to_global(hand.origin).y - folk.global_position.y)) / up + FolkMotion.num("palm.wrist", 0.046)
	if absf(d) > FolkMotion.num("palm.reach", 0.16): return   # no counter's height in reach: a table, a desk
	var to := hand.origin + Vector3(0.0, d, 0.0)
	var l1 := a.distance_to(b); var l2 := b.distance_to(hand.origin)
	var flat := Vector3(to.x - a.x, 0.0, to.z - a.z); var far := sqrt(maxf(0.0, pow((l1 + l2) * 0.985, 2.0) - pow(to.y - a.y, 2.0)))
	if flat.length() > far: to = Vector3(a.x, to.y, a.z) + flat.normalized() * far   # arms too short to reach down there: the hands rest nearer the body
	var r := clampf(a.distance_to(to), absf(l1 - l2) + 0.001, l1 + l2 - 0.001)
	var n := (hand.origin - a).cross(b - a).normalized()
	_rot_global(sk, u, Quaternion((b - a).normalized(), ((to - a).normalized()).rotated(n, acos(clampf((l1 * l1 + r * r - l2 * l2) / (2.0 * l1 * r), -1.0, 1.0)))))
	var b2 := sk.get_bone_global_pose(f).origin
	_rot_global(sk, f, Quaternion((sk.get_bone_global_pose(h).origin - b2).normalized(), (to - b2).normalized()))
	sk.set_bone_global_pose(h, Transform3D(hand.basis, sk.get_bone_global_pose(h).origin))   # the palm stays as flat as the clip has it


func _rot_global(sk: Skeleton3D, b: int, q: Quaternion) -> void:
	if b < 0: return
	var t := sk.get_bone_global_pose(b)
	t.basis = Basis(q) * t.basis
	sk.set_bone_global_pose(b, t)


func _breathe(sk: Skeleton3D, dt: float) -> void:
	var walking: bool = folk.walk > 0.25
	var bpm := FolkMotion.num("breath.walk_bpm" if walking else "breath.rest_bpm", 14.0)
	_br = fmod(_br + dt * bpm / 60.0 * TAU, TAU); breaths += 1
	var s := sin(_br)
	_rot_global(sk, _b.chest, Quaternion(Vector3.RIGHT, deg_to_rad(-FolkMotion.num("breath.chest", 1.4) * s)))
	var sh := deg_to_rad(FolkMotion.num("breath.shoulder", 1.2) * maxf(0.0, s))
	_rot_global(sk, _b["clavicle.L"], Quaternion(Vector3.BACK, sh))    # +Z is the body's forward, +X its left
	_rot_global(sk, _b["clavicle.R"], Quaternion(Vector3.BACK, -sh))


## where you are, in this skeleton's space (or null)
func _target(sk: Skeleton3D):
	var p = folk.player_ref
	if p == null: return null
	if p is Node3D and (p as Node3D).is_inside_tree():   # the player's node sits at your eye (slopes, jumps, a mount)
		return sk.global_transform.affine_inverse() * (p as Node3D).global_position
	var x = p.get("x"); var z = p.get("z")
	if x == null or z == null: return null
	return sk.global_transform.affine_inverse() * Vector3(float(x), folk.global_position.y + Player.EYE, float(z))   # tests: x/z only, eye height


func _look(sk: Skeleton3D, dt: float) -> void:
	var hb: int = _b.head
	if hb < 0: return
	var T = _target(sk)
	var want := 0.0; var goal := Vector2.ZERO
	var hp := sk.get_bone_global_pose(hb).origin
	if T != null:
		var d: Vector3 = T - hp
		var flat := Vector2(d.x, d.z)
		if flat.length() < FolkMotion.num("look.r", 6.0) and flat.length() > 0.05 and d.normalized().z > FolkMotion.num("look.front", -0.35) and folk.atk_t <= 0.0 and folk.fight_t <= 0.0 and not folk.sit and folk._clip != "folk/sit_eat":
			want = 1.0
			var ylim := FolkMotion.num("look.yaw", 1.15)
			goal = Vector2(clampf(atan2(d.x, d.z), -ylim, ylim),
				clampf(atan2(d.y, flat.length()), -FolkMotion.num("look.pitch_down", 0.5), FolkMotion.num("look.pitch_up", 0.4)))
	w = move_toward(w, want, dt * FolkMotion.num("look.in_k" if want > w else "look.out_k", 2.0))
	if want > 0.0: aim = aim.lerp(goal, 1.0 - exp(-dt * FolkMotion.num("look.aim_k", 6.0)))
	# the clip's own head direction (body forward +Z rotated by the clip), then the turn that brings it to the aim
	var fwd_local := sk.get_bone_global_rest(hb).basis.inverse() * Vector3.BACK
	var cur := (sk.get_bone_global_pose(hb).basis * fwd_local).normalized()
	head_dir = cur
	if w <= 0.001: return
	var k := w * w * (3.0 - 2.0 * w)
	var des := Vector3(sin(aim.x) * cos(aim.y), sin(aim.y), cos(aim.x) * cos(aim.y)).normalized()
	if cur.dot(des) > 0.99999: return
	var full := Quaternion(cur, des)
	var share := FolkMotion.num("look.neck", 0.4)
	_rot_global(sk, _b.neck, Quaternion.IDENTITY.slerp(full, k * share))
	var cur2 := (sk.get_bone_global_pose(hb).basis * fwd_local).normalized()
	if cur2.dot(des) > 0.99999: return
	_rot_global(sk, hb, Quaternion.IDENTITY.slerp(Quaternion(cur2, des), k))
	head_dir = (sk.get_bone_global_pose(hb).basis * fwd_local).normalized()


func _blink(dt: float) -> void:
	_blink_t -= dt
	if _blink_t > 0.0: return
	var R: Array = FolkMotion.arr("blink.gap")
	_blink_t = _rng.randf_range(float(R[0]) if R.size() > 1 else 2.5, float(R[1]) if R.size() > 1 else 6.0)
	var p = folk.player_ref
	if p == null or not is_inside_tree() or not folk.model.has_meta("body"): return
	var x = p.get("x"); var z = p.get("z")
	if x == null or Vector2(float(x) - folk.global_position.x, float(z) - folk.global_position.z).length() > FolkMotion.num("blink.r", 10.0): return
	var kit := get_tree().root.get_node_or_null("PeopleKit")
	if kit != null and kit.has_method("blink"): kit.blink(folk.model)
