class_name TPMoves
extends SkeletonModifier3D
## Your third-person body's attacks (the owner, 20 Dec 2026: "new attacking animations, super complex, for every type
## of skill move attack"). Your body plays the very moves you see in first person (scripts/fp_moves.gd): each frame the
## view model's grips (rh, lh, already animated by FPMoves: combos, heavies, the left punch, spells, live sway) are
## mapped from the camera onto your shoulders by the same construction FPArms uses for your first-person arms, and the
## arms reach them with FPArms' own IK, so both views match by construction. Around the hands the moves' body channel
## (fp_moves.json "b") coils and unwinds the hips and chest (the hips lead, the chest follows), leans, crouches and steps
## the lead foot in, with the head held on target. The legs keep the walk/run clip except where a crouch or step bends
## them (two-bone leg IK keeps the feet planted). The weapon you hold (a copy of the view model's) sits in your hand.
## Runs after the AnimationPlayer at skeleton update; nothing here touches gameplay timers. Numbers: data/tp_moves.json.

const SPINE := ["hips", "spine", "chest", "neck", "head", "clavicle.L", "clavicle.R", "thigh.L", "shin.L", "foot.L", "thigh.R", "shin.R", "foot.R"]

static var _D := {}

var g                     # the Game
var R := {}               # FPArms.rig_of(our skeleton)
var bix := {}             # SPINE bone -> index
var w := 0.0              # influence 0..1 (the attack layer over the clip)
var wl := 0.0             # the left arm's share of it
var guard := 0.0          # seconds left in guard after a blow
var b_now := PackedFloat32Array([0, 0, 0, 0, 0, 0])
var b_from := PackedFloat32Array([0, 0, 0, 0, 0, 0])
var b_held := PackedFloat32Array([0, 0, 0, 0, 0, 0])
var mv := ""              # the move whose body is playing
var mv_l := ""
var t_now := 0.0
var fam := "fist"
var S := 1.0              # first-person arms' scale (view-model units per skeleton unit)
var C := Basis()          # the model root's frame to the skeleton's (no root scale)
var mid_rest := Vector3.ZERO
var chest_rest := Transform3D()
var grips := {}           # "R"/"L" -> Node3D carrying a copy of the weapon
var w_key := ""
var hands_ok := false     # the modelled hands are on (not headless)
var reach_err := {"R": 0.0, "L": 0.0}   # how far each hand fell short this frame (tests)
var last_b := PackedFloat32Array([0, 0, 0, 0, 0, 0])
var dbg := {}             # what this frame's pass did, for tests (the skeleton gives the clip's pose back after it)


static func D() -> Dictionary:
	if _D.is_empty():
		var f := FileAccess.open("res://data/tp_moves.json", FileAccess.READ)
		var j = JSON.parse_string(f.get_as_text()) if f else null
		_D = j if j is Dictionary else {}
	return _D


static func num(k: String, def: float) -> float: return float(D().get(k, def))


static func cap(k: String, def: float) -> float: return float(D().get("caps", {}).get(k, def))


## put the modifier on a Folk body built from the art pack (false for the old box body)
static func attach(body: Folk, game) -> TPMoves:
	if body == null or body.model == null: return null
	var sk := body.model.find_children("*", "Skeleton3D", true, false)
	if sk.is_empty(): return null
	var R0 := FPArms.rig_of(sk[0])
	if R0.is_empty(): return null
	var m := TPMoves.new(); m.name = "TPMoves"; m.g = game; m.R = R0
	sk[0].add_child(m)
	m._setup(body)
	return m


func _setup(body: Folk) -> void:
	var sk: Skeleton3D = R.skel
	for n in SPINE:
		var i := sk.find_bone(n)
		if i >= 0: bix[n] = i
	S = FPArms.num("scale", 1.15) * body.model.scale.x
	C = (body.model.global_transform.affine_inverse() * sk.global_transform).basis if body.model.is_inside_tree() else Basis()
	var mr := (sk.get_bone_global_rest(R.bi["upper_arm.L"]).origin + sk.get_bone_global_rest(R.bi["upper_arm.R"]).origin) / 2.0
	mid_rest = mr
	if bix.has("chest"): chest_rest = sk.get_bone_global_rest(bix.chest)
	# the modelled hands, in what your hands wear (not headless: there is no mesh data to read the material from)
	if DisplayServer.get_name() != "headless":
		var hm := _hand_look(body, sk)
		FPArms.add_hands(R, hm[0], hm[1])
		hands_ok = true


func _hand_look(body: Folk, sk: Skeleton3D) -> Array: return FPArms.hand_material(body.model, sk)


## where the view model's grip lands on this body, in skeleton space at rest (before the chest's own movement)
func map_grip(t: Transform3D) -> Transform3D:
	var Ri := Basis(Vector3.UP, PI)   # the arms' body faces +Z; the camera looks down -Z
	var M := (C.inverse() * Ri.inverse())
	var sh := FPArms.vec_of(D().get("shoulder"), FPArms.vec("shoulder", Vector3(0, -0.3, 0.16)))
	var o := mid_rest + M * ((t.origin - sh) / S)
	return Transform3D((M * t.basis).orthonormalized(), o)


func _process_modification_with_delta(dt: float) -> void:
	if g == null or R.is_empty(): return
	var sk: Skeleton3D = R.skel
	var p = g.player
	if p == null or g.vm_parts.is_empty(): return
	var fm = g.fp_moves
	fam = str(g.vm_fam)
	var fk := _folk()
	var sit: bool = fk != null and fk.sit
	_weapon_sync()
	# --- influence: in on a blow, held through the follow-through and a guard, then back to the clip (or a carry)
	var attacking: bool = p.swing > 0.0 or p.lswing > 0.0 or (fm != null and (fm.rec > 0.0 or fm.rec_l > 0.0))
	var test: bool = not g.vm_test.is_empty()
	if attacking or test: guard = num("guard_s", 1.4)
	else: guard = maxf(0.0, guard - dt)
	var moving: bool = fk != null and fk.walk > 0.25
	var carry: float = num("carry_fist", 0.0) if fam == "fist" else num("carry", 1.0) * (num("carry_walk", 0.7) if moving else 1.0)
	var want: float = 1.0 if (attacking or test or guard > 0.0) else carry
	if sit or (fk != null and fk.down): want = 0.0   # riding keeps the rider's own clip (rider_attack_r), and dying the fall's: what you hold stays in your hand
	var rate: float = (1.0 / maxf(0.01, num("in_s", 0.06))) if want > w else (1.0 / maxf(0.01, num("out_s", 0.4)))
	w = move_toward(w, want, dt * rate)
	var lv: bool = (g.vm_parts.lh as Node3D).visible
	wl = move_toward(wl, w if lv else 0.0, dt * rate)
	# --- the body channel of the move playing
	var b := _body(fm, p, dt)
	last_b = b
	if w <= 0.001:
		dbg = {"w": w}
		_hands_only(); return
	# what the clip says, to blend back to
	var keep := {}
	var all: Array = bix.values() + R.bi.values()
	for i in all: keep[i] = sk.get_bone_pose(i)
	var feet := {}
	for s in ["L", "R"]:
		if bix.has("foot." + s): feet[s] = sk.get_bone_global_pose(bix["foot." + s])
	# --- hips: lead the turn, drop for a crouch, carry forward into a step
	var yaw_h: float = clampf(b[0], -cap("yaw", 0.85), cap("yaw", 0.85))
	var yaw_c: float = clampf(b[1], -cap("yaw", 0.85), cap("yaw", 0.85))
	var lean: float = clampf(b[2], -0.3, cap("lean", 0.45))
	var side: float = clampf(b[3], -cap("side", 0.22), cap("side", 0.22))
	var crouch: float = clampf(b[4], 0.0, cap("crouch", 0.14)) * num("body_k", 1.0)
	var step: float = clampf(b[5], 0.0, cap("step", 0.3)) * num("body_k", 1.0)
	if bix.has("hips"):
		_turn(bix.hips, Basis(Vector3.UP, yaw_h), Vector3(0, -crouch, step * 0.45))
	# legs: feet stay planted where the clip put them, the lead (left) foot steps in
	for s in ["L", "R"]:
		if not feet.has(s) or not bix.has("thigh." + s): continue
		var ft: Transform3D = feet[s]
		if s == "L": ft.origin += Basis(Vector3.UP, yaw_h * 0.3) * Vector3(0, 0, step)
		_leg(s, ft)
	# --- spine and chest take the rest of the turn, the lean and the side bend
	var rest_yaw := yaw_c - yaw_h
	var sh := num("spine_share", 0.4)
	if bix.has("spine"): _turn(bix.spine, Basis(Vector3.UP, rest_yaw * sh) * Basis(Vector3.RIGHT, lean * sh) * Basis(Vector3.BACK, side * sh), Vector3.ZERO)
	if bix.has("chest"): _turn(bix.chest, Basis(Vector3.UP, rest_yaw * (1.0 - sh)) * Basis(Vector3.RIGHT, lean * (1.0 - sh)) * Basis(Vector3.BACK, side * (1.0 - sh)), Vector3.ZERO)
	# the head keeps looking where you look
	var hk := num("head_keep", 0.75)
	if bix.has("neck"): _turn(bix.neck, Basis(Vector3.UP, -yaw_c * hk * 0.5) * Basis(Vector3.RIGHT, -lean * hk * 0.5), Vector3.ZERO)
	if bix.has("head"): _turn(bix.head, Basis(Vector3.UP, -yaw_c * hk * 0.5) * Basis(Vector3.RIGHT, -lean * hk * 0.5 - float(p.pitch) * 0.4), Vector3.ZERO)
	dbg = {"yaw_c": yaw_c, "w": w, "b": b, "t": t_now, "mv": mv}
	for s in ["L", "R"]:
		if feet.has(s): dbg["foot_clip_" + s] = (feet[s] as Transform3D).origin; dbg["foot_" + s] = sk.get_bone_global_pose(bix["foot." + s]).origin
	dbg.shoulders = sk.get_bone_global_pose(R.bi["upper_arm.L"]).origin - sk.get_bone_global_pose(R.bi["upper_arm.R"]).origin
	# --- arms: the view model's grips, carried by the chest as it moves now, pitched with your look
	var Q := Transform3D()
	if bix.has("chest"): Q = sk.get_bone_global_pose(bix.chest) * chest_rest.affine_inverse()
	var pitch_rot := Basis(Vector3.RIGHT, -float(p.pitch) * num("pitch_k", 0.55))
	var vmrh: Node3D = g.vm_parts.rh; var vmlh: Node3D = g.vm_parts.lh
	var pole_vm := FPArms.vec("pole", Vector3(0.75, -1.0, 0.35))
	for s in ["R", "L"]:
		if s == "L" and wl <= 0.001: continue
		var n: Node3D = vmrh if s == "R" else vmlh
		var gs := map_grip(n.transform * _hold(s))
		gs = Transform3D(pitch_rot, mid_rest - pitch_rot * mid_rest) * gs
		gs = Q * gs
		var pv := pole_vm
		if s == "L": pv.x = -pv.x
		var pole: Vector3 = (Q.basis * (C.inverse() * Basis(Vector3.UP, PI).inverse() * pv)).normalized()
		for i in [R.bi["upper_arm." + s], R.bi["forearm." + s], R.bi["hand." + s]]: sk.set_bone_pose_rotation(i, (keep[i] as Transform3D).basis.get_rotation_quaternion())
		reach_err[s] = FPArms.solve(R, s, gs, pole, 1.0, _shape(s))
		dbg["tgt_" + s] = gs.origin; dbg["grip_" + s] = FPArms.grip_now(R, s).origin
	# --- blend the whole layer with the clip by the influence
	for i in all:
		var k: Transform3D = keep[i]
		var ww: float = w
		if R.bi.values().has(i) and sk.get_bone_name(i).ends_with(".L"): ww = wl
		if ww >= 0.999: continue
		var q0 := k.basis.get_rotation_quaternion(); var q1 := sk.get_bone_pose_rotation(i)
		sk.set_bone_pose_rotation(i, q0.slerp(q1, ww))
		sk.set_bone_pose_position(i, k.origin.lerp(sk.get_bone_pose_position(i), ww))
	_hands_only()


## the modelled hands and the weapon follow the hand bones as they are now
func _hands_only() -> void:
	var fk := _folk()
	var lie := smoothstep(0.7, 1.05, g.dying) if fk != null and fk.down else 0.0   # as your dead body lands, the hand opens and what it held lies flat (it stood up out of the fist)
	for s in ["R", "L"]:
		if hands_ok: FPArms.show_hand(R, s, 1.0, _shape(s) if lie < 0.5 else "open")
		if grips.has(s):
			(grips[s] as Node3D).transform = (FPArms.grip_now(R, s) * _hold(s).affine_inverse()).scaled_local(Vector3.ONE * _wscale())
			if lie > 0.0:
				var y: Vector3 = (grips[s] as Node3D).basis.y.normalized()
				(grips[s] as Node3D).basis = Basis(Quaternion.IDENTITY.slerp(Quaternion(y, Vector3(y.x, -0.1, y.z).normalized()), lie)) * (grips[s] as Node3D).basis
			dbg["weapon_" + s] = (grips[s] as Node3D).position; dbg["hand_grip_" + s] = FPArms.grip_now(R, s).origin


## the hand against its grip node (a spear's shaft runs across the node's own grip; Game.vm_hold)
func _hold(s: String) -> Transform3D:
	var H = g.get("vm_hold")
	return H[s] if H is Dictionary and H.get(s) is Transform3D else Transform3D()


func _shape(s: String) -> String:
	if s == "R":
		if fam == "bow": return "pinch"
		if fam == "fist": return "punch" if w > 0.5 else "open"
		return "fist"
	if fam == "staff": return "open"
	if str(g.get("vm_left")) in ["shield", "blade", "on", "bow"]: return "fist"
	return "punch" if wl > 0.5 else "open"


func _folk() -> Folk:
	var n: Node = get_parent()
	while n != null and not (n is Folk): n = n.get_parent()
	return n as Folk


## the move's body channel now: sampled where the hands are in the move, the hips a little ahead (they lead), blending
## out of the last move and easing home after one ends
func _body(fm, p, dt: float) -> PackedFloat32Array:
	var o := PackedFloat32Array([0, 0, 0, 0, 0, 0])
	if not g.vm_test.is_empty():
		if g.vm_test.has("mv"): o = _at(str(g.vm_test.mv), float(g.vm_test.get("t", 0.5)))
		return o
	if fm == null: return o
	var cur: String = str(fm.cur)
	if cur != "":
		var t: float = float(fm.t_r)
		if cur != mv: b_from = b_now.duplicate() if mv != "" or _any(b_now) else PackedFloat32Array([0, 0, 0, 0, 0, 0]); mv = cur
		o = _at(cur, t)
		var bl := 1.0 - smoothstep(0.0, FPMoves.num("blend_in", 0.3), t)
		if bl > 0.0: o = _lerp6(o, b_from, bl)
		b_held = o.duplicate()
		t_now = t
	elif float(fm.rec) > 0.0:
		mv = ""
		o = _lerp6(PackedFloat32Array([0, 0, 0, 0, 0, 0]), b_held, smoothstep(0.0, 1.0, float(fm.rec)))
	else: mv = ""
	var cl: String = str(fm.cur_l)
	if cl != "":
		var tl: float = float(fm.t_l)
		var ol := _at(cl, tl)
		for c in 6: o[c] += ol[c] * 0.8
	b_now = o
	return o


## a move's body at t: the hips sampled a little ahead of the chest
func _at(id: String, t: float) -> PackedFloat32Array:
	var o := FPMoves.sample_body(id, t)
	var hb := FPMoves.sample_body(id, t + num("hip_lead", 0.1))
	o[0] = hb[0]
	return o


static func _any(a: PackedFloat32Array) -> bool:
	for v in a: if absf(v) > 0.0001: return true
	return false


static func _lerp6(a: PackedFloat32Array, b: PackedFloat32Array, k: float) -> PackedFloat32Array:
	var o := PackedFloat32Array()
	for c in 6: o.append(lerpf(a[c], b[c], k))
	return o


## turn a bone by rot (skeleton space, about its own origin) and shift it by off, leaving its children to follow.
## Only its turn and its place are written, never its scale (FPArms.set_grot: writing whole global poses back made the
## scale creep, frame after frame)
func _turn(i: int, rot: Basis, off: Vector3) -> void:
	var sk: Skeleton3D = R.skel
	var gp := sk.get_bone_global_pose(i)
	if off != Vector3.ZERO:
		var par := sk.get_bone_parent(i)
		var pt := sk.get_bone_global_pose(par) if par >= 0 else Transform3D()
		sk.set_bone_pose_position(i, pt.affine_inverse() * (gp.origin + off))
	FPArms.set_grot(sk, i, rot * gp.basis.orthonormalized())


## two-bone leg IK: thigh and shin bend so the foot lands where ft says, the knee forward, the foot keeps its turn
func _leg(s: String, ft: Transform3D) -> void:
	var sk: Skeleton3D = R.skel
	var th: int = bix["thigh." + s]; var sh: int = bix["shin." + s]; var fo: int = bix["foot." + s]
	var a := sk.get_bone_rest(sh).origin.length(); var b := sk.get_bone_rest(fo).origin.length()
	var gt := sk.get_bone_global_pose(th)
	var d := ft.origin - gt.origin
	var dl := clampf(d.length(), absf(a - b) + 0.002, (a + b) * 0.999)
	if d.length() < 0.0001: return
	var dn := d.normalized()
	var ca := clampf((a * a + dl * dl - b * b) / (2.0 * a * dl), -1.0, 1.0)
	var pl: Vector3 = FPArms.vec_of(D().get("knee_pole"), Vector3(0, 0, 1))
	var hips_q := sk.get_bone_global_pose(bix.hips).basis.orthonormalized() if bix.has("hips") else Basis()
	pl = (hips_q * sk.get_bone_global_rest(bix.hips).basis.orthonormalized().inverse() * pl) if bix.has("hips") else pl
	var pd := pl - dn * pl.dot(dn)
	if pd.length() < 0.0001: return
	pd = pd.normalized()
	var K := gt.origin + dn * (ca * a) + pd * (sqrt(maxf(0.0, 1.0 - ca * ca)) * a)
	FPArms.set_grot(sk, th, FPArms._aim(gt.basis.orthonormalized(), (K - gt.origin).normalized()))
	FPArms.set_grot(sk, sh, FPArms._aim(sk.get_bone_global_pose(sh).basis.orthonormalized(), (gt.origin + dn * dl - K).normalized()))
	FPArms.set_grot(sk, fo, ft.basis)


func _wscale() -> float:
	return num("weapon_k", 1.8) / (S * maxf(0.001, C.get_scale().x))


## a copy of the weapon your first-person hands hold (the view model's), in your third-person hands
func _weapon_sync() -> void:
	var k := "%s|%s|%s" % [g.vm_key, g.vm_parts.has("shield"), g.vm_parts.has("real")]
	if k == w_key: return
	w_key = k
	for s in grips: (grips[s] as Node3D).queue_free()
	grips = {}
	var sk: Skeleton3D = R.skel
	for s in ["R", "L"]:
		var src: Node3D = g.vm_parts.rh if s == "R" else g.vm_parts.lh
		var gn := Node3D.new(); gn.name = "grip_" + s
		var n := 0
		for c in src.get_children():
			if not (c is Node3D) or not (c as Node3D).visible or c.has_meta("vm") or c is Light3D: continue
			var cp := c.duplicate() as Node3D
			gn.add_child(cp); n += 1
			for gi in cp.find_children("*", "GeometryInstance3D", true, false): (gi as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		if n == 0: gn.free(); continue
		sk.add_child(gn)
		grips[s] = gn
