class_name FPArms
extends Node3D
## Your own arms in first person (the owner, 20 Dec 2026: "the first person hands don't match the regular ones").
## The body PeopleKit builds for your third-person self, in your own skin, sleeves, gloves and armour, cut down to
## its two arms (every triangle whose corners all belong to an arm bone) and posed every frame by two-bone IK, so
## each hand holds its grip: the view model's rh and lh nodes, which the attack moves animate (scripts/fp_moves.gd).
## The rig's own hand (one bone for four fingers: a claw) shrinks away under modelled hands (fist round a grip, bare
## punch fist, open, bow-string pinch; tools/art_kit/scripts/fp_fist.py) and a weapon's grip runs through the fist.
## An arm never locks out straight (the owner played it, 21 Dec 2026: "the hand animations are messed up"; a far
## grip stretched the arm into a pole): past `follow_from` of its length the shoulder goes with the hand, like a real
## reach (`follow`), and the last of the reach is eased (`reach_soft`..`reach_max`). The elbow leans toward where the
## hand points (`pole_hand`), a hand coming into or out of use is raised and lowered (`use_s`), not popped. The IK
## and the hands are static (rig_of, solve, add_hands, grip_now) so your third-person body uses them too
## (scripts/tp_moves.gd).
## build() returns false where the pack body or its mesh data is missing (a headless run keeps no mesh data), and
## the old drawn arms stay then. Numbers: data/fp_arms.json.

const ARMB := ["upper_arm", "forearm", "hand", "fingers", "thumb"]
## the grip's frame (x right, y up the blade, z back toward you) to the hand bone's (y wrist to knuckles, -z thumb)
const GRIP_TO_HAND := Basis(Vector3(-1, 0, 0), Vector3(0, 0, -1), Vector3(0, -1, 0))

static var _D := {}
static var _mesh_cache := {}
static var _hand_mats := {}   # mesh cache key -> [[mesh name, material]] of surfaces the hand wears (skin, gloves)
const FIST := {"R": "res://assets/models/fp/fist_R.glb", "L": "res://assets/models/fp/fist_L.glb"}
const HANDS := {"fist": FIST, "open": {"R": "res://assets/models/fp/open_R.glb", "L": "res://assets/models/fp/open_L.glb"},
	"pinch": {"R": "res://assets/models/fp/pinch_R.glb", "L": "res://assets/models/fp/pinch_L.glb"},
	"punch": {"R": "res://assets/models/fp/punch_R.glb", "L": "res://assets/models/fp/punch_L.glb"}}
const FIST_KNUCKLE := 0.088   # the fist model's wrist-to-knuckle length (tools/art_kit/scripts/fp_fist.py)
const HAND := -39.0   # "bare skin on a hand" as the people shader reads it from UV2.y (1 - code 40). Not read off the body's own hand: a woman's thumb carries the torso's code, and whatever she wore there pulled every finger in to splinters

var body: Node3D = null
var skel: Skeleton3D = null
var key := ""
var ok := false
var bi := {}            # bone name -> index
var rest_q := {}        # bone index -> its rest rotation
var len_a := {}         # "R"/"L" -> upper arm length, skeleton space
var len_b := {}         # forearm length
var curl := {"R": 1.0, "L": 1.0}   # 1 a closed fist, 0 an open hand (casting, a bow's string hand at rest)
var shape := {"R": "", "L": ""}    # a hand shape that overrides the curl: "fist", "punch", "open", "pinch" (a bow's string hand)
var hold := {"R": Transform3D(), "L": Transform3D()}   # the hand against its grip node (a spear's shaft runs across the node's own grip)
var use_w := {"R": 1.0, "L": 0.0}  # 0 hanging out of view .. 1 on its grip, eased
var reach := {"R": 0.0, "L": 0.0}  # how far each arm is stretched this frame, 0..1 of its length (tests)
var went := {"R": Vector3.ZERO, "L": Vector3.ZERO}   # how far each shoulder went with its hand (skeleton space; tests)
var fell := {"R": 0.0, "L": 0.0}   # how far short of its grip each hand fell (skeleton space; tests)
var rig := {}           # the arms' bones and modelled hands (rig_of, add_hands)
## the rig has one bone for all four fingers, which only bends them into a claw: a closed hand shows a modelled fist
## on the hand bone instead (the rig's fingers fold away under it); an open hand shows the rig's own fingers
var fists := {}
var hand_mat: Material = null


const LAYER := 1 << 16   # your own first-person arms and what they hold (the carried lamp skips it)
var _extra := 0          # split screen adds its hands-only layer (scripts/split.gd)


## put the arms and what they hold (the whole view model) on their own layer, plus split screen's when Player 2 is in
func relayer(extra := _extra) -> void:
	_extra = extra
	for vi in get_parent().find_children("*", "VisualInstance3D", true, false): (vi as VisualInstance3D).layers = LAYER | extra


static func D() -> Dictionary:
	if _D.is_empty():
		var f := FileAccess.open("res://data/fp_arms.json", FileAccess.READ)
		var j = JSON.parse_string(f.get_as_text()) if f else null
		_D = j if j is Dictionary else {"scale": 0.62}
	return _D


static func num(k: String, def: float) -> float: return float(D().get(k, def))


static func vec(k: String, def: Vector3) -> Vector3:
	var a = D().get(k)
	return Vector3(float(a[0]), float(a[1]), float(a[2])) if a is Array and a.size() >= 3 else def


static func vec_of(a, def: Vector3) -> Vector3:
	return Vector3(float(a[0]), float(a[1]), float(a[2])) if a is Array and a.size() >= 3 else def


## a hand's place against its grip node, from data (holds.<family>.R / L_on): {"pos": [x, y, z], "x": [..], "y": [..]
## (the hand grip's own x and y axes in the node's frame; z = x cross y), "roll": degrees about the channel (y)}
static func hold_of(h) -> Transform3D:
	if not (h is Dictionary): return Transform3D()
	var b := Basis()
	if h.get("x") is Array and h.get("y") is Array:
		var x := vec_of(h.x, Vector3.RIGHT).normalized(); var y := vec_of(h.y, Vector3.UP).normalized()
		b = Basis(x, y, x.cross(y).normalized()).orthonormalized()
	if h.has("roll"): b = b * Basis(Vector3.UP, deg_to_rad(float(h.roll)))
	return Transform3D(b, vec_of(h.get("pos"), Vector3.ZERO))


## the left hand's place on a long weapon (holds.<family>.L_on) for a right grip at rg (the view model's frame): at
## its `pos`, or slid back along the shaft toward the right hand (`slide`: the nearest it comes, along `axis`) as far
## as it takes to stay within `on_reach` arm lengths of its shoulder sh. A thrust slides the shaft through the leading
## hand; the hand does not chase it out of reach.
static func on_shaft(h, rg: Transform3D, sh: Vector3) -> Transform3D:
	var T := hold_of(h)
	if not (h is Dictionary) or not h.has("slide"): return T
	var far := T.origin; var near := vec_of(h.slide, far)
	var lim: float = num("on_reach", 1.0) * num("arm_len", 0.66)
	if (rg * far - sh).length() <= lim: return T
	# walk back toward the right hand until it is in reach
	for i in 8:
		var k := (i + 1) / 8.0
		T.origin = far.lerp(near, k)
		if (rg * T.origin - sh).length() <= lim: break
	# and settle between the last two steps, so it glides
	var lo := T.origin; var hi := far.lerp(near, maxf(0.0, (T.origin - far).length() / maxf(0.0001, (near - far).length()) - 0.125))
	for i in 6:
		var m := (lo + hi) * 0.5
		if (rg * m - sh).length() <= lim: lo = m
		else: hi = m
	T.origin = lo
	return T


## where a shoulder sits at rest in the view model's frame
func shoulder_vm(s: String) -> Vector3:
	if not ok or skel == null: return vec("shoulder", Vector3(0, -0.34, 0.02))
	var par := get_parent() as Node3D
	var g0: Vector3 = skel.global_transform * skel.get_bone_global_rest(rig.bi["upper_arm." + s]).origin
	return par.global_transform.affine_inverse() * g0 if par != null else g0


## what a people body's hands wear, for the modelled hands: [material, fit] (fit as add_hands takes it). Gloves or
## gauntlets over bare skin, bare skin over anything else; the material PeopleKit dressed the piece in (material_override)
static func hand_material(root: Node3D, sk: Skeleton3D) -> Array:
	var best: Array = []; var rank := -1
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.skin == null or not (m.mesh is ArrayMesh): continue
		var handb := {}
		for b in m.skin.get_bind_count():
			var nm := str(m.skin.get_bind_name(b))
			if nm == "":
				var bb := m.skin.get_bind_bone(b)
				nm = sk.get_bone_name(bb) if bb >= 0 and bb < sk.get_bone_count() else ""
			if nm.get_slice(".", 0) in ["hand", "fingers", "thumb"]: handb[b] = true
		var src := m.mesh as ArrayMesh
		for s in src.get_surface_count():
			var A := src.surface_get_arrays(s)
			if A.size() <= Mesh.ARRAY_WEIGHTS or not (A[Mesh.ARRAY_BONES] is PackedInt32Array) or not (A[Mesh.ARRAY_WEIGHTS] is PackedFloat32Array): continue
			var nv: int = (A[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
			var BN: PackedInt32Array = A[Mesh.ARRAY_BONES]; var WT: PackedFloat32Array = A[Mesh.ARRAY_WEIGHTS]
			var per: int = BN.size() / maxi(1, nv)
			if per <= 0: continue
			var nh := 0; var hv := 0; var huv := PackedVector2Array()
			var UVA = A[Mesh.ARRAY_TEX_UV]
			for v in nv:
				var bw := -1.0; var bb := -1
				for q in per:
					if WT[v * per + q] > bw: bw = WT[v * per + q]; bb = BN[v * per + q]
				if handb.has(bb):
					nh += 1; hv = v
					if UVA is PackedVector2Array and v < (UVA as PackedVector2Array).size() and nh % 3 == 0 and huv.size() < 96: huv.append(UVA[v])
			if nh <= 20 or src.surface_get_material(s) == null: continue
			var nmm := str(m.name).to_lower()
			var r := 2 if ("glove" in nmm or "gauntlet" in nmm) else (1 if "body" in nmm else 0)
			if r <= rank: continue
			var cc = A[Mesh.ARRAY_COLOR]
			var col: Color = (cc as PackedColorArray)[hv] if cc is PackedColorArray and hv < (cc as PackedColorArray).size() else Color.WHITE
			rank = r
			best = [m.name, m.material_override if m.material_override != null else src.surface_get_material(s), col, huv]
	if best.is_empty(): return [null, []]
	var mat: Material = best[1]
	if mat is BaseMaterial3D: mat = _flat_of(mat as BaseMaterial3D, best[3])
	return [mat, best]


func clear() -> void:
	if body != null: body.queue_free()
	body = null; skel = null; ok = false; bi = {}; rest_q = {}; fists = {}; hand_mat = null; rig = {}


## (re)build for this look (what Player.gear_look() returns); cheap when nothing changed
func build(look: Dictionary) -> bool:
	var k := JSON.stringify(look)
	if k == key: return ok
	key = k
	clear()
	if not (bool(D().get("enabled", true)) or OS.get_environment("FP_ARMS") != ""): return false
	if DisplayServer.get_name() == "headless" or not Folk._pack_ready() or not is_inside_tree(): return false
	var kit := get_tree().root.get_node_or_null("PeopleKit")
	if kit == null: return false
	var f := Folk.new()
	var L: Dictionary = f._dressed_look(look, 11)
	f.free()
	if L.is_empty(): return false
	var b = kit.build_look(L)
	if not (b is Node3D): return false
	body = b
	var sk := body.find_children("*", "Skeleton3D", true, false)
	if sk.is_empty(): body.free(); body = null; return false
	skel = sk[0]
	var anim := body.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if anim != null: anim.stop(); anim.active = false   # the bones are ours now
	rig = rig_of(skel)
	if rig.is_empty(): body.free(); body = null; return false
	bi = rig.bi; rest_q = rig.rest_q; len_a = rig.len_a; len_b = rig.len_b
	# keep only the arms: skinned pieces are cut to their arm triangles, rigid ones stay only on an arm (a shield)
	var kept := 0
	var keys := []   # [mesh instance, shape values]: set again once the body is in the tree
	for mi in body.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.custom_aabb = AABB(Vector3(-4, -4, -4), Vector3(8, 8, 8))   # posed far from its rest: never culled
		if m.skin == null or not (m.mesh is ArrayMesh):
			m.visible = _rides_arm(m)
			continue
		var vals := []
		for i in m.mesh.get_blend_shape_count(): vals.append(m.get_blend_shape_value(i))
		var am = _arms_only(m)
		if am == null: body.free(); body = null; return false   # no mesh data to cut
		m.mesh = am
		keys.append([m, vals])
		m.visible = am.get_surface_count() > 0
		if m.visible: kept += 1
	if kept == 0: body.free(); body = null; return false
	_add_fists()
	add_child(body)
	_fill_light()
	# the lamp you carry sits a hand's width from these arms and would blast them white: they're on their own layer,
	# which it leaves out (the sun and the world's lamps still light them)
	relayer(_extra)
	_skin_sss(num("sss", 0.0))
	for kv in keys:
		var m2: MeshInstance3D = kv[0]
		if not m2.visible or m2.mesh.get_surface_count() == 0: continue   # nothing of it is left on the arms
		for i in mini(kv[1].size(), m2.mesh.get_blend_shape_count()): m2.set_blend_shape_value(i, kv[1][i])
	# the body faces +Z and stands on its feet: turn it to look where you look, sized for the view, shoulders
	# just below and behind your eye
	body.rotation = Vector3(0, PI, 0)
	body.scale = Vector3.ONE * num("scale", 0.62) * float(L.get("height", 1.0))
	body.position = Vector3.ZERO
	var mid := (to_local(skel.global_transform * skel.get_bone_global_rest(bi["upper_arm.L"]).origin) + to_local(skel.global_transform * skel.get_bone_global_rest(bi["upper_arm.R"]).origin)) / 2.0
	body.position = vec("shoulder", Vector3(0, -0.3, 0.16)) - mid
	ok = true
	return true


## the modelled hands (fist, open, pinch) for each side, in what the hand wears
func _add_fists() -> void:
	var best: Array = []; var rank := -1
	for mi in body.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null: continue
		for c in _hand_mats.get(m.get_meta("fp_ck", ""), []):
			var nm := str(c[0]).to_lower()
			var r := 2 if ("glove" in nm or "gauntlet" in nm) else (1 if "body" in nm else 0)
			if r > rank:
				rank = r; best = c.duplicate()
				if m.material_override != null: best[1] = m.material_override
	hand_mat = best[1] if not best.is_empty() else null
	if OS.get_environment("FP_LOG") != "" and not best.is_empty(): print("fp_arms: fist wears %s from '%s' (%s)" % [hand_mat.get_class() if hand_mat else "nothing", best[0], "the hand's own material" if not (hand_mat is BaseMaterial3D) else "a flat copy"])
	if hand_mat is BaseMaterial3D: hand_mat = _flat_of(hand_mat as BaseMaterial3D, best[3])
	add_hands(rig, hand_mat, best)
	fists = {}
	for s in ["R", "L"]:
		if rig.models.has(s): fists[s] = rig.models[s].fist


## the lamp you carry leaves your arms out (a hand's width away it would blast them white), so by torchlight they had
## only the room's dim ambient light: flat brown mittens (a staff's orb lit its hands, so those looked right). A soft
## light of their own, up and to the right like a lamp held high, gives them their shape; it lights nothing else
## (fp_arms.json "fill")
var _fill: OmniLight3D = null
func _fill_light() -> void:
	var F: Dictionary = D().get("fill", {})
	if _fill == null:
		_fill = OmniLight3D.new(); _fill.name = "ArmsFill"; add_child(_fill)
	_fill.light_cull_mask = LAYER
	_fill.light_color = Color(str(F.get("color", "#ffd7a0")))
	_fill.light_energy = float(F.get("energy", 0.3))
	_fill.light_specular = float(F.get("specular", 2.0))   # the glint on a held blade: bare metal is near black by torchlight without it
	_fill.omni_range = float(F.get("range", 1.8))
	_fill.position = vec_of(F.get("pos"), Vector3(0.3, 0.35, 0.1))


## the people shader's subsurface glow is a screen-space blur that grows as a body comes nearer: on arms a hand's width
## from your eye it smeared every shadow away (flat brown mittens by torchlight, pale and see-through in sunlight). Your
## arms wear their own copy of each such material with it set to v (fp_arms.json "sss"); other bodies keep theirs
func _skin_sss(v: float) -> void:
	var dup := {}
	for mi in body.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.material_override is ShaderMaterial:
			var mo: ShaderMaterial = m.material_override
			if not dup.has(mo): dup[mo] = mo.duplicate(); (dup[mo] as ShaderMaterial).set_shader_parameter("subsurface", v)
			m.material_override = dup[mo]
		elif m.material_override == null and m.mesh != null:
			for s in m.mesh.get_surface_count():
				var sm := m.get_active_material(s)
				if not (sm is ShaderMaterial): continue
				if not dup.has(sm): dup[sm] = sm.duplicate(); (dup[sm] as ShaderMaterial).set_shader_parameter("subsurface", v)
				m.set_surface_override_material(s, dup[sm])
	if dup.has(hand_mat): hand_mat = dup[hand_mat]


## the bones of a people body's arms and their rest: {} when a bone is missing. Shared by your first-person arms and
## your third-person body (scripts/tp_moves.gd)
static func rig_of(sk: Skeleton3D) -> Dictionary:
	var R := {"skel": sk, "bi": {}, "rest_q": {}, "rest_s": {}, "len_a": {}, "len_b": {}, "roots": {}, "models": {}, "msc": {}, "shape": {}, "clav": {}}
	for s in ["L", "R"]:
		R.clav[s] = sk.find_bone("clavicle." + s)   # -1 where a rig has none: the upper arm itself is carried then
		for n in ARMB:
			var i := sk.find_bone(n + "." + s)
			if i < 0: return {}
			R.bi[n + "." + s] = i; R.rest_q[i] = sk.get_bone_rest(i).basis.get_rotation_quaternion()
			R.rest_s[i] = sk.get_bone_pose_scale(i)   # as the body was built (thicker or thinner arms)
		R.len_a[s] = sk.get_bone_rest(R.bi["forearm." + s]).origin.length()
		R.len_b[s] = sk.get_bone_rest(R.bi["hand." + s]).origin.length()
		R.msc[s] = sk.get_bone_rest(R.bi["fingers." + s]).origin.length() / FIST_KNUCKLE * num("fist_scale", 1.0)
	return R


## put the three modelled hands on each side of a rig, under a node that follows the hand (not a BoneAttachment: the
## rig's own hand is shrunk away under them, and the models must not shrink with it). fit is a hand surface's
## [name, material, colour, uvs] for the people shader, or [] for a plain material
static func add_hands(R: Dictionary, mat: Material, fit: Array) -> void:
	var sk: Skeleton3D = R.skel
	R.bare = not fit.is_empty() and not ("glove" in str(fit[0]).to_lower() or "gauntlet" in str(fit[0]).to_lower())
	for s in ["R", "L"]:
		var root := Node3D.new(); root.name = "hand_" + s
		sk.add_child(root)
		R.roots[s] = root
		var M := {}
		for k in HANDS:
			var ps = load(HANDS[k][s])
			if not (ps is PackedScene): continue
			var f: Node3D = ps.instantiate()
			f.scale = Vector3.ONE * float(R.msc[s])
			for fm in f.find_children("*", "MeshInstance3D", true, false):
				if not fit.is_empty(): _fit_mesh(fm as MeshInstance3D, f.scale.x, fit[2], R.bare)
				(fm as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				(fm as MeshInstance3D).custom_aabb = AABB(Vector3(-4, -4, -4), Vector3(8, 8, 8))
				if mat != null: (fm as MeshInstance3D).material_override = mat
			f.visible = false
			root.add_child(f)
			M[k] = f
		R.models[s] = M


## where the grip sits in the modelled hand's frame (skeleton units): the weapon's turn and the fist's channel
static func grip_in_hand(R: Dictionary, s: String) -> Transform3D:
	var c := vec("grip_in_hand", Vector3(0.014, 0.083, 0.0))
	if s == "L": c.x = -c.x
	return Transform3D(GRIP_TO_HAND.inverse(), c * float(R.msc[s]))


## the rig's hand bone against the modelled hand (data hand_fix, degrees)
static func fix_of(s: String) -> Basis:
	var fx: Array = D().get("hand_fix", {}).get(s, [0, 0, 0])
	return Basis.from_euler(Vector3(deg_to_rad(float(fx[0])), deg_to_rad(float(fx[1])), deg_to_rad(float(fx[2]))))


## the modelled hand's frame in skeleton space, from the hand bone as it is posed now
static func hand_frame(R: Dictionary, s: String) -> Transform3D:
	var sk: Skeleton3D = R.skel
	var gh := sk.get_bone_global_pose(R.bi["hand." + s])
	return Transform3D(Basis(gh.basis.get_rotation_quaternion()) * fix_of(s).inverse(), gh.origin)


## the grip as the hand really holds it now (skeleton space): where the weapon goes. The hand may sit a little
## turned on the handle (solve eases the wrist; R.adj): the weapon keeps its own turn
static func grip_now(R: Dictionary, s: String) -> Transform3D:
	var hf := hand_frame(R, s)
	var gi := grip_in_hand(R, s)
	var adj: Basis = R.get("adj", {}).get(s, Basis())
	return Transform3D(hf.basis * adj.inverse() * gi.basis, hf * gi.origin)


## move the modelled hand onto the hand bone and show the right shape: "fist", "open", "pinch" ("" picks by curl)
static func show_hand(R: Dictionary, s: String, cl: float, shape: String) -> void:
	if not R.roots.has(s): return
	(R.roots[s] as Node3D).transform = hand_frame(R, s)
	if shape == "": shape = "fist" if cl >= num("fist_at", 0.7) else "open"
	var M: Dictionary = R.models.get(s, {})
	if not M.has(shape): shape = "fist"
	for k in M: (M[k] as Node3D).visible = k == shape
	R.shape[s] = shape
	# the rig's own hand and fingers shrink away inside the model (a claw otherwise)
	var sk: Skeleton3D = R.skel
	var hs := vec("wrist_fill", Vector3(0.5, 0.2, 0.75)) if R.get("bare", false) else Vector3.ONE * num("rig_hand", 0.2)
	sk.set_bone_pose_scale(R.bi["hand." + s], hs)
	sk.set_bone_pose_scale(R.bi["fingers." + s], Vector3.ONE * 0.05); sk.set_bone_pose_scale(R.bi["thumb." + s], Vector3.ONE * 0.05)


## how far an arm really stretches for a wrist d away (both in arm lengths): as asked up to `reach_soft`, then eased
## toward `reach_max`, which it never passes, so the elbow never locks out straight
static func soft_reach(d: float) -> float:
	var k := num("reach_soft", 0.9); var m := maxf(k + 0.001, num("reach_max", 0.975))
	if d <= k: return d
	return k + (m - k) * (1.0 - exp(-(d - k) / (m - k)))


## the wrist a grip asks for (skeleton space): the grip, less the way from the wrist to the fist's channel
static func wrist_of(R: Dictionary, s: String, G: Transform3D) -> Vector3:
	var F := Basis(G.basis.orthonormalized() * GRIP_TO_HAND).orthonormalized()
	return G.origin - F * grip_in_hand(R, s).origin


## how far the shoulder goes with the hand (skeleton space) when the wrist is asked to W from a shoulder at S: nothing
## inside `follow_from` of the arm's length, then most of the rest (`follow_k`), up to `follow_max` arm lengths. A real
## reach: the shoulder comes forward and the elbow stays bent.
static func follow(R: Dictionary, s: String, S: Vector3, W: Vector3) -> Vector3:
	var L: float = float(R.len_a[s]) + float(R.len_b[s])
	var d := W - S
	var dl := d.length()
	var from := L * num("follow_from", 0.8)
	if dl <= from or dl < 0.0001: return Vector3.ZERO
	var mx := L * num("follow_max", 0.5)
	return d / dl * (mx * (1.0 - exp(-(dl - from) * num("follow_k", 0.9) / mx)))


## how far a hand may turn on what it holds to spare the wrist (degrees): round the handle (a round shaft lets the hand
## sit anywhere round it; a blade's edge keeps it nearly where it is) and slanted across the palm. Set per weapon
## family by the game (data holds.<family>.roll / slant, else wrist_roll / wrist_slant); shared by both views.
static var wrist_free := {"R": Vector2(25, 26), "L": Vector2(25, 26)}


## the hand's frame eased toward the forearm's line f: rolled round the handle (its z) and slanted across the palm
## (round its x), each no further than allowed. A wrist bent double is what this spares.
static func ease_wrist(F: Basis, f: Vector3, s: String) -> Basis:
	var lim: Vector2 = wrist_free.get(s, Vector2(25, 26))
	var o := F
	var p := f - o.z * f.dot(o.z)   # round the handle
	if lim.x > 0.0 and p.length() > 0.05:
		var a := clampf(atan2(o.x.dot(p) * -1.0, o.y.dot(p)), -deg_to_rad(lim.x), deg_to_rad(lim.x)) * smoothstep(0.05, 0.4, p.length())
		o = Basis(o.z, a) * o
	p = f - o.x * f.dot(o.x)        # across the palm
	if lim.y > 0.0 and p.length() > 0.05:
		var b := clampf(atan2(o.z.dot(p), o.y.dot(p)), -deg_to_rad(lim.y), deg_to_rad(lim.y)) * smoothstep(0.05, 0.4, p.length())
		o = Basis(o.x, b) * o
	return o.orthonormalized()


## two-bone IK on one arm, all in skeleton space: the shoulder stays, the elbow bends toward the pole (leaning toward
## where the hand points, so the wrist is not wrung), the modelled hand takes the grip's turn with its channel on the
## grip, eased a little round the handle toward the forearm's line (ease_wrist). The arm never locks straight
## (soft_reach). Returns how far short the hand fell (0 when it reached)
static func solve(R: Dictionary, s: String, G: Transform3D, pole_dir: Vector3, cl: float, shape: String) -> float:
	var sk: Skeleton3D = R.skel
	var F0 := Basis(G.basis.orthonormalized() * GRIP_TO_HAND).orthonormalized()
	var F := F0
	var gi := grip_in_hand(R, s)
	var ua: int = R.bi["upper_arm." + s]; var fa: int = R.bi["forearm." + s]; var ha: int = R.bi["hand." + s]
	# the arm's bones keep the size and the joints they were built with (your body's shape), every frame
	for bn in [ua, fa]: sk.set_bone_pose_scale(bn, R.rest_s[bn])
	for bn in [fa, ha]: sk.set_bone_pose_position(bn, sk.get_bone_rest(bn).origin)
	var gu := sk.get_bone_global_pose(ua)
	var S := gu.origin
	var a: float = R.len_a[s]; var b: float = R.len_b[s]
	var E := S; var Wc := S; var dl0 := 0.0; var dl := 0.0
	for pass_i in 3:
		var W: Vector3 = G.origin - F * gi.origin
		var d := W - S
		dl0 = d.length()
		if dl0 < 0.0001: return 0.0
		var dn := d / dl0
		dl = clampf(soft_reach(dl0 / (a + b)) * (a + b), absf(a - b) + 0.002, (a + b) * 0.998)
		var ca := clampf((a * a + dl * dl - b * b) / (2.0 * a * dl), -1.0, 1.0)
		var pd := pole_dir - dn * pole_dir.dot(dn)
		if pd.length() < 0.0001: pd = dn.cross(Vector3.RIGHT)
		pd = pd.normalized()
		# the forearm wants to run the way the hand points (wrist to knuckles): lean the elbow toward where that puts it
		var ph: Vector3 = -(F.y)
		ph -= dn * ph.dot(dn)
		var kh := num("pole_hand", 0.35)
		if kh > 0.0 and ph.length() > 0.05:
			var mixd := pd * (1.0 - kh) + ph.normalized() * (kh * minf(1.0, ph.length() * 1.5))
			if mixd.length() > 0.2: pd = mixd.normalized()
		# the elbow swings round no faster than `pole_rate` allows (R.pole_k, set by whoever knows the frame's length):
		# where the hand passes close under the shoulder the elbow's place is touchy and would whip round in a frame
		var pk: float = float(R.get("pole_k", 1.0))
		var pp = R.get("pole_prev", {}).get(s)
		if pk < 1.0 and pp is Vector3:
			var sm: Vector3 = (pp as Vector3).lerp(pd, pk)
			sm -= dn * sm.dot(dn)
			if sm.length() > 0.05: pd = sm.normalized()
		if pass_i == 2:
			if not R.has("pole_prev"): R["pole_prev"] = {}
			R.pole_prev[s] = pd
		E = S + dn * (ca * a) + pd * (sqrt(maxf(0.0, 1.0 - ca * ca)) * a)
		Wc = S + dn * dl
		if pass_i < 2: F = ease_wrist(F0, (Wc - E).normalized(), s)
	if not R.has("adj"): R["adj"] = {}
	R.adj[s] = F0.inverse() * F
	var hb: Basis = (F * fix_of(s)).orthonormalized()
	# Only ever the bones' TURNS are written (set_grot). Writing whole global poses back (as this did) re-derived each
	# bone's scale from last frame's matrices every frame, and the rounding fed on itself: after a minute of play the
	# forearm was twice as long and half as thick, and still growing. That was the "arm like a rubber pole".
	set_grot(sk, ua, _aim(gu.basis.orthonormalized(), (E - S).normalized()))
	var fb := _aim(sk.get_bone_global_pose(fa).basis.orthonormalized(), (Wc - E).normalized())
	# some of the wrist's turn goes into the forearm, so the wrist doesn't wring like a cloth
	var rel := (fb.inverse() * hb).get_rotation_quaternion()
	var tw := Quaternion(0.0, rel.y, 0.0, rel.w).normalized()
	fb = fb * Basis(Quaternion.IDENTITY.slerp(tw, num("forearm_twist", 0.5)))
	set_grot(sk, fa, fb)
	set_grot(sk, ha, hb)
	show_hand(R, s, cl, shape)
	return absf(dl0 - dl)


## turn bone i to this rotation in skeleton space, leaving its scale and its place alone (see solve)
static func set_grot(sk: Skeleton3D, i: int, rot: Basis) -> void:
	var par := sk.get_bone_parent(i)
	var pb := sk.get_bone_global_pose(par).basis.orthonormalized() if par >= 0 else Basis()
	sk.set_bone_pose_rotation(i, (pb.inverse() * rot.orthonormalized()).get_rotation_quaternion())


## a plain material in the colour the hand wears: its texture averaged where the hand's vertices sit on it
static func _flat_of(m: BaseMaterial3D, uvs: PackedVector2Array) -> Material:
	var c := m.albedo_color
	var tx := m.albedo_texture
	if tx != null and not uvs.is_empty():
		var im := tx.get_image()
		if im != null:
			if im.is_compressed(): im = im.duplicate(); im.decompress()
			var sum := Color(0, 0, 0, 0); var n := 0
			for u in uvs:
				var px := Vector2i(clampi(int(fposmod(u.x, 1.0) * im.get_width()), 0, im.get_width() - 1), clampi(int(fposmod(u.y, 1.0) * im.get_height()), 0, im.get_height() - 1))
				sum += im.get_pixelv(px); n += 1
			if n > 0: c = Color(sum.r / n, sum.g / n, sum.b / n) * m.albedo_color
	var f := StandardMaterial3D.new()
	f.albedo_color = c * num("fist_tone", 0.9)   # a fist faces the light more squarely than a forearm
	f.roughness = m.roughness; f.metallic = m.metallic
	f.shading_mode = m.shading_mode
	return f


## give the fist what the people shader reads: rest position in UV (x, y) and UV2.x (z), the hand's region in UV2.y,
## its tint in COLOR (scripts/people/character.gdshader). A bare hand is rounded off at the joint, and the body's own wrist
## fills it (wrist_fill): as modelled it runs back over the forearm, wider than it, which is right for a glove's cuff but
## made bare hands look like rubber gloves (tried in every bend and shape: data fp_arms.json wrist_round)
static func _fit_mesh(mi: MeshInstance3D, sc: float, col: Color, bare := false) -> void:
	var src := mi.mesh as ArrayMesh
	if src == null: return
	var out := ArrayMesh.new()
	for s in src.get_surface_count():
		var A := src.surface_get_arrays(s)
		var V: PackedVector3Array = A[Mesh.ARRAY_VERTEX]
		var U := PackedVector2Array(); var U2 := PackedVector2Array(); var C := PackedColorArray()
		# the model's own vertex colour darkens the creases between the fingers (the skin tone is multiplied by it)
		var C0 = A[Mesh.ARRAY_COLOR]
		var has_c: bool = C0 is PackedColorArray and (C0 as PackedColorArray).size() == V.size()
		if bare:
			var w := vec("wrist_round", Vector3(0.7, 0.4, 0.62))
			for i in V.size():
				var t := smoothstep(0.012, -0.026, V[i].y)
				V[i] = Vector3(V[i].x * lerpf(1.0, w.x, t), V[i].y * (w.y if V[i].y < 0.0 else 1.0), V[i].z * lerpf(1.0, w.z, t))
			A[Mesh.ARRAY_VERTEX] = V
		for i in V.size():
			var r := V[i] * sc; U.append(Vector2(r.x, r.y)); U2.append(Vector2(r.z, HAND))
			var k: float = (C0 as PackedColorArray)[i].r if has_c else 1.0
			C.append(Color(col.r * k, col.g * k, col.b * k, col.a))
		A[Mesh.ARRAY_TEX_UV] = U; A[Mesh.ARRAY_TEX_UV2] = U2; A[Mesh.ARRAY_COLOR] = C
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, A)
	mi.mesh = out


## a rigid piece (an eye, a helmet, a shield) stays only if it rides an arm bone
func _rides_arm(n: Node) -> bool:
	var p := n.get_parent()
	while p != null and p != body:
		if p is BoneAttachment3D: return str((p as BoneAttachment3D).bone_name).get_slice(".", 0) in ARMB
		p = p.get_parent()
	return false


## the same mesh with only the triangles whose three corners belong mostly to an arm bone (cached per mesh)
func _arms_only(m: MeshInstance3D):
	var src := m.mesh as ArrayMesh
	var ck := "%d|%d" % [src.get_rid().get_id(), m.skin.get_rid().get_id()]
	m.set_meta("fp_ck", ck)
	if _mesh_cache.has(ck): return _mesh_cache[ck]
	var arm := {}
	var handb := {}
	for b in m.skin.get_bind_count():
		var nm := str(m.skin.get_bind_name(b))
		if nm == "":
			var bb := m.skin.get_bind_bone(b)
			nm = skel.get_bone_name(bb) if bb >= 0 and bb < skel.get_bone_count() else ""
		if nm.get_slice(".", 0) in ARMB: arm[b] = true
		if nm.get_slice(".", 0) in ["hand", "fingers", "thumb"]: handb[b] = true
	var am := ArrayMesh.new()
	am.blend_shape_mode = src.blend_shape_mode
	for i in src.get_blend_shape_count(): am.add_blend_shape(src.get_blend_shape_name(i))
	for s in src.get_surface_count():
		var A := src.surface_get_arrays(s)
		if A.size() <= Mesh.ARRAY_INDEX or not (A[Mesh.ARRAY_VERTEX] is PackedVector3Array) or (A[Mesh.ARRAY_VERTEX] as PackedVector3Array).is_empty(): return null
		var nv: int = (A[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
		if not (A[Mesh.ARRAY_BONES] is PackedInt32Array) or not (A[Mesh.ARRAY_WEIGHTS] is PackedFloat32Array): continue
		var BN: PackedInt32Array = A[Mesh.ARRAY_BONES]; var WT: PackedFloat32Array = A[Mesh.ARRAY_WEIGHTS]
		var per: int = BN.size() / maxi(1, nv)
		if per <= 0: continue
		var on := PackedByteArray(); on.resize(nv)
		var nh := 0; var hv := 0
		var huv := PackedVector2Array()
		var UVA = A[Mesh.ARRAY_TEX_UV]
		for v in nv:
			var best := -1.0; var bb := -1
			for q in per:
				var w: float = WT[v * per + q]
				if w > best: best = w; bb = BN[v * per + q]
			on[v] = 1 if arm.has(bb) else 0
			if handb.has(bb):
				nh += 1; hv = v
				if UVA is PackedVector2Array and v < (UVA as PackedVector2Array).size() and nh % 3 == 0 and huv.size() < 96: huv.append(UVA[v])
		if nh > 20 and src.surface_get_material(s) != null:
			# the people shader reads rest positions from UV/UV2 and a tint from COLOR: keep a hand vertex's colour for the fist
			var cc = A[Mesh.ARRAY_COLOR]
			var col: Color = (cc as PackedColorArray)[hv] if cc is PackedColorArray and hv < (cc as PackedColorArray).size() else Color.WHITE
			if not _hand_mats.has(ck): _hand_mats[ck] = []
			_hand_mats[ck].append([m.name, src.surface_get_material(s), col, huv])
		var I = A[Mesh.ARRAY_INDEX]
		if not (I is PackedInt32Array) or (I as PackedInt32Array).is_empty():
			I = PackedInt32Array(); for v in nv: I.append(v)
		var NI := PackedInt32Array()
		for t in range(0, (I as PackedInt32Array).size() - 2, 3):
			if on[I[t]] and on[I[t + 1]] and on[I[t + 2]]: NI.append(I[t]); NI.append(I[t + 1]); NI.append(I[t + 2])
		if NI.is_empty(): continue
		A[Mesh.ARRAY_INDEX] = NI
		var BS: Array = src.surface_get_blend_shape_arrays(s) if src.get_blend_shape_count() > 0 else []
		if BS.size() != src.get_blend_shape_count(): continue
		am.add_surface_from_arrays(src.surface_get_primitive_type(s), A, BS, {}, src.surface_get_format(s) | Mesh.ARRAY_FORMAT_INDEX)
		am.surface_set_material(am.get_surface_count() - 1, src.surface_get_material(s))
	if _mesh_cache.size() > 48: _mesh_cache.clear()
	_mesh_cache[ck] = am
	return am


## pose both arms: each hand to its grip (a view-model node, times `hold`). A hand that isn't in use hangs down out of
## view, and is raised or lowered over `use_s` when that changes. A far grip takes the shoulder with it (follow). The
## grip node then moves to where the hand really holds it (only different when the grip is still out of reach), so the
## weapon it carries never leaves the hand.
func pose(rh: Node3D, lh: Node3D, use_r: bool, use_l: bool, dt := 0.016) -> void:
	if not ok or skel == null: return
	for i in rig.rest_q: skel.set_bone_pose_rotation(i, rig.rest_q[i])
	var sinv := skel.global_transform.affine_inverse()
	rig["pole_k"] = 1.0 - exp(-dt * num("pole_rate", 30.0))
	for s in ["R", "L"]:
		var n: Node3D = rh if s == "R" else lh
		var use: bool = use_r if s == "R" else use_l
		use_w[s] = move_toward(float(use_w[s]), 1.0 if use else 0.0, dt / maxf(0.01, num("use_s", 0.16)))
		var k := smoothstep(0.0, 1.0, float(use_w[s]))
		var hang := global_transform * Transform3D(Basis(Vector3.RIGHT, 0.9), Vector3(0.3 if s == "R" else -0.3, -0.85, 0.1))
		var grip: Transform3D = n.global_transform * (hold[s] as Transform3D)
		grip.basis = grip.basis.orthonormalized()
		var gg: Transform3D = grip if k >= 0.999 else (hang if k <= 0.001 else hang.interpolate_with(grip, k))
		var G := sinv * gg
		# the shoulder goes with a far hand: the whole arm is carried from its collar bone (rigid: nothing stretches)
		var cb: int = rig.clav.get(s, -1)
		var ub: int = rig.bi["upper_arm." + s]
		var mv: int = cb if cb >= 0 else ub
		skel.set_bone_pose_position(mv, skel.get_bone_rest(mv).origin)
		if cb >= 0: skel.set_bone_pose_rotation(cb, skel.get_bone_rest(cb).basis.get_rotation_quaternion())
		var S := skel.get_bone_global_pose(ub).origin
		var W := wrist_of(rig, s, G)
		var off := follow(rig, s, S, W)
		went[s] = off
		if off.length() > 0.00001:
			var par := skel.get_bone_parent(mv)
			var pb := skel.get_bone_global_pose(par).basis if par >= 0 else Basis()
			skel.set_bone_pose_position(mv, skel.get_bone_rest(mv).origin + pb.inverse() * off)
		var pl := vec("pole", Vector3(0.75, -1.0, 0.35))
		if s == "L": pl.x = -pl.x
		var short := solve(rig, s, G, (sinv.basis * (global_transform.basis * pl)).normalized(), curl[s], str(shape.get(s, "")))
		fell[s] = short if use else 0.0
		reach[s] = (skel.get_bone_global_pose(rig.bi["hand." + s]).origin - skel.get_bone_global_pose(ub).origin).length() / (float(rig.len_a[s]) + float(rig.len_b[s]))
		if use and k >= 0.999 and short > 0.0005:
			var t := skel.global_transform * grip_now(rig, s)
			n.global_transform = Transform3D(t.basis.orthonormalized().scaled_local(n.global_basis.get_scale()), t.origin) * (hold[s] as Transform3D).affine_inverse()   # (its size stays: a giant's is bigger)


## turn a bone's frame so its +Y (along the bone) points along dir, by the shortest turn (keeps its roll and size)
static func _aim(b: Basis, dir: Vector3) -> Basis:
	var y := b.y.normalized()
	if y.dot(dir) > 0.99999: return b
	if y.dot(dir) < -0.99999: return Basis(b.x.normalized(), PI) * b
	return Basis(Quaternion(y, dir)) * b
